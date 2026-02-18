// User Community Screen - Frontend Implementation Only
// This screen uses mock data for demonstration purposes
// No backend services or API calls are integrated
// All actions (friend requests, search, etc.) update local state only

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';

class UserCommunityScreen extends StatefulWidget {
  final AppUser user;

  const UserCommunityScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserCommunityScreen> createState() => _UserCommunityScreenState();
}

class _UserCommunityScreenState extends State<UserCommunityScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  TabController? _tabController;
  List<AppUser> _searchResults = [];
  bool _isSearchLoading = false;
  Timer? _debounce;

  List<AppUser> _friends = [];
  List<AppUser> _receivedRequests = [];
  List<AppUser> _sentRequests = [];
  List<AppUser> _suggestedUsers = [];

  // Mock data for demonstration (Frontend only - no backend integration)
  static final _mockFriends = [
    AppUser(
      uid: 'm1',
      name: 'Omar Al-Rashid',
      username: 'omar.rashid',
      email: 'omar@mail.com',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime(2025, 3, 12),
    ),
    AppUser(
      uid: 'm2',
      name: 'Sarah Ahmed',
      username: 'sarah_a',
      email: 'sarah@mail.com',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime(2025, 6, 1),
    ),
    AppUser(
      uid: 'm3',
      name: 'Khalid Hassan',
      username: 'khalid.h',
      email: 'khalid@mail.com',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime(2025, 8, 20),
    ),
  ];

  // Mock incoming friend requests
  static final _mockReceivedRequests = [
    AppUser(
      uid: 'r1',
      name: 'Fatima Al-Zahrani',
      username: 'fatima.z',
      email: 'fatima@mail.com',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime(2025, 10, 5),
    ),
    AppUser(
      uid: 'r2',
      name: 'Ahmed Mohamed',
      username: 'ahmed_m',
      email: 'ahmed@mail.com',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime(2025, 11, 2),
    ),
  ];

  // Mock sent friend requests
  static final _mockSentRequests = [
    AppUser(
      uid: 's1',
      name: 'Nora Abdullah',
      username: 'nora.a',
      email: 'nora@mail.com',
      phoneNumber: '',
      userType: 'user',
      createdAt: DateTime(2025, 9, 15),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    // Initialize mock data (Frontend only - no backend calls)
    _friends = List.from(_mockFriends);
    _receivedRequests = List.from(_mockReceivedRequests);
    _sentRequests = List.from(_mockSentRequests);
    _suggestedUsers = List.from(_mockFriends);
  }

  @override
  void dispose() {
    _tabController?.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _performSearch(String query) {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearchLoading = false;
      });
      return;
    }

    setState(() {
      _isSearchLoading = true;
    });

    // Mock search with debounce (Frontend only - no API calls)
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      setState(() {
        // Search across all mock users (friends + suggested users)
        final allUsers = [
          ..._mockFriends,
          ..._mockReceivedRequests,
          ..._mockSentRequests
        ];
        _searchResults = allUsers
            .where((user) =>
                user.name.toLowerCase().contains(query.toLowerCase()) ||
                user.username.toLowerCase().contains(query.toLowerCase()))
            .toList();
        _isSearchLoading = false;
      });
    });
  }

  void _showSearchSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildSearchSheet(),
    );
  }

  void _showProfilePreview(AppUser user) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildProfilePreview(user),
    );
  }

  int get _pendingRequestsCount => _receivedRequests.length;

  @override
  Widget build(BuildContext context) {
    // Wait for TabController to initialize
    if (_tabController == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 35),

            // Top Bar
            _buildTopBar(isDark, textColor, secondaryTextColor),

            const SizedBox(height: 20),

            // Tab Bar
            _buildTabBar(isDark, textColor, secondaryTextColor),

            const SizedBox(height: 16),

            // Tab Content
            Expanded(
              child: TabBarView(
                controller: _tabController!,
                children: [
                  _buildFriendsTab(isDark, textColor, secondaryTextColor),
                  _buildRequestsTab(isDark, textColor, secondaryTextColor),
                  _buildDiscoverTab(isDark, textColor, secondaryTextColor),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Top Bar with Title, Search Icon, and Requests Badge
  Widget _buildTopBar(bool isDark, Color textColor, Color secondaryTextColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Text(
            'Community',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const Spacer(),
          // Search Icon
          GestureDetector(
            onTap: _showSearchSheet,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.search_rounded,
                size: 22,
                color: secondaryTextColor,
              ),
            ),
          ),
          const SizedBox(width: 12),
          // Requests Indicator
          GestureDetector(
            onTap: () {
              _tabController?.animateTo(1);
            },
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                children: [
                  Center(
                    child: Icon(
                      Icons.notifications_rounded,
                      size: 22,
                      color: secondaryTextColor,
                    ),
                  ),
                  if (_pendingRequestsCount > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: const BoxDecoration(
                          color: Color(0xFFFA0226),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            _pendingRequestsCount > 9
                                ? '9+'
                                : '$_pendingRequestsCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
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
        ],
      ),
    );
  }

  // Custom Tab Bar
  Widget _buildTabBar(bool isDark, Color textColor, Color secondaryTextColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        height: 48,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TabBar(
          controller: _tabController!,
          indicator: BoxDecoration(
            color: innGreen,
            borderRadius: BorderRadius.circular(10),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: Colors.white,
          unselectedLabelColor: secondaryTextColor,
          labelStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          tabs: const [
            Tab(text: 'Friends'),
            Tab(text: 'Requests'),
            Tab(text: 'Discover'),
          ],
        ),
      ),
    );
  }

  // Friends Tab
  Widget _buildFriendsTab(
      bool isDark, Color textColor, Color secondaryTextColor) {
    if (_friends.isEmpty) {
      return _buildEmptyState(
        icon: Icons.people_outline_rounded,
        title: 'Start connecting with people',
        buttonText: 'Discover People',
        onPressed: () => _tabController?.animateTo(2),
        isDark: isDark,
        textColor: textColor,
        secondaryTextColor: secondaryTextColor,
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _friends.length,
      itemBuilder: (context, index) {
        final friend = _friends[index];
        return _buildFriendCard(friend, isDark, textColor, secondaryTextColor);
      },
    );
  }

  // Friend Card
  Widget _buildFriendCard(
      AppUser friend, bool isDark, Color textColor, Color secondaryTextColor) {
    return GestureDetector(
      onTap: () => _showProfilePreview(friend),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            // Profile Picture
            CircleAvatar(
              radius: 28,
              backgroundColor: innGreen,
              child: Text(
                friend.name[0].toUpperCase(),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Name and Status
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    friend.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Last active 2h ago',
                    style: TextStyle(
                      fontSize: 13,
                      color: secondaryTextColor,
                    ),
                  ),
                ],
              ),
            ),
            // Three Dot Menu
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, color: secondaryTextColor),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onSelected: (value) {
                if (value == 'remove') {
                  _showRemoveFriendDialog(friend);
                } else if (value == 'block') {
                  _showBlockUserDialog(friend);
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'remove',
                  child: Text('Remove Friend'),
                ),
                const PopupMenuItem(
                  value: 'block',
                  child: Text('Block User'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Requests Tab
  Widget _buildRequestsTab(
      bool isDark, Color textColor, Color secondaryTextColor) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        // Incoming Requests Section
        if (_receivedRequests.isNotEmpty) ...[
          Text(
            'Incoming Requests',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          ..._receivedRequests.map((user) {
            return _buildIncomingRequestCard(
                user, isDark, textColor, secondaryTextColor);
          }).toList(),
          const SizedBox(height: 24),
        ],

        // Sent Requests Section
        if (_sentRequests.isNotEmpty) ...[
          Text(
            'Sent Requests',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 12),
          ..._sentRequests.map((user) {
            return _buildSentRequestCard(
                user, isDark, textColor, secondaryTextColor);
          }).toList(),
        ],

        // Empty State
        if (_receivedRequests.isEmpty && _sentRequests.isEmpty)
          _buildEmptyState(
            icon: Icons.inbox_rounded,
            title: 'No pending requests',
            buttonText: null,
            onPressed: null,
            isDark: isDark,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
          ),
      ],
    );
  }

  // Incoming Request Card
  Widget _buildIncomingRequestCard(
      AppUser user, bool isDark, Color textColor, Color secondaryTextColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: innGreen,
                child: Text(
                  user.name[0].toUpperCase(),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '3 mutual friends',
                      style: TextStyle(
                        fontSize: 13,
                        color: secondaryTextColor,
                      ),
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
                child: _buildActionButton(
                  label: 'Accept',
                  onTap: () => _acceptRequest(user.uid),
                  backgroundColor: innGreen,
                  textColor: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildActionButton(
                  label: 'Decline',
                  onTap: () => _declineRequest(user.uid),
                  backgroundColor:
                      isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                  textColor: textColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Sent Request Card
  Widget _buildSentRequestCard(
      AppUser user, bool isDark, Color textColor, Color secondaryTextColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: innGreen,
            child: Text(
              user.name[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pending',
                  style: TextStyle(
                    fontSize: 13,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => _cancelRequest(user.uid),
            child: Text(
              'Cancel',
              style: TextStyle(
                color: secondaryTextColor,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Discover Tab
  Widget _buildDiscoverTab(
      bool isDark, Color textColor, Color secondaryTextColor) {
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        // Suggested For You Section
        Text(
          '🔥 Suggested For You',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        const SizedBox(height: 12),
        ..._suggestedUsers.map((user) {
          return _buildSuggestedUserCard(
              user, isDark, textColor, secondaryTextColor);
        }).toList(),
        const SizedBox(height: 24),

        // Attending Same Plans Section
        Text(
          '👥 Attending Same Plans',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        const SizedBox(height: 12),
        ..._suggestedUsers.map((user) {
          return _buildAttendingSamePlanCard(
              user, isDark, textColor, secondaryTextColor);
        }).toList(),
      ],
    );
  }

  // Suggested User Card
  Widget _buildSuggestedUserCard(
      AppUser user, bool isDark, Color textColor, Color secondaryTextColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: innGreen,
            child: Text(
              user.name[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: [
                    _buildInterestTag('Sports', isDark),
                    _buildInterestTag('Food', isDark),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '5 mutual friends',
                  style: TextStyle(
                    fontSize: 12,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildAddFriendButton(() => _sendFriendRequest(user.uid)),
        ],
      ),
    );
  }

  // Attending Same Plan Card
  Widget _buildAttendingSamePlanCard(
      AppUser user, bool isDark, Color textColor, Color secondaryTextColor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: innGreen,
            child: Text(
              user.name[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: innGreen.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    'Beach Volleyball',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: innGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _buildAddFriendButton(() => _sendFriendRequest(user.uid)),
        ],
      ),
    );
  }

  // Interest Tag
  Widget _buildInterestTag(String label, bool isDark) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
        ),
      ),
    );
  }

  // Add Friend Button
  Widget _buildAddFriendButton(VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: innGreen,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Text(
          'Add',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // Action Button (Accept/Decline)
  Widget _buildActionButton({
    required String label,
    required VoidCallback onTap,
    required Color backgroundColor,
    required Color textColor,
  }) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }

  // Empty State
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    String? buttonText,
    VoidCallback? onPressed,
    required bool isDark,
    required Color textColor,
    required Color secondaryTextColor,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 80,
              color: secondaryTextColor.withOpacity(0.5),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
              textAlign: TextAlign.center,
            ),
            if (buttonText != null && onPressed != null) ...[
              const SizedBox(height: 24),
              GestureDetector(
                onTap: onPressed,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: innGreen,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    buttonText,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Search Sheet
  Widget _buildSearchSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Container(
      height: MediaQuery.of(context).size.height * 0.9,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 20),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: TextField(
              controller: _searchController,
              autofocus: true,
              onChanged: _performSearch,
              decoration: InputDecoration(
                hintText: 'Search by name or username',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: Theme.of(context).cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Search Results
          Expanded(
            child: _isSearchLoading
                ? const Center(child: CircularProgressIndicator())
                : _searchResults.isEmpty
                    ? Center(
                        child: Text(
                          _searchController.text.isEmpty
                              ? 'Start typing to search'
                              : 'No users found',
                          style: TextStyle(
                            fontSize: 15,
                            color: secondaryTextColor,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final user = _searchResults[index];
                          return _buildSearchResultCard(
                              user, isDark, textColor, secondaryTextColor);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  // Search Result Card
  Widget _buildSearchResultCard(
      AppUser user, bool isDark, Color textColor, Color secondaryTextColor) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        _showProfilePreview(user);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: innGreen,
              child: Text(
                user.name[0].toUpperCase(),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '@${user.username}',
                    style: TextStyle(
                      fontSize: 13,
                      color: secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '2 mutual friends',
                    style: TextStyle(
                      fontSize: 12,
                      color: secondaryTextColor.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
            _buildAddFriendButton(() => _sendFriendRequest(user.uid)),
          ],
        ),
      ),
    );
  }

  // Profile Preview Bottom Sheet
  Widget _buildProfilePreview(AppUser user) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Handle
          Container(
            margin: const EdgeInsets.only(top: 12, bottom: 20),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          // Profile Content
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  // Large Profile Picture
                  CircleAvatar(
                    radius: 60,
                    backgroundColor: innGreen,
                    child: Text(
                      user.name[0].toUpperCase(),
                      style: const TextStyle(
                        fontSize: 48,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Name
                  Text(
                    user.name,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  // Username
                  Text(
                    '@${user.username}',
                    style: TextStyle(
                      fontSize: 16,
                      color: secondaryTextColor,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Bio
                  Text(
                    'Coffee enthusiast ☕️ | Love outdoor adventures 🏔️ | Always up for new experiences',
                    style: TextStyle(
                      fontSize: 15,
                      color: textColor,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  // Interests Tags
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _buildInterestTag('Sports', isDark),
                      _buildInterestTag('Food', isDark),
                      _buildInterestTag('Travel', isDark),
                      _buildInterestTag('Music', isDark),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Stats
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildStatItem(
                          '15', 'Plans', textColor, secondaryTextColor),
                      Container(
                        width: 1,
                        height: 40,
                        margin: const EdgeInsets.symmetric(horizontal: 24),
                        color: isDark
                            ? Colors.grey.shade800
                            : Colors.grey.shade300,
                      ),
                      _buildStatItem(
                          '5', 'Mutual Friends', textColor, secondaryTextColor),
                    ],
                  ),
                  const SizedBox(height: 32),
                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                            _sendFriendRequest(user.uid);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: innGreen,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Center(
                              child: Text(
                                'Add Friend',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      GestureDetector(
                        onTap: () {
                          _showBlockUserDialog(user);
                        },
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.block_rounded,
                            color: secondaryTextColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Stat Item for Profile Preview
  Widget _buildStatItem(
      String value, String label, Color textColor, Color secondaryTextColor) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: secondaryTextColor,
          ),
        ),
      ],
    );
  }

  // Dialog Methods
  void _showRemoveFriendDialog(AppUser user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Friend'),
        content: Text('Are you sure you want to remove ${user.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _removeFriend(user.uid);
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showBlockUserDialog(AppUser user) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Block User'),
        content: Text('Are you sure you want to block ${user.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context); // Close profile preview if open
              _blockUser(user.uid);
            },
            child: const Text('Block', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // Action Methods (Mock data only - Frontend implementation)
  void _acceptRequest(String userId) {
    HapticFeedback.lightImpact();
    setState(() {
      final request = _receivedRequests.firstWhere((r) => r.uid == userId);
      _friends.add(request);
      _receivedRequests.removeWhere((r) => r.uid == userId);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Friend request accepted')),
    );
  }

  void _declineRequest(String userId) {
    HapticFeedback.lightImpact();
    setState(() {
      _receivedRequests.removeWhere((r) => r.uid == userId);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Friend request declined')),
    );
  }

  void _cancelRequest(String userId) {
    HapticFeedback.lightImpact();
    setState(() {
      _sentRequests.removeWhere((r) => r.uid == userId);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Friend request cancelled')),
    );
  }

  void _sendFriendRequest(String userId) {
    HapticFeedback.lightImpact();
    setState(() {
      final user = _suggestedUsers.firstWhere((u) => u.uid == userId,
          orElse: () => _searchResults.firstWhere((u) => u.uid == userId));
      if (!_sentRequests.any((r) => r.uid == userId)) {
        _sentRequests.add(user);
      }
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Friend request sent')),
    );
  }

  void _removeFriend(String userId) {
    HapticFeedback.lightImpact();
    setState(() {
      _friends.removeWhere((friend) => friend.uid == userId);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Friend removed')),
    );
  }

  void _blockUser(String userId) {
    HapticFeedback.lightImpact();
    setState(() {
      _friends.removeWhere((friend) => friend.uid == userId);
      _receivedRequests.removeWhere((r) => r.uid == userId);
      _sentRequests.removeWhere((r) => r.uid == userId);
      _suggestedUsers.removeWhere((u) => u.uid == userId);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('User blocked')),
    );
  }
}
