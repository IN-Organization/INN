import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';

/// Home tab: public activity listings from GET /api/public-activities.
/// Same card chrome as the Activities tab; hidden when the API returns nothing.
class PublicActivitiesStrip extends StatefulWidget {
  final AppUser user;

  const PublicActivitiesStrip({super.key, required this.user});

  @override
  State<PublicActivitiesStrip> createState() => _PublicActivitiesStripState();
}

class _PublicActivitiesStripState extends State<PublicActivitiesStrip> {
  List<Map<String, dynamic>> _listings = [];
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await InnApiService().listPublicActivities();
      if (!mounted) return;
      setState(() {
        _listings = rows;
        _ready = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _listings = [];
        _ready = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready || _listings.isEmpty) {
      return const SizedBox.shrink();
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = Theme.of(context).textTheme.bodyLarge?.color;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Public activities',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: titleColor,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Activities others are hosting.',
                style: TextStyle(
                  fontSize: 13,
                  color: secondaryColor,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 300,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            itemCount: _listings.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final cardWidth = MediaQuery.sizeOf(context).width * 0.75;
              return Align(
                alignment: Alignment.topCenter,
                child: SizedBox(
                  width: cardWidth,
                  child: PublicActivityFeedCard(
                    listing: _listings[index],
                    currentUser: widget.user,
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
