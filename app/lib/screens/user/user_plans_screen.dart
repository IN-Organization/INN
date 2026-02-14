import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/screens/user/create_plan_screen.dart';

class UserPlansScreen extends StatefulWidget {
  final AppUser user;

  const UserPlansScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserPlansScreen> createState() => _UserPlansScreenState();
}

class _UserPlansScreenState extends State<UserPlansScreen> {
  // Saved/created plans (would come from backend)
  final List<Map<String, dynamic>> _myPlans = [];

  void _openCreatePlan() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreatePlanScreen(
          onPlanCreated: (plan) {
            setState(() {
              _myPlans.insert(0, plan);
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    'My Plans',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _openCreatePlan,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: innGreen,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_rounded, size: 18, color: Colors.white),
                          SizedBox(width: 4),
                          Text(
                            'New Plan',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            // Content
            Expanded(
              child: _myPlans.isEmpty
                  ? _buildEmptyState(isDark, textColor, secondaryColor)
                  : _buildPlansList(isDark, textColor, secondaryColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
      bool isDark, Color textColor, Color secondaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.explore_rounded,
                size: 36,
                color: innGreen.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No plans yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tell us what you\'re in the mood for and we\'ll build the perfect plan for you.',
              style: TextStyle(
                fontSize: 14,
                color: secondaryColor,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: _openCreatePlan,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Create Your First Plan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlansList(
      bool isDark, Color textColor, Color secondaryColor) {
    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: _myPlans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (context, index) {
        final plan = _myPlans[index];
        return _PlanListItem(
          plan: plan,
          isDark: isDark,
          textColor: textColor,
          secondaryColor: secondaryColor,
        );
      },
    );
  }
}

class _PlanListItem extends StatelessWidget {
  final Map<String, dynamic> plan;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const _PlanListItem({
    required this.plan,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final tags = plan['tags'] as List<String>? ?? [];
    final activities = plan['activities'] as List? ?? [];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan['title'] as String? ?? 'My Plan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: innGreen.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  plan['date'] as String? ?? '',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: innGreen,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // Activity count + people
          Row(
            children: [
              Icon(Icons.list_rounded, size: 15, color: secondaryColor),
              const SizedBox(width: 4),
              Text(
                '${activities.length} activities',
                style: TextStyle(fontSize: 12, color: secondaryColor),
              ),
              const SizedBox(width: 14),
              Icon(Icons.people_outline_rounded,
                  size: 15, color: secondaryColor),
              const SizedBox(width: 4),
              Text(
                plan['groupSize'] as String? ?? '',
                style: TextStyle(fontSize: 12, color: secondaryColor),
              ),
              const SizedBox(width: 14),
              Icon(Icons.location_on_outlined,
                  size: 15, color: secondaryColor),
              const SizedBox(width: 4),
              Text(
                plan['location'] as String? ?? '',
                style: TextStyle(fontSize: 12, color: secondaryColor),
              ),
            ],
          ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: tags
                  .take(3)
                  .map((t) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: innGreen.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          t,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: innGreen,
                          ),
                        ),
                      ))
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
