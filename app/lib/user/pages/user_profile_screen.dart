import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/edit_profile_screen.dart';
import 'package:app/user/pages/profile/settings_screen.dart';
import 'package:app/user/widgets/profile_public_listings_section.dart';
import 'package:app/user/widgets/profile_friends_link.dart';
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

  AppUser? _userOverride;

  AppUser get _displayUser => _userOverride ?? widget.user;

  final GlobalKey<ProfilePublicListingsSectionState> _publicListingsKey =
      GlobalKey<ProfilePublicListingsSectionState>();
  final GlobalKey<ProfileFriendsLinkState> _friendsLinkKey =
      GlobalKey<ProfileFriendsLinkState>();

  @override
  void initState() {
    super.initState();
  }

  Future<void> _refreshAll() async {
    FriendService.invalidateFriendsListCache();
    if (mounted) {
      await Future.wait([
        _friendsLinkKey.currentState?.reload(forceRefresh: true) ??
            Future<void>.value(),
        _publicListingsKey.currentState?.reload() ?? Future<void>.value(),
      ]);
    }
  }

  @override
  void didUpdateWidget(covariant UserProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid) {
      _userOverride = null;
    }
  }

  String? get _profileUsernameLabel {
    final handle = _displayUser.username.trim();
    if (handle.isEmpty) return null;
    return handle.startsWith('@') ? handle : '@$handle';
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
      _applyProfileUpdate(updated);
    }
  }

  void _applyProfileUpdate(AppUser updated) {
    setState(() => _userOverride = updated);
    final p = updated.profilePhotoUrl?.trim();
    if (p != null && p.isNotEmpty) {
      widget.onProfilePhotoUrlChanged?.call(p);
    }
  }

  Future<void> _openEditProfile() async {
    HapticFeedback.lightImpact();
    final updated = await Navigator.of(context).push<AppUser?>(
      MaterialPageRoute(
        builder: (_) => EditProfileScreen(user: _displayUser),
      ),
    );
    if (updated != null && mounted) {
      _applyProfileUpdate(updated);
    }
  }

  void _shareProfile() {
    HapticFeedback.lightImpact();
    showProfileQrBottomSheet(
      context,
      _displayUser,
      viewer: _displayUser,
    );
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
                            showProfileQrBottomSheet(
      context,
      _displayUser,
      viewer: _displayUser,
    );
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

                // ── Profile header + activity tabs ──
                _buildProfileHeader(isDark, textColor, secondaryTextColor),

                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── Profile Header: photo + name + username + bio + instagram + actions ───
  Widget _buildProfileHeader(
      bool isDark, Color textColor, Color secondaryTextColor) {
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
                      cacheNamespace: 'profile:${_displayUser.uid}',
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
                      _displayUser.name,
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
          if (_displayUser.bio?.trim().isNotEmpty ?? false) ...[
            Text(
              _displayUser.bio!.trim(),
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
          if (_displayUser.instagramDisplayLabel != null)
            Align(
              alignment: Alignment.centerLeft,
              child: ProfileInstagramLink(user: _displayUser),
            ),
          if (_displayUser.instagramDisplayLabel != null)
            const SizedBox(height: 24),
          ProfileFriendsLink(
            key: _friendsLinkKey,
            user: _displayUser,
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _profileHeaderButton(
                label: 'Edit Profile',
                onTap: _openEditProfile,
                isDark: isDark,
              ),
              const SizedBox(width: 10),
              _profileHeaderButton(
                label: 'Share',
                onTap: _shareProfile,
                isDark: isDark,
              ),
            ],
          ),
            ],
          ),
        ),
        ProfilePublicListingsSection(
          key: _publicListingsKey,
          user: _displayUser,
        ),
      ],
    );
  }

  Widget _profileHeaderButton({
    required String label,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final bg = Theme.of(context).cardColor;
    final fg = isDark ? Colors.white : const Color(0xFF1C1C1E);

    return Expanded(
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: 42,
            child: Center(
              child: Text(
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
      ),
    );
  }
}
