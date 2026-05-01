// Integration Test: Auth flow
//
// What this tests (end-to-end, real network to backend):
//   IT-A1 — Health check: backend is reachable before running any test.
//   IT-A2 — Unauthenticated request: protected endpoint returns 401/403 (no token).
//   IT-A3 — App launch: auth screen renders (login or account-type screen visible).
//
// How to run:
//   flutter test integration_test/auth_integration_test.dart -d <device_id>
//   (flutter devices — to list connected devices/emulators)
//
// Requires:
//   - Backend running at INN_API_URL in .env (default: http://localhost:3000)
//   - A connected device or emulator

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'package:app/main.dart';
import 'package:app/theme_provider.dart';

Widget _wrap(Widget child) => ChangeNotifierProvider<ThemeProvider>(
      create: (_) => ThemeProvider(),
      child: child,
    );

String get _baseUrl =>
    dotenv.env['INN_API_URL'] ?? 'http://localhost:3000';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await dotenv.load(fileName: '.env');
  });

  // -------------------------------------------------------------------------
  // IT-A1: backend reachability
  // -------------------------------------------------------------------------
  group('IT-A1 — Backend health check', () {
    test('GET /health returns 200', () async {
      final uri = Uri.parse('$_baseUrl/health');
      late http.Response res;
      try {
        res = await http.get(uri).timeout(const Duration(seconds: 10));
      } catch (e) {
        fail(
          'Cannot reach backend at $_baseUrl. '
          'Make sure INN_API_URL in .env points to the running server.\nError: $e',
        );
      }
      expect(
        res.statusCode,
        equals(200),
        reason: 'GET /health should return 200. Got ${res.statusCode}: ${res.body}',
      );
    });
  });

  // -------------------------------------------------------------------------
  // IT-A2: unauthenticated request rejected
  // -------------------------------------------------------------------------
  group('IT-A2 — Protected endpoint rejects missing token', () {
    test('GET /api/users/me without token returns 401 or 403', () async {
      final uri = Uri.parse('$_baseUrl/api/users/me');
      late http.Response res;
      try {
        res = await http.get(
          uri,
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 10));
      } catch (e) {
        fail('Network error reaching $_baseUrl/api/users/me: $e');
      }
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason:
            'GET /api/users/me without a token should return 401 or 403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    test('GET /api/friends without token returns 401 or 403', () async {
      final uri = Uri.parse('$_baseUrl/api/friends');
      late http.Response res;
      try {
        res = await http.get(
          uri,
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 10));
      } catch (e) {
        fail('Network error reaching $_baseUrl/api/friends: $e');
      }
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason:
            'GET /api/friends without a token should return 401 or 403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });

    test('GET /api/plans without token returns 401 or 403', () async {
      final uri = Uri.parse('$_baseUrl/api/plans');
      late http.Response res;
      try {
        res = await http.get(
          uri,
          headers: {'Content-Type': 'application/json'},
        ).timeout(const Duration(seconds: 10));
      } catch (e) {
        fail('Network error reaching $_baseUrl/api/plans: $e');
      }
      expect(
        res.statusCode == 401 || res.statusCode == 403,
        isTrue,
        reason:
            'GET /api/plans without a token should return 401 or 403. '
            'Got ${res.statusCode}: ${res.body}',
      );
    });
  });

  // -------------------------------------------------------------------------
  // IT-A3: app launch shows auth screen
  // -------------------------------------------------------------------------
  group('IT-A3 — App launch shows auth screen', () {
    testWidgets('Auth screen (login or account-type) is visible on cold start',
        (WidgetTester tester) async {
      await tester.pumpWidget(_wrap(const MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 6));

      expect(find.byType(MaterialApp), findsOneWidget);

      final hasAuthText = find
          .byWidgetPredicate((w) =>
              w is Text &&
              ((w.data?.toLowerCase().contains('login') ?? false) ||
                  (w.data?.toLowerCase().contains('sign') ?? false) ||
                  (w.data?.toLowerCase().contains('account') ?? false) ||
                  (w.data?.toLowerCase().contains('email') ?? false)))
          .evaluate()
          .isNotEmpty;

      expect(
        hasAuthText,
        isTrue,
        reason: 'Expected login/account screen after cold start (no active session).',
      );
    });
  });
}
