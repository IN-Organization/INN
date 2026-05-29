import 'dart:async';

import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Profile: horizontal carousel of the user's active open public activity listings.
class ProfilePublicListingsSection extends StatefulWidget {
  final AppUser user;
  final double sectionGap;
  final double titleContentGap;

  const ProfilePublicListingsSection({
    super.key,
    required this.user,
    this.sectionGap = 32,
    this.titleContentGap = 16,
  });

  @override
  ProfilePublicListingsSectionState createState() =>
      ProfilePublicListingsSectionState();
}

class ProfilePublicListingsSectionState
    extends State<ProfilePublicListingsSection> {
  List<Map<String, dynamic>> _listings = [];
  bool _loading = true;
  Timer? _reloadDebounce;

  @override
  void initState() {
    super.initState();
    PlanService.activityBookingsRevision.addListener(_onBookingsRevision);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) reload();
    });
  }

  @override
  void dispose() {
    _reloadDebounce?.cancel();
    PlanService.activityBookingsRevision.removeListener(_onBookingsRevision);
    super.dispose();
  }

  void _onBookingsRevision() {
    if (!mounted) return;
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) reload();
    });
  }

  Future<void> reload() async {
    if (mounted && _listings.isEmpty) {
      setState(() => _loading = true);
    }
    try {
      final rows = await InnApiService().listMyPublicActivities(
        hostUserId: widget.user.uid,
        bypassCache: false,
        summary: true,
      );
      if (!mounted) return;
      setState(() {
        _listings = rows;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _listings = [];
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return _ProfilePublicListingsSkeleton(
        sectionGap: widget.sectionGap,
        titleContentGap: widget.titleContentGap,
      );
    }
    if (_listings.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;
    final cardWidth = PublicActivityFeedCard.feedCardWidth(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: widget.sectionGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'My public activities',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
        SizedBox(height: widget.titleContentGap),
        SizedBox(
          height: PublicActivityFeedCard.tightCarouselHeight(
            textScaler: MediaQuery.textScalerOf(context),
          ),
          child: ListView.separated(
            primary: false,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: _listings.length,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (context, index) {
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

class _ProfilePublicListingsSkeleton extends StatelessWidget {
  final double sectionGap;
  final double titleContentGap;

  const _ProfilePublicListingsSkeleton({
    required this.sectionGap,
    required this.titleContentGap,
  });

  @override
  Widget build(BuildContext context) {
    final cardWidth = PublicActivityFeedCard.feedCardWidth(context);
    final carouselHeight = PublicActivityFeedCard.tightCarouselHeight(
      textScaler: MediaQuery.textScalerOf(context),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: sectionGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: InnShimmer(
            child: InnSkeletonBox(width: 180, height: 22),
          ),
        ),
        SizedBox(height: titleContentGap),
        SizedBox(
          height: carouselHeight,
          child: ListView.separated(
            primary: false,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: 2,
            separatorBuilder: (_, __) => const SizedBox(width: 16),
            itemBuilder: (_, __) => InnShimmer(
              child: InnSkeletonBox(
                width: cardWidth,
                height: carouselHeight,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
