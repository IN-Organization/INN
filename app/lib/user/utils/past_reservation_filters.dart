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

/// Upcoming / in-progress plan ticket (hosted or joined).
bool isActivePlanTicket(HostedPlan plan) {
  if (plan.status.toLowerCase().trim() == 'cancelled') return false;
  return !isPastFinishedPlanTicket(plan);
}

DateTime? activePlanTicketSortTime(HostedPlan plan) {
  final firstStart = parsePastReservationLocalTime(plan.scheduledDate);
  if (firstStart != null) return firstStart;
  for (final a in plan.template.activities) {
    final t = parsePastReservationLocalTime(a.scheduledStart);
    if (t != null) return t;
  }
  return pastPlanTicketSortTime(plan);
}

DateTime? activeActivityBookingSortTime(Map<String, dynamic> map) {
  return parsePastReservationLocalTime(
        map['scheduledStart'] ?? map['scheduled_start'],
      ) ??
      parsePastReservationLocalTime(map['tripEndAt'] ?? map['trip_end_at']);
}

List<Map<String, dynamic>> activeActivityTicketsFromRaw(List<dynamic> raw) {
  final filtered = raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where(isActiveTicketEntry)
      .toList();
  return dedupeActiveTicketRows(filtered);
}

String _activeTicketKind(Map<String, dynamic> map) =>
    (map['ticketKind'] ?? map['ticket_kind'] ?? 'booking').toString().trim();

String _activeTicketPlanId(Map<String, dynamic> map) =>
    (map['planId'] ?? map['plan_id'] ?? '').toString().trim();

/// One ticket per plan on home + active-tickets API (matches Tickets tab plan tiles).
List<Map<String, dynamic>> dedupeActiveTicketRows(
  Iterable<Map<String, dynamic>> rows,
) {
  final joinedPlanIds = <String>{};
  final seenPlanBookingPlanIds = <String>{};
  final preferred = <Map<String, dynamic>>[];
  final bookings = <Map<String, dynamic>>[];

  for (final map in rows) {
    final kind = _activeTicketKind(map);
    if (kind == 'joined_plan') {
      final planId = _activeTicketPlanId(map);
      if (planId.isNotEmpty && joinedPlanIds.contains(planId)) continue;
      if (planId.isNotEmpty) joinedPlanIds.add(planId);
      preferred.add(map);
    } else if (kind == 'public_activity') {
      preferred.add(map);
    } else if (kind == 'booking') {
      bookings.add(map);
    }
  }

  for (final map in bookings) {
    final planId = _activeTicketPlanId(map);
    if (planId.isNotEmpty) {
      if (joinedPlanIds.contains(planId)) continue;
      if (seenPlanBookingPlanIds.contains(planId)) continue;
      seenPlanBookingPlanIds.add(planId);
    }
    preferred.add(map);
  }

  preferred.sort((a, b) {
    final ta = activeActivityBookingSortTime(a);
    final tb = activeActivityBookingSortTime(b);
    if (ta == null && tb == null) return 0;
    if (ta == null) return 1;
    if (tb == null) return -1;
    return ta.compareTo(tb);
  });

  return preferred;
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

List<Map<String, dynamic>> pastPublicActivityTicketsFromRaw(
  List<dynamic> raw,
) {
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .where((map) {
        final kind =
            (map['ticketKind'] ?? map['ticket_kind'] ?? '').toString().trim();
        if (kind != 'public_activity') return false;
        if (isCancelledActivityBooking(map)) return false;
        return isPastFinishedActivityBooking(map);
      })
      .toList();
}

String _pastActivityBookingKey(Map<String, dynamic> map) {
  final kind =
      (map['ticketKind'] ?? map['ticket_kind'] ?? 'booking').toString().trim();
  if (kind == 'public_activity') {
    final listingId =
        (map['listingId'] ?? map['listing_id'] ?? '').toString().trim();
    if (listingId.isNotEmpty) return 'public:$listingId';
  }
  return (map['id'] ?? map['bookingId'] ?? map['booking_id'] ?? '')
      .toString()
      .trim();
}

List<Map<String, dynamic>> mergePastActivityBookingMaps(
  List<Map<String, dynamic>> primary,
  List<Map<String, dynamic>> supplemental,
) {
  final byKey = <String, Map<String, dynamic>>{};
  for (final map in [...primary, ...supplemental]) {
    final key = _pastActivityBookingKey(map);
    if (key.isEmpty) continue;
    byKey[key] = map;
  }
  return byKey.values.toList();
}

/// One row in the tickets feed (plan ticket or activity ticket).
class PastReservationFeedEntry {
  final DateTime? sortTime;
  final HostedPlan? plan;
  final Map<String, dynamic>? booking;
  final bool isActive;

  const PastReservationFeedEntry.plan({
    required this.plan,
    required this.sortTime,
    this.isActive = false,
  }) : booking = null;

  const PastReservationFeedEntry.activity({
    required this.booking,
    required this.sortTime,
    this.isActive = false,
  }) : plan = null;

  bool get isPlan => plan != null;
}

int _compareTicketFeedEntries(PastReservationFeedEntry a, PastReservationFeedEntry b) {
  if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
  final ta = a.sortTime;
  final tb = b.sortTime;
  if (ta == null && tb == null) return 0;
  if (ta == null) return 1;
  if (tb == null) return -1;
  if (a.isActive) return ta.compareTo(tb);
  return tb.compareTo(ta);
}

/// Active + past tickets for the Tickets tab (newest / soonest first within each group).
List<PastReservationFeedEntry> buildTicketsFeed({
  required List<HostedPlan> plans,
  required List<dynamic> rawBookings,
  List<dynamic> supplementalActivityRows = const [],
  List<dynamic> activeTicketRows = const [],
  bool includeActive = true,
}) {
  final entries = <PastReservationFeedEntry>[];
  final activePlanIds = <String>{};
  final activeActivityKeys = <String>{};

  if (includeActive) {
    for (final plan in plans) {
      if (!isActivePlanTicket(plan)) continue;
      activePlanIds.add(plan.id);
      entries.add(
        PastReservationFeedEntry.plan(
          plan: plan,
          sortTime: activePlanTicketSortTime(plan),
          isActive: true,
        ),
      );
    }

    for (final map in activeActivityTicketsFromRaw(activeTicketRows)) {
      final planId =
          (map['planId'] ?? map['plan_id'] ?? '').toString().trim();
      if (planId.isNotEmpty && activePlanIds.contains(planId)) continue;
      final key = _pastActivityBookingKey(map);
      if (key.isEmpty) continue;
      activeActivityKeys.add(key);
      entries.add(
        PastReservationFeedEntry.activity(
          booking: map,
          sortTime: activeActivityBookingSortTime(map),
          isActive: true,
        ),
      );
    }
  }

  for (final plan in plans) {
    if (!isPastFinishedPlanTicket(plan)) continue;
    entries.add(
      PastReservationFeedEntry.plan(
        plan: plan,
        sortTime: pastPlanTicketSortTime(plan),
        isActive: false,
      ),
    );
  }

  final activityMaps = mergePastActivityBookingMaps(
    pastDirectActivityBookingsFromRaw(rawBookings),
    pastPublicActivityTicketsFromRaw(supplementalActivityRows),
  );

  for (final map in activityMaps) {
    final key = _pastActivityBookingKey(map);
    if (key.isEmpty) continue;
    if (activeActivityKeys.contains(key)) continue;
    entries.add(
      PastReservationFeedEntry.activity(
        booking: map,
        sortTime: pastActivityBookingSortTime(map),
        isActive: false,
      ),
    );
  }

  entries.sort(_compareTicketFeedEntries);
  return entries;
}

/// Past-only feed (legacy helper).
List<PastReservationFeedEntry> buildPastReservationFeed({
  required List<HostedPlan> plans,
  required List<dynamic> rawBookings,
  List<dynamic> supplementalActivityRows = const [],
}) {
  return buildTicketsFeed(
    plans: plans,
    rawBookings: rawBookings,
    supplementalActivityRows: supplementalActivityRows,
    includeActive: false,
  );
}
