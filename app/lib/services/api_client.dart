import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:app/config/api_config.dart';
import 'package:app/debug_agent_log.dart';

/// HTTP client that attaches Firebase ID token to requests.
/// Backend must verify the token and use uid for Postgres users/vendors.
///
/// Uses a shared [http.Client] for connection reuse and retries transient
/// failures (connection reset, timeouts, 502/503) with backoff — common when
/// many requests hit the LAN backend at once from a phone.
class ApiClient {
  static String get _baseUrl => kInnApiBaseUrl;

  static final http.Client _sharedClient = http.Client();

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
    Future<T> Function() run,
  ) async {
    for (var attempt = 0; attempt < _maxAttempts; attempt++) {
      try {
        return await run();
      } catch (e) {
        final last = attempt >= _maxAttempts - 1;
        final retriable = _isRetriable(e);
        if (!retriable || last) {
          if (kDebugMode && retriable && last) {
            debugPrint(
              'IN API $method $uri failed after $_maxAttempts attempts: $e',
            );
          }
          rethrow;
        }
        final delayMs = (_baseRetryDelay.inMilliseconds * (1 << attempt))
            .clamp(400, 5000);
        if (kDebugMode) {
          debugPrint(
            'IN API $method $uri attempt ${attempt + 1}/$_maxAttempts: $e — retry in ${delayMs}ms',
          );
        }
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
    throw StateError('retry loop exhausted');
  }

  /// Throws on non-2xx or timeout. Returns decoded JSON object body.
  /// Pass [bypassCache] to send `Cache-Control: no-cache` (e.g. on pull-to-refresh).
  Future<Map<String, dynamic>> get(String path,
      {bool bypassCache = false}) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('IN API GET $uri');
    return _withRetry('GET', uri, () async {
      final response = await _sharedClient
          .get(uri, headers: _headers(token, bypassCache: bypassCache))
          .timeout(_timeout, onTimeout: () {
        throw ApiException(
          0,
          'Request timed out. Is the backend running at $_baseUrl?',
        );
      });
      return _handleResponse(response);
    });
  }

  /// Like [get] but accepts a JSON array or object (e.g. `/api/banners`).
  /// Pass [bypassCache] to send `Cache-Control: no-cache` (e.g. on pull-to-refresh).
  Future<dynamic> getJson(String path, {bool bypassCache = false}) async {
    final tokenSw = Stopwatch()..start();
    final token = await getIdToken();
    final tokenMs = tokenSw.elapsedMilliseconds;
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('IN API GET $uri');
    final httpSw = Stopwatch()..start();
    final out = await _withRetry('GET', uri, () async {
      final response = await _sharedClient
          .get(uri, headers: _headers(token, bypassCache: bypassCache))
          .timeout(_timeout, onTimeout: () {
        throw ApiException(
          0,
          'Request timed out. Is the backend running at $_baseUrl?',
        );
      });
      return _handleResponseDynamic(response);
    });
    final httpRoundTripMs = httpSw.elapsedMilliseconds;
    if (path.contains('home-feed')) {
      // #region agent log
      agentDebugLog(
        location: 'api_client.dart:getJson',
        message: 'home_feed_token_vs_http',
        hypothesisId: 'H6',
        data: {
          'tokenMs': tokenMs,
          'httpRoundTripMs': httpRoundTripMs,
          'bypassCache': bypassCache,
        },
      );
      // #endregion
    }
    return out;
  }

  /// Throws on non-2xx or timeout. Returns decoded JSON body.
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('IN API POST $uri');
    final response = await _sharedClient
        .post(
          uri,
          headers: _headers(token),
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(_timeout, onTimeout: () {
      throw ApiException(
        0,
        'Request timed out. Is the backend running at $_baseUrl?',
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
      response.statusCode,
      'Expected JSON object, got ${decoded.runtimeType}',
    );
  }

  /// Decodes successful body as JSON (object, array, or null). Throws [ApiException] on HTTP errors.
  dynamic _handleResponseDynamic(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      try {
        return jsonDecode(response.body);
      } catch (_) {
        throw ApiException(
          response.statusCode,
          'Invalid JSON: ${response.body}',
        );
      }
    }
    String message = response.body;
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>?;
      message = json?['message'] as String? ??
          json?['error'] as String? ??
          response.body;
    } catch (_) {}
    throw ApiException(response.statusCode, message);
  }
}

class ApiException implements Exception {
  final int statusCode;
  final String message;
  ApiException(this.statusCode, this.message);
  @override
  String toString() => 'ApiException($statusCode): $message';
}
