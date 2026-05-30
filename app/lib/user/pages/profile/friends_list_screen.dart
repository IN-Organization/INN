import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';
import 'package:app/user/pages/user_community_screen.dart';
import 'package:app/widgets/inn_profile_photo.dart';

class FriendsListScreen extends StatefulWidget {
  final AppUser user;

  const FriendsListScreen({super.key, required this.user});

  @override
  State<FriendsListScreen> createState() => _FriendsListScreenState();
}

class _FriendsListScreenState extends State<FriendsListScreen> {
  final FriendService _friendService = FriendService();
  final InnApiService _api = InnApiService();
  List<Map<String, dynamic>> _receivedRequests = [];
  final Map<String, AppUser> _requestUsersByUid = {};
  bool _loadingRequests = true;
  final Set<String> _actingOnRequest = {};
  List<AppUser> _friends = [];
  bool _loadingFriends = true;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    await Future.wait([
      _loadFriends(),
      _loadRequests(),
    ]);
  }

  Future<void> _loadFriends({bool showRefreshing = false}) async {
    if (showRefreshing && mounted) {
      setState(() => _loadingFriends = true);
    }
    try {
      final friends = await _friendService.getFriendUsers();
      if (mounted) {
        setState(() {
          _friends = friends;
          _loadingFriends = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingFriends = false);
    }
  }

  Future<void> _refreshAll() async {
    FriendService.invalidateFriendsListCache();
    await Future.wait([
      _loadFriends(showRefreshing: true),
      _loadRequests(),
    ]);
  }

  Future<void> _removeFriend(AppUser friend) async {
    await _friendService.removeFriend(widget.user.uid, friend.uid);
    FriendService.invalidateFriendsListCache();
    await _loadFriends();
  }

  Future<void> _confirmRemoveFriend(AppUser friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return AlertDialog(
          backgroundColor: cs.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Text('Remove friend'),
          content: Text(
            'Are you sure you want to remove ${friend.name}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text(
                'Remove',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    try {
      await _removeFriend(friend);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not remove friend: $e')),
      );
    }
  }

  Future<void> _loadRequests() async {
    if (mounted) {
      setState(() => _loadingRequests = true);
    }
    try {
      final items = await _api.getReceivedRequests();
      final requestMaps =
          items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final senderUids = requestMaps
          .map((r) =>
              (r['fromUserId'] ?? r['from_user_id'] ?? r['senderId'] ?? r['sender_id'])
                  ?.toString() ??
              '')
          .where((uid) => uid.isNotEmpty)
          .toSet()
          .toList();
      final senders = await Future.wait(
        senderUids.map((uid) => _friendService.getUserByUid(uid)),
      );
      final usersByUid = <String, AppUser>{};
      for (int i = 0; i < senderUids.length; i++) {
        final u = senders[i];
        if (u != null) usersByUid[senderUids[i]] = u;
      }
      if (mounted) {
        setState(() {
          _receivedRequests = requestMaps;
          _requestUsersByUid
            ..clear()
            ..addAll(usersByUid);
        });
      }
    } catch (_) {}
    if (mounted) {
      setState(() => _loadingRequests = false);
    }
  }

  Future<void> _acceptRequest(Map<String, dynamic> req) async {
    final id = (req['id'] ?? req['requestId'])?.toString();
    if (id == null) return;
    setState(() => _actingOnRequest.add(id));
    try {
      await _friendService.acceptFriendRequest(id);
      FriendService.invalidateFriendsListCache();
      if (mounted) {
        setState(() {
          _receivedRequests.removeWhere(
              (r) => (r['id'] ?? r['requestId'])?.toString() == id);
          _actingOnRequest.remove(id);
        });
      }
      await _loadFriends();
    } catch (_) {
      if (mounted) {
        setState(() => _actingOnRequest.remove(id));
      }
    }
  }

  Future<void> _declineRequest(Map<String, dynamic> req) async {
    final id = (req['id'] ?? req['requestId'])?.toString();
    if (id == null) return;
    setState(() => _actingOnRequest.add(id));
    try {
      await _friendService.cancelFriendRequest(id);
      if (mounted) {
        setState(() {
          _receivedRequests.removeWhere(
              (r) => (r['id'] ?? r['requestId'])?.toString() == id);
          _actingOnRequest.remove(id);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _actingOnRequest.remove(id));
      }
    }
  }

  Future<void> _openFriendProfile(AppUser friend) async {
    await UserProfileNavigation.open(
      context,
      viewer: widget.user,
      profileUser: friend,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return ProfileScaffold(
      title: 'Friends',
      gapBelowTitle: 34,
      disableScroll: true,
      actions: [
        TextButton.icon(
          onPressed: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => UserCommunityScreen(user: widget.user),
              ),
            );
            if (mounted) await _refreshAll();
          },
          icon: const Icon(Icons.add_rounded, color: innGreen, size: 18),
          label: const Text(
            'Add',
            style: TextStyle(
              color: innGreen,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      ],
      child: RefreshIndicator(
        onRefresh: _refreshAll,
        color: innGreen,
        child: _loadingFriends && _friends.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: innGreen),
              )
            : ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text(
                'Requests',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              if (_loadingRequests)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: CircularProgressIndicator(color: innGreen),
                  ),
                )
              else if (_receivedRequests.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Icon(Icons.person_search_outlined,
                          size: 30, color: Colors.grey.shade500),
                      const SizedBox(height: 8),
                      Text(
                        'No pending requests.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color:
                              isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ..._receivedRequests.map((req) {
                  final reqId = (req['id'] ?? req['requestId'])?.toString() ?? '';
                  final senderUid = (req['fromUserId'] ??
                          req['from_user_id'] ??
                          req['senderId'] ??
                          req['sender_id'])
                      ?.toString() ??
                      '';
                  final isActing = _actingOnRequest.contains(reqId);
                  final u = _requestUsersByUid[senderUid];
                  if (u == null) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _friendTile(
                      user: u,
                      onTap: () => _openFriendProfile(u),
                      action: isActing
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: innGreen),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () => _acceptRequest(req),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: innGreen,
                                      borderRadius:
                                          BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'Accept',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                GestureDetector(
                                  onTap: () => _declineRequest(req),
                                  child: Icon(
                                    Icons.close_rounded,
                                    size: 17,
                                    color: isDark
                                        ? Colors.grey.shade500
                                            .withOpacity(0.65)
                                        : Colors.grey.shade700
                                            .withOpacity(0.55),
                                  ),
                                ),
                              ],
                            ),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  );
                }),
              const SizedBox(height: 30),
              Text(
                'Friends',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              if (_friends.isEmpty)
                Text(
                  'No friends yet',
                  style: TextStyle(
                    fontSize: 15,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                )
              else
                ..._friends.map((friend) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _friendTile(
                      user: friend,
                      onTap: () => _openFriendProfile(friend),
                      action: GestureDetector(
                        onTap: () => _confirmRemoveFriend(friend),
                        child: Icon(
                          Icons.close_rounded,
                          size: 17,
                          color: isDark
                              ? Colors.grey.shade500.withOpacity(0.65)
                              : Colors.grey.shade700.withOpacity(0.55),
                        ),
                      ),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  );
                }),
            ],
          ),
      ),
    );
  }

  Widget _friendTile({
    required AppUser user,
    required Widget action,
    required bool isDark,
    required Color textColor,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: InnProfilePhoto(
                  profilePhotoUrl: user.profilePhotoUrl,
                  cacheNamespace: 'friends-list:${user.uid}',
                  radius: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      user.username.isNotEmpty ? user.username : '',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: isDark
                            ? Colors.grey.shade500
                            : const Color(0xFF5F6064).withValues(alpha: 0.5),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              action,
            ],
          ),
        ),
      ),
    );
  }
}
