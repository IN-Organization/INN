import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:app/models/plan_models.dart';

class PlanService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ─── Hosted plans ─────────────────────────────────────────────────────

  Future<String> createHostedPlan({
    required String hostUid,
    required PlanTemplate template,
    required bool isPublic,
    int? maxParticipants,
    String? scheduledDate,
    Map<String, String>? activityTimes,
    String? status,
  }) async {
    final ref = _firestore.collection('hosted_plans').doc();
    final plan = HostedPlan(
      id: ref.id,
      hostUid: hostUid,
      template: template,
      isPublic: isPublic,
      maxParticipants: maxParticipants,
      scheduledDate: scheduledDate,
      activityTimes: activityTimes,
      status: status ?? 'published',
      createdAt: DateTime.now(),
    );
    await ref.set(plan.toMap());
    return ref.id;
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
    await _firestore.collection('hosted_plans').doc(id).update(data);
  }

  /// Mark a hosted plan as cancelled (host only). Cancelled plans are hidden from lists.
  Future<void> cancelHostedPlan(String id) async {
    await updateHostedPlan(id, status: 'cancelled');
  }

  Future<HostedPlan?> getHostedPlan(String id) async {
    final doc = await _firestore.collection('hosted_plans').doc(id).get();
    if (!doc.exists) return null;
    return HostedPlan.fromMap(doc.id, doc.data()!);
  }

  /// My hosted plans (no orderBy in query to avoid composite index; sort in Dart).
  Stream<List<HostedPlan>> streamHostedPlansForUser(String uid) {
    return _firestore
        .collection('hosted_plans')
        .where('hostUid', isEqualTo: uid)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => HostedPlan.fromMap(d.id, d.data()))
              .where((p) => p.status != 'cancelled')
              .toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  /// Public plans (discover): isPublic true, published, optionally exclude one host.
  Stream<List<HostedPlan>> streamPublicHostedPlans({String? excludeHostUid}) {
    var query = _firestore
        .collection('hosted_plans')
        .where('isPublic', isEqualTo: true)
        .where('status', isEqualTo: 'published');
    if (excludeHostUid != null) {
      query = query.where('hostUid', isNotEqualTo: excludeHostUid);
    }
    return query
        .orderBy('hostUid')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => HostedPlan.fromMap(d.id, d.data()))
            .toList());
  }

  /// Public plans: no orderBy in query to avoid composite index; filter & sort in Dart.
  Stream<List<HostedPlan>> streamPublicHostedPlansSimple() {
    return _firestore
        .collection('hosted_plans')
        .where('isPublic', isEqualTo: true)
        .snapshots()
        .map((snap) {
          final list = snap.docs
              .map((d) => HostedPlan.fromMap(d.id, d.data()))
              .where((p) => p.status == 'published')
              .toList();
          list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return list;
        });
  }

  /// Current user's join request for a public plan (if any).
  Future<PlanJoinRequest?> getMyJoinRequest({
    required String hostedPlanId,
    required String requesterUid,
  }) async {
    final id = '${hostedPlanId}_$requesterUid';
    final doc = await _firestore.collection('plan_join_requests').doc(id).get();
    if (!doc.exists) return null;
    return PlanJoinRequest.fromMap(doc.id, doc.data()!);
  }

  // ─── Private invites ──────────────────────────────────────────────────

  Future<void> createInvites({
    required String hostedPlanId,
    required String inviterUid,
    required List<String> inviteeUids,
  }) async {
    final batch = _firestore.batch();
    for (final uid in inviteeUids) {
      final ref = _firestore
          .collection('plan_invites')
          .doc('${hostedPlanId}_$uid');
      batch.set(ref, {
        'hostedPlanId': hostedPlanId,
        'inviterUid': inviterUid,
        'inviteeUid': uid,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Stream<List<PlanInvite>> streamInvitesForPlan(String hostedPlanId) {
    return _firestore
        .collection('plan_invites')
        .where('hostedPlanId', isEqualTo: hostedPlanId)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => PlanInvite.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> respondToInvite(String inviteId, String status) async {
    await _firestore.collection('plan_invites').doc(inviteId).update({
      'status': status,
      'respondedAt': FieldValue.serverTimestamp(),
    });
  }

  // ─── Public join requests ────────────────────────────────────────────

  Future<void> createJoinRequest({
    required String hostedPlanId,
    required String requesterUid,
  }) async {
    final id = '${hostedPlanId}_$requesterUid';
    await _firestore.collection('plan_join_requests').doc(id).set({
      'hostedPlanId': hostedPlanId,
      'requesterUid': requesterUid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<List<PlanJoinRequest>> streamJoinRequestsForPlan(String hostedPlanId) {
    return _firestore
        .collection('plan_join_requests')
        .where('hostedPlanId', isEqualTo: hostedPlanId)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => PlanJoinRequest.fromMap(d.id, d.data()))
            .toList());
  }

  Future<void> approveJoinRequest(String requestId) async {
    await _firestore.collection('plan_join_requests').doc(requestId).update({
      'status': 'approved',
    });
  }

  Future<void> rejectJoinRequest(String requestId) async {
    await _firestore.collection('plan_join_requests').doc(requestId).update({
      'status': 'rejected',
    });
  }

  /// Seed a few public plans as if hosted by someone else (for testing).
  static const String testHostUid = 'TEST_HOST_SEED';

  Future<int> seedTestPublicPlans() async {
    final templates = [
      PlanTemplate(
        title: 'Beach day at JBR',
        description:
            'Sun, sand and good vibes. We\'ll meet at the beach, grab lunch and maybe try some water sports.',
        tags: ['Outdoors', 'Beach', 'Food'],
        imageUrl: '',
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
            'Try the best bites in Downtown Dubai. Walking tour with 4 stops.',
        tags: ['Food', 'Downtown', 'Walking'],
        imageUrl: '',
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
        description: 'Chill brunch followed by pool time. Max 8 people.',
        tags: ['Brunch', 'Pool', 'Weekend'],
        imageUrl: '',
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
