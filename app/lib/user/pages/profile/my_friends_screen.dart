import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

class MyFriendsScreen extends StatefulWidget {
  final AppUser user;

  const MyFriendsScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<MyFriendsScreen> createState() => _MyFriendsScreenState();
}

class _MyFriendsScreenState extends State<MyFriendsScreen> {
  int _selectedTab = 0; // 0: My Friends, 1: Discover
  final TextEditingController _searchController = TextEditingController();
  final FriendService _friendService = FriendService();

  List<AppUser> _searchResults = [];
  bool _isSearching = false;
  Timer? _searchDebounce;

  // Mock Data
  late List<AppUser> _mockFriends;
  final List<AppUser> _mockDiscover = [
    AppUser(
        uid: 'm6',
        name: 'Emily Watson',
        username: 'emily_w',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 'm7',
        name: 'Omar Khalid',
        username: 'omar_k',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 'm8',
        name: 'Sophia Chen',
        username: 'sophia_c',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 'm9',
        name: 'Karim Ali',
        username: 'karim_a',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
    AppUser(
        uid: 'm10',
        name: 'Jessica Lee',
        username: 'jessica_l',
        email: '',
        phoneNumber: '',
        userType: 'user',
        createdAt: DateTime.now()),
  ];

  @override
  void initState() {
    super.initState();
    _mockFriends = [
      AppUser(
          uid: 'm1',
          name: 'Ahmed Hassan',
          username: 'ahmed_h',
          email: '',
          phoneNumber: '',
          userType: 'user',
          createdAt: DateTime.now()),
      AppUser(
          uid: 'm2',
          name: 'Sarah Miller',
          username: 'sarahm',
          email: '',
          phoneNumber: '',
          userType: 'user',
          createdAt: DateTime.now()),
      AppUser(
          uid: 'm3',
          name: 'John Doe',
          username: 'johndoe',
          email: '',
          phoneNumber: '',
          userType: 'user',
          createdAt: DateTime.now()),
      AppUser(
          uid: 'm4',
          name: 'Laila Ibrahim',
          username: 'laila_i',
          email: '',
          phoneNumber: '',
          userType: 'user',
          createdAt: DateTime.now()),
      AppUser(
          uid: 'm5',
          name: 'Mike Ross',
          username: 'mike_r',
          email: '',
          phoneNumber: '',
          userType: 'user',
          createdAt: DateTime.now()),
    ];
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_searchDebounce?.isActive ?? false) _searchDebounce!.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 500), () async {
      if (query.isEmpty) {
        setState(() {
          _searchResults = [];
          _isSearching = false;
        });
        return;
      }
      setState(() => _isSearching = true);
      final results = await _friendService.searchUsers(query, widget.user.uid);

      final filteredMocks = _mockDiscover
          .where((u) =>
              u.username.toLowerCase().contains(query.toLowerCase()) ||
              u.name.toLowerCase().contains(query.toLowerCase()))
          .toList();

      setState(() {
        _searchResults = [...filteredMocks, ...results];
        _isSearching = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ProfileScaffold(
      title: 'My Friends',
      disableScroll: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          children: [
            _buildTabToggle(isDark),
            Expanded(
              child: _selectedTab == 0
                  ? _buildMyFriends(isDark)
                  : _buildDiscover(isDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabToggle(bool isDark) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withOpacity(0.05)
              : Colors.black.withOpacity(0.04),
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          children: [
            Expanded(child: _buildTabItem(0, 'My Friends', isDark)),
            Expanded(child: _buildTabItem(1, 'Discover', isDark)),
          ],
        ),
      ),
    );
  }

  Widget _buildTabItem(int index, String label, bool isDark) {
    final bool isSelected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(21),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ]
              : [],
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? Colors.black
                : (isDark ? Colors.grey : Colors.grey.shade600),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  Widget _buildMyFriends(bool isDark) {
    return StreamBuilder<List<String>>(
      stream: _friendService.getFriendsStream(widget.user.uid),
      builder: (context, snapshot) {
        final friendUids = snapshot.data ?? [];

        if (friendUids.isEmpty && _mockFriends.isEmpty) {
          return _buildEmptyState(
            'No friends yet',
            'Find people you know in the Discover tab!',
            Icons.person_add_disabled_rounded,
            isDark,
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: _mockFriends.length + friendUids.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index < _mockFriends.length) {
              final friend = _mockFriends[index];
              return _buildUserTile(
                friend,
                isDark,
                trailing: IconButton(
                  icon: Icon(Icons.close_rounded,
                      color: Colors.grey.shade400, size: 20),
                  onPressed: () =>
                      _showRemoveFriendDialog(friend, isMock: true),
                ),
              );
            } else {
              final realIndex = index - _mockFriends.length;
              return FutureBuilder<AppUser?>(
                future: _friendService.getUserByUid(friendUids[realIndex]),
                builder: (context, userSnap) {
                  if (!userSnap.hasData) return const SizedBox.shrink();
                  final friend = userSnap.data!;
                  return _buildUserTile(
                    friend,
                    isDark,
                    trailing: IconButton(
                      icon: Icon(Icons.close_rounded,
                          color: Colors.grey.shade400, size: 20),
                      onPressed: () =>
                          _showRemoveFriendDialog(friend, isMock: false),
                    ),
                  );
                },
              );
            }
          },
        );
      },
    );
  }

  Widget _buildDiscover(bool isDark) {
    return Column(
      children: [
        SizedBox(height: 16), // Add 16px space between tabs and search bar
        _buildSearchBar(isDark),
        Expanded(
          child: _isSearching
              ? const Center(child: CircularProgressIndicator(color: innGreen))
              : (_searchResults.isEmpty && _searchController.text.isEmpty)
                  ? ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: _mockDiscover.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final person = _mockDiscover[index];
                        return _buildUserTile(
                          person,
                          isDark,
                          trailing: _buildAddFriendButton(person, isMock: true),
                        );
                      },
                    )
                  : (_searchResults.isEmpty)
                      ? _buildEmptyState(
                          'No results found',
                          'Search for your friends by their username.',
                          Icons.search_rounded,
                          isDark,
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: _searchResults.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final person = _searchResults[index];
                            return _buildUserTile(
                              person,
                              isDark,
                              trailing: _buildAddFriendButton(person),
                            );
                          },
                        ),
        ),
      ],
    );
  }

  Widget _buildSearchBar(bool isDark) {
    return Padding(
      padding:
          const EdgeInsets.only(bottom: 24), // Add 24px space below search bar
      child: Container(
        height: 38, // Set search bar height to 38px
        decoration: BoxDecoration(
          color: const Color(0xFFF1F2F6), // Set color to #F1F2F6
          borderRadius: BorderRadius.circular(27),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            )
          ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          decoration: InputDecoration(
            hintText: 'Search username...',
            hintStyle: TextStyle(color: const Color(0xFF5F6064), fontSize: 16),
            prefixIcon:
                Icon(Icons.search_rounded, color: const Color(0xFF5F6064)),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
                vertical: 4), // Reduce content padding
          ),
        ),
      ),
    );
  }

  Widget _buildUserTile(AppUser person, bool isDark, {Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Theme.of(context).cardColor : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundImage: person.profilePhotoUrl != null &&
                    person.profilePhotoUrl!.isNotEmpty
                ? NetworkImage(person.profilePhotoUrl!)
                : null,
            backgroundColor: innGreen.withOpacity(0.1),
            child: (person.profilePhotoUrl == null ||
                    person.profilePhotoUrl!.isEmpty)
                ? Text(
                    person.name.isNotEmpty ? person.name[0].toUpperCase() : '?',
                    style: const TextStyle(
                        color: innGreen, fontWeight: FontWeight.bold),
                  )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  person.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                Text(
                  '@${person.username}',
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildAddFriendButton(AppUser person, {bool isMock = false}) {
    return FutureBuilder<bool>(
      future: isMock
          ? Future.value(false)
          : _friendService.areFriends(widget.user.uid, person.uid),
      builder: (context, snapshot) {
        if (snapshot.data == true) {
          return const Icon(Icons.check_circle_rounded,
              color: innGreen, size: 28);
        }
        return ElevatedButton(
          onPressed: () => _sendRequest(person, isMock: isMock),
          style: ElevatedButton.styleFrom(
            backgroundColor: innGreen,
            foregroundColor: Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Add',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
        );
      },
    );
  }

  Widget _buildEmptyState(
      String title, String subtitle, IconData icon, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _sendRequest(AppUser person, {bool isMock = false}) async {
    try {
      if (!isMock) {
        await _friendService.sendFriendRequest(
          fromUid: widget.user.uid,
          toUid: person.uid,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Friend request sent to ${person.username}!'),
            backgroundColor: innGreen,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send request: $e')),
        );
      }
    }
  }

  void _showRemoveFriendDialog(AppUser friend, {required bool isMock}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Friend'),
        content: Text('Are you sure you want to remove ${friend.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              if (isMock) {
                setState(() {
                  _mockFriends.removeWhere((f) => f.uid == friend.uid);
                });
              } else {
                await _friendService.removeFriend(widget.user.uid, friend.uid);
              }
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
