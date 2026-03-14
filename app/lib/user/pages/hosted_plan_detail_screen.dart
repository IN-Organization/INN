import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/api_client.dart';

class HostedPlanDetailScreen extends StatelessWidget {
  final AppUser user;
  final String hostedPlanId;

  const HostedPlanDetailScreen({
    Key? key,
    required this.user,
    required this.hostedPlanId,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final planService = PlanService();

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
          'Plan details',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.cancel_outlined, color: textColor, size: 22),
            tooltip: 'Cancel plan',
            onPressed: () => _showCancelPlanDialog(
              context,
              hostedPlanId,
              planService,
            ),
          ),
        ],
      ),
      body: FutureBuilder<HostedPlan?>(
        future: planService.getHostedPlan(hostedPlanId),
        builder: (context, planSnap) {
          if (!planSnap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: innGreen),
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
                    if (bid != null && bid.isNotEmpty)
                      activityIdToBookingId[paId] = bid;
                  }
                }
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),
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
                                    borderRadius: BorderRadius.circular(8),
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
                    const SizedBox(height: 16),
                    Text(
                      template.description,
                      style: TextStyle(
                        fontSize: 14,
                        color: sub,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Activities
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
                          reservedPlanActivityIds.contains(activity.id);
                      // Only show "Booked" when backend explicitly says slot is taken (isAvailable === false).
                      final isBookedBySomeoneElse = activity.id != null &&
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
                        activity.endTime,
                      );
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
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
                            crossAxisAlignment: CrossAxisAlignment.start,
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
                                  activity.description!.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  activity.description!,
                                  style: TextStyle(fontSize: 13, color: sub),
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
                                    style: TextStyle(fontSize: 13, color: sub),
                                  ),
                                  if (activity.location.isNotEmpty) ...[
                                    const SizedBox(width: 12),
                                    Icon(Icons.place_rounded,
                                        size: 14, color: sub),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        activity.location,
                                        style:
                                            TextStyle(fontSize: 13, color: sub),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (isReservedByMe) ...[
                                Row(
                                  children: [
                                    Icon(Icons.check_circle_rounded,
                                        size: 18, color: innGreen),
                                    const SizedBox(width: 8),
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
                                    activityIdToBookingId[activity.id] !=
                                        null) ...[
                                  const SizedBox(height: 8),
                                  TextButton(
                                    onPressed: () => _cancelReservation(
                                      context,
                                      bookingId:
                                          activityIdToBookingId[activity.id]!,
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.red.shade700,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 12, vertical: 4),
                                    ),
                                    child: const Text('Cancel reservation'),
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
                                    onPressed: () =>
                                        _reserveSlot(context, activity.id!),
                                    style: TextButton.styleFrom(
                                      backgroundColor: innGreen,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                    child: const Text(
                                      'Reserve',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                )
                              else if (activity.needsReservation &&
                                  (activity.id == null || activity.id!.isEmpty))
                                Text(
                                  'Reservation not available',
                                  style: TextStyle(fontSize: 12, color: sub),
                                ),
                            ],
                          ),
                        ),
                      );
                    }),
                    const SizedBox(height: 24),
                    Divider(
                      height: 1,
                      color: isDark
                          ? const Color(0xFF2B2B2B)
                          : Colors.grey.shade200,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      plan.isPublic ? 'Who\'s joining' : 'Who\'s in',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    plan.isPublic
                        ? _PublicParticipantsList(
                            hostedPlanId: hostedPlanId,
                            hostUid: plan.hostUid,
                            isDark: isDark,
                            textColor: textColor,
                            sub: sub,
                          )
                        : _PrivateParticipantsList(
                            hostedPlanId: hostedPlanId,
                            hostUid: plan.hostUid,
                            currentUser: user,
                            isDark: isDark,
                            textColor: textColor,
                            sub: sub,
                          ),
                    const SizedBox(height: 32),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.mediumImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'Payment will be available soon. Your plan is saved.',
                            ),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: innGreen,
                          ),
                        );
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: innGreen,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Center(
                          child: Text(
                            'Confirm registration',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                        height: MediaQuery.of(context).padding.bottom + 24),
                  ],
                ),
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
      final start = DateTime.tryParse(scheduledStart);
      if (start != null) {
        final timeStr =
            '${start.day} ${_month(start.month)} ${start.year}, ${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
        if (scheduledEnd != null && scheduledEnd.isNotEmpty) {
          final end = DateTime.tryParse(scheduledEnd);
          if (end != null) {
            return '$timeStr – ${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
          }
        }
        return timeStr;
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

  void _reserveSlot(BuildContext context, String planActivityId) {
    HapticFeedback.mediumImpact();
    PlanService().createBooking(planActivityId).then((_) {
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
            builder: (_) => HostedPlanDetailScreen(
              user: user,
              hostedPlanId: hostedPlanId,
            ),
          ),
        );
      }
    }).catchError((e) {
      if (context.mounted) {
        if (e is ApiException) {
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
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Could not reserve: $e'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    });
  }

  Future<void> _cancelReservation(BuildContext context,
      {required String bookingId}) async {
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
            child: Text('Keep', style: TextStyle(color: innGreen)),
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
            builder: (_) => HostedPlanDetailScreen(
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
}

Future<void> _showCancelPlanDialog(
  BuildContext context,
  String hostedPlanId,
  PlanService planService,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cancel this plan?'),
      content: const Text(
        'This plan will be cancelled and removed from public view. You can\'t undo this.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: Text('Keep plan', style: TextStyle(color: innGreen)),
        ),
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(
            'Cancel plan',
            style: TextStyle(color: Colors.red.shade700),
          ),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await planService.cancelHostedPlan(hostedPlanId);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Plan cancelled'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
        ),
      );
      Navigator.of(context).pop();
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

class _PublicParticipantsList extends StatelessWidget {
  final String hostedPlanId;
  final String hostUid;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _PublicParticipantsList({
    required this.hostedPlanId,
    required this.hostUid,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final planService = PlanService();
    final friendService = FriendService();

    return StreamBuilder<List<PlanJoinRequest>>(
      stream: planService.streamJoinRequestsForPlan(hostedPlanId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: innGreen,
                ),
              ),
            ),
          );
        }
        final requests = snap.data!;
        final pending = requests.where((r) => r.status == 'pending').toList();
        final approved = requests.where((r) => r.status == 'approved').toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pending.isNotEmpty) ...[
              Text(
                'Pending requests',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: sub,
                ),
              ),
              const SizedBox(height: 6),
              ...pending.map((r) => _JoinRequestTile(
                    request: r,
                    planService: planService,
                    friendService: friendService,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                  )),
              const SizedBox(height: 16),
            ],
            if (approved.isNotEmpty) ...[
              Text(
                'Who\'s in',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: sub,
                ),
              ),
              const SizedBox(height: 6),
              ...approved.map((r) => _UserTile(
                    uid: r.requesterUid,
                    friendService: friendService,
                    label: 'In',
                    labelColor: innGreen,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                  )),
            ],
            if (approved.isEmpty && pending.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'No join requests yet.',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _JoinRequestTile extends StatelessWidget {
  final PlanJoinRequest request;
  final PlanService planService;
  final FriendService friendService;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _JoinRequestTile({
    required this.request,
    required this.planService,
    required this.friendService,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: friendService.getUserByUid(request.requesterUid),
      builder: (context, userSnap) {
        final u = userSnap.data;
        final name = u?.username ?? 'Someone';
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: innGreen.withOpacity(0.15),
                child: Text(
                  (name.isNotEmpty ? name[0] : '?').toUpperCase(),
                  style: const TextStyle(
                    color: innGreen,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await planService.approveJoinRequest(request.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Request approved'),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: innGreen,
                      ),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: innGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Approve'),
              ),
              TextButton(
                onPressed: () async {
                  await planService.rejectJoinRequest(request.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Request rejected'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: sub,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Reject'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PrivateParticipantsList extends StatelessWidget {
  final String hostedPlanId;
  final String hostUid;
  final AppUser currentUser;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _PrivateParticipantsList({
    required this.hostedPlanId,
    required this.hostUid,
    required this.currentUser,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final planService = PlanService();
    final friendService = FriendService();

    return StreamBuilder<List<PlanInvite>>(
      stream: planService.streamInvitesForPlan(hostedPlanId),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: innGreen,
                ),
              ),
            ),
          );
        }
        final invites = snap.data!;
        return Column(
          children: [
            _UserTile(
              uid: hostUid,
              friendService: friendService,
              label: 'Host',
              labelColor: innGreen,
              isDark: isDark,
              textColor: textColor,
              sub: sub,
            ),
            ...invites.map((inv) {
              String label;
              Color labelColor;
              if (inv.status == 'accepted') {
                label = 'In';
                labelColor = innGreen;
              } else if (inv.status == 'declined') {
                label = 'Out';
                labelColor =
                    isDark ? Colors.grey.shade500 : Colors.grey.shade600;
              } else {
                label = 'Pending';
                labelColor =
                    isDark ? Colors.grey.shade500 : Colors.grey.shade600;
              }
              return _UserTile(
                uid: inv.inviteeUid,
                friendService: friendService,
                label: label,
                labelColor: labelColor,
                isDark: isDark,
                textColor: textColor,
                sub: sub,
              );
            }),
          ],
        );
      },
    );
  }
}

class _UserTile extends StatelessWidget {
  final String uid;
  final FriendService friendService;
  final String label;
  final Color labelColor;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _UserTile({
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
