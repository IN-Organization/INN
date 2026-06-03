import 'dart:async';

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:app/models/plan_models.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_offline_cache.dart';
import 'package:app/services/api_client.dart' show ApiException;
import 'package:app/user/utils/past_reservation_filters.dart';

class PlanService {
  final InnApiService _api = InnApiService();
  /// Host poll while My Plans tab is visible (reduces DB load vs 8s).
  static const Duration _pollInterval = Duration(seconds: 30);

  /// Bumped after a direct activity booking so screens listing activity bookings reload.
  static final ValueNotifier<int> activityBookingsRevision = ValueNotifier<int>(0);

  static const Duration _activeTicketsCacheTtl = Duration(seconds: 45);
  static const Duration _vendorBookingsCacheTtl = Duration(seconds: 30);
  static List<dynamic>? _vendorBookingsCache;
  static DateTime? _vendorBookingsCachedAt;
  static Future<List<dynamic>>? _vendorBookingsInFlight;
  static List<dynamic>? _activeTicketsCache;
  static DateTime? _activeTicketsCachedAt;
  static Future<List<dynamic>>? _activeTicketsInFlight;
  static int? _activeTicketCountCache;
  static DateTime? _activeTicketCountCachedAt;
  static Future<int>? _activeTicketCountInFlight;

  static void _invalidateActiveTicketsCache() {
    _activeTicketsCache = null;
    _activeTicketsCachedAt = null;
    _activeTicketsInFlight = null;
    _activeTicketCountCache = null;
    _activeTicketCountCachedAt = null;
    _activeTicketCountInFlight = null;
  }

  static void invalidateVendorBookingsCache() {
    _vendorBookingsCache = null;
    _vendorBookingsCachedAt = null;
    _vendorBookingsInFlight = null;
  }

  static void notifyActivityBookingsChanged() {
    unawaited(PlanOfflineCache.clearMyBookings());
    _invalidateActiveTicketsCache();
    activityBookingsRevision.value++;
  }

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
    return getHostedPlanWithOffline(id).then((r) => r.plan);
  }

  /// Network fetch with optional same-day offline fallback / persistence.
  Future<({HostedPlan? plan, bool fromOffline})> getHostedPlanWithOffline(
    String id,
  ) async {
    HostedPlan? cached;
    try {
      cached = await PlanOfflineCache.loadHostedPlan(id);
      if (cached != null && !PlanOfflineCache.isHostedPlanEventDay(cached)) {
        cached = null;
      }
    } catch (_) {
      cached = null;
    }

    try {
      final raw = await _api.getPlan(id);
      final root = Map<String, dynamic>.from(raw);
      final nested = root['data'] ?? root['plan'];
      final Map<String, dynamic> data = nested is Map
          ? Map<String, dynamic>.from(nested)
          : root;
      final idStr = data['id']?.toString() ?? id;
      final plan = HostedPlan.fromMap(idStr, data);
      if (plan != null) {
        if (PlanOfflineCache.isHostedPlanEventDay(plan)) {
          final vendors = await PlanOfflineCache.vendorsForHostedPlan(plan);
          await PlanOfflineCache.saveHostedPlan(plan, vendorsById: vendors);
        }
        return (plan: plan, fromOffline: false);
      }
      if (cached != null) {
        return (plan: cached, fromOffline: true);
      }
      return (plan: null, fromOffline: false);
    } catch (e, st) {
      debugPrint('[PlanService] getHostedPlan: $e\n$st');
      if (cached != null) {
        return (plan: cached, fromOffline: true);
      }
      return (plan: null, fromOffline: false);
    }
  }

  /// Reserve a slot (POST /api/bookings). Throws on 409 = slot already reserved.
  Future<Map<String, dynamic>> createBooking(String planActivityId) async {
    final res = await _api.createBooking(planActivityId);
    notifyActivityBookingsChanged();
    return res;
  }

  /// Single-vendor activity reservation (no plan). Throws on 409 if slot taken.
  Future<Map<String, dynamic>> createDirectVendorBooking({
    required String vendorId,
    required String vendorOfferingId,
    required String scheduledStartIso,
    String? scheduledEndIso,
    String paymentMethod = 'cash',
  }) async {
    final res = await _api.createDirectVendorBooking(
      vendorId: vendorId,
      vendorOfferingId: vendorOfferingId,
      scheduledStartIso: scheduledStartIso,
      scheduledEndIso: scheduledEndIso,
      paymentMethod: paymentMethod,
    );
    notifyActivityBookingsChanged();
    return res;
  }

  Future<Map<String, dynamic>> markDirectBookingPaymentPaid(String bookingId) async {
    final res = await _api.markDirectBookingPaymentPaid(bookingId);
    notifyActivityBookingsChanged();
    return res;
  }

  /// Call after hosting checkout (cash) so the plan appears under My Plans.
  Future<void> recordHostCashPayment(String planId, double amount,
      {String method = 'cash'}) async {
    await _api.recordHostCashPayment(planId, amount: amount, method: method);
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

  /// Vendor marks a booking checked in (POST /api/bookings/:id/check-in).
  Future<Map<String, dynamic>> vendorMarkBookingCheckedIn(String bookingId) async {
    final res = await _api.vendorMarkBookingCheckedIn(bookingId);
    invalidateVendorBookingsCache();
    return res;
  }

  /// Lightweight count for home visibility (GET /api/users/me/active-tickets/count).
  Future<int> getMyActiveTicketCount({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _activeTicketCountCache != null &&
        _activeTicketCountCachedAt != null &&
        DateTime.now().difference(_activeTicketCountCachedAt!) <
            _activeTicketsCacheTtl) {
      return _activeTicketCountCache!;
    }
    if (!forceRefresh && _activeTicketCountInFlight != null) {
      return _activeTicketCountInFlight!;
    }

    _activeTicketCountInFlight = _fetchMyActiveTicketCount().whenComplete(() {
      _activeTicketCountInFlight = null;
    });
    return _activeTicketCountInFlight!;
  }

  Future<int> _fetchMyActiveTicketCount() async {
    try {
      final count = await _api.getMyActiveTicketCount();
      _activeTicketCountCache = count;
      _activeTicketCountCachedAt = DateTime.now();
      return count;
    } on ApiException catch (e) {
      if (_shouldFallbackActiveTickets(e)) {
        final rows = await _activeTicketsFromBookingsOnly();
        final count = rows.length;
        _activeTicketCountCache = count;
        _activeTicketCountCachedAt = DateTime.now();
        return count;
      }
      rethrow;
    }
  }

  /// Upcoming active tickets: own bookings, accepted invites, accepted public activities.
  Future<List<dynamic>> getMyActiveTickets({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _activeTicketsCache != null &&
        _activeTicketsCachedAt != null &&
        DateTime.now().difference(_activeTicketsCachedAt!) <
            _activeTicketsCacheTtl) {
      return List<dynamic>.from(_activeTicketsCache!);
    }
    if (!forceRefresh && _activeTicketsInFlight != null) {
      return _activeTicketsInFlight!;
    }

    _activeTicketsInFlight = _fetchMyActiveTickets().whenComplete(() {
      _activeTicketsInFlight = null;
    });
    return _activeTicketsInFlight!;
  }

  Future<List<dynamic>> _fetchMyActiveTickets() async {
    try {
      final raw = await _api.getMyActiveTickets(summary: true);
      final rows = dedupeActiveTicketRows(
        raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
      );
      _activeTicketsCache = rows;
      _activeTicketsCachedAt = DateTime.now();
      _activeTicketCountCache = rows.length;
      _activeTicketCountCachedAt = DateTime.now();
      return rows;
    } on ApiException catch (e) {
      if (_shouldFallbackActiveTickets(e)) {
        final rows = await _activeTicketsFromBookingsOnly();
        _activeTicketsCache = rows;
        _activeTicketsCachedAt = DateTime.now();
        _activeTicketCountCache = rows.length;
        _activeTicketCountCachedAt = DateTime.now();
        return rows;
      }
      rethrow;
    }
  }

  /// Finished direct bookings + past public-activity join tickets.
  Future<List<dynamic>> getMyPastTickets() async {
    try {
      return await _api.getMyPastTickets();
    } on ApiException catch (e) {
      if (_shouldFallbackActiveTickets(e)) return [];
      rethrow;
    }
  }

  /// Tickets tab: one round trip when backend supports it; parallel fallback otherwise.
  Future<
      ({
        List<HostedPlan> hosted,
        List<HostedPlan> joined,
        List<dynamic> pastTickets,
        List<dynamic> activeTickets,
        int failedSources,
      })> loadTicketsFeedForUser(String uid) async {
    try {
      final feed = await _api.getMyTicketsFeed();
      return _parseTicketsFeedMap(feed, uid);
    } on ApiException catch (e) {
      if (!_shouldFallbackTicketsFeed(e)) rethrow;
    }

    var failedSources = 0;
    List<HostedPlan> hosted = const [];
    List<HostedPlan> joined = const [];
    List<dynamic> pastTickets = const [];
    List<dynamic> activeTickets = const [];

    await Future.wait([
      refreshHostedPlansForUser(uid).then((v) => hosted = v).catchError((_) {
        failedSources++;
        return <HostedPlan>[];
      }),
      refreshJoinedPlansForUser(uid).then((v) => joined = v).catchError((_) {
        failedSources++;
        return <HostedPlan>[];
      }),
      getMyPastTickets().then((v) => pastTickets = v).catchError((_) {
        failedSources++;
        return <dynamic>[];
      }),
      getMyActiveTickets(forceRefresh: true).then((v) => activeTickets = v).catchError((_) {
        failedSources++;
        return <dynamic>[];
      }),
    ]);

    return (
      hosted: hosted,
      joined: joined,
      pastTickets: pastTickets,
      activeTickets: activeTickets,
      failedSources: failedSources,
    );
  }

  ({
    List<HostedPlan> hosted,
    List<HostedPlan> joined,
    List<dynamic> pastTickets,
    List<dynamic> activeTickets,
    int failedSources,
  }) _parseTicketsFeedMap(Map<String, dynamic> feed, String uid) {
    List<HostedPlan> plansFrom(dynamic raw) {
      if (raw is! List) return const [];
      final out = <HostedPlan>[];
      for (final e in raw) {
        if (e is! Map) continue;
        try {
          final map = Map<String, dynamic>.from(e);
          final id = map['id']?.toString() ?? '';
          out.add(HostedPlan.fromMap(id, map));
        } catch (err, st) {
          debugPrint('[PlanService] skip bad plan in tickets feed: $err\n$st');
        }
      }
      return out.where((p) => p.status != 'cancelled').toList();
    }

    List<dynamic> listFrom(dynamic raw) =>
        raw is List ? List<dynamic>.from(raw) : const [];

    return (
      hosted: plansFrom(feed['hostedPlans'] ?? feed['hosted_plans']),
      joined: plansFrom(feed['joinedPlans'] ?? feed['joined_plans']),
      pastTickets: listFrom(feed['pastTickets'] ?? feed['past_tickets']),
      activeTickets: listFrom(feed['activeTickets'] ?? feed['active_tickets']),
      failedSources: 0,
    );
  }

  bool _shouldFallbackTicketsFeed(ApiException e) {
    if (e.statusCode == 404) return true;
    if (e.code == 'INVALID_JSON') return true;
    if (e.statusCode == 0) return true;
    if (e.statusCode >= 500 && e.statusCode < 600) return true;
    return e.statusCode == 502 ||
        e.statusCode == 503 ||
        e.statusCode == 504 ||
        e.statusCode == 408;
  }

  bool _shouldFallbackActiveTickets(ApiException e) =>
      _shouldFallbackTicketsFeed(e);

  Future<List<dynamic>> _activeTicketsFromBookingsOnly() async {
    try {
      final rows = await getMyBookings(preferOfflineFirst: false);
      return dedupeActiveTicketRows(
        rows
            .whereType<Map>()
            .map((m) => Map<String, dynamic>.from(m))
            .where(isActiveTicketEntry),
      );
    } catch (_) {
      return [];
    }
  }

  /// Current user's reservations (GET /api/users/me/bookings).
  Future<List<dynamic>> getMyBookings({bool preferOfflineFirst = false}) async {
    final stale = await PlanOfflineCache.loadMyBookings();
    if (preferOfflineFirst && stale.isNotEmpty) {
      unawaited(
        _refreshMyBookingsCache().catchError((Object _) {}),
      );
      return stale;
    }
    try {
      final fresh = await _api.getMyBookings();
      await PlanOfflineCache.saveMyBookings(fresh);
      return fresh;
    } on ApiException catch (e) {
      if (_shouldFallbackActiveTickets(e) && stale.isNotEmpty) {
        return stale;
      }
      if (_shouldFallbackActiveTickets(e)) return [];
      rethrow;
    }
  }

  Future<void> _refreshMyBookingsCache() async {
    final fresh = await _api.getMyBookings();
    await PlanOfflineCache.saveMyBookings(fresh);
  }

  /// Current vendor's reservations (GET /api/vendors/me/bookings).
  Future<List<dynamic>> getVendorBookings({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        _vendorBookingsCache != null &&
        _vendorBookingsCachedAt != null &&
        DateTime.now().difference(_vendorBookingsCachedAt!) <
            _vendorBookingsCacheTtl) {
      return List<dynamic>.from(_vendorBookingsCache!);
    }
    if (!forceRefresh && _vendorBookingsInFlight != null) {
      return _vendorBookingsInFlight!;
    }
    _vendorBookingsInFlight = _fetchVendorBookings().whenComplete(() {
      _vendorBookingsInFlight = null;
    });
    return _vendorBookingsInFlight!;
  }

  Future<List<dynamic>> _fetchVendorBookings() async {
    final fresh = await _api.getVendorBookings();
    _vendorBookingsCache = fresh;
    _vendorBookingsCachedAt = DateTime.now();
    return fresh;
  }

  Future<Map<String, dynamic>> createVendorExternalSlot({
    required DateTime scheduledStart,
    DateTime? scheduledEnd,
    String? note,
  }) async {
    final res = await _api.createVendorExternalSlot(
      scheduledStart: scheduledStart.toUtc().toIso8601String(),
      scheduledEnd: scheduledEnd?.toUtc().toIso8601String(),
      note: note,
    );
    invalidateVendorBookingsCache();
    return res;
  }

  Future<void> deleteVendorExternalSlot(String externalSlotId) async {
    await _api.deleteVendorExternalSlot(externalSlotId);
    invalidateVendorBookingsCache();
  }

  Future<void> submitVendorRating({
    required String vendorId,
    required int stars,
    String? comment,
    String? hostedPlanId,
    required String bookingId,
  }) async {
    await _api.submitVendorRating(
      vendorId: vendorId,
      stars: stars,
      comment: comment,
      hostedPlanId: hostedPlanId,
      bookingId: bookingId,
    );
    notifyActivityBookingsChanged();
  }

  /// One-shot load (same rules as stream poll). Use for pull-to-refresh; may throw.
  Future<List<HostedPlan>> refreshHostedPlansForUser(String uid) async {
    final res = await _api.getPlansByHost(uid);
    final list = _plansFromResponse(res);
    return list.where((p) => p.status != 'cancelled').toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// Paginated slice for My Plans (pass [limit] so the API returns [hasMore] / [nextOffset]).
  Future<({List<HostedPlan> items, bool hasMore, int nextOffset})>
      refreshHostedPlansPageForUser(
    String uid, {
    required int limit,
    required int offset,
  }) async {
    final res = await _api.getPlansByHost(
      uid,
      limit: limit,
      offset: offset,
    );
    final list = _plansFromResponse(res);
    final items = list.where((p) => p.status != 'cancelled').toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final hasMore = res['hasMore'] == true;
    final rawNext = res['nextOffset'];
    final nextOffset = rawNext is int
        ? rawNext
        : rawNext is num
            ? rawNext.toInt()
            : offset + items.length;
    return (items: items, hasMore: hasMore, nextOffset: nextOffset);
  }

  /// Plans the user joined via accepted private invite (GET /api/plans/joined).
  /// Paginates so older past tickets are not dropped by the default page size.
  Future<List<HostedPlan>> refreshJoinedPlansForUser(String uid) async {
    final all = <HostedPlan>[];
    var offset = 0;
    const limit = 100;
    while (true) {
      final res = await _api.getJoinedPlans(limit: limit, offset: offset);
      final list = _plansFromResponse(res);
      all.addAll(list.where((p) => p.status != 'cancelled'));
      if (res['hasMore'] != true) break;
      final rawNext = res['nextOffset'];
      offset = rawNext is int
          ? rawNext
          : rawNext is num
              ? rawNext.toInt()
              : offset + list.length;
      if (list.isEmpty) break;
    }
    all.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return all;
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
    /// Yields one event loop turn (and optional wall delay) before the first GET so
    /// callers can paint after a heavy plan fetch (e.g. hosted plan detail).
    Duration firstPollDelay = Duration.zero,
  }) async* {
    final go = shouldPoll ?? () => true;
    var pendingFirstDelay = firstPollDelay > Duration.zero;
    while (true) {
      while (!go()) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      if (pendingFirstDelay) {
        pendingFirstDelay = false;
        await Future<void>.delayed(firstPollDelay);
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
    if (status.toLowerCase() == 'accepted') {
      notifyActivityBookingsChanged();
    }
  }

  /// Pending private invite for [uid], if any (from GET /api/plans/:id/invites).
  Future<PlanInvite?> getPendingInviteForCurrentUser(
    String planId,
    String uid,
  ) async {
    final raw = await _api.getInvitesForPlan(planId);
    for (final e in raw) {
      if (e is! Map) continue;
      final m = Map<String, dynamic>.from(e);
      final id = m['id']?.toString() ?? '';
      final inv = PlanInvite.fromMap(id, m);
      if (inv.inviteeUid == uid &&
          inv.status.toLowerCase().trim() == 'pending') {
        return inv;
      }
    }
    return null;
  }

  Future<void> createJoinRequest({
    required String hostedPlanId,
    required String requesterUid,
    bool? isPublic,
  }) async {
    // Backend refuses join requests on private plans with 404 so outsiders can't
    // enumerate them. When the caller already knows the plan is private, avoid
    // the useless request entirely and surface a clear message.
    if (isPublic == false) {
      throw ApiException(
        statusCode: 403,
        code: 'FORBIDDEN',
        message: 'This plan is private. You need an invitation to join.',
      );
    }
    await _api.createJoinRequest(hostedPlanId);
  }

  /// See [streamInvitesForPlan] for [pollInterval].
  Stream<List<PlanJoinRequest>> streamJoinRequestsForPlan(
    String hostedPlanId, {
    bool Function()? shouldPoll,
    Duration pollInterval = _pollInterval,
    Duration firstPollDelay = Duration.zero,
  }) async* {
    final go = shouldPoll ?? () => true;
    var pendingFirstDelay = firstPollDelay > Duration.zero;
    while (true) {
      while (!go()) {
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
      if (pendingFirstDelay) {
        pendingFirstDelay = false;
        await Future<void>.delayed(firstPollDelay);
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
  static String? _myHostedSessionUid;
  static List<HostedPlan>? _myHostedSessionCache;
  /// Hosted-only rows (pagination); merged with [_myJoinedSessionCache] for the stream.
  static List<HostedPlan>? _myHostedOnlyAcc;
  static List<HostedPlan>? _myJoinedSessionCache;
  static final PlanService _myHostedSessionApi = PlanService();

  static List<HostedPlan> _mergeHostedAndJoinedSessions(
    List<HostedPlan> hosted,
    List<HostedPlan> joined,
  ) {
    final byId = <String, HostedPlan>{};
    for (final p in hosted) {
      byId[p.id] = p;
    }
    for (final p in joined) {
      byId.putIfAbsent(p.id, () => p);
    }
    final out = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }
  static bool _myPlansTabSelected = false;
  static bool _myPlansAppPaused = false;
  /// Ref-count: while > 0, My Plans initial fetch stays paused (e.g. hosted plan detail on top).
  static int _myPlansHostedDetailOverlayCount = 0;
  static const int _myHostedSessionPageSize = 50;
  static bool _myHostedSessionHasMore = false;
  static int _myHostedSessionNextOffset = 0;
  static bool _myHostedLoadMoreInFlight = false;
  /// One automatic list fetch per [bindMyHostedPlansSession] when the tab first becomes eligible (not on every tab revisit).
  static bool _myHostedSessionDidInitialFetch = false;

  /// Whether more hosted plans exist beyond the current [myHostedPlansSessionCache] (paginated list).
  static bool get myHostedPlansSessionHasMore => _myHostedSessionHasMore;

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

  /// Start or replace the hosted-plans session for this host. Call from user shell [initState].
  /// Fetches the first page when the My Plans tab is visible (no periodic polling).
  static void bindMyHostedPlansSession(String hostUid) {
    if (_myHostedSessionUid == hostUid && _myHostedSessionCtrl != null) {
      return;
    }
    unbindMyHostedPlansSession();
    _myHostedSessionUid = hostUid;
    _myHostedSessionCtrl = StreamController<List<HostedPlan>>.broadcast();
    _applyMyHostedPlansPauseState();
  }

  /// Pause/resume when app is backgrounded; otherwise follow My Plans tab visibility.
  static void setMyHostedPlansAppPaused(bool appPaused) {
    _myPlansAppPaused = appPaused;
    if (!appPaused) {
      _retryInitialHostedPlansFetchIfNeeded();
    }
    _applyMyHostedPlansPauseState();
  }

  /// When the user leaves or returns to the My Plans tab (one-shot fetch on first visible).
  static void setMyHostedPlansTabVisible(bool tabSelected) {
    _myPlansTabSelected = tabSelected;
    if (tabSelected) {
      _retryInitialHostedPlansFetchIfNeeded();
    }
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
    _retryInitialHostedPlansFetchIfNeeded();
    _applyMyHostedPlansPauseState();
  }

  static bool _myHostedPlansShouldPoll() {
    return !_myPlansAppPaused &&
        _myPlansTabSelected &&
        _myPlansHostedDetailOverlayCount <= 0;
  }

  /// A prior initial fetch may have been skipped (tab left, overlay, app pause)
  /// before any data reached the stream — allow one more automatic load.
  static void _retryInitialHostedPlansFetchIfNeeded() {
    if (_myHostedSessionCache != null) return;
    if (!_myHostedPlansShouldPoll()) return;
    _myHostedSessionDidInitialFetch = false;
  }

  static Future<void> _pollMyHostedSessionOnce() async {
    final uid = _myHostedSessionUid;
    final ctrl = _myHostedSessionCtrl;
    if (uid == null || ctrl == null || ctrl.isClosed) return;
    if (!_myHostedPlansShouldPoll()) return;
    if (_myHostedSessionDidInitialFetch) return;
    _myHostedSessionDidInitialFetch = true;
    try {
      final page = await _myHostedSessionApi.refreshHostedPlansPageForUser(
        uid,
        limit: _myHostedSessionPageSize,
        offset: 0,
      );
      _myHostedOnlyAcc = page.items;
      _myHostedSessionHasMore = page.hasMore;
      _myHostedSessionNextOffset = page.nextOffset;
      try {
        _myJoinedSessionCache =
            await _myHostedSessionApi.refreshJoinedPlansForUser(uid);
      } catch (_) {
        _myJoinedSessionCache ??= [];
      }
      final merged = _mergeHostedAndJoinedSessions(
        _myHostedOnlyAcc ?? [],
        _myJoinedSessionCache ?? [],
      );
      _myHostedSessionCache = merged;
      if (!ctrl.isClosed) ctrl.add(merged);
    } catch (e, st) {
      if (!ctrl.isClosed) ctrl.addError(e, st);
    }
  }

  static void _applyMyHostedPlansPauseState() {
    final ctrl = _myHostedSessionCtrl;
    if (ctrl == null) return;

    if (!_myHostedPlansShouldPoll()) {
      return;
    }

    if (_myHostedSessionDidInitialFetch) {
      return;
    }
    unawaited(_pollMyHostedSessionOnce());
  }

  /// Pull-to-refresh on My Plans: reloads the first page (user explicitly asked).
  static Future<void> refreshMyHostedPlansSession() async {
    final uid = _myHostedSessionUid;
    final ctrl = _myHostedSessionCtrl;
    if (uid == null || ctrl == null || ctrl.isClosed) return;
    try {
      final page = await _myHostedSessionApi.refreshHostedPlansPageForUser(
        uid,
        limit: _myHostedSessionPageSize,
        offset: 0,
      );
      _myHostedOnlyAcc = page.items;
      _myHostedSessionHasMore = page.hasMore;
      _myHostedSessionNextOffset = page.nextOffset;
      try {
        _myJoinedSessionCache =
            await _myHostedSessionApi.refreshJoinedPlansForUser(uid);
      } catch (_) {
        _myJoinedSessionCache ??= [];
      }
      final merged = _mergeHostedAndJoinedSessions(
        _myHostedOnlyAcc ?? [],
        _myJoinedSessionCache ?? [],
      );
      _myHostedSessionCache = merged;
      ctrl.add(merged);
    } catch (e, st) {
      ctrl.addError(e, st);
    }
  }

  /// Append next page when the user scrolls near the end of the list.
  static Future<void> loadMoreMyHostedPlansSession() async {
    final uid = _myHostedSessionUid;
    final ctrl = _myHostedSessionCtrl;
    if (uid == null ||
        ctrl == null ||
        ctrl.isClosed ||
        !_myHostedSessionHasMore ||
        _myHostedLoadMoreInFlight) {
      return;
    }
    _myHostedLoadMoreInFlight = true;
    try {
      final page = await _myHostedSessionApi.refreshHostedPlansPageForUser(
        uid,
        limit: _myHostedSessionPageSize,
        offset: _myHostedSessionNextOffset,
      );
      final hostedAcc = _myHostedOnlyAcc ?? [];
      final seen = <String>{for (final p in hostedAcc) p.id};
      final appended = [...hostedAcc];
      for (final p in page.items) {
        if (seen.add(p.id)) appended.add(p);
      }
      _myHostedOnlyAcc = appended;
      _myHostedSessionHasMore = page.hasMore;
      _myHostedSessionNextOffset = page.nextOffset;
      final merged = _mergeHostedAndJoinedSessions(
        _myHostedOnlyAcc ?? [],
        _myJoinedSessionCache ?? [],
      );
      _myHostedSessionCache = merged;
      if (!ctrl.isClosed) ctrl.add(merged);
    } catch (e, st) {
      if (!ctrl.isClosed) ctrl.addError(e, st);
    } finally {
      _myHostedLoadMoreInFlight = false;
    }
  }

  /// Call when the main user shell is disposed (e.g. logout / leave user home).
  static void unbindMyHostedPlansSession() {
    _myHostedSessionCtrl?.close();
    _myHostedSessionCtrl = null;
    _myHostedSessionUid = null;
    _myHostedSessionCache = null;
    _myHostedOnlyAcc = null;
    _myJoinedSessionCache = null;
    _myPlansTabSelected = false;
    _myPlansAppPaused = false;
    _myPlansHostedDetailOverlayCount = 0;
    _myHostedSessionHasMore = false;
    _myHostedSessionNextOffset = 0;
    _myHostedLoadMoreInFlight = false;
    _myHostedSessionDidInitialFetch = false;
  }
}
