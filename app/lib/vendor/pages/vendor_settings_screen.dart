import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/vendor/pages/vendor_change_password_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart';

class VendorSettingsScreen extends StatelessWidget {
  final AppUser vendor;
  final VoidCallback onLogout;

  const VendorSettingsScreen({
    Key? key,
    required this.vendor,
    required this.onLogout,
  }) : super(key: key);

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(vendorText(context, 'Logout', 'تسجيل الخروج')),
        content: Text(vendorText(
            context, 'Are you sure you want to logout?', 'هل تريد تسجيل الخروج؟')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(vendorText(context, 'Cancel', 'إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              vendorText(context, 'Logout', 'تسجيل الخروج'),
              style: TextStyle(
                color: Colors.red.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      Navigator.pop(context); // Close settings screen
      onLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = vendor.phoneNumber.isNotEmpty
        ? vendor.phoneNumber
        : '+1 (555) 123-4567';
    final email = vendor.email.isNotEmpty ? vendor.email : 'info@cozycafe.com';
    final address =
        (vendor.businessAddress != null && vendor.businessAddress!.isNotEmpty)
        ? vendor.businessAddress!
        : '123 Main Street, Downtown';

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.arrow_back_rounded,
                        size: 22,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      vendorText(context, 'Settings', 'الإعدادات'),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Settings list
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Contact Information Section
                    Text(
                      vendorText(context, 'Contact Information', 'معلومات التواصل'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      children: [
                        _SettingsItem(
                          icon: Icons.phone_rounded,
                          title: vendorText(context, 'Phone', 'الهاتف'),
                          subtitle: phone,
                          onTap: () {},
                        ),
                        const Divider(height: 1),
                        _SettingsItem(
                          icon: Icons.email_rounded,
                          title: vendorText(context, 'Email', 'البريد الإلكتروني'),
                          subtitle: email,
                          onTap: () {},
                        ),
                        const Divider(height: 1),
                        _SettingsItem(
                          icon: Icons.location_on_rounded,
                          title: vendorText(context, 'Address', 'العنوان'),
                          subtitle: address,
                          onTap: () {},
                        ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    // Account Section
                    Text(
                      vendorText(context, 'Account', 'الحساب'),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _SettingsCard(
                      children: [
                        _SettingsItem(
                          icon: Icons.lock_outline,
                          title: vendorText(context, 'Change Password', 'تغيير كلمة المرور'),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                    const VendorChangePasswordScreen(),
                              ),
                            );
                          },
                          showChevron: true,
                        ),
                        const Divider(height: 1),
                        _SettingsItem(
                          icon: Icons.logout_rounded,
                          title: vendorText(context, 'Logout', 'تسجيل الخروج'),
                          onTap: () => _confirmLogout(context),
                          iconColor: Colors.red.shade700,
                          titleColor: Colors.red.shade700,
                        ),
                        const Divider(height: 1),
                        _LanguageSelector(
                          title:
                              vendorText(context, 'App Language', 'لغة التطبيق'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final List<Widget> children;

  const _SettingsCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool showChevron;
  final Color? iconColor;
  final Color? titleColor;

  const _SettingsItem({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
    this.showChevron = false,
    this.iconColor,
    this.titleColor,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleText = subtitle == null
        ? null
        : title == vendorText(context, 'Phone', 'الهاتف')
            ? subtitle
            : title == vendorText(context, 'Email', 'البريد الإلكتروني')
                ? subtitle
                : title == vendorText(context, 'Address', 'العنوان')
                    ? subtitle
                    : subtitle;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Icon(icon, color: iconColor ?? innGreen, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: titleColor ?? Colors.black87,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        subtitleText!,
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (showChevron)
                Icon(
                  Icons.chevron_right_rounded,
                  color: Colors.grey.shade400,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageSelector extends StatelessWidget {
  final String title;

  const _LanguageSelector({required this.title});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: VendorLanguageController.locale,
      builder: (context, locale, _) {
        final isArabic = locale.languageCode == 'ar';
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.language_rounded, color: innGreen, size: 24),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              ToggleButtons(
                isSelected: [!isArabic, isArabic],
                borderRadius: BorderRadius.circular(8),
                constraints: const BoxConstraints(minWidth: 42, minHeight: 30),
                onPressed: (index) => VendorLanguageController.setLanguageCode(
                  index == 1 ? 'ar' : 'en',
                ),
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('EN', style: TextStyle(fontSize: 12)),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('AR', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
