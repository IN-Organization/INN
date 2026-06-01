import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:app/config/api_config.dart';

Map<String, dynamic> _apiAsMap(dynamic v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) return Map<String, dynamic>.from(v);
  return <String, dynamic>{};
}

String _pickApiMessage(Map<String, dynamic> body, {required int status}) {
  final err = body['error'];
  if (err is Map && err['message'] is String) {
    return err['message'] as String;
  }
  final direct = (body['message'] as String?) ??
      (err is String ? err : null);
  if (direct != null && direct.isNotEmpty) return direct;
  if (status == 503) {
    return 'The API is temporarily unavailable (often Render cold start on the free tier). '
        'Wait 30–60 seconds and pull to refresh.';
  }
  return 'Request failed';
}

String _pickApiCode(int status, Map<String, dynamic> body) {
  final err = body['error'];
  if (err is Map && err['code'] is String) return err['code'] as String;
  if (body['code'] is String) return body['code'] as String;
  switch (status) {
    case 400:
      return 'BAD_REQUEST';
    case 401:
      return 'UNAUTHORIZED';
    case 403:
      return 'FORBIDDEN';
    case 404:
      return 'NOT_FOUND';
    case 409:
      return 'CONFLICT';
    case 503:
      return 'SERVICE_UNAVAILABLE';
    default:
      return 'INTERNAL_ERROR';
  }
}

dynamic _pickApiDetails(Map<String, dynamic> body) {
  final err = body['error'];
  if (err is Map && err['details'] != null) return err['details'];
  return body['details'] ?? body['detail'];
}

Map<String, dynamic> _tryParseJsonObject(String raw) {
  if (raw.isEmpty) return <String, dynamic>{};
  try {
    final decoded = jsonDecode(raw);
    return _apiAsMap(decoded);
  } catch (_) {
    return <String, dynamic>{};
  }
}

/// Parses canonical envelope (`{ ok, data, meta }`) with legacy fallback support.
ApiSuccess<dynamic> parseApiResponse(http.Response res) {
  final status = res.statusCode;
  final body = _tryParseJsonObject(res.body);

  if (status >= 200 && status < 300) {
    if (body.isEmpty && res.body.trim().isNotEmpty) {
      throw ApiException(
        statusCode: status,
        code: 'INVALID_JSON',
        message: 'Invalid JSON response',
      );
    }
    if (body['ok'] == true && body.containsKey('data')) {
      final dynamic metaRaw = body['meta'];
      final meta = metaRaw is Map ? Map<String, dynamic>.from(metaRaw) : null;
      return ApiSuccess<dynamic>(data: body['data'], meta: meta);
    }
    return ApiSuccess<dynamic>(data: body);
  }

  final apiMessage = _pickApiMessage(body, status: status);
  throw ApiException(
    statusCode: status,
    code: _pickApiCode(status, body),
    message: apiMessage.isNotEmpty
        ? apiMessage
        : (status >= 500
            ? 'Server error ($status). Please try again shortly.'
            : 'Request failed'),
    details: _pickApiDetails(body),
  );
}

class ApiSuccess<T> {
  final T data;
  final Map<String, dynamic>? meta;
  const ApiSuccess({required this.data, this.meta});
}

/// HTTP client that attaches Firebase ID token to requests.
/// Backend must verify the token and use uid for Postgres users/vendors.
///
/// Uses a shared [http.Client] for connection reuse and retries transient
/// failures (connection reset, timeouts, 502/503) with backoff — common when
/// many requests hit the LAN backend at once from a phone.
class ApiClient {
  static String get _baseUrl => kInnApiBaseUrl;

  static final http.Client _sharedClient = http.Client();

  /// Hits `/health` (no auth) to wake a sleeping Render free-tier instance before auth-heavy calls.
  /// Returns true when any attempt got HTTP 2xx. Retries with backoff when [attempts] > 1.
  static Future<bool> warmupBackend({int attempts = 1}) async {
    final tries = attempts < 1 ? 1 : attempts;
    for (var i = 0; i < tries; i++) {
      try {
        final uri = Uri.parse('$_baseUrl/health');
        final response = await _sharedClient
            .get(uri, headers: const {'Accept': 'application/json'})
            .timeout(const Duration(seconds: 20));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return true;
        }
      } catch (_) {}
      if (i < tries - 1) {
        await Future<void>.delayed(Duration(milliseconds: 700 + i * 500));
      }
    }
    return false;
  }

  static const Duration _timeout = Duration(seconds: 45);
  /// Idempotent GETs: fewer retries limits duplicate DB reads under flaky networks.
  static const int _maxAttempts = 3;
  static const Duration _baseRetryDelay = Duration(milliseconds: 400);


  /// Prints the Firebase ID token for Postman/backend tests only when enabled:
  /// `flutter run --dart-define=INN_PRINT_FIREBASE_TOKEN=true`
  /// Never enable in release builds; tokens are secrets.
  static Future<void> printFirebaseIdTokenForCopy() async {
    const enabled = bool.fromEnvironment(
      'INN_PRINT_FIREBASE_TOKEN',
      defaultValue: false,
    );
    if (!kDebugMode || !enabled) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      debugPrint('FIREBASE_ID_TOKEN: Not signed in.');
      return;
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      debugPrint('FIREBASE_ID_TOKEN: Failed to get token.');
      return;
    }
    debugPrint('========== FIREBASE_ID_TOKEN (copy below) ==========');
    debugPrint(token);
    debugPrint('========== END FIREBASE_ID_TOKEN ==========');
  }

  /// Returns current Firebase ID token, or null if not signed in.
  Future<String?> getIdToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    try {
      return await user.getIdToken();
    } catch (_) {
      return null;
    }
  }

  static String _shortError(Object e) {
    if (e is ApiException) {
      final msg = e.message.trim();
      if (msg.length > 160) {
        return 'ApiException(${e.statusCode}, ${e.code}): ${msg.substring(0, 160)}…';
      }
      return 'ApiException(${e.statusCode}, ${e.code}): $msg';
    }
    final s = e.toString();
    return s.length > 200 ? '${s.substring(0, 200)}…' : s;
  }

  static bool _isRetriable(Object e) {
    if (e is TimeoutException) return true;
    if (e is ApiException) {
      final c = e.statusCode;
      return c == 0 ||
          c == 502 ||
          c == 503 ||
          c == 504 ||
          c == 408;
    }
    final msg = e.toString().toLowerCase();
    return msg.contains('connection reset') ||
        msg.contains('connection closed') ||
        msg.contains('connection aborted') ||
        msg.contains('failed to fetch') ||
        msg.contains('socketexception') ||
        msg.contains('clientexception') ||
        msg.contains('network is unreachable') ||
        msg.contains('broken pipe') ||
        msg.contains('connection refused') ||
        msg.contains('handshake exception') ||
        msg.contains('errno = 104') ||
        msg.contains('errno = 54');
  }

  static Future<T> _withRetry<T>(
    String method,
    Uri uri,
    Future<T> Function() run, {
    int? maxAttempts,
  }) async {
    final attempts = maxAttempts == null
        ? _maxAttempts
        : maxAttempts.clamp(1, _maxAttempts);
    for (var attempt = 0; attempt < attempts; attempt++) {
      try {
        return await run();
      } catch (e) {
        final last = attempt >= attempts - 1;
        final retriable = _isRetriable(e);
        if (!retriable || last) {
          if (kDebugMode && retriable && last) {
            debugPrint(
              'IN API $method $uri failed after $attempts attempts: ${_shortError(e)}',
            );
          }
          rethrow;
        }
        final is503 = e is ApiException && e.statusCode == 503;
        final baseMs =
            is503 ? 2000 : _baseRetryDelay.inMilliseconds;
        final delayMs = (baseMs * (1 << attempt))
            .clamp(is503 ? 2000 : 400, is503 ? 8000 : 5000);
        if (kDebugMode) {
          debugPrint(
            'IN API $method $uri attempt ${attempt + 1}/$attempts: ${_shortError(e)} — retry in ${delayMs}ms',
          );
        }
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
    throw StateError('retry loop exhausted');
  }

  /// Throws on non-2xx or timeout. Returns decoded JSON object body.
  /// Pass [bypassCache] to send `Cache-Control: no-cache` (e.g. on pull-to-refresh).
  /// Pass [maxAttempts] to cap retries (e.g. bundled friends-screen loads).
  Future<Map<String, dynamic>> get(
    String path, {
    bool bypassCache = false,
    int? maxAttempts,
  }) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('IN API GET $uri');
    return _withRetry('GET', uri, () async {
      final response = await _sharedClient
          .get(uri, headers: _headers(token, bypassCache: bypassCache))
          .timeout(_timeout, onTimeout: () {
        throw ApiException.network(
          message: 'Request timed out. Is the backend running at $_baseUrl?',
          code: 'TIMEOUT',
        );
      });
      return _handleResponse(response);
    }, maxAttempts: maxAttempts);
  }

  /// Like [get] but accepts a JSON array or object (e.g. `/api/banners`).
  /// Pass [bypassCache] to send `Cache-Control: no-cache` (e.g. on pull-to-refresh).
  Future<dynamic> getJson(
    String path, {
    bool bypassCache = false,
    int? maxAttempts,
  }) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('IN API GET $uri');
    return _withRetry('GET', uri, () async {
      final response = await _sharedClient
          .get(uri, headers: _headers(token, bypassCache: bypassCache))
          .timeout(_timeout, onTimeout: () {
        throw ApiException.network(
          message: 'Request timed out. Is the backend running at $_baseUrl?',
          code: 'TIMEOUT',
        );
      });
      return _handleResponseDynamic(response);
    }, maxAttempts: maxAttempts);
  }

  /// Throws on non-2xx or timeout. Returns decoded JSON body.
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('IN API POST $uri');
    final requestHeaders = _headers(token);
    if (headers != null) requestHeaders.addAll(headers);
    final response = await _sharedClient
        .post(
          uri,
          headers: requestHeaders,
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(_timeout, onTimeout: () {
      throw ApiException.network(
        message: 'Request timed out. Is the backend running at $_baseUrl?',
        code: 'TIMEOUT',
      );
    });
    return _handleResponse(response);
  }

  /// Throws on non-2xx. Returns decoded JSON body.
  Future<Map<String, dynamic>> patch(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    final response = await _sharedClient.patch(
      uri,
      headers: _headers(token),
      body: body != null ? jsonEncode(body) : null,
    );
    return _handleResponse(response);
  }

  /// Throws on non-2xx. Returns decoded JSON body (may be empty for 204).
  Future<Map<String, dynamic>> delete(String path) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    final response = await _sharedClient.delete(uri, headers: _headers(token));
    return _handleResponse(response);
  }

  Map<String, String> _headers(String? token, {bool bypassCache = false}) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Connection': 'keep-alive',
    };
    if (token != null && token.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    if (bypassCache) {
      map['Cache-Control'] = 'no-cache';
    }
    return map;
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    final decoded = _handleResponseDynamic(response);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded == null) return {};
    throw ApiException(
      statusCode: response.statusCode,
      code: 'INVALID_RESPONSE_SHAPE',
      message: 'Expected JSON object, got ${decoded.runtimeType}',
    );
  }

  /// Supports canonical envelope `{ ok, data, meta }` and legacy JSON responses.
  /// Throws [ApiException] on HTTP errors.
  dynamic _handleResponseDynamic(http.Response response) {
    try {
      final parsed = parseApiResponse(response);
      return parsed.data;
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        statusCode: response.statusCode,
        code: 'INVALID_JSON',
        message: response.statusCode >= 500
            ? 'Server error (${response.statusCode}). Please try again shortly.'
            : 'Invalid response (${response.statusCode})',
      );
    }
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String code;
  final String message;
  final dynamic details;

  ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.details,
  });

  factory ApiException.network({
    required String message,
    String code = 'NETWORK_ERROR',
    dynamic details,
  }) {
    return ApiException(
      statusCode: 0,
      code: code,
      message: message,
      details: details,
    );
  }

  @override
  String toString() => 'ApiException($statusCode, $code): $message';
}

extension ApiExceptionUxMessage on ApiException {
  /// User-facing fallback mapping for common auth/permission/state errors.
  String toUserMessage() {
    switch (code) {
      case 'UNAUTHORIZED':
        return 'Your session expired. Please sign in again.';
      case 'FORBIDDEN':
        return 'You do not have permission to do this action.';
      case 'CONFLICT':
        return message.isNotEmpty
            ? message
            : 'This action conflicts with current data. Please refresh and try again.';
      case 'ACTIVITY_ENDED':
        return message.isNotEmpty
            ? message
            : 'This activity has already ended.';
      default:
        return message.isNotEmpty ? message : 'Request failed. Please try again.';
    }
  }
}
