import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/coming_soon_plans_screen.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';

class UserPlansScreen extends StatefulWidget {
  final AppUser user;

  const UserPlansScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<UserPlansScreen> createState() => _UserPlansScreenState();
}

class _UserPlansScreenState extends State<UserPlansScreen> {
  final PlanService _planService = PlanService();
  final List<Map<String, dynamic>> _createdPlans = [];
  int _refreshKey = 0;

  void _openCreatePlan() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const ComingSoonPlansScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 35),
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
                          Icon(Icons.add_rounded,
                              size: 18, color: Colors.white),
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
              child: RefreshIndicator(
                onRefresh: () async {
                  setState(() => _refreshKey++);
                },
                child: StreamBuilder<List<HostedPlan>>(
                  key: ValueKey(_refreshKey),
                  stream: _planService.streamHostedPlansForUser(widget.user.uid),
                  builder: (context, snap) {
                    final isLoading =
                        snap.connectionState == ConnectionState.waiting &&
                            !snap.hasData;
                    if (isLoading) {
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.4,
                            child: Center(
                              child: SizedBox(
                                width: 32,
                                height: 32,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: innGreen,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    if (snap.hasError) {
                      debugPrint('[MyPlans] stream error: ${snap.error}');
                      return ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.4,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 32),
                                child: Text(
                                  'Couldn\'t load plans.',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: secondaryColor,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    }
                    final hosted = snap.data ?? [];
                    final hasAny = hosted.isNotEmpty || _createdPlans.isNotEmpty;
                    if (!hasAny) {
                      return SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            minHeight: MediaQuery.of(context).size.height - 200,
                          ),
                          child: _buildEmptyState(isDark, textColor, secondaryColor),
                        ),
                      );
                    }
                    return _buildPlansList(
                      isDark,
                      textColor,
                      secondaryColor,
                      hostedPlans: hosted,
                      createdPlans: _createdPlans,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, Color textColor, Color secondaryColor) {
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
    bool isDark,
    Color textColor,
    Color secondaryColor, {
    required List<HostedPlan> hostedPlans,
    required List<Map<String, dynamic>> createdPlans,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      children: [
        ...hostedPlans.map((plan) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: _HostedPlanTile(
              hostedPlan: plan,
              user: widget.user,
              isDark: isDark,
              textColor: textColor,
              secondaryColor: secondaryColor,
            ),
          );
        }),
        ...createdPlans.map((plan) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _PlanListItem(
                plan: plan,
                isDark: isDark,
                textColor: textColor,
                secondaryColor: secondaryColor,
              ),
            )),
      ],
    );
  }
}

class _HostedPlanTile extends StatelessWidget {
  final HostedPlan hostedPlan;
  final AppUser user;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const _HostedPlanTile({
    required this.hostedPlan,
    required this.user,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
  });

  @override
  Widget build(BuildContext context) {
    final t = hostedPlan.template;
    final hasImage = t.imageUrl.isNotEmpty;
    final statusColor = _statusColor(hostedPlan.status);
    final statusLabel = _statusLabel(hostedPlan.status);

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => HostedPlanDetailScreen(
                user: user,
                hostedPlanId: hostedPlan.id,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cover image
            if (hasImage)
              Stack(
                children: [
                  SizedBox(
                    height: 140,
                    width: double.infinity,
                    child: Image.network(
                      t.imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: isDark
                            ? const Color(0xFF1E1E1E)
                            : Colors.grey.shade100,
                        child: Icon(Icons.image_outlined,
                            size: 36, color: Colors.grey.shade400),
                      ),
                    ),
                  ),
                  // Gradient overlay
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withOpacity(0.45),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Status badge on top-right
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.92),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        statusLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              // No image fallback — colored banner
              Container(
                height: 64,
                color: innGreen.withOpacity(0.08),
                child: Row(
                  children: [
                    const SizedBox(width: 16),
                    Icon(Icons.event_rounded,
                        size: 28, color: innGreen.withOpacity(0.7)),
                    const Spacer(),
                    Container(
                      margin: const EdgeInsets.only(right: 12),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        statusLabel,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            // Content
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.list_alt_rounded,
                          size: 14, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        '${t.activities.length} activit${t.activities.length == 1 ? 'y' : 'ies'}',
                        style:
                            TextStyle(fontSize: 12, color: secondaryColor),
                      ),
                      if (hostedPlan.maxParticipants != null) ...[
                        const SizedBox(width: 14),
                        Icon(Icons.people_outline_rounded,
                            size: 14, color: secondaryColor),
                        const SizedBox(width: 4),
                        Text(
                          'Up to ${hostedPlan.maxParticipants}',
                          style: TextStyle(
                              fontSize: 12, color: secondaryColor),
                        ),
                      ],
                      if (hostedPlan.scheduledDate != null) ...[
                        const SizedBox(width: 14),
                        Icon(Icons.calendar_today_rounded,
                            size: 13, color: secondaryColor),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(hostedPlan.scheduledDate!),
                          style: TextStyle(
                              fontSize: 12, color: secondaryColor),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return innGreen;
      case 'cancelled':
        return Colors.red.shade600;
      case 'completed':
        return Colors.blue.shade600;
      default:
        return Colors.grey.shade500;
    }
  }

  String _statusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'published':
        return 'Active';
      case 'cancelled':
        return 'Cancelled';
      case 'completed':
        return 'Completed';
      default:
        return status;
    }
  }

  String _formatDate(String raw) {
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]}';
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
              Icon(Icons.location_on_outlined, size: 15, color: secondaryColor),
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
