import 'package:flutter/foundation.dart' show debugPrint;
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:app/config/api_config.dart';

/// HTTP client that attaches Firebase ID token to requests.
/// Backend must verify the token and use uid for Postgres users/vendors.
class ApiClient {
  static String get _baseUrl => kInnApiBaseUrl;

  /// Prints the current Firebase ID token to the console so you can copy it
  /// (e.g. for Postman or backend testing). Call after login. Only in Flutter app.
  static Future<void> printFirebaseIdTokenForCopy() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('FIREBASE_ID_TOKEN: Not signed in. Log in first.');
      return;
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      print('FIREBASE_ID_TOKEN: Failed to get token.');
      return;
    }
    print('========== FIREBASE_ID_TOKEN (copy the line below) ==========');
    print(token);
    print('========== END FIREBASE_ID_TOKEN ==========');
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

  static const Duration _timeout = Duration(seconds: 30);

  /// Throws on non-2xx or timeout. Returns decoded JSON body.
  Future<Map<String, dynamic>> get(String path) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('INN API GET $uri');
    final response = await http
        .get(uri, headers: _headers(token))
        .timeout(_timeout, onTimeout: () {
      throw ApiException(0, 'Request timed out. Is the backend running at $_baseUrl?');
    });
    return _handleResponse(response);
  }

  /// Throws on non-2xx or timeout. Returns decoded JSON body.
  Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    final token = await getIdToken();
    final uri = Uri.parse('$_baseUrl$path');
    debugPrint('INN API POST $uri');
    final response = await http
        .post(
          uri,
          headers: _headers(token),
          body: body != null ? jsonEncode(body) : null,
        )
        .timeout(_timeout, onTimeout: () {
      throw ApiException(0, 'Request timed out. Is the backend running at $_baseUrl?');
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
    final response = await http.patch(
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
    final response = await http.delete(uri, headers: _headers(token));
    return _handleResponse(response);
  }

  Map<String, String> _headers(String? token) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (token != null && token.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    return map;
  }

  Map<String, dynamic> _handleResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return {};
      try {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } catch (_) {
        throw ApiException(response.statusCode, 'Invalid JSON: ${response.body}');
      }
    }
    String message = response.body;
    try {
      final json = jsonDecode(response.body) as Map<String, dynamic>?;
      message = json?['message'] as String? ?? json?['error'] as String? ?? response.body;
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
