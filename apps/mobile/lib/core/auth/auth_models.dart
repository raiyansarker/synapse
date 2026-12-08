// =============================================================================
// AUTH MODELS
// =============================================================================
// The bank service answers `POST /api/auth/login` and `POST /api/auth/register`
// with the same payload:
//
//   {"success":true,"data":{
//      "accessToken":"…","tokenType":"Bearer","expiresAt":"2026-12-08T21:28:05Z",
//      "user":{"id":"…","username":"raiyantest","role":"CUSTOMER",
//              "account":{"virtualAddress":"raiyantest@brac","balance":0.0,
//                         "status":"ACTIVE"}}}}
//
// Everything the app knows about the signed in account lives in these two
// objects, so they are also exactly what the session store persists.

/// The signed in account, as `GET /api/users/me` reports it.
class AuthUser {
  final String id;
  final String username;
  final String role;

  /// `raiyantest@brac`: the address other accounts pay.
  final String? virtualAddress;
  final double? balance;

  /// `ACTIVE`, `FROZEN` or `CLOSED`.
  final String? accountStatus;

  const AuthUser({
    required this.id,
    required this.username,
    this.role = 'CUSTOMER',
    this.virtualAddress,
    this.balance,
    this.accountStatus,
  });

  factory AuthUser.fromJson(Object? json) {
    final map = (json is Map) ? json : const {};
    final account = map['account'];
    final accountMap = (account is Map) ? account : const {};
    final balance = accountMap['balance'];
    return AuthUser(
      id: '${map['id'] ?? ''}',
      username: '${map['username'] ?? ''}',
      role: '${map['role'] ?? 'CUSTOMER'}',
      virtualAddress: accountMap['virtualAddress'] == null
          ? null
          : '${accountMap['virtualAddress']}',
      balance: balance is num ? balance.toDouble() : null,
      accountStatus: accountMap['status'] == null
          ? null
          : '${accountMap['status']}',
    );
  }

  /// The API's own shape, so the stored session reads back like a response.
  Map<String, Object?> toJson() => {
    'id': id,
    'username': username,
    'role': role,
    'account': {
      'virtualAddress': virtualAddress,
      'balance': balance,
      'status': accountStatus,
    },
  };

  bool get isActive => accountStatus == null || accountStatus == 'ACTIVE';

  AuthUser copyWith({double? balance, String? virtualAddress}) => AuthUser(
    id: id,
    username: username,
    role: role,
    virtualAddress: virtualAddress ?? this.virtualAddress,
    balance: balance ?? this.balance,
    accountStatus: accountStatus,
  );
}

/// A bearer token and the account it belongs to.
///
/// The PIN is never part of this object: the backend exchanges it once, at sign
/// in, for a token that it can also revoke (`POST /api/auth/logout`).
class AuthSession {
  final String accessToken;
  final String tokenType;
  final DateTime? expiresAt;
  final AuthUser user;

  const AuthSession({
    required this.accessToken,
    required this.user,
    this.tokenType = 'Bearer',
    this.expiresAt,
  });

  /// `Bearer <token>`, ready for the `Authorization` header.
  String get authorization =>
      accessToken.isEmpty ? '' : '$tokenType $accessToken'.trim();

  AuthSession copyWith({AuthUser? user}) => AuthSession(
    accessToken: accessToken,
    tokenType: tokenType,
    expiresAt: expiresAt,
    user: user ?? this.user,
  );

  factory AuthSession.fromJson(Object? json) {
    final map = (json is Map) ? json : const {};
    final token = '${map['accessToken'] ?? ''}';
    final user = map['user'];
    final expires = map['expiresAt'];
    return AuthSession(
      accessToken: token,
      tokenType: '${map['tokenType'] ?? 'Bearer'}',
      expiresAt: expires == null ? null : DateTime.tryParse('$expires'),
      user: AuthUser.fromJson(user),
    );
  }

  Map<String, Object?> toJson() => {
    'accessToken': accessToken,
    'tokenType': tokenType,
    'expiresAt': expiresAt?.toUtc().toIso8601String(),
    'user': user.toJson(),
  };
}
