import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';

import 'package:app/app_colors.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/navigation/activity_order_listing_cache.dart';
import 'package:app/user/utils/order_ticket_schedule_line.dart';
import 'package:app/user/utils/past_reservation_filters.dart';
import 'package:app/user/widgets/past_reservation_booking_tile.dart';
import 'package:app/user/widgets/ticket_pass_styles.dart';
import 'package:app/widgets/inn_skeleton.dart';

const String _kPastPlanTileImageAsset = 'assets/hosted plan.png';

enum PastTicketFilter { all, plans, activities }

const int _kOrdersFeedPageSize = 12;

/// Active + past plan and activity orders on the Orders tab.
class ProfilePastReservationsSection extends StatefulWidget {
  final AppUser user;

  const ProfilePastReservationsSection({super.key, required this.user});

  @override
  ProfilePastReservationsSectionState createState() =>
      ProfilePastReservationsSectionState();
}

class ProfilePastReservationsSectionState
    extends State<ProfilePastReservationsSection> {
  final PlanService _planService = PlanService();
  List<PastReservationFeedEntry> _feed = const [];
  List<PastReservationFeedEntry> _visibleFeed = const [];
  final Map<String, int> _localSubmittedRatings = <String, int>{};
  bool _loading = true;
  bool _loadError = false;
  PastTicketFilter _filter = PastTicketFilter.all;
  Timer? _reloadDebounce;
  int _reloadGeneration = 0;
  int _visibleOrderCount = _kOrdersFeedPageSize;

  @override
  void initState() {
    super.initState();
    PlanService.activityBookingsRevision.addListener(_onBookingsRevision);
    reload();
  }

  @override
  void dispose() {
    _reloadDebounce?.cancel();
    PlanService.activityBookingsRevision.removeListener(_onBookingsRevision);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ProfilePastReservationsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid) {
      _feed = const [];
      _visibleFeed = const [];
      _localSubmittedRatings.clear();
      _filter = PastTicketFilter.all;
      _visibleOrderCount = _kOrdersFeedPageSize;
      _loading = true;
      _loadError = false;
      reload();
    }
  }

  void _onBookingsRevision() {
    if (!mounted) return;
    _reloadDebounce?.cancel();
    _reloadDebounce = Timer(const Duration(milliseconds: 800), () {
      if (mounted) reload();
    });
  }

  static List<PastReservationFeedEntry> _feedForFilter(
    List<PastReservationFeedEntry> feed,
    PastTicketFilter filter,
  ) {
    switch (filter) {
      case PastTicketFilter.all:
        return feed;
      case PastTicketFilter.plans:
        return feed.where((e) => e.isPlan).toList();
      case PastTicketFilter.activities:
        return feed.where((e) => !e.isPlan).toList();
    }
  }

  void _applyFilter(PastTicketFilter filter) {
    setState(() {
      _filter = filter;
      _visibleFeed = _feedForFilter(_feed, filter);
      _visibleOrderCount = _kOrdersFeedPageSize;
    });
  }

  Future<void> reload() async {
    final generation = ++_reloadGeneration;
    final showSkeleton = _feed.isEmpty;
    if (mounted && showSkeleton) {
      setState(() {
        _loading = true;
        _loadError = false;
      });
    }

    List<HostedPlan> hosted = const [];
    List<HostedPlan> joined = const [];
    List<dynamic> pastTickets = const [];
    List<dynamic> activeTickets = const [];
    var failedSources = 0;

    try {
      final feed = await _planService.loadTicketsFeedForUser(widget.user.uid);
      if (generation != _reloadGeneration) return;
      hosted = feed.hosted;
      joined = feed.joined;
      pastTickets = feed.pastTickets;
      activeTickets = feed.activeTickets;
      failedSources = feed.failedSources;
    } catch (_) {
      if (generation != _reloadGeneration) return;
      failedSources = 4;
    }

    final byId = <String, HostedPlan>{};
    for (final p in [...hosted, ...joined]) {
      byId[p.id] = p;
    }
    final feed = buildTicketsFeed(
      plans: byId.values.toList(),
      rawBookings: pastTickets,
      supplementalActivityRows: pastTickets,
      activeTicketRows: activeTickets,
    );

    if (!mounted || generation != _reloadGeneration) return;
    final hardFailure = feed.isEmpty && failedSources >= 4;
    setState(() {
      if (!hardFailure) {
        _feed = feed;
        _visibleFeed = _feedForFilter(feed, _filter);
        _visibleOrderCount = _kOrdersFeedPageSize;
        ActivityOrderListingCache.clear();
      }
      _loading = false;
      _loadError = hardFailure && _feed.isEmpty;
    });
  }

  void _onActivityRated(String bookingId, int stars) {
    setState(() {
      _localSubmittedRatings[bookingId.trim()] = stars;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visibleFeed = _visibleFeed;
    final visibleCount = _visibleOrderCount.clamp(0, visibleFeed.length);
    final hasMoreOrders = visibleFeed.length > visibleCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PastTicketsFilterBar(
          selected: _filter,
          isDark: isDark,
          onSelected: _applyFilter,
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: InnMyReservationsListSkeleton(embedded: true),
          )
        else if (_loadError)
          _ProfilePastReservationsError(onRetry: reload, isLoading: _loading)
        else if (_feed.isEmpty)
          const _ProfilePastReservationsEmpty()
        else if (visibleFeed.isEmpty)
          _ProfilePastReservationsEmpty(filter: _filter)
        else ...[
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: List.generate(
              visibleCount,
              (index) => Padding(
                padding: EdgeInsets.only(
                  bottom: index == visibleCount - 1 && !hasMoreOrders ? 0 : 14,
                ),
                child: _buildFeedItem(visibleFeed[index]),
              ),
            ),
          ),
          if (hasMoreOrders) ...[
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                setState(() {
                  _visibleOrderCount += _kOrdersFeedPageSize;
                });
              },
              child: Text(
                'Show more (${visibleFeed.length - visibleCount} remaining)',
                style: const TextStyle(
                  color: innGreen,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }

  Widget _buildFeedItem(PastReservationFeedEntry entry) {
    if (entry.isPlan) {
      final plan = entry.plan;
      if (plan == null) return const SizedBox.shrink();
      return ProfilePastPlanTicketTile(
        plan: plan,
        user: widget.user,
        isActive: entry.isActive == true,
      );
    }
    final map = entry.booking;
    if (map == null) return const SizedBox.shrink();
    final bid =
        (map['id'] ?? map['booking_id'] ?? '').toString().trim();
    return PastReservationBookingTile(
      user: widget.user,
      booking: map,
      openActivityAsTicket: true,
      isActive: entry.isActive == true,
      localRatingOverride: _localSubmittedRatings[bid],
      onRatingSubmitted: (stars) => _onActivityRated(bid, stars),
    );
  }
}

class _PastTicketsFilterBar extends StatelessWidget {
  final PastTicketFilter selected;
  final bool isDark;
  final ValueChanged<PastTicketFilter> onSelected;

  const _PastTicketsFilterBar({
    required this.selected,
    required this.isDark,
    required this.onSelected,
  });

  static const _labels = ['All', 'Plans', 'Activities'];

  @override
  Widget build(BuildContext context) {
    final chipBg = isDark ? innDarkSurface : const Color(0xFFF2F2F2);
    final chipTextUnselected =
        isDark ? Colors.grey.shade400 : const Color(0xFF6B7280);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < PastTicketFilter.values.length; i++)
          _PastTicketsFilterChip(
            label: _labels[i],
            selected: selected == PastTicketFilter.values[i],
            chipBg: chipBg,
            chipTextUnselected: chipTextUnselected,
            onTap: () => onSelected(PastTicketFilter.values[i]),
          ),
      ],
    );
  }
}

class _PastTicketsFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final Color chipBg;
  final Color chipTextUnselected;
  final VoidCallback onTap;

  const _PastTicketsFilterChip({
    required this.label,
    required this.selected,
    required this.chipBg,
    required this.chipTextUnselected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) {
        HapticFeedback.selectionClick();
        onTap();
      },
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: selected ? Colors.white : chipTextUnselected,
      ),
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      selectedColor: innGreen,
      backgroundColor: selected ? innGreen : chipBg,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(29),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }
}

class ProfilePastPlanTicketTile extends StatelessWidget {
  final HostedPlan plan;
  final AppUser user;
  final bool isActive;

  const ProfilePastPlanTicketTile({
    super.key,
    required this.plan,
    required this.user,
    this.isActive = false,
  });

  void _open(BuildContext context) {
    HapticFeedback.lightImpact();
    if (plan.isHosting) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => HostedPlanDetailScreen(
            user: user,
            hostedPlanId: plan.id,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PublicPlanDetailScreen(
          user: user,
          hostedPlanId: plan.id,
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
    final t = plan.template;
    final activityCount = plan.activityCount ?? t.activities.length;
    final scheduleLine =
        OrderTicketScheduleLine.forPlan(plan, isActive: isActive);

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Semantics(
          button: true,
          label: '${t.title} plan order${scheduleLine != null ? ', $scheduleLine' : ''}',
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
            child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: 108,
                height: 108,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: TicketPassStyle.finishedThumbnail(
                    finished: !isActive,
                    child: Image.asset(
                      _kPastPlanTileImageAsset,
                      width: 108,
                      height: 108,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) =>
                          const ColoredBox(color: innGreen),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t.title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    if (scheduleLine != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        scheduleLine,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isActive ? innGreen : secondaryColor,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Text(
                      '$activityCount activit${activityCount == 1 ? 'y' : 'ies'}',
                      style: TextStyle(
                        fontSize: 12,
                        color: secondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: secondaryColor,
                size: 22,
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfilePastReservationsEmpty extends StatelessWidget {
  final PastTicketFilter? filter;

  const _ProfilePastReservationsEmpty({this.filter});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final String title;
    final String subtitle;
    switch (filter) {
      case PastTicketFilter.plans:
        title = 'No plan orders';
        subtitle = 'Active and finished plans you host or join will show here.';
        break;
      case PastTicketFilter.activities:
        title = 'No activity orders';
        subtitle = 'Upcoming and finished activity bookings will show here.';
        break;
      case PastTicketFilter.all:
      case null:
        title = 'No orders yet';
        subtitle =
            'Your active and finished plans and activities will appear here.';
        break;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.history_rounded, size: 48, color: sub.withOpacity(0.6)),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(fontSize: 14, color: sub),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _ProfilePastReservationsError extends StatelessWidget {
  final VoidCallback onRetry;
  final bool isLoading;

  const _ProfilePastReservationsError({
    required this.onRetry,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final sub = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Text(
            'Could not load orders.',
            style: TextStyle(color: sub, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: isLoading ? null : onRetry,
            child: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Try again'),
          ),
        ],
      ),
    );
  }
}
