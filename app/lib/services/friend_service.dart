import 'dart:async';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';

/// Result of loading the Friends screen (list + incoming/outgoing requests).
class FriendsScreenLoadResult {
  final List<AppUser> friends;
  final List<Map<String, dynamic>> receivedRequests;
  final List<AppUser> sentRequests;
  final String? friendsError;
  final String? requestsError;
  final String? sentError;

  const FriendsScreenLoadResult({
    required this.friends,
    required this.receivedRequests,
    this.sentRequests = const [],
    this.friendsError,
    this.requestsError,
    this.sentError,
  });
}

class FriendService {
  final InnApiService _api = InnApiService();

  /// Coalesces overlapping [getFriends] calls (e.g. StreamBuilder rebuild spam).
  static Future<List<String>>? _friendsInFlight;

  /// Coalesces overlapping full [loadFriendsScreen] calls.
  static Future<FriendsScreenLoadResult>? _friendsScreenLoadInFlight;

  /// Last successful friend-uid list for the current session (token user).
  /// Survives profile tab being disposed; cleared by [invalidateFriendsListCache] / sign-out.
  static List<String>? _friendIdsCache;

  /// Cached profiles so [FutureBuilder] rebuilds do not re-hit the API.
  static final Map<String, AppUser?> _userByUidCache = {};

  /// Snapshot for UI init without a network round-trip (e.g. reopening Profile).
  static List<String>? get cachedFriendIds =>
      _friendIdsCache == null ? null : List<String>.from(_friendIdsCache!);

  /// Builds a minimal [AppUser] from a friend-request API row (avoids N+1 profile fetches).
  static AppUser? userFromFriendRequestRow(
    Map<String, dynamic> req, {
    required bool incoming,
  }) {
    final uid = (incoming
            ? (req['fromUid'] ??
                req['fromUserId'] ??
                req['from_user_id'] ??
                req['senderId'] ??
                req['sender_id'])
            : (req['toUid'] ??
                req['toUserId'] ??
                req['to_user_id'] ??
                req['recipientId']))
        ?.toString()
        .trim();
    if (uid == null || uid.isEmpty) return null;
    final name = (req['fullName'] ?? req['full_name'] ?? '').toString().trim();
    var username = (req['username'] ?? '').toString().trim();
    if (username.startsWith('@')) {
      username = username.substring(1);
    }
    final photo = (req['profilePhotoUrl'] ?? req['profile_photo_url'])
        ?.toString()
        .trim();
    return AppUser(
      uid: uid,
      name: name.isNotEmpty ? name : (username.isNotEmpty ? username : 'User'),
      username: username,
      email: '',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime.fromMillisecondsSinceEpoch(0),
      profilePhotoUrl: photo != null && photo.isNotEmpty ? photo : null,
    );
  }

  /// Outgoing pending requests as [AppUser] rows (name, username, photo from API).
  static List<AppUser> usersFromOutgoingRequestRows(List<dynamic> items) {
    return items
        .whereType<Map>()
        .map((e) => userFromFriendRequestRow(
              Map<String, dynamic>.from(e),
              incoming: false,
            ))
        .whereType<AppUser>()
        .toList();
  }

  /// GET /api/friends/requests/sent — profiles for "Requested" UI.
  Future<List<AppUser>> getOutgoingRequestUsers({int? maxAttempts}) async {
    final items = await _api.getSentRequests(maxAttempts: maxAttempts);
    return usersFromOutgoingRequestRows(items);
  }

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

  /// Paginated discover list (excludes friends and pending requests server-side).
  /// Falls back to [getAllUsers] when `/api/friends/discover` is not deployed yet.
  Future<({List<AppUser> users, bool hasMore})> discoverUsers(
    String currentUid, {
    int limit = 50,
    int offset = 0,
  }) async {
    try {
      final page = await _api.getDiscoverUsers(limit: limit, offset: offset);
      return (
        users: _mapToUsers(page.items, currentUid),
        hasMore: page.hasMore,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404 || e.statusCode == 405) {
        return _discoverUsersViaAllUsers(
          currentUid,
          limit: limit,
          offset: offset,
        );
      }
      rethrow;
    }
  }

  Future<({List<AppUser> users, bool hasMore})> _discoverUsersViaAllUsers(
    String currentUid, {
    required int limit,
    required int offset,
  }) async {
    final items = await _api.getAllUsers(limit: limit, offset: offset);
    final users = _mapToUsers(items, currentUid);
    return (users: users, hasMore: items.length >= limit);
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
    _friendsScreenLoadInFlight = null;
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

  /// Friend count for profile header. Uses [_friendIdsCache] when fresh unless [forceRefresh].
  Future<int> getFriendsCount({bool forceRefresh = false}) async {
    if (!forceRefresh && _friendIdsCache != null) {
      return _friendIdsCache!.length;
    }
    try {
      final count = await _api.getFriendsCount(bypassCache: forceRefresh);
      return count;
    } catch (_) {
      return _friendIdsCache?.length ?? 0;
    }
  }

  /// Friend profiles for another user (viewer must be friends with [uid]).
  Future<List<AppUser>> getFriendUsersForUser(
    String uid, {
    bool forceRefresh = false,
  }) async {
    final id = uid.trim();
    if (id.isEmpty) return [];
    final items = await _api.getUserFriends(
      id,
      bypassCache: forceRefresh,
    );
    return items.map(_mapFriendItemToUser).whereType<AppUser>().toList();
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

  static String _uxError(Object e) {
    if (e is ApiException) return e.toUserMessage();
    return 'Could not reach the server. Pull down to refresh.';
  }

  static bool _isTransientApiError(ApiException e) =>
      e.statusCode == 0 ||
      e.statusCode == 502 ||
      e.statusCode == 503 ||
      e.statusCode == 504 ||
      e.statusCode == 408;

  List<AppUser> _friendsFromCache() {
    if (_friendIdsCache == null) return [];
    return _friendIdsCache!
        .map((id) => _userByUidCache[id])
        .whereType<AppUser>()
        .toList();
  }

  /// Loads friends + incoming requests with warmup and retries (handles cold starts / transient 502/503).
  Future<FriendsScreenLoadResult> loadFriendsScreen({
    bool forceRefresh = false,
    bool loadFriends = true,
    bool loadRequests = true,
    bool includeSentRequests = false,
  }) async {
    if (!loadFriends && !loadRequests && !includeSentRequests) {
      return const FriendsScreenLoadResult(
        friends: [],
        receivedRequests: [],
      );
    }

    final fullLoad = loadFriends && loadRequests;
    if (fullLoad && _friendsScreenLoadInFlight != null) {
      return _friendsScreenLoadInFlight!;
    }

    final future = _loadFriendsScreenImpl(
      forceRefresh: forceRefresh,
      loadFriends: loadFriends,
      loadRequests: loadRequests,
      includeSentRequests: includeSentRequests,
      fullLoad: fullLoad,
    );
    if (fullLoad) {
      _friendsScreenLoadInFlight = future;
    }
    try {
      return await future;
    } finally {
      if (fullLoad && identical(_friendsScreenLoadInFlight, future)) {
        _friendsScreenLoadInFlight = null;
      }
    }
  }

  Future<FriendsScreenLoadResult> _loadFriendsScreenImpl({
    required bool forceRefresh,
    required bool loadFriends,
    required bool loadRequests,
    required bool includeSentRequests,
    required bool fullLoad,
  }) async {
    var friends = <AppUser>[];
    var requests = <Map<String, dynamic>>[];
    var sent = <AppUser>[];
    String? friendsError;
    String? requestsError;
    String? sentError;

    // Full screen load: warm the API gently — sequential GETs, fewer layered retries.
    // ApiClient already retries 502/503; outer loop adds one slow pass after cold start.
    final outerAttempts = fullLoad ? 2 : 1;
    final clientMaxAttempts = forceRefresh ? 3 : 2;

    for (var attempt = 0; attempt < outerAttempts; attempt++) {
      if (attempt == 0) {
        await ApiClient.warmupBackend(attempts: fullLoad ? 3 : 1);
        if (fullLoad) {
          await Future<void>.delayed(const Duration(milliseconds: 1200));
        }
      } else {
        await Future<void>.delayed(const Duration(seconds: 5));
        await ApiClient.warmupBackend(attempts: 2);
        await Future<void>.delayed(const Duration(milliseconds: 800));
      }

      final needFriends = loadFriends && (friendsError != null || attempt == 0);
      final needRequests =
          loadRequests && (requestsError != null || attempt == 0);
      final needSent =
          includeSentRequests && (sentError != null || attempt == 0);
      if (!needFriends && !needRequests && !needSent) break;

      // Sequential (not parallel) to avoid hammering the API during recovery.
      if (needRequests) {
        try {
          final items = await _api.getReceivedRequests(
            maxAttempts: clientMaxAttempts,
          );
          requests = items
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          requestsError = null;
        } catch (e) {
          requestsError = _uxError(e);
        }
      }

      if (needFriends) {
        try {
          friends = await getFriendUsers(
            forceRefresh: forceRefresh || attempt > 0,
            maxAttempts: clientMaxAttempts,
          );
          friendsError = null;
        } catch (e) {
          friendsError = _uxError(e);
          final cached = _friendsFromCache();
          if (cached.isNotEmpty &&
              (e is! ApiException || _isTransientApiError(e))) {
            friends = cached;
            friendsError = null;
          }
        }
      }

      if (needSent) {
        try {
          sent = await getOutgoingRequestUsers(maxAttempts: clientMaxAttempts);
          sentError = null;
        } catch (e) {
          sentError = _uxError(e);
        }
      }

      if (friendsError == null && requestsError == null && sentError == null) {
        break;
      }
    }

    if (!loadFriends) {
      friends = _friendsFromCache();
    }

    return FriendsScreenLoadResult(
      friends: friends,
      receivedRequests: requests,
      sentRequests: sent,
      friendsError: loadFriends ? friendsError : null,
      requestsError: loadRequests ? requestsError : null,
      sentError: includeSentRequests ? sentError : null,
    );
  }

  /// Friend profiles for list tiles (photo, name, username). Prefer over per-uid fetches.
  Future<List<AppUser>> getFriendUsers({
    bool forceRefresh = false,
    int? maxAttempts,
  }) async {
    try {
      final items = await _api.getFriends(
        bypassCache: forceRefresh,
        maxAttempts: maxAttempts,
      );
      final users = items
          .map((e) => _mapFriendItemToUser(e))
          .whereType<AppUser>()
          .toList();
      _friendIdsCache = users.map((u) => u.uid).toList();
      for (final u in users) {
        _userByUidCache[u.uid] = u;
      }
      return users;
    } on ApiException catch (e) {
      if (!forceRefresh && _isTransientApiError(e)) {
        final cached = _friendsFromCache();
        if (cached.isNotEmpty) return cached;
      }
      rethrow;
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
