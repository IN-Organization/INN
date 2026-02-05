class AppUser {
  final String uid;
  final String name;
  final String username;
  final String email;
  final String phoneNumber;
  final String userType; // 'admin' or 'user'
  final DateTime createdAt;
  final bool isVerified;

  AppUser({
    required this.uid,
    required this.name,
    required this.username,
    required this.email,
    required this.phoneNumber,
    required this.userType,
    required this.createdAt,
    this.isVerified = false,
  });

  // Convert AppUser to a map for Firestore
  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'name': name,
      'username': username,
      'email': email,
      'phoneNumber': phoneNumber,
      'userType': userType,
      'createdAt': createdAt,
      'isVerified': isVerified,
    };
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
    );
  }
}
