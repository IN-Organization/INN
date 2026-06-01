import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/widgets/inn_skeleton.dart';

class UserCommunityScreen extends StatefulWidget {
  final AppUser user;

  const UserCommunityScreen({super.key, required this.user});

  @override
  State<UserCommunityScreen> createState() => _UserCommunityScreenState();
}

class _UserCommunityScreenState extends State<UserCommunityScreen> {
  final FriendService _friendService = FriendService();
  final InnApiService _api = InnApiService();

  // ── My Friends ──────────────────────────────────────────────────────────
  bool _loadingFriends = true;

  // ── Discover / Search ────────────────────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  List<AppUser> _searchResults = [];
  bool _isSearching = false;
  Timer? _searchDebounce;

  static const int _discoverPageSize = 50;

  // Discover suggestions (paginated; excludes friends + pending server-side)
  List<AppUser> _discoverUsers = [];
  bool _loadingDiscover = true;
  bool _loadingMoreDiscover = false;
  bool _discoverHasMore = false;
  int _discoverOffset = 0;
  String? _discoverError;

  // Set of user IDs to whom we already sent a request (for button state)
  final Set<String> _sentToUids = {};
  final Set<String> _sendInFlightUids = {};
  int _searchGeneration = 0;
  /// Pending outgoing request id per recipient (from GET …/requests/sent).
  final Map<String, String> _pendingRequestIdByToUid = {};
  /// Friend UIDs for Add / Friends badges (no friends list on this screen).
  final Set<String> _friendUids = {};
  /// Outgoing pending requests with profile photos (stays visible after send).
  List<AppUser> _outgoingRequestUsers = [];
  // Suggestions hidden by user from this list.
  final Set<String> _dismissedSuggestionUids = {};
  /// True after send/cancel/friend — popped to [FriendsListScreen] for a quiet refresh.
  bool _friendsListDirty = false;
  bool _friendsLoadedOnce = false;

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    await ApiClient.warmupBackend();
    if (!mounted) return;
    await Future.wait([
      _loadAll(showFriendsLoading: true),
      _loadDiscover(reset: true),
    ]);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  // ── Data loading ─────────────────────────────────────────────────────────

  Future<void> _loadAll({bool showFriendsLoading = false}) async {
    await Future.wait([
      _loadFriends(showLoading: showFriendsLoading),
      _loadSentRequests(),
    ]);
  }

  Future<void> _loadFriends({bool showLoading = false}) async {
    if (showLoading && mounted) setState(() => _loadingFriends = true);
    try {
      final uids = await _friendService.getFriends();
      if (mounted) {
        setState(() {
          _friendUids
            ..clear()
            ..addAll(uids);
          _friendsLoadedOnce = true;
        });
      }
    } catch (_) {}
    if (showLoading && mounted) setState(() => _loadingFriends = false);
  }

  Future<void> _loadSentRequests() async {
    try {
      final items = await _api.getSentRequests();
      final users = FriendService.usersFromOutgoingRequestRows(items);
      final uids = <String>{};
      final idByTo = <String, String>{};
      for (final item in items) {
        final m = Map<String, dynamic>.from(item as Map);
        final uid = (m['toUserId'] ?? m['to_user_id'] ?? m['recipientId'])
            ?.toString();
        if (uid == null || uid.isEmpty) continue;
        uids.add(uid);
        final rid = (m['id'] ?? m['requestId'])?.toString();
        if (rid != null && rid.isNotEmpty) idByTo[uid] = rid;
      }
      if (mounted) {
        setState(() {
          _outgoingRequestUsers = users;
          _sentToUids
            ..clear()
            ..addAll(uids);
          _pendingRequestIdByToUid
            ..clear()
            ..addAll(idByTo);
        });
      }
    } catch (_) {}
  }

  Future<void> _loadDiscover({bool reset = false}) async {
    if (reset) {
      if (mounted) {
        setState(() {
          _loadingDiscover = true;
          _discoverError = null;
          _discoverOffset = 0;
        });
      }
    } else {
      if (!_discoverHasMore || _loadingMoreDiscover) return;
      if (mounted) setState(() => _loadingMoreDiscover = true);
    }
    try {
      final offset = reset ? 0 : _discoverOffset;
      final page = await _friendService.discoverUsers(
        widget.user.uid,
        limit: _discoverPageSize,
        offset: offset,
      );
      if (!mounted) return;
      setState(() {
        if (reset) {
          _discoverUsers = page.users;
        } else {
          final seen = _discoverUsers.map((u) => u.uid).toSet();
          _discoverUsers.addAll(
            page.users.where((u) => !seen.contains(u.uid)),
          );
        }
        _discoverOffset = offset + page.users.length;
        _discoverHasMore = page.hasMore;
        _discoverError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _discoverError = 'Could not load suggestions.';
      });
    }
    if (mounted) {
      setState(() {
        _loadingDiscover = false;
        _loadingMoreDiscover = false;
      });
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _sendRequest(AppUser person) async {
    if (_sendInFlightUids.contains(person.uid) ||
        _friendUids.contains(person.uid) ||
        _sentToUids.contains(person.uid)) {
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      _sendInFlightUids.add(person.uid);
      _sentToUids.add(person.uid);
    });
    try {
      final becameFriends = await _friendService.sendFriendRequest(
          fromUid: widget.user.uid, toUid: person.uid);
      _friendsListDirty = true;
      if (mounted) {
        setState(() {
          if (becameFriends) {
            FriendService.invalidateFriendsListCache();
            _friendUids.add(person.uid);
            _sentToUids.remove(person.uid);
            _pendingRequestIdByToUid.remove(person.uid);
            _outgoingRequestUsers =
                _outgoingRequestUsers.where((u) => u.uid != person.uid).toList();
          } else {
            _sentToUids.add(person.uid);
            if (!_outgoingRequestUsers.any((u) => u.uid == person.uid)) {
              _outgoingRequestUsers = [person, ..._outgoingRequestUsers];
            }
          }
        });
      }
      if (!becameFriends) {
        unawaited(_loadSentRequests());
      }
      if (mounted && becameFriends) {
        _showSnack('You and ${person.username} are now friends');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sentToUids.remove(person.uid));
        _showSnack('Could not send request. Try again.', isError: true);
      }
    } finally {
      if (mounted) {
        setState(() => _sendInFlightUids.remove(person.uid));
      }
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : innGreen,
      behavior: SnackBarBehavior.floating,
    ));
  }

  Future<void> _confirmCancelOutgoingRequest(AppUser person) async {
    final cs = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Cancel request?'),
        content: Text(
          'Cancel your friend request to ${person.username}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Cancel request',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    var requestId = _pendingRequestIdByToUid[person.uid];
    if (requestId == null || requestId.isEmpty) {
      await _loadSentRequests();
      requestId = _pendingRequestIdByToUid[person.uid];
    }
    if (requestId == null || requestId.isEmpty) {
      _showSnack(
        'Could not find that request. Pull down to refresh and try again.',
        isError: true,
      );
      return;
    }

    try {
      await _friendService.cancelFriendRequest(requestId);
      _friendsListDirty = true;
      if (mounted) {
        setState(() {
          _sentToUids.remove(person.uid);
          _pendingRequestIdByToUid.remove(person.uid);
          _outgoingRequestUsers =
              _outgoingRequestUsers.where((u) => u.uid != person.uid).toList();
        });
      }
      // Do not await [_loadSentRequests] here: it refetches and rebuilds the
      // whole list (felt like a lag/refresh). Local state is already correct.
    } catch (e) {
      if (mounted) {
        _showSnack('Could not cancel request: $e', isError: true);
      }
    }
  }

  Future<void> _openSuggestedProfile(AppUser initial) async {
    await UserProfileNavigation.open(
      context,
      viewer: widget.user,
      profileUser: initial,
    );
  }

  // ── Search ────────────────────────────────────────────────────────────────

  void _onSearchChanged(String query) {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    final generation = ++_searchGeneration;
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (FriendService.normalizeFriendSearchQuery(query).isEmpty) {
        if (!mounted || generation != _searchGeneration) return;
        setState(() {
          _searchResults = [];
          _isSearching = false;
        });
        return;
      }
      if (mounted) setState(() => _isSearching = true);
      try {
        final results =
            await _friendService.searchUsers(query, widget.user.uid);
        if (!mounted || generation != _searchGeneration) return;
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      } catch (_) {
        if (!mounted || generation != _searchGeneration) return;
        setState(() => _isSearching = false);
      }
    });
  }

  /// Sent requests first, then discover users (deduped by uid).
  List<AppUser> _browseListUsers() {
    final sentUids = _outgoingRequestUsers.map((u) => u.uid).toSet();
    return [
      ..._outgoingRequestUsers,
      ..._discoverUsers
          .where((u) => u.uid != widget.user.uid)
          .where((u) => !_dismissedSuggestionUids.contains(u.uid))
          .where((u) => !sentUids.contains(u.uid)),
    ];
  }

  Widget _buildPersonTile(
    AppUser person, {
    required bool isDark,
    required Color textColor,
    bool showDismiss = true,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _UserTile(
        user: person,
        isDark: isDark,
        textColor: textColor,
        onProfileTap: () => _openSuggestedProfile(person),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_friendUids.contains(person.uid))
              const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: innGreen,
                    size: 20,
                  ),
                  SizedBox(width: 4),
                  Text(
                    'Friends',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: innGreen,
                    ),
                  ),
                ],
              )
            else if (_sentToUids.contains(person.uid))
              Tooltip(
                message: 'Tap to cancel request',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    _confirmCancelOutgoingRequest(person);
                  },
                  child: Container(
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
                ),
              )
            else
              ElevatedButton.icon(
                onPressed: _sendInFlightUids.contains(person.uid)
                    ? null
                    : () => _sendRequest(person),
                style: ElevatedButton.styleFrom(
                  backgroundColor: innGreen,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 14),
                label: const Text(
                  'Add',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            if (showDismiss) ...[
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _dismissedSuggestionUids.add(person.uid);
                  });
                },
                child: Icon(
                  Icons.close_rounded,
                  size: 17,
                  color: isDark
                      ? Colors.grey.shade500.withValues(alpha: 0.65)
                      : Colors.grey.shade700.withValues(alpha: 0.55),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final inkMuted =
        isDark ? Colors.grey.shade400 : const Color(0xFF6B7280);
    final searchFieldBg =
        isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F2F6);
    final searchHintColor =
        isDark ? Colors.grey.shade500 : Colors.grey.shade400;
    final isSearchActive =
        FriendService.normalizeFriendSearchQuery(_searchController.text)
            .isNotEmpty;
    final browseUsers = _browseListUsers();
    final searchHits = _searchResults
        .where((u) => u.uid != widget.user.uid)
        .toList();
    final displayUsers = isSearchActive ? searchHits : browseUsers;
    final listEmpty = displayUsers.isEmpty;
    final people = _discoverUsers
        .where((u) => u.uid != widget.user.uid)
        .where((u) => !_dismissedSuggestionUids.contains(u.uid))
        .toList();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).pop(_friendsListDirty);
      },
      child: Scaffold(
      backgroundColor: scaffoldBg,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([
              _loadAll(showFriendsLoading: false),
              _loadDiscover(reset: true),
            ]);
          },
          color: innGreen,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            children: [
              SizedBox(
                height: 32,
                child: Stack(
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: () =>
                            Navigator.of(context).pop(_friendsListDirty),
                        icon:
                            const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                        color: textColor,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ),
                    Align(
                      alignment: Alignment.center,
                      child: Text(
                        'Find friends',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: searchFieldBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  style: TextStyle(fontSize: 15, color: textColor),
                  decoration: InputDecoration(
                    hintText: 'Search by name or username',
                    hintStyle: TextStyle(
                      color: searchHintColor,
                      fontSize: 15,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: searchHintColor,
                      size: 20,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              if (_isSearching ||
                  _loadingDiscover ||
                  (_loadingFriends && !_friendsLoadedOnce))
                const InnUserListSkeleton(itemCount: 6)
              else if (_discoverError != null && !isSearchActive)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _discoverError!,
                      style: TextStyle(fontSize: 13, color: inkMuted),
                    ),
                    TextButton(
                      onPressed: () => _loadDiscover(reset: true),
                      child: const Text(
                        'Retry',
                        style: TextStyle(
                          color: innGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                )
              else if (listEmpty)
                Text(
                  isSearchActive
                      ? 'No users found.'
                      : 'No users to show right now.',
                  style: TextStyle(
                    fontSize: 13,
                    color: inkMuted,
                  ),
                )
              else
                ...displayUsers.map(
                  (person) => _buildPersonTile(
                    person,
                    isDark: isDark,
                    textColor: textColor,
                    showDismiss: !isSearchActive &&
                        !_sentToUids.contains(person.uid),
                  ),
                ),
              if (!isSearchActive &&
                  _discoverHasMore &&
                  people.isNotEmpty &&
                  !_loadingDiscover)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Center(
                    child: _loadingMoreDiscover
                        ? const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: innGreen,
                              ),
                            ),
                          )
                        : TextButton(
                            onPressed: () => _loadDiscover(),
                            child: const Text(
                              'Load more',
                              style: TextStyle(
                                color: innGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
    );
  }
}

// ── Shared user tile ──────────────────────────────────────────────────────

class _UserTile extends StatelessWidget {
  final AppUser user;
  final bool isDark;
  final Color textColor;
  final Widget? trailing;
  final VoidCallback? onProfileTap;

  const _UserTile({
    required this.user,
    required this.isDark,
    required this.textColor,
    this.trailing,
    this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    final subMuted = isDark ? Colors.grey.shade400 : const Color(0xFF5F6064);

    final profile = Row(
      children: [
        SizedBox(
          width: 44,
          height: 44,
          child: InnProfilePhoto(
            profilePhotoUrl: user.profilePhotoUrl,
            cacheNamespace: 'community:${user.uid}',
            radius: 22,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                user.name.isNotEmpty ? user.name : user.username,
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
                  color: subMuted.withValues(alpha: 0.85),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: onProfileTap != null
                ? Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onProfileTap,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 4,
                        ),
                        child: profile,
                      ),
                    ),
                  )
                : Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: profile,
                  ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );
  }
}
