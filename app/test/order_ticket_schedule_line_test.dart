import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/user/utils/order_ticket_schedule_line.dart';

void main() {
  group('OrderTicketScheduleLine.forActivityBooking', () {
    test('past booking uses Ended at', () {
      final end = DateTime.now().subtract(const Duration(days: 2));
      final line = OrderTicketScheduleLine.forActivityBooking(
        {
          'tripEndAt': end.toUtc().toIso8601String(),
          'scheduledStart': end.subtract(const Duration(hours: 2)).toUtc().toIso8601String(),
        },
        isActive: false,
      );
      expect(line, isNotNull);
      expect(line!, startsWith('Ended at'));
      expect(line, isNot(contains('Completed')));
    });

    test('upcoming active booking uses Starts at', () {
      final start = DateTime.now().add(const Duration(days: 3));
      final line = OrderTicketScheduleLine.forActivityBooking(
        {'scheduledStart': start.toUtc().toIso8601String()},
        isActive: true,
      );
      expect(line, startsWith('Starts at'));
    });

    test('in-progress active booking uses Started at', () {
      final start = DateTime.now().subtract(const Duration(hours: 1));
      final line = OrderTicketScheduleLine.forActivityBooking(
        {
          'scheduledStart': start.toUtc().toIso8601String(),
          'tripEndAt': DateTime.now().add(const Duration(hours: 2)).toUtc().toIso8601String(),
        },
        isActive: true,
      );
      expect(line, startsWith('Started at'));
    });
  });

  group('OrderTicketScheduleLine.forPlan', () {
    test('finished plan uses Ended at', () {
      final end = DateTime.now().subtract(const Duration(days: 1));
      final plan = HostedPlan(
        id: 'p1',
        hostUid: 'h1',
        template: const PlanTemplate(
          title: 'Plan',
          description: '',
          tags: [],
          imageUrl: '',
          activities: [],
        ),
        isPublic: true,
        status: 'completed',
        lastActivityAt: end.toUtc().toIso8601String(),
        createdAt: DateTime(2025, 1, 1),
      );
      final line = OrderTicketScheduleLine.forPlan(plan, isActive: false);
      expect(line, startsWith('Ended at'));
    });
  });
}
