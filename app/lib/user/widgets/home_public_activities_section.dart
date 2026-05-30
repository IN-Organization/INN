import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
/// Home tab: horizontal public-activity listings (below Activities).
class HomePublicActivitiesSection extends StatefulWidget {
  final AppUser user;

  const HomePublicActivitiesSection({super.key, required this.user});

  @override
  State<HomePublicActivitiesSection> createState() =>
      _HomePublicActivitiesSectionState();
}

class _HomePublicActivitiesSectionState
    extends State<HomePublicActivitiesSection> {
  List<Map<String, dynamic>> _listings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows =
          await InnApiService().listPublicActivities(bypassCache: true);
      if (!mounted) return;
      setState(() => _listings = rows);
    } catch (_) {
      if (!mounted) return;
      setState(() => _listings = []);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_listings.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 36),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
          child: Text(
            'Public activities',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
        SizedBox(
          height: PublicActivityFeedCard.tightCarouselHeight(
            textScaler: MediaQuery.textScalerOf(context),
          ),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
            itemCount: _listings.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
              final cardWidth = PublicActivityFeedCard.feedCardWidth(context);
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
      ],
    );
  }
}
