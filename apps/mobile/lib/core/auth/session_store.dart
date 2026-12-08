import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'auth_models.dart';

// =============================================================================
// SESSION STORE
// =============================================================================
// One key holds the whole session as JSON: the bearer token plus the account it
// belongs to. The PIN is never written anywhere — the backend exchanges it for a
// token at sign in and the token is what keeps the user signed in, until the
// user signs out (which revokes it) or the backend refuses it.
//
// SharedPreferences is a file, not a keychain: a production build should move
// this key to the platform keystore.
class SessionStore {
  static const _sessionKey = 'auth_session';

  /// Keys written by the previous, PIN based builds. They are deleted on sight
  /// so an upgraded install does not keep a PIN lying around.
  static const _legacyKeys = [
    'auth_username',
    'auth_pin',
    'auth_user_id',
    'auth_virtual_address',
    'auth_balance',
  ];

  Future<AuthSession?> read() async {
    final prefs = await SharedPreferences.getInstance();
    await _dropLegacy(prefs);
    final raw = prefs.getString(_sessionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final session = AuthSession.fromJson(jsonDecode(raw));
      return session.accessToken.isEmpty ? null : session;
    } on FormatException {
      // A corrupt blob is no better than no session: start signed out.
      await prefs.remove(_sessionKey);
      return null;
    }
  }

  Future<void> write(AuthSession session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    await _dropLegacy(prefs);
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    await _dropLegacy(prefs);
  }

  Future<void> _dropLegacy(SharedPreferences prefs) async {
    for (final key in _legacyKeys) {
      if (prefs.containsKey(key)) await prefs.remove(key);
    }
  }
}
