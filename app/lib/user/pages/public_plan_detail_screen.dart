import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';

/// Shown when user taps a plan from the Public Plans section (join flow).
class PublicPlanDetailScreen extends StatelessWidget {
  final AppUser user;
  final String hostedPlanId;

  const PublicPlanDetailScreen({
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
          if (!planSnap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: innGreen),
            );
          }
          final plan = planSnap.data!;
          final template = plan.template;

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
              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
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
                    if (template.description.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        template.description,
                        style: TextStyle(
                          fontSize: 14,
                          color: sub,
                          height: 1.4,
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'Activities',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ...template.activities.map((activity) {
                      final status = activity.bookingStatus?.toLowerCase();
                      final isReserved = status == 'pending' || status == 'confirmed';
                      // Show Reserve when activity has backend id and is not already reserved
                      final canReserve = !isReserved &&
                          (activity.id != null && activity.id!.isNotEmpty);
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
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Icon(Icons.schedule_rounded,
                                      size: 14, color: sub),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${activity.time}${activity.endTime.isNotEmpty ? ' – ${activity.endTime}' : ''}',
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
                                        style: TextStyle(
                                            fontSize: 13, color: sub),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (isReserved)
                                Row(
                                  children: [
                                    Icon(
                                      status == 'confirmed'
                                          ? Icons.check_circle_rounded
                                          : Icons.schedule_rounded,
                                      size: 18,
                                      color: innGreen,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      status == 'confirmed'
                                          ? 'Reserved (Confirmed)'
                                          : 'Reserved (Pending)',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: innGreen,
                                      ),
                                    ),
                                    const Spacer(),
                                    if (activity.bookingId != null &&
                                        activity.bookingId!.isNotEmpty)
                                      TextButton(
                                        onPressed: () => _cancelReservation(
                                          context,
                                          activity.bookingId!,
                                        ),
                                        child: Text(
                                          'Cancel',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.red.shade700,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                  ],
                                )
                              else if (canReserve)
                                SizedBox(
                                  width: double.infinity,
                                  child: TextButton(
                                    onPressed: () => _reserveActivity(
                                      context,
                                      hostedPlanId,
                                      activity.id!,
                                    ),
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
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
                    const SizedBox(height: 20),
                    Text(
                      'Who\'s in',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: textColor,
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
            Icon(Icons.star_rounded, color: innGreen, size: 22),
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
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: innGreen, size: 22),
            const SizedBox(width: 10),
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
            child: Center(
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

  Future<void> _reserveActivity(
      BuildContext context, String planId, String activityId) async {
    HapticFeedback.mediumImpact();
    try {
      await PlanService().reserveActivity(planId, activityId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reserved.'),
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
            content: Text('Could not reserve: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _cancelReservation(
      BuildContext context, String bookingId) async {
    HapticFeedback.mediumImpact();
    try {
      await PlanService().cancelReservation(bookingId);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reservation cancelled.'),
            behavior: SnackBarBehavior.floating,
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

class _WhoIsInList extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return StreamBuilder<List<PlanJoinRequest>>(
      stream: planService.streamJoinRequestsForPlan(hostedPlanId),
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
        final approved = requests.where((r) => r.status == 'approved').toList();
        final participantUids =
            [hostUid] + approved.map((r) => r.requesterUid).toList();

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
            final isHost = uid == hostUid;
            return _ParticipantTile(
              uid: uid,
              friendService: friendService,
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
