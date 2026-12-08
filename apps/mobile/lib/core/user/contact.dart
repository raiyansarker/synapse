import 'dart:typed_data';

import '../auth/session_store.dart';
import '../network/api_client.dart';

// =============================================================================
// CONTACTS (people at this bank)
// =============================================================================
// The bank knows who its customers are, so the wallet asks it instead of
// carrying a made-up address book:
//
//   GET /api/me/contacts              people this account has dealt with
//   GET /api/users/lookup?address=    the person behind a handle, this bank only
//   GET /api/users/{id}/avatar        their photo
//
// A handle at another bank cannot be resolved — there is no directory to ask —
// so those stay a handle with an initial.
class Contact {
  final String id;
  final String username;
  final String virtualAddress;
  final bool hasAvatar;

  const Contact({
    required this.id,
    required this.username,
    required this.virtualAddress,
    this.hasAvatar = false,
  });

  /// `raiyantest@brac` -> `Raiyantest`: the API has no display name.
  String get displayName {
    final handle = username.isNotEmpty ? username : virtualAddress.split('@').first;
    if (handle.isEmpty) return virtualAddress;
    return handle[0].toUpperCase() + handle.substring(1);
  }

  /// The first letter, for the placeholder when there is no photo.
  String get initial => displayName.isEmpty ? '?' : displayName[0].toUpperCase();

  factory Contact.fromJson(Object? json) {
    final map = (json is Map) ? json : const {};
    return Contact(
      id: '${map['id'] ?? ''}',
      username: '${map['username'] ?? ''}',
      virtualAddress: '${map['virtualAddress'] ?? ''}',
      hasAvatar: map['hasAvatar'] == true,
    );
  }
}

final ContactService sharedContactService = ContactService();

class ContactService {
  ContactService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  /// Photos are small and do not change often, so one fetch per person per
  /// launch is enough. A `null` value means "asked, there is none".
  static final Map<String, Uint8List?> _photos = {};

  Future<String?> _authorization() async =>
      (await _store.read())?.authorization;

  /// The people this account has dealt with, newest first.
  Future<List<Contact>> list() async {
    final authorization = await _authorization();
    if (authorization == null) return const [];
    final data = await _api.get('api/me/contacts', authorization: authorization);
    final items = data is List ? data : const [];
    return [
      for (final item in items)
        if (Contact.fromJson(item).virtualAddress.isNotEmpty) Contact.fromJson(item),
    ];
  }

  /// `null` when this bank has nobody at that address, or the address belongs to
  /// another bank — the bank answers both the same way on purpose.
  Future<Contact?> lookup(String address) async {
    final authorization = await _authorization();
    if (authorization == null || address.isEmpty) return null;
    try {
      final data = await _api.get(
        'api/users/lookup?address=${Uri.encodeQueryComponent(address)}',
        authorization: authorization,
      );
      final contact = Contact.fromJson(data);
      return contact.virtualAddress.isEmpty ? null : contact;
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  /// The person's photo, or `null` when they have none.
  Future<Uint8List?> photo(String userId) async {
    if (userId.isEmpty) return null;
    if (_photos.containsKey(userId)) return _photos[userId];
    final authorization = await _authorization();
    if (authorization == null) return null;
    try {
      final bytes = await _api.getBytes(
        'api/users/${Uri.encodeComponent(userId)}/avatar',
        authorization: authorization,
      );
      _photos[userId] = (bytes == null || bytes.isEmpty) ? null : bytes;
    } on ApiException {
      _photos[userId] = null;
    }
    return _photos[userId];
  }

  /// Forgotten on sign out, so the next account does not see a stale list.
  void forget() => _photos.clear();
}
