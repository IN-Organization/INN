import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:intl/intl.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Lists the current user's reservations (GET /api/users/me/bookings).
class MyReservationsScreen extends StatelessWidget {
  final AppUser user;

  const MyReservationsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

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
      body: FutureBuilder<List<dynamic>>(
        future: PlanService().getMyBookings(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const InnMyReservationsListSkeleton();
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Could not load reservations.',
                  style: TextStyle(color: sub),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final items = snap.data ?? [];
          if (items.isEmpty) {
            return Center(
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
            );
          }
          return ListView.separated(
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
              return Material(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (planId.isNotEmpty) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => PublicPlanDetailScreen(
                            user: user,
                            hostedPlanId: planId,
                          ),
                        ),
                      );
                    }
                  },
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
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
                            Text(
                              dateTimeStr,
                              style: const TextStyle(
                                fontSize: 13,
                                color: innGreen,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        if (bookingId.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: () => _cancelReservation(
                                context,
                                bookingId: bookingId,
                                user: user,
                              ),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.red.shade700,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 4),
                              ),
                              child: const Text('Cancel reservation'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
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

  /// Confirm and cancel a reservation (PATCH /api/bookings/:id), then refresh the list.
  static Future<void> _cancelReservation(
    BuildContext context, {
    required String bookingId,
    required AppUser user,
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
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => MyReservationsScreen(user: user),
          ),
        );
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
}
