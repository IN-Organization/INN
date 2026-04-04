import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/friend_service.dart';

class UserCommunityScreen extends StatefulWidget {
  final AppUser user;

  const UserCommunityScreen({super.key, required this.user});

  @override
  State<UserCommunityScreen> createState() => _UserCommunityScreenState();
}

class _UserCommunityScreenState extends State<UserCommunityScreen> {
  final FriendService _friendService = FriendService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  int _currentTab = 0;
  bool _isSearchActive = false;
  List<AppUser> _searchResults = [];
  bool _isSearchLoading = false;
  Timer? _debounce;

  List<AppUser> _friends = [];
  List<Map<String, dynamic>> _receivedRequests = [];
  List<Map<String, dynamic>> _sentRequests = [];
  final Map<String, AppUser> _userCache = {};

  final Set<String> _recentlySentTo = {};
  final Set<String> _recentlyAccepted = {};
  final Set<String> _recentlyDeclined = {};

  StreamSubscription? _friendsSub;
  StreamSubscription? _receivedSub;
  StreamSubscription? _sentSub;

  // ── Mock data so the screen looks populated ──
  static final _mockFriends = [
    AppUser(
        uid: 'm1',
        name: 'Omar Al-Rashid',
        username: 'omar.rashid',
        email: 'omar@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2025, 3, 12)),
    AppUser(
        uid: 'm2',
        name: 'Sarah Ahmed',
        username: 'sarah_a',
        email: 'sarah@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2025, 6, 1)),
    AppUser(
        uid: 'm3',
        name: 'Khalid Hassan',
        username: 'khalid.h',
        email: 'khalid@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2025, 8, 20)),
    AppUser(
        uid: 'm4',
        name: 'Lina Farouk',
        username: 'lina.f',
        email: 'lina@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2025, 11, 5)),
    AppUser(
        uid: 'm5',
        name: 'Ahmed Nasser',
        username: 'ahmed.n99',
        email: 'ahmed@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2025, 9, 15)),
    AppUser(
        uid: 'm6',
        name: 'Nora Al-Sayed',
        username: 'nora_sayed',
        email: 'nora@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2024, 12, 1)),
    AppUser(
        uid: 'm7',
        name: 'Yusuf Ibrahim',
        username: 'yusuf.ib',
        email: 'yusuf@mail.com',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime(2025, 7, 8)),
  ];

  static final _mockSuggestions = [
    AppUser(
        uid: 's1',
        name: 'Maya Saleh',
        username: 'maya.s',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 's2',
        name: 'Tariq Mahmoud',
        username: 'tariq_m',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 's3',
        name: 'Reem Hassan',
        username: 'reem.h',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 's4',
        name: 'Faisal Omar',
        username: 'faisal.o',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 's5',
        name: 'Hana Ali',
        username: 'hana_ali',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
  ];

  static const _avatarColors = [
    Color(0xFF5B6ABF),
    Color(0xFFE8784E),
    Color(0xFF3EAF8E),
    Color(0xFFD45D79),
    Color(0xFF6B8EC4),
    Color(0xFFCB8B3E),
    Color(0xFF7C6DAF),
    Color(0xFF4EADB5),
    Color(0xFFB85C5C),
    Color(0xFF5A8F6A),
  ];

  // ── Which display friends to show ──
  List<AppUser> get _displayFriends =>
      _friends.isNotEmpty ? _friends : _mockFriends;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_onSearchFocusChanged);
    _searchController.addListener(_onSearchTextChanged);
    _setupStreams();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounce?.cancel();
    _friendsSub?.cancel();
    _receivedSub?.cancel();
    _sentSub?.cancel();
    super.dispose();
  }

  // ─────────────────────────────────────────────────────────────────
  // Streams
  // ─────────────────────────────────────────────────────────────────

  void _setupStreams() {
    _friendsSub =
        _friendService.getFriendsStream(widget.user.uid).listen((uids) async {
      final friends = <AppUser>[];
      for (final uid in uids) {
        final user = _userCache[uid] ?? await _friendService.getUserByUid(uid);
        if (user != null) {
          _userCache[uid] = user;
          friends.add(user);
        }
      }
      if (mounted) {
        setState(() {
          _friends = friends;
        });
      }
    }, onError: (_) {});

    _receivedSub = _friendService
        .getReceivedRequestsStream(widget.user.uid)
        .listen((requests) async {
      for (final req in requests) {
        final uid = req['fromUid'] as String;
        if (!_userCache.containsKey(uid)) {
          final user = await _friendService.getUserByUid(uid);
          if (user != null) _userCache[uid] = user;
        }
      }
      if (mounted) {
        setState(() {
          _receivedRequests = requests;
          _recentlyDeclined.clear();
        });
      }
    });

    _sentSub = _friendService
        .getSentRequestsStream(widget.user.uid)
        .listen((requests) async {
      for (final req in requests) {
        final uid = req['toUid'] as String;
        if (!_userCache.containsKey(uid)) {
          final user = await _friendService.getUserByUid(uid);
          if (user != null) _userCache[uid] = user;
        }
      }
      if (mounted) {
        setState(() {
          _sentRequests = requests;
          _recentlySentTo.clear();
        });
      }
    });
  }

  // ─────────────────────────────────────────────────────────────────
  // Search
  // ─────────────────────────────────────────────────────────────────

  void _onSearchFocusChanged() {
    setState(() {
      _isSearchActive =
          _searchFocusNode.hasFocus || _searchController.text.isNotEmpty;
    });
  }

  void _onSearchTextChanged() {
    _debounce?.cancel();
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearchLoading = false;
        _isSearchActive = _searchFocusNode.hasFocus;
      });
      return;
    }
    setState(() {
      _isSearchActive = true;
      _isSearchLoading = true;
    });
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    final results = await _friendService.searchUsers(query, widget.user.uid);
    if (mounted && _searchController.text.trim() == query) {
      setState(() {
        _searchResults = results;
        _isSearchLoading = false;
      });
    }
  }

  void _cancelSearch() {
    _searchController.clear();
    _searchFocusNode.unfocus();
    setState(() {
      _isSearchActive = false;
      _searchResults = [];
    });
  }

  // ─────────────────────────────────────────────────────────────────
  // Actions
  // ─────────────────────────────────────────────────────────────────

  String _getRelationshipStatus(String otherUid) {
    if (_friends.any((f) => f.uid == otherUid) ||
        _recentlyAccepted.contains(otherUid)) {
      return 'friends';
    }
    if (_sentRequests.any((r) => r['toUid'] == otherUid) ||
        _recentlySentTo.contains(otherUid)) {
      return 'requested';
    }
    if (_receivedRequests.any((r) => r['fromUid'] == otherUid)) {
      return 'received';
    }
    return 'none';
  }

  Future<void> _sendRequest(String toUid) async {
    HapticFeedback.lightImpact();
    setState(() => _recentlySentTo.add(toUid));
    try {
      await _friendService.sendFriendRequest(
          fromUid: widget.user.uid, toUid: toUid);
    } catch (_) {
      if (mounted) {
        setState(() => _recentlySentTo.remove(toUid));
        _showSnack('Could not send request');
      }
    }
  }

  Future<void> _acceptRequest(String requestId, String fromUid) async {
    HapticFeedback.mediumImpact();
    setState(() => _recentlyAccepted.add(fromUid));
    try {
      await _friendService.acceptFriendRequest(requestId);
    } catch (_) {
      if (mounted) {
        setState(() => _recentlyAccepted.remove(fromUid));
        _showSnack('Could not accept request');
      }
    }
  }

  Future<void> _declineRequest(String requestId, String fromUid) async {
    HapticFeedback.lightImpact();
    setState(() => _recentlyDeclined.add(fromUid));
    try {
      await _friendService.cancelFriendRequest(requestId);
    } catch (_) {
      if (mounted) {
        setState(() => _recentlyDeclined.remove(fromUid));
        _showSnack('Could not decline request');
      }
    }
  }

  Future<void> _cancelSentRequest(String requestId) async {
    HapticFeedback.lightImpact();
    try {
      await _friendService.cancelFriendRequest(requestId);
    } catch (_) {
      if (mounted) _showSnack('Could not cancel request');
    }
  }

  Future<void> _removeFriend(AppUser friend) async {
    final confirmed = await _showRemoveFriendSheet(friend);
    if (confirmed == true) {
      HapticFeedback.mediumImpact();
      try {
        await _friendService.removeFriend(widget.user.uid, friend.uid);
      } catch (_) {
        if (mounted) _showSnack('Could not remove friend');
      }
    }
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      margin: const EdgeInsets.fromLTRB(24, 0, 24, 16),
    ));
  }

  // ─────────────────────────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────────────────────────

  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return parts[0][0].toUpperCase();
  }

  Color _getAvatarColor(String uid) =>
      _avatarColors[uid.hashCode.abs() % _avatarColors.length];

  int get _requestBadgeCount => _receivedRequests
      .where((r) =>
          !_recentlyAccepted.contains(r['fromUid']) &&
          !_recentlyDeclined.contains(r['fromUid']))
      .length;

  // ─────────────────────────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardBg = Theme.of(context).cardColor;
    final divider = isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 35),

            // ── Title ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                'Community',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // ── Search ──
            _buildSearchBar(isDark, cardBg, sub),

            const SizedBox(height: 14),

            // ── Tabs (hidden when searching) ──
            if (!_isSearchActive) ...[
              _buildUnderlineTabs(isDark, textColor, sub, divider),
            ],

            // ── Content ──
            Expanded(
              child: _isSearchActive
                  ? _buildSearchContent(isDark, textColor, sub, cardBg)
                  : _currentTab == 0
                      ? _buildFriendsTab(isDark, textColor, sub, divider)
                      : _buildRequestsTab(isDark, textColor, sub, divider),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  SEARCH BAR  (matches the Home screen search)
  // ═══════════════════════════════════════════════════════════════

  Widget _buildSearchBar(bool isDark, Color cardBg, Color hint) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 50,
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(25),
              ),
              child: TextField(
                controller: _searchController,
                focusNode: _searchFocusNode,
                textInputAction: TextInputAction.search,
                style: TextStyle(
                  fontSize: 15,
                  color: isDark ? Colors.white : Colors.black,
                ),
                decoration: InputDecoration(
                  hintText: 'Search by username...',
                  hintStyle: TextStyle(
                    color:
                        isDark ? const Color(0xFF8B8B8B) : Colors.grey.shade500,
                    fontSize: 15,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(13),
                    child: SvgPicture.asset(
                      'assets/fi-rr-search.svg',
                      width: 22,
                      height: 22,
                      colorFilter: ColorFilter.mode(
                        _isSearchActive
                            ? innGreen
                            : (isDark
                                ? const Color(0xFF8B8B8B)
                                : Colors.grey.shade500),
                        BlendMode.srcIn,
                      ),
                    ),
                  ),
                  suffixIcon: _searchController.text.isNotEmpty
                      ? GestureDetector(
                          onTap: () => _searchController.clear(),
                          child: Icon(Icons.close_rounded,
                              size: 20,
                              color: isDark
                                  ? Colors.grey.shade500
                                  : Colors.grey.shade400),
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                ),
              ),
            ),
          ),
          if (_isSearchActive)
            GestureDetector(
              onTap: _cancelSearch,
              child: const Padding(
                padding: EdgeInsets.only(left: 14),
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    color: innGreen,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  UNDERLINE TABS
  // ═══════════════════════════════════════════════════════════════

  Widget _buildUnderlineTabs(
      bool isDark, Color textColor, Color sub, Color divider) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              _tabLabel('Friends', 0, textColor, sub),
              const SizedBox(width: 28),
              _tabLabel(
                _requestBadgeCount > 0
                    ? 'Requests  $_requestBadgeCount'
                    : 'Requests',
                1,
                textColor,
                sub,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(height: 0.5, color: divider),
      ],
    );
  }

  Widget _tabLabel(String text, int index, Color active, Color inactive) {
    final selected = _currentTab == index;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _currentTab = index);
      },
      child: Column(
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 15,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? active : inactive,
            ),
          ),
          const SizedBox(height: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            height: 2,
            width: selected ? text.length * 7.0 + 10 : 0,
            decoration: BoxDecoration(
              color: innGreen,
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  FRIENDS TAB
  // ═══════════════════════════════════════════════════════════════

  Widget _buildFriendsTab(
      bool isDark, Color textColor, Color sub, Color divider) {
    final friends = _displayFriends;

    return ListView(
      key: const ValueKey('friends_tab'),
      padding: const EdgeInsets.only(bottom: 32),
      physics: const BouncingScrollPhysics(),
      children: [
        const SizedBox(height: 18),

        // ── Suggestions row ──
        _buildSuggestionsRow(isDark, textColor, sub),

        const SizedBox(height: 6),

        // ── Friend list ──
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 10),
          child: Text(
            '${friends.length} friends',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: sub,
              letterSpacing: 0.2,
            ),
          ),
        ),
        ...List.generate(friends.length, (i) {
          final f = friends[i];
          return Column(
            children: [
              _buildFriendRow(f, isDark, textColor, sub),
              if (i < friends.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 82),
                  child: Divider(height: 1, thickness: 0.5, color: divider),
                ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildFriendRow(
      AppUser user, bool isDark, Color textColor, Color sub) {
    final color = _getAvatarColor(user.uid);

    return InkWell(
      onTap: () => HapticFeedback.lightImpact(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Row(
          children: [
            // Avatar
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _getInitials(user.name),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Info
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
                  const SizedBox(height: 2),
                  Text(
                    '@${user.username}',
                    style: TextStyle(fontSize: 13, color: sub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            // Trailing
            GestureDetector(
              onTap: () => _removeFriend(user),
              child: Icon(
                Icons.more_horiz,
                size: 22,
                color: isDark ? Colors.grey.shade600 : Colors.grey.shade400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  SUGGESTIONS ROW  ("People you may know")
  // ═══════════════════════════════════════════════════════════════

  Widget _buildSuggestionsRow(bool isDark, Color textColor, Color sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Suggested for you',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 188,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: _mockSuggestions.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final s = _mockSuggestions[index];
              final color = _getAvatarColor(s.uid);
              final isSent = _recentlySentTo.contains(s.uid);

              return Container(
                width: 130,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
                    width: 0.5,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          _getInitials(s.name),
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      s.name.split(' ').first,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${s.username}',
                      style: TextStyle(fontSize: 11, color: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: isSent ? null : () => _sendRequest(s.uid),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSent ? Colors.transparent : innGreen,
                          borderRadius: BorderRadius.circular(8),
                          border: isSent
                              ? Border.all(
                                  color: isDark
                                      ? Colors.grey.shade700
                                      : Colors.grey.shade300,
                                )
                              : null,
                        ),
                        child: Text(
                          isSent ? 'Sent' : 'Add',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSent ? sub : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  REQUESTS TAB
  // ═══════════════════════════════════════════════════════════════

  Widget _buildRequestsTab(
      bool isDark, Color textColor, Color sub, Color divider) {
    final visibleReceived = _receivedRequests
        .where((r) =>
            !_recentlyAccepted.contains(r['fromUid']) &&
            !_recentlyDeclined.contains(r['fromUid']))
        .toList();
    final cardBg = Theme.of(context).cardColor;

    if (visibleReceived.isEmpty && _sentRequests.isEmpty) {
      return Center(
        key: const ValueKey('empty_req'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_add_alt_1_outlined,
                  size: 56,
                  color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
              const SizedBox(height: 16),
              Text(
                'No requests yet',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Requests sent to you and requests you\'ve sent will appear here.',
                style: TextStyle(fontSize: 14, color: sub, height: 1.5),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      key: const ValueKey('req_list'),
      padding: EdgeInsets.only(
        top: 16,
        bottom: 32,
        left: MediaQuery.of(context).size.width > 360 ? 24 : 16,
        right: MediaQuery.of(context).size.width > 360 ? 24 : 16,
      ),
      physics: const BouncingScrollPhysics(),
      children: [
        // ── Requests to you ──
        if (visibleReceived.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                const Icon(Icons.inbox_rounded, size: 18, color: innGreen),
                const SizedBox(width: 8),
                Text(
                  'Requests to you',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: innGreen.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${visibleReceived.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: innGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...visibleReceived.map((req) {
            final uid = req['fromUid'] as String;
            final user = _userCache[uid];
            if (user == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildReceivedRequestCard(
                user,
                isDark,
                textColor,
                sub,
                cardBg,
                onAccept: () => _acceptRequest(req['id'] as String, uid),
                onDecline: () => _declineRequest(req['id'] as String, uid),
              ),
            );
          }),
          const SizedBox(height: 8),
        ],
        // ── Sent by you ──
        if (_sentRequests.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Icon(Icons.send_rounded,
                    size: 18,
                    color:
                        isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                const SizedBox(width: 8),
                Text(
                  'Sent by you',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color:
                        (isDark ? Colors.grey.shade700 : Colors.grey.shade200)
                            .withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${_sentRequests.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: sub,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ..._sentRequests.map((req) {
            final uid = req['toUid'] as String;
            final user = _userCache[uid];
            if (user == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildSentRequestCard(
                user,
                isDark,
                textColor,
                sub,
                cardBg,
                onCancel: () => _cancelSentRequest(req['id'] as String),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _buildReceivedRequestCard(
    AppUser user,
    bool isDark,
    Color textColor,
    Color sub,
    Color cardBg, {
    required VoidCallback onAccept,
    required VoidCallback onDecline,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
          width: 0.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: _getAvatarColor(user.uid),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    _getInitials(user.name),
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white),
                  ),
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
                          color: textColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '@${user.username}',
                      style: TextStyle(fontSize: 13, color: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: onAccept,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: innGreen,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Text(
                        'Confirm',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: onDecline,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color:
                          isDark ? Colors.grey.shade800 : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        'Delete',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: textColor),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSentRequestCard(
    AppUser user,
    bool isDark,
    Color textColor,
    Color sub,
    Color cardBg, {
    required VoidCallback onCancel,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
          width: 0.5,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: _getAvatarColor(user.uid),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                _getInitials(user.name),
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white),
              ),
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
                      color: textColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '@${user.username}',
                        style: TextStyle(fontSize: 13, color: sub),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade200),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'Pending',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: sub,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: GestureDetector(
              onTap: onCancel,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  border: Border.all(
                      color:
                          isDark ? Colors.grey.shade600 : Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600, color: sub),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════
  //  SEARCH RESULTS
  // ═══════════════════════════════════════════════════════════════

  Widget _buildSearchContent(
      bool isDark, Color textColor, Color sub, Color cardBg) {
    if (_isSearchLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.only(top: 48),
          child: SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: innGreen),
          ),
        ),
      );
    }

    if (_searchController.text.isEmpty) {
      return Padding(
        key: const ValueKey('search_hint'),
        padding: const EdgeInsets.only(top: 64),
        child: Center(
          child: Text(
            'Try searching for a username',
            style: TextStyle(fontSize: 14, color: sub),
          ),
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Padding(
        key: const ValueKey('no_res'),
        padding: const EdgeInsets.only(top: 64),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.person_off_outlined,
                  size: 40,
                  color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
              const SizedBox(height: 12),
              Text('No results for "${_searchController.text}"',
                  style: TextStyle(fontSize: 14, color: sub)),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      key: const ValueKey('search_res'),
      padding: const EdgeInsets.only(top: 12, bottom: 32),
      physics: const BouncingScrollPhysics(),
      itemCount: _searchResults.length,
      itemBuilder: (context, i) {
        final user = _searchResults[i];
        final status = _getRelationshipStatus(user.uid);
        return _buildSearchRow(user, status, isDark, textColor, sub);
      },
    );
  }

  Widget _buildSearchRow(
      AppUser user, String status, bool isDark, Color textColor, Color sub) {
    return InkWell(
      onTap: () => HapticFeedback.lightImpact(),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: _getAvatarColor(user.uid),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _getInitials(user.name),
                  style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: textColor),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 2),
                  Text('@${user.username}',
                      style: TextStyle(fontSize: 13, color: sub)),
                ],
              ),
            ),
            _buildStatusButton(status, user.uid, isDark, textColor, sub),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusButton(
      String status, String uid, bool isDark, Color textColor, Color sub) {
    switch (status) {
      case 'friends':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            border: Border.all(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('Friends',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: sub)),
        );
      case 'requested':
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            border: Border.all(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text('Requested',
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: sub)),
        );
      case 'received':
        return GestureDetector(
          onTap: () {
            final req = _receivedRequests.firstWhere((r) => r['fromUid'] == uid,
                orElse: () => {});
            if (req.isNotEmpty) _acceptRequest(req['id'] as String, uid);
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
            decoration: BoxDecoration(
              color: innGreen,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text('Confirm',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          ),
        );
      default:
        return GestureDetector(
          onTap: () => _sendRequest(uid),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
            decoration: BoxDecoration(
              color: innGreen,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text('Add',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          ),
        );
    }
  }

  // ═══════════════════════════════════════════════════════════════
  //  REMOVE FRIEND SHEET
  // ═══════════════════════════════════════════════════════════════

  Future<bool?> _showRemoveFriendSheet(AppUser friend) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).padding.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: Theme.of(ctx).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: _getAvatarColor(friend.uid),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Text(
                  _getInitials(friend.name),
                  style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Remove ${friend.name}?',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(ctx).textTheme.bodyLarge?.color)),
            const SizedBox(height: 6),
            Text(
              'They won\'t be notified. You can\nadd them back anytime.',
              style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                  height: 1.4),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () => Navigator.of(ctx).pop(true),
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: const Color(0xFFEB4D3D),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Text('Remove',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.of(ctx).pop(false),
              child: Container(
                width: double.infinity,
                height: 50,
                decoration: BoxDecoration(
                  color: Theme.of(ctx).cardColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text('Cancel',
                      style: TextStyle(
                          color: Theme.of(ctx).textTheme.bodyLarge?.color,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
