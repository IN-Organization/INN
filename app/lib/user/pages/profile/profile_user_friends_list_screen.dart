import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Read-only list of another user's friends (viewer must already be friends).
class ProfileUserFriendsListScreen extends StatefulWidget {
  final AppUser viewer;
  final AppUser profileUser;

  const ProfileUserFriendsListScreen({
    super.key,
    required this.viewer,
    required this.profileUser,
  });

  @override
  State<ProfileUserFriendsListScreen> createState() =>
      _ProfileUserFriendsListScreenState();
}

class _ProfileUserFriendsListScreenState
    extends State<ProfileUserFriendsListScreen> {
  final FriendService _friendService = FriendService();

  List<AppUser> _friends = [];
  bool _loading = true;
  String? _error;

  String get _title {
    final name = widget.profileUser.name.trim();
    if (name.isEmpty) return 'Friends';
    final first = name.split(RegExp(r'\s+')).first;
    return "$first's friends";
  }

  @override
  void initState() {
    super.initState();
    _load(forceRefresh: false);
  }

  Future<void> _load({required bool forceRefresh}) async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final users = await _friendService.getFriendUsersForUser(
        widget.profileUser.uid,
        forceRefresh: forceRefresh,
      );
      if (!mounted) return;
      setState(() {
        _friends = users;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load friends. Pull down to try again.';
      });
    }
  }

  Future<void> _openFriend(AppUser friend) async {
    HapticFeedback.lightImpact();
    await UserProfileNavigation.open(
      context,
      viewer: widget.viewer,
      profileUser: friend,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondary = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return ProfileScaffold(
      title: _title,
      gapBelowTitle: 34,
      disableScroll: true,
      child: RefreshIndicator(
        color: innGreen,
        onRefresh: () => _load(forceRefresh: true),
        child: _loading && _friends.isEmpty
            ? const Center(
                child: CircularProgressIndicator(color: innGreen),
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  if (_error != null) ...[
                    Text(
                      _error!,
                      style: TextStyle(fontSize: 14, color: secondary),
                    ),
                    TextButton(
                      onPressed: () => _load(forceRefresh: true),
                      child: const Text(
                        'Retry',
                        style: TextStyle(
                          color: innGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ] else if (_friends.isEmpty && !_loading)
                    Text(
                      'No friends yet',
                      style: TextStyle(fontSize: 15, color: secondary),
                    )
                  else
                    ..._friends.map(
                      (friend) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _openFriend(friend),
                            borderRadius: BorderRadius.circular(14),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  InnProfilePhoto(
                                    profilePhotoUrl: friend.profilePhotoUrl,
                                    cacheNamespace:
                                        'user-friends-list:${friend.uid}',
                                    radius: 22,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          friend.name,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w600,
                                            color: textColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        if (friend.username.isNotEmpty)
                                          Text(
                                            friend.username.startsWith('@')
                                                ? friend.username
                                                : '@${friend.username}',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: secondary,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
