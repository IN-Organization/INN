import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/navigation/open_active_ticket.dart';
import 'package:app/user/pages/my_reservations_screen.dart';
import 'package:app/user/utils/past_reservation_filters.dart';

const String _kActiveTicketsEntryImageAsset = 'assets/active-tickets.png';

List<Map<String, dynamic>> _activeTicketMapsFromRaw(List<dynamic> raw) {
  return dedupeActiveTicketRows(
    raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where(isActiveTicketEntry),
  );
}

class ActiveTicketsEntryCard extends StatefulWidget {
  final AppUser user;
  final Color textColor;
  final Color secondaryTextColor;

  /// When set (e.g. from [HomeActiveTicketsSection]), skips duplicate API fetches.
  final List<Map<String, dynamic>>? prefetchedTickets;

  const ActiveTicketsEntryCard({
    super.key,
    required this.user,
    required this.textColor,
    required this.secondaryTextColor,
    this.prefetchedTickets,
  });

  @override
  State<ActiveTicketsEntryCard> createState() => _ActiveTicketsEntryCardState();
}

class _ActiveTicketsEntryCardState extends State<ActiveTicketsEntryCard> {
  late Future<int> _countFuture;
  List<Map<String, dynamic>>? _tickets;

  @override
  void initState() {
    super.initState();
    _tickets = widget.prefetchedTickets;
    _countFuture = _resolveCountFuture();
    PlanService.activityBookingsRevision.addListener(_onBookingsRevision);
  }

  @override
  void didUpdateWidget(covariant ActiveTicketsEntryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefetchedTickets != widget.prefetchedTickets &&
        widget.prefetchedTickets != null) {
      _tickets = widget.prefetchedTickets;
      _countFuture = Future.value(_activeCountFrom(_tickets!));
    }
  }

  @override
  void dispose() {
    PlanService.activityBookingsRevision.removeListener(_onBookingsRevision);
    super.dispose();
  }

  int _activeCountFrom(List<Map<String, dynamic>> rows) =>
      rows.where(isActiveTicketEntry).length;

  Future<int> _resolveCountFuture() {
    if (_tickets != null) {
      return Future.value(_activeCountFrom(_tickets!));
    }
    return _loadActiveCount();
  }

  void _onBookingsRevision() {
    if (!mounted) return;
    setState(() {
      _tickets = null;
      _countFuture = PlanService()
          .getMyActiveTicketCount(forceRefresh: true)
          .catchError((_) => 0);
    });
  }

  Future<int> _loadActiveCount() async {
    try {
      return await PlanService().getMyActiveTicketCount();
    } catch (_) {
      return 0;
    }
  }

  Future<List<Map<String, dynamic>>> _loadTickets() async {
    if (_tickets != null && _tickets!.isNotEmpty) {
      return _tickets!;
    }
    try {
      final rows = await PlanService().getMyActiveTickets();
      final maps = _activeTicketMapsFromRaw(rows);
      _tickets = maps;
      return maps;
    } catch (_) {
      return const [];
    }
  }

  Future<void> _onTapActiveTickets() async {
    final tickets = await _loadTickets();
    if (!mounted) return;
    if (tickets.isEmpty) return;

    if (tickets.length == 1) {
      final opened = await openActiveTicketPass(
        context: context,
        user: widget.user,
        row: tickets.first,
      );
      if (!mounted) return;
      if (!opened) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open this ticket.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    await _openTicketPickerSheet(tickets);
  }

  Future<void> _openTicketPickerSheet(List<Map<String, dynamic>> tickets) async {
    HapticFeedback.lightImpact();
    final activeCount = tickets.length;
    if (activeCount == 0) return;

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
        final handleColor =
            isDark ? Colors.grey.shade700 : Colors.grey.shade300;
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
                Divider(
                  height: 1,
                  color: isDark ? Colors.white10 : const Color(0xFFEAEAEA),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 40),
                    child: MyBookingsListView(
                      key: ValueKey<int>(activeCount),
                      user: widget.user,
                      onlyActiveTickets: true,
                      embedded: true,
                      initialActiveTickets: tickets,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
        onTap: _onTapActiveTickets,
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
  bool _loading = true;
  int _count = 0;
  List<Map<String, dynamic>>? _tickets;

  @override
  void initState() {
    super.initState();
    _load();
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
      _load(forceRefresh: true);
    }
  }

  void _onBookingsRevision() => _load(forceRefresh: true);

  Future<void> _load({bool forceRefresh = false}) async {
    if (mounted) setState(() => _loading = true);
    try {
      final count = await PlanService()
          .getMyActiveTicketCount(forceRefresh: forceRefresh);
      if (count <= 0) {
        if (mounted) {
          setState(() {
            _count = 0;
            _tickets = null;
            _loading = false;
          });
        }
        return;
      }

      final rows =
          await PlanService().getMyActiveTickets(forceRefresh: forceRefresh);
      final tickets = _activeTicketMapsFromRaw(rows);
      if (mounted) {
        setState(() {
          _count = tickets.length;
          _tickets = tickets;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _count = 0;
          _tickets = null;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox(height: 40);
    if (_count <= 0) return const SizedBox(height: 40);
    return Column(
      children: [
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ActiveTicketsEntryCard(
            user: widget.user,
            textColor: widget.textColor,
            secondaryTextColor: widget.secondaryTextColor,
            prefetchedTickets: _tickets,
          ),
        ),
        const SizedBox(height: 28),
      ],
    );
  }
}
