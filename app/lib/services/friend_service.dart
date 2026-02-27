import 'dart:async';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';

class FriendService {
  final InnApiService _api = InnApiService();
  static const Duration _pollInterval = Duration(seconds: 8);

  Future<List<AppUser>> searchUsers(String query, String currentUid) async {
    if (query.trim().isEmpty) return [];
    try {
      final items = await _api.searchUsers(query.trim());
      return items
          .map((e) {
            final map = Map<String, dynamic>.from(e as Map);
            final uid = map['uid'] as String? ?? map['id'] as String? ?? '';
            if (uid == currentUid) return null;
            if ((map['userType'] ?? map['user_type']) != 'user') return null;
            return AppUser.fromMap(map, uid);
          })
          .whereType<AppUser>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> sendFriendRequest({
    required String fromUid,
    required String toUid,
  }) async {
    try {
      await _api.sendFriendRequest(toUid);
    } catch (e) {
      throw Exception('Failed to send friend request: $e');
    }
  }

  Future<void> acceptFriendRequest(String requestId) async {
    try {
      await _api.acceptFriendRequest(requestId);
    } catch (e) {
      throw Exception('Failed to accept friend request: $e');
    }
  }

  Future<void> cancelFriendRequest(String requestId) async {
    try {
      await _api.cancelFriendRequest(requestId);
    } catch (e) {
      throw Exception('Failed to cancel friend request: $e');
    }
  }

  /// Removes friendship between current user and [otherUid]. Backend uses token to identify current user.
  Future<void> removeFriend(String currentUid, String otherUid) async {
    try {
      await _api.removeFriend(otherUid);
    } catch (e) {
      throw Exception('Failed to remove friend: $e');
    }
  }

  Future<bool> areFriends(String uid1, String uid2) async {
    try {
      final other = uid1 == uid2 ? uid1 : uid2;
      return await _api.areFriends(other);
    } catch (_) {
      return false;
    }
  }

  /// Stream of friend UIDs for [uid] (polling).
  Stream<List<String>> getFriendsStream(String uid) {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final items = await _api.getFriends();
      return items
          .map((e) {
            if (e is String) return e;
            final map = e is Map ? Map<String, dynamic>.from(e) : null;
            if (map == null) return null;
            final id = map['uid'] ?? map['userId'] ?? map['id'];
            return id?.toString();
          })
          .whereType<String>()
          .toList();
    });
  }

  Stream<List<Map<String, dynamic>>> getReceivedRequestsStream(String uid) {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final items = await _api.getReceivedRequests();
      return items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    });
  }

  Stream<List<Map<String, dynamic>>> getSentRequestsStream(String uid) {
    return Stream.periodic(_pollInterval, (_) {}).asyncMap((_) async {
      final items = await _api.getSentRequests();
      return items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    });
  }

  Future<AppUser?> getUserByUid(String uid) async {
    try {
      final map = await _api.getUser(uid);
      return AppUser.fromMap(map, uid);
    } catch (_) {
      return null;
    }
  }
}
