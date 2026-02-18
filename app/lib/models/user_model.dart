import 'package:app/models/operating_hours.dart';

class AppUser {
  final String uid;
  final String name;
  final String username;
  final String email;
  final String phoneNumber;
  final String userType; // 'admin', 'user', or 'vendor'
  final DateTime createdAt;
  final bool isVerified;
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
  /// Vendor-only: profile/logo image URL
  final String? profilePhotoUrl;
  /// Vendor-only: up to 4 place photos (URLs)
  final List<String>? placePhotoUrls;

  AppUser({
    required this.uid,
    required this.name,
    required this.username,
    required this.email,
    required this.phoneNumber,
    required this.userType,
    required this.createdAt,
    this.isVerified = false,
    this.businessName,
    this.businessAddress,
    this.description,
    this.defaultCapacity,
    this.operatingHours,
    this.coverPhotoUrl,
    this.profilePhotoUrl,
    this.placePhotoUrls,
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
      'isVerified': isVerified,
    };
    if (businessName != null) m['businessName'] = businessName;
    if (businessAddress != null) m['businessAddress'] = businessAddress;
    if (description != null) m['description'] = description;
    if (defaultCapacity != null) m['defaultCapacity'] = defaultCapacity;
    if (operatingHours != null) {
      m['operatingHours'] = operatingHours!.map((k, v) => MapEntry(k, v.toMap()));
    }
    if (coverPhotoUrl != null) m['coverPhotoUrl'] = coverPhotoUrl;
    if (profilePhotoUrl != null) m['profilePhotoUrl'] = profilePhotoUrl;
    if (placePhotoUrls != null) m['placePhotoUrls'] = placePhotoUrls;
    return m;
  }

  // Create AppUser from Firestore document
  factory AppUser.fromMap(Map<String, dynamic> map, String uid) {
    Map<String, DayHours>? hours;
    final oh = map['operatingHours'];
    if (oh is Map<String, dynamic>) {
      hours = oh.map((k, v) => MapEntry(k, DayHours.fromMap(v is Map<String, dynamic> ? v : null)));
    }
    return AppUser(
      uid: uid,
      name: map['name'] as String? ?? '',
      username: map['username'] as String? ?? '',
      email: map['email'] as String? ?? '',
      phoneNumber: map['phoneNumber'] as String? ?? '',
      userType: map['userType'] as String? ?? 'user',
      createdAt: (map['createdAt'] as dynamic)?.toDate() ?? DateTime.now(),
      isVerified: map['isVerified'] as bool? ?? false,
      businessName: map['businessName'] as String?,
      businessAddress: map['businessAddress'] as String?,
      description: map['description'] as String?,
      defaultCapacity: (map['defaultCapacity'] as num?)?.toInt(),
      operatingHours: hours,
      coverPhotoUrl: map['coverPhotoUrl'] as String?,
      profilePhotoUrl: map['profilePhotoUrl'] as String?,
      placePhotoUrls: (map['placePhotoUrls'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
    );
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
    bool? isVerified,
    String? businessName,
    String? businessAddress,
    String? description,
    int? defaultCapacity,
    Map<String, DayHours>? operatingHours,
    String? coverPhotoUrl,
    String? profilePhotoUrl,
    List<String>? placePhotoUrls,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      userType: userType ?? this.userType,
      createdAt: createdAt ?? this.createdAt,
      isVerified: isVerified ?? this.isVerified,
      businessName: businessName ?? this.businessName,
      businessAddress: businessAddress ?? this.businessAddress,
      description: description ?? this.description,
      defaultCapacity: defaultCapacity ?? this.defaultCapacity,
      operatingHours: operatingHours ?? this.operatingHours,
      coverPhotoUrl: coverPhotoUrl ?? this.coverPhotoUrl,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      placePhotoUrls: placePhotoUrls ?? this.placePhotoUrls,
    );
  }

  /// Display name for vendor: business name if set, otherwise name.
  String get vendorDisplayName => (businessName != null && businessName!.isNotEmpty) ? businessName! : name;

  /// Vendor operating hours; returns default week if not set.
  Map<String, DayHours> get effectiveOperatingHours => operatingHours ?? defaultOperatingHours;
}
