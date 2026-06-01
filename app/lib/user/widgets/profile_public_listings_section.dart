import 'dart:async';

import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/utils/public_activity_listing_utils.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Profile: vertical list of a user's public activity listings (hosted + joined on own profile).
class ProfilePublicListingsSection extends StatefulWidget {
  /// User whose public activities are shown.
  final AppUser user;

  /// Logged-in viewer (for join actions). Defaults to [user] on own profile.
  final AppUser? viewerUser;

  /// Section heading. Defaults to "My public activities" or "Public activities".
  final String? sectionTitle;

  /// When true, always loads another user's listings (never `/mine`).
  final bool isOtherUserProfile;

  /// When false, skips host listings fetch (e.g. viewer is not friends with this user).
  final bool canViewHostListings;

  final double sectionGap;
  final double titleContentGap;
  final double listingGap;

  const ProfilePublicListingsSection({
    super.key,
    required this.user,
    this.viewerUser,
    this.sectionTitle,
    this.isOtherUserProfile = false,
    this.canViewHostListings = true,
    this.sectionGap = 32,
    this.titleContentGap = 16,
    this.listingGap = 16,
  });

  @override
  ProfilePublicListingsSectionState createState() =>
      ProfilePublicListingsSectionState();
}

class ProfilePublicListingsSectionState
    extends State<ProfilePublicListingsSection> {
  static const int _listingsPageSize = 8;

  List<Map<String, dynamic>> _listings = [];
  Set<String> _joinedListingIds = {};
  int _visibleListingCount = _listingsPageSize;
  bool _loading = true;
  bool _loadError = false;
  Timer? _reloadDebounce;

  AppUser get _viewer => widget.viewerUser ?? widget.user;

  bool get _isOwnProfile =>
      !widget.isOtherUserProfile && widget.user.uid == _viewer.uid;

  String get _hostUserId => widget.user.uid.trim();

  String get _sectionTitle {
    if (widget.sectionTitle != null) return widget.sectionTitle!;
    return _isOwnProfile ? 'My public activities' : 'Public activities';
  }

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

  @override
  void didUpdateWidget(covariant ProfilePublicListingsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid ||
        oldWidget.isOtherUserProfile != widget.isOtherUserProfile ||
        oldWidget.canViewHostListings != widget.canViewHostListings ||
        oldWidget.viewerUser?.uid != widget.viewerUser?.uid) {
      _listings = [];
      _joinedListingIds = {};
      _visibleListingCount = _listingsPageSize;
      _loading = true;
      _loadError = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reload();
      });
    }
  }

  void _onBookingsRevision() {
    if (!mounted || widget.isOtherUserProfile) return;
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) reload();
    });
  }

  Future<void> reload() async {
    if (!widget.canViewHostListings) {
      if (!mounted) return;
      setState(() {
        _listings = [];
        _joinedListingIds = {};
        _loading = false;
        _loadError = false;
      });
      return;
    }

    if (mounted && _listings.isEmpty) {
      setState(() {
        _loading = true;
        _loadError = false;
      });
    }
    try {
      await ApiClient.warmupBackend();
      final api = InnApiService();
      final hostId = _hostUserId;
      if (hostId.isEmpty) {
        if (!mounted) return;
        setState(() {
          _listings = [];
          _joinedListingIds = {};
          _loading = false;
          _loadError = false;
        });
        return;
      }
      List<Map<String, dynamic>> rows;
      Set<String> joinedIds = {};
      if (_isOwnProfile) {
        // `fields=full` includes joined_participants (names for joined row); profile/feed omit them.
        final hosted = await api.listMyPublicActivities(
          hostUserId: hostId,
          bypassCache: true,
          includeAll: true,
          fields: 'full',
        );
        final joined = await api.listMyJoinedPublicActivities(
          bypassCache: true,
          includeAll: true,
          fields: 'full',
        );
        rows = InnApiService.mergeProfilePublicActivities(
          hosted: hosted,
          joined: joined,
        );
        rows = await api.enrichPublicActivityListingsForJoinedNames(rows);
        joinedIds = InnApiService.joinedPublicListingIds(joined);
      } else {
        final hosted = await api.listPublicActivitiesForHost(
          hostUserId: hostId,
          bypassCache: true,
          includeAll: true,
          fields: 'full',
        );
        final joined = await api.listPublicActivitiesJoinedForUser(
          userId: hostId,
          bypassCache: true,
          includeAll: true,
          fields: 'full',
        );
        rows = InnApiService.mergeProfilePublicActivities(
          hosted: hosted,
          joined: joined,
        );
        rows = await api.enrichPublicActivityListingsForJoinedNames(rows);
        // Join-button state is viewer-specific; only track joined ids on own profile.
        joinedIds = {};
      }
      if (!mounted) return;
      setState(() {
        _listings = rows;
        _joinedListingIds = joinedIds;
        _visibleListingCount = _listingsPageSize;
        _loading = false;
        _loadError = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _listings = [];
        _joinedListingIds = {};
        _loading = false;
        _loadError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.canViewHostListings && widget.isOtherUserProfile) {
      return _buildPrivacyMessage(context);
    }

    if (_loading) {
      return _ProfilePublicListingsSkeleton(
        sectionGap: widget.sectionGap,
        titleContentGap: widget.titleContentGap,
      );
    }

    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;
    final secondaryColor = theme.brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    if (_loadError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: widget.sectionGap),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _sectionTitle,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
          SizedBox(height: widget.titleContentGap),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _ProfilePublicListingsMessage(
              message:
                  'Could not load public activities. If the server was sleeping, wait a moment and try again.',
              secondaryColor: secondaryColor,
              actionLabel: 'Try again',
              onAction: reload,
            ),
          ),
        ],
      );
    }

    if (_listings.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: widget.sectionGap),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              _sectionTitle,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
          SizedBox(height: widget.titleContentGap),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: _ProfilePublicListingsMessage(
              message: _isOwnProfile
                  ? 'No public activities yet.'
                  : 'No public activities to show.',
              secondaryColor: secondaryColor,
            ),
          ),
        ],
      );
    }

    final visibleCount = _visibleListingCount.clamp(0, _listings.length);
    final hasMore = _listings.length > visibleCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: widget.sectionGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            _sectionTitle,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
        SizedBox(height: widget.titleContentGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              for (var i = 0; i < visibleCount; i++) ...[
                if (i > 0) SizedBox(height: widget.listingGap),
                _ProfileListingCard(
                  listing: _listings[i],
                  viewer: _viewer,
                  isJoinedListing: _joinedListingIds.contains(
                    PublicActivityFeedCard.listingId(_listings[i]),
                  ),
                ),
              ],
              if (hasMore) ...[
                SizedBox(height: widget.listingGap),
                Center(
                  child: TextButton(
                    onPressed: () {
                      setState(() {
                        _visibleListingCount += _listingsPageSize;
                      });
                    },
                    child: Text(
                      'Show more (${_listings.length - visibleCount} remaining)',
                      style: const TextStyle(
                        color: innGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrivacyMessage(BuildContext context) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyLarge?.color;
    final secondaryColor = theme.brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: widget.sectionGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            _sectionTitle,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
        SizedBox(height: widget.titleContentGap),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _ProfilePublicListingsMessage(
            message: 'Add this person as a friend to see their public activities.',
            secondaryColor: secondaryColor,
          ),
        ),
      ],
    );
  }
}

class _ProfileListingCard extends StatelessWidget {
  final Map<String, dynamic> listing;
  final AppUser viewer;
  final bool isJoinedListing;

  const _ProfileListingCard({
    required this.listing,
    required this.viewer,
    this.isJoinedListing = false,
  });

  @override
  Widget build(BuildContext context) {
    final isPast = !PublicActivityListingUtils.isActiveOpenListing(listing);
    final card = PublicActivityFeedCard(
      listing: listing,
      currentUser: viewer,
      showJoinButton: !isPast && !isJoinedListing,
      showListingStatus: true,
    );
    if (!isPast) return card;
    return Opacity(opacity: 0.88, child: card);
  }
}

class _ProfilePublicListingsMessage extends StatelessWidget {
  final String message;
  final Color secondaryColor;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _ProfilePublicListingsMessage({
    required this.message,
    required this.secondaryColor,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: secondaryColor,
              height: 1.35,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: const TextStyle(
                  color: innGreen,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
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
    final cardHeight = PublicActivityFeedCard.tightCarouselHeight(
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
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              InnShimmer(
                child: InnSkeletonBox(
                  width: cardWidth,
                  height: cardHeight,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              const SizedBox(height: 16),
              InnShimmer(
                child: InnSkeletonBox(
                  width: cardWidth,
                  height: cardHeight,
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
