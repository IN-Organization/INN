import 'package:app/models/plan_models.dart';
import 'package:app/user/utils/past_reservation_filters.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';

/// Orders tab schedule copy — matches profile [PublicActivityFeedCard.profileScheduleLine].
class OrderTicketScheduleLine {
  OrderTicketScheduleLine._();

  static String? forActivityBooking(
    Map<String, dynamic> map, {
    required bool isActive,
  }) {
    final start = parsePastReservationLocalTime(
      map['scheduledStart'] ?? map['scheduled_start'],
    );
    final end = parsePastReservationLocalTime(
          map['tripEndAt'] ?? map['trip_end_at'],
        ) ??
        parsePastReservationLocalTime(
          map['scheduledEnd'] ?? map['scheduled_end'],
        );
    return _line(isActive: isActive, start: start, end: end);
  }

  static String? forPlan(
    HostedPlan plan, {
    required bool isActive,
  }) {
    final start =
        parsePastReservationLocalTime(plan.scheduledDate) ??
            activePlanTicketSortTime(plan);
    final end =
        parsePastReservationLocalTime(plan.lastActivityAt) ??
            pastPlanTicketSortTime(plan);
    return _line(isActive: isActive, start: start, end: end);
  }

  static String? _line({
    required bool isActive,
    DateTime? start,
    DateTime? end,
  }) {
    if (!isActive) {
      final ended =
          end ??
          (start != null
              ? start.add(kPastReservationFallbackTripDuration)
              : null);
      if (ended == null) return null;
      return 'Ended at ${PublicActivityFeedCard.formatCardTime(ended)} '
          '${PublicActivityFeedCard.formatCardDate(ended)}';
    }
    if (start == null) return null;
    final prefix =
        start.isAfter(DateTime.now()) ? 'Starts at' : 'Started at';
    return '$prefix ${PublicActivityFeedCard.formatCardDate(start)} '
        'at ${PublicActivityFeedCard.formatCardTime(start)}';
  }
}
