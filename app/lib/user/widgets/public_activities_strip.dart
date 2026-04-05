import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/widgets/plan_feed_card.dart';

/// Builds after first frame so home banners / IN plans decode and paint first.
class DeferredPublicActivitiesMockStrip extends StatefulWidget {
  final AppUser user;

  const DeferredPublicActivitiesMockStrip({super.key, required this.user});

  @override
  State<DeferredPublicActivitiesMockStrip> createState() =>
      _DeferredPublicActivitiesMockStripState();
}

class _DeferredPublicActivitiesMockStripState
    extends State<DeferredPublicActivitiesMockStrip> {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    return PublicActivitiesMockStrip(user: widget.user);
  }
}

/// Mock "Public activities" horizontal carousel (non-tapping cards).
/// Uses placeholders only (no external image URLs) to avoid bandwidth and decode contention.
class PublicActivitiesMockStrip extends StatelessWidget {
  final AppUser user;

  const PublicActivitiesMockStrip({super.key, required this.user});

  static const List<Map<String, dynamic>> _mockPublicPlans = [
    {
      'title': 'Beach day at JBR',
      'description':
          'Sun, sand and good vibes. Join us for a day at the beach.',
      'tags': ['Outdoors', 'Beach', 'Food'],
      'imageUrl': '',
      'hostName': 'Ahmed Taha',
      'hostImage': '',
    },
    {
      'title': 'Downtown food crawl',
      'description':
          'Try the best bites in Downtown Dubai. Walking tour included.',
      'tags': ['Food', 'Downtown', 'Walking'],
      'imageUrl': '',
      'hostName': 'Sara Mohamed',
      'hostImage': '',
    },
    {
      'title': 'Weekend brunch & pool',
      'description':
          'Chill brunch followed by pool time. Limited spots.',
      'tags': ['Brunch', 'Pool', 'Weekend'],
      'imageUrl': '',
      'hostName': 'Khaled Ali',
      'hostImage': '',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = Theme.of(context).textTheme.bodyLarge?.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              Text(
                'Public activities',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Soon',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'Activities others are hosting.',
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 355,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: _mockPublicPlans.length,
            itemBuilder: (context, index) {
              final plan = _mockPublicPlans[index];

              return Padding(
                padding: EdgeInsets.only(
                    right: index < _mockPublicPlans.length - 1 ? 16 : 0),
                child: SizedBox(
                  width: MediaQuery.of(context).size.width * 0.75,
                  child: PlanFeedCard(
                    user: user,
                    imageUrl: plan['imageUrl'] as String,
                    title: plan['title'] as String,
                    description: plan['description'] as String,
                    tags: plan['tags'] as List<String>,
                    isSaved: false,
                    heroTag: 'activities_public_plan_$index',
                    hostUsername: plan['hostName'] as String,
                    hostImageUrl: plan['hostImage'] as String,
                    openOnTap: false,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
