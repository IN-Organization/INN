import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/widgets/inn_skeleton.dart';

class UserCommunityScreen extends StatefulWidget {
  final AppUser user;

  const UserCommunityScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserCommunityScreen> createState() => _UserCommunityScreenState();
}

class _UserCommunityScreenState extends State<UserCommunityScreen> {
  final FriendService _friendService = FriendService();
  final InnApiService _api = InnApiService();

  // ── My Friends ──────────────────────────────────────────────────────────
  List<AppUser> _friends = [];
  bool _loadingFriends = true;

  // ── Discover / Search ────────────────────────────────────────────────────
  final TextEditingController _searchController = TextEditingController();
  List<AppUser> _searchResults = [];
  bool _isSearching = false;
  Timer? _searchDebounce;

  // All users fetched on init for the default Discover list
  List<AppUser> _allUsers = [];
  bool _loadingAllUsers = true;
  String? _allUsersError;

  // Set of user IDs to whom we already sent a request (for button state)
  final Set<String> _sentToUids = {};
  // Set of user IDs that are already friends (pre-loaded so Discover shows right state)
  final Set<String> _friendUids = {};
  // Suggestions hidden by user from this list.
  final Set<String> _dismissedSuggestionUids = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
    _loadAllUsers();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  // ── Data loading ─────────────────────────────────────────────────────────

  Future<void> _loadAll() async {
    await Future.wait([
      _loadFriends(),
      _loadSentRequests(),
    ]);
  }

  Future<void> _loadFriends() async {
    if (mounted) setState(() => _loadingFriends = true);
    try {
      final uids = await _friendService.getFriends();
      _friendUids
        ..clear()
        ..addAll(uids);
      final list = <AppUser>[];
      for (final uid in uids) {
        final u = await _friendService.getUserByUid(uid);
        if (u != null) list.add(u);
      }
      if (mounted) setState(() => _friends = list);
    } catch (_) {}
    if (mounted) setState(() => _loadingFriends = false);
  }

  Future<void> _loadSentRequests() async {
    try {
      final items = await _api.getSentRequests();
      final uids = <String>{};
      for (final item in items) {
        final m = Map<String, dynamic>.from(item as Map);
        final uid = (m['toUserId'] ?? m['to_user_id'] ?? m['recipientId'])
            ?.toString();
        if (uid != null && uid.isNotEmpty) uids.add(uid);
      }
      if (mounted) setState(() => _sentToUids.addAll(uids));
    } catch (_) {}
  }

  Future<void> _loadAllUsers() async {
    if (mounted) setState(() { _loadingAllUsers = true; _allUsersError = null; });
    try {
      final results = await _friendService.getAllUsers(widget.user.uid);
      if (mounted) setState(() => _allUsers = results);
    } catch (e) {
      if (mounted) setState(() => _allUsersError = e.toString());
    }
    if (mounted) setState(() => _loadingAllUsers = false);
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _sendRequest(AppUser person) async {
    HapticFeedback.lightImpact();
    setState(() => _sentToUids.add(person.uid));
    try {
      await _friendService.sendFriendRequest(
          fromUid: widget.user.uid, toUid: person.uid);
      if (mounted) {
        _showSnack('Friend request sent to @${person.username}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sentToUids.remove(person.uid));
        _showSnack('Could not send request: $e', isError: true);
      }
    }
  }

  Future<void> _removeFriend(AppUser friend) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove Friend'),
        content: Text('Remove ${friend.name} from your friends?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Remove',
                  style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _friendService.removeFriend(widget.user.uid, friend.uid);
      if (mounted) {
        setState(() {
          _friends.removeWhere((f) => f.uid == friend.uid);
          _friendUids.remove(friend.uid);
        });
      }
    } catch (e) {
      if (mounted) _showSnack('Could not remove friend: $e', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red : innGreen,
      behavior: SnackBarBehavior.floating,
    ));
  }

  // ── Search ────────────────────────────────────────────────────────────────

  void _onSearchChanged(String query) {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (query.trim().isEmpty) {
        if (mounted) setState(() {
          _searchResults = [];
          _isSearching = false;
        });
        return;
      }
      if (mounted) setState(() => _isSearching = true);
      try {
        final results =
            await _friendService.searchUsers(query.trim(), widget.user.uid);
        if (mounted) setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      } catch (_) {
        if (mounted) setState(() => _isSearching = false);
      }
    });
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = Theme.of(context).scaffoldBackgroundColor;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final baseUsers = _searchController.text.trim().isEmpty
        ? _allUsers
        : _searchResults;
    final suggested = baseUsers
        .where((u) => u.uid != widget.user.uid)
        .where((u) => !_friendUids.contains(u.uid))
        .where((u) => !_dismissedSuggestionUids.contains(u.uid))
        .toList();

    return Scaffold(
      backgroundColor: bg,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await Future.wait([_loadAll(), _loadAllUsers()]);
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
                        onPressed: () => Navigator.of(context).pop(),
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
                        'find freinds',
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
              const SizedBox(height: 14),
              Container(
                height: 44,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF1F2F6),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  style: TextStyle(fontSize: 15, color: textColor),
                  decoration: InputDecoration(
                    hintText: 'Search friends',
                    hintStyle: TextStyle(
                      color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
                      fontSize: 15,
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
                      size: 20,
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Suggested Accounts',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              if (_isSearching || _loadingAllUsers || _loadingFriends)
                const InnUserListSkeleton(itemCount: 6)
              else if (_allUsersError != null)
                Text(
                  'Could not load suggestions.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                )
              else if (suggested.isEmpty)
                Text(
                  'No suggested accounts right now.',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.grey.shade500 : Colors.grey.shade600,
                  ),
                )
              else
                ...suggested.map((person) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _UserTile(
                      user: person,
                      isDark: isDark,
                      textColor: textColor,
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
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                'Pending',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: () => _sendRequest(person),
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
                              icon: const Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 14,
                              ),
                              label: const Text(
                                'Add',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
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
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Friends Tab ───────────────────────────────────────────────────────────

class _FriendsTab extends StatelessWidget {
  final List<AppUser> friends;
  final bool loading;
  final bool isDark;
  final Color textColor;
  final void Function(AppUser) onRemove;
  final VoidCallback onDiscover;
  final Future<void> Function() onRefresh;

  const _FriendsTab({
    required this.friends,
    required this.loading,
    required this.isDark,
    required this.textColor,
    required this.onRemove,
    required this.onDiscover,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const InnUserListSkeleton(itemCount: 8);
    }
    if (friends.isEmpty) {
      return _empty(context);
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      color: innGreen,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        itemCount: friends.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, i) => _UserTile(
          user: friends[i],
          isDark: isDark,
          textColor: textColor,
          trailing: IconButton(
            icon: Icon(Icons.person_remove_outlined,
                color: Colors.grey.shade400, size: 20),
            onPressed: () => onRemove(friends[i]),
            tooltip: 'Remove friend',
          ),
        ),
      ),
    );
  }

  Widget _empty(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.people_outline_rounded,
                size: 64, color: Colors.grey.shade300),
            const SizedBox(height: 20),
            Text(
              'No friends yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add friends to invite them to your plans.',
              style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: onDiscover,
              icon: const Icon(Icons.search_rounded, size: 18),
              label: const Text('Find Friends'),
              style: ElevatedButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                elevation: 0,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Discover Tab ──────────────────────────────────────────────────────────

class _DiscoverTab extends StatelessWidget {
  final AppUser currentUser;
  final TextEditingController searchController;
  final List<AppUser> searchResults;
  final List<AppUser> allUsers;
  final bool loadingAllUsers;
  final String? allUsersError;
  final bool isSearching;
  final Set<String> sentToUids;
  final Set<String> friendUids;
  final bool isDark;
  final Color textColor;
  final void Function(String) onSearchChanged;
  final void Function(AppUser) onSendRequest;
  final VoidCallback onRetryAllUsers;

  const _DiscoverTab({
    required this.currentUser,
    required this.searchController,
    required this.searchResults,
    required this.allUsers,
    required this.loadingAllUsers,
    required this.allUsersError,
    required this.isSearching,
    required this.sentToUids,
    required this.friendUids,
    required this.isDark,
    required this.textColor,
    required this.onSearchChanged,
    required this.onSendRequest,
    required this.onRetryAllUsers,
  });

  @override
  Widget build(BuildContext context) {
    final isQueryEmpty = searchController.text.trim().isEmpty;

    // Decide which list to show
    Widget body;
    if (isSearching) {
      body = const InnUserListSkeleton(itemCount: 6);
    } else if (!isQueryEmpty) {
      // Active search
      body = searchResults.isEmpty
          ? _noResults(context)
          : _userList(searchResults);
    } else if (loadingAllUsers) {
      body = const InnUserListSkeleton(itemCount: 10);
    } else if (allUsersError != null) {
      body = _errorState(context, allUsersError!);
    } else if (allUsers.isEmpty) {
      body = _hint(context);
    } else {
      body = _userList(allUsers);
    }

    return Column(
      children: [
        // Search bar
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
          child: Container(
            height: 44,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF1F2F6),
              borderRadius: BorderRadius.circular(22),
            ),
            child: TextField(
              controller: searchController,
              onChanged: onSearchChanged,
              style: TextStyle(fontSize: 15, color: textColor),
              decoration: InputDecoration(
                hintText: 'Search by username...',
                hintStyle: TextStyle(
                    color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
                    fontSize: 15),
                prefixIcon: Icon(Icons.search_rounded,
                    color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
                    size: 20),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ),
        // Results
        Expanded(child: body),
      ],
    );
  }

  Widget _userList(List<AppUser> users) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: users.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final person = users[i];
        return _UserTile(
          user: person,
          isDark: isDark,
          textColor: textColor,
          trailing: _actionButton(person),
        );
      },
    );
  }

  Widget _actionButton(AppUser person) {
    if (friendUids.contains(person.uid)) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.check_circle_rounded, color: innGreen, size: 20),
        const SizedBox(width: 4),
        const Text('Friends',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: innGreen)),
      ]);
    }
    if (sentToUids.contains(person.uid)) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text('Pending',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade500)),
      );
    }
    return ElevatedButton(
      onPressed: () => onSendRequest(person),
      style: ElevatedButton.styleFrom(
        backgroundColor: innGreen,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      child: const Text('Add',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
    );
  }

  Widget _hint(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_search_rounded,
                size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              'Find people you know',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Search by username to find and add friends.',
              style:
                  TextStyle(fontSize: 13, color: Colors.grey.shade500),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _noResults(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded,
                size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text('No users found',
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor)),
            const SizedBox(height: 6),
            Text('Try a different username.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
          ],
        ),
      ),
    );
  }

  Widget _errorState(BuildContext context, String error) {
    // Pull out just the status code if present so the message is readable
    final isApiError = error.contains('ApiException');
    final is404 = error.contains('404');
    final label = is404
        ? 'Endpoint not found (404)'
        : isApiError
            ? 'Could not load users'
            : 'Could not load users';
    final detail = is404
        ? 'The backend needs to expose\nGET /api/users?userType=user'
        : error.length > 120
            ? '${error.substring(0, 120)}…'
            : error;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.wifi_off_rounded,
                  color: Colors.red, size: 26),
            ),
            const SizedBox(height: 16),
            Text(label,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor)),
            const SizedBox(height: 8),
            Text(detail,
                style:
                    TextStyle(fontSize: 12, color: Colors.grey.shade500),
                textAlign: TextAlign.center),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: onRetryAllUsers,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                    horizontal: 20, vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Requests Tab ──────────────────────────────────────────────────────────

class _RequestsTab extends StatelessWidget {
  final List<Map<String, dynamic>> requests;
  final bool loading;
  final Set<String> actingOn;
  final bool isDark;
  final Color textColor;
  final void Function(Map<String, dynamic>) onAccept;
  final void Function(Map<String, dynamic>) onDecline;
  final FriendService friendService;

  const _RequestsTab({
    required this.requests,
    required this.loading,
    required this.actingOn,
    required this.isDark,
    required this.textColor,
    required this.onAccept,
    required this.onDecline,
    required this.friendService,
  });

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const InnUserListSkeleton(itemCount: 5);
    }
    if (requests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mark_email_read_outlined,
                  size: 56, color: Colors.grey.shade300),
              const SizedBox(height: 16),
              Text('No pending requests',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor)),
              const SizedBox(height: 6),
              Text('Friend requests you receive will show up here.',
                  style: TextStyle(
                      fontSize: 13, color: Colors.grey.shade500),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      itemCount: requests.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final req = requests[i];
        final reqId = (req['id'] ?? req['requestId'])?.toString() ?? '';
        final senderUid = (req['fromUserId'] ??
                req['from_user_id'] ??
                req['senderId'] ??
                req['sender_id'])
            ?.toString() ??
            '';
        final isActing = actingOn.contains(reqId);

        return FutureBuilder<AppUser?>(
          future: friendService.getUserByUid(senderUid),
          builder: (context, snap) {
            final sender = snap.data;
            return _UserTile(
              user: sender ??
                  AppUser(
                    uid: senderUid,
                    name: 'Unknown User',
                    username: senderUid.isNotEmpty
                        ? senderUid.substring(0, senderUid.length.clamp(0, 8))
                        : '?',
                    email: '',
                    phoneNumber: '',
                    userType: 'user',
                    createdAt: DateTime.now(),
                  ),
              isDark: isDark,
              textColor: textColor,
              trailing: isActing
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: innGreen))
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Accept
                        GestureDetector(
                          onTap: () => onAccept(req),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: innGreen,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text('Accept',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Decline
                        GestureDetector(
                          onTap: () => onDecline(req),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF2A2A2A)
                                  : Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text('Decline',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? Colors.grey.shade400
                                        : Colors.grey.shade600)),
                          ),
                        ),
                      ],
                    ),
            );
          },
        );
      },
    );
  }
}

// ── Shared user tile ──────────────────────────────────────────────────────

class _UserTile extends StatelessWidget {
  final AppUser user;
  final bool isDark;
  final Color textColor;
  final Widget? trailing;

  const _UserTile({
    required this.user,
    required this.isDark,
    required this.textColor,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? Theme.of(context).cardColor : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          // Avatar
          SizedBox(
            width: 44,
            height: 44,
            child: ClipOval(
              child: (user.profilePhotoUrl != null &&
                      user.profilePhotoUrl!.isNotEmpty)
                  ? Image.network(
                      user.profilePhotoUrl!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Image.asset(
                        'assets/no profile.jpg',
                        fit: BoxFit.cover,
                      ),
                    )
                  : Image.asset(
                      'assets/no profile.jpg',
                      fit: BoxFit.cover,
                    ),
            ),
          ),
          const SizedBox(width: 12),
          // Name & username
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
                  user.username,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF5F6064).withValues(alpha: 0.5),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 32),
            trailing!,
          ],
        ],
      ),
    );
  }
}
