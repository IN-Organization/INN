import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

class TermsPrivacyScreen extends StatefulWidget {
  const TermsPrivacyScreen({Key? key}) : super(key: key);

  @override
  State<TermsPrivacyScreen> createState() => _TermsPrivacyScreenState();
}

class _TermsPrivacyScreenState extends State<TermsPrivacyScreen> {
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
    if (_selectedIndex != index) {
      HapticFeedback.selectionClick();
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOutCubic,
      );
      setState(() => _selectedIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final cardBg = Theme.of(context).cardColor;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return ProfileScaffold(
      title: 'Terms & Privacy',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Custom segmented control
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _SegmentedButton(
                    label: 'Terms of Use',
                    isSelected: _selectedIndex == 0,
                    onTap: () => _onTabTapped(0),
                    textColor: textColor,
                    secondaryColor: secondaryColor,
                    isDark: isDark,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _SegmentedButton(
                    label: 'Privacy Policy',
                    isSelected: _selectedIndex == 1,
                    onTap: () => _onTabTapped(1),
                    textColor: textColor,
                    secondaryColor: secondaryColor,
                    isDark: isDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Content area with smooth PageView transition (no swipe)
          SizedBox(
            height: 400,
            child: PageView(
              controller: _pageController,
              physics: const NeverScrollableScrollPhysics(), // Disable swipe
              onPageChanged: (index) {
                setState(() => _selectedIndex = index);
              },
              children: [
                _LegalBody(
                  key: const ValueKey('terms'),
                  title: 'Terms of Use',
                  paragraphs: _termsParagraphs,
                  textColor: textColor,
                  secondaryColor: secondaryColor,
                ),
                _LegalBody(
                  key: const ValueKey('privacy'),
                  title: 'Privacy Policy',
                  paragraphs: _privacyParagraphs,
                  textColor: textColor,
                  secondaryColor: secondaryColor,
                ),
              ],
            ),
          ),
        ],
      ),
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
                    color: Colors.black.withOpacity(0.05),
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
              letterSpacing: isSelected ? 0.2 : 0,
            ),
          ),
        ),
      ),
    );
  }
}

const List<String> _termsParagraphs = [
  'By using INN you agree to these terms. INN is a platform for discovering and joining social plans (events and activities) and for hosting your own.',
  'You must be at least 18 years old to use INN. You are responsible for your account and for any plans you create. Do not post false or misleading information, harass others, or use the service for illegal purposes.',
  'Plans you join or host are between you and other participants. INN is not responsible for the conduct of users or what happens at third-party venues. You attend and host at your own risk.',
  'We may change these terms from time to time. Continued use of INN after changes means you accept the updated terms. For questions, contact support@inn.app.',
];

const List<String> _privacyParagraphs = [
  'INN collects information you provide (profile, plans, messages) and usage data (device, app interactions) to run the service, personalize your experience, and improve the product.',
  'We use your data to show you relevant plans, notify you about reminders and messages, and to enforce our terms and policies. We do not sell your personal data to third parties for advertising.',
  'You can update or delete your account and data from profile settings. Some data may be retained where required by law or for legitimate business purposes (e.g. fraud prevention).',
  'We use industry-standard security and may share data with service providers that help us operate INN. By using INN you consent to this policy. For details or requests, contact privacy@inn.app.',
];

class _LegalBody extends StatelessWidget {
  final String title;
  final List<String> paragraphs;
  final Color textColor;
  final Color secondaryColor;

  const _LegalBody({
    Key? key,
    required this.title,
    required this.paragraphs,
    required this.textColor,
    required this.secondaryColor,
  }) : super(key: key);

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
