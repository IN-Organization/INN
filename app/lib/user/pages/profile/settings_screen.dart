import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:app/app_colors.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/theme_provider.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';
import 'package:app/user/pages/profile/edit_profile_screen.dart';
import 'package:app/user/pages/profile/change_password_screen.dart';
import 'package:app/user/pages/profile/terms_privacy_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppUser user;
  static const String _appVersionLabel = 'v1.0.0';

  const SettingsScreen({super.key, required this.user});

  void _push(BuildContext context, Widget screen) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  // ─── Appearance Bottom Sheet ───
  void _showAppearanceSheet(BuildContext context) {
    final cardBg = Theme.of(context).cardColor;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            24, 24, 24, MediaQuery.of(ctx).padding.bottom + 24),
        child: Consumer<ThemeProvider>(
          builder: (context, tp, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Choose Theme',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    // Light
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (tp.isDarkMode) {
                            HapticFeedback.lightImpact();
                            tp.toggleTheme();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            color: !tp.isDarkMode
                                ? Colors.white
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.light_mode_rounded,
                                  size: 20,
                                  color: !tp.isDarkMode
                                      ? Colors.amber.shade600
                                      : Colors.grey.shade500),
                              const SizedBox(width: 8),
                              Text('Light',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: !tp.isDarkMode
                                          ? Colors.black
                                          : Colors.grey.shade500)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // Dark
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (!tp.isDarkMode) {
                            HapticFeedback.lightImpact();
                            tp.toggleTheme();
                          }
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeInOut,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            color: tp.isDarkMode
                                ? const Color(0xFF2A2A2A)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.dark_mode_rounded,
                                  size: 20,
                                  color: tp.isDarkMode
                                      ? Colors.deepPurple.shade200
                                      : Colors.grey.shade400),
                              const SizedBox(width: 8),
                              Text('Dark',
                                  style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: tp.isDarkMode
                                          ? Colors.white
                                          : Colors.grey.shade400)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Logout Confirmation Dialog (iOS-style) ───
  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.4),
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
                        color: onSurface.withValues(alpha: 0.65),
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

  // Front-end only feedback modal (not sent to backend).
  void _showFeedbackDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send your feedback'),
        content: TextField(
          controller: controller,
          minLines: 4,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: 'Tell us what you think about the app...',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Thanks! Feedback noted (front-end only).'),
                ),
              );
            },
            child: const Text('Send'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final defaultIconColor = isDark ? Colors.white : Colors.black;
    const logoutColor = Color(0xFFE53935);

    return ProfileScaffold(
      title: 'Settings',
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      disableScroll: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Settings Options ──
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
            chevronColor:
                isDark ? Colors.white.withValues(alpha: 0.45) : textColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/password.svg',
            label: 'Change Password',
            onTap: () => _push(context, const ChangePasswordScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor:
                isDark ? Colors.white.withValues(alpha: 0.45) : textColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/appearance.svg',
            label: 'App Appearance',
            onTap: () => _showAppearanceSheet(context),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor:
                isDark ? Colors.white.withValues(alpha: 0.45) : textColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/tearms & policy.svg',
            label: 'Terms & Privacy',
            onTap: () => _push(context, const TermsPrivacyScreen()),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor:
                isDark ? Colors.white.withValues(alpha: 0.45) : textColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/feedback.svg',
            label: 'Send your feedback',
            onTap: () => _showFeedbackDialog(context),
            textColor: textColor,
            iconColor: defaultIconColor,
            chevronColor:
                isDark ? Colors.white.withValues(alpha: 0.45) : textColor.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 28),
          _SettingsTile(
            iconAsset: 'assets/flame.svg',
            label: 'Public Activities',
            textColor: textColor,
            iconColor: defaultIconColor,
            isEnabled: false,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: innGreen,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Soon',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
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

          const Spacer(),
          Center(
            child: Text(
              _appVersionLabel,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isDark
                    ? Colors.white.withValues(alpha: 0.65)
                    : const Color(0xFF5F6064).withValues(alpha: 0.8),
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
  final String iconAsset;
  final String label;
  final VoidCallback? onTap;
  final Color textColor;
  final Color iconColor;
  final Widget? trailing;
  final bool isEnabled;
  final Color? chevronColor;

  const _SettingsTile({
    required this.iconAsset,
    required this.label,
    this.onTap,
    required this.textColor,
    required this.iconColor,
    this.trailing,
    this.isEnabled = true,
    this.chevronColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isEnabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
          child: Row(
            children: [
              SvgPicture.asset(
                iconAsset,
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
                        textColor.withValues(alpha: 0.4),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
