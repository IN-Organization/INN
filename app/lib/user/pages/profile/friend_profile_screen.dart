import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/profile_public_listings_section.dart';
import 'package:app/user/widgets/profile_instagram_link.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Read-only profile for any user: photo, friends count, public activities.
class FriendProfileScreen extends StatefulWidget {
  final AppUser viewer;
  final AppUser profileUser;

  const FriendProfileScreen({
    super.key,
    required this.viewer,
    required this.profileUser,
  });

  @override
  State<FriendProfileScreen> createState() => _FriendProfileScreenState();
}

class _FriendProfileScreenState extends State<FriendProfileScreen> {
  static const double _kSectionGap = 32;
  static const double _kTitleContentGap = 16;

  final InnApiService _api = InnApiService();
  final GlobalKey<ProfilePublicListingsSectionState> _publicListingsKey =
      GlobalKey<ProfilePublicListingsSectionState>();

  AppUser? _profileOverride;
  int? _friendsCount;
  bool _loadingProfile = true;
  bool _loadFailed = false;
  bool _isFriendWithViewer = false;

  AppUser get _profileUser => _profileOverride ?? widget.profileUser;

  bool get _isOwnProfile =>
      widget.viewer.uid.trim() == widget.profileUser.uid.trim();

  String get _topBarTitle {
    if (_loadingProfile) return '';
    final handle = _profileUser.username.trim();
    if (handle.isNotEmpty) return handle;
    return _profileUser.name.trim();
  }

  @override
  void initState() {
    super.initState();
    FriendService.invalidateUserProfileCache(widget.profileUser.uid.trim());
    _loadProfileData();
  }

  @override
  void didUpdateWidget(covariant FriendProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileUser.uid.trim() != widget.profileUser.uid.trim()) {
      FriendService.invalidateUserProfileCache(widget.profileUser.uid.trim());
      _profileOverride = null;
      _friendsCount = null;
      _loadFailed = false;
      _loadProfileData();
    }
  }

  Future<void> _loadProfileData() async {
    final uid = widget.profileUser.uid.trim();
    if (uid.isEmpty) {
      if (mounted) {
        setState(() {
          _loadingProfile = false;
          _loadFailed = true;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loadingProfile = true;
        _loadFailed = false;
      });
    }

    try {
      final map = await _api.getUser(uid, bypassCache: true);
      if (!mounted || widget.profileUser.uid.trim() != uid) return;
      final isFriend = _isOwnProfile ||
          map['isFriend'] == true ||
          map['is_friend'] == true;

      final fresh = AppUser.fromMap(map, uid);
      final count = isFriend
          ? InnApiService.countFieldFromMap(
              map,
              keys: const ['friendsCount', 'friends_count', 'count'],
            )
          : null;

      if (!mounted) return;
      setState(() {
        _profileOverride = fresh;
        _isFriendWithViewer = isFriend;
        _friendsCount = count;
        _loadingProfile = false;
        _loadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingProfile = false;
        _loadFailed = _profileOverride == null;
      });
    }
  }

  Future<void> _refreshAll() async {
    FriendService.invalidateUserProfileCache(widget.profileUser.uid.trim());
    await _loadProfileData();
    if (mounted) {
      await _publicListingsKey.currentState?.reload();
    }
  }

  String _formatCount(int count) {
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }

  String? get _profilePhotoToShow {
    final u = _profileUser.profilePhotoUrl?.trim();
    if (u != null && u.isNotEmpty) return u;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          color: innGreen,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SizedBox(
                    height: 44,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              Navigator.of(context).pop();
                            },
                            icon: Icon(
                              Icons.chevron_left_rounded,
                              size: 32,
                              color: isDark
                                  ? Colors.grey.shade400
                                  : Colors.grey.shade700,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 48),
                          child: Text(
                            _topBarTitle,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: _kSectionGap),
                if (_loadingProfile)
                  _ProfileHeaderSkeleton(
                    secondaryTextColor: secondaryTextColor,
                  )
                else if (_loadFailed)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      children: [
                        Text(
                          'Could not load profile.',
                          style: TextStyle(color: secondaryTextColor),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: _loadProfileData,
                          child: const Text(
                            'Try again',
                            style: TextStyle(
                              color: innGreen,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  _buildProfileHeader(
                    isDark,
                    textColor,
                    secondaryTextColor,
                  ),
                if (!_loadingProfile && !_loadFailed) ...[
                  const SizedBox(height: _kSectionGap),
                  ProfilePublicListingsSection(
                    key: _publicListingsKey,
                    user: _profileUser,
                    viewerUser: widget.viewer,
                    isOtherUserProfile: !_isOwnProfile,
                    canViewHostListings: _isOwnProfile || _isFriendWithViewer,
                    sectionGap: _kSectionGap,
                    titleContentGap: _kTitleContentGap,
                  ),
                ],
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProfileHeader(
    bool isDark,
    Color textColor,
    Color secondaryTextColor,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 104,
            height: 104,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? Colors.transparent : innGreen,
            ),
            child: ClipOval(
              child: InnProfilePhoto(
                profilePhotoUrl: _profilePhotoToShow,
                cacheNamespace: 'friend-profile:${_profileUser.uid}',
                width: 104,
                height: 104,
              ),
            ),
          ),
          const SizedBox(height: 20),
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      _profileUser.name,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (_profileUser.username.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  _profileUser.username,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: secondaryTextColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              if (_profileUser.bio?.trim().isNotEmpty ?? false) ...[
                const SizedBox(height: 12),
                Text(
                  _profileUser.bio!.trim(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                    color: secondaryTextColor,
                  ),
                ),
              ],
              ProfileInstagramLink(user: _profileUser),
              const SizedBox(height: 8),
              if (_isOwnProfile || _isFriendWithViewer)
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                    children: [
                      TextSpan(text: _formatCount(_friendsCount ?? 0)),
                      TextSpan(
                        text: ' friends',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          color: secondaryTextColor,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Text(
                  'Add as a friend to see more',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: secondaryTextColor,
                  ),
                  textAlign: TextAlign.center,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProfileHeaderSkeleton extends StatelessWidget {
  final Color secondaryTextColor;

  const _ProfileHeaderSkeleton({required this.secondaryTextColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          InnShimmer(
            child: InnSkeletonBox(
              width: 104,
              height: 104,
              borderRadius: BorderRadius.circular(52),
            ),
          ),
          const SizedBox(height: 20),
          InnShimmer(
            child: InnSkeletonBox(width: 160, height: 22),
          ),
          const SizedBox(height: 8),
          InnShimmer(
            child: InnSkeletonBox(width: 100, height: 14),
          ),
          const SizedBox(height: 8),
          InnShimmer(
            child: InnSkeletonBox(width: 72, height: 14),
          ),
        ],
      ),
    );
  }
}
