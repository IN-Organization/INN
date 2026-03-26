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
    final rawActs = map['activities'] ?? map['plan_activities'];
    final acts = (rawActs as List<dynamic>?)
            ?.map((e) =>
                PlanActivity.fromMap(Map<String, dynamic>.from(e as Map)))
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
  /// Plan-activity UUID (for booking).
  final String? id;
  final String name;
  final String time;
  final String endTime;
  final String location;
  final String? description;
  final String? imageUrl;
  final bool needsReservation;

  /// ISO8601 or parseable date-time string from backend.
  final String? scheduledStart;
  final String? scheduledEnd;
  final String? vendorId;

  /// Vendor profile image from backend join (My Plans avatar stack).
  final String? vendorProfilePhotoUrl;

  /// Per-activity price when set on `plan_activities`.
  final double? price;

  /// 'pending' | 'confirmed' | 'cancelled' (when user has a booking for this activity).
  final String? bookingStatus;

  /// When true, Reserve button can be shown. Backend may set this; else derive from my bookings.
  final bool? isAvailable;
  final String? vendorCategoryId;

  const PlanActivity({
    this.id,
    required this.name,
    required this.time,
    required this.endTime,
    required this.location,
    this.description,
    this.imageUrl,
    this.needsReservation = false,
    this.scheduledStart,
    this.scheduledEnd,
    this.vendorId,
    this.vendorProfilePhotoUrl,
    this.price,
    this.bookingStatus,
    this.isAvailable,
    this.vendorCategoryId,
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
        if (scheduledStart != null) 'scheduledStart': scheduledStart,
        if (scheduledEnd != null) 'scheduledEnd': scheduledEnd,
        if (vendorId != null) 'vendorId': vendorId,
        if (vendorProfilePhotoUrl != null) 'vendorProfilePhotoUrl': vendorProfilePhotoUrl,
        if (price != null) 'price': price,
        if (bookingStatus != null) 'bookingStatus': bookingStatus,
        if (isAvailable != null) 'isAvailable': isAvailable,
        if (vendorCategoryId != null) 'vendorCategoryId': vendorCategoryId,
      };

  static PlanActivity fromMap(Map<String, dynamic> map) {
    final start = map['scheduledStart'] ?? map['scheduled_start'];
    final end = map['scheduledEnd'] ?? map['scheduled_end'];
    String timeStr = map['time'] as String? ?? '';
    String endTimeStr =
        map['endTime'] as String? ?? map['end_time'] as String? ?? '';
    if (timeStr.isEmpty && start != null) {
      final d = start is String ? DateTime.tryParse(start) : null;
      if (d != null)
        timeStr =
            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    if (endTimeStr.isEmpty && end != null) {
      final d = end is String ? DateTime.tryParse(end as String) : null;
      if (d != null)
        endTimeStr =
            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    }
    return PlanActivity(
      id: map['id']?.toString(),
      name: map['name'] as String? ?? '',
      time: timeStr,
      endTime: endTimeStr,
      location: map['location'] as String? ?? '',
      description: map['description'] as String?,
      imageUrl: map['imageUrl'] as String? ?? map['image_url'] as String?,
      needsReservation: map['needsReservation'] as bool? ??
          map['needs_reservation'] as bool? ??
          false,
      scheduledStart: start?.toString(),
      scheduledEnd: end?.toString(),
      vendorId: map['vendorId']?.toString() ?? map['vendor_id']?.toString(),
      vendorProfilePhotoUrl: map['vendorProfilePhotoUrl']?.toString() ??
          map['vendor_profile_photo_url']?.toString(),
      price: _parseDouble(map['price']),
      bookingStatus:
          map['bookingStatus'] as String? ?? map['booking_status'] as String?,
      isAvailable: map['isAvailable'] as bool? ?? map['is_available'] as bool?,
      vendorCategoryId: map['vendorCategoryId']?.toString() ??
          map['vendor_category_id']?.toString(),
    );
  }

  static double? _parseDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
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

  /// Recorded host cash payment (from `participant_payments`), when present on API.
  final double? hostPaidAmount;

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
    this.hostPaidAmount,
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
        if (hostPaidAmount != null) 'hostPaidAmount': hostPaidAmount,
      };

  static HostedPlan fromMap(String id, Map<String, dynamic> map) {
    final t = map['template'];
    PlanTemplate template;
    // Backend may send template as nested object; accept any Map (jsonDecode can yield Map from nested objects).
    if (t != null && t is Map) {
      final templateMap = Map<String, dynamic>.from(t);
      template = PlanTemplate.fromMap(templateMap);
      // If template has no activities but plan has top-level activities, use those (backend may duplicate only at top level).
      if (template.activities.isEmpty) {
        final rawActs = map['activities'] ??
            map['plan_activities'] ??
            templateMap['activities'] ??
            templateMap['plan_activities'];
        final list = rawActs as List<dynamic>?;
        if (list != null && list.isNotEmpty) {
          final acts = list
              .map((e) =>
                  PlanActivity.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList();
          template = PlanTemplate(
            title: template.title,
            description: template.description,
            tags: template.tags,
            imageUrl: template.imageUrl,
            activities: acts,
          );
        }
      }
    } else {
      // Backend returns flat plan: no template key; use top-level title, description, tags, imageUrl, activities.
      final rawActs = map['activities'] ?? map['plan_activities'];
      final acts = (rawActs as List<dynamic>?)
              ?.map((e) =>
                  PlanActivity.fromMap(Map<String, dynamic>.from(e as Map)))
              .toList() ??
          [];
      template = PlanTemplate(
        title: map['title'] as String? ?? '',
        description: map['description'] as String? ?? '',
        tags: List<String>.from(map['tags'] as List? ?? []),
        imageUrl:
            map['imageUrl'] as String? ?? map['image_url'] as String? ?? '',
        activities: acts,
      );
    }
    final createdAt = _parseDateTime(map['createdAt'] ?? map['created_at']);
    return HostedPlan(
      id: id,
      hostUid:
          map['hostUid'] as String? ?? map['host_user_id'] as String? ?? '',
      template: template,
      isPublic: map['isPublic'] as bool? ?? map['is_public'] as bool? ?? false,
      maxParticipants:
          (map['maxParticipants'] ?? map['max_participants']) as int?,
      scheduledDate:
          map['scheduledDate'] as String? ?? map['scheduled_at'] as String?,
      activityTimes: map['activityTimes'] != null
          ? Map<String, String>.from(map['activityTimes'] as Map)
          : (map['activity_times'] != null
              ? Map<String, String>.from(map['activity_times'] as Map)
              : null),
      status: map['status'] as String? ?? 'draft',
      createdAt: createdAt,
      hostPaidAmount: PlanActivity._parseDouble(
          map['hostPaidAmount'] ?? map['host_paid_amount']),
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
    double? hostPaidAmount,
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
        hostPaidAmount: hostPaidAmount ?? this.hostPaidAmount,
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
    final respondedAt =
        HostedPlan._parseDateTime(map['respondedAt'] ?? map['responded_at']);
    final hasResponded =
        map['respondedAt'] != null || map['responded_at'] != null;
    return PlanInvite(
      id: id,
      hostedPlanId: map['hostedPlanId'] as String? ??
          map['hosted_plan_id'] as String? ??
          '',
      inviterUid:
          map['inviterUid'] as String? ?? map['inviter_uid'] as String? ?? '',
      inviteeUid:
          map['inviteeUid'] as String? ?? map['invitee_uid'] as String? ?? '',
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
    final createdAt =
        HostedPlan._parseDateTime(map['createdAt'] ?? map['created_at']);
    return PlanJoinRequest(
      id: id,
      hostedPlanId: map['hostedPlanId'] as String? ??
          map['hosted_plan_id'] as String? ??
          '',
      requesterUid: map['requesterUid'] as String? ??
          map['requester_uid'] as String? ??
          '',
      status: map['status'] as String? ?? 'pending',
      createdAt: createdAt,
    );
  }
}
