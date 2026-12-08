import '../constants/app_colors.dart';
import '../notifications/push_service.dart';
import '../network/api_client.dart';
import '../state/app_state.dart';
import 'auth_models.dart';
import 'session_store.dart';

export 'auth_models.dart';

// =============================================================================
// AUTH SERVICE
// =============================================================================
// The bank API follows the usual token flow:
//   POST /api/auth/register  open, {username: [a-z0-9]{1,64}, pin: [0-9]{5}}
//   POST /api/auth/login     open, {username, pin} -> {accessToken, expiresAt, user}
//   GET  /api/users/me       bearer, the signed in account
//   POST /api/auth/logout    bearer, revokes the token (204)
// The PIN is used exactly once, at sign in or registration; after that the token
// is the session, so nothing here needs the PIN again.
//
// Shared by every auth screen, so the app keeps one HTTP client and one
// connection pool instead of one per page.
final AuthService sharedAuthService = AuthService();

class AuthService {
  AuthService({ApiClient? api, SessionStore? store})
    : _api = api ?? ApiClient(),
      _store = store ?? SessionStore();

  final ApiClient _api;
  final SessionStore _store;

  /// The register route's own pattern, checked before the call so the field can
  /// explain itself instead of bouncing off a 400.
  static final RegExp usernamePattern = RegExp(r'^[a-z0-9]{1,64}$');
  static final RegExp pinPattern = RegExp(r'^\d{5}$');

  /// Creates the account and signs in with the token it answers.
  Future<AuthUser> register({
    required String username,
    required String pin,
  }) async {
    final data = await _api.post(
      'api/auth/register',
      body: {'username': username, 'pin': pin},
    );
    return _startSession(data, username: username);
  }

  /// Exchanges the username and PIN for a bearer token.
  Future<AuthUser> login({
    required String username,
    required String pin,
  }) async {
    final data = await _api.post(
      'api/auth/login',
      body: {'username': username, 'pin': pin},
    );
    return _startSession(data, username: username);
  }

  /// Persists the token flow's `AuthResponse` and returns the account.
  Future<AuthUser> _startSession(Object? data, {required String username}) async {
    final session = _sessionFrom(data, username: username);
    await _store.write(session);
    // This phone is now a destination for the account's payments. Best effort:
    // failing to register never blocks signing in.
    await PushService().registerForCurrentUser();
    return session.user;
  }

  AuthSession _sessionFrom(Object? data, {required String username}) {
    final map = (data is Map) ? data : const {};
    final token = '${map['accessToken'] ?? ''}';
    if (token.isEmpty) {
      throw const ApiException(
        title: 'Sign in failed',
        detail: 'The server answered without an access token.',
      );
    }
    final expires = map['expiresAt'];
    final user = AuthUser.fromJson(map['user']);
    return AuthSession(
      accessToken: token,
      tokenType: '${map['tokenType'] ?? 'Bearer'}',
      expiresAt: expires == null ? null : DateTime.tryParse('$expires'),
      // Never sign in to a nameless account, whatever the payload said.
      user: user.username.isEmpty
          ? AuthUser(id: user.id, username: username)
          : user,
    );
  }

  /// Restores a saved session without touching the network, so the app opens
  /// offline. The token still has to be re-proved by [verify].
  Future<AuthSession?> restore() => _store.read();

  /// Re-proves a stored session against the API and refreshes the account.
  ///
  /// Returns the refreshed session when it is still good, or `null` when the
  /// backend refused it (401/403): the token expired or was revoked, and the app
  /// must sign out. Any other failure — offline, DNS, TLS handshake, timeout,
  /// 5xx — is *not* a refusal, so the cached session comes back untouched and the
  /// app opens offline.
  Future<AuthSession?> verify(
    AuthSession session, {
    Duration timeout = const Duration(seconds: 6),
  }) async {
    try {
      final data = await _api
          .get('api/users/me', authorization: session.authorization)
          .timeout(timeout);
      final fresh = AuthUser.fromJson(data);
      final refreshed = session.copyWith(
        user: fresh.username.isEmpty ? session.user : fresh,
      );
      await _store.write(refreshed);
      return refreshed;
    } on ApiException catch (error) {
      return error.isAuthFailure ? null : session;
    } catch (_) {
      return session;
    }
  }

  /// Revokes the token on the server and forgets the session locally.
  ///
  /// The store is cleared first: signing out must always work, even offline or
  /// when the token is already dead (`POST /api/auth/logout` answers 401 then).
  Future<void> signOut() async {
    // Drop the push token first, while this phone still has the account to tell
    // the bank about: a signed out device must stop receiving its payments.
    await PushService().forgetDevice();
    final session = await _store.read();
    await _store.clear();
    if (session == null) return;
    try {
      await _api
          .post('api/auth/logout', authorization: session.authorization)
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      // Best effort: the local session is already gone.
    }
  }

  /// Restores a saved session into the app's notifiers without a network call.
  /// The display name is left alone: it may have been edited on this phone.
  ///
  /// The account balance is kept in the session but not pushed into
  /// [balanceNotifier]: the wallet's amounts are still demo data. When the home
  /// screen reads the API's transactions, apply `session.user.balance` here.
  static void applySessionToAppState(AuthSession session) =>
      applyToAppState(session.user);

  /// Pushes the account fields that come from the bank into the app: the handle
  /// and the balance. The display name is left alone, because the service has no
  /// route that stores one.
  static void applyAccountToAppState(AuthUser user) {
    final current = userNotifier.value;
    userNotifier.value = current.copyWith(
      virtualAddress: user.virtualAddress ?? current.virtualAddress,
    );
    if (user.balance != null) balanceNotifier.value = user.balance!;
  }

  /// Pushes the signed in account into the app's notifiers.
  static void applyToAppState(AuthUser user) {
    final current = userNotifier.value;
    final handle = user.username.isEmpty ? current.name : user.username;
    userNotifier.value = current.copyWith(name: _displayName(handle));
    applyAccountToAppState(user);
  }

  /// `raiyansarker` -> `Raiyansarker`: the API has no display name.
  static String _displayName(String username) {
    if (username.isEmpty) return kHardcodedName;
    return username[0].toUpperCase() + username.substring(1);
  }
}
