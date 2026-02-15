import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/theme_provider.dart';
import 'package:intl/intl.dart';

class UserProfileScreen extends StatefulWidget {
  final AppUser user;

  const UserProfileScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final AuthService _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryTextColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final cardBg = Theme.of(context).cardColor;
    final dividerColor =
        isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),

              // Top bar with title and settings icon
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  children: [
                    Text(
                      'Profile',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: textColor,
                      ),
                    ),
                    const Spacer(),
                    // Settings gear icon
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        // TODO: Navigate to settings
                      },
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.settings_rounded,
                          size: 22,
                          color: secondaryTextColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // ── Profile Header Card ──
              _buildProfileHeader(
                  isDark, textColor, secondaryTextColor, cardBg),

              const SizedBox(height: 20),

              // ── Stats Row ──
              _buildStatsRow(isDark, textColor, secondaryTextColor, cardBg),

              const SizedBox(height: 24),

              // ── Appearance Toggle (Dark / Light Mode) ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildAppearanceToggle(isDark, textColor, cardBg),
              ),

              const SizedBox(height: 24),

              // ── Account Section ──
              _buildSectionHeader('Account', textColor),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildMenuGroup(
                  isDark: isDark,
                  cardBg: cardBg,
                  textColor: textColor,
                  secondaryTextColor: secondaryTextColor,
                  dividerColor: dividerColor,
                  items: [
                    _MenuItem(
                      icon: Icons.person_rounded,
                      iconBgColor: innGreen.withOpacity(0.1),
                      iconColor: innGreen,
                      label: 'Edit Profile',
                      onTap: () {
                        // TODO: Navigate to edit profile
                      },
                    ),
                    _MenuItem(
                      icon: Icons.lock_rounded,
                      iconBgColor: Colors.orange.withOpacity(0.1),
                      iconColor: Colors.orange,
                      label: 'Change Password',
                      onTap: () {
                        // TODO: Navigate to change password
                      },
                    ),
                    _MenuItem(
                      icon: Icons.notifications_rounded,
                      iconBgColor: Colors.blue.withOpacity(0.1),
                      iconColor: Colors.blue,
                      label: 'Notifications',
                      trailing: _buildNotificationBadge(),
                      onTap: () {
                        // TODO: Navigate to notifications settings
                      },
                    ),
                    _MenuItem(
                      icon: Icons.favorite_rounded,
                      iconBgColor: Colors.red.withOpacity(0.1),
                      iconColor: Colors.red,
                      label: 'Saved Plans',
                      onTap: () {
                        // TODO: Navigate to saved plans
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Preferences Section ──
              _buildSectionHeader('Preferences', textColor),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildMenuGroup(
                  isDark: isDark,
                  cardBg: cardBg,
                  textColor: textColor,
                  secondaryTextColor: secondaryTextColor,
                  dividerColor: dividerColor,
                  items: [
                    _MenuItem(
                      icon: Icons.language_rounded,
                      iconBgColor: Colors.purple.withOpacity(0.1),
                      iconColor: Colors.purple,
                      label: 'Language',
                      trailingText: 'English',
                      onTap: () {
                        // TODO: Language selection
                      },
                    ),
                    _MenuItem(
                      icon: Icons.location_on_rounded,
                      iconBgColor: innGreen.withOpacity(0.1),
                      iconColor: innGreen,
                      label: 'Location',
                      trailingText: 'Auto',
                      onTap: () {
                        // TODO: Location settings
                      },
                    ),
                    _MenuItem(
                      icon: Icons.tune_rounded,
                      iconBgColor: Colors.teal.withOpacity(0.1),
                      iconColor: Colors.teal,
                      label: 'Plan Preferences',
                      onTap: () {
                        // TODO: Plan preference settings
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // ── Support Section ──
              _buildSectionHeader('Support', textColor),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildMenuGroup(
                  isDark: isDark,
                  cardBg: cardBg,
                  textColor: textColor,
                  secondaryTextColor: secondaryTextColor,
                  dividerColor: dividerColor,
                  items: [
                    _MenuItem(
                      icon: Icons.help_outline_rounded,
                      iconBgColor: Colors.amber.withOpacity(0.1),
                      iconColor: Colors.amber.shade700,
                      label: 'Help Center',
                      onTap: () {
                        // TODO: Navigate to help
                      },
                    ),
                    _MenuItem(
                      icon: Icons.description_rounded,
                      iconBgColor: Colors.grey.withOpacity(0.1),
                      iconColor: Colors.grey,
                      label: 'Terms & Privacy',
                      onTap: () {
                        // TODO: Navigate to terms
                      },
                    ),
                    _MenuItem(
                      icon: Icons.info_outline_rounded,
                      iconBgColor: Colors.blueGrey.withOpacity(0.1),
                      iconColor: Colors.blueGrey,
                      label: 'About INN',
                      onTap: () {
                        // TODO: Navigate to about
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              // ── Logout Button ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _buildLogoutButton(isDark, textColor),
              ),

              const SizedBox(height: 16),

              // Version info
              Center(
                child: Text(
                  'INN v1.0.0',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.grey.shade700 : Colors.grey.shade400,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Profile Header ───
  Widget _buildProfileHeader(
      bool isDark, Color textColor, Color secondaryTextColor, Color cardBg) {
    final memberSince = DateFormat('MMMM yyyy').format(widget.user.createdAt);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            // Profile Picture with edit button
            Stack(
              children: [
                // Avatar
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: innGreen,
                  ),
                  child: Center(
                    child: Text(
                      _getInitials(widget.user.name),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                // Camera edit button
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      // TODO: Pick profile image
                    },
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: cardBg,
                          width: 2.5,
                        ),
                      ),
                      child: Icon(
                        Icons.camera_alt_rounded,
                        size: 14,
                        color: innGreen,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Name with verified badge
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.user.name,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.user.isVerified) ...[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.verified_rounded,
                    color: innGreen,
                    size: 22,
                  ),
                ],
              ],
            ),

            const SizedBox(height: 4),

            // Username
            Text(
              '@${widget.user.username}',
              style: TextStyle(
                fontSize: 15,
                color: innGreen,
                fontWeight: FontWeight.w600,
              ),
            ),

            const SizedBox(height: 12),

            // Member since & email pills
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                _InfoPill(
                  icon: Icons.calendar_today_rounded,
                  text: 'Member since $memberSince',
                  isDark: isDark,
                ),
                _InfoPill(
                  icon: Icons.email_rounded,
                  text: widget.user.email,
                  isDark: isDark,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ─── Stats Row ───
  Widget _buildStatsRow(
      bool isDark, Color textColor, Color secondaryTextColor, Color cardBg) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            _StatItem(
              count: '3',
              label: 'Plans Joined',
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            _buildStatDivider(isDark),
            _StatItem(
              count: '7',
              label: 'Saved',
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
            _buildStatDivider(isDark),
            _StatItem(
              count: '2',
              label: 'Communities',
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatDivider(bool isDark) {
    return Container(
      width: 1,
      height: 36,
      color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
    );
  }

  // ─── Appearance Toggle ───
  Widget _buildAppearanceToggle(bool isDark, Color textColor, Color cardBg) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return Container(
          padding: const EdgeInsets.all(5),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              // Light mode option
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (themeProvider.isDarkMode) {
                      HapticFeedback.lightImpact();
                      themeProvider.toggleTheme();
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: !themeProvider.isDarkMode
                          ? Colors.white
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.light_mode_rounded,
                          size: 20,
                          color: !themeProvider.isDarkMode
                              ? Colors.amber.shade600
                              : Colors.grey.shade500,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Light',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: !themeProvider.isDarkMode
                                ? Colors.black
                                : Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Dark mode option
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (!themeProvider.isDarkMode) {
                      HapticFeedback.lightImpact();
                      themeProvider.toggleTheme();
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: themeProvider.isDarkMode
                          ? const Color(0xFF2A2A2A)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.dark_mode_rounded,
                          size: 20,
                          color: themeProvider.isDarkMode
                              ? Colors.deepPurple.shade200
                              : Colors.grey.shade400,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Dark',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: themeProvider.isDarkMode
                                ? Colors.white
                                : Colors.grey.shade400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─── Section Header ───
  Widget _buildSectionHeader(String title, Color textColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textColor,
        ),
      ),
    );
  }

  // ─── Menu Group ───
  Widget _buildMenuGroup({
    required bool isDark,
    required Color cardBg,
    required Color textColor,
    required Color secondaryTextColor,
    required Color dividerColor,
    required List<_MenuItem> items,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: List.generate(items.length, (index) {
          final item = items[index];
          final isLast = index == items.length - 1;

          return Column(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    item.onTap?.call();
                  },
                  borderRadius: BorderRadius.vertical(
                    top: index == 0
                        ? const Radius.circular(14)
                        : Radius.zero,
                    bottom: isLast
                        ? const Radius.circular(14)
                        : Radius.zero,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    child: Row(
                      children: [
                        // Icon container
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.iconBgColor,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            item.icon,
                            size: 20,
                            color: item.iconColor,
                          ),
                        ),
                        const SizedBox(width: 14),
                        // Label
                        Expanded(
                          child: Text(
                            item.label,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ),
                        // Trailing text or widget
                        if (item.trailingText != null)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Text(
                              item.trailingText!,
                              style: TextStyle(
                                fontSize: 14,
                                color: secondaryTextColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        if (item.trailing != null) item.trailing!,
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 22,
                          color: isDark
                              ? Colors.grey.shade600
                              : Colors.grey.shade400,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!isLast)
                Padding(
                  padding: const EdgeInsets.only(left: 70),
                  child: Divider(
                    height: 1,
                    color: dividerColor,
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }

  // ─── Notification Badge ───
  Widget _buildNotificationBadge() {
    return Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFFA0226),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Text(
        '3',
        style: TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  // ─── Logout Button ───
  Widget _buildLogoutButton(bool isDark, Color textColor) {
    return GestureDetector(
      onTap: () => _showLogoutSheet(),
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
            Icon(
              Icons.logout_rounded,
              size: 20,
              color: Colors.red.shade400,
            ),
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
    );
  }

  // ─── Logout Bottom Sheet ───
  void _showLogoutSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 32,
          bottom: MediaQuery.of(context).padding.bottom + 24,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(24),
            topRight: Radius.circular(24),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 24),
            // Warning icon
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.logout_rounded,
                color: Colors.red.shade400,
                size: 30,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Log Out?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Are you sure you want to log out of your account?',
              style: TextStyle(
                fontSize: 14,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            // Log out button
            GestureDetector(
              onTap: () {
                Navigator.of(context).pop();
                _authService.signOut();
              },
              child: Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  color: Colors.red,
                  borderRadius: BorderRadius.circular(29),
                ),
                child: const Center(
                  child: Text(
                    'Yes, Log Out',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Cancel button
            GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: double.infinity,
                height: 54,
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(29),
                ),
                child: Center(
                  child: Text(
                    'Cancel',
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyLarge?.color,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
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

  // ─── Helpers ───
  String _getInitials(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return parts[0][0].toUpperCase();
  }
}

// ─── Supporting Widgets ───

class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isDark;

  const _InfoPill({
    required this.icon,
    required this.text,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withOpacity(0.06)
            : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 14,
            color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String count;
  final String label;
  final Color textColor;
  final Color secondaryTextColor;

  const _StatItem({
    required this.count,
    required this.label,
    required this.textColor,
    required this.secondaryTextColor,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            count,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: secondaryTextColor,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  final IconData icon;
  final Color iconBgColor;
  final Color iconColor;
  final String label;
  final String? trailingText;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _MenuItem({
    required this.icon,
    required this.iconBgColor,
    required this.iconColor,
    required this.label,
    this.trailingText,
    this.trailing,
    this.onTap,
  });
}
