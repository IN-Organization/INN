import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:app/models/plan_models.dart';
import 'package:app/services/inn_api_service.dart';

class PlanService {
  final InnApiService _api = InnApiService();
  static const Duration _pollInterval = Duration(seconds: 8);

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
      // Backend may wrap plan in "data" or "plan"
      final data = (raw['data'] ?? raw['plan']) is Map<String, dynamic>
          ? Map<String, dynamic>.from((raw['data'] ?? raw['plan']) as Map)
          : raw;
      final idStr = data['id']?.toString() ?? id;
      return HostedPlan.fromMap(idStr, data);
    } catch (_) {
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

  /// Cancel a reservation (PATCH /api/bookings/:id). Only the user who booked can cancel.
  Future<Map<String, dynamic>> cancelBooking(String bookingId) async {
    return _api.cancelBooking(bookingId);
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

  /// Plans for user. First emit is immediate, then polls every [_pollInterval].
  /// Survives transient network errors: keeps last good list and retries on the next tick.
  Stream<List<HostedPlan>> streamHostedPlansForUser(String uid) async* {
    List<HostedPlan>? lastGood;

    Future<List<HostedPlan>> fetch() async {
      try {
        final res = await _api.getPlansByHost(uid);
        final list = _plansFromResponse(res);
        final out = list.where((p) => p.status != 'cancelled').toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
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

  Stream<List<HostedPlan>> streamPublicHostedPlans({String? excludeHostUid}) {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final res = await _api.getPublicPlans(excludeHostUserId: excludeHostUid);
      return _plansFromResponse(res);
    });
  }

  /// All public (discover) plans. Backend must return every plan where isPublic && status != 'cancelled', from any host.
  Stream<List<HostedPlan>> streamPublicHostedPlansSimple() {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final res = await _api.getPublicPlans();
      final list = _plansFromResponse(res);
      list.removeWhere((p) => p.status == 'cancelled');
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    });
  }

  List<HostedPlan> _plansFromResponse(Map<String, dynamic> res) {
    dynamic raw = res['items'] ?? res['plans'];
    if (raw == null && res['data'] != null) {
      final d = res['data'];
      if (d is List)
        raw = d;
      else if (d is Map) raw = (d as Map)['items'] ?? (d as Map)['plans'];
    }
    final items = (raw as List<dynamic>?) ?? [];
    return items.map((e) {
      final map = Map<String, dynamic>.from(e as Map);
      final id = map['id']?.toString() ?? '';
      return HostedPlan.fromMap(id, map);
    }).toList();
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

  Stream<List<PlanInvite>> streamInvitesForPlan(String hostedPlanId) {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final items = await _api.getInvitesForPlan(hostedPlanId);
      return items.map((e) {
        final map = Map<String, dynamic>.from(e as Map);
        final id = map['id'] as String? ?? '';
        return PlanInvite.fromMap(id, map);
      }).toList();
    });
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

  Stream<List<PlanJoinRequest>> streamJoinRequestsForPlan(String hostedPlanId) {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final items = await _api.getJoinRequestsForPlan(hostedPlanId);
      return items.map((e) {
        final map = Map<String, dynamic>.from(e as Map);
        final id = map['id'] as String? ?? '';
        return PlanJoinRequest.fromMap(id, map);
      }).toList();
    });
  }

  Future<void> approveJoinRequest(String requestId) async {
    await _api.approveJoinRequest(requestId);
  }

  Future<void> rejectJoinRequest(String requestId) async {
    await _api.rejectJoinRequest(requestId);
  }

  /// One-time count of hosted plans for a user (e.g. profile stats).
  Future<int> getHostedPlansCountForUser(String uid) async {
    try {
      final res = await _api.getHostedPlansCount(uid);
      return (res['count'] as num?)?.toInt() ?? 0;
    } catch (_) {
      return 0;
    }
  }

  static const String testHostUid = 'TEST_HOST_SEED';

  Future<int> seedTestPublicPlans() async {
    final templates = [
      PlanTemplate(
        title: 'Beach day at JBR',
        description:
            'Sun, sand and good vibes. Join us for a day at the beach.',
        tags: ['Outdoors', 'Beach', 'Food'],
        imageUrl:
            'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?w=800',
        activities: [
          const PlanActivity(
            name: 'Meet at JBR Beach',
            time: '10:00',
            endTime: '10:30',
            location: 'JBR Beach',
          ),
          const PlanActivity(
            name: 'Lunch at The Beach House',
            time: '13:00',
            endTime: '14:30',
            location: 'The Beach House',
          ),
        ],
      ),
      PlanTemplate(
        title: 'Downtown food crawl',
        description:
            'Try the best bites in Downtown Dubai. Walking tour included.',
        tags: ['Food', 'Downtown', 'Walking'],
        imageUrl:
            'https://images.unsplash.com/photo-1414235077428-338989a2e8c0?w=800',
        activities: [
          const PlanActivity(
            name: 'Start at Dubai Mall',
            time: '18:00',
            endTime: '18:30',
            location: 'Dubai Mall',
          ),
          const PlanActivity(
            name: 'Dinner at Zuma',
            time: '20:00',
            endTime: '22:00',
            location: 'Zuma Dubai',
          ),
        ],
      ),
      PlanTemplate(
        title: 'Weekend brunch & pool',
        description: 'Chill brunch followed by pool time. Limited spots.',
        tags: ['Brunch', 'Pool', 'Weekend'],
        imageUrl:
            'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=800',
        activities: [
          const PlanActivity(
            name: 'Brunch',
            time: '12:00',
            endTime: '15:00',
            location: 'TBD',
          ),
          const PlanActivity(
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
}
