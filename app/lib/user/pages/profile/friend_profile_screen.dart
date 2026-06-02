import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/profile_public_listings_section.dart';
import 'package:app/user/widgets/profile_friends_link.dart';
import 'package:app/user/widgets/profile_instagram_link.dart';
import 'package:app/user/widgets/profile_viewer_friends_row.dart';
import 'package:app/user/pages/profile/edit_profile_screen.dart';
import 'package:app/user/widgets/profile_qr_bottom_sheet.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Read-only profile for any user: photo, friends, public activities, add-friend actions.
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

  final InnApiService _api = InnApiService();
  final FriendService _friendService = FriendService();
  final GlobalKey<ProfilePublicListingsSectionState> _publicListingsKey =
      GlobalKey<ProfilePublicListingsSectionState>();
  final GlobalKey<ProfileFriendsLinkState> _friendsLinkKey =
      GlobalKey<ProfileFriendsLinkState>();
  final GlobalKey<ProfileViewerFriendsLinkState> _viewerFriendsLinkKey =
      GlobalKey<ProfileViewerFriendsLinkState>();

  AppUser? _profileOverride;
  int? _friendsCount;
  bool _loadingProfile = true;
  bool _loadFailed = false;
  bool _isFriendWithViewer = false;
  String? _outgoingRequestId;
  bool _friendActionInFlight = false;

  AppUser get _profileUser => _profileOverride ?? widget.profileUser;

  bool get _isOwnProfile =>
      widget.viewer.uid.trim() == widget.profileUser.uid.trim();

  bool get _hasOutgoingRequest =>
      !_isOwnProfile &&
      !_isFriendWithViewer &&
      (_outgoingRequestId?.trim().isNotEmpty ?? false);

  String get _topBarTitle {
    if (_loadingProfile) return '';
    final handle = _profileUser.username.trim();
    if (handle.isNotEmpty) return handle;
    return _profileUser.name.trim();
  }

  String? get _profileUsernameLabel {
    final handle = _profileUser.username.trim();
    if (handle.isEmpty) return null;
    return handle.startsWith('@') ? handle : '@$handle';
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
      _outgoingRequestId = null;
      _loadFailed = false;
      _loadProfileData();
    }
  }

  String? _outgoingRequestIdFromSentItems(
    List<dynamic> items,
    String targetUid,
  ) {
    for (final item in items) {
      final m = Map<String, dynamic>.from(item as Map);
      final toUid = (m['toUserId'] ?? m['to_user_id'] ?? m['recipientId'])
          ?.toString()
          .trim();
      if (toUid != targetUid) continue;
      final rid = (m['id'] ?? m['requestId'])?.toString().trim();
      if (rid != null && rid.isNotEmpty) return rid;
    }
    return null;
  }

  Future<void> _loadOutgoingRequestState(String targetUid) async {
    if (_isOwnProfile) return;
    try {
      final items = await _api.getSentRequests();
      if (!mounted || widget.profileUser.uid.trim() != targetUid) return;
      setState(
        () => _outgoingRequestId = _outgoingRequestIdFromSentItems(items, targetUid),
      );
    } catch (_) {
      // Non-fatal; Add friend still works.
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
      final userFuture = _api.getUser(uid, bypassCache: true);
      final sentFuture = _isOwnProfile ? null : _api.getSentRequests();

      final map = await userFuture;
      if (!mounted || widget.profileUser.uid.trim() != uid) return;

      String? outgoingId;
      if (sentFuture != null) {
        try {
          final items = await sentFuture;
          outgoingId = _outgoingRequestIdFromSentItems(items, uid);
        } catch (_) {}
      }

      final isFriend = _isOwnProfile ||
          map['isFriend'] == true ||
          map['is_friend'] == true;

      final fresh = AppUser.fromMap(map, uid);
      int? count;
      if (isFriend && !_isOwnProfile) {
        count = InnApiService.countFieldFromMap(
          map,
          keys: const ['friendsCount', 'friends_count', 'count'],
        );
        if (count == null) {
          try {
            count = await _api.getUserFriendsCount(uid);
          } catch (_) {
            count = 0;
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _profileOverride = fresh;
        _isFriendWithViewer = isFriend;
        _friendsCount = count;
        _loadingProfile = false;
        _loadFailed = false;
        _outgoingRequestId = isFriend ? null : outgoingId;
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
      await Future.wait([
        _publicListingsKey.currentState?.reload() ?? Future<void>.value(),
        if (_isOwnProfile)
          _friendsLinkKey.currentState?.reload(forceRefresh: true) ??
              Future<void>.value()
        else if (_isFriendWithViewer)
          _viewerFriendsLinkKey.currentState?.reload(forceRefresh: true) ??
              Future<void>.value(),
      ]);
    }
  }

  void _shareProfile() {
    HapticFeedback.lightImpact();
    showProfileQrBottomSheet(
      context,
      _profileUser,
      viewer: widget.viewer,
    );
  }

  Future<void> _openEditProfile() async {
    HapticFeedback.lightImpact();
    final updated = await Navigator.of(context).push<AppUser?>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(user: _profileUser),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _profileOverride = updated);
    }
  }

  Future<void> _sendFriendRequest() async {
    if (_friendActionInFlight || _isFriendWithViewer || _hasOutgoingRequest) {
      return;
    }
    HapticFeedback.lightImpact();
    setState(() => _friendActionInFlight = true);
    try {
      final becameFriends = await _friendService.sendFriendRequest(
        fromUid: widget.viewer.uid,
        toUid: _profileUser.uid,
      );
      FriendService.invalidateFriendsListCache();
      if (!mounted) return;
      if (becameFriends) {
        await _loadProfileData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'You and ${_profileUser.username.trim().isNotEmpty ? _profileUser.username : _profileUser.name} are now friends',
              ),
              backgroundColor: innGreen,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        await _loadOutgoingRequestState(_profileUser.uid.trim());
        if (mounted) setState(() {});
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not send request. Try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _friendActionInFlight = false);
    }
  }

  Future<void> _confirmCancelOutgoingRequest() async {
    final requestId = _outgoingRequestId?.trim();
    if (requestId == null || requestId.isEmpty) {
      await _loadOutgoingRequestState(_profileUser.uid.trim());
      return;
    }

    final cs = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cs.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Cancel request?'),
        content: Text(
          'Cancel your friend request to ${_profileUser.username.trim().isNotEmpty ? _profileUser.username : _profileUser.name}?',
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

    setState(() => _friendActionInFlight = true);
    try {
      await _friendService.cancelFriendRequest(requestId);
      FriendService.invalidateFriendsListCache();
      if (!mounted) return;
      setState(() => _outgoingRequestId = null);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not cancel request. Try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _friendActionInFlight = false);
    }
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
    final usernameLabel = _profileUsernameLabel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 86,
                height: 86,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark ? Colors.transparent : innGreen,
                ),
                child: ClipOval(
                  child: InnProfilePhoto(
                    profilePhotoUrl: _profilePhotoToShow,
                    cacheNamespace: 'friend-profile:${_profileUser.uid}',
                    width: 86,
                    height: 86,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _profileUser.name,
                      textAlign: TextAlign.left,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (usernameLabel != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        usernameLabel,
                        textAlign: TextAlign.left,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: secondaryTextColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_profileUser.bio?.trim().isNotEmpty ?? false) ...[
            Text(
              _profileUser.bio!.trim(),
              textAlign: TextAlign.left,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w400,
                height: 1.45,
                color: textColor,
              ),
            ),
          ],
          const SizedBox(height: 9),
          if (_profileUser.instagramDisplayLabel != null)
            Align(
              alignment: Alignment.centerLeft,
              child: ProfileInstagramLink(user: _profileUser),
            ),
          if (_profileUser.instagramDisplayLabel != null)
            const SizedBox(height: 24),
          if (_isOwnProfile)
            ProfileFriendsLink(
              key: _friendsLinkKey,
              user: widget.viewer,
            )
          else if (_isFriendWithViewer)
            ProfileViewerFriendsLink(
              key: _viewerFriendsLinkKey,
              profileUser: _profileUser,
              viewer: widget.viewer,
              initialCount: _friendsCount,
            ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(child: _buildPrimaryActionButton(isDark)),
              const SizedBox(width: 10),
              Expanded(
                child: _profileHeaderButton(
                  label: 'Share',
                  onTap: _shareProfile,
                  isDark: isDark,
                ),
              ),
            ],
          ),
            ],
          ),
        ),
        ProfilePublicListingsSection(
          key: _publicListingsKey,
          user: _profileUser,
          viewerUser: widget.viewer,
          isOtherUserProfile: !_isOwnProfile,
          canViewHostListings: _isOwnProfile || _isFriendWithViewer,
        ),
      ],
    );
  }

  Widget _buildPrimaryActionButton(bool isDark) {
    if (_isOwnProfile) {
      return _profileHeaderButton(
        label: 'Edit Profile',
        onTap: _openEditProfile,
        isDark: isDark,
      );
    }

    if (_isFriendWithViewer) {
      return _profileHeaderButton(
        label: 'Friends',
        onTap: null,
        isDark: isDark,
        variant: _ProfileHeaderButtonVariant.muted,
      );
    }

    if (_hasOutgoingRequest) {
      return _profileHeaderButton(
        label: 'Requested',
        onTap: _friendActionInFlight ? null : _confirmCancelOutgoingRequest,
        isDark: isDark,
        variant: _ProfileHeaderButtonVariant.requested,
      );
    }

    return _profileHeaderButton(
      label: 'Add friend',
      onTap: _friendActionInFlight ? null : _sendFriendRequest,
      isDark: isDark,
      variant: _ProfileHeaderButtonVariant.primary,
    );
  }

  Widget _profileHeaderButton({
    required String label,
    required VoidCallback? onTap,
    required bool isDark,
    _ProfileHeaderButtonVariant variant = _ProfileHeaderButtonVariant.neutral,
  }) {
    final (bg, fg) = switch (variant) {
      _ProfileHeaderButtonVariant.primary => (innGreen, Colors.white),
      _ProfileHeaderButtonVariant.requested => (
          isDark ? const Color(0xFF48484A) : const Color(0xFF5C5C5E),
          Colors.white,
        ),
      _ProfileHeaderButtonVariant.muted => (
          Theme.of(context).cardColor,
          isDark ? Colors.grey.shade400 : Colors.grey.shade600,
        ),
      _ProfileHeaderButtonVariant.neutral => (
          Theme.of(context).cardColor,
          isDark ? Colors.white : const Color(0xFF1C1C1E),
        ),
    };

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 42,
          width: double.infinity,
          child: Center(
            child: _friendActionInFlight &&
                    (label == 'Add friend' || label == 'Requested')
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: fg,
                    ),
                  )
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

enum _ProfileHeaderButtonVariant { neutral, primary, requested, muted }

class _ProfileHeaderSkeleton extends StatelessWidget {
  final Color secondaryTextColor;

  const _ProfileHeaderSkeleton({required this.secondaryTextColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InnShimmer(
                child: InnSkeletonBox(
                  width: 86,
                  height: 86,
                  borderRadius: BorderRadius.circular(43),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InnShimmer(
                      child: InnSkeletonBox(width: 140, height: 22),
                    ),
                    const SizedBox(height: 8),
                    InnShimmer(
                      child: InnSkeletonBox(width: 90, height: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          InnShimmer(
            child: InnSkeletonBox(width: double.infinity, height: 14),
          ),
          const SizedBox(height: 9),
          InnShimmer(
            child: InnSkeletonBox(width: 120, height: 16),
          ),
          const SizedBox(height: 24),
          InnShimmer(
            child: InnSkeletonBox(width: 72, height: 14),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: InnShimmer(
                  child: InnSkeletonBox(
                    width: double.infinity,
                    height: 42,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: InnShimmer(
                  child: InnSkeletonBox(
                    width: double.infinity,
                    height: 42,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
