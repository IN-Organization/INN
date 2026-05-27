import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/utils/past_reservation_filters.dart';
import 'package:app/user/widgets/past_reservation_booking_tile.dart';
import 'package:app/widgets/inn_skeleton.dart';

const String _kPastPlanTileImageAsset = 'assets/hosted plan.png';

enum PastTicketFilter { all, plans, activities }

/// Past plan + activity tickets on the profile, newest first.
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
  final Map<String, int> _localSubmittedRatings = <String, int>{};
  bool _loading = true;
  bool _loadError = false;
  PastTicketFilter _filter = PastTicketFilter.all;

  @override
  void initState() {
    super.initState();
    reload();
  }

  List<PastReservationFeedEntry> get _visibleFeed {
    switch (_filter) {
      case PastTicketFilter.all:
        return _feed;
      case PastTicketFilter.plans:
        return _feed.where((e) => e.isPlan).toList();
      case PastTicketFilter.activities:
        return _feed.where((e) => !e.isPlan).toList();
    }
  }

  Future<void> reload() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = false;
      });
    }
    try {
      final results = await Future.wait([
        _planService.refreshHostedPlansForUser(widget.user.uid),
        _planService.refreshJoinedPlansForUser(widget.user.uid),
        _planService.getMyBookings(preferOfflineFirst: true),
      ]);
      final byId = <String, HostedPlan>{};
      for (final p in [...results[0], ...results[1]]) {
        if (!isPastFinishedPlanTicket(p)) continue;
        byId[p.id] = p;
      }
      final feed = buildPastReservationFeed(
        plans: byId.values.toList(),
        rawBookings: results[2],
      );
      if (mounted) {
        setState(() {
          _feed = feed;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  void _onActivityRated(String bookingId, int stars) {
    setState(() {
      _localSubmittedRatings[bookingId.trim()] = stars;
    });
    reload();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visibleFeed = _visibleFeed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PastTicketsFilterBar(
          selected: _filter,
          isDark: isDark,
          onSelected: (f) => setState(() => _filter = f),
        ),
        const SizedBox(height: 16),
        if (_loading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: InnMyReservationsListSkeleton(embedded: true),
          )
        else if (_loadError)
          _ProfilePastReservationsError(onRetry: reload)
        else if (_feed.isEmpty)
          const _ProfilePastReservationsEmpty()
        else if (visibleFeed.isEmpty)
          _ProfilePastReservationsEmpty(filter: _filter)
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: List.generate(
              visibleFeed.length,
              (index) => Padding(
                padding: EdgeInsets.only(
                  bottom: index == visibleFeed.length - 1 ? 0 : 14,
                ),
                child: _buildFeedItem(visibleFeed[index]),
              ),
            ),
          ),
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

  const ProfilePastPlanTicketTile({
    super.key,
    required this.plan,
    required this.user,
  });

  String? _completionDateLine() {
    final raw = plan.lastActivityAt ?? plan.scheduledDate;
    if (raw == null || raw.trim().isEmpty) return null;
    final d = DateTime.tryParse(raw)?.toLocal();
    if (d == null) return null;
    return DateFormat('d MMM yyyy').format(d);
  }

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
    final completionDate = _completionDateLine();
    final isCompleted = plan.status.toLowerCase().trim() == 'completed';

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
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
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            t.title,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ),
                        if (!plan.isHosting) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: innGreen.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Guest',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: innGreen,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isCompleted
                          ? (completionDate != null
                              ? '$completionDate · Completed'
                              : 'Completed')
                          : (completionDate != null
                              ? '$completionDate · Finished'
                              : 'Finished'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: secondaryColor,
                      ),
                    ),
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
        title = 'No past plan tickets';
        subtitle = 'Finished plans you hosted or joined will show here.';
        break;
      case PastTicketFilter.activities:
        title = 'No past activity tickets';
        subtitle = 'Finished activity bookings will show here.';
        break;
      case PastTicketFilter.all:
      case null:
        title = 'No past tickets yet';
        subtitle = 'Finished plans and activities will appear here.';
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

  const _ProfilePastReservationsError({required this.onRetry});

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
            'Could not load past reservations.',
            style: TextStyle(color: sub, fontSize: 14),
            textAlign: TextAlign.center,
          ),
          TextButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
