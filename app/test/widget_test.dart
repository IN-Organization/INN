// Frontend widget tests for responsible handling (BUG_LOG_FRONTEND.md).
// F1–F3 are referenced when logging and re-running tests after a fix.
// Run all: flutter test test/widget_test.dart
// Run one: flutter test test/widget_test.dart --name "F1"

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:app/main.dart';
import 'package:app/theme_provider.dart';

Widget wrapForTest(Widget child) {
  return ChangeNotifierProvider<ThemeProvider>(
    create: (_) => ThemeProvider(),
    child: child,
  );
}

void main() {
  group('F1 — App launches (smoke)', () {
    testWidgets('App builds and shows initial auth screen (login or account type)', (WidgetTester tester) async {
      await tester.pumpWidget(wrapForTest(const MyApp()));
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(find.byType(MaterialApp), findsOneWidget);
      // When not logged in, app shows login or account-type screen; expect at least one of these.
      expect(
        find.byWidgetPredicate(
          (Widget w) =>
              w is Text &&
              ((w.data?.contains('Login') ?? false) ||
                  (w.data?.contains('account') ?? false) ||
                  (w.data?.contains('Sign') ?? false)),
        ),
        findsAtLeastNWidgets(1),
      );
    });
  });

  group('F2 — Critical UI builds (auth shell)', () {
    testWidgets('Auth shell builds: MaterialApp and login/account UI present', (WidgetTester tester) async {
      await tester.pumpWidget(wrapForTest(const MyApp()));
      await tester.pump();
      expect(find.byType(MaterialApp), findsOneWidget);
      await tester.pumpAndSettle(const Duration(seconds: 5));
      // Auth shell: expect either a text field (login form) or prominent auth-related text.
      final hasTextField = find.byType(TextField).evaluate().isNotEmpty;
      final hasAuthText = find.byWidgetPredicate(
        (Widget w) =>
            w is Text &&
            ((w.data?.contains('Login') ?? false) ||
                (w.data?.contains('Email') ?? false) ||
                (w.data?.contains('account') ?? false)),
      ).evaluate().isNotEmpty;
      expect(hasTextField || hasAuthText, isTrue);
    });
  });

  group('F3 — Reservation / booking flow', () {
    testWidgets('App shell renders; reservation widgets need auth/API mocks to test fully', (WidgetTester tester) async {
      await tester.pumpWidget(wrapForTest(const MyApp()));
      await tester.pump();
      expect(find.byType(MaterialApp), findsOneWidget);
      // Full reservation flow (plan list → plan detail → Reserve) requires logged-in user and API;
      // this confirms the app shell builds so reservation screens can be reached manually (F4).
    });
  });
}
