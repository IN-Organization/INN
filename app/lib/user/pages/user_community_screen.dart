import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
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

  // All users fetched on init for the default Discover list
  List<AppUser> _allUsers = [];
  bool _loadingAllUsers = true;
  String? _allUsersError;

  // Set of user IDs to whom we already sent a request (for button state)
  final Set<String> _sentToUids = {};
  /// Pending outgoing request id per recipient (from GET …/requests/sent).
  final Map<String, String> _pendingRequestIdByToUid = {};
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
      if (mounted) {
        setState(() {
          _friendUids
            ..clear()
            ..addAll(uids);
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loadingFriends = false);
  }

  Future<void> _loadSentRequests() async {
    try {
      final items = await _api.getSentRequests();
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
      final becameFriends = await _friendService.sendFriendRequest(
          fromUid: widget.user.uid, toUid: person.uid);
      FriendService.invalidateFriendsListCache();
      await _loadAll();
      if (mounted && becameFriends) {
        _showSnack('You and ${person.username} are now friends');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sentToUids.remove(person.uid));
        _showSnack('Could not send request: $e', isError: true);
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
      FriendService.invalidateFriendsListCache();
      if (mounted) {
        setState(() {
          _sentToUids.remove(person.uid);
          _pendingRequestIdByToUid.remove(person.uid);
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
    HapticFeedback.lightImpact();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      builder: (ctx) => _SuggestedAccountProfileSheet(
        initial: initial,
        api: _api,
      ),
    );
  }

  // ── Search ────────────────────────────────────────────────────────────────

  void _onSearchChanged(String query) {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () async {
      if (FriendService.normalizeFriendSearchQuery(query).isEmpty) {
        if (mounted) {
          setState(() {
          _searchResults = [];
          _isSearching = false;
        });
        }
        return;
      }
      if (mounted) setState(() => _isSearching = true);
      try {
        final results =
            await _friendService.searchUsers(query, widget.user.uid);
        if (mounted) {
          setState(() {
          _searchResults = results;
          _isSearching = false;
        });
        }
      } catch (_) {
        if (mounted) setState(() => _isSearching = false);
      }
    });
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
    final baseUsers =
        FriendService.normalizeFriendSearchQuery(_searchController.text)
                .isEmpty
            ? _allUsers
            : _searchResults;
    final suggested = baseUsers
        .where((u) => u.uid != widget.user.uid)
        .where((u) => !_friendUids.contains(u.uid))
        .where((u) => !_dismissedSuggestionUids.contains(u.uid))
        .toList();

    return Scaffold(
      backgroundColor: scaffoldBg,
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
              Text(
                'Suggested Accounts',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: inkMuted,
                  letterSpacing: 0.2,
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
                    color: inkMuted,
                  ),
                )
              else if (suggested.isEmpty)
                Text(
                  'No suggested accounts right now.',
                  style: TextStyle(
                    fontSize: 13,
                    color: inkMuted,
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
                                        : Colors.black
                                            .withValues(alpha: 0.06),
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
                                  ? Colors.grey.shade500
                                      .withValues(alpha: 0.65)
                                  : Colors.grey.shade700
                                      .withValues(alpha: 0.55),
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

/// Full profile preview for a suggested account (photo, name, username, email).
class _SuggestedAccountProfileSheet extends StatefulWidget {
  final AppUser initial;
  final InnApiService api;

  const _SuggestedAccountProfileSheet({
    required this.initial,
    required this.api,
  });

  @override
  State<_SuggestedAccountProfileSheet> createState() =>
      _SuggestedAccountProfileSheetState();
}

class _SuggestedAccountProfileSheetState
    extends State<_SuggestedAccountProfileSheet> {
  late Future<Map<String, dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.api.getUser(widget.initial.uid);
  }

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade700;

    return FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snap) {
        final AppUser u;
        if (snap.hasData) {
          u = AppUser.fromMap(
            Map<String, dynamic>.from(snap.data!),
            widget.initial.uid,
          );
        } else if (snap.hasError) {
          u = widget.initial;
        } else {
          u = widget.initial;
        }

        final loading =
            snap.connectionState == ConnectionState.waiting && !snap.hasData;
        final email = u.email.trim();
        final showEmail = email.isNotEmpty;

        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 8,
            bottom: MediaQuery.of(context).padding.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (loading)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: innGreen,
                    ),
                  ),
                ),
              InnProfilePhoto(
                profilePhotoUrl: u.profilePhotoUrl,
                radius: 56,
                cacheNamespace: 'suggested:${u.uid}',
              ),
              const SizedBox(height: 16),
              Text(
                u.name.isNotEmpty ? u.name : u.username,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
              ),
              const SizedBox(height: 6),
              if (u.username.isNotEmpty)
                Text(
                  u.username,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                    color: sub,
                  ),
                ),
              if (showEmail) ...[
                const SizedBox(height: 20),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.email_outlined, size: 22, color: sub),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SelectableText(
                        email,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.35,
                          color: textColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else ...[
                const SizedBox(height: 16),
                Text(
                  'No email on file',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              ],
              if (snap.hasError) ...[
                const SizedBox(height: 12),
                Text(
                  snap.error is ApiException
                      ? (snap.error! as ApiException).toUserMessage()
                      : 'Could not refresh profile. Showing list data.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.orange.shade800,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
