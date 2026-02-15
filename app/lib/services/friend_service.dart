import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:app/models/user_model.dart';

class FriendService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ─────────────────────────────────────────────────────────────────
  // Search
  // ─────────────────────────────────────────────────────────────────

  /// Search users by username prefix
  Future<List<AppUser>> searchUsers(String query, String currentUid) async {
    if (query.trim().isEmpty) return [];

    final q = query.trim().toLowerCase();

    try {
      final snapshot = await _firestore
          .collection('users')
          .where('username', isGreaterThanOrEqualTo: q)
          .where('username', isLessThanOrEqualTo: '$q\uf8ff')
          .limit(20)
          .get();

      return snapshot.docs
          .map((doc) => AppUser.fromMap(doc.data(), doc.id))
          .where((user) => user.uid != currentUid && user.userType == 'user')
          .toList();
    } catch (e) {
      return [];
    }
  }

  // ─────────────────────────────────────────────────────────────────
  // Friend Requests
  // ─────────────────────────────────────────────────────────────────

  /// Send a friend request from [fromUid] to [toUid].
  /// If a reverse request already exists, auto-accepts it.
  Future<void> sendFriendRequest({
    required String fromUid,
    required String toUid,
  }) async {
    final requestId = '${fromUid}_$toUid';
    final reverseId = '${toUid}_$fromUid';

    try {
      // Already sent?
      final existing =
          await _firestore.collection('friend_requests').doc(requestId).get();
      if (existing.exists) return;

      // Reverse request exists? → auto-accept
      final reverse =
          await _firestore.collection('friend_requests').doc(reverseId).get();
      if (reverse.exists) {
        await acceptFriendRequest(reverseId);
        return;
      }

      // Already friends?
      if (await areFriends(fromUid, toUid)) return;

      // Create request
      await _firestore.collection('friend_requests').doc(requestId).set({
        'fromUid': fromUid,
        'toUid': toUid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      throw Exception('Failed to send friend request: $e');
    }
  }

  /// Accept a friend request and create the friendship.
  Future<void> acceptFriendRequest(String requestId) async {
    try {
      final doc =
          await _firestore.collection('friend_requests').doc(requestId).get();
      if (!doc.exists) return;

      final data = doc.data()!;
      final fromUid = data['fromUid'] as String;
      final toUid = data['toUid'] as String;

      // Create friendship (sorted ID so it's deterministic)
      final friendshipId = _getFriendshipId(fromUid, toUid);
      await _firestore.collection('friendships').doc(friendshipId).set({
        'users': [fromUid, toUid],
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Remove the request
      await _firestore.collection('friend_requests').doc(requestId).delete();
    } catch (e) {
      throw Exception('Failed to accept friend request: $e');
    }
  }

  /// Decline / cancel a friend request.
  Future<void> cancelFriendRequest(String requestId) async {
    try {
      await _firestore.collection('friend_requests').doc(requestId).delete();
    } catch (e) {
      throw Exception('Failed to cancel friend request: $e');
    }
  }

  /// Remove an existing friendship.
  Future<void> removeFriend(String uid1, String uid2) async {
    try {
      final friendshipId = _getFriendshipId(uid1, uid2);
      await _firestore.collection('friendships').doc(friendshipId).delete();
    } catch (e) {
      throw Exception('Failed to remove friend: $e');
    }
  }

  // ─────────────────────────────────────────────────────────────────
  // Queries / Streams
  // ─────────────────────────────────────────────────────────────────

  /// Check whether two users are already friends.
  Future<bool> areFriends(String uid1, String uid2) async {
    final friendshipId = _getFriendshipId(uid1, uid2);
    final doc =
        await _firestore.collection('friendships').doc(friendshipId).get();
    return doc.exists;
  }

  /// Real-time stream of friend UIDs for [uid].
  Stream<List<String>> getFriendsStream(String uid) {
    return _firestore
        .collection('friendships')
        .where('users', arrayContains: uid)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        final users = List<String>.from(doc['users']);
        return users.firstWhere((id) => id != uid, orElse: () => '');
      }).where((id) => id.isNotEmpty).toList();
    });
  }

  /// Real-time stream of received friend requests for [uid].
  Stream<List<Map<String, dynamic>>> getReceivedRequestsStream(String uid) {
    return _firestore
        .collection('friend_requests')
        .where('toUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();
    });
  }

  /// Real-time stream of sent friend requests from [uid].
  Stream<List<Map<String, dynamic>>> getSentRequestsStream(String uid) {
    return _firestore
        .collection('friend_requests')
        .where('fromUid', isEqualTo: uid)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return {'id': doc.id, ...doc.data()};
      }).toList();
    });
  }

  /// Fetch a single user by UID.
  Future<AppUser?> getUserByUid(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists) {
        return AppUser.fromMap(doc.data()!, doc.id);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // ─────────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────────

  /// Generate a deterministic friendship document ID.
  String _getFriendshipId(String uid1, String uid2) {
    final sorted = [uid1, uid2]..sort();
    return '${sorted[0]}_${sorted[1]}';
  }
}
