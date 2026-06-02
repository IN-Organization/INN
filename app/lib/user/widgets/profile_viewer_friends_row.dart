import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/pages/profile/profile_user_friends_list_screen.dart';
import 'package:app/user/widgets/profile_friends_link.dart';

/// Tappable friend count + preview avatars on another user's profile (friends only).
class ProfileViewerFriendsLink extends StatefulWidget {
  final AppUser profileUser;
  final AppUser viewer;
  final int? initialCount;

  const ProfileViewerFriendsLink({
    super.key,
    required this.profileUser,
    required this.viewer,
    this.initialCount,
  });

  @override
  ProfileViewerFriendsLinkState createState() => ProfileViewerFriendsLinkState();
}

class ProfileViewerFriendsLinkState extends State<ProfileViewerFriendsLink> {
  final FriendService _friendService = FriendService();

  List<AppUser> _friends = [];
  int? _count;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _count = widget.initialCount;
    _load();
  }

  @override
  void didUpdateWidget(covariant ProfileViewerFriendsLink oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileUser.uid != widget.profileUser.uid ||
        oldWidget.initialCount != widget.initialCount) {
      _count = widget.initialCount;
      _friends = [];
      _loading = true;
      _load();
    }
  }

  Future<void> reload({bool forceRefresh = false}) =>
      _load(forceRefresh: forceRefresh);

  Future<void> _load({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = true);
    try {
      final users = await _friendService.getFriendUsersForUser(
        widget.profileUser.uid,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _friends = users;
        _count = users.length;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _openFriendsList() async {
    HapticFeedback.lightImpact();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProfileUserFriendsListScreen(
          viewer: widget.viewer,
          profileUser: widget.profileUser,
        ),
      ),
    );
    if (mounted) await reload(forceRefresh: true);
  }

  static String _label(int count) {
    if (count == 1) return '1 friend';
    return '$count friends';
  }

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    if (_loading && _friends.isEmpty && _count == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          height: ProfileFriendsLinkState.avatarSize,
          width: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: secondary,
          ),
        ),
      );
    }

    final count = _count ?? _friends.length;
    final preview = _friends.take(3).toList();
    final ring = Theme.of(context).scaffoldBackgroundColor;

    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: _openFriendsList,
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (preview.isNotEmpty)
              ProfileStackedFriendAvatars(
                friends: preview,
                ringColor: ring,
              ),
            if (preview.isNotEmpty) const SizedBox(width: 8),
            Text(
              _label(count),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: secondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
