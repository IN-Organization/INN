import 'dart:async';

import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/user/widgets/inn_underline_tab_bar.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/utils/public_activity_listing_utils.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/widgets/inn_skeleton.dart';

enum _ProfileActivitiesTab { joined, hosted }

const double _kProfileListingCardHorizontalPadding = 24;

/// Empty / privacy / error copy inset from screen edges.
const double _kProfileEmptyMessageHorizontalPadding = 40;

/// Approximate chrome above the empty-state area (profile header + tabs).
const double _kProfileEmptyStateReservedWithTabs = 480;

/// Profile header + actions when activity tabs are hidden (non-friend viewer).
const double _kProfileEmptyStateReservedPrivacy = 400;

/// Friend profile: public activities only (no joined tab).
const double _kProfileEmptyStateReservedHostedOnly = 420;

/// Profile: tabs for joined vs hosted public activities, backed by separate API endpoints.
class ProfilePublicListingsSection extends StatefulWidget {
  /// User whose public activities are shown.
  final AppUser user;

  /// Logged-in viewer (for join actions). Defaults to [user] on own profile.
  final AppUser? viewerUser;

  /// When true, always loads another user's listings (never `/mine`).
  final bool isOtherUserProfile;

  /// When false, skips listings fetch (e.g. viewer is not friends with this user).
  final bool canViewHostListings;

  final double listingGap;

  const ProfilePublicListingsSection({
    super.key,
    required this.user,
    this.viewerUser,
    this.isOtherUserProfile = false,
    this.canViewHostListings = true,
    this.listingGap = 20,
  });

  @override
  ProfilePublicListingsSectionState createState() =>
      ProfilePublicListingsSectionState();
}

class ProfilePublicListingsSectionState extends State<ProfilePublicListingsSection> {
  static const int _listingsPageSize = 8;

  int _selectedTabIndex = 0;

  List<Map<String, dynamic>> _hostedListings = [];
  List<Map<String, dynamic>> _joinedListings = [];
  Set<String> _joinedListingIds = {};
  int _visibleHostedCount = _listingsPageSize;
  int _visibleJoinedCount = _listingsPageSize;
  bool _loading = true;
  bool _loadError = false;
  Timer? _reloadDebounce;
  int _reloadGeneration = 0;

  AppUser get _viewer => widget.viewerUser ?? widget.user;

  bool get _isOwnProfile =>
      !widget.isOtherUserProfile && widget.user.uid == _viewer.uid;

  /// Joined activities are private — only shown on your own profile.
  bool get _showJoinedTab => _isOwnProfile;

  String get _hostUserId => widget.user.uid.trim();

  _ProfileActivitiesTab get _activeTab =>
      _selectedTabIndex == 0
          ? _ProfileActivitiesTab.hosted
          : _ProfileActivitiesTab.joined;

  List<Map<String, dynamic>> get _activeListings =>
      _activeTab == _ProfileActivitiesTab.joined
          ? _joinedListings
          : _hostedListings;

  int get _activeVisibleCount =>
      _activeTab == _ProfileActivitiesTab.joined
          ? _visibleJoinedCount
          : _visibleHostedCount;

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
      _hostedListings = [];
      _joinedListings = [];
      _joinedListingIds = {};
      _visibleHostedCount = _listingsPageSize;
      _visibleJoinedCount = _listingsPageSize;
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
    final generation = ++_reloadGeneration;

    if (!widget.canViewHostListings) {
      if (!mounted || generation != _reloadGeneration) return;
      setState(() {
        _hostedListings = [];
        _joinedListings = [];
        _joinedListingIds = {};
        _loading = false;
        _loadError = false;
      });
      return;
    }

    if (mounted && _hostedListings.isEmpty && _joinedListings.isEmpty) {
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
        if (!mounted || generation != _reloadGeneration) return;
        setState(() {
          _hostedListings = [];
          _joinedListings = [];
          _joinedListingIds = {};
          _loading = false;
          _loadError = false;
        });
        return;
      }

      List<Map<String, dynamic>> hosted;
      List<Map<String, dynamic>> joined;
      if (_isOwnProfile) {
        final results = await Future.wait([
          api.listMyPublicActivities(
            hostUserId: hostId,
            bypassCache: true,
            includeAll: true,
            fields: 'full',
          ),
          api.listMyJoinedPublicActivities(
            bypassCache: true,
            includeAll: true,
            fields: 'full',
          ),
        ]);
        hosted = results[0];
        joined = results[1];
      } else {
        hosted = await api.listPublicActivitiesForHost(
          hostUserId: hostId,
          bypassCache: true,
          includeAll: true,
          fields: 'full',
        );
        joined = const [];
      }

      final hostedFiltered =
          PublicActivityListingUtils.onlyListedPublicHosted(hosted);
      final enriched = await Future.wait([
        api.enrichPublicActivityListingsForJoinedNames(hostedFiltered),
        api.enrichPublicActivityListingsForJoinedNames(joined),
      ]);
      final hostedRows = enriched[0];
      final joinedRows = enriched[1];
      final joinedIds = _isOwnProfile
          ? InnApiService.joinedPublicListingIds(joined)
          : <String>{
              ...joined.map(PublicActivityFeedCard.listingId).where((id) => id.isNotEmpty),
            };

      if (!mounted || generation != _reloadGeneration) return;
      setState(() {
        _hostedListings = hostedRows;
        _joinedListings = joinedRows;
        _joinedListingIds = joinedIds;
        _visibleHostedCount = _listingsPageSize;
        _visibleJoinedCount = _listingsPageSize;
        _loading = false;
        _loadError = false;
      });
    } catch (_) {
      if (!mounted || generation != _reloadGeneration) return;
      setState(() {
        _hostedListings = [];
        _joinedListings = [];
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

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final secondaryColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final showJoinedTab = _showJoinedTab;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 40),
        if (showJoinedTab) ...[
          _ProfileActivitiesTabStrip(
            selectedIndex: _selectedTabIndex,
            isDark: isDark,
            onSelected: (index) {
              if (_selectedTabIndex == index) return;
              setState(() => _selectedTabIndex = index);
            },
          ),
          const SizedBox(height: 24),
        ],
        if (_loading)
          _ProfilePublicListingsSkeleton(listingGap: widget.listingGap)
        else if (_loadError)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _kProfileEmptyMessageHorizontalPadding,
            ),
            child: _ProfilePublicListingsMessage(
              message:
                  'Could not load public activities. If the server was sleeping, wait a moment and try again.',
              secondaryColor: secondaryColor,
              actionLabel: 'Try again',
              onAction: reload,
            ),
          )
        else
          _buildActiveTabBody(secondaryColor),
      ],
    );
  }

  Widget _buildActiveTabBody(Color secondaryColor) {
    final listings = _activeListings;
    final emptyReservedTop = _showJoinedTab
        ? _kProfileEmptyStateReservedWithTabs
        : _kProfileEmptyStateReservedHostedOnly;
    if (listings.isEmpty) {
      return _ProfileListingsViewportPlaceholder(
        reservedTop: emptyReservedTop,
        child: _ProfilePublicListingsMessage(
          message: _emptyMessageForTab(_activeTab),
          secondaryColor: secondaryColor,
          plain: true,
        ),
      );
    }

    final visibleCount = _activeVisibleCount.clamp(0, listings.length);
    final hasMore = listings.length > visibleCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < visibleCount; i++) ...[
          if (i > 0) SizedBox(height: widget.listingGap),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _kProfileListingCardHorizontalPadding,
            ),
            child: _ProfileListingCard(
              listing: listings[i],
              viewer: _viewer,
              isJoinedListing: _isJoinedListingForCard(
                listings[i],
                tab: _activeTab,
              ),
            ),
          ),
        ],
        if (hasMore) ...[
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: _kProfileListingCardHorizontalPadding,
            ),
            child: Center(
              child: TextButton(
                onPressed: () {
                  setState(() {
                    if (_activeTab == _ProfileActivitiesTab.joined) {
                      _visibleJoinedCount += _listingsPageSize;
                    } else {
                      _visibleHostedCount += _listingsPageSize;
                    }
                  });
                },
                child: Text(
                  'Show more (${listings.length - visibleCount} remaining)',
                  style: const TextStyle(
                    color: innGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  bool _isJoinedListingForCard(
    Map<String, dynamic> listing, {
    required _ProfileActivitiesTab tab,
  }) {
    if (tab == _ProfileActivitiesTab.joined) return true;
    final id = PublicActivityFeedCard.listingId(listing);
    return id.isNotEmpty && _joinedListingIds.contains(id);
  }

  String _emptyMessageForTab(_ProfileActivitiesTab tab) {
    if (tab == _ProfileActivitiesTab.joined) {
      return _isOwnProfile
          ? 'No joined activities yet.'
          : 'No joined activities to show.';
    }
    return _isOwnProfile
        ? 'No public activities yet.'
        : 'No public activities to show.';
  }

  Widget _buildPrivacyMessage(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryColor = theme.brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 40),
        _ProfileListingsViewportPlaceholder(
          reservedTop: _kProfileEmptyStateReservedPrivacy,
          child: _ProfilePublicListingsMessage(
            message:
                'Add this person as a friend to see their public activities.',
            secondaryColor: secondaryColor,
            plain: true,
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
      edgeToEdge: true,
    );
    if (!isPast) return card;
    return Opacity(opacity: 0.88, child: card);
  }
}

/// Vertically centers [child] in the viewport below profile chrome.
class _ProfileListingsViewportPlaceholder extends StatelessWidget {
  final Widget child;
  final double reservedTop;

  const _ProfileListingsViewportPlaceholder({
    required this.child,
    required this.reservedTop,
  });

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final viewportHeight =
        media.size.height - media.padding.top - media.padding.bottom;
    final minHeight =
        (viewportHeight - reservedTop).clamp(160.0, viewportHeight);

    return SizedBox(
      width: double.infinity,
      height: minHeight,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _kProfileEmptyMessageHorizontalPadding,
          ),
          child: child,
        ),
      ),
    );
  }
}

class _ProfilePublicListingsMessage extends StatelessWidget {
  final String message;
  final Color secondaryColor;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool plain;

  const _ProfilePublicListingsMessage({
    required this.message,
    required this.secondaryColor,
    this.actionLabel,
    this.onAction,
    this.plain = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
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
    );

    if (plain) return content;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: content,
    );
  }
}

/// Two-tab strip for profile public activities (no [TabController] — safe in scroll views / hot reload).
class _ProfileActivitiesTabStrip extends StatelessWidget {
  final int selectedIndex;
  final bool isDark;
  final ValueChanged<int> onSelected;

  const _ProfileActivitiesTabStrip({
    required this.selectedIndex,
    required this.isDark,
    required this.onSelected,
  });

  static const _labels = [
    'Public activities',
    'Joined activities',
  ];

  static const double _indicatorHeight = 3;
  static const double _textToDividerGap = kInnTabBarTextToLineGap;

  @override
  Widget build(BuildContext context) {
    final unselected =
        isDark ? Colors.grey.shade400 : const Color(0xFF9E9E9E);
    final dividerColor = innTabBarDividerColor(isDark: isDark);

    return Material(
      color: Colors.transparent,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _ProfileActivitiesTabChip(
                label: _labels[0],
                selected: selectedIndex == 0,
                selectedColor: innGreen,
                unselectedColor: unselected,
                endIcon: null,
                textToDividerGap: _textToDividerGap,
                onTap: () => onSelected(0),
              ),
              const SizedBox(width: 90),
              _ProfileActivitiesTabChip(
                label: _labels[1],
                selected: selectedIndex == 1,
                selectedColor: innGreen,
                unselectedColor: unselected,
                endIcon: Icons.lock_rounded,
                textToDividerGap: _textToDividerGap,
                onTap: () => onSelected(1),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _ProfileActivitiesTabHalfIndicator(
                  selected: selectedIndex == 0,
                  selectedColor: innGreen,
                  dividerColor: dividerColor,
                  indicatorHeight: _indicatorHeight,
                ),
              ),
              Expanded(
                child: _ProfileActivitiesTabHalfIndicator(
                  selected: selectedIndex == 1,
                  selectedColor: innGreen,
                  dividerColor: dividerColor,
                  indicatorHeight: _indicatorHeight,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One half of the full-width tab track (selected = thick accent, unselected = thin divider).
class _ProfileActivitiesTabHalfIndicator extends StatelessWidget {
  final bool selected;
  final Color selectedColor;
  final Color dividerColor;
  final double indicatorHeight;

  const _ProfileActivitiesTabHalfIndicator({
    required this.selected,
    required this.selectedColor,
    required this.dividerColor,
    required this.indicatorHeight,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: indicatorHeight,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              height: 1,
              width: double.infinity,
              color: dividerColor,
            ),
          ),
          if (selected)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: selectedColor,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProfileActivitiesTabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color selectedColor;
  final Color unselectedColor;
  final double textToDividerGap;
  final IconData? endIcon;
  final VoidCallback onTap;

  const _ProfileActivitiesTabChip({
    required this.label,
    required this.selected,
    required this.selectedColor,
    required this.unselectedColor,
    required this.textToDividerGap,
    this.endIcon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = selected ? selectedColor : unselectedColor;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: EdgeInsets.only(top: 4, bottom: textToDividerGap),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: color,
                height: 1.2,
              ),
            ),
            if (endIcon != null) ...[
              const SizedBox(width: 6),
              Icon(
                endIcon,
                size: 14,
                color: color,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfilePublicListingsSkeleton extends StatelessWidget {
  final double listingGap;

  const _ProfilePublicListingsSkeleton({required this.listingGap});

  @override
  Widget build(BuildContext context) {
    final cardWidth = MediaQuery.sizeOf(context).width -
        (_kProfileListingCardHorizontalPadding * 2);
    final cardHeight = PublicActivityFeedCard.tightCarouselHeight(
      textScaler: MediaQuery.textScalerOf(context),
      profileEdgeToEdge: true,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _kProfileListingCardHorizontalPadding,
          ),
          child: InnShimmer(
            child: InnSkeletonBox(
              width: cardWidth,
              height: cardHeight,
              borderRadius: BorderRadius.circular(
                PublicActivityFeedCard.profileCardBorderRadius,
              ),
            ),
          ),
        ),
        SizedBox(height: listingGap),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: _kProfileListingCardHorizontalPadding,
          ),
          child: InnShimmer(
            child: InnSkeletonBox(
              width: cardWidth,
              height: cardHeight,
              borderRadius: BorderRadius.circular(
                PublicActivityFeedCard.profileCardBorderRadius,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
