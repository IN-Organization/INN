import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/friend_service.dart';

class AuthService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final InnApiService _api = InnApiService();
  late final GoogleSignIn _googleSignIn;

  AuthService() {
    if (!kIsWeb) {
      _googleSignIn = GoogleSignIn();
    } else {
      _googleSignIn = GoogleSignIn(
        clientId: 'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com',
      );
    }
  }

  Stream<AppUser?> authStateChanges() {
    return _firebaseAuth
        .authStateChanges()
        .asyncMap((User? firebaseUser) async {
      if (firebaseUser == null) return null;
      try {
        return await _getUserDataOrCreateFromFirebase(firebaseUser);
      } catch (e) {
        debugPrint(
            'IN Auth: stream backend fetch failed, staying on login: $e');
        return null; // Stay on login screen; login() will show error in form
      }
    });
  }

  Future<AppUser?> getCurrentUser() async {
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) return null;
    return await _getUserDataOrCreateFromFirebase(firebaseUser);
  }

  /// Fetch user from backend (Postgres keyed by Firebase uid).
  Future<AppUser?> _getUserData(String uid) async {
    try {
      final res = await _api.getUser(uid);
      return AppUser.fromMap(res, uid);
    } catch (_) {
      return null;
    }
  }

  /// Throws with a user-friendly message for 401/403, 5xx, timeout, or network/other errors.
  Never _throwApiError(ApiException e) {
    if (e.statusCode == 0) {
      // Timeout or connection failure
      throw Exception(e.message);
    }
    if (e.statusCode == 401 || e.statusCode == 403) {
      throw Exception('Invalid or expired session. Please sign in again.');
    }
    if (e.statusCode >= 500) {
      throw Exception('Server error. Please try again later.');
    }
    throw Exception(e.message);
  }

  /// Throws with a network/unreachable message for non-API failures.
  Never _throwNetworkError() {
    throw Exception(
      'Cannot reach server. Check your network and that the backend URL is correct.',
    );
  }

  /// Fetch user from backend; if 404 (user not in Postgres), create from Firebase and retry.
  /// Use for login/auth so existing Firebase users get a row in Postgres on first API-backed login.
  /// Throws on 401/403/5xx or network errors with a clear message.
  Future<AppUser?> _getUserDataOrCreateFromFirebase(User firebaseUser) async {
    debugPrint(
        'IN Auth: fetching user from backend for uid=${firebaseUser.uid}');
    try {
      final res = await _api.getUser(firebaseUser.uid);
      debugPrint('IN Auth: backend returned user data');
      return AppUser.fromMap(res, firebaseUser.uid);
    } on ApiException catch (e) {
      debugPrint('IN Auth: backend error ${e.statusCode} ${e.message}');
      if (e.statusCode == 404) {
        try {
          final email = firebaseUser.email ?? '';
          final map = <String, dynamic>{
            'uid': firebaseUser.uid,
            'email': email.isNotEmpty ? email : '${firebaseUser.uid}@inn.local',
            'name': (firebaseUser.displayName ?? firebaseUser.email ?? 'User')
                    .toString()
                    .trim()
                    .isEmpty
                ? 'User'
                : (firebaseUser.displayName ?? firebaseUser.email ?? 'User'),
            'username':
                firebaseUser.email != null && firebaseUser.email!.isNotEmpty
                    ? firebaseUser.email!.split('@').first
                    : 'user${firebaseUser.uid.substring(0, 8)}',
            'phoneNumber': firebaseUser.phoneNumber ?? '',
            'userType': 'user',
            'isVerified': firebaseUser.emailVerified,
            'createdAt': DateTime.now().toIso8601String(),
          };
          await _api.createUser(map);
          final res = await _api.getUser(firebaseUser.uid);
          return AppUser.fromMap(res, firebaseUser.uid);
        } on ApiException catch (innerE) {
          _throwApiError(innerE);
        } catch (_) {
          _throwNetworkError();
        }
      }
      _throwApiError(e);
    } catch (e) {
      debugPrint('IN Auth: unexpected error $e');
      if (e is ApiException) rethrow;
      _throwNetworkError();
    }
  }

  Future<AppUser> signUpUser({
    required String email,
    required String password,
    required String name,
    required String username,
    required String phoneNumber,
    String userType = 'user',
  }) async {
    final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final firebaseUser = userCredential.user;
    if (firebaseUser == null) throw Exception('Failed to create user');

    final appUser = AppUser(
      uid: firebaseUser.uid,
      email: email,
      name: name,
      username: username,
      phoneNumber: phoneNumber,
      userType: userType,
      createdAt: DateTime.now(),
      isVerified: false,
    );
    await _api.createUser(_userToApiMap(appUser));
    return appUser;
  }

  Future<bool> isValidAdminKey(String adminKey) async {
    try {
      final res = await _api.validateAdminKey(adminKey);
      return res['valid'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<AppUser> signUpAsUser({
    required String email,
    required String password,
    required String name,
    required String username,
    required String phoneNumber,
  }) async {
    return signUpUser(
      email: email,
      password: password,
      name: name,
      username: username,
      phoneNumber: phoneNumber,
      userType: 'user',
    );
  }

  Future<AppUser> signUpAsVendor({
    required String email,
    required String password,
    required String name,
    required String username,
    required String phoneNumber,
    required String businessName,
    String? businessAddress,
  }) async {
    final userCredential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    final firebaseUser = userCredential.user;
    if (firebaseUser == null) throw Exception('Failed to create user');

    final appUser = AppUser(
      uid: firebaseUser.uid,
      email: email,
      name: name,
      username: username,
      phoneNumber: phoneNumber,
      userType: 'vendor',
      createdAt: DateTime.now(),
      isVerified: false,
      businessName: businessName,
      businessAddress: businessAddress,
    );
    await _api.createUser(_userToApiMap(appUser));
    return appUser;
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) throw Exception('Failed to login');
    // If backend returns 404 (user not in Postgres), create user from Firebase and retry
    final appUser = await _getUserDataOrCreateFromFirebase(firebaseUser);
    if (appUser == null) {
      throw Exception(
          'User data not found. Check backend is running and GET/POST /api/users are implemented.');
    }
    return appUser;
  }

  Future<void> signOut() async {
    FriendService.invalidateFriendsListCache();
    InnApiService.invalidateHomeFeedCache();
    InnApiService.invalidateVendorDirectoryCache();
    InnApiService.invalidateQuestionnaireCache();
    InnApiService.clearVendorByIdMemo();
    await _firebaseAuth.signOut();
    await _googleSignIn.signOut();
  }

  Future<AppUser> signInWithGoogle({String userType = 'user'}) async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) throw Exception('Google sign-in cancelled');

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    await _firebaseAuth.signInWithCredential(credential);
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) throw Exception('Failed to sign in with Google');

    AppUser? existingUser = await _getUserData(firebaseUser.uid);
    if (existingUser != null) return existingUser;

    final appUser = AppUser(
      uid: firebaseUser.uid,
      email: firebaseUser.email ?? '',
      name: firebaseUser.displayName ?? '',
      username: firebaseUser.email?.split('@')[0] ??
          'user${DateTime.now().millisecondsSinceEpoch}',
      phoneNumber: firebaseUser.phoneNumber ?? '',
      userType: userType,
      createdAt: DateTime.now(),
      isVerified: firebaseUser.emailVerified,
    );
    await _api.createUser(_userToApiMap(appUser));
    return appUser;
  }

  Future<AppUser> signInWithGoogleAsAdmin({required String adminKey}) async {
    final isValid = await isValidAdminKey(adminKey);
    if (!isValid) {
      throw Exception('Invalid or expired admin key. Access denied.');
    }
    return signInWithGoogle(userType: 'admin');
  }

  Future<void> resetPassword({required String email}) async {
    await _firebaseAuth.sendPasswordResetEmail(email: email);
  }

  /// Change password for email/password users.
  /// Re-authenticates with the current password, then updates to [newPassword].
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _firebaseAuth.currentUser;
    if (user == null) {
      throw Exception('No authenticated user');
    }
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw Exception(
          'Password change is only available for email/password accounts.');
    }
    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  Future<void> updateUserProfile({
    required String uid,
    String? name,
    String? username,
    String? phoneNumber,
    String? profilePhotoUrl,
  }) async {
    final updateData = <String, dynamic>{};
    if (name != null) updateData['name'] = name;
    if (username != null) updateData['username'] = username;
    if (phoneNumber != null) updateData['phoneNumber'] = phoneNumber;
    if (profilePhotoUrl != null) {
      updateData['profilePhotoUrl'] = profilePhotoUrl;
    }
    if (updateData.isNotEmpty) await _api.updateUser(uid, updateData);
  }

  Future<void> updateVendorProfile({
    required String uid,
    String? businessName,
    String? businessAddress,
    String? description,
    int? defaultCapacity,
    String? phoneNumber,
    String? coverPhotoUrl,
    String? profilePhotoUrl,
    List<String>? placePhotoUrls,
    Map<String, DayHours>? operatingHours,
    bool? isReservable,
    int? reservationSlotMinutes,
    String? partnerCategory,
    String? venueLocation,
    String? locationLink,
    int? priceRangeMin,
    int? priceRangeMax,
  }) async {
    final updateData = <String, dynamic>{};
    if (businessName != null) updateData['businessName'] = businessName;
    if (businessAddress != null) {
      updateData['businessAddress'] = businessAddress;
    }
    if (description != null) updateData['description'] = description;
    if (defaultCapacity != null) {
      updateData['defaultCapacity'] = defaultCapacity;
    }
    if (phoneNumber != null) updateData['phoneNumber'] = phoneNumber;
    if (coverPhotoUrl != null) updateData['coverPhotoUrl'] = coverPhotoUrl;
    if (profilePhotoUrl != null) {
      updateData['profilePhotoUrl'] = profilePhotoUrl;
    }
    if (placePhotoUrls != null) updateData['placePhotoUrls'] = placePhotoUrls;
    if (operatingHours != null) {
      updateData['operatingHours'] =
          operatingHours.map((k, v) => MapEntry(k, v.toMap()));
    }
    if (isReservable != null) updateData['isReservable'] = isReservable;
    if (reservationSlotMinutes != null) {
      updateData['reservationSlotMinutes'] = reservationSlotMinutes;
    }
    if (partnerCategory != null) {
      updateData['partnerCategory'] = partnerCategory;
    }
    if (venueLocation != null) updateData['venueLocation'] = venueLocation;
    if (locationLink != null) updateData['locationLink'] = locationLink;
    if (priceRangeMin != null) updateData['priceRangeMin'] = priceRangeMin;
    if (priceRangeMax != null) updateData['priceRangeMax'] = priceRangeMax;
    if (updateData.isNotEmpty) await _api.updateVendor(uid, updateData);
  }

  Future<bool> isUsernameAvailable(String username) async {
    try {
      final res = await _api.usernameAvailable(username);
      return res['available'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> isEmailAvailable(String email) async {
    try {
      final res = await _api.emailAvailable(email);
      return res['available'] as bool? ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Sign up as admin; validates [adminKey] then creates user with userType admin.
  Future<AppUser> signUpAdmin({
    required String email,
    required String password,
    required String name,
    required String username,
    required String phoneNumber,
    required String adminKey,
  }) async {
    final valid = await isValidAdminKey(adminKey);
    if (!valid) throw Exception('Invalid or expired admin key. Access denied.');
    return signUpUser(
      email: email,
      password: password,
      name: name,
      username: username,
      phoneNumber: phoneNumber,
      userType: 'admin',
    );
  }

  Map<String, dynamic> _userToApiMap(AppUser u) {
    final m = <String, dynamic>{
      'uid': u.uid,
      'email': u.email,
      'name': u.name,
      'username': u.username,
      'phoneNumber': u.phoneNumber,
      'userType': u.userType,
      'isVerified': u.isVerified,
    };
    m['createdAt'] = u.createdAt.toIso8601String();
    if (u.businessName != null) m['businessName'] = u.businessName;
    if (u.businessAddress != null) m['businessAddress'] = u.businessAddress;
    if (u.description != null) m['description'] = u.description;
    if (u.defaultCapacity != null) m['defaultCapacity'] = u.defaultCapacity;
    if (u.operatingHours != null) {
      m['operatingHours'] =
          u.operatingHours!.map((k, v) => MapEntry(k, v.toMap()));
    }
    if (u.coverPhotoUrl != null) m['coverPhotoUrl'] = u.coverPhotoUrl;
    if (u.profilePhotoUrl != null) m['profilePhotoUrl'] = u.profilePhotoUrl;
    if (u.placePhotoUrls != null) m['placePhotoUrls'] = u.placePhotoUrls;
    if (u.isReservable != null) m['isReservable'] = u.isReservable;
    if (u.reservationSlotMinutes != null) {
      m['reservationSlotMinutes'] = u.reservationSlotMinutes;
    }
    if (u.partnerCategory != null) m['partnerCategory'] = u.partnerCategory;
    if (u.priceRangeMin != null) m['priceRangeMin'] = u.priceRangeMin;
    if (u.priceRangeMax != null) m['priceRangeMax'] = u.priceRangeMax;
    return m;
  }
}
