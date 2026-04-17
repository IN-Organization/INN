import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/user/pages/host_flow_title_style.dart';
import 'package:app/user/pages/host_plan_public_flow_screen.dart';
import 'package:app/user/pages/host_plan_private_flow_screen.dart';

class HostPlanChoiceScreen extends StatelessWidget {
  final AppUser user;
  final PlanTemplate template;

  const HostPlanChoiceScreen({
    super.key,
    required this.user,
    required this.template,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 88,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Host plan',
          style: hostFlowStepTitleStyle(textColor),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Text(
                template.title,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: hostFlowTitleToSubtitleGap),
              Text(
                'How do you want to host it?',
                style: TextStyle(fontSize: 14, color: sub),
              ),
              const SizedBox(height: 28),

              _OptionCard(
                icon: Icons.public_rounded,
                title: 'Public',
                subtitle: 'Anyone can discover and request to join. You approve who\'s in.',
                isDark: isDark,
                textColor: textColor,
                sub: sub,
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HostPlanPublicFlowScreen(
                        user: user,
                        template: template,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 14),
              _OptionCard(
                icon: Icons.lock_outline_rounded,
                title: 'Private',
                subtitle: 'Just you, or invite specific friends. No one else can join.',
                isDark: isDark,
                textColor: textColor,
                sub: sub,
                onTap: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => HostPlanPrivateFlowScreen(
                        user: user,
                        template: template,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: innGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: innGreen, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 13, color: sub, height: 1.35),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: sub,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
