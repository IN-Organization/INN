import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Home tab: horizontal public-activity listings (below IN Plans).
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
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows =
          await InnApiService().listPublicActivities(bypassCache: true);
      if (!mounted) return;
      setState(() {
        _listings = rows;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
        if (_loading && _listings.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: InnCuratedPlansHorizontalSkeleton(),
          )
        else if (_error != null && _listings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Couldn\'t load public activities.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _load,
                  child: const Text('Retry'),
                ),
              ],
            ),
          )
        else if (_listings.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'No public activities right now. Check back later or host one from a booking.',
              style: TextStyle(
                fontSize: 14,
                color: textColor?.withValues(alpha: 0.7),
              ),
            ),
          )
        else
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
      ],
    );
  }
}
