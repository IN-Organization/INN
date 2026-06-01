import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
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
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = false;
      });
    }
    try {
      await ApiClient.warmupBackend();
      final rows = await InnApiService().listPublicActivities(
        bypassCache: true,
        fields: 'feed',
        maxItems: 20,
      );
      if (!mounted) return;
      setState(() {
        _listings = rows;
        _loading = false;
        _loadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _listings = [];
        _loading = false;
        _loadError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.fromLTRB(24, 36, 24, 0),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
          ),
        ),
      );
    }

    if (_loadError) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Public activities',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).textTheme.bodyLarge?.color,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Could not load right now. Wait a moment and try again.',
              style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.grey.shade500
                    : Colors.grey.shade600,
              ),
            ),
            TextButton(
              onPressed: _load,
              child: const Text(
                'Retry',
                style: TextStyle(
                  color: innGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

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
