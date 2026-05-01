// Integration Test: Friends API
//
// What this tests (real HTTP to live backend, no mocks):
//   IT-F1 — GET /api/friends: endpoint responds (200 with token, 401 without).
//   IT-F2 — GET /api/users/search?q=...: returns a list shape.
//   IT-F3 — Friend request: POST /api/friends/request returns expected status.
//
// Auth note:
//   These tests use a Firebase ID token from the environment variable
//   INN_TEST_FIREBASE_TOKEN. Without it, auth tests are skipped gracefully.
//   Obtain a token by running the app with:
//     flutter run --dart-define=INN_PRINT_FIREBASE_TOKEN=true
//   then copy it from the debug console and export it:
//     set INN_TEST_FIREBASE_TOKEN=<paste token here>
//
// How to run:
//   flutter test integration_test/friends_integration_test.dart -d <device_id>

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

String get _base => dotenv.env['INN_API_URL'] ?? 'http://localhost:3000';
String get _token =>
    const String.fromEnvironment('INN_TEST_FIREBASE_TOKEN', defaultValue: '');

Map<String, String> _headers([String? tok]) => {
      'Content-Type': 'application/json',
      if ((tok ?? _token).isNotEmpty) 'Authorization': 'Bearer ${tok ?? _token}',
    };

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
  });

  // -------------------------------------------------------------------------
  // IT-F1: GET /api/friends auth behavior
  // -------------------------------------------------------------------------
  group('IT-F1 — GET /api/friends auth behavior', () {
    test('returns 401/403 without token', () async {
      final res = await http
          .get(Uri.parse('$_base/api/friends'),
              headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403 without token. Got ${res.statusCode}: ${res.body}',
      );
    });

    test('returns 200 + list with valid token (skipped if no token set)', () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-F1 auth: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      final res = await http
          .get(Uri.parse('$_base/api/friends'), headers: _headers())
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode,
        equals(200),
        reason: 'GET /api/friends with valid token should return 200. '
            'Got ${res.statusCode}: ${res.body}',
      );
      final body = jsonDecode(res.body);
      // Accept { ok, data: [...] } envelope OR a plain list
      final list = body is List
          ? body
          : (body is Map && body['data'] is List ? body['data'] : null);
      expect(list, isNotNull,
          reason: 'Response body should contain a list of friends. Body: ${res.body}');
    });
  });

  // -------------------------------------------------------------------------
  // IT-F2: user search returns list shape
  // -------------------------------------------------------------------------
  group('IT-F2 — GET /api/users/search returns list', () {
    test('returns 401/403 without token', () async {
      final res = await http
          .get(Uri.parse('$_base/api/users/search?q=a'),
              headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'Expected 401/403 without token. Got ${res.statusCode}: ${res.body}',
      );
    });

    test('returns 200 + list with valid token (skipped if no token)', () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-F2: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      final res = await http
          .get(Uri.parse('$_base/api/users/search?q=a'), headers: _headers())
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode,
        equals(200),
        reason: 'Search with token should return 200. '
            'Got ${res.statusCode}: ${res.body}',
      );
      final body = jsonDecode(res.body);
      final list = body is List
          ? body
          : (body is Map && body['data'] is List ? body['data'] : null);
      expect(list, isNotNull,
          reason: 'Search response should contain a list. Body: ${res.body}');
    });
  });

  // -------------------------------------------------------------------------
  // IT-F3: POST /api/friends/request — shape + auth guard
  // -------------------------------------------------------------------------
  group('IT-F3 — POST /api/friends/request auth guard', () {
    test('returns 401/403 without token', () async {
      final res = await http
          .post(
            Uri.parse('$_base/api/friends/request'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'toUid': 'some-uid-that-does-not-exist'}),
          )
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason:
            'POST /api/friends/request without token should return 401/403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    test('returns 400/404/409/200/201 with valid token (skipped if no token)', () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-F3: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      // Sending to a clearly non-existent UID — expect a real business-logic response
      // (400 bad input, 404 user not found, 409 already friends) — NOT 401/500.
      final res = await http
          .post(
            Uri.parse('$_base/api/friends/request'),
            headers: _headers(),
            body: jsonEncode({'toUid': 'integration-test-nonexistent-uid-000'}),
          )
          .timeout(const Duration(seconds: 10));
      expect(
        [200, 201, 400, 404, 409].contains(res.statusCode),
        isTrue,
        reason:
            'POST /api/friends/request with token should return a business error '
            '(400/404/409) or success (200/201), not 401/500. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });
  });
}
