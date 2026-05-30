import 'dart:convert';

import 'package:app/models/operating_hours.dart';

class AppUser {
  final String uid;
  final String name;
  final String username;
  final String email;
  final String phoneNumber;
  final String userType; // 'admin', 'user', or 'vendor'
  final DateTime createdAt;

  /// Vendor-only: business display name (e.g. "The Cozy Cafe")
  final String? businessName;
  final String? businessAddress;

  /// Vendor-only: business description
  final String? description;

  /// Vendor-only: default capacity (guests)
  final int? defaultCapacity;

  /// Vendor-only: operating hours per day (mon..sun)
  final Map<String, DayHours>? operatingHours;

  /// Vendor-only: cover image URL
  final String? coverPhotoUrl;

  /// Profile image URL: from `users.profile_photo_url` and/or vendor logo for vendor accounts.
  final String? profilePhotoUrl;

  /// Optional short bio shown on the user profile.
  final String? bio;

  /// Optional Instagram profile URL (https://instagram.com/{handle}).
  final String? instagramUrl;

  /// Vendor-only: up to 3 place photos (URLs)
  final List<String>? placePhotoUrls;

  /// Vendor-only: whether this vendor accepts reservations
  final bool? isReservable;

  /// Vendor-only: duration of each reservation slot in minutes (e.g. 30, 60)
  final int? reservationSlotMinutes;

  /// Vendor-only: partner category (e.g. Restaurant, Café, Padel)
  final String? partnerCategory;

  /// Vendor-only: Maps/directions URL for guests (opened from plan activity row).
  final String? locationLink;

  /// Vendor-only: price range min (e.g. starting price)
  final int? priceRangeMin;

  /// Vendor-only: price range max (optional)
  final int? priceRangeMax;

  /// Vendor-only: list of specific service offerings
  final List<Map<String, dynamic>>? offerings;

  /// Vendor-only: [vendors.status] from API (`pending`, `approved`, `active`, `rejected`, `suspended`).
  final String? vendorAccountStatus;

  AppUser({
    required this.uid,
    required this.name,
    required this.username,
    required this.email,
    required this.phoneNumber,
    required this.userType,
    required this.createdAt,
    this.businessName,
    this.businessAddress,
    this.description,
    this.defaultCapacity,
    this.operatingHours,
    this.coverPhotoUrl,
    this.profilePhotoUrl,
    this.bio,
    this.instagramUrl,
    this.placePhotoUrls,
    this.isReservable,
    this.reservationSlotMinutes,
    this.partnerCategory,
    this.locationLink,

    this.priceRangeMin,
    this.priceRangeMax,
    this.offerings,
    this.vendorAccountStatus,
  });

  // Convert AppUser to a map for Firestore
  Map<String, dynamic> toMap() {
    final m = <String, dynamic>{
      'uid': uid,
      'name': name,
      'username': username,
      'email': email,
      'phoneNumber': phoneNumber,
      'userType': userType,
      'createdAt': createdAt,
    };
    if (businessName != null) m['businessName'] = businessName;
    if (businessAddress != null) m['businessAddress'] = businessAddress;
    if (description != null) m['description'] = description;
    if (defaultCapacity != null) m['defaultCapacity'] = defaultCapacity;
    if (operatingHours != null) {
      m['operatingHours'] =
          operatingHours!.map((k, v) => MapEntry(k, v.toMap()));
    }
    if (coverPhotoUrl != null) m['coverPhotoUrl'] = coverPhotoUrl;
    if (profilePhotoUrl != null) m['profilePhotoUrl'] = profilePhotoUrl;
    if (bio != null) m['bio'] = bio;
    if (instagramUrl != null) m['instagramUrl'] = instagramUrl;
    if (placePhotoUrls != null) m['placePhotoUrls'] = placePhotoUrls;
    if (isReservable != null) m['isReservable'] = isReservable;
    if (reservationSlotMinutes != null) {
      m['reservationSlotMinutes'] = reservationSlotMinutes;
    }
    if (partnerCategory != null) m['partnerCategory'] = partnerCategory;
    if (locationLink != null) m['locationLink'] = locationLink;

    if (priceRangeMin != null) m['priceRangeMin'] = priceRangeMin;
    if (priceRangeMax != null) m['priceRangeMax'] = priceRangeMax;
    if (offerings != null) m['offerings'] = offerings;
    if (vendorAccountStatus != null) m['vendorAccountStatus'] = vendorAccountStatus;
    return m;
  }

  /// Create AppUser from API/backend map (supports camelCase and snake_case).
  factory AppUser.fromMap(Map<String, dynamic> map, String uid) {
    Map<String, DayHours>? hours;
    final oh = map['operatingHours'] ?? map['operating_hours'];
    if (oh is Map<String, dynamic>) {
      hours = oh.map((k, v) =>
          MapEntry(k, DayHours.fromMap(v is Map<String, dynamic> ? v : null)));
    }
    final createdAt = _parseDateTime(map['createdAt'] ?? map['created_at']);
    return AppUser(
      uid: uid,
      name:
          (map['name'] ?? map['full_name'] ?? map['fullName']) as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      phoneNumber: (map['phoneNumber'] ?? map['phone_number']) as String? ?? '',
      userType: (map['userType'] ?? map['user_type']) as String? ?? 'user',
      createdAt: createdAt,
      businessName: (map['businessName'] ?? map['business_name']) as String?,
      businessAddress:
          (map['businessAddress'] ?? map['business_address'] ?? map['location'] ?? map['venueLocation'] ?? map['venue_location']) as String?,
      description: map['description'] as String?,
      defaultCapacity:
          _intFrom(map['defaultCapacity'] ?? map['default_capacity']),
      operatingHours: hours,
      coverPhotoUrl:
          (map['coverPhotoUrl'] ?? map['cover_photo_url']) as String?,
      profilePhotoUrl:
          (map['profilePhotoUrl'] ?? map['profile_photo_url']) as String?,
      bio: _optionalTrimmedString(map['bio']),
      instagramUrl: _optionalTrimmedString(
        map['instagramUrl'] ?? map['instagram_url'],
      ),
      placePhotoUrls:
          _placePhotoUrlsFrom(map['placePhotoUrls'] ?? map['place_photo_urls']),
      isReservable:
          map['isReservable'] as bool? ?? map['is_reservable'] as bool?,
      reservationSlotMinutes: _intFrom(
          map['reservationSlotMinutes'] ?? map['reservation_slot_minutes']),
      partnerCategory: _parsePartnerCategory(map),
      locationLink:
          (map['locationLink'] ?? map['location_link']) as String?,

      priceRangeMin: _intFrom(map['priceRangeMin'] ?? map['price_range_min']),
      priceRangeMax: _intFrom(map['priceRangeMax'] ?? map['price_range_max']),
      offerings: (map['offerings'] as List?)
          ?.map((e) => Map<String, dynamic>.from(e as Map))
          .toList(),
      vendorAccountStatus: (map['vendorAccountStatus'] ?? map['vendor_account_status']) as String?,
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

  // Create a copy of AppUser with some fields replaced
  AppUser copyWith({
    String? uid,
    String? name,
    String? username,
    String? email,
    String? phoneNumber,
    String? userType,
    DateTime? createdAt,
    String? businessName,
    String? businessAddress,
    String? description,
    int? defaultCapacity,
    Map<String, DayHours>? operatingHours,
    String? coverPhotoUrl,
    String? profilePhotoUrl,
    String? bio,
    String? instagramUrl,
    List<String>? placePhotoUrls,
    bool? isReservable,
    int? reservationSlotMinutes,
    String? partnerCategory,
    String? locationLink,

    int? priceRangeMin,
    int? priceRangeMax,
    List<Map<String, dynamic>>? offerings,
    String? vendorAccountStatus,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      userType: userType ?? this.userType,
      createdAt: createdAt ?? this.createdAt,
      businessName: businessName ?? this.businessName,
      businessAddress: businessAddress ?? this.businessAddress,
      description: description ?? this.description,
      defaultCapacity: defaultCapacity ?? this.defaultCapacity,
      operatingHours: operatingHours ?? this.operatingHours,
      coverPhotoUrl: coverPhotoUrl ?? this.coverPhotoUrl,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      bio: bio ?? this.bio,
      instagramUrl: instagramUrl ?? this.instagramUrl,
      placePhotoUrls: placePhotoUrls ?? this.placePhotoUrls,
      isReservable: isReservable ?? this.isReservable,
      reservationSlotMinutes:
          reservationSlotMinutes ?? this.reservationSlotMinutes,
      partnerCategory: partnerCategory ?? this.partnerCategory,
      locationLink: locationLink ?? this.locationLink,

      priceRangeMin: priceRangeMin ?? this.priceRangeMin,
      priceRangeMax: priceRangeMax ?? this.priceRangeMax,
      offerings: offerings ?? this.offerings,
      vendorAccountStatus: vendorAccountStatus ?? this.vendorAccountStatus,
    );
  }

  static int? _intFrom(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return null;
  }

  static String? _optionalTrimmedString(dynamic v) {
    if (v == null) return null;
    final s = v.toString().trim();
    return s.isEmpty ? null : s;
  }

  /// Vendor gallery URLs from API; capped at 3 non-empty strings.
  /// Accepts a JSON array or a JSON-encoded string (some API layers stringify jsonb).
  static List<String>? _placePhotoUrlsFrom(dynamic v) {
    if (v == null) return null;
    final List<dynamic> list;
    if (v is List) {
      list = v;
    } else if (v is String) {
      try {
        final decoded = jsonDecode(v);
        if (decoded is! List) return null;
        list = decoded;
      } catch (_) {
        return null;
      }
    } else {
      return null;
    }
    final out = list
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .take(3)
        .toList();
    return out.isEmpty ? null : out;
  }

  static String? _parsePartnerCategory(Map<String, dynamic> map) {
    final ac = map['activityCategories'] ?? map['activity_categories'] ?? map['categories'] ?? map['category'];
    if (ac is List && ac.isNotEmpty) return ac.first.toString();
    if (ac is String && ac.trim().isNotEmpty) return ac.trim();
    
    final pc = map['partnerCategory'] ?? map['partner_category'];
    if (pc is String && pc.trim().isNotEmpty) return pc.trim();
    return null;
  }

  /// When API omits [vendorAccountStatus] (older backend), treat vendor as able to use the app.
  bool get vendorCanUseApp {
    if (userType != 'vendor') return true;
    final s = (vendorAccountStatus ?? '').trim().toLowerCase();
    if (s.isEmpty) return true;
    return s == 'active' || s == 'approved';
  }

  /// Display name for vendor: business name if set, otherwise name.
  String get vendorDisplayName =>
      (businessName != null && businessName!.isNotEmpty) ? businessName! : name;

  /// Instagram handle parsed from [instagramUrl], if any.
  String? get instagramHandle {
    final url = instagramUrl?.trim();
    if (url == null || url.isEmpty) return null;
    final match = RegExp(r'instagram\.com/([^/?#]+)', caseSensitive: false)
        .firstMatch(url);
    final handle = match?.group(1)?.replaceAll('@', '').trim();
    if (handle == null || handle.isEmpty) return null;
    return handle;
  }

  /// Label for profile link row, e.g. `@username`.
  String? get instagramDisplayLabel {
    final handle = instagramHandle;
    if (handle == null) return null;
    return '@$handle';
  }

  /// Vendor operating hours; returns default week if not set.
  Map<String, DayHours> get effectiveOperatingHours =>
      operatingHours ?? defaultOperatingHours;
}
