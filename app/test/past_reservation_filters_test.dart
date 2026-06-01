import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/user/utils/past_reservation_filters.dart';

HostedPlan _plan({
  required String id,
  String status = 'published',
  String? scheduledDate,
  String? lastActivityAt,
}) {
  return HostedPlan(
    id: id,
    hostUid: 'host-1',
    template: const PlanTemplate(
      title: 'Weekend plan',
      description: '',
      tags: [],
      imageUrl: '',
      activities: [],
    ),
    isPublic: true,
    status: status,
    scheduledDate: scheduledDate,
    lastActivityAt: lastActivityAt,
    createdAt: DateTime(2025, 1, 1),
  );
}

void main() {
  group('dedupeActiveTicketRows', () {
    test('keeps one joined_plan row per planId', () {
      final start = DateTime.now().add(const Duration(days: 2)).toUtc().toIso8601String();
      final rows = [
        {
          'ticketKind': 'joined_plan',
          'planId': 'plan-a',
          'scheduled_start': start,
        },
        {
          'ticketKind': 'joined_plan',
          'planId': 'plan-a',
          'scheduled_start': start,
        },
      ];
      expect(dedupeActiveTicketRows(rows), hasLength(1));
    });

    test('drops plan booking when joined_plan exists for same plan', () {
      final start = DateTime.now().add(const Duration(days: 2)).toUtc().toIso8601String();
      final rows = [
        {
          'ticketKind': 'joined_plan',
          'planId': 'plan-a',
          'scheduled_start': start,
        },
        {
          'ticketKind': 'booking',
          'planId': 'plan-a',
          'scheduled_start': start,
        },
      ];
      final out = dedupeActiveTicketRows(rows);
      expect(out, hasLength(1));
      expect(out.first['ticketKind'], 'joined_plan');
    });
  });

  group('isPastFinishedActivityBooking', () {
    test('true when trip end is in the past', () {
      final past = DateTime.now().subtract(const Duration(days: 1)).toUtc().toIso8601String();
      expect(
        isPastFinishedActivityBooking({'tripEndAt': past}),
        isTrue,
      );
    });

    test('false when trip end is in the future', () {
      final future = DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String();
      expect(
        isPastFinishedActivityBooking({'tripEndAt': future}),
        isFalse,
      );
    });
  });

  group('buildTicketsFeed', () {
    test('lists active entries before past entries', () {
      final future = DateTime.now().add(const Duration(days: 5)).toUtc().toIso8601String();
      final past = DateTime.now().subtract(const Duration(days: 5)).toUtc().toIso8601String();

      final activePlan = _plan(id: 'active-plan', scheduledDate: future);
      final pastPlan = _plan(
        id: 'past-plan',
        status: 'completed',
        lastActivityAt: past,
      );

      final feed = buildTicketsFeed(
        plans: [pastPlan, activePlan],
        rawBookings: const [],
        activeTicketRows: const [],
      );

      expect(feed, isNotEmpty);
      expect(feed.first.isActive, isTrue);
      expect(feed.last.isActive, isFalse);
    });

    test('dedupes active activity when same key appears in past slice', () {
      final future = DateTime.now().add(const Duration(days: 3)).toUtc().toIso8601String();
      final past = DateTime.now().subtract(const Duration(days: 3)).toUtc().toIso8601String();
      const bookingId = 'booking-99';

      final feed = buildTicketsFeed(
        plans: const [],
        rawBookings: [
          {
            'id': bookingId,
            'ticketKind': 'booking',
            'planId': '',
            'tripEndAt': past,
            'scheduledStart': past,
            'directPaymentPaidAt': '2025-01-01T00:00:00Z',
          },
        ],
        activeTicketRows: [
          {
            'id': bookingId,
            'ticketKind': 'booking',
            'planId': '',
            'tripEndAt': future,
            'scheduledStart': future,
          },
        ],
      );

      final activityRows =
          feed.where((e) => !e.isPlan).map((e) => e.booking!['id']).toList();
      expect(activityRows.where((id) => id == bookingId), hasLength(1));
      expect(feed.firstWhere((e) => e.booking?['id'] == bookingId).isActive, isTrue);
    });
  });
}
