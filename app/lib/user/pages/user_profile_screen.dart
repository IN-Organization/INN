import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/settings_screen.dart';
import 'package:app/user/pages/profile/friends_list_screen.dart';
import 'package:app/user/widgets/profile_public_listings_section.dart';
import 'package:app/user/widgets/profile_instagram_link.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/user/widgets/profile_qr_bottom_sheet.dart';

class UserProfileScreen extends StatefulWidget {
  final AppUser user;

  /// Notifies [UserHomeScreen] (bottom nav) when the profile photo URL changes;
  /// auth [StreamBuilder] does not re-emit after PATCH, so the shell must update locally.
  final ValueChanged<String>? onProfilePhotoUrlChanged;

  const UserProfileScreen({
    super.key,
    required this.user,
    this.onProfilePhotoUrlChanged,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  static const double _kSectionGap = 32;
  static const double _kTitleContentGap = 16;

  final FriendService _friendService = FriendService();

  AppUser? _userOverride;

  AppUser get _displayUser => _userOverride ?? widget.user;

  int _friendsCount = 0;
  bool _loadingFriends = true;
  final GlobalKey<ProfilePublicListingsSectionState> _publicListingsKey =
      GlobalKey<ProfilePublicListingsSectionState>();

  @override
  void initState() {
    super.initState();
    final cached = FriendService.cachedFriendIds;
    if (cached != null) {
      _friendsCount = cached.length;
      _loadingFriends = false;
    }
    _loadFriendsCount();
  }

  Future<void> _loadFriendsCount({bool forceRefresh = false}) async {
    final showSpinner = forceRefresh || FriendService.cachedFriendIds == null;
    if (showSpinner && mounted) {
      setState(() => _loadingFriends = true);
    }
    try {
      final count = await _friendService.getFriendsCount(
        forceRefresh: forceRefresh,
      );
      if (mounted) {
        setState(() {
          _friendsCount = count;
          _loadingFriends = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingFriends = false;
        });
      }
    }
  }

  Future<void> _openFriendsList() async {
    HapticFeedback.lightImpact();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FriendsListScreen(user: _displayUser),
      ),
    );
    if (mounted) await _loadFriendsCount(forceRefresh: true);
  }

  Future<void> _refreshAll() async {
    FriendService.invalidateFriendsListCache();
    await _loadFriendsCount(forceRefresh: true);
    if (mounted) {
      await _publicListingsKey.currentState?.reload();
    }
  }

  @override
  void didUpdateWidget(covariant UserProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid) {
      _userOverride = null;
    }
  }

  String _formatCount(int count) {
    if (count >= 1000) return '${(count / 1000).toStringAsFixed(1)}K';
    return count.toString();
  }

  /// Instagram-style handle in the profile app bar (username preferred).
  String get _profileTopBarTitle {
    final handle = _displayUser.username.trim();
    if (handle.isNotEmpty) return handle;
    return _displayUser.name.trim();
  }

  Future<void> _openSettings() async {
    HapticFeedback.lightImpact();
    final updated = await Navigator.of(context).push<AppUser?>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(user: _displayUser),
      ),
    );
    if (updated != null && mounted) {
      setState(() => _userOverride = updated);
      final p = updated.profilePhotoUrl?.trim();
      if (p != null && p.isNotEmpty) {
        widget.onProfilePhotoUrlChanged?.call(p);
      }
    }
  }

  String? get _profilePhotoToShow {
    final u = _displayUser.profilePhotoUrl?.trim();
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
      primary: false,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refreshAll,
          child: SingleChildScrollView(
            primary: false,
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),

                // ── Top bar: QR (placeholder) · username · menu ──
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: SizedBox(
                    height: 44,
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            showProfileQrBottomSheet(context, _displayUser);
                          },
                          icon: Icon(
                            Icons.qr_code_2_rounded,
                            size: 26,
                            color: textColor,
                          ),
                          tooltip: 'QR code',
                        ),
                        Expanded(
                          child: Text(
                            _profileTopBarTitle,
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
                        IconButton(
                          onPressed: _openSettings,
                          icon: Icon(
                            Icons.menu_rounded,
                            size: 26,
                            color: textColor,
                          ),
                          tooltip: 'Settings & Activity',
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: _kSectionGap),

                // ── Profile header (no card panel) ──
                _buildProfileHeader(isDark, textColor, secondaryTextColor),

                const SizedBox(height: _kSectionGap),

                ProfilePublicListingsSection(
                  key: _publicListingsKey,
                  user: _displayUser,
                  sectionGap: _kSectionGap,
                  titleContentGap: _kTitleContentGap,
                ),

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Profile Header ───
  Widget _buildProfileHeader(
      bool isDark, Color textColor, Color secondaryTextColor) {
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
                cacheNamespace: 'profile:${_displayUser.uid}',
                width: 104,
                height: 104,
              ),
            ),
          ),

          const SizedBox(height: 20),

          // ── Name / username / stats ──
          Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    _displayUser.name,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
              if (_displayUser.bio?.trim().isNotEmpty ?? false) ...[
                const SizedBox(height: 12),
                Text(
                  _displayUser.bio!.trim(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.4,
                    color: secondaryTextColor,
                  ),
                ),
              ],
              ProfileInstagramLink(user: _displayUser),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: _openFriendsList,
                behavior: HitTestBehavior.opaque,
                child: _loadingFriends
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: secondaryTextColor,
                        ),
                      )
                    : RichText(
                        text: TextSpan(
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                          children: [
                            TextSpan(text: _formatCount(_friendsCount)),
                            TextSpan(
                              text: ' friends',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color: secondaryTextColor,
                              ),
                            ),
                          ],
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
