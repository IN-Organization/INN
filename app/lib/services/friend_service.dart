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

  /// Friend count for profile header. Uses cached list length when available;
  /// otherwise hits the lightweight count endpoint (not the full friends list).
  Future<int> getFriendsCount({bool forceRefresh = false}) async {
    if (!forceRefresh && _friendIdsCache != null) {
      return _friendIdsCache!.length;
    }
    try {
      return await _api.getFriendsCount();
    } catch (_) {
      return _friendIdsCache?.length ?? 0;
    }
  }

  /// One-shot fetch of friend UIDs. Overlapping calls share one HTTP request.
  /// Uses [_friendIdsCache] so leaving Profile and returning does not call the API again
  /// until [invalidateFriendsListCache] or pull-to-refresh.
  Future<List<String>> getFriends() async {
    if (_friendIdsCache != null) {
      return List<String>.from(_friendIdsCache!);
    }
    if (_friendsInFlight != null) {
      final ids = await _friendsInFlight!;
      return List<String>.from(ids);
    }
    final future = _fetchAndRememberFriendIds();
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

  Future<List<String>> _fetchAndRememberFriendIds() async {
    final ids = await _fetchFriendIds();
    _friendIdsCache = List<String>.from(ids);
    return _friendIdsCache!;
  }

  Future<List<String>> _fetchFriendIds() async {
    try {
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

  Future<AppUser?> getUserByUid(String uid) async {
    if (_userByUidCache.containsKey(uid)) {
      return _userByUidCache[uid];
    }
    try {
      final map = await _api.getUser(uid);
      final u = AppUser.fromMap(map, uid);
      _userByUidCache[uid] = u;
      return u;
    } catch (_) {
      return null;
    }
  }

  /// Stable [Future] per uid for [FutureBuilder] (same instance across rebuilds).
  Future<AppUser?> getUserByUidMemo(String uid) {
    return _userByUidMemoFutures.putIfAbsent(uid, () => getUserByUid(uid));
  }

  static final Map<String, Future<AppUser?>> _userByUidMemoFutures = {};

  static void clearUserByUidMemoFutures() {
    _userByUidMemoFutures.clear();
  }
}
