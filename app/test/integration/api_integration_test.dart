// API Integration Tests — run with plain: flutter test test/integration/
//
// These tests make REAL HTTP calls to the running backend.
// No mocks. No device needed. Requires backend at INN_API_URL (.env).
//
// Scenarios:
//   IT-A1  Backend health check          GET /health → 200
//   IT-A2  Auth guard — users/me         GET /api/users/me (no token) → 401/403
//   IT-A3  Auth guard — friends          GET /api/friends  (no token) → 401/403
//   IT-A4  Auth guard — plans            GET /api/plans    (no token) → 401/403
//   IT-A5  Auth guard — reservations     POST /api/reservations (no token) → 401/403
//   IT-A6  Auth guard — friend request   POST /api/friends/request (no token) → 401/403
//   IT-B1  Authenticated — profile shape GET /api/users/me (valid token) → 200 + uid/email/userType
//   IT-B2  Authenticated — friends list  GET /api/friends  (valid token) → 200 + list
//   IT-B3  Authenticated — plans list    GET /api/plans    (valid token) → 200 + list shape
//   IT-B4  Authenticated — user search   GET /api/users/search?q=a → 200 + list
//   IT-B5  Authenticated — bad reserve   POST /api/reservations (bad id) → not 401/500
//   IT-B6  Authenticated — bad friend req POST /api/friends/request (bad uid) → not 401/500
//
// Token setup (for IT-B1–B6):
//   1. Run: flutter run --dart-define=INN_PRINT_FIREBASE_TOKEN=true
//   2. Copy token from debug console.
//   3. Set env var before running tests:
//        $env:INN_TEST_FIREBASE_TOKEN="<paste here>"
//   4. Run:
//        flutter test test/integration/api_integration_test.dart --reporter expanded --no-pub

import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

late String _base;
String _token = '';

Map<String, String> _bare() => {'Content-Type': 'application/json'};
Map<String, String> _auth() => {
      'Content-Type': 'application/json',
      if (_token.isNotEmpty) 'Authorization': 'Bearer $_token',
    };

/// Unwrap `{ ok, data }` envelope or return body as-is.
dynamic _unwrap(dynamic body) {
  if (body is Map && body['ok'] == true && body.containsKey('data')) {
    return body['data'];
  }
  return body;
}

Future<http.Response> _get(String path, {bool auth = false}) => http
    .get(Uri.parse('$_base$path'), headers: auth ? _auth() : _bare())
    .timeout(const Duration(seconds: 12));

Future<http.Response> _post(String path, Map<String, dynamic> body,
        {bool auth = false}) =>
    http
        .post(Uri.parse('$_base$path'),
            headers: auth ? _auth() : _bare(), body: jsonEncode(body))
        .timeout(const Duration(seconds: 12));

void _skip(String id, String reason) {
  // ignore: avoid_print
  print('[SKIP] $id: $reason');
}

// ---------------------------------------------------------------------------

void main() {
  setUpAll(() async {
    await dotenv.load(fileName: '.env');
    _base = dotenv.env['INN_API_URL'] ?? 'http://localhost:3000';
    // Also accept token from OS environment (set via $env: in PowerShell)
    _token = dotenv.env['INN_TEST_FIREBASE_TOKEN'] ??
        Platform.environment['INN_TEST_FIREBASE_TOKEN'] ??
        const String.fromEnvironment('INN_TEST_FIREBASE_TOKEN', defaultValue: '');
    // ignore: avoid_print
    print('[INFO] Backend: $_base');
    // ignore: avoid_print
    print('[INFO] Token: ${_token.isEmpty ? "NOT SET (IT-B tests skipped)" : "${_token.substring(0, 20)}..."}');
  });

  // =========================================================================
  // Group A — No-token security guard tests (always run)
  // =========================================================================

  group('IT-A — Auth guard (no token)', () {
    // -----------------------------------------------------------------------
    test('IT-A1 — GET /health returns 200', () async {
      late http.Response res;
      try {
        res = await _get('/health');
      } catch (e) {
        fail(
          'Cannot reach backend at $_base/health. '
          'Make sure the backend is running and INN_API_URL in .env is correct.\n'
          'Error: $e',
        );
      }
      expect(
        res.statusCode,
        equals(200),
        reason: 'GET /health should return 200. Got ${res.statusCode}: ${res.body}',
      );
    });

    // -----------------------------------------------------------------------
    test('IT-A2 — GET /api/users/me without token → 401/403', () async {
      final res = await _get('/api/users/me');
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403. Got ${res.statusCode}: ${res.body}',
      );
    });

    // -----------------------------------------------------------------------
    test('IT-A3 — GET /api/friends without token → 401/403', () async {
      final res = await _get('/api/friends');
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403. Got ${res.statusCode}: ${res.body}',
      );
    });

    // -----------------------------------------------------------------------
    test('IT-A4 — GET /api/plans without token → 401/403', () async {
      final res = await _get('/api/plans');
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403. Got ${res.statusCode}: ${res.body}',
      );
    });

    // -----------------------------------------------------------------------
    test('IT-A5 — POST /api/reservations without token → 401/403', () async {
      final res = await _post('/api/reservations', {'planActivityId': 'test'});
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403 for missing token. Got ${res.statusCode}: ${res.body}',
      );
    });

    // -----------------------------------------------------------------------
    test('IT-A6 — POST /api/friends/request without token → 401/403', () async {
      final res = await _post('/api/friends/request', {'toUid': 'test'});
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403 for missing token. Got ${res.statusCode}: ${res.body}',
      );
    });
  });

  // =========================================================================
  // Group B — Authenticated tests (skip gracefully when token absent)
  // =========================================================================

  group('IT-B — Authenticated (requires INN_TEST_FIREBASE_TOKEN)', () {
    // -----------------------------------------------------------------------
    test('IT-B1 — GET /api/users/me → 200 + profile shape', () async {
      if (_token.isEmpty) {
        _skip('IT-B1', 'INN_TEST_FIREBASE_TOKEN not set');
        return;
      }
      final res = await _get('/api/users/me', auth: true);
      expect(res.statusCode, equals(200),
          reason: 'Got ${res.statusCode}: ${res.body}');

      final data = _unwrap(jsonDecode(res.body));
      expect(data, isA<Map>());
      final m = Map<String, dynamic>.from(data as Map);
      expect(m.containsKey('uid') || m.containsKey('id'), isTrue,
          reason: 'Profile missing uid/id. Keys: ${m.keys}');
      expect(m.containsKey('email'), isTrue,
          reason: 'Profile missing email. Keys: ${m.keys}');
      expect(
          m.containsKey('userType') || m.containsKey('user_type'), isTrue,
          reason: 'Profile missing userType. Keys: ${m.keys}');
    });

    // -----------------------------------------------------------------------
    test('IT-B2 — GET /api/friends → 200 + list', () async {
      if (_token.isEmpty) {
        _skip('IT-B2', 'INN_TEST_FIREBASE_TOKEN not set');
        return;
      }
      final res = await _get('/api/friends', auth: true);
      expect(res.statusCode, equals(200),
          reason: 'Got ${res.statusCode}: ${res.body}');

      final data = _unwrap(jsonDecode(res.body));
      final list = data is List
          ? data
          : (data is Map && data['data'] is List ? data['data'] : null);
      expect(list, isNotNull,
          reason: 'Friends response should contain a list. Body: ${res.body}');
    });

    // -----------------------------------------------------------------------
    test('IT-B3 — GET /api/plans → 200 + each item has id + title', () async {
      if (_token.isEmpty) {
        _skip('IT-B3', 'INN_TEST_FIREBASE_TOKEN not set');
        return;
      }
      final res = await _get('/api/plans', auth: true);
      expect(res.statusCode, equals(200),
          reason: 'Got ${res.statusCode}: ${res.body}');

      final data = _unwrap(jsonDecode(res.body));
      final list = data is List ? data : (data is Map ? [data] : []);
      if (list.isEmpty) {
        // ignore: avoid_print
        print('[INFO] IT-B3: plan list is empty — shape check skipped.');
        return;
      }
      for (final item in list.take(3)) {
        final p = Map<String, dynamic>.from(item as Map);
        expect(p.containsKey('id') || p.containsKey('_id'), isTrue,
            reason: 'Plan missing id. Keys: ${p.keys}');
        final titleTop = p['title'];
        final titleTpl = p['template'] is Map ? p['template']['title'] : null;
        expect(titleTop != null || titleTpl != null, isTrue,
            reason: 'Plan missing title.');
      }
    });

    // -----------------------------------------------------------------------
    test('IT-B4 — GET /api/users/search?q=a → 200 + list', () async {
      if (_token.isEmpty) {
        _skip('IT-B4', 'INN_TEST_FIREBASE_TOKEN not set');
        return;
      }
      final res = await _get('/api/users/search?q=a', auth: true);
      expect(res.statusCode, equals(200),
          reason: 'Got ${res.statusCode}: ${res.body}');

      final data = _unwrap(jsonDecode(res.body));
      final list = data is List
          ? data
          : (data is Map && data['data'] is List ? data['data'] : null);
      expect(list, isNotNull,
          reason: 'Search response should be a list. Body: ${res.body}');
    });

    // -----------------------------------------------------------------------
    test('IT-B5 — POST /api/reservations (bad id) → business error not 401/500',
        () async {
      if (_token.isEmpty) {
        _skip('IT-B5', 'INN_TEST_FIREBASE_TOKEN not set');
        return;
      }
      final res = await _post(
        '/api/reservations',
        {'planActivityId': 'integration-test-nonexistent-000'},
        auth: true,
      );
      expect(
        [200, 201, 400, 404, 409].contains(res.statusCode),
        isTrue,
        reason: 'Expected business error (400/404/409) or success. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    // -----------------------------------------------------------------------
    test('IT-B6 — POST /api/friends/request (bad uid) → business error not 401/500',
        () async {
      if (_token.isEmpty) {
        _skip('IT-B6', 'INN_TEST_FIREBASE_TOKEN not set');
        return;
      }
      final res = await _post(
        '/api/friends/request',
        {'toUid': 'integration-test-nonexistent-uid-000'},
        auth: true,
      );
      expect(
        [200, 201, 400, 404, 409].contains(res.statusCode),
        isTrue,
        reason: 'Expected business error (400/404/409) or success. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });
  });
}
