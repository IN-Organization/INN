// JSON from APIs may use `double` for counts, `int` for bools in some layers, etc.
// Strict `as` casts throw and terminate the app — coerce instead.

String _planStr(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  if (v is String) return v;
  return v.toString();
}

int? _planInt(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

bool _planBool(dynamic v, {bool fallback = false}) {
  if (v == null) return fallback;
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final s = v.toLowerCase().trim();
    if (s == 'true' || s == '1' || s == 'yes') return true;
    if (s == 'false' || s == '0' || s == 'no') return false;
  }
  return fallback;
}

Map<String, String>? _planStringMap(dynamic v) {
  if (v == null || v is! Map) return null;
  final out = <String, String>{};
  for (final e in v.entries) {
    out[e.key.toString()] = e.value?.toString() ?? '';
  }
  return out;
}

List<String> _planStringList(dynamic v) {
  if (v is! List) return [];
  return v.map((e) => e?.toString() ?? '').toList();
}

/// Send instants to the API as UTC ISO so Postgres `timestamptz` matches the user's wall clock.
String? _planScheduledInstantForApi(String? raw) {
  if (raw == null || raw.isEmpty) return null;
  final d = DateTime.tryParse(raw);
  if (d == null) return raw;
  return d.toUtc().toIso8601String();
}

List<PlanActivity> _planActivitiesFromList(dynamic raw) {
  if (raw is! List) return [];
  final out = <PlanActivity>[];
  for (final e in raw) {
    if (e is! Map) continue;
    try {
      out.add(PlanActivity.fromMap(Map<String, dynamic>.from(e)));
    } catch (_) {
      continue;
    }
  }
  return out;
}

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
    final acts = _planActivitiesFromList(rawActs);
    return PlanTemplate(
      title: _planStr(map['title']),
      description: _planStr(map['description']),
      tags: _planStringList(map['tags']),
      imageUrl: _planStr(map['imageUrl'] ?? map['image_url']),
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

  /// When the vendor checked in the guest (host plan detail / QR flow).
  final String? reservationBookingCheckedInAt;

  /// When true, Reserve button can be shown. Backend may set this; else derive from my bookings.
  final bool? isAvailable;
  final String? vendorCategoryId;

  /// First bookable offering on the selected vendor (for `plan_activities.vendor_offering_id`).
  final String? vendorOfferingId;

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
    this.reservationBookingCheckedInAt,
    this.isAvailable,
    this.vendorCategoryId,
    this.vendorOfferingId,
  });

  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      if (id != null) 'id': id,
      'name': name,
      'time': time,
      'endTime': endTime,
      'location': location,
      'description': description,
      'imageUrl': imageUrl,
      'needsReservation': needsReservation,
      if (vendorId != null) 'vendorId': vendorId,
      if (vendorProfilePhotoUrl != null)
        'vendorProfilePhotoUrl': vendorProfilePhotoUrl,
      if (vendorOfferingId != null) 'vendorOfferingId': vendorOfferingId,
      if (price != null) 'price': price,
      if (bookingStatus != null) 'bookingStatus': bookingStatus,
      if (reservationBookingCheckedInAt != null)
        'reservationBookingCheckedInAt': reservationBookingCheckedInAt,
      if (isAvailable != null) 'isAvailable': isAvailable,
      if (vendorCategoryId != null) 'vendorCategoryId': vendorCategoryId,
    };
    final ss = _planScheduledInstantForApi(scheduledStart);
    if (ss != null) m['scheduledStart'] = ss;
    final se = _planScheduledInstantForApi(scheduledEnd);
    if (se != null) m['scheduledEnd'] = se;
    return m;
  }

  static PlanActivity fromMap(Map<String, dynamic> map) {
    final start = map['scheduledStart'] ?? map['scheduled_start'];
    final end = map['scheduledEnd'] ?? map['scheduled_end'];
    String timeStr = _planStr(map['time']);
    String endTimeStr = _planStr(map['endTime'] ?? map['end_time']);
    if (timeStr.isEmpty && start != null) {
      final s = start.toString();
      final d = DateTime.tryParse(s);
      if (d != null) {
        timeStr =
            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
      }
    }
    if (endTimeStr.isEmpty && end != null) {
      final d = DateTime.tryParse(end.toString());
      if (d != null) {
        endTimeStr =
            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
      }
    }
    final desc = map['description'];
    final imgRaw = map['imageUrl'] ?? map['image_url'];
    final imgStr = imgRaw == null ? '' : _planStr(imgRaw);
    final bookSt = map['bookingStatus'] ?? map['booking_status'];
    final avail = map['isAvailable'] ?? map['is_available'];
    return PlanActivity(
      id: map['id']?.toString(),
      name: _planStr(map['name']),
      time: timeStr,
      endTime: endTimeStr,
      location: _planStr(map['location']),
      description: desc == null ? null : _planStr(desc),
      imageUrl: imgStr.isEmpty ? null : imgStr,
      needsReservation: _planBool(map['needsReservation'] ?? map['needs_reservation']),
      scheduledStart: start?.toString(),
      scheduledEnd: end?.toString(),
      vendorId: map['vendorId']?.toString() ?? map['vendor_id']?.toString(),
      vendorProfilePhotoUrl: map['vendorProfilePhotoUrl']?.toString() ??
          map['vendor_profile_photo_url']?.toString(),
      price: _parseDouble(map['price']),
      bookingStatus: bookSt == null ? null : _planStr(bookSt),
      reservationBookingCheckedInAt:
          map['reservationBookingCheckedInAt']?.toString() ??
              map['reservation_booking_checked_in_at']?.toString(),
      isAvailable: avail == null ? null : _planBool(avail),
      vendorCategoryId: map['vendorCategoryId']?.toString() ??
          map['vendor_category_id']?.toString(),
      vendorOfferingId: map['vendorOfferingId']?.toString() ??
          map['vendor_offering_id']?.toString(),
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

  /// From host list `fields=summary`: activity count without loading each activity row.
  final int? activityCount;

  /// Sum of `plan_activities.price` for the plan (summary list only); used when [hostPaidAmount] is absent.
  final double? activitiesPriceSum;

  /// Top-level `plans.price` from API (catalog / fallback when activity lines lack prices).
  final double? planPrice;

  /// Latest `COALESCE(scheduled_end, scheduled_start)` among activities (ISO); host summary list + optional on full plan.
  final String? lastActivityAt;

  /// Host list summary: ordered vendor profile photo URLs for the avatar stack (no full activities payload).
  final List<String>? _vendorPreviewPhotoUrls;

  /// Vendor check-in / ticket code (`plans.check_in_code`), unique per plan.
  final String? checkInCode;

  /// False when this row came from GET /api/plans/joined (guest); true for hosted plans.
  final bool isHosting;

  /// Never null — avoids hot-reload / stale-state issues with non-nullable [List] fields.
  List<String> get vendorPreviewPhotoUrls =>
      _vendorPreviewPhotoUrls ?? const <String>[];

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
    this.activityCount,
    this.activitiesPriceSum,
    this.planPrice,
    this.lastActivityAt,
    this.checkInCode,
    this.isHosting = true,
    List<String>? vendorPreviewPhotoUrls,
  }) : _vendorPreviewPhotoUrls = vendorPreviewPhotoUrls;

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
        if (activityCount != null) 'activityCount': activityCount,
        if (activitiesPriceSum != null) 'activitiesPriceSum': activitiesPriceSum,
        if (planPrice != null) 'planPrice': planPrice,
        if ((lastActivityAt ?? '').isNotEmpty) 'lastActivityAt': lastActivityAt,
        if (vendorPreviewPhotoUrls.isNotEmpty)
          'vendorPreviewPhotoUrls': vendorPreviewPhotoUrls.toList(),
        if ((checkInCode ?? '').isNotEmpty) 'checkInCode': checkInCode,
        if (!isHosting) 'isHosting': false,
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
        final acts = _planActivitiesFromList(rawActs);
        if (acts.isNotEmpty) {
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
      final acts = _planActivitiesFromList(rawActs);
      template = PlanTemplate(
        title: _planStr(map['title']),
        description: _planStr(map['description']),
        tags: _planStringList(map['tags']),
        imageUrl: _planStr(map['imageUrl'] ?? map['image_url']),
        activities: acts,
      );
    }
    final createdAt = _parseDateTime(map['createdAt'] ?? map['created_at']);
    final previewRaw =
        map['vendorPreviewPhotoUrls'] ?? map['vendor_preview_photo_urls'];
    final List<String>? vendorPreviewPhotoUrls = previewRaw == null
        ? null
        : previewRaw is List
            ? previewRaw
                .map((e) => (e?.toString() ?? '').trim())
                .where((s) => s.isNotEmpty)
                .toList()
            : const <String>[];
    final lastAct = map['lastActivityAt'] ?? map['last_activity_at'];
    final lastActivityAtStr = lastAct == null
        ? null
        : () {
            final s = lastAct.toString().trim();
            return s.isEmpty ? null : s;
          }();
    final checkInRaw = map['checkInCode'] ?? map['check_in_code'];
    final String? checkInCodeStr = checkInRaw == null
        ? null
        : () {
            final s = checkInRaw.toString().trim();
            return s.isEmpty ? null : s;
          }();

    final isHostingRaw = map['isHosting'] ?? map['is_hosting'];
    final isHosting = isHostingRaw != false && isHostingRaw != 0;

    return HostedPlan(
      id: id,
      hostUid: _planStr(map['hostUid'] ?? map['host_user_id']),
      template: template,
      isPublic: _planBool(map['isPublic'] ?? map['is_public']),
      maxParticipants: _planInt(map['maxParticipants'] ?? map['max_participants']),
      scheduledDate: () {
        final v = map['scheduledDate'] ?? map['scheduled_at'];
        if (v == null) return null;
        final s = v.toString();
        return s.isEmpty ? null : s;
      }(),
      activityTimes: _planStringMap(map['activityTimes'] ?? map['activity_times']),
      status: _planStr(map['status'], 'draft'),
      createdAt: createdAt,
      hostPaidAmount: PlanActivity._parseDouble(
          map['hostPaidAmount'] ?? map['host_paid_amount']),
      activityCount: _planInt(map['activityCount'] ?? map['activity_count']),
      activitiesPriceSum: PlanActivity._parseDouble(
          map['activitiesPriceSum'] ?? map['activities_price_sum']),
      planPrice: PlanActivity._parseDouble(map['price'] ?? map['planPrice']),
      lastActivityAt: lastActivityAtStr,
      checkInCode: checkInCodeStr,
      isHosting: isHosting,
      vendorPreviewPhotoUrls: (vendorPreviewPhotoUrls == null ||
              vendorPreviewPhotoUrls.isEmpty)
          ? null
          : vendorPreviewPhotoUrls,
    );
  }

  static DateTime _parseDateTime(dynamic v) {
    if (v == null) return DateTime.now();
    if (v is DateTime) return v;
    if (v is String) return DateTime.tryParse(v) ?? DateTime.now();
    if (v is Map && (v['seconds'] != null || v['_seconds'] != null)) {
      final raw = v['seconds'] ?? v['_seconds'];
      int sec = 0;
      if (raw is int) {
        sec = raw;
      } else if (raw is num) {
        sec = raw.toInt();
      } else if (raw != null) {
        sec = int.tryParse(raw.toString()) ?? 0;
      }
      final nanosRaw = v['nanoseconds'] ?? v['_nanoseconds'];
      int millis = sec * 1000;
      if (nanosRaw is int) {
        millis += nanosRaw ~/ 1000000;
      } else if (nanosRaw is num) {
        millis += nanosRaw.toInt() ~/ 1000000;
      }
      return DateTime.fromMillisecondsSinceEpoch(millis);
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
    int? activityCount,
    double? activitiesPriceSum,
    double? planPrice,
    String? lastActivityAt,
    String? checkInCode,
    bool? isHosting,
    List<String>? vendorPreviewPhotoUrls,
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
        activityCount: activityCount ?? this.activityCount,
        activitiesPriceSum: activitiesPriceSum ?? this.activitiesPriceSum,
        planPrice: planPrice ?? this.planPrice,
        lastActivityAt: lastActivityAt ?? this.lastActivityAt,
        checkInCode: checkInCode ?? this.checkInCode,
        isHosting: isHosting ?? this.isHosting,
        vendorPreviewPhotoUrls:
            vendorPreviewPhotoUrls ?? _vendorPreviewPhotoUrls,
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
