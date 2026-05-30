import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint, kDebugMode;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_offline_cache.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/vendor/vendor_language_controller.dart';

/// Maps Firebase Auth failures to short, user-facing messages (no `[firebase_auth/...]` noise).
Exception _firebaseAuthUserMessage(FirebaseAuthException e) {
  switch (e.code) {
    case 'network-request-failed':
      return Exception(
        'Could not reach the sign-in service. Check your internet connection and try again. '
        'If you use a VPN or strict firewall, try another network.',
      );
    case 'invalid-email':
      return Exception('Please enter a valid email address.');
    case 'user-disabled':
      return Exception('This account has been disabled.');
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return Exception('Incorrect email or password. Please try again.');
    case 'too-many-requests':
      return Exception('Too many attempts. Please wait a moment and try again.');
    case 'operation-not-allowed':
      return Exception('This sign-in method is not enabled for the app.');
    case 'email-already-in-use':
      return Exception('An account already exists for this email.');
    case 'weak-password':
      return Exception('Password is too weak. Choose a stronger password.');
    case 'requires-recent-login':
      return Exception('Please sign in again to complete this action.');
    default:
      final msg = e.message;
      if (msg != null && msg.isNotEmpty && !msg.startsWith('[')) {
        return Exception(msg);
      }
      return Exception('Sign-in failed. Please try again.');
  }
}

/// Retries transient Firebase Auth network errors (common on flaky Wi‑Fi / mobile).
Future<T> _withFirebaseAuthRetry<T>(Future<T> Function() fn) async {
  const maxAttempts = 3;
  for (var attempt = 1; attempt <= maxAttempts; attempt++) {
    try {
      return await fn();
    } on FirebaseAuthException catch (e) {
      final retryable = e.code == 'network-request-failed' && attempt < maxAttempts;
      if (retryable) {
        await Future<void>.delayed(Duration(milliseconds: 400 * attempt));
        continue;
      }
      rethrow;
    }
  }
  throw StateError('_withFirebaseAuthRetry: exhausted attempts');
}

class AuthService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final InnApiService _api = InnApiService();
  late final GoogleSignIn _googleSignIn;

  /// Coalesces concurrent profile loads (stream + [login]) and short TTL reuse across [AuthService] instances.
  static AppUser? _profileCacheUser;
  static String? _profileCacheUid;
  static DateTime? _profileCacheAt;
  static Future<AppUser?>? _profileInFlight;
  static String? _profileInFlightUid;
  static const Duration _kProfileCacheTtl = Duration(seconds: 15);

  /// Clears coalesced profile state (call on sign-out; optional after self profile PATCH).
  static void clearProfileLoadCache() {
    _profileCacheUser = null;
    _profileCacheUid = null;
    _profileCacheAt = null;
    _profileInFlight = null;
    _profileInFlightUid = null;
  }

  /// When [refreshCurrentUser] loads a new profile, the auth shell merges it in
  /// (Firebase [authStateChanges] does not re-emit for the same session). Static so any
  /// [AuthService] instance triggers the same listener.
  static void Function(AppUser? updated)? onProfileRefreshed;

  AuthService() {
    final webClientId = dotenv.env['INN_GOOGLE_WEB_CLIENT_ID'] ??
        const String.fromEnvironment('INN_GOOGLE_WEB_CLIENT_ID');
    final normalizedWebClientId = webClientId.trim();
    if (kIsWeb && normalizedWebClientId.isNotEmpty) {
      _googleSignIn = GoogleSignIn(clientId: normalizedWebClientId);
    } else {
      _googleSignIn = GoogleSignIn();
      if (kIsWeb && normalizedWebClientId.isEmpty) {
        debugPrint(
          'IN Auth: INN_GOOGLE_WEB_CLIENT_ID not set; using default GoogleSignIn web config.',
        );
      }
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

  /// Clears the profile cache and fetches the latest self profile from the backend.
  Future<AppUser?> refreshCurrentUser() async {
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) return null;
    clearProfileLoadCache();
    final u = await _resolveSelfAppUser(
      firebaseUser,
      createIfMissing: true,
    );
    AuthService.onProfileRefreshed?.call(u);
    return u;
  }

  /// Fetch another user by uid (friends) or self when [FirebaseAuth.currentUser] matches [uid].
  Future<AppUser?> _getUserData(String uid) async {
    final cur = _firebaseAuth.currentUser;
    if (cur != null && cur.uid == uid) {
      try {
        return await _resolveSelfAppUser(cur, createIfMissing: false);
      } catch (_) {
        return null;
      }
    }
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

  /// Fetch current user via [InnApiService.getCurrentUser] (`GET /api/users/me`).
  /// If [createIfMissing] and Postgres has no row (404), creates from Firebase then refetches.
  /// Uses static in-flight coalescing + short TTL so [login] and [authStateChanges] share one request.
  Future<AppUser?> _getUserDataOrCreateFromFirebase(User firebaseUser) async {
    return _resolveSelfAppUser(firebaseUser, createIfMissing: true);
  }

  Future<AppUser?> _resolveSelfAppUser(
    User firebaseUser, {
    required bool createIfMissing,
  }) async {
    final uid = firebaseUser.uid;

    if (_profileCacheUid == uid &&
        _profileCacheUser != null &&
        _profileCacheAt != null) {
      if (DateTime.now().difference(_profileCacheAt!) < _kProfileCacheTtl) {
        if (kDebugMode) {
          debugPrint('[IN perf] Auth: profile cache hit uid=$uid');
        }
        return _profileCacheUser;
      }
    }

    if (_profileInFlightUid == uid && _profileInFlight != null) {
      if (kDebugMode) {
        debugPrint('[IN perf] Auth: profile in-flight coalesced uid=$uid');
      }
      return _profileInFlight!;
    }

    debugPrint('IN Auth: fetching user from backend for uid=$uid (GET /api/users/me)');
    final future = _loadSelfFromBackendImpl(firebaseUser, createIfMissing: createIfMissing)
        .then((user) {
      if (user != null) {
        _profileCacheUser = user;
        _profileCacheUid = uid;
        _profileCacheAt = DateTime.now();
      }
      return user;
    }).whenComplete(() {
      if (_profileInFlightUid == uid) {
        _profileInFlight = null;
        _profileInFlightUid = null;
      }
    });

    _profileInFlight = future;
    _profileInFlightUid = uid;
    return future;
  }

  Future<AppUser?> _loadSelfFromBackendImpl(
    User firebaseUser, {
    required bool createIfMissing,
  }) async {
    final uid = firebaseUser.uid;
    try {
      final res = await _api.getCurrentUser();
      debugPrint('IN Auth: backend returned user data');
      return AppUser.fromMap(res, uid);
    } on ApiException catch (e) {
      debugPrint('IN Auth: backend error ${e.statusCode} ${e.message}');
      if (e.statusCode == 404) {
        if (!createIfMissing) {
          return null;
        }
        try {
          final email = firebaseUser.email ?? '';
          final map = <String, dynamic>{
            'uid': uid,
            'email': email.isNotEmpty ? email : '$uid@inn.local',
            'name': (firebaseUser.displayName ?? firebaseUser.email ?? 'User')
                    .toString()
                    .trim()
                    .isEmpty
                ? 'User'
                : (firebaseUser.displayName ?? firebaseUser.email ?? 'User'),
            'username':
                firebaseUser.email != null && firebaseUser.email!.isNotEmpty
                    ? firebaseUser.email!.split('@').first
                    : 'user${uid.substring(0, 8)}',
            'phoneNumber': firebaseUser.phoneNumber ?? '',
            'userType': 'user',
            'createdAt': DateTime.now().toIso8601String(),
          };
          await _api.createUser(map);
          final res = await _api.getCurrentUser();
          return AppUser.fromMap(res, uid);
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
    String? adminProvisioningKey,
  }) async {
    final UserCredential userCredential;
    try {
      userCredential = await _withFirebaseAuthRetry(() async {
        return _firebaseAuth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      });
    } on FirebaseAuthException catch (e) {
      throw _firebaseAuthUserMessage(e);
    }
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
    );
    await _api.createUser(
      _userToApiMap(appUser),
      adminProvisioningKey: adminProvisioningKey,
    );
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
    String? username,
    required String phoneNumber,
    String? businessName,
    String? businessAddress,
  }) async {
    final UserCredential userCredential;
    try {
      userCredential = await _withFirebaseAuthRetry(() async {
        return _firebaseAuth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      });
    } on FirebaseAuthException catch (e) {
      throw _firebaseAuthUserMessage(e);
    }
    final firebaseUser = userCredential.user;
    if (firebaseUser == null) throw Exception('Failed to create user');

    final normalizedUsername = (username ?? '').trim();
    final generatedUsername = normalizedUsername.isNotEmpty
        ? normalizedUsername
        : 'vendor_${firebaseUser.uid.substring(0, 8)}';

    final appUser = AppUser(
      uid: firebaseUser.uid,
      email: email,
      name: name,
      username: generatedUsername,
      phoneNumber: phoneNumber,
      userType: 'vendor',
      createdAt: DateTime.now(),
      businessName: businessName?.trim().isEmpty == true ? null : businessName,
      businessAddress: businessAddress,
    );
    await _api.createUser(_userToApiMap(appUser));
    return appUser;
  }

  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    try {
      await _withFirebaseAuthRetry(() async {
        await _firebaseAuth.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      });
    } on FirebaseAuthException catch (e) {
      throw _firebaseAuthUserMessage(e);
    }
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
    VendorLanguageController.setLanguageCode('en');
    clearProfileLoadCache();
    FriendService.invalidateFriendsListCache();
    InnApiService.invalidateHomeFeedCache();
    await InnApiService.clearPersistedHomeFeed();
    await PlanOfflineCache.clearAll();
    InnApiService.invalidateVendorDirectoryCache();
    InnApiService.invalidateQuestionnaireCache();
    InnApiService.clearVendorByIdMemo();
    InnApiService.clearSplitPaymentsCache();
    await _firebaseAuth.signOut();
    await _googleSignIn.signOut();
  }

  Future<AppUser> signInWithGoogle({
    String userType = 'user',
    String? adminProvisioningKey,
  }) async {
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) throw Exception('Google sign-in cancelled');

    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    try {
      await _withFirebaseAuthRetry(() async {
        await _firebaseAuth.signInWithCredential(credential);
      });
    } on FirebaseAuthException catch (e) {
      throw _firebaseAuthUserMessage(e);
    }
    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) throw Exception('Failed to sign in with Google');
    final firebaseIdToken = await firebaseUser.getIdToken();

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
    );
    final body = _userToApiMap(appUser);
    body['authProvider'] = 'google';
    body['firebaseSignInProvider'] = 'google.com';
    if (firebaseIdToken != null && firebaseIdToken.isNotEmpty) {
      body['firebaseIdToken'] = firebaseIdToken;
    }
    await _api.createUser(
      body,
      adminProvisioningKey: adminProvisioningKey,
    );
    return appUser;
  }

  Future<AppUser> signInWithGoogleAsAdmin({required String adminKey}) async {
    final isValid = await isValidAdminKey(adminKey);
    if (!isValid) {
      throw Exception('Invalid or expired admin key. Access denied.');
    }
    return signInWithGoogle(
      userType: 'admin',
      adminProvisioningKey: adminKey,
    );
  }

  Future<void> resetPassword({required String email}) async {
    try {
      await _withFirebaseAuthRetry(() async {
        await _firebaseAuth.sendPasswordResetEmail(email: email);
      });
    } on FirebaseAuthException catch (e) {
      throw _firebaseAuthUserMessage(e);
    }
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
    try {
      await _withFirebaseAuthRetry(() async {
        await user.reauthenticateWithCredential(credential);
      });
      await _withFirebaseAuthRetry(() async {
        await user.updatePassword(newPassword);
      });
    } on FirebaseAuthException catch (e) {
      throw _firebaseAuthUserMessage(e);
    }
  }

  Future<void> updateUserProfile({
    required String uid,
    String? name,
    String? username,
    String? phoneNumber,
    String? profilePhotoUrl,
    String? bio,
    String? instagramUrl,
  }) async {
    final updateData = <String, dynamic>{};
    if (name != null) updateData['name'] = name;
    if (username != null) updateData['username'] = username;
    if (phoneNumber != null) updateData['phoneNumber'] = phoneNumber;
    if (profilePhotoUrl != null) {
      updateData['profilePhotoUrl'] = profilePhotoUrl;
    }
    if (bio != null) {
      final trimmed = bio.trim();
      updateData['bio'] = trimmed.isEmpty ? null : trimmed;
    }
    if (instagramUrl != null) {
      final trimmed = instagramUrl.trim();
      updateData['instagramUrl'] = trimmed.isEmpty ? null : trimmed;
    }
    if (updateData.isNotEmpty) {
      await _api.updateUser(uid, updateData);
      clearProfileLoadCache();
    }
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
    if (updateData.isNotEmpty) {
      await _api.updateVendor(uid, updateData);
      clearProfileLoadCache();
    }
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
      adminProvisioningKey: adminKey,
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
