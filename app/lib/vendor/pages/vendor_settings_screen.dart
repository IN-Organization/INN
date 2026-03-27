import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/vendor/pages/vendor_change_password_screen.dart';
import 'package:app/vendor/pages/vendor_profile_edit_screen.dart';
import 'package:app/vendor/pages/vendor_terms_privacy_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart';

class VendorSettingsScreen extends StatelessWidget {
  final AppUser vendor;
  final VoidCallback onLogout;
  final void Function(AppUser updatedVendor)? onVendorUpdated;
  static const String _appVersionLabel = 'v1.0.0';

  const VendorSettingsScreen({
    Key? key,
    required this.vendor,
    required this.onLogout,
    this.onVendorUpdated,
  }) : super(key: key);

  void _push(BuildContext context, Widget screen) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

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

  void _showFeedbackDialog(BuildContext context) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(vendorText(context, 'Send your feedback', 'ارسل ملاحظاتك')),
        content: TextField(
          controller: controller,
          minLines: 4,
          maxLines: 6,
          decoration: InputDecoration(
            hintText: vendorText(
              context,
              'Tell us what you think about the app...',
              'اكتب رأيك في التطبيق...',
            ),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(vendorText(context, 'Cancel', 'إلغاء')),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(vendorText(
                    context,
                    'Thanks! Feedback noted (front-end only).',
                    'شكرا! تم استلام ملاحظاتك (واجهة فقط).',
                  )),
                ),
              );
            },
            child: Text(vendorText(context, 'Send', 'إرسال')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: VendorLanguageController.locale,
      builder: (context, locale, _) {
        final isArabic = locale.languageCode == 'ar';
        final themed = Theme.of(context).copyWith(
          textTheme: isArabic
              ? Theme.of(context).textTheme.apply(fontFamily: 'Cairo')
              : Theme.of(context).textTheme,
          primaryTextTheme: isArabic
              ? Theme.of(context).primaryTextTheme.apply(fontFamily: 'Cairo')
              : Theme.of(context).primaryTextTheme,
        );
        final textColor = themed.textTheme.bodyLarge?.color ?? Colors.black;
        final iconColor =
            themed.brightness == Brightness.dark ? Colors.white : Colors.black;
        final chevron = textColor.withValues(alpha: 0.4);
        const logoutColor = Color(0xFFE53935);

        return Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Theme(
            data: themed,
            child: DefaultTextStyle.merge(
              style: TextStyle(fontFamily: isArabic ? 'Cairo' : null),
              child: Scaffold(
                backgroundColor: themed.scaffoldBackgroundColor,
                body: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(32, 35, 32, 8),
                        child: Row(
                          children: [
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.lightImpact();
                                Navigator.of(context).pop();
                              },
                              child: Icon(
                                Icons.chevron_left_rounded,
                                size: 32,
                                color: themed.brightness == Brightness.dark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade700,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                vendorText(context, 'Settings', 'الإعدادات'),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 30),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(horizontal: 32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                    _SettingsTile(
                      iconAsset: 'assets/edit profile.svg',
                      label: vendorText(context, 'Edit Profile', 'تعديل الملف الشخصي'),
                      textColor: textColor,
                      iconColor: iconColor,
                      chevronColor: chevron,
                      onTap: () => _push(
                        context,
                        VendorProfileEditScreen(
                          vendor: vendor,
                          onSaved: (updatedVendor) {
                            onVendorUpdated?.call(updatedVendor);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    _SettingsTile(
                      iconAsset: 'assets/password.svg',
                      label:
                          vendorText(context, 'Change Password', 'تغيير كلمة المرور'),
                      textColor: textColor,
                      iconColor: iconColor,
                      chevronColor: chevron,
                      onTap: () => _push(context, const VendorChangePasswordScreen()),
                    ),
                    const SizedBox(height: 28),
                    _SettingsTile(
                      iconAsset: 'assets/tearms & policy.svg',
                      label: vendorText(context, 'Terms & Privacy', 'الشروط والخصوصية'),
                      textColor: textColor,
                      iconColor: iconColor,
                      chevronColor: chevron,
                      onTap: () => _push(context, const VendorTermsPrivacyScreen()),
                    ),
                    const SizedBox(height: 28),
                    _SettingsTile(
                      iconAsset: 'assets/feedback.svg',
                      label: vendorText(context, 'Send your feedback', 'ارسل ملاحظاتك'),
                      textColor: textColor,
                      iconColor: iconColor,
                      chevronColor: chevron,
                      onTap: () => _showFeedbackDialog(context),
                    ),
                    const SizedBox(height: 28),
                    _LanguageSelector(
                      title: vendorText(context, 'App Language', 'لغة التطبيق'),
                      textColor: textColor,
                      iconColor: iconColor,
                      iconAsset: 'assets/language.svg',
                    ),
                    const SizedBox(height: 28),
                    _SettingsTile(
                      iconAsset: 'assets/logout.svg',
                      label: vendorText(context, 'Logout', 'تسجيل الخروج'),
                      textColor: logoutColor,
                      iconColor: logoutColor,
                      chevronColor: logoutColor.withValues(alpha: 0.5),
                      showChevron: false,
                      onTap: () => _confirmLogout(context),
                    ),
                    const SizedBox(height: 8),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Center(
                          child: Text(
                            _appVersionLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: themed.brightness == Brightness.dark
                                  ? Colors.white.withValues(alpha: 0.65)
                                  : const Color(0xFF5F6064).withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final String iconAsset;
  final String label;
  final VoidCallback? onTap;
  final Color textColor;
  final Color iconColor;
  final Color chevronColor;
  final bool showChevron;

  const _SettingsTile({
    required this.iconAsset,
    required this.label,
    this.onTap,
    required this.textColor,
    required this.iconColor,
    required this.chevronColor,
    this.showChevron = true,
  });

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
              if (showChevron)
                Icon(
                  Icons.chevron_right_rounded,
                  color: chevronColor,
                  size: 22,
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
  final Color textColor;
  final Color iconColor;
  final String iconAsset;

  const _LanguageSelector({
    required this.title,
    required this.textColor,
    required this.iconColor,
    required this.iconAsset,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: VendorLanguageController.locale,
      builder: (context, locale, _) {
        final isArabic = locale.languageCode == 'ar';
        return Padding(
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
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              ToggleButtons(
                isSelected: [!isArabic, isArabic],
                borderRadius: BorderRadius.circular(8),
                constraints: const BoxConstraints(minWidth: 42, minHeight: 30),
                selectedColor: Colors.white,
                color: innGreen,
                fillColor: innGreen,
                borderColor: innGreen.withValues(alpha: 0.35),
                selectedBorderColor: innGreen,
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
