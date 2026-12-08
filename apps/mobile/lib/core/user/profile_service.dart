import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../auth/auth_models.dart';
import '../auth/session_store.dart';
import '../network/api_client.dart';
import '../utils/avatar_image.dart';

// =============================================================================
// PROFILE SERVICE
// =============================================================================
// The account's own data, straight from the bank service:
//   GET /api/users/me            the account as the server sees it now
//   GET /api/users/{id}/avatar   the photo bytes (404 when there is none)
//   PUT /api/users/me/avatar     multipart `file`, answers the updated account
//
// The store holds the bearer token, so screens never touch tokens: they ask
// this service and get plain data back. Every write also refreshes the stored
// session, so the cached copy cannot drift from the server.
final ProfileService sharedProfileService = ProfileService();

class ProfileService {
  ProfileService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  /// The API has no route to remove an avatar, so "Remove Photo" is remembered
  /// here: the photo stays on the account, but this phone stops showing it.
  static const _hiddenKey = 'avatar_hidden';

  Future<AuthSession?> session() => _store.read();

  /// `GET /api/users/me`. Returns `null` when there is no session; throws
  /// [ApiException] when the server refuses or cannot be reached.
  Future<AuthUser?> refresh() async {
    final session = await _store.read();
    if (session == null) return null;
    final data = await _api.get(
      'api/users/me',
      authorization: session.authorization,
    );
    return _apply(session, data);
  }

  /// `GET /api/users/{id}/avatar`, defaulting to the signed in account.
  /// `null` when the account has no photo yet.
  Future<Uint8List?> avatar({String? userId}) async {
    final session = await _store.read();
    if (session == null) return null;
    final id = userId ?? session.user.id;
    if (id.isEmpty) return null;
    return _api.getBytes(
      'api/users/$id/avatar',
      authorization: session.authorization,
    );
  }

  /// `PUT /api/users/me/avatar`. The route takes multipart form data; the
  /// filename's extension is ignored upstream, so the client sniffs the format.
  Future<AuthUser> uploadAvatar(Uint8List bytes) async {
    final session = await _store.read();
    if (session == null) {
      throw const ApiException(
        title: 'Not signed in',
        detail: 'Sign in again to change your photo.',
      );
    }
    // Whatever the phone produced, what leaves here fits the bank's limit.
    final payload = await shrinkAvatar(bytes);
    final data = await _api.sendMultipart(
      'PUT',
      'api/users/me/avatar',
      field: 'file',
      bytes: payload,
      filename: _isPng(payload) ? 'avatar.png' : 'avatar.jpg',
      contentType: _isPng(payload) ? 'image/png' : 'image/jpeg',
      authorization: session.authorization,
    );
    return _apply(session, data);
  }

  /// Downloads the account photo into the app's documents directory and returns
  /// its path, so every avatar widget keeps working off a local file. `null`
  /// when the account has no photo, the caller is signed out, or the photo was
  /// removed on this phone.
  Future<String?> downloadAvatarToDisk({String? replacePath}) async {
    if (await avatarHidden()) return null;
    final bytes = await avatar();
    if (bytes == null || bytes.isEmpty) return null;
    return persistRemoteAvatar(bytes, replacePath: replacePath);
  }

  Future<bool> avatarHidden() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_hiddenKey) ?? false;
  }

  Future<void> setAvatarHidden(bool hidden) async {
    final prefs = await SharedPreferences.getInstance();
    if (hidden) {
      await prefs.setBool(_hiddenKey, true);
    } else {
      await prefs.remove(_hiddenKey);
    }
  }

  /// Stores the answer and hands back the fresh account.
  Future<AuthUser> _apply(AuthSession session, Object? data) async {
    final user = AuthUser.fromJson(data);
    if (user.username.isNotEmpty) {
      await _store.write(session.copyWith(user: user));
      return user;
    }
    return session.user;
  }

  static bool _isPng(Uint8List bytes) =>
      bytes.length > 7 &&
      bytes[0] == 0x89 &&
      bytes[1] == 0x50 &&
      bytes[2] == 0x4E &&
      bytes[3] == 0x47;
}
