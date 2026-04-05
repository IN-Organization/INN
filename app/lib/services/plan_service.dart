import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:app/models/plan_models.dart';
import 'package:app/services/inn_api_service.dart';

class PlanService {
  final InnApiService _api = InnApiService();
  /// Host poll while My Plans tab is visible (reduces DB load vs 8s).
  static const Duration _pollInterval = Duration(seconds: 30);

  Future<String> createHostedPlan({
    required String hostUid,
    required PlanTemplate template,
    required bool isPublic,
    int? maxParticipants,
    String? scheduledDate,
    Map<String, String>? activityTimes,
    String? status,
  }) async {
    final body = <String, dynamic>{
      'hostUid': hostUid,
      'template': template.toMap(),
      'isPublic': isPublic,
      if (maxParticipants != null) 'maxParticipants': maxParticipants,
      if (scheduledDate != null) 'scheduledDate': scheduledDate,
      if (activityTimes != null) 'activityTimes': activityTimes,
      'status': status ?? 'published',
    };
    final res = await _api.createPlan(body);
    return res['id'] as String? ?? res['planId'] as String? ?? '';
  }

  Future<void> updateHostedPlan(
    String id, {
    int? maxParticipants,
    String? scheduledDate,
    Map<String, String>? activityTimes,
    String? status,
  }) async {
    final data = <String, dynamic>{};
    if (maxParticipants != null) data['maxParticipants'] = maxParticipants;
    if (scheduledDate != null) data['scheduledDate'] = scheduledDate;
    if (activityTimes != null) data['activityTimes'] = activityTimes;
    if (status != null) data['status'] = status;
    if (data.isEmpty) return;
    await _api.updatePlan(id, data);
  }

  Future<void> cancelHostedPlan(String id) async {
    await updateHostedPlan(id, status: 'cancelled');
  }

  Future<HostedPlan?> getHostedPlan(String id) async {
    try {
      final raw = await _api.getPlan(id);
      final root = Map<String, dynamic>.from(raw);
      // Backend may wrap plan in "data" or "plan" (any Map subtype from JSON).
      final nested = root['data'] ?? root['plan'];
      final Map<String, dynamic> data = nested is Map
          ? Map<String, dynamic>.from(nested)
          : root;
      final idStr = data['id']?.toString() ?? id;
      return HostedPlan.fromMap(idStr, data);
    } catch (e, st) {
      debugPrint('[PlanService] getHostedPlan: $e\n$st');
      return null;
    }
  }

  /// Reserve a slot (POST /api/bookings). Throws on 409 = slot already reserved.
  Future<Map<String, dynamic>> createBooking(String planActivityId) async {
    return _api.createBooking(planActivityId);
  }

  /// Call after hosting checkout (cash) so the plan appears under My Plans.
  Future<void> recordHostCashPayment(String planId, double amount) async {
    await _api.recordHostCashPayment(planId, amount: amount);
  }

  /// Server applies the same rules as POST /api/plans (expiry + single published plan).
  Future<({bool canHostNew, String? blockingPlanId})> getHostingStatus(
      String hostUid) async {
    final raw = await _api.getHostingStatus(hostUid);
    final can = raw['canHostNew'] == true ||
        raw['can_host_new'] == true ||
        raw['canHostNew'] == 1;
    final bid = raw['blockingPlanId']?.toString() ??
        raw['blocking_plan_id']?.toString();
    return (canHostNew: can, blockingPlanId: bid);
  }

  /// Cancel a reservation (PATCH /api/bookings/:id). Only the user who booked can cancel.
  Future<Map<String, dynamic>> cancelBooking(String bookingId) async {
    return _api.cancelBooking(bookingId);
  }

  /// Vendor marks a booking checked in (POST /api/bookings/:id/check-in).
  Future<Map<String, dynamic>> vendorMarkBookingCheckedIn(String bookingId) async {
    return _api.vendorMarkBookingCheckedIn(bookingId);
  }

  /// Current user's reservations (GET /api/users/me/bookings).
  Future<List<dynamic>> getMyBookings() async {
    return _api.getMyBookings();
  }

  /// Current vendor's reservations (GET /api/vendors/me/bookings).
  Future<List<dynamic>> getVendorBookings() async {
    return _api.getVendorBookings();
  }

  Future<Map<String, dynamic>> createVendorExternalSlot({
    required DateTime scheduledStart,
    DateTime? scheduledEnd,
    String? note,
  }) async {
    return _api.createVendorExternalSlot(
      scheduledStart: scheduledStart.toUtc().toIso8601String(),
      scheduledEnd: scheduledEnd?.toUtc().toIso8601String(),
      note: note,
    );
  }

  Future<void> deleteVendorExternalSlot(String externalSlotId) async {
    await _api.deleteVendorExternalSlot(externalSlotId);
  }

  /// One-shot load (same rules as stream poll). Use for pull-to-refresh; may throw.
  Future<List<HostedPlan>> refreshHostedPlansForUser(String uid) async {
    final res = await _api.getPlansByHost(uid);
    final list = _plansFromResponse(res);
    return list.where((p) => p.status != 'cancelled').toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Plans for user. First emit is immediate, then polls every [_pollInterval].
  /// Survives transient network errors: keeps last good list and retries on the next tick.
  Stream<List<HostedPlan>> streamHostedPlansForUser(String uid) async* {
    List<HostedPlan>? lastGood;

    Future<List<HostedPlan>> fetch() async {
      try {
        final out = await refreshHostedPlansForUser(uid);
        lastGood = out;
        return out;
      } catch (e) {
        debugPrint('[PlanService] getPlansByHost: $e');
        if (lastGood != null) return lastGood!;
        // First load failed even after API retries — keep stream alive; recover on next poll.
        return [];
      }
    }

    yield await fetch();
    await for (final _ in Stream.periodic(_pollInterval)) {
      yield await fetch();
    }
  }

  List<HostedPlan> _plansFromResponse(Map<String, dynamic> res) {
    dynamic raw = res['items'] ?? res['plans'];
    if (raw == null && res['data'] != null) {
      final d = res['data'];
      if (d is List) {
        raw = d;
      } else if (d is Map) {
        raw = d['items'] ?? d['plans'];
      }
    }
    final items = (raw as List<dynamic>?) ?? [];
    final out = <HostedPlan>[];
    for (final e in items) {
      if (e is! Map) continue;
      try {
        final map = Map<String, dynamic>.from(e);
        final id = map['id']?.toString() ?? '';
        out.add(HostedPlan.fromMap(id, map));
      } catch (err, st) {
        debugPrint('[PlanService] skip bad plan row: $err\n$st');
      }
    }
    return out;
  }

  Future<PlanJoinRequest?> getMyJoinRequest({
    required String hostedPlanId,
    required String requesterUid,
  }) async {
    final data = await _api.getMyJoinRequest(hostedPlanId);
    if (data == null || data.isEmpty) return null;
    final id = data['id'] as String? ?? '${hostedPlanId}_$requesterUid';
    return PlanJoinRequest.fromMap(id, data);
  }

  Future<void> createInvites({
    required String hostedPlanId,
    required String inviterUid,
    required List<String> inviteeUids,
  }) async {
    await _api.createInvites(hostedPlanId, inviteeUids);
  }

  /// When [shouldPoll] is false (e.g. route covered), waits without hitting the API.
  ///
  /// [pollInterval] defaults to [_pollInterval]; use a longer value on screens that
  /// also poll the plan document (e.g. hosted plan detail) to cut duplicate DB load.
  Stream<List<PlanInvite>> streamInvitesForPlan(
    String hostedPlanId, {
    bool Function()? shouldPoll,
    Duration pollInterval = _pollInterval,
  }) async* {
    final go = shouldPoll ?? () => true;
    while (true) {
      while (!go()) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      final items = await _api.getInvitesForPlan(hostedPlanId);
      final out = <PlanInvite>[];
      for (final e in items) {
        if (e is! Map) continue;
        try {
          final map = Map<String, dynamic>.from(e);
          final id = map['id']?.toString() ?? '';
          out.add(PlanInvite.fromMap(id, map));
        } catch (err, st) {
          debugPrint('[PlanService] skip invite row: $err\n$st');
        }
      }
      yield out;
      await Future<void>.delayed(pollInterval);
    }
  }

  Future<void> respondToInvite(String inviteId, String status) async {
    await _api.respondToInvite(inviteId, status);
  }

  Future<void> createJoinRequest({
    required String hostedPlanId,
    required String requesterUid,
  }) async {
    await _api.createJoinRequest(hostedPlanId);
  }

  /// See [streamInvitesForPlan] for [pollInterval].
  Stream<List<PlanJoinRequest>> streamJoinRequestsForPlan(
    String hostedPlanId, {
    bool Function()? shouldPoll,
    Duration pollInterval = _pollInterval,
  }) async* {
    final go = shouldPoll ?? () => true;
    while (true) {
      while (!go()) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      final items = await _api.getJoinRequestsForPlan(hostedPlanId);
      final out = <PlanJoinRequest>[];
      for (final e in items) {
        if (e is! Map) continue;
        try {
          final map = Map<String, dynamic>.from(e);
          final id = map['id']?.toString() ?? '';
          out.add(PlanJoinRequest.fromMap(id, map));
        } catch (err, st) {
          debugPrint('[PlanService] skip join request row: $err\n$st');
        }
      }
      yield out;
      await Future<void>.delayed(pollInterval);
    }
  }

  Future<void> approveJoinRequest(String requestId) async {
    await _api.approveJoinRequest(requestId);
  }

  Future<void> rejectJoinRequest(String requestId) async {
    await _api.rejectJoinRequest(requestId);
  }

  static const String testHostUid = 'TEST_HOST_SEED';

  Future<int> seedTestPublicPlans() async {
    final templates = [
      const PlanTemplate(
        title: 'Beach day at JBR',
        description:
            'Sun, sand and good vibes. Join us for a day at the beach.',
        tags: ['Outdoors', 'Beach', 'Food'],
        imageUrl:
            'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=800',
        activities: [
          PlanActivity(
            name: 'Meet at JBR Beach',
            time: '10:00',
            endTime: '10:30',
            location: 'JBR Beach',
          ),
          PlanActivity(
            name: 'Lunch at The Beach House',
            time: '13:00',
            endTime: '14:30',
            location: 'The Beach House',
          ),
        ],
      ),
      const PlanTemplate(
        title: 'Downtown food crawl',
        description:
            'Try the best bites in Downtown Dubai. Walking tour included.',
        tags: ['Food', 'Downtown', 'Walking'],
        imageUrl:
            'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=800',
        activities: [
          PlanActivity(
            name: 'Start at Dubai Mall',
            time: '18:00',
            endTime: '18:30',
            location: 'Dubai Mall',
          ),
          PlanActivity(
            name: 'Dinner at Zuma',
            time: '20:00',
            endTime: '22:00',
            location: 'Zuma Dubai',
          ),
        ],
      ),
      const PlanTemplate(
        title: 'Weekend brunch & pool',
        description: 'Chill brunch followed by pool time. Limited spots.',
        tags: ['Brunch', 'Pool', 'Weekend'],
        imageUrl:
            'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=800',
        activities: [
          PlanActivity(
            name: 'Brunch',
            time: '12:00',
            endTime: '15:00',
            location: 'TBD',
          ),
          PlanActivity(
            name: 'Pool',
            time: '15:30',
            endTime: '18:00',
            location: 'Pool area',
          ),
        ],
      ),
    ];

    int created = 0;
    for (final template in templates) {
      await createHostedPlan(
        hostUid: testHostUid,
        template: template,
        isPublic: true,
        maxParticipants: 8,
        scheduledDate: 'This weekend',
        status: 'published',
      );
      created++;
    }
    return created;
  }

  // ─── Shared session: "My Plans" tab only (not home banners/curated) ─────

  static StreamController<List<HostedPlan>>? _myHostedSessionCtrl;
  static Timer? _myHostedSessionTimer;
  static String? _myHostedSessionUid;
  static List<HostedPlan>? _myHostedSessionCache;
  static final PlanService _myHostedSessionApi = PlanService();
  static bool _myPlansTabSelected = false;
  static bool _myPlansAppPaused = false;
  /// Ref-count: while > 0, My Plans list poller stays paused (e.g. hosted plan detail on top).
  static int _myPlansHostedDetailOverlayCount = 0;

  /// Stream for [UserPlansScreen]. Requires [bindMyHostedPlansSession] first (from main shell).
  static Stream<List<HostedPlan>> get myHostedPlansSessionStream {
    final c = _myHostedSessionCtrl;
    if (c == null) {
      throw StateError(
        'Call PlanService.bindMyHostedPlansSession before UserPlansScreen builds.',
      );
    }
    return c.stream;
  }

  static List<HostedPlan>? get myHostedPlansSessionCache =>
      _myHostedSessionCache;

  /// Start or replace the hosted-plans poller for this host. Call from user shell [initState].
  static void bindMyHostedPlansSession(String hostUid) {
    if (_myHostedSessionUid == hostUid && _myHostedSessionCtrl != null) {
      return;
    }
    unbindMyHostedPlansSession();
    _myHostedSessionUid = hostUid;
    _myHostedSessionCtrl = StreamController<List<HostedPlan>>.broadcast();
    // Timer-based polling only when My Plans tab is visible (see [_applyMyHostedPlansPauseState]).
    // Avoids [StreamSubscription.pause] on async* + Stream.periodic: the generator still ran
    // [fetch] on each tick before the yield could block, so GET /plans?hostUserId kept firing.
    _applyMyHostedPlansPauseState();
  }

  /// Pause polling when app is backgrounded; otherwise follow My Plans tab visibility.
  static void setMyHostedPlansAppPaused(bool appPaused) {
    _myPlansAppPaused = appPaused;
    _applyMyHostedPlansPauseState();
  }

  /// Pause/resume polling when the user leaves or returns to the My Plans tab.
  static void setMyHostedPlansTabVisible(bool tabSelected) {
    _myPlansTabSelected = tabSelected;
    _applyMyHostedPlansPauseState();
  }

  /// Call from [HostedPlanDetailScreen.initState] (balance with [endHostedPlanDetailOverlay] in dispose).
  static void beginHostedPlanDetailOverlay() {
    _myPlansHostedDetailOverlayCount += 1;
    _applyMyHostedPlansPauseState();
  }

  /// Call from [HostedPlanDetailScreen.dispose].
  static void endHostedPlanDetailOverlay() {
    if (_myPlansHostedDetailOverlayCount > 0) {
      _myPlansHostedDetailOverlayCount -= 1;
    }
    _applyMyHostedPlansPauseState();
  }

  static bool _myHostedPlansShouldPoll() {
    return !_myPlansAppPaused &&
        _myPlansTabSelected &&
        _myPlansHostedDetailOverlayCount <= 0;
  }

  static Future<void> _pollMyHostedSessionOnce() async {
    final uid = _myHostedSessionUid;
    final ctrl = _myHostedSessionCtrl;
    if (uid == null || ctrl == null || ctrl.isClosed) return;
    if (!_myHostedPlansShouldPoll()) return;
    try {
      final plans = await _myHostedSessionApi.refreshHostedPlansForUser(uid);
      _myHostedSessionCache = plans;
      if (!ctrl.isClosed) ctrl.add(plans);
    } catch (e, st) {
      if (!ctrl.isClosed) ctrl.addError(e, st);
    }
  }

  static void _applyMyHostedPlansPauseState() {
    final ctrl = _myHostedSessionCtrl;
    if (ctrl == null) return;

    _myHostedSessionTimer?.cancel();
    _myHostedSessionTimer = null;

    if (!_myHostedPlansShouldPoll()) {
      return;
    }

    unawaited(_pollMyHostedSessionOnce());
    _myHostedSessionTimer = Timer.periodic(_pollInterval, (_) {
      unawaited(_pollMyHostedSessionOnce());
    });
  }

  /// Pull-to-refresh on My Plans: always fetches (user explicitly asked).
  static Future<void> refreshMyHostedPlansSession() async {
    final uid = _myHostedSessionUid;
    final ctrl = _myHostedSessionCtrl;
    if (uid == null || ctrl == null || ctrl.isClosed) return;
    try {
      final plans = await _myHostedSessionApi.refreshHostedPlansForUser(uid);
      _myHostedSessionCache = plans;
      ctrl.add(plans);
    } catch (e, st) {
      ctrl.addError(e, st);
    }
  }

  /// Call when the main user shell is disposed (e.g. logout / leave user home).
  static void unbindMyHostedPlansSession() {
    _myHostedSessionTimer?.cancel();
    _myHostedSessionTimer = null;
    _myHostedSessionCtrl?.close();
    _myHostedSessionCtrl = null;
    _myHostedSessionUid = null;
    _myHostedSessionCache = null;
    _myPlansTabSelected = false;
    _myPlansAppPaused = false;
    _myPlansHostedDetailOverlayCount = 0;
  }
}
