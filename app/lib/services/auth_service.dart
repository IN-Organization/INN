import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';

class AuthService {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  late final GoogleSignIn _googleSignIn;

  AuthService() {
    // Initialize GoogleSignIn only on non-web platforms
    if (!kIsWeb) {
      _googleSignIn = GoogleSignIn();
    } else {
      // On web, pass clientId when you have it configured
      _googleSignIn = GoogleSignIn(
        clientId: 'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com',
      );
    }
  }

  // Stream to listen to auth state changes
  Stream<AppUser?> authStateChanges() {
    return _firebaseAuth
        .authStateChanges()
        .asyncMap((User? firebaseUser) async {
      if (firebaseUser == null) {
        return null;
      }
      return await _getUserData(firebaseUser.uid);
    });
  }

  // Get current user
  Future<AppUser?> getCurrentUser() async {
    User? firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) {
      return null;
    }
    return await _getUserData(firebaseUser.uid);
  }

  // Fetch user data from Firestore
  Future<AppUser?> _getUserData(String uid) async {
    try {
      DocumentSnapshot doc =
          await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return AppUser.fromMap(doc.data() as Map<String, dynamic>, uid);
      }
      return null;
    } catch (e) {
      throw Exception('Error fetching user data: $e');
    }
  }

  // Sign up with email and password
  Future<AppUser> signUpUser({
    required String email,
    required String password,
    required String name,
    required String username,
    required String phoneNumber,
    String userType = 'user',
  }) async {
    try {
      // Create user in Firebase Auth
      UserCredential userCredential =
          await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw Exception('Failed to create user');
      }

      // Create user document in Firestore
      AppUser appUser = AppUser(
        uid: firebaseUser.uid,
        email: email,
        name: name,
        username: username,
        phoneNumber: phoneNumber,
        userType: userType,
        createdAt: DateTime.now(),
        isVerified: false,
      );

      await _firestore
          .collection('users')
          .doc(firebaseUser.uid)
          .set(appUser.toMap());

      return appUser;
    } on FirebaseAuthException catch (e) {
      throw Exception('Sign up error: ${e.message}');
    }
  }

  // Verify admin key from Firestore
  Future<bool> isValidAdminKey(String adminKey) async {
    try {
      DocumentSnapshot doc =
          await _firestore.collection('admin_keys').doc('valid_keys').get();

      if (doc.exists) {
        List<dynamic> keys = doc['keys'] ?? [];
        return keys.contains(adminKey);
      }
      return false;
    } catch (e) {
      throw Exception('Error verifying admin key: $e');
    }
  }

  // Sign up as User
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

  // Sign up as Vendor
  Future<AppUser> signUpAsVendor({
    required String email,
    required String password,
    required String name,
    required String username,
    required String phoneNumber,
    required String businessName,
    required String businessAddress,
  }) async {
    try {
      // Create user in Firebase Auth
      UserCredential userCredential =
          await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw Exception('Failed to create user');
      }

      // Create vendor document in Firestore with additional vendor fields
      AppUser appUser = AppUser(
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

      // Store user data with vendor-specific fields
      Map<String, dynamic> userData = appUser.toMap();
      await _firestore.collection('users').doc(firebaseUser.uid).set(userData);

      return appUser;
    } on FirebaseAuthException catch (e) {
      throw Exception('Sign up error: ${e.message}');
    }
  }

  // Login with email and password
  Future<AppUser> login({
    required String email,
    required String password,
  }) async {
    try {
      UserCredential userCredential =
          await _firebaseAuth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      User? firebaseUser = userCredential.user;
      if (firebaseUser == null) {
        throw Exception('Failed to login');
      }

      AppUser? appUser = await _getUserData(firebaseUser.uid);
      if (appUser == null) {
        throw Exception('User data not found');
      }

      return appUser;
    } on FirebaseAuthException catch (e) {
      throw Exception('Login error: ${e.message}');
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
      await _googleSignIn.signOut();
    } catch (e) {
      throw Exception('Sign out error: $e');
    }
  }

  // Google Sign-In
  Future<AppUser> signInWithGoogle({String userType = 'user'}) async {
    try {
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        throw Exception('Google sign-in cancelled');
      }

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      UserCredential userCredential =
          await _firebaseAuth.signInWithCredential(credential);
      User? firebaseUser = userCredential.user;

      if (firebaseUser == null) {
        throw Exception('Failed to sign in with Google');
      }

      // Check if user already exists in Firestore
      AppUser? existingUser = await _getUserData(firebaseUser.uid);

      if (existingUser != null) {
        return existingUser;
      }

      // Create new user document for first-time Google sign-in
      AppUser appUser = AppUser(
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

      await _firestore
          .collection('users')
          .doc(firebaseUser.uid)
          .set(appUser.toMap());

      return appUser;
    } on FirebaseAuthException catch (e) {
      throw Exception('Google sign-in error: ${e.message}');
    }
  }

  // Google Sign-In as Admin (requires admin key verification)
  Future<AppUser> signInWithGoogleAsAdmin({required String adminKey}) async {
    // Verify admin key from Firestore
    bool isValid = await isValidAdminKey(adminKey);

    if (!isValid) {
      throw Exception('Invalid or expired admin key. Access denied.');
    }

    return signInWithGoogle(userType: 'admin');
  }

  Future<void> resetPassword({required String email}) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      throw Exception('Password reset error: ${e.message}');
    }
  }

  // Update user profile
  Future<void> updateUserProfile({
    required String uid,
    String? name,
    String? phoneNumber,
  }) async {
    try {
      Map<String, dynamic> updateData = {};
      if (name != null) updateData['name'] = name;
      if (phoneNumber != null) updateData['phoneNumber'] = phoneNumber;

      if (updateData.isNotEmpty) {
        await _firestore.collection('users').doc(uid).update(updateData);
      }
    } catch (e) {
      throw Exception('Profile update error: $e');
    }
  }

  /// Update vendor profile (business info + operating hours + photos + phone).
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
  }) async {
    try {
      final Map<String, dynamic> updateData = {};
      if (businessName != null) updateData['businessName'] = businessName;
      if (businessAddress != null) updateData['businessAddress'] = businessAddress;
      if (description != null) updateData['description'] = description;
      if (defaultCapacity != null) updateData['defaultCapacity'] = defaultCapacity;
      if (phoneNumber != null) updateData['phoneNumber'] = phoneNumber;
      if (coverPhotoUrl != null) updateData['coverPhotoUrl'] = coverPhotoUrl;
      if (profilePhotoUrl != null) updateData['profilePhotoUrl'] = profilePhotoUrl;
      if (placePhotoUrls != null) updateData['placePhotoUrls'] = placePhotoUrls;
      if (operatingHours != null) {
        updateData['operatingHours'] = operatingHours.map((k, v) => MapEntry(k, v.toMap()));
      }

      if (updateData.isNotEmpty) {
        await _firestore.collection('users').doc(uid).update(updateData);
      }
    } catch (e) {
      throw Exception('Vendor profile update error: $e');
    }
  }

  // Check if username is available
  Future<bool> isUsernameAvailable(String username) async {
    try {
      QuerySnapshot result = await _firestore
          .collection('users')
          .where('username', isEqualTo: username)
          .limit(1)
          .get();
      return result.docs.isEmpty;
    } catch (e) {
      throw Exception('Error checking username: $e');
    }
  }

  // Check if email is available
  Future<bool> isEmailAvailable(String email) async {
    try {
      QuerySnapshot result = await _firestore
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      return result.docs.isEmpty;
    } catch (e) {
      throw Exception('Error checking email: $e');
    }
  }
}
