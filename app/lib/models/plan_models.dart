/// Snapshot of plan info when hosting (from detail or questionnaire).
class PlanTemplate {
  final String title;
  final String description;
  final List<String> tags;
  final String imageUrl;
  final List<PlanActivity> activities;

  const PlanTemplate({
    required this.title,
    required this.description,
    required this.tags,
    required this.imageUrl,
    required this.activities,
  });

  Map<String, dynamic> toMap() => {
        'title': title,
        'description': description,
        'tags': tags,
        'imageUrl': imageUrl,
        'activities': activities.map((a) => a.toMap()).toList(),
      };

  static PlanTemplate fromMap(Map<String, dynamic> map) {
    final acts = (map['activities'] as List<dynamic>?)
            ?.map((e) => PlanActivity.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList() ??
        [];
    return PlanTemplate(
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      tags: List<String>.from(map['tags'] as List? ?? []),
      imageUrl: map['imageUrl'] as String? ?? '',
      activities: acts,
    );
  }
}

class PlanActivity {
  /// Activity UUID from backend (for reserve/cancel).
  final String? id;
  final String name;
  final String time;
  final String endTime;
  final String location;
  final String? description;
  final String? imageUrl;
  final bool needsReservation;
  /// Current user's booking id, if any.
  final String? bookingId;
  /// 'pending' | 'confirmed' | 'cancelled'
  final String? bookingStatus;

  const PlanActivity({
    this.id,
    required this.name,
    required this.time,
    required this.endTime,
    required this.location,
    this.description,
    this.imageUrl,
    this.needsReservation = false,
    this.bookingId,
    this.bookingStatus,
  });

  Map<String, dynamic> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'time': time,
        'endTime': endTime,
        'location': location,
        'description': description,
        'imageUrl': imageUrl,
        'needsReservation': needsReservation,
        if (bookingId != null) 'bookingId': bookingId,
        if (bookingStatus != null) 'bookingStatus': bookingStatus,
      };

  static PlanActivity fromMap(Map<String, dynamic> map) {
    final idVal = map['id'];
    final bookingIdVal = map['bookingId'] ?? map['booking_id'];
    final bookingStatusVal = map['bookingStatus'] ?? map['booking_status'];
    return PlanActivity(
      id: idVal != null ? idVal.toString() : null,
      name: map['name'] as String? ?? '',
      time: map['time'] as String? ?? map['start_time'] as String? ?? '',
      endTime: map['endTime'] as String? ?? map['end_time'] as String? ?? '',
      location: map['location'] as String? ?? '',
      description: map['description'] as String?,
      imageUrl: map['imageUrl'] as String? ?? map['image_url'] as String?,
      needsReservation: map['needsReservation'] as bool? ??
          map['needs_reservation'] as bool? ??
          false,
      bookingId: bookingIdVal != null ? bookingIdVal.toString() : null,
      bookingStatus: bookingStatusVal as String?,
    );
  }
}

/// A plan instance hosted by a user (public or private).
class HostedPlan {
  final String id;
  final String hostUid;
  final PlanTemplate template;
  final bool isPublic;
  final int? maxParticipants;
  final String? scheduledDate;
  final Map<String, String>? activityTimes;
  final String status;
  final DateTime createdAt;

  const HostedPlan({
    required this.id,
    required this.hostUid,
    required this.template,
    required this.isPublic,
    this.maxParticipants,
    this.scheduledDate,
    this.activityTimes,
    this.status = 'draft',
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'hostUid': hostUid,
        'template': template.toMap(),
        'isPublic': isPublic,
        'maxParticipants': maxParticipants,
        'scheduledDate': scheduledDate,
        'activityTimes': activityTimes,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
      };

  static HostedPlan fromMap(String id, Map<String, dynamic> map) {
    final t = map['template'];
    PlanTemplate template;
    if (t is Map<String, dynamic>) {
      template = PlanTemplate.fromMap(t);
    } else {
      // Backend returns flat plan (no nested template): build from top-level fields.
      final acts = (map['activities'] as List<dynamic>?)
              ?.map((e) =>
                  PlanActivity.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [];
      template = PlanTemplate(
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        tags: List<String>.from(map['tags'] as List? ?? []),
        imageUrl: map['imageUrl'] as String? ?? map['image_url'] as String? ?? '',
        activities: acts,
      );
    }
    final createdAt = _parseDateTime(map['createdAt'] ?? map['created_at']);
    final scheduledRaw = map['scheduledDate'] ?? map['scheduled_date'] ?? map['scheduled_at'];
    String? scheduledDateStr;
    if (scheduledRaw == null) {
      scheduledDateStr = null;
    } else if (scheduledRaw is String) {
      scheduledDateStr = scheduledRaw;
    } else if (scheduledRaw is DateTime) {
      scheduledDateStr = scheduledRaw.toIso8601String().split('T').first;
    } else {
      scheduledDateStr = scheduledRaw.toString();
    }
    return HostedPlan(
      id: id,
      hostUid: map['hostUid'] as String? ?? map['host_user_id'] as String? ?? '',
      template: template,
      isPublic: map['isPublic'] as bool? ?? map['is_public'] as bool? ?? false,
      maxParticipants: (map['maxParticipants'] ?? map['max_participants']) as int?,
      scheduledDate: scheduledDateStr,
      activityTimes: map['activityTimes'] != null
          ? Map<String, String>.from(map['activityTimes'] as Map)
          : (map['activity_times'] != null
              ? Map<String, String>.from(map['activity_times'] as Map)
              : null),
      status: map['status'] as String? ?? 'draft',
      createdAt: createdAt,
    );
  }

  static DateTime _parseDateTime(dynamic v) {
    if (v == null) return DateTime.now();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
    if (v is Map && (v['seconds'] != null || v['_seconds'] != null)) {
      final s = (v['seconds'] ?? v['_seconds']) as int? ?? 0;
      return DateTime.fromMillisecondsSinceEpoch(s * 1000);
    }
    return DateTime.now();
  }

  HostedPlan copyWith({
    String? id,
    String? hostUid,
    PlanTemplate? template,
    bool? isPublic,
    int? maxParticipants,
    String? scheduledDate,
    Map<String, String>? activityTimes,
    String? status,
    DateTime? createdAt,
  }) =>
      HostedPlan(
        id: id ?? this.id,
        hostUid: hostUid ?? this.hostUid,
        template: template ?? this.template,
        isPublic: isPublic ?? this.isPublic,
        maxParticipants: maxParticipants ?? this.maxParticipants,
        scheduledDate: scheduledDate ?? this.scheduledDate,
        activityTimes: activityTimes ?? this.activityTimes,
        status: status ?? this.status,
        createdAt: createdAt ?? this.createdAt,
      );
}

/// Private invite: host invites a friend.
class PlanInvite {
  final String id;
  final String hostedPlanId;
  final String inviterUid;
  final String inviteeUid;
  final String status;
  final DateTime? respondedAt;

  const PlanInvite({
    required this.id,
    required this.hostedPlanId,
    required this.inviterUid,
    required this.inviteeUid,
    this.status = 'pending',
    this.respondedAt,
  });

  static PlanInvite fromMap(String id, Map<String, dynamic> map) {
    final respondedAt = HostedPlan._parseDateTime(map['respondedAt'] ?? map['responded_at']);
    final hasResponded = map['respondedAt'] != null || map['responded_at'] != null;
    return PlanInvite(
      id: id,
      hostedPlanId: map['hostedPlanId'] as String? ?? map['hosted_plan_id'] as String? ?? '',
      inviterUid: map['inviterUid'] as String? ?? map['inviter_uid'] as String? ?? '',
      inviteeUid: map['inviteeUid'] as String? ?? map['invitee_uid'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      respondedAt: hasResponded ? respondedAt : null,
    );
  }
}

/// Public join request: someone asks to join a public plan.
class PlanJoinRequest {
  final String id;
  final String hostedPlanId;
  final String requesterUid;
  final String status;
  final DateTime createdAt;

  const PlanJoinRequest({
    required this.id,
    required this.hostedPlanId,
    required this.requesterUid,
    this.status = 'pending',
    required this.createdAt,
  });

  static PlanJoinRequest fromMap(String id, Map<String, dynamic> map) {
    final createdAt = HostedPlan._parseDateTime(map['createdAt'] ?? map['created_at']);
    return PlanJoinRequest(
      id: id,
      hostedPlanId: map['hostedPlanId'] as String? ?? map['hosted_plan_id'] as String? ?? '',
      requesterUid: map['requesterUid'] as String? ?? map['requester_uid'] as String? ?? '',
      status: map['status'] as String? ?? 'pending',
      createdAt: createdAt,
    );
  }
}
