import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/my_reservations_screen.dart';
import 'package:app/user/utils/past_reservation_filters.dart';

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
  }

  Future<int> _loadActiveCount() async {
    final rows = await PlanService().getMyBookings(preferOfflineFirst: true);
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
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: MyBookingsListView(
                        user: widget.user,
                        onlyActiveTickets: true,
                        embedded: true,
                      ),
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
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _openBottomSheet,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: innGreen.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.confirmation_number_outlined,
                  color: innGreen,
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
