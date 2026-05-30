import 'dart:async';
import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

class MyFriendsScreen extends StatefulWidget {
  final AppUser user;

  const MyFriendsScreen({super.key, required this.user});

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
  List<String> _friendUids = [];
  bool _loadingMyFriends = true;

  @override
  void initState() {
    super.initState();
    final cached = FriendService.cachedFriendIds;
    if (cached != null) {
      _friendUids = List<String>.from(cached);
      _loadingMyFriends = false;
    }
    _loadFriendUids();
  }

  Future<void> _loadFriendUids() async {
    if (FriendService.cachedFriendIds == null && mounted) {
      setState(() => _loadingMyFriends = true);
    }
    try {
      final uids = await _friendService.getFriends();
      if (mounted) {
        setState(() {
          _friendUids = uids;
          _loadingMyFriends = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMyFriends = false);
    }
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
      if (FriendService.normalizeFriendSearchQuery(query).isEmpty) {
        setState(() {
          _searchResults = [];
          _isSearching = false;
        });
        return;
      }
      setState(() => _isSearching = true);
      final results = await _friendService.searchUsers(query, widget.user.uid);
      setState(() {
        _searchResults = results;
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
          color: isSelected
              ? (isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(21),
          boxShadow: isSelected && !isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.1),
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
                ? (isDark ? Colors.white : Colors.black)
                : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 15,
          ),
        ),
      ),
    );
  }

  Widget _buildMyFriends(bool isDark) {
    if (_loadingMyFriends && _friendUids.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: innGreen),
      );
    }

    if (_friendUids.isEmpty) {
      return _buildEmptyFriendsState(isDark);
    }

    return ListView.separated(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: _friendUids.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final uid = _friendUids[index];
        return FutureBuilder<AppUser?>(
          future: _friendService.getUserByUidMemo(uid),
          builder: (context, userSnap) {
            if (!userSnap.hasData) return const SizedBox.shrink();
            final friend = userSnap.data!;
            return _buildUserTile(
              friend,
              isDark,
              trailing: IconButton(
                icon: Icon(Icons.close_rounded,
                    color: Colors.grey.shade400, size: 20),
                onPressed: () => _showRemoveFriendDialog(friend),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyFriendsState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_add_rounded, size: 64,
                color: Colors.grey.shade300),
            const SizedBox(height: 20),
            Text(
              'No friends yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Add friends so you can invite them to your plans.',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade500,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextButton.icon(
              onPressed: () => setState(() => _selectedTab = 1),
              icon: const Icon(Icons.search_rounded, color: innGreen, size: 20),
              label: const Text(
                'Find friends',
                style: TextStyle(
                  color: innGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscover(bool isDark) {
    return Column(
      children: [
        const SizedBox(height: 16),
        _buildSearchBar(isDark),
        Expanded(
          child: _isSearching
              ? const Center(child: CircularProgressIndicator(color: innGreen))
              : (FriendService.normalizeFriendSearchQuery(
                          _searchController.text)
                      .isEmpty)
                  ? _buildEmptyState(
                      'Find friends',
                      'Search by name or username to find people you know.',
                      Icons.person_search_rounded,
                      isDark,
                    )
                  : (_searchResults.isEmpty)
                      ? _buildEmptyState(
                          'No results found',
                          'Try a different name or username.',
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
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final fieldBg = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFFF1F2F6);
    final hintColor =
        isDark ? Colors.grey.shade500 : const Color(0xFF5F6064);

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Container(
        height: 38,
        decoration: BoxDecoration(
          color: fieldBg,
          borderRadius: BorderRadius.circular(27),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ],
        ),
        child: TextField(
          controller: _searchController,
          onChanged: _onSearchChanged,
          style: TextStyle(fontSize: 16, color: textColor),
          decoration: InputDecoration(
            hintText: 'Search by name or username',
            hintStyle: TextStyle(color: hintColor, fontSize: 16),
            prefixIcon: Icon(Icons.search_rounded, color: hintColor),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 4),
          ),
        ),
      ),
    );
  }

  Widget _buildUserTile(AppUser person, bool isDark, {Widget? trailing}) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => UserProfileNavigation.open(
          context,
          viewer: widget.user,
          profileUser: person,
        ),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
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
              InnProfilePhoto(
                profilePhotoUrl: person.profilePhotoUrl,
                radius: 24,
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
                      person.username,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAddFriendButton(AppUser person) {
    return FutureBuilder<bool>(
      future: _friendService.areFriends(widget.user.uid, person.uid),
      builder: (context, snapshot) {
        if (snapshot.data == true) {
          return const Icon(Icons.check_circle_rounded,
              color: innGreen, size: 28);
        }
        return ElevatedButton(
          onPressed: () => _sendRequest(person),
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

  Future<void> _sendRequest(AppUser person) async {
    try {
      final becameFriends = await _friendService.sendFriendRequest(
        fromUid: widget.user.uid,
        toUid: person.uid,
      );
      FriendService.invalidateFriendsListCache();
      if (mounted && becameFriends) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'You and ${person.username} are now friends!',
            ),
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

  void _showRemoveFriendDialog(AppUser friend) {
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
              await _friendService.removeFriend(widget.user.uid, friend.uid);
              FriendService.invalidateFriendsListCache();
              await _loadFriendUids();
            },
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
