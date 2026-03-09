import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/theme_provider.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';
import 'package:app/user/pages/profile/edit_profile_screen.dart';
import 'package:app/user/pages/profile/change_password_screen.dart';
import 'package:app/user/pages/profile/my_friends_screen.dart';
import 'package:app/user/pages/profile/terms_privacy_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppUser user;

  const SettingsScreen({Key? key, required this.user}) : super(key: key);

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
      barrierColor: Colors.black.withOpacity(0.4),
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        backgroundColor: Colors.white,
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
                  const Text(
                    'Log Out',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Colors.black,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Are you sure you want to log out?',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.black.withOpacity(0.6),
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
              color: const Color(0xFFD1D1D6),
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
                    color: const Color(0xFFD1D1D6),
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    const cardBg = Colors.white;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final dividerColor =
        isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200;

    return ProfileScaffold(
      title: 'Settings',
      backgroundColor: const Color(0xFFF8F8F8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Account Section ──
          _sectionLabel('Account & Preferences', secondaryColor),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _SettingsTile(
                  icon: Icons.color_lens_outlined,
                  iconColor: Colors.blue,
                  label: 'App Appearance',
                  onTap: () => _showAppearanceSheet(context),
                  textColor: textColor,
                  dividerColor: dividerColor,
                  showDivider: true,
                ),
                _SettingsTile(
                  icon: Icons.person_rounded,
                  iconColor: innGreen,
                  label: 'Edit Profile',
                  onTap: () => _push(context, EditProfileScreen(user: user)),
                  textColor: textColor,
                  dividerColor: dividerColor,
                  showDivider: true,
                ),
                _SettingsTile(
                  icon: Icons.lock_rounded,
                  iconColor: Colors.orange,
                  label: 'Change Password',
                  onTap: () => _push(context, const ChangePasswordScreen()),
                  textColor: textColor,
                  dividerColor: dividerColor,
                  showDivider: false,
                ),
                _SettingsTile(
                  icon: Icons.lock_rounded,
                  iconColor: innGreen,
                  label: 'Change Password',
                  onTap: () => _push(context, const ChangePasswordScreen()),
                  textColor: textColor,
                  dividerColor: dividerColor,
                  showDivider: false,
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),

          // ── Support Section ──
          _sectionLabel('Support', secondaryColor),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: _SettingsTile(
              icon: Icons.description_rounded,
              iconColor: Colors.grey,
              label: 'Terms & Privacy',
              onTap: () => _push(context, const TermsPrivacyScreen()),
              textColor: textColor,
              dividerColor: dividerColor,
              showDivider: false,
            ),
          ),

          const SizedBox(height: 32),

          // ── Logout Button ──
          GestureDetector(
            onTap: () => _showLogoutDialog(context),
            child: Container(
              width: double.infinity,
              height: 52,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(isDark ? 0.1 : 0.05),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.logout_rounded,
                      size: 20, color: Colors.red.shade400),
                  const SizedBox(width: 10),
                  Text(
                    'Log Out',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.red.shade400,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _sectionLabel(String title, Color color) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    );
  }
}

// ─── Settings Tile ───

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;
  final Color textColor;
  final Color dividerColor;
  final bool showDivider;

  const _SettingsTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
    required this.textColor,
    required this.dividerColor,
    required this.showDivider,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: iconColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 20, color: iconColor),
                  ),
                  const SizedBox(width: 14),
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
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: textColor.withOpacity(0.4),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.only(left: 70),
            child: Divider(height: 1, color: dividerColor),
          ),
      ],
    );
  }
}
