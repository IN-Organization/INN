import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';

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
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: innGreen),
            );
          }
          final plan = snap.data!;
          final template = plan.template;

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
                if (template.activities.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text(
                    'Activities',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...template.activities.map((activity) => Padding(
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
                                    Icon(Icons.place_rounded, size: 14, color: sub),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        activity.location,
                                        style: TextStyle(fontSize: 13, color: sub),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      )),
                ],
                const SizedBox(height: 24),
                Divider(
                  height: 1,
                  color:
                      isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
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
                        content: const Text('Your plan is saved.'),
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
                SizedBox(height: MediaQuery.of(context).padding.bottom + 24),
              ],
            ),
          );
        },
      ),
    );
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
