import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/widgets/app_appearance_bottom_sheet.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';
import 'package:app/user/pages/profile/edit_profile_screen.dart';
import 'package:app/user/pages/profile/change_password_screen.dart';
import 'package:app/user/pages/profile/terms_privacy_screen.dart';
import 'package:app/user/pages/profile/join_requests_screen.dart';
import 'package:app/user/pages/profile/help_center_screen.dart';
import 'package:app/user/pages/profile/about_screen.dart';
import 'package:app/user/pages/user_favorite_plans_screen.dart';
import 'package:app/widgets/inn_feedback_dialog.dart';

class SettingsScreen extends StatelessWidget {
  final AppUser user;
  static const String _appVersionLabel = 'v1.0.0';

  const SettingsScreen({super.key, required this.user});

  void _push(BuildContext context, Widget screen) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  // ─── Logout Confirmation Dialog (iOS-style) ───
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final onSurface = cs.onSurface;
        final divider = cs.outlineVariant;
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: cs.surface,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Title and message section
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  children: [
                    Text(
                      'Log Out',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: onSurface,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Are you sure you want to log out?',
                      style: TextStyle(
                        fontSize: 13,
                        color: onSurface.withOpacity(0.65),
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              // Horizontal divider
              Container(
                height: 0.5,
                color: divider,
              ),
            // Buttons row
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  // Cancel button
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFF007AFF),
                        backgroundColor: Colors.transparent,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(
                            bottomLeft: Radius.circular(14),
                          ),
                        ),
                        padding: EdgeInsets.zero,
                        splashFactory: NoSplash.splashFactory,
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  // Vertical divider
                  Container(
                    width: 0.5,
                    height: 44,
                    color: divider,
                  ),
                  // Log Out button
                  Expanded(
                    child: TextButton(
                      onPressed: () async {
                        Navigator.of(ctx).pop(); // Close dialog
                        // Pop all nested navigation back to root
                        Navigator.of(context, rootNavigator: true)
                            .popUntil((route) => route.isFirst);
                        // Sign out - this will trigger AuthWrapper to show login
                        await AuthService().signOut();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFF3B30),
                        backgroundColor: Colors.transparent,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.only(
                            bottomRight: Radius.circular(14),
                          ),
                        ),
                        padding: EdgeInsets.zero,
                        splashFactory: NoSplash.splashFactory,
                      ),
                      child: const Text(
                        'Log Out',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        );
      },
    );
  }

  void _showFeedbackDialog(BuildContext context) {
    showInnFeedbackDialog(context, source: 'user_settings');
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final defaultIconColor = isDark ? Colors.white : Colors.black;
    const logoutColor = Color(0xFFE53935);

    return ProfileScaffold(
      title: 'Settings & Activity',
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      disableScroll: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 18),
          _SettingsTile(
            iconAsset: 'assets/edit profile.svg',
            label: 'Edit Profile',
            onTap: () async {
              HapticFeedback.lightImpact();
              final updated = await Navigator.of(context).push<AppUser?>(
                MaterialPageRoute(
                  builder: (_) => EditProfileScreen(user: user),
                ),
              );
              if (!context.mounted) return;
              if (updated != null) {
                Navigator.of(context).pop(updated);
              }
            },
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/password.svg',
            label: 'Change Password',
            onTap: () => _push(context, const ChangePasswordScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/appearance.svg',
            label: 'App Appearance',
            onTap: () => showAppAppearanceBottomSheet(context),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/tearms & policy.svg',
            label: 'Terms & Privacy',
            onTap: () => _push(context, const TermsPrivacyScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/favorites.svg',
            label: 'Favorites',
            onTap: () => _push(context, UserFavoritePlansScreen(user: user)),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/notification.svg',
            label: 'Sent join requests',
            onTap: () => _push(context, const JoinRequestsScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            materialIcon: Icons.help_outline_rounded,
            label: 'Help Center',
            onTap: () => _push(context, const HelpCenterScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            materialIcon: Icons.info_outline_rounded,
            label: 'About IN',
            onTap: () => _push(context, const AboutScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/feedback.svg',
            label: 'Send your feedback',
            onTap: () => _showFeedbackDialog(context),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor: isDark
                ? Colors.white.withOpacity(0.45)
                : textColor.withOpacity(0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/logout.svg',
            label: 'Log Out',
            onTap: () => _showLogoutDialog(context),
            textColor: logoutColor,
            iconColor: logoutColor,
            trailing: const SizedBox.shrink(),
          ),
          const SizedBox(height: 40),
          Center(
            child: Text(
              _appVersionLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? Colors.white.withOpacity(0.65)
                    : const Color(0xFF5F6064).withOpacity(0.8),
              ),
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

// ─── Settings Tile ───

class _SettingsTile extends StatelessWidget {
  final String? iconAsset;
  final IconData? materialIcon;
  final String label;
  final VoidCallback? onTap;
  final Color textColor;
  final Color iconColor;
  final Widget? trailing;
  final Color? chevronColor;

  const _SettingsTile({
    this.iconAsset,
    this.materialIcon,
    required this.label,
    this.onTap,
    required this.textColor,
    required this.iconColor,
    this.trailing,
    this.chevronColor,
  }) : assert(iconAsset != null || materialIcon != null);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
          child: Row(
            children: [
              if (materialIcon != null)
                Icon(materialIcon, size: 22, color: iconColor)
              else
                SvgPicture.asset(
                  iconAsset!,
                  width: 20,
                  height: 20,
                  colorFilter: ColorFilter.mode(iconColor, BlendMode.srcIn),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: chevronColor ??
                        textColor.withOpacity(0.4),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
