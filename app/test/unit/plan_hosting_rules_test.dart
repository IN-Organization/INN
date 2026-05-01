// Unit tests for PlanHostingRules.
// Pure Dart — no Firebase, no network, no Flutter widgets required.
// Run: flutter test test/unit/plan_hosting_rules_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/utils/plan_hosting_rules.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

/// Creates a minimal [PlanTemplate] with no activities.
PlanTemplate _emptyTemplate() => const PlanTemplate(
      title: 'Test Plan',
      description: 'desc',
      tags: [],
      imageUrl: '',
      activities: [],
    );

/// Creates a [PlanTemplate] whose single activity ends at [scheduledEnd].
PlanTemplate _templateWithActivity({
  String? scheduledStart,
  String? scheduledEnd,
  double? price,
}) =>
    PlanTemplate(
      title: 'Test Plan',
      description: 'desc',
      tags: const [],
      imageUrl: '',
      activities: [
        PlanActivity(
          name: 'Activity 1',
          time: '10:00',
          endTime: '12:00',
          location: 'Location A',
          scheduledStart: scheduledStart,
          scheduledEnd: scheduledEnd,
          price: price,
        ),
      ],
    );

/// Creates a [HostedPlan] with the given [status] and optional fields.
HostedPlan _makeplan({
  String status = 'published',
  String? scheduledDate,
  PlanTemplate? template,
  double? hostPaidAmount,
  DateTime? createdAt,
}) =>
    HostedPlan(
      id: 'plan-1',
      hostUid: 'user-1',
      template: template ?? _emptyTemplate(),
      isPublic: true,
      status: status,
      createdAt: createdAt ?? DateTime(2024, 1, 1),
      scheduledDate: scheduledDate,
      hostPaidAmount: hostPaidAmount,
    );

/// A fixed "now" for deterministic tests: 2025-06-15 12:00:00 UTC.
final DateTime _now = DateTime.utc(2025, 6, 15, 12, 0, 0);

void main() {
  // -------------------------------------------------------------------------
  group('PlanHostingRules.isHostedPlanFinished — terminal statuses', () {
    test('completed plan is finished', () {
      final plan = _makeplan(status: 'completed');
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('cancelled plan is finished', () {
      final plan = _makeplan(status: 'cancelled');
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('draft plan (not published) is finished', () {
      final plan = _makeplan(status: 'draft');
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('pending plan (not published) is finished', () {
      final plan = _makeplan(status: 'pending');
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });
  });

  // -------------------------------------------------------------------------
  group('PlanHostingRules.isHostedPlanFinished — published plans with activity times', () {
    test('published plan whose last activity ended in the past is finished', () {
      // Activity ended 1 hour before _now
      final past = _now.subtract(const Duration(hours: 1));
      final plan = _makeplan(
        status: 'published',
        template: _templateWithActivity(
          scheduledEnd: past.toIso8601String(),
        ),
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('published plan whose last activity ends exactly at now is finished', () {
      final plan = _makeplan(
        status: 'published',
        template: _templateWithActivity(
          scheduledEnd: _now.toIso8601String(),
        ),
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('published plan whose last activity ends in the future is NOT finished', () {
      final future = _now.add(const Duration(hours: 2));
      final plan = _makeplan(
        status: 'published',
        template: _templateWithActivity(
          scheduledEnd: future.toIso8601String(),
        ),
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isFalse);
    });

    test('uses scheduledStart as fallback when scheduledEnd is absent', () {
      // Activity started 1 hour before _now, no end — treated as past
      final past = _now.subtract(const Duration(hours: 1));
      final plan = _makeplan(
        status: 'published',
        template: _templateWithActivity(
          scheduledStart: past.toIso8601String(),
          scheduledEnd: null,
        ),
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('uses scheduledStart in the future — NOT finished', () {
      final future = _now.add(const Duration(hours: 3));
      final plan = _makeplan(
        status: 'published',
        template: _templateWithActivity(
          scheduledStart: future.toIso8601String(),
          scheduledEnd: null,
        ),
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isFalse);
    });
  });

  // -------------------------------------------------------------------------
  group('PlanHostingRules.isHostedPlanFinished — published plans with scheduledDate (no activity times)', () {
    test('published plan with past scheduledDate is finished', () {
      final plan = _makeplan(
        status: 'published',
        scheduledDate: '2025-06-10', // before _now (Jun 15)
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isTrue);
    });

    test('published plan with today scheduledDate is NOT finished', () {
      final plan = _makeplan(
        status: 'published',
        scheduledDate: '2025-06-15', // same day as _now
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isFalse);
    });

    test('published plan with future scheduledDate is NOT finished', () {
      final plan = _makeplan(
        status: 'published',
        scheduledDate: '2025-06-20',
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isFalse);
    });

    test('published plan with no scheduledDate and no activities is NOT finished', () {
      final plan = _makeplan(status: 'published');
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isFalse);
    });

    test('published plan with invalid scheduledDate string is NOT finished', () {
      final plan = _makeplan(
        status: 'published',
        scheduledDate: 'not-a-date',
      );
      expect(PlanHostingRules.isHostedPlanFinished(plan, now: _now), isFalse);
    });
  });

  // -------------------------------------------------------------------------
  group('PlanHostingRules.listShowsActiveBlockingHost', () {
    test('returns false for empty list', () {
      expect(PlanHostingRules.listShowsActiveBlockingHost([]), isFalse);
    });

    test('returns true when a paid published non-finished plan exists', () {
      // listShowsActiveBlockingHost uses real DateTime.now() internally,
      // so the activity end must be in the real future.
      final future = DateTime.now().toUtc().add(const Duration(hours: 5));
      final active = _makeplan(
        status: 'published',
        hostPaidAmount: 250.0,
        template: _templateWithActivity(scheduledEnd: future.toIso8601String()),
      );
      expect(
        PlanHostingRules.listShowsActiveBlockingHost([active]),
        isTrue,
      );
    });

    test('returns false when paid plan is finished (past activity)', () {
      // This tests the interaction between listShowsActiveBlockingHost and isHostedPlanFinished.
      // Since listShowsActiveBlockingHost uses current time internally, we pass a plan
      // with a very old activity end so it is certainly finished.
      final veryPast = DateTime.utc(2020, 1, 1).toIso8601String();
      final finished = _makeplan(
        status: 'published',
        hostPaidAmount: 300.0,
        template: _templateWithActivity(scheduledEnd: veryPast),
      );
      expect(
        PlanHostingRules.listShowsActiveBlockingHost([finished]),
        isFalse,
      );
    });

    test('returns false when plan is published but has no host payment', () {
      final future = DateTime.now().add(const Duration(hours: 5));
      final unpaid = _makeplan(
        status: 'published',
        template: _templateWithActivity(scheduledEnd: future.toIso8601String()),
        hostPaidAmount: null,
      );
      expect(
        PlanHostingRules.listShowsActiveBlockingHost([unpaid]),
        isFalse,
      );
    });

    test('returns false when plan is paid but cancelled', () {
      final cancelled = _makeplan(
        status: 'cancelled',
        hostPaidAmount: 200.0,
      );
      expect(
        PlanHostingRules.listShowsActiveBlockingHost([cancelled]),
        isFalse,
      );
    });

    test('returns true for mixed list when at least one active paid plan exists', () {
      final future = DateTime.now().toUtc().add(const Duration(hours: 5));
      final active = _makeplan(
        status: 'published',
        hostPaidAmount: 150.0,
        template: _templateWithActivity(scheduledEnd: future.toIso8601String()),
      );
      final cancelled = _makeplan(status: 'cancelled', hostPaidAmount: 200.0);
      final unpaid = _makeplan(status: 'published');
      expect(
        PlanHostingRules.listShowsActiveBlockingHost([cancelled, unpaid, active]),
        isTrue,
      );
    });

    test('returns false when paid amount is exactly zero', () {
      final future = DateTime.now().add(const Duration(hours: 5));
      final zeroPaid = _makeplan(
        status: 'published',
        hostPaidAmount: 0.0,
        template: _templateWithActivity(scheduledEnd: future.toIso8601String()),
      );
      expect(
        PlanHostingRules.listShowsActiveBlockingHost([zeroPaid]),
        isFalse,
      );
    });
  });
}
