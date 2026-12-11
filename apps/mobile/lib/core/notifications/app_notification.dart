import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../auth/session_store.dart';
import '../network/api_client.dart';
import '../state/app_state.dart';

// =============================================================================
// NOTIFICATIONS
// =============================================================================
// The bank writes a row every time money lands or settles and answers them at
// `GET /api/me/notifications`. The same rows are pushed to the phone; this file
// is the read side, so the list is right even after the push was missed (phone
// off, notification swiped away, push key rotated).
//
// The last answer is kept on the phone, so the tab opens on real rows instead of
// placeholders that flash, and it is only an echo: every visit still refreshes.
class AppNotification {
  final String id;
  final String title;
  final String message;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.title,
    required this.message,
    this.createdAt,
  });

  /// A pushed message carries the same title and body, without a row id yet.
  factory AppNotification.fromPush({
    required String title,
    required String message,
  }) => AppNotification(
    id: 'push:$title:${DateTime.now().toIso8601String()}',
    title: title,
    message: message,
    createdAt: DateTime.now(),
  );

  static AppNotification? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = '${json['id'] ?? ''}';
    final title = '${json['title'] ?? ''}';
    final message = '${json['message'] ?? ''}';
    if (id.isEmpty && title.isEmpty && message.isEmpty) return null;
    return AppNotification(
      id: id.isEmpty ? 'server:$title:$message' : id,
      title: title,
      message: message,
      createdAt: DateTime.tryParse('${json['createdAt'] ?? ''}')?.toLocal(),
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'createdAt': createdAt?.toIso8601String(),
  };
}

/// What the notifications tab renders. Filled from the bank, then from the
/// phone's cache on a cold start.
final ValueNotifier<List<AppNotification>> notificationsNotifier =
    ValueNotifier<List<AppNotification>>(const []);

/// True while the first read has not answered yet, so an empty list is not
/// mistaken for "no notifications" before the bank has spoken.
final ValueNotifier<bool> notificationsLoadingNotifier = ValueNotifier(true);

final NotificationService sharedNotificationService = NotificationService();

class NotificationService {
  NotificationService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  /// `GET /api/me/notifications`, newest first. Empty when nobody is signed in.
  Future<List<AppNotification>> list() async {
    final session = await _store.read();
    if (session == null) return const [];
    final data = await _api.get(
      'api/me/notifications',
      authorization: session.authorization,
    );
    if (data is! List) return const [];
    final rows = <AppNotification>[];
    for (final item in data) {
      final row = AppNotification.fromJson(item);
      if (row != null) rows.add(row);
    }
    return rows;
  }
}

/// Reads the bank's notifications into [notificationsNotifier] and stores what it
/// answered. A failed read keeps whatever is already on screen: being offline is
/// not the same statement as "you have no notifications".
Future<void> refreshNotifications() async {
  final account = userNotifier.value.virtualAddress;
  try {
    final rows = await sharedNotificationService.list();
    notificationsNotifier.value = rows;
    await saveCachedNotifications(account, rows);
  } catch (_) {
    // Offline or refused: the cache stands.
  } finally {
    notificationsLoadingNotifier.value = false;
  }
}

// --- CACHE -------------------------------------------------------------------

String _cacheKey(String account) => 'notifications:${account.toLowerCase()}';
String _readKey(String account) =>
    'notifications_read:${account.toLowerCase()}';

/// Shows the last rows this account saw before the network answers.
Future<void> primeNotificationsFromCache(String account) async {
  if (account.isEmpty) {
    notificationsNotifier.value = const [];
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_cacheKey(account));
  if (raw == null || raw.isEmpty) return;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is! List) return;
    final rows = <AppNotification>[];
    for (final item in decoded) {
      final row = AppNotification.fromJson(item);
      if (row != null) rows.add(row);
    }
    notificationsNotifier.value = rows;
  } catch (_) {
    // A corrupt blob is no better than no cache.
  }
}

Future<void> saveCachedNotifications(
  String account,
  List<AppNotification> rows,
) async {
  if (account.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _cacheKey(account),
    jsonEncode([for (final row in rows) row.toJson()]),
  );
}

/// The ones this phone has already shown as read. The bank has no read flag, so
/// it lives here: per account, and it survives a restart.
Future<Set<String>> loadReadIds(String account) async {
  if (account.isEmpty) return {};
  final prefs = await SharedPreferences.getInstance();
  return (prefs.getStringList(_readKey(account)) ?? const []).toSet();
}

Future<void> saveReadIds(String account, Set<String> ids) async {
  if (account.isEmpty) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setStringList(_readKey(account), ids.toList());
}

// --- READ STATE IN MEMORY ----------------------------------------------------

/// What this phone has shown as read for the account in view.
///
/// The shell rebuilds the notifications page every time its tab is opened, so a
/// read done here would otherwise arrive a frame late and paint every row unread
/// first. Primed at startup with the rest of the cached wallet, it is already the
/// right answer when the first frame is built.
final ValueNotifier<Set<String>> readIdsNotifier = ValueNotifier<Set<String>>(
  {},
);

/// Whether [readIdsNotifier] holds this account's answer yet.
bool readIdsPrimed = false;

Future<void> primeReadIds(String account) async {
  readIdsNotifier.value = await loadReadIds(account);
  readIdsPrimed = true;
}

/// Forgets the read state in memory: called on sign out, with the caches.
void forgetReadIds() {
  readIdsNotifier.value = <String>{};
  readIdsPrimed = false;
}

/// Forgets every account's notifications: called on sign out.
Future<void> clearNotificationCache() async {
  final prefs = await SharedPreferences.getInstance();
  final keys = prefs
      .getKeys()
      .where((key) => key.startsWith('notifications:'))
      .toList();
  for (final key in keys) {
    await prefs.remove(key);
  }
}
