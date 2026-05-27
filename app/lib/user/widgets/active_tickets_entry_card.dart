import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/my_reservations_screen.dart';
import 'package:app/user/utils/past_reservation_filters.dart';

const String _kActiveTicketsEntryImageAsset = 'assets/active-tickets.png';

class ActiveTicketsEntryCard extends StatefulWidget {
  final AppUser user;
  final Color textColor;
  final Color secondaryTextColor;

  const ActiveTicketsEntryCard({
    super.key,
    required this.user,
    required this.textColor,
    required this.secondaryTextColor,
  });

  @override
  State<ActiveTicketsEntryCard> createState() => _ActiveTicketsEntryCardState();
}

class _ActiveTicketsEntryCardState extends State<ActiveTicketsEntryCard> {
  late Future<int> _countFuture;

  @override
  void initState() {
    super.initState();
    _countFuture = _loadActiveCount();
    PlanService.activityBookingsRevision.addListener(_onBookingsRevision);
  }

  @override
  void dispose() {
    PlanService.activityBookingsRevision.removeListener(_onBookingsRevision);
    super.dispose();
  }

  void _onBookingsRevision() {
    if (!mounted) return;
    setState(() {
      _countFuture = _loadActiveCount();
    });
  }

  Future<int> _loadActiveCount() async {
    final rows = await PlanService().getMyBookings(preferOfflineFirst: false);
    final count = rows
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where(isActiveTicketBookingMap)
        .length;
    return count;
  }

  Future<void> _openBottomSheet() async {
    HapticFeedback.lightImpact();
    final activeCount = await _loadActiveCount();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final textColor =
            Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
        final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
        final handleColor = isDark ? Colors.grey.shade700 : Colors.grey.shade300;
        final heightFactor = (0.34 + activeCount * 0.16).clamp(0.46, 0.82);
        return FractionallySizedBox(
          heightFactor: heightFactor,
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: handleColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Your active tickets',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        visualDensity: VisualDensity.compact,
                        icon: Icon(Icons.close_rounded, color: sub),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: isDark ? Colors.white10 : const Color(0xFFEAEAEA)),
                const SizedBox(height: 24),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: MyBookingsListView(
                      key: ValueKey<int>(activeCount),
                      user: widget.user,
                      onlyActiveTickets: true,
                      embedded: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() {
      _countFuture = _loadActiveCount();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final imageGlow = isDark
        ? Colors.white.withOpacity(0.16)
        : Colors.black.withOpacity(0.08);

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.none,
      child: InkWell(
        onTap: _openBottomSheet,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: imageGlow,
                        blurRadius: 3,
                        spreadRadius: 0,
                        offset: const Offset(0, -1),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      _kActiveTicketsEntryImageAsset,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        width: 56,
                        height: 56,
                        color: innGreen.withOpacity(0.12),
                        child: const Icon(
                          Icons.confirmation_number_outlined,
                          color: innGreen,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your active tickets',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: widget.textColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FutureBuilder<int>(
                      future: _countFuture,
                      builder: (context, snap) {
                        final count = snap.data ?? 0;
                        return Text(
                          '$count ticket${count == 1 ? '' : 's'}',
                          style: TextStyle(
                            fontSize: 13,
                            color: widget.secondaryTextColor,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: widget.secondaryTextColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Home tab: shows active tickets card only when the user has upcoming bookings.
class HomeActiveTicketsSection extends StatefulWidget {
  final AppUser user;
  final Color textColor;
  final Color secondaryTextColor;
  final int refreshGeneration;

  const HomeActiveTicketsSection({
    super.key,
    required this.user,
    required this.textColor,
    required this.secondaryTextColor,
    this.refreshGeneration = 0,
  });

  @override
  State<HomeActiveTicketsSection> createState() =>
      _HomeActiveTicketsSectionState();
}

class _HomeActiveTicketsSectionState extends State<HomeActiveTicketsSection> {
  late Future<int> _countFuture;

  @override
  void initState() {
    super.initState();
    _countFuture = _loadActiveCount();
    PlanService.activityBookingsRevision.addListener(_onBookingsRevision);
  }

  @override
  void dispose() {
    PlanService.activityBookingsRevision.removeListener(_onBookingsRevision);
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant HomeActiveTicketsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshGeneration != widget.refreshGeneration) {
      _reloadCount();
    }
  }

  void _onBookingsRevision() => _reloadCount();

  void _reloadCount() {
    if (!mounted) return;
    setState(() {
      _countFuture = _loadActiveCount();
    });
  }

  Future<int> _loadActiveCount() async {
    final rows = await PlanService().getMyBookings(preferOfflineFirst: false);
    return rows
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where(isActiveTicketBookingMap)
        .length;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: _countFuture,
      builder: (context, snap) {
        final count = snap.data ?? 0;
        if (count <= 0) return const SizedBox(height: 40);
        return Column(
          children: [
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ActiveTicketsEntryCard(
                user: widget.user,
                textColor: widget.textColor,
                secondaryTextColor: widget.secondaryTextColor,
              ),
            ),
            const SizedBox(height: 28),
          ],
        );
      },
    );
  }
}
