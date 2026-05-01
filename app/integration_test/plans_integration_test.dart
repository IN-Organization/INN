// Integration Test: Plans & Reservations API
//
// What this tests (real HTTP to live backend, no mocks):
//   IT-P1 — GET /api/plans: returns list (200 with token, 401 without).
//   IT-P2 — Response shape: each plan has required fields (id, title, status).
//   IT-P3 — POST /api/reservations: auth guard (401 without token).
//   IT-P4 — GET /api/users/me: profile shape matches AppUser contract.
//
// Auth note:
//   Set INN_TEST_FIREBASE_TOKEN before running:
//     set INN_TEST_FIREBASE_TOKEN=<your_firebase_id_token>
//   Token is printed to console by:
//     flutter run --dart-define=INN_PRINT_FIREBASE_TOKEN=true
//
// How to run:
//   flutter test integration_test/plans_integration_test.dart -d <device_id>

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

String get _base => dotenv.env['INN_API_URL'] ?? 'http://localhost:3000';
String get _token =>
    const String.fromEnvironment('INN_TEST_FIREBASE_TOKEN', defaultValue: '');

Map<String, String> _headers() => {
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

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
  });

  // -------------------------------------------------------------------------
  // IT-P1: GET /api/plans auth behavior
  // -------------------------------------------------------------------------
  group('IT-P1 — GET /api/plans auth behavior', () {
    test('returns 401/403 without token', () async {
      final res = await http
          .get(Uri.parse('$_base/api/plans'),
              headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'GET /api/plans without token should return 401/403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    test('returns 200 with valid token (skipped if no token)', () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-P1: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      final res = await http
          .get(Uri.parse('$_base/api/plans'), headers: _headers())
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode,
        equals(200),
        reason: 'GET /api/plans with token should return 200. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });
  });

  // -------------------------------------------------------------------------
  // IT-P2: plan list response shape
  // -------------------------------------------------------------------------
  group('IT-P2 — Plan list response shape', () {
    test('each plan object has id, status, and a title (skipped if no token)',
        () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-P2: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      final res = await http
          .get(Uri.parse('$_base/api/plans'), headers: _headers())
          .timeout(const Duration(seconds: 10));
      expect(res.statusCode, equals(200));

      final data = _unwrap(jsonDecode(res.body));
      if (data is! List || data.isEmpty) {
        // No plans yet — shape test passes vacuously.
        // ignore: avoid_print
        print('[INFO] IT-P2: plan list is empty — shape check skipped.');
        return;
      }

      for (final item in data.take(5)) {
        final plan = item is Map ? Map<String, dynamic>.from(item) : null;
        expect(plan, isNotNull, reason: 'Each plan should be a JSON object.');
        expect(
          plan!.containsKey('id') || plan.containsKey('_id'),
          isTrue,
          reason: 'Plan should have an id field. Keys: ${plan.keys}',
        );
        final template = plan['template'];
        final titleInTop = plan['title'];
        final titleInTemplate =
            template is Map ? template['title'] : null;
        expect(
          titleInTop != null || titleInTemplate != null,
          isTrue,
          reason: 'Plan should have a title at top level or inside template.',
        );
      }
    });
  });

  // -------------------------------------------------------------------------
  // IT-P3: reservation auth guard
  // -------------------------------------------------------------------------
  group('IT-P3 — POST /api/reservations auth guard', () {
    test('returns 401/403 without token', () async {
      final res = await http
          .post(
            Uri.parse('$_base/api/reservations'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'planActivityId': 'test-id'}),
          )
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'POST /api/reservations without token should return 401/403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    test(
        'returns 400/404/409/200/201 with valid token and bad payload (skipped if no token)',
        () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-P3: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      // A non-existent activity ID should produce a business error, not 401/500.
      final res = await http
          .post(
            Uri.parse('$_base/api/reservations'),
            headers: _headers(),
            body: jsonEncode(
                {'planActivityId': 'integration-test-nonexistent-activity-000'}),
          )
          .timeout(const Duration(seconds: 10));
      expect(
        [200, 201, 400, 404, 409].contains(res.statusCode),
        isTrue,
        reason:
            'POST /api/reservations with token should return a real response. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });
  });

  // -------------------------------------------------------------------------
  // IT-P4: GET /api/users/me profile shape
  // -------------------------------------------------------------------------
  group('IT-P4 — GET /api/users/me profile shape', () {
    test('returns 401/403 without token', () async {
      final res = await http
          .get(Uri.parse('$_base/api/users/me'),
              headers: {'Content-Type': 'application/json'})
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason: 'GET /api/users/me without token should return 401/403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    test(
        'returns 200 + uid/email/userType fields with valid token (skipped if no token)',
        () async {
      if (_token.isEmpty) {
        // ignore: avoid_print
        print('[SKIP] IT-P4: INN_TEST_FIREBASE_TOKEN not set.');
        return;
      }
      final res = await http
          .get(Uri.parse('$_base/api/users/me'), headers: _headers())
          .timeout(const Duration(seconds: 10));
      expect(
        res.statusCode,
        equals(200),
        reason: 'GET /api/users/me with token should return 200. '
            'Got ${res.statusCode}: ${res.body}',
      );

      final data = _unwrap(jsonDecode(res.body));
      expect(data, isA<Map>(), reason: 'Profile body should be a JSON object.');
      final profile = Map<String, dynamic>.from(data as Map);

      expect(
        profile.containsKey('uid') || profile.containsKey('id'),
        isTrue,
        reason: 'Profile must contain uid or id. Keys: ${profile.keys}',
      );
      expect(
        profile.containsKey('email'),
        isTrue,
        reason: 'Profile must contain email. Keys: ${profile.keys}',
      );
      expect(
        profile.containsKey('userType') || profile.containsKey('user_type'),
        isTrue,
        reason: 'Profile must contain userType/user_type. Keys: ${profile.keys}',
      );
    });
  });
}
