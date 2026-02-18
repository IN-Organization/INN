import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({Key? key}) : super(key: key);

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  int? _expandedIndex;

  static const List<Map<String, String>> _faqs = [
    {
      'q': 'How do I join a plan?',
      'a':
          'Open a plan from Explore or your feed, then tap "Join plan". You\'ll get a confirmation and reminders before the plan starts.',
    },
    {
      'q': 'How do I host my own plan?',
      'a':
          'From the Plans tab, tap the "+" button and follow the steps to set date, time, activities, and visibility. You can make it public or invite-only.',
    },
    {
      'q': 'Can I cancel after joining?',
      'a':
          'Yes. Open the plan and tap "Leave plan". If the host set a cancellation policy, it may apply. Check the plan details for their rules.',
    },
    {
      'q': 'How do I contact a host or attendee?',
      'a':
          'Open the plan and use the chat or message button on their profile. Messages are only visible to you and the other person.',
    },
    {
      'q': 'How do I report a problem?',
      'a':
          'Use "Report" on the plan or profile in question, or email support@inn.app with details. We typically respond within 24 hours.',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final cardBg = Theme.of(context).cardColor;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return ProfileScaffold(
      title: 'Help Center',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Find answers to common questions or get in touch with our team.',
            style: TextStyle(fontSize: 14, color: secondaryColor, height: 1.45),
          ),
          const SizedBox(height: 24),
          Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _faqs.length,
              separatorBuilder: (_, __) => Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Divider(
                  height: 1,
                  color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
                ),
              ),
              itemBuilder: (context, i) {
                final isExpanded = _expandedIndex == i;
                return InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _expandedIndex = isExpanded ? null : i);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _faqs[i]['q']!,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                            ),
                            Icon(
                              isExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 22,
                              color: secondaryColor,
                            ),
                          ],
                        ),
                        if (isExpanded) ...[
                          const SizedBox(height: 8),
                          Text(
                            _faqs[i]['a']!,
                            style: TextStyle(
                              fontSize: 14,
                              color: secondaryColor,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Still need help?',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _ContactRow(
                  icon: Icons.mail_outline_rounded,
                  label: 'Email support',
                  value: 'support@inn.app',
                  onTap: () => HapticFeedback.lightImpact(),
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

class _ContactRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final Color textColor;
  final Color secondaryColor;

  const _ContactRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    required this.textColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: innGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: innGreen),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                    Text(
                      value,
                      style: TextStyle(fontSize: 13, color: secondaryColor),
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
}
