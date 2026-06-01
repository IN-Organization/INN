import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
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
  List<Map<String, dynamic>> _receivedRequests = [];
  bool _loadingRequests = true;
  String? _requestsLoadError;
  final Set<String> _pendingActions = {};
  List<AppUser> _friends = [];
  bool _loadingFriends = true;
  String? _friendsLoadError;
  List<AppUser> _sentRequests = [];
  bool _loadingSent = true;
  String? _sentLoadError;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadScreen(forceRefresh: false);
  }

  Future<void> _loadScreen({
    required bool forceRefresh,
    bool loadFriends = true,
    bool loadRequests = true,
    bool loadSentRequests = true,
    bool silent = false,
  }) async {
    final generation = ++_loadGeneration;
    if (mounted && !silent) {
      setState(() {
        if (loadFriends) {
          if (_friends.isEmpty) _loadingFriends = true;
          _friendsLoadError = null;
        }
        if (loadRequests) {
          if (_receivedRequests.isEmpty) _loadingRequests = true;
          _requestsLoadError = null;
        }
        if (loadSentRequests) {
          if (_sentRequests.isEmpty) _loadingSent = true;
          _sentLoadError = null;
        }
      });
    }
    final result = await _friendService.loadFriendsScreen(
      forceRefresh: forceRefresh,
      loadFriends: loadFriends,
      loadRequests: loadRequests,
      includeSentRequests: loadSentRequests,
    );
    if (!mounted || generation != _loadGeneration) return;

    final friendsChanged = loadFriends &&
        (_friends.length != result.friends.length ||
            !_sameFriendUids(_friends, result.friends));
    final requestsChanged = loadRequests &&
        !_sameRequestRows(_receivedRequests, result.receivedRequests);
    final sentChanged = loadSentRequests &&
        (_sentRequests.length != result.sentRequests.length ||
            !_sameFriendUids(_sentRequests, result.sentRequests));
    final errorsChanged = loadFriends && _friendsLoadError != result.friendsError ||
        loadRequests && _requestsLoadError != result.requestsError ||
        loadSentRequests && _sentLoadError != result.sentError;

    if (!silent ||
        friendsChanged ||
        requestsChanged ||
        sentChanged ||
        errorsChanged) {
      setState(() {
        if (loadFriends) {
          if (friendsChanged || !silent) _friends = result.friends;
          _friendsLoadError = result.friendsError;
          _loadingFriends = false;
        }
        if (loadRequests) {
          if (requestsChanged || !silent) {
            _receivedRequests = result.receivedRequests;
          }
          _requestsLoadError = result.requestsError;
          _loadingRequests = false;
        }
        if (loadSentRequests) {
          if (sentChanged || !silent) _sentRequests = result.sentRequests;
          _sentLoadError = result.sentError;
          _loadingSent = false;
        }
      });
    }
  }

  static bool _sameFriendUids(List<AppUser> a, List<AppUser> b) {
    if (a.length != b.length) return false;
    final idsA = a.map((u) => u.uid).toSet();
    return b.every((u) => idsA.contains(u.uid));
  }

  static bool _sameRequestRows(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> b,
  ) {
    if (a.length != b.length) return false;
    String? idOf(Map<String, dynamic> r) =>
        (r['id'] ?? r['requestId'])?.toString();
    final idsA = a.map(idOf).whereType<String>().toSet();
    final idsB = b.map(idOf).whereType<String>().toSet();
    return idsA.length == idsB.length && idsA.containsAll(idsB);
  }

  Future<void> _refreshAll({bool silent = false}) async {
    if (!silent) FriendService.invalidateFriendsListCache();
    await _loadScreen(forceRefresh: true, silent: silent);
  }

  Future<void> _removeFriend(AppUser friend) async {
    final actionKey = 'remove:${friend.uid}';
    if (_pendingActions.contains(actionKey)) return;
    setState(() => _pendingActions.add(actionKey));
    try {
      await _friendService.removeFriend(widget.user.uid, friend.uid);
      FriendService.invalidateFriendsListCache();
      await _loadScreen(forceRefresh: true, loadRequests: false);
    } finally {
      if (mounted) {
        setState(() => _pendingActions.remove(actionKey));
      }
    }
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
    } catch (_) {
      if (!mounted) return;
      _showActionError('Could not remove friend. Try again.');
    }
  }

  AppUser? _senderFromRequest(Map<String, dynamic> req) {
    return FriendService.userFromFriendRequestRow(req, incoming: true);
  }

  void _showActionError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _acceptRequest(Map<String, dynamic> req) async {
    final id = (req['id'] ?? req['requestId'])?.toString();
    if (id == null || id.isEmpty || _pendingActions.contains(id)) return;
    setState(() => _pendingActions.add(id));
    try {
      await _friendService.acceptFriendRequest(id);
      FriendService.invalidateFriendsListCache();
      if (mounted) {
        setState(() {
          _receivedRequests.removeWhere(
              (r) => (r['id'] ?? r['requestId'])?.toString() == id);
          _pendingActions.remove(id);
        });
      }
      await _loadScreen(
        forceRefresh: true,
        loadFriends: true,
        loadRequests: false,
      );
    } catch (_) {
      if (mounted) {
        setState(() => _pendingActions.remove(id));
        _showActionError('Could not accept request. Try again.');
      }
    }
  }

  Future<void> _declineRequest(Map<String, dynamic> req) async {
    final id = (req['id'] ?? req['requestId'])?.toString();
    if (id == null || id.isEmpty || _pendingActions.contains(id)) return;
    setState(() => _pendingActions.add(id));
    try {
      await _friendService.cancelFriendRequest(id);
      if (mounted) {
        setState(() {
          _receivedRequests.removeWhere(
              (r) => (r['id'] ?? r['requestId'])?.toString() == id);
          _pendingActions.remove(id);
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _pendingActions.remove(id));
        _showActionError('Could not decline request. Try again.');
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
            final dirty = await Navigator.of(context).push<bool>(
              MaterialPageRoute(
                builder: (_) => UserCommunityScreen(user: widget.user),
              ),
            );
            if (mounted && dirty == true) {
              await _refreshAll(silent: true);
            }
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
              if (_receivedRequests.isNotEmpty) ...[
                ..._receivedRequests.map((req) {
                  final reqId = (req['id'] ?? req['requestId'])?.toString() ?? '';
                  final isActing = _pendingActions.contains(reqId);
                  final u = _senderFromRequest(req);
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
                                Semantics(
                                  button: true,
                                  label: 'Accept friend request from ${u.name}',
                                  child: GestureDetector(
                                    onTap:
                                        isActing ? null : () => _acceptRequest(req),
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
                                ),
                                const SizedBox(width: 6),
                                Semantics(
                                  button: true,
                                  label: 'Decline friend request from ${u.name}',
                                  child: GestureDetector(
                                    onTap: isActing
                                        ? null
                                        : () => _declineRequest(req),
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
                                ),
                              ],
                            ),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  );
                }),
                const SizedBox(height: 30),
              ],
              Text(
                'Friends',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              if (_friendsLoadError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _friendsLoadError!,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? Colors.grey.shade500
                              : Colors.grey.shade600,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _loadScreen(forceRefresh: true),
                        child: const Text(
                          'Retry',
                          style: TextStyle(
                            color: innGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_friends.isEmpty && !_loadingFriends)
                Text(
                  'No friends yet',
                  style: TextStyle(
                    fontSize: 15,
                    color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  ),
                )
              else
                ..._friends.map((friend) {
                  final removing =
                      _pendingActions.contains('remove:${friend.uid}');
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _friendTile(
                      user: friend,
                      showCardBackground: false,
                      onTap: () => _openFriendProfile(friend),
                      action: removing
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: innGreen,
                              ),
                            )
                          : Semantics(
                              button: true,
                              label: 'Remove ${friend.name} from friends',
                              child: GestureDetector(
                                onTap: removing
                                    ? null
                                    : () => _confirmRemoveFriend(friend),
                                child: Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: isDark
                                      ? Colors.grey.shade500.withOpacity(0.65)
                                      : Colors.grey.shade700.withOpacity(0.55),
                                ),
                              ),
                            ),
                      isDark: isDark,
                      textColor: textColor,
                    ),
                  );
                }),
              const SizedBox(height: 30),
              Text(
                'Sent requests',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              if (_loadingSent)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: CircularProgressIndicator(color: innGreen),
                  ),
                )
              else if (_sentLoadError != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Column(
                    children: [
                      Text(
                        _sentLoadError!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark
                              ? Colors.grey.shade500
                              : Colors.grey.shade600,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _loadScreen(forceRefresh: true),
                        child: const Text(
                          'Retry',
                          style: TextStyle(
                            color: innGreen,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_sentRequests.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'No pending outgoing requests.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? Colors.grey.shade500
                          : Colors.grey.shade600,
                    ),
                  ),
                )
              else
                ..._sentRequests.map((person) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _friendTile(
                      user: person,
                      showCardBackground: false,
                      onTap: () => _openFriendProfile(person),
                      action: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.black.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Requested',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? Colors.grey.shade400
                                : Colors.grey.shade600,
                          ),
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
    bool showCardBackground = true,
    VoidCallback? onTap,
  }) {
    return Material(
      color: showCardBackground ? Theme.of(context).cardColor : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        splashColor: showCardBackground
            ? null
            : innGreen.withValues(alpha: 0.12),
        highlightColor: showCardBackground
            ? null
            : innGreen.withValues(alpha: 0.06),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: showCardBackground ? 14 : 0,
            vertical: 12,
          ),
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
