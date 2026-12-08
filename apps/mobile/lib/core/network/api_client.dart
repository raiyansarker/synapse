import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../config/bank_app.dart';

// =============================================================================
// API CLIENT
// =============================================================================
// Talks to the bank service with `dart:io` only: no package, no codegen. Every
// route answers with the shared envelope:
//   {"success":true,"data":...,"meta":{"requestId":...,"timestamp":...}}
//   {"success":false,"error":{"title":...,"detail":...,"reasons":[...]}}
//
// Authentication is a bearer token: `POST /api/auth/login` exchanges the
// username and PIN for one, and every protected route takes it as
// `Authorization: Bearer <token>`. Callers pass the header value straight from
// `AuthSession.authorization`, so the client never builds credentials itself.

class ApiFieldError {
  final String field;
  final String message;

  const ApiFieldError({required this.field, required this.message});

  factory ApiFieldError.fromJson(Object? json) {
    if (json is! Map) return const ApiFieldError(field: '', message: '');
    return ApiFieldError(
      field: '${json['field'] ?? ''}',
      message: '${json['message'] ?? ''}',
    );
  }
}

class ApiException implements Exception {
  /// Null when the request never reached the server.
  final int? statusCode;
  final String title;
  final String detail;
  final List<ApiFieldError> reasons;

  const ApiException({
    this.statusCode,
    required this.title,
    required this.detail,
    this.reasons = const [],
  });

  /// The server could not be reached, or the certificate was rejected.
  factory ApiException.network(String detail) =>
      ApiException(title: 'No connection', detail: detail);

  /// The token was refused or has been revoked.
  bool get isAuthFailure => statusCode == 401 || statusCode == 403;

  bool get isConflict => statusCode == 409;

  /// Human readable line for the UI: the server's own wording when it has one.
  String get message {
    if (reasons.isNotEmpty && reasons.first.message.isNotEmpty) {
      final field = reasons.first.field;
      final reason = reasons.first.message;
      if (field.isEmpty) return _sentence(reason);
      // The API often repeats the field name inside its message
      // ("pin must be 5 digits"), so do not say it twice.
      if (reason.toLowerCase().startsWith(field.toLowerCase())) {
        return _sentence(reason);
      }
      return '${_humanise(field)} $reason';
    }
    if (detail.isNotEmpty) return detail;
    if (title.isNotEmpty) return title;
    return 'Something went wrong. Try again.';
  }

  static String _sentence(String text) =>
      text.isEmpty ? text : '${text[0].toUpperCase()}${text.substring(1)}';

  static String _humanise(String field) {
    if (field.isEmpty) return '';
    final spaced = field.replaceAllMapped(
      RegExp('([a-z])([A-Z])'),
      (m) => '${m[1]} ${m[2]}',
    );
    return '${spaced[0].toUpperCase()}${spaced.substring(1).toLowerCase()}:';
  }

  factory ApiException.fromEnvelope(int statusCode, Object? decoded) {
    if (decoded is Map && decoded['error'] is Map) {
      final error = decoded['error'] as Map;
      final reasons = (error['reasons'] as List?) ?? const [];
      return ApiException(
        statusCode: statusCode,
        title: '${error['title'] ?? ''}',
        detail: '${error['detail'] ?? ''}',
        reasons: reasons.map(ApiFieldError.fromJson).toList(),
      );
    }
    return ApiException(
      statusCode: statusCode,
      title: 'Request failed',
      detail: 'The server answered $statusCode.',
    );
  }

  @override
  String toString() => 'ApiException($statusCode, $title, $detail, $reasons)';
}

class ApiClient {
  ApiClient({String? baseUrl, this.timeout = const Duration(seconds: 20)})
    : baseUrl = baseUrl ?? kBankApp.apiBaseUrl;

  final String baseUrl;
  final Duration timeout;

  HttpClient? _http;

  HttpClient get _client {
    return _http ??= HttpClient()
      ..connectionTimeout = timeout
      ..idleTimeout = const Duration(seconds: 15);
  }

  Future<Object?> get(String path, {String? authorization}) =>
      send('GET', path, authorization: authorization);

  Future<Object?> post(
    String path, {
    Object? body,
    String? authorization,
  }) => send('POST', path, body: body, authorization: authorization);

  /// [authorization] is the full header value, e.g. `Bearer <token>`.
  Future<Object?> send(
    String method,
    String path, {
    Object? body,
    String? authorization,
  }) async {
    final uri = Uri.parse(baseUrl).resolve(path);
    try {
      final request = await _client.openUrl(method, uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (authorization != null && authorization.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, authorization);
      }
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.add(utf8.encode(jsonEncode(body)));
      }

      final response = await request.close().timeout(timeout);
      final text = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join()
          .timeout(timeout);
      Object? decoded;
      if (text.isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } on FormatException {
          decoded = null;
        }
      }

      final failed =
          response.statusCode >= 400 ||
          (decoded is Map && decoded['success'] == false);
      if (failed) {
        throw ApiException.fromEnvelope(response.statusCode, decoded);
      }
      if (decoded is Map && decoded.containsKey('data')) return decoded['data'];
      return decoded;
    } on ApiException {
      rethrow;
    } on HandshakeException {
      throw ApiException.network(
        'The secure connection to ${uri.host} was rejected. Check the server certificate.',
      );
    } on TimeoutException {
      throw ApiException.network('${uri.host} took too long to answer.');
    } on SocketException {
      throw ApiException.network('Could not reach ${uri.host}.');
    } on HttpException catch (e) {
      throw ApiException.network(e.message);
    }
  }

  /// Downloads a binary route, e.g. an avatar. `null` when the server says the
  /// resource does not exist yet (404 is an expected answer there, not a bug).
  Future<Uint8List?> getBytes(String path, {String? authorization}) async {
    final uri = Uri.parse(baseUrl).resolve(path);
    try {
      final request = await _client.openUrl('GET', uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, '*/*');
      if (authorization != null && authorization.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, authorization);
      }
      final response = await request.close().timeout(timeout);
      if (response.statusCode == HttpStatus.notFound) {
        await response.drain<void>();
        return null;
      }
      final bytes = await response
          .fold<BytesBuilder>(BytesBuilder(copy: false), (b, chunk) {
            b.add(chunk);
            return b;
          })
          .timeout(timeout);
      if (response.statusCode >= 400) {
        throw ApiException(
          statusCode: response.statusCode,
          title: 'Download failed',
          detail: 'The server answered ${response.statusCode}.',
        );
      }
      return bytes.takeBytes();
    } on ApiException {
      rethrow;
    } on HandshakeException {
      throw ApiException.network(
        'The secure connection to ${uri.host} was rejected. Check the server certificate.',
      );
    } on TimeoutException {
      throw ApiException.network('${uri.host} took too long to answer.');
    } on SocketException {
      throw ApiException.network('Could not reach ${uri.host}.');
    } on HttpException catch (e) {
      throw ApiException.network(e.message);
    }
  }

  /// Uploads one file as `multipart/form-data`, the shape the avatar route takes
  /// (a JSON body with a binary field is rejected upstream).
  Future<Object?> sendMultipart(
    String method,
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    String contentType = 'application/octet-stream',
    String? authorization,
  }) async {
    final uri = Uri.parse(baseUrl).resolve(path);
    final boundary =
        '----synapse${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}';
    final header = utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="$field"; filename="$filename"\r\n'
      'Content-Type: $contentType\r\n\r\n',
    );
    final footer = utf8.encode('\r\n--$boundary--\r\n');
    final body = BytesBuilder(copy: false)
      ..add(header)
      ..add(bytes)
      ..add(footer);

    try {
      final request = await _client.openUrl(method, uri).timeout(timeout);
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      if (authorization != null && authorization.isNotEmpty) {
        request.headers.set(HttpHeaders.authorizationHeader, authorization);
      }
      request.headers.set(
        HttpHeaders.contentTypeHeader,
        'multipart/form-data; boundary=$boundary',
      );
      request.contentLength = body.length;
      request.add(body.takeBytes());

      final response = await request.close().timeout(timeout);
      final text = await response
          .transform(const Utf8Decoder(allowMalformed: true))
          .join()
          .timeout(timeout);
      Object? decoded;
      if (text.isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } on FormatException {
          decoded = null;
        }
      }
      final failed =
          response.statusCode >= 400 ||
          (decoded is Map && decoded['success'] == false);
      if (failed) {
        throw ApiException.fromEnvelope(response.statusCode, decoded);
      }
      if (decoded is Map && decoded.containsKey('data')) return decoded['data'];
      return decoded;
    } on ApiException {
      rethrow;
    } on HandshakeException {
      throw ApiException.network(
        'The secure connection to ${uri.host} was rejected. Check the server certificate.',
      );
    } on TimeoutException {
      throw ApiException.network('${uri.host} took too long to answer.');
    } on SocketException {
      throw ApiException.network('Could not reach ${uri.host}.');
    } on HttpException catch (e) {
      throw ApiException.network(e.message);
    }
  }

  void close() {
    _http?.close(force: true);
    _http = null;
  }
}
