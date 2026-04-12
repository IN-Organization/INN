import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:intl/intl.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Lists the current user's reservations (GET /api/users/me/bookings).
class MyReservationsScreen extends StatelessWidget {
  final AppUser user;

  const MyReservationsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'My reservations',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
      body: MyBookingsListView(user: user),
    );
  }
}

/// Activity reservations from the API — used on [MyReservationsScreen] and the My Bookings → Activities tab.
class MyBookingsListView extends StatefulWidget {
  final AppUser user;

  const MyBookingsListView({super.key, required this.user});

  @override
  State<MyBookingsListView> createState() => _MyBookingsListViewState();
}

class _MyBookingsListViewState extends State<MyBookingsListView> {
  late Future<List<dynamic>> _future;

  @override
  void initState() {
    super.initState();
    _future = PlanService().getMyBookings();
  }

  void _reload() {
    setState(() {
      _future = PlanService().getMyBookings();
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return RefreshIndicator(
      color: innGreen,
      onRefresh: () async {
        setState(() {
          _future = PlanService().getMyBookings();
        });
        await _future;
      },
      child: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.35,
                  child: const InnMyReservationsListSkeleton(),
                ),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.35,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load reservations.',
                        style: TextStyle(color: sub),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          final items = snap.data ?? [];
          if (items.isEmpty) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * 0.45,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.calendar_today_rounded,
                              size: 64, color: sub.withValues(alpha: 0.6)),
                          const SizedBox(height: 16),
                          Text(
                            'No reservations yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Reserve a slot from a public plan to see it here.',
                            style: TextStyle(fontSize: 14, color: sub),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          return ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final map = Map<String, dynamic>.from(items[index] as Map);
              final bookingId =
                  map['id']?.toString() ?? map['booking_id']?.toString() ?? '';
              final planId =
                  map['planId']?.toString() ?? map['plan_id']?.toString() ?? '';
              final planTitle = map['planTitle']?.toString() ??
                  map['plan_title']?.toString() ??
                  'Plan';
              final activityName = map['activityName']?.toString() ??
                  map['activity_name']?.toString() ??
                  'Activity';
              final start = map['scheduledStart'] ?? map['scheduled_start'];
              final end = map['scheduledEnd'] ?? map['scheduled_end'];
              final dateTimeStr = _formatBookingDateTime(start, end);
              // Prefer booking.vendor_id; backend also coalesces plan_activities.vendor_id for older rows.
              final vendorId = [
                map['vendorId'],
                map['vendor_id'],
              ].whereType<Object>().map((e) => e.toString().trim()).firstWhere(
                    (s) => s.isNotEmpty,
                    orElse: () => '',
                  );
              final activityLocation = map['activityLocation']?.toString() ??
                  map['activity_location']?.toString();
              final bookingCtx = BookingVendorSheetContext(
                planId: planId.isNotEmpty ? planId : null,
                planTitle: planTitle,
                activityName: activityName,
                activityLocation: activityLocation,
                reservationTimeLabel: dateTimeStr,
              );
              return Material(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        if (planId.isNotEmpty) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => PublicPlanDetailScreen(
                                user: widget.user,
                                hostedPlanId: planId,
                              ),
                            ),
                          );
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              planTitle,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              activityName,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.schedule_rounded,
                                    size: 16, color: innGreen),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    dateTimeStr,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: innGreen,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: Material(
                        color: innGreen.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            if (vendorId.isEmpty) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'No vendor is linked to this booking yet.',
                                  ),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                              return;
                            }
                            Navigator.of(context, rootNavigator: true).push(
                              MaterialPageRoute<void>(
                                builder: (_) => BookingVendorDetailScreen(
                                  currentUser: widget.user,
                                  vendorId: vendorId,
                                  bookingContext: bookingCtx,
                                ),
                              ),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 12),
                            child: Row(
                              children: [
                                Icon(Icons.storefront_outlined,
                                    size: 20,
                                    color: innGreen.withValues(alpha: 0.9)),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    vendorId.isEmpty
                                        ? 'Vendor unavailable'
                                        : 'Vendor profile',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                ),
                                Icon(Icons.chevron_right_rounded,
                                    color: sub.withValues(alpha: 0.8)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (bookingId.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: () => _confirmCancelBooking(
                              context,
                              bookingId: bookingId,
                              onSuccess: _reload,
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red.shade700,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 4),
                            ),
                            child: const Text('Cancel reservation'),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  static String _formatBookingDateTime(dynamic start, dynamic end) {
    if (start == null) return '—';
    final startDtRaw = start is String ? DateTime.tryParse(start) : null;
    final startDt = startDtRaw?.toLocal();
    if (startDt == null) return start.toString();
    final dateStr = DateFormat('d MMM yyyy').format(startDt);
    final timeStr = DateFormat('HH:mm').format(startDt);
    if (end != null) {
      final endDtRaw = end is String ? DateTime.tryParse(end) : null;
      final endDt = endDtRaw?.toLocal();
      if (endDt != null) {
        return '$dateStr, $timeStr – ${DateFormat('HH:mm').format(endDt)}';
      }
    }
    return '$dateStr, $timeStr';
  }
}

/// Confirm and cancel a reservation (PATCH /api/bookings/:id), then refresh the list.
Future<void> _confirmCancelBooking(
  BuildContext context, {
  required String bookingId,
  required VoidCallback onSuccess,
}) async {
  HapticFeedback.lightImpact();
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cancel reservation?'),
      content: const Text(
        'This slot will become available for others. You can\'t undo this.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('Keep', style: TextStyle(color: innGreen)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            'Cancel reservation',
            style: TextStyle(color: Colors.red.shade700),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await PlanService().cancelBooking(bookingId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reservation cancelled'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
        ),
      );
      onSuccess();
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not cancel: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}
