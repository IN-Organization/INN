import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/api_client.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/mixins/route_visible_poll_mixin.dart';

/// Shown when user taps a plan from the Public Plans section (join flow).
class PublicPlanDetailScreen extends StatelessWidget {
  final AppUser user;
  final String hostedPlanId;

  const PublicPlanDetailScreen({
    super.key,
    required this.user,
    required this.hostedPlanId,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final planService = PlanService();
    final friendService = FriendService();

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
          'Plan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
      body: FutureBuilder<HostedPlan?>(
        future: planService.getHostedPlan(hostedPlanId),
        builder: (context, planSnap) {
          if (planSnap.connectionState == ConnectionState.waiting &&
              !planSnap.hasData) {
            return const InnPlanDetailBodySkeleton();
          }
          if (planSnap.hasError ||
              !planSnap.hasData ||
              planSnap.data == null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Couldn\'t load this plan.',
                  style: TextStyle(color: sub),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final plan = planSnap.data!;
          final template = plan.template;

          return FutureBuilder<List<dynamic>>(
            future: planService.getMyBookings(),
            builder: (context, bookingsSnap) {
              final myBookings = bookingsSnap.data ?? [];
              final reservedPlanActivityIds = <String>{};
              final activityIdToBookingId = <String, String>{};
              for (final b in myBookings) {
                final m = Map<String, dynamic>.from(b as Map);
                final planId =
                    m['planId']?.toString() ?? m['plan_id']?.toString();
                if (planId == hostedPlanId) {
                  final paId = m['planActivityId']?.toString() ??
                      m['plan_activity_id']?.toString();
                  final bid =
                      m['id']?.toString() ?? m['booking_id']?.toString();
                  if (paId != null && paId.isNotEmpty) {
                    reservedPlanActivityIds.add(paId);
                    if (bid != null && bid.isNotEmpty) {
                      activityIdToBookingId[paId] = bid;
                    }
                  }
                }
              }

              return FutureBuilder<PlanJoinRequest?>(
                future: planService.getMyJoinRequest(
                  hostedPlanId: hostedPlanId,
                  requesterUid: user.uid,
                ),
                builder: (context, reqSnap) {
                  final myRequest = reqSnap.data;
                  final isHost = plan.hostUid == user.uid;
                  final isApproved = myRequest?.status == 'approved';
                  final isPending = myRequest?.status == 'pending';
                  final canJoin = !isHost && !isApproved && !isPending;

                  final horizontalPadding =
                      MediaQuery.of(context).size.width > 360 ? 24.0 : 16.0;
                  return FutureBuilder<AppUser?>(
                    future: friendService.getUserByUid(plan.hostUid),
                    builder: (context, hostSnap) {
                      final hostUser = hostSnap.data;

                      return SingleChildScrollView(
                        padding:
                            EdgeInsets.symmetric(horizontal: horizontalPadding),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 8),
                            // Host information
                            if (hostUser != null) ...[
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: hostUser.profilePhotoUrl != null &&
                                            hostUser.profilePhotoUrl!.isNotEmpty
                                        ? Image.network(
                                            hostUser.profilePhotoUrl!,
                                            width: 28,
                                            height: 28,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Container(
                                              width: 28,
                                              height: 28,
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? const Color(0xFF2A2A2A)
                                                    : Colors.grey.shade200,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                              ),
                                              child: Icon(Icons.person,
                                                  size: 16, color: sub),
                                            ),
                                          )
                                        : Container(
                                            width: 28,
                                            height: 28,
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? const Color(0xFF2A2A2A)
                                                  : Colors.grey.shade200,
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            child: Icon(Icons.person,
                                                size: 16, color: sub),
                                          ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    hostUser.username,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: sub,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                            ],
                            Text(
                              template.title,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (template.tags.isNotEmpty)
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: template.tags
                                    .take(4)
                                    .map((t) => Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: innGreen.withOpacity(0.1),
                                            borderRadius:
                                                BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            t,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: innGreen,
                                            ),
                                          ),
                                        ))
                                    .toList(),
                              ),
                            if (template.description.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Text(
                                template.description,
                                style: TextStyle(
                                    fontSize: 14, color: sub, height: 1.4),
                              ),
                            ],
                            const SizedBox(height: 20),
                            // People Joined Section
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 24),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'People Joined',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w700,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'People joining this plan',
                                    style: TextStyle(fontSize: 13, color: sub),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            _WhoIsInList(
                              hostedPlanId: hostedPlanId,
                              hostUid: plan.hostUid,
                              planService: planService,
                              friendService: friendService,
                              isDark: isDark,
                              textColor: textColor,
                              sub: sub,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Activities',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (template.activities.isEmpty)
                              _NoActivitiesEmptyState(
                                isDark: isDark,
                                textColor: textColor,
                                sub: sub,
                              )
                            else
                              ...template.activities.map((activity) {
                                final isReservedByMe = activity.id != null &&
                                    reservedPlanActivityIds
                                        .contains(activity.id);
                                // Only show "Booked" when backend explicitly says slot is taken (isAvailable === false).
                                // Do not use bookingStatus here — backend may send it for other reasons; trust isAvailable.
                                final isBookedBySomeoneElse =
                                    activity.id != null &&
                                        activity.needsReservation &&
                                        !isReservedByMe &&
                                        activity.isAvailable == false;
                                final canReserve = activity.needsReservation &&
                                    activity.id != null &&
                                    activity.id!.isNotEmpty &&
                                    !isReservedByMe &&
                                    !isBookedBySomeoneElse;
                                final timeLabel = _formatActivityTime(
                                    activity.scheduledStart,
                                    activity.scheduledEnd,
                                    activity.time,
                                    activity.endTime);
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: GestureDetector(
                                    onTap: () => _showActivityBottomSheet(
                                      context,
                                      activity: activity,
                                      isDark: isDark,
                                      textColor: textColor,
                                      sub: sub,
                                      friendService: friendService,
                                    ),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).cardColor,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: isDark
                                              ? const Color(0xFF2B2B2B)
                                              : Colors.grey.shade200,
                                        ),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            activity.name,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: textColor,
                                            ),
                                          ),
                                          if (activity.description != null &&
                                              activity
                                                  .description!.isNotEmpty) ...[
                                            const SizedBox(height: 4),
                                            Text(
                                              activity.description!,
                                              style: TextStyle(
                                                  fontSize: 13, color: sub),
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Icon(Icons.schedule_rounded,
                                                  size: 14, color: sub),
                                              const SizedBox(width: 6),
                                              Text(
                                                timeLabel,
                                                style: TextStyle(
                                                    fontSize: 13, color: sub),
                                              ),
                                              if (activity
                                                  .location.isNotEmpty) ...[
                                                const SizedBox(width: 12),
                                                Icon(Icons.place_rounded,
                                                    size: 14, color: sub),
                                                const SizedBox(width: 4),
                                                Expanded(
                                                  child: Text(
                                                    activity.location,
                                                    style: TextStyle(
                                                        fontSize: 13,
                                                        color: sub),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 10),
                                          GestureDetector(
                                            onTap: () =>
                                                _showActivityBottomSheet(
                                              context,
                                              activity: activity,
                                              isDark: isDark,
                                              textColor: textColor,
                                              sub: sub,
                                              friendService: friendService,
                                            ),
                                            child: const Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  Icons.storefront_outlined,
                                                  size: 16,
                                                  color: innGreen,
                                                ),
                                                SizedBox(width: 6),
                                                Text(
                                                  'View place details',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w700,
                                                    color: innGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          if (isReservedByMe) ...[
                                            const Row(
                                              children: [
                                                Icon(Icons.check_circle_rounded,
                                                    size: 18, color: innGreen),
                                                SizedBox(width: 8),
                                                Text(
                                                  'Reserved',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: innGreen,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (activity.id != null &&
                                                activityIdToBookingId[
                                                        activity.id] !=
                                                    null) ...[
                                              const SizedBox(height: 8),
                                              TextButton(
                                                onPressed: () =>
                                                    _cancelReservation(
                                                  context,
                                                  bookingId:
                                                      activityIdToBookingId[
                                                          activity.id]!,
                                                  user: user,
                                                  hostedPlanId: hostedPlanId,
                                                ),
                                                style: TextButton.styleFrom(
                                                  foregroundColor:
                                                      Colors.red.shade700,
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 12,
                                                      vertical: 4),
                                                ),
                                                child: const Text(
                                                    'Cancel reservation'),
                                              ),
                                            ],
                                          ] else if (isBookedBySomeoneElse)
                                            Row(
                                              children: [
                                                Icon(Icons.block_rounded,
                                                    size: 18, color: sub),
                                                const SizedBox(width: 8),
                                                Text(
                                                  'Booked',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w600,
                                                    color: sub,
                                                  ),
                                                ),
                                              ],
                                            )
                                          else if (canReserve)
                                            SizedBox(
                                              width: double.infinity,
                                              child: TextButton(
                                                onPressed: () => _reserveSlot(
                                                    context, activity.id!),
                                                style: TextButton.styleFrom(
                                                  backgroundColor: innGreen,
                                                  foregroundColor: Colors.white,
                                                  padding: const EdgeInsets
                                                      .symmetric(vertical: 10),
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            10),
                                                  ),
                                                ),
                                                child: const Text(
                                                  'Reserve',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                              ),
                                            )
                                          else if (activity.needsReservation &&
                                              (activity.id == null ||
                                                  activity.id!.isEmpty))
                                            Text(
                                              'Reservation not available',
                                              style: TextStyle(
                                                  fontSize: 12, color: sub),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            const SizedBox(height: 16),
                            Divider(
                              height: 1,
                              color: isDark
                                  ? const Color(0xFF2B2B2B)
                                  : Colors.grey.shade200,
                            ),
                            const SizedBox(height: 28),
                            _buildBottomAction(
                              context,
                              isHost: isHost,
                              isApproved: isApproved,
                              isPending: isPending,
                              canJoin: canJoin,
                              plan: plan,
                              textColor: textColor,
                              isDark: isDark,
                            ),
                            SizedBox(
                                height:
                                    MediaQuery.of(context).padding.bottom + 24),
                          ],
                        ),
                      );
                    },
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  static String _formatActivityTime(String? scheduledStart,
      String? scheduledEnd, String fallbackTime, String fallbackEndTime) {
    if (scheduledStart != null && scheduledStart.isNotEmpty) {
      final start = DateTime.tryParse(scheduledStart)?.toLocal();
      if (start != null) {
        final datePart =
            '${start.day} ${_month(start.month)} ${start.year}';
        if (fallbackTime.isNotEmpty) {
          if (fallbackEndTime.isNotEmpty) {
            return '$datePart, $fallbackTime – $fallbackEndTime';
          }
          return '$datePart, $fallbackTime';
        }
        final clock =
            '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
        if (scheduledEnd != null && scheduledEnd.isNotEmpty) {
          final end = DateTime.tryParse(scheduledEnd)?.toLocal();
          if (end != null) {
            return '$datePart, $clock – ${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
          }
        }
        return '$datePart, $clock';
      }
    }
    if (fallbackTime.isNotEmpty) {
      return fallbackEndTime.isNotEmpty
          ? '$fallbackTime – $fallbackEndTime'
          : fallbackTime;
    }
    return '—';
  }

  static String _month(int m) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[m - 1];
  }

  void _showActivityBottomSheet(
    BuildContext context, {
    required PlanActivity activity,
    required bool isDark,
    required Color textColor,
    required Color sub,
    required FriendService friendService,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.8,
          decoration: BoxDecoration(
            color: Theme.of(ctx).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey.shade700 : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: FutureBuilder<AppUser?>(
                    future: activity.vendorId != null &&
                            activity.vendorId!.isNotEmpty
                        ? friendService.getUserByUid(activity.vendorId!)
                        : Future.value(null),
                    builder: (context, vendorSnap) {
                      final vendor = vendorSnap.data;
                      final placeTitle = (vendor?.businessName != null &&
                              vendor!.businessName!.trim().isNotEmpty)
                          ? vendor.businessName!
                          : activity.name;
                      final capacity = vendor?.defaultCapacity;
                      final offerings = vendor?.offerings;
                      String budget = '';
                      if (offerings != null && offerings.isNotEmpty) {
                        final off = offerings.first;
                        final name = off['name'] ?? '';
                        final price = formatPriceNumber(off['price'] ?? 0);
                        budget = name.isNotEmpty
                            ? '$name - EGP $price'
                            : 'EGP $price';
                      } else {
                        final min = vendor?.priceRangeMin;
                        final max = vendor?.priceRangeMax;
                        if (min != null) {
                          if (max != null &&
                              formatPriceNumber(max) !=
                                  formatPriceNumber(min)) {
                            budget =
                                'EGP ${formatPriceNumber(min)} - EGP ${formatPriceNumber(max)}';
                          } else {
                            budget = 'EGP ${formatPriceNumber(min)}';
                          }
                        } else {
                          budget = 'EGP 120 - EGP 280';
                        }
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1) Image at top
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: double.infinity,
                              height: 210,
                              child: activity.imageUrl != null &&
                                      activity.imageUrl!.isNotEmpty
                                  ? Image.network(
                                      activity.imageUrl!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => Container(
                                        color: isDark
                                            ? const Color(0xFF252525)
                                            : Colors.grey.shade200,
                                        child: Icon(
                                          Icons.image_rounded,
                                          size: 36,
                                          color: Colors.grey.shade400,
                                        ),
                                      ),
                                    )
                                  : Container(
                                      color: isDark
                                          ? const Color(0xFF252525)
                                          : Colors.grey.shade200,
                                      child: Icon(
                                        Icons.image_rounded,
                                        size: 36,
                                        color: Colors.grey.shade400,
                                      ),
                                    ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          // 2) Place title
                          Text(
                            placeTitle,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 12),

                          // 3) Description
                          Text(
                            (activity.description != null &&
                                    activity.description!.trim().isNotEmpty)
                                ? activity.description!
                                : 'No description available.',
                            style: TextStyle(
                              fontSize: 14,
                              height: 1.5,
                              color: sub,
                            ),
                          ),
                          const SizedBox(height: 18),

                          // 4) Location
                          _infoRow(
                            icon: Icons.location_on_outlined,
                            label: 'Location',
                            value: activity.location.isNotEmpty
                                ? activity.location
                                : 'Not specified',
                            textColor: textColor,
                            sub: sub,
                          ),
                          const SizedBox(height: 12),

                          // 5) Capacity
                          _infoRow(
                            icon: Icons.people_outline_rounded,
                            label: 'Capacity',
                            value: capacity != null
                                ? 'Up to $capacity people'
                                : 'Up to 12 people',
                            textColor: textColor,
                            sub: sub,
                          ),
                          const SizedBox(height: 12),

                          // 6) Budget range
                          _infoRow(
                            icon: Icons.attach_money_rounded,
                            label: 'Budget Range',
                            value: budget,
                            textColor: textColor,
                            sub: sub,
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _infoRow({
    required IconData icon,
    required String label,
    required String value,
    required Color textColor,
    required Color sub,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: sub),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: sub,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14,
                  color: textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _reserveSlot(BuildContext context, String planActivityId) async {
    HapticFeedback.mediumImpact();
    try {
      await PlanService().createBooking(planActivityId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reserved!'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: innGreen,
          ),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PublicPlanDetailScreen(
              user: user,
              hostedPlanId: hostedPlanId,
            ),
          ),
        );
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.statusCode == 409
                  ? 'This slot is already reserved.'
                  : e.message,
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not reserve: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _cancelReservation(
    BuildContext context, {
    required String bookingId,
    required AppUser user,
    required String hostedPlanId,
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
            builder: (_) => PublicPlanDetailScreen(
              user: user,
              hostedPlanId: hostedPlanId,
            ),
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

  Widget _buildBottomAction(
    BuildContext context, {
    required bool isHost,
    required bool isApproved,
    required bool isPending,
    required bool canJoin,
    required HostedPlan plan,
    required Color textColor,
    required bool isDark,
  }) {
    if (isHost) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: 14,
          horizontal: MediaQuery.of(context).size.width > 360 ? 16 : 12,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
          ),
        ),
        child: Row(
          children: [
            const Icon(Icons.star_rounded, color: innGreen, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'You\'re hosting this plan',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    if (isApproved) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: 14,
          horizontal: MediaQuery.of(context).size.width > 360 ? 16 : 12,
        ),
        decoration: BoxDecoration(
          color: innGreen.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: innGreen.withOpacity(0.3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: innGreen, size: 22),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'You\'re in',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: innGreen,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    if (isPending) {
      return Container(
        width: double.infinity,
        padding: EdgeInsets.symmetric(
          vertical: 14,
          horizontal: MediaQuery.of(context).size.width > 360 ? 16 : 12,
        ),
        decoration: BoxDecoration(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.schedule_rounded,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Request sent. Waiting for host to confirm.',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                softWrap: true,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        return GestureDetector(
          onTap: () => _requestToJoin(context),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              vertical: 16,
              horizontal: constraints.maxWidth > 360 ? 24 : 16,
            ),
            decoration: BoxDecoration(
              color: innGreen,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Center(
              child: Text(
                'Request to join',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _requestToJoin(BuildContext context) async {
    HapticFeedback.mediumImpact();
    try {
      await PlanService().createJoinRequest(
        hostedPlanId: hostedPlanId,
        requesterUid: user.uid,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request sent. The host will confirm.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: innGreen,
          ),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => PublicPlanDetailScreen(
              user: user,
              hostedPlanId: hostedPlanId,
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not send request: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _NoActivitiesEmptyState extends StatelessWidget {
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _NoActivitiesEmptyState({
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_note_outlined,
                size: 22,
                color: innGreen.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No activities yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'There are no activities for this plan right now.',
              style: TextStyle(
                fontSize: 14,
                color: sub,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _WhoIsInList extends StatefulWidget {
  final String hostedPlanId;
  final String hostUid;
  final PlanService planService;
  final FriendService friendService;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _WhoIsInList({
    required this.hostedPlanId,
    required this.hostUid,
    required this.planService,
    required this.friendService,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  State<_WhoIsInList> createState() => _WhoIsInListState();
}

class _WhoIsInListState extends State<_WhoIsInList>
    with RouteAware, RouteVisiblePollMixin<_WhoIsInList> {
  late final Stream<List<PlanJoinRequest>> _joinStream;

  @override
  void initState() {
    super.initState();
    _joinStream = widget.planService.streamJoinRequestsForPlan(
      widget.hostedPlanId,
      shouldPoll: () => routePollVisible && mounted,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    subscribeRoutePollOnce();
  }

  @override
  void dispose() {
    disposeRoutePollSubscription();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textColor = widget.textColor;
    final sub = widget.sub;
    final isDark = widget.isDark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Who\'s In',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'People joining this plan',
                style: TextStyle(fontSize: 13, color: sub),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<PlanJoinRequest>>(
          stream: _joinStream,
          builder: (context, snap) {
            if (!snap.hasData) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Loading…',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              );
            }
            final requests = snap.data!;
            final approved =
                requests.where((r) => r.status == 'approved').toList();
            final participantUids =
                [widget.hostUid] + approved.map((r) => r.requesterUid).toList();

            if (participantUids.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'No one yet. Be the first to join!',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              );
            }

            return Column(
              children: participantUids.map((uid) {
                final isHost = uid == widget.hostUid;
                return _ParticipantTile(
                  uid: uid,
                  friendService: widget.friendService,
                  label: isHost ? 'Host' : 'In',
                  labelColor: isHost
                      ? innGreen
                      : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                  isDark: isDark,
                  textColor: textColor,
                  sub: sub,
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _ParticipantTile extends StatelessWidget {
  final String uid;
  final FriendService friendService;
  final String label;
  final Color labelColor;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _ParticipantTile({
    required this.uid,
    required this.friendService,
    required this.label,
    required this.labelColor,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: friendService.getUserByUid(uid),
      builder: (context, snap) {
        final u = snap.data;
        final name = u?.name ?? 'Unknown';
        final username = u?.username ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: innGreen,
                radius: 22,
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                    Text(
                      '@$username',
                      style: TextStyle(fontSize: 13, color: sub),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: labelColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: labelColor,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
