import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/vendor/vendor_language_controller.dart';

class VendorTermsPrivacyScreen extends StatefulWidget {
  const VendorTermsPrivacyScreen({Key? key}) : super(key: key);

  @override
  State<VendorTermsPrivacyScreen> createState() => _VendorTermsPrivacyScreenState();
}

class _VendorTermsPrivacyScreenState extends State<VendorTermsPrivacyScreen> {
  int _selectedIndex = 0;
  late PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    if (_selectedIndex == index) return;
    HapticFeedback.selectionClick();
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
    );
    setState(() => _selectedIndex = index);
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
        final secondaryColor = themed.brightness == Brightness.dark
            ? Colors.grey.shade400
            : Colors.grey.shade600;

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
                                vendorText(
                                    context, 'Terms & Privacy', 'الشروط والخصوصية'),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: themed.cardColor,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _SegmentedButton(
                                        label: vendorText(context, 'Terms of Use', 'شروط الاستخدام'),
                                        isSelected: _selectedIndex == 0,
                                        onTap: () => _onTabTapped(0),
                                        textColor: textColor,
                                        secondaryColor: secondaryColor,
                                        isDark: themed.brightness == Brightness.dark,
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: _SegmentedButton(
                                        label: vendorText(context, 'Privacy Policy', 'سياسة الخصوصية'),
                                        isSelected: _selectedIndex == 1,
                                        onTap: () => _onTabTapped(1),
                                        textColor: textColor,
                                        secondaryColor: secondaryColor,
                                        isDark: themed.brightness == Brightness.dark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 24),
                              SizedBox(
                                height: 430,
                                child: PageView(
                                  controller: _pageController,
                                  physics: const NeverScrollableScrollPhysics(),
                                  onPageChanged: (index) {
                                    setState(() => _selectedIndex = index);
                                  },
                                  children: [
                                    _LegalBody(
                                      title: vendorText(context, 'Terms of Use', 'شروط الاستخدام'),
                                      paragraphs: isArabic
                                          ? _termsParagraphsAr
                                          : _termsParagraphsEn,
                                      textColor: textColor,
                                      secondaryColor: secondaryColor,
                                    ),
                                    _LegalBody(
                                      title: vendorText(context, 'Privacy Policy', 'سياسة الخصوصية'),
                                      paragraphs: isArabic
                                          ? _privacyParagraphsAr
                                          : _privacyParagraphsEn,
                                      textColor: textColor,
                                      secondaryColor: secondaryColor,
                                    ),
                                  ],
                                ),
                              ),
                            ],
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

class _SegmentedButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color textColor;
  final Color secondaryColor;
  final bool isDark;

  const _SegmentedButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.textColor,
    required this.secondaryColor,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF2A2A2A) : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected && !isDark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? textColor : secondaryColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalBody extends StatelessWidget {
  final String title;
  final List<String> paragraphs;
  final Color textColor;
  final Color secondaryColor;

  const _LegalBody({
    required this.title,
    required this.paragraphs,
    required this.textColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 16),
          ...paragraphs.map(
            (p) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text(
                p,
                style: TextStyle(
                  fontSize: 14,
                  color: secondaryColor,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const List<String> _termsParagraphsEn = [
  'By using IN Vendor you agree to these terms. IN Vendor helps partners manage offerings, schedules, and reservations.',
  'You are responsible for the accuracy of your profile, prices, and reservation settings. Do not post misleading information.',
  'You are responsible for operating your venue safely and honoring valid bookings. IN is not responsible for third-party incidents.',
  'We may update these terms from time to time. Continued use means you accept the latest version.',
];

const List<String> _privacyParagraphsEn = [
  'IN Vendor collects profile and operational data you provide (business details, offerings, hours) to run partner features.',
  'We use this data to process reservations, improve service quality, and provide account support.',
  'We do not sell your personal data. Data may be shared with service providers needed to operate the platform.',
  'For privacy requests, contact support through official IN channels.',
];

const List<String> _termsParagraphsAr = [
  'باستخدام تطبيق الشركاء IN فأنت توافق على هذه الشروط. يساعد التطبيق الشركاء على إدارة العروض والجداول والحجوزات.',
  'أنت مسؤول عن دقة بيانات ملفك التجاري والأسعار وإعدادات الحجز. يمنع نشر معلومات مضللة.',
  'أنت مسؤول عن إدارة المكان بشكل آمن والالتزام بالحجوزات الصحيحة. لا تتحمل IN مسؤولية الحوادث لدى الجهات الخارجية.',
  'قد نقوم بتحديث هذه الشروط من وقت لآخر. استمرارك في الاستخدام يعني موافقتك على أحدث نسخة.',
];

const List<String> _privacyParagraphsAr = [
  'يجمع تطبيق الشركاء IN البيانات التي تقدمها مثل بيانات النشاط والعروض وساعات العمل لتشغيل ميزات الشركاء.',
  'نستخدم هذه البيانات لمعالجة الحجوزات وتحسين جودة الخدمة وتقديم دعم الحساب.',
  'لا نقوم ببيع بياناتك الشخصية، وقد تتم مشاركة البيانات مع مزودي خدمة ضروريين لتشغيل المنصة.',
  'لطلبات الخصوصية يمكنك التواصل عبر قنوات الدعم الرسمية الخاصة بـ IN.',
];

