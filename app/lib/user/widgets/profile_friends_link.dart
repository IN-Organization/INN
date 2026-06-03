import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/pages/profile/friends_list_screen.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Profile row: up to 3 stacked friend avatars + gray "N friends" → [FriendsListScreen].
class ProfileFriendsLink extends StatefulWidget {
  final AppUser user;

  const ProfileFriendsLink({super.key, required this.user});

  @override
  ProfileFriendsLinkState createState() => ProfileFriendsLinkState();
}

class ProfileFriendsLinkState extends State<ProfileFriendsLink> {
  static const double avatarSize = 22;
  static const double avatarOverlap = 14;

  final FriendService _friendService = FriendService();

  List<AppUser> _friends = [];
  int _count = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    final cached = FriendService.cachedFriendIds;
    if (cached != null) {
      _count = cached.length;
    }
    _load();
  }

  Future<void> reload({bool forceRefresh = false}) => _load(forceRefresh: forceRefresh);

  Future<void> _load({bool forceRefresh = false}) async {
    final showSpinner = _friends.isEmpty && _count == 0;
    if (mounted && showSpinner) setState(() => _loading = true);
    try {
      final users = await _friendService.getFriendUsers(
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
        builder: (_) => FriendsListScreen(user: widget.user),
      ),
    );
    if (mounted) await reload(forceRefresh: true);
  }

  static String _friendsLabel(int count) {
    if (count == 1) return '1 friend';
    return '$count friends';
  }

  @override
  Widget build(BuildContext context) {
    final secondary = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    if (_loading) {
      return Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          height: avatarSize,
          width: 16,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: secondary,
          ),
        ),
      );
    }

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
              _friendsLabel(_count),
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

/// Up to three overlapping friend avatars for profile headers.
class ProfileStackedFriendAvatars extends StatelessWidget {
  final List<AppUser> friends;
  final Color ringColor;

  const ProfileStackedFriendAvatars({
    required this.friends,
    required this.ringColor,
  });

  static double widthForCount(int count) {
    if (count <= 0) return 0;
    return ProfileFriendsLinkState.avatarSize +
        (count - 1) * ProfileFriendsLinkState.avatarOverlap;
  }

  @override
  Widget build(BuildContext context) {
    final n = friends.length.clamp(0, 3);
    if (n == 0) return const SizedBox.shrink();

    return SizedBox(
      width: widthForCount(n),
      height: ProfileFriendsLinkState.avatarSize,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < n; i++)
            Positioned(
              left: i * ProfileFriendsLinkState.avatarOverlap,
              child: Container(
                width: ProfileFriendsLinkState.avatarSize,
                height: ProfileFriendsLinkState.avatarSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ringColor, width: 1.5),
                ),
                child: ClipOval(
                  child: InnProfilePhoto(
                    key: ValueKey('profile-friends-stack:${friends[i].uid}'),
                    profilePhotoUrl: friends[i].profilePhotoUrl,
                    cacheNamespace: 'profile-friends:${friends[i].uid}',
                    width: ProfileFriendsLinkState.avatarSize,
                    height: ProfileFriendsLinkState.avatarSize,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
