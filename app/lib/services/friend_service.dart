import 'dart:async';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';

class FriendService {
  final InnApiService _api = InnApiService();

  /// Coalesces overlapping [getFriends] calls (e.g. StreamBuilder rebuild spam).
  static Future<List<String>>? _friendsInFlight;

  /// Last successful friend-uid list for the current session (token user).
  /// Survives profile tab being disposed; cleared by [invalidateFriendsListCache] / sign-out.
  static List<String>? _friendIdsCache;

  /// Cached profiles so [FutureBuilder] rebuilds do not re-hit the API.
  static final Map<String, AppUser?> _userByUidCache = {};

  /// Snapshot for UI init without a network round-trip (e.g. reopening Profile).
  static List<String>? get cachedFriendIds =>
      _friendIdsCache == null ? null : List<String>.from(_friendIdsCache!);

  /// Trims and strips one leading `@` so `@alex` matches username `alex` and search APIs stay consistent.
  static String normalizeFriendSearchQuery(String raw) {
    var s = raw.trim();
    if (s.startsWith('@')) {
      s = s.substring(1).trimLeft();
    }
    return s;
  }

  Future<List<AppUser>> searchUsers(String query, String currentUid) async {
    try {
      final q = normalizeFriendSearchQuery(query);
      if (q.isEmpty) return [];
      final items = await _api.searchUsers(q);
      return _mapToUsers(items, currentUid);
    } catch (e) {
      return [];
    }
  }

  /// Fetches all regular users for the Discover browse list.
  /// Throws on error so callers can surface it in the UI.
  Future<List<AppUser>> getAllUsers(String currentUid) async {
    final items = await _api.getAllUsers();
    return _mapToUsers(items, currentUid);
  }

  List<AppUser> _mapToUsers(List<dynamic> items, String currentUid) {
    return items
        .map((e) {
          final map = Map<String, dynamic>.from(e as Map);
          final uid = map['uid'] as String? ?? map['id'] as String? ?? '';
          if (uid.isEmpty || uid == currentUid) return null;
          final type = (map['userType'] ?? map['user_type'])?.toString();
          if (type != null && type != 'user') return null;
          return AppUser.fromMap(map, uid);
        })
        .whereType<AppUser>()
        .toList();
  }

  /// Returns true when the request was immediately completed (mutual pending → friendship).
  Future<bool> sendFriendRequest({
    required String fromUid,
    required String toUid,
  }) async {
    try {
      final res = await _api.sendFriendRequest(toUid);
      return res['becameFriends'] == true;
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

  /// Clears memoized user futures + profile cache so the next loads hit the network.
  /// Call after accept/decline/remove friend or pull-to-refresh.
  static void invalidateFriendsListCache() {
    _friendIdsCache = null;
    clearUserByUidMemoFutures();
    invalidateUserProfileCache();
  }

  /// Clears cached user profiles (one uid or entire map).
  static void invalidateUserProfileCache([String? uid]) {
    if (uid != null) {
      _userByUidCache.remove(uid);
      _userByUidMemoFutures.remove(uid);
    } else {
      _userByUidCache.clear();
      _userByUidMemoFutures.clear();
    }
  }

  /// Friend count for profile header. Always hits the API unless [forceRefresh] is false
  /// and the request fails (then falls back to cached list length).
  Future<int> getFriendsCount({bool forceRefresh = false}) async {
    try {
      return await _api.getFriendsCount();
    } catch (_) {
      if (!forceRefresh && _friendIdsCache != null) {
        return _friendIdsCache!.length;
      }
      return _friendIdsCache?.length ?? 0;
    }
  }

  /// Friend count for another user (requires friendship on the server).
  Future<int> getFriendsCountForUser(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return 0;
    try {
      final profile = await _api.getUser(id, bypassCache: true);
      final isFriend =
          profile['isFriend'] == true || profile['is_friend'] == true;
      if (!isFriend) return 0;
      final fromProfile = InnApiService.countFieldFromMap(
        profile,
        keys: const ['friendsCount', 'friends_count', 'count'],
      );
      if (fromProfile != null) return fromProfile;
    } catch (_) {}
    try {
      return await _api.getUserFriendsCount(id);
    } catch (_) {
      return 0;
    }
  }

  /// One-shot fetch of friend UIDs. Overlapping calls share one HTTP request.
  /// Uses [_friendIdsCache] so leaving Profile and returning does not call the API again
  /// until [invalidateFriendsListCache] or pull-to-refresh.
  Future<List<String>> getFriends({bool forceRefresh = false}) async {
    if (!forceRefresh && _friendIdsCache != null) {
      return List<String>.from(_friendIdsCache!);
    }
    if (_friendsInFlight != null) {
      final ids = await _friendsInFlight!;
      return List<String>.from(ids);
    }
    final future = _fetchAndRememberFriendIds(forceRefresh: forceRefresh);
    _friendsInFlight = future;
    try {
      final ids = await future;
      return List<String>.from(ids);
    } finally {
      if (identical(_friendsInFlight, future)) {
        _friendsInFlight = null;
      }
    }
  }

  /// Friend profiles for list tiles (photo, name, username). Prefer over per-uid fetches.
  Future<List<AppUser>> getFriendUsers({bool forceRefresh = false}) async {
    try {
      final items = await _api.getFriends(bypassCache: forceRefresh);
      final users = items
          .map((e) => _mapFriendItemToUser(e))
          .whereType<AppUser>()
          .toList();
      _friendIdsCache = users.map((u) => u.uid).toList();
      for (final u in users) {
        _userByUidCache[u.uid] = u;
      }
      return users;
    } catch (_) {
      return [];
    }
  }

  static AppUser? _mapFriendItemToUser(dynamic raw) {
    if (raw is String) {
      final id = raw.trim();
      if (id.isEmpty) return null;
      return AppUser(
        uid: id,
        name: '',
        username: '',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      );
    }
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final id = (map['uid'] ?? map['userId'] ?? map['id'] ?? '').toString().trim();
    if (id.isEmpty) return null;
    return AppUser.fromMap(map, id);
  }

  Future<List<String>> _fetchAndRememberFriendIds({bool forceRefresh = false}) async {
    final ids = await _fetchFriendIds(forceRefresh: forceRefresh);
    _friendIdsCache = List<String>.from(ids);
    return _friendIdsCache!;
  }

  Future<List<String>> _fetchFriendIds({bool forceRefresh = false}) async {
    try {
      final items = await _api.getFriends(bypassCache: forceRefresh);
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
    } catch (_) {
      return [];
    }
  }

  /// Prefer explicit [getFriends] + state in UI. If you use this stream, **reuse the same
  /// Stream instance** (e.g. store in `late final` in [initState]) — do not call in [build].
  Stream<List<String>> getFriendsStream(String uid) async* {
    yield await getFriends();
  }

  Stream<List<Map<String, dynamic>>> getReceivedRequestsStream(String uid) async* {
    final items = await _api.getReceivedRequests();
    yield items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Stream<List<Map<String, dynamic>>> getSentRequestsStream(String uid) async* {
    final items = await _api.getSentRequests();
    yield items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<AppUser?> getUserByUid(String uid, {bool bypassCache = false}) async {
    if (!bypassCache && _userByUidCache.containsKey(uid)) {
      return _userByUidCache[uid];
    }
    try {
      final map = await _api.getUser(uid, bypassCache: bypassCache);
      final u = AppUser.fromMap(map, uid);
      _userByUidCache[uid] = u;
      return u;
    } catch (_) {
      return null;
    }
  }

  /// Stable [Future] per uid for [FutureBuilder] (same instance across rebuilds).
  Future<AppUser?> getUserByUidMemo(String uid, {bool bypassCache = false}) {
    if (bypassCache) {
      invalidateUserProfileCache(uid);
    }
    return _userByUidMemoFutures.putIfAbsent(
      uid,
      () => getUserByUid(uid, bypassCache: bypassCache),
    );
  }

  static final Map<String, Future<AppUser?>> _userByUidMemoFutures = {};

  static void clearUserByUidMemoFutures() {
    _userByUidMemoFutures.clear();
  }
}
