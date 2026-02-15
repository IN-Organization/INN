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
    return m;
  }

  // Create AppUser from Firestore document
  factory AppUser.fromMap(Map<String, dynamic> map, String uid) {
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
    );
  }

  /// Display name for vendor: business name if set, otherwise name.
  String get vendorDisplayName => (businessName != null && businessName!.isNotEmpty) ? businessName! : name;
}
