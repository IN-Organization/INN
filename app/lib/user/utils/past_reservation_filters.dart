import 'package:app/models/plan_models.dart';
import 'package:app/utils/plan_hosting_rules.dart';

const Duration kPastReservationFallbackTripDuration = Duration(hours: 3);

DateTime? parsePastReservationLocalTime(dynamic raw) {
  final s = raw?.toString().trim() ?? '';
  if (s.isEmpty) return null;
  return DateTime.tryParse(s)?.toLocal();
}

/// Direct activity booking window has ended (same basis as rating UI).
bool isPastFinishedActivityBooking(Map<String, dynamic> map) {
  final tripEndAt =
      parsePastReservationLocalTime(map['tripEndAt'] ?? map['trip_end_at']);
  final scheduledStart = parsePastReservationLocalTime(
    map['scheduledStart'] ?? map['scheduled_start'],
  );
  final effectiveEnd =
      tripEndAt ?? scheduledStart?.add(kPastReservationFallbackTripDuration);
  if (effectiveEnd == null) return false;
  return DateTime.now().isAfter(effectiveEnd);
}

bool isCancelledActivityBooking(Map<String, dynamic> map) {
  final state =
      (map['state'] ?? map['bookingState'] ?? '').toString().toLowerCase();
  final bookingStatus =
      (map['bookingStatus'] ?? map['booking_status'] ?? '').toString().toLowerCase();
  return state == 'cancelled' || bookingStatus == 'cancelled';
}

bool isAwaitingActivityBookingPayment(Map<String, dynamic> map) {
  final planId = (map['planId'] ?? map['plan_id'] ?? '').toString().trim();
  if (planId.isNotEmpty) return false;
  final paidAt = map['directPaymentPaidAt'] ?? map['direct_payment_paid_at'];
  if (paidAt != null) return false;
  final awaiting = map['awaitingPaymobCard'] == true ||
      map['awaiting_paymob_card'] == true;
  final legacyStatus = (map['bookingStatus'] ?? map['booking_status'] ?? '')
      .toString()
      .toLowerCase();
  final unifiedState =
      (map['state'] ?? map['bookingState'] ?? '').toString().toLowerCase();
  return awaiting ||
      legacyStatus == 'pending' ||
      unifiedState == 'held' ||
      unifiedState == 'payment_pending';
}

/// Active ticket row from GET /api/users/me/active-tickets (booking, joined plan, or public activity).
bool isActiveTicketEntry(Map<String, dynamic> map) {
  final kind =
      (map['ticketKind'] ?? map['ticket_kind'] ?? 'booking').toString().trim();
  if (kind == 'joined_plan' || kind == 'public_activity') {
    if (isCancelledActivityBooking(map)) return false;
    return !isPastFinishedActivityBooking(map);
  }
  return isActiveTicketBookingMap(map);
}

/// Active reservation/ticket for quick access.
/// Excludes cancelled, unpaid holds, completed, and definitely ended rows.
bool isActiveTicketBookingMap(Map<String, dynamic> map) {
  if (isCancelledActivityBooking(map)) return false;
  if (isAwaitingActivityBookingPayment(map)) return false;

  final state =
      (map['state'] ?? map['bookingState'] ?? '').toString().toLowerCase();
  if (state == 'completed') return false;

  final bookingStatus =
      (map['bookingStatus'] ?? map['booking_status'] ?? '').toString().toLowerCase();
  if (bookingStatus == 'completed') return false;

  // Same end-time basis as past bookings (trip end, or start + fallback window).
  if (isPastFinishedActivityBooking(map)) return false;
  return true;
}

/// Standalone vendor booking (not a plan activity slot).
bool isDirectVendorBookingMap(Map<String, dynamic> map) {
  final pid = (map['planId'] ?? map['plan_id'] ?? '').toString().trim();
  return pid.isEmpty;
}

/// Finished plan ticket — completed or past schedule; excludes cancelled.
bool isPastFinishedPlanTicket(HostedPlan plan) {
  if (plan.status.toLowerCase().trim() == 'cancelled') return false;
  return PlanHostingRules.isHostedPlanFinished(plan);
}

DateTime? pastActivityBookingSortTime(Map<String, dynamic> map) {
  return parsePastReservationLocalTime(map['tripEndAt'] ?? map['trip_end_at']) ??
      parsePastReservationLocalTime(
        map['scheduledEnd'] ?? map['scheduled_end'],
      ) ??
      parsePastReservationLocalTime(
        map['scheduledStart'] ?? map['scheduled_start'],
      );
}

DateTime? pastPlanTicketSortTime(HostedPlan plan) {
  final last = parsePastReservationLocalTime(plan.lastActivityAt);
  if (last != null) return last;
  return parsePastReservationLocalTime(plan.scheduledDate) ?? plan.createdAt;
}

List<Map<String, dynamic>> pastDirectActivityBookingsFromRaw(
  List<dynamic> raw,
) {
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where((map) {
        if (!isDirectVendorBookingMap(map)) return false;
        if (isCancelledActivityBooking(map)) return false;
        if (isAwaitingActivityBookingPayment(map)) return false;
        return isPastFinishedActivityBooking(map);
      })
      .toList();
}

/// One row in the profile past-reservations feed (plan ticket or activity ticket).
class PastReservationFeedEntry {
  final DateTime? sortTime;
  final HostedPlan? plan;
  final Map<String, dynamic>? booking;

  const PastReservationFeedEntry.plan({
    required this.plan,
    required this.sortTime,
  }) : booking = null;

  const PastReservationFeedEntry.activity({
    required this.booking,
    required this.sortTime,
  }) : plan = null;

  bool get isPlan => plan != null;
}

List<PastReservationFeedEntry> buildPastReservationFeed({
  required List<HostedPlan> plans,
  required List<dynamic> rawBookings,
}) {
  final entries = <PastReservationFeedEntry>[];

  for (final plan in plans) {
    entries.add(
      PastReservationFeedEntry.plan(
        plan: plan,
        sortTime: pastPlanTicketSortTime(plan),
      ),
    );
  }

  for (final map in pastDirectActivityBookingsFromRaw(rawBookings)) {
    entries.add(
      PastReservationFeedEntry.activity(
        booking: map,
        sortTime: pastActivityBookingSortTime(map),
      ),
    );
  }

  entries.sort((a, b) {
    final ta = a.sortTime;
    final tb = b.sortTime;
    if (ta == null && tb == null) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return tb.compareTo(ta);
  });

  return entries;
}
