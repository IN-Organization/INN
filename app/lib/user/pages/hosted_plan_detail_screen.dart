import 'dart:async';

import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'dart:convert';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/mixins/route_visible_poll_mixin.dart';

/// Activities with vendor check-in complete are shown last; order otherwise preserved.
List<PlanActivity> _hostedDetailActivitiesDisplayOrder(
    List<PlanActivity> activities) {
  bool vendorCompleted(PlanActivity a) {
    if (a.vendorId == null || a.vendorId!.isEmpty) return false;
    if (!a.needsReservation) return false;
    final t = a.reservationBookingCheckedInAt?.trim() ?? '';
    return t.isNotEmpty;
  }

  final entries = activities.asMap().entries.toList();
  entries.sort((a, b) {
    final ca = vendorCompleted(a.value);
    final cb = vendorCompleted(b.value);
    if (ca != cb) {
      return ca ? 1 : -1;
    }
    return a.key.compareTo(b.key);
  });
  return entries.map((e) => e.value).toList();
}

/// Hosted plan detail already polls the plan JSON; invites/join streams use the same
/// default (30s) elsewhere, but here we stretch intervals to avoid triple DB hits.
const Duration _kHostedDetailPlanPoll = Duration(seconds: 90);
const Duration _kHostedDetailParticipantsPoll = Duration(seconds: 90);

const double _kHostedDetailBodyTopGap = 44;

/// Grayscale matrix (luminance) for completed vendor row image.
const List<double> _kVendorCompletedGreyscaleMatrix = <double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
];

class HostedPlanDetailScreen extends StatefulWidget {
  final AppUser user;
  final String hostedPlanId;

  const HostedPlanDetailScreen({
    super.key,
    required this.user,
    required this.hostedPlanId,
  });

  @override
  State<HostedPlanDetailScreen> createState() => _HostedPlanDetailScreenState();
}

class _HostedPlanDetailScreenState extends State<HostedPlanDetailScreen>
    with RouteAware, RouteVisiblePollMixin<HostedPlanDetailScreen>, WidgetsBindingObserver {
  final PlanService _planService = PlanService();
  HostedPlan? _plan;
  Object? _loadError;
  bool _loading = true;
  bool _planLoadInFlight = false;
  Timer? _pollTimer;
  DateTime? _lastForegroundPlanRefresh;
  /// True after [PlanService.beginHostedPlanDetailOverlay] ran (post-frame).
  bool _myPlansOverlayRegistered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Defer so we don't cancel/restart the My Plans poller during the same frame as
    // [Navigator.push] (avoids races / instability when opening from My Plans).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      PlanService.beginHostedPlanDetailOverlay();
      _myPlansOverlayRegistered = true;
    });
    _loadPlan();
    _pollTimer = Timer.periodic(_kHostedDetailPlanPoll, (_) {
      if (routePollVisible && mounted) {
        _loadPlan(silent: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    if (!routePollVisible || !mounted) return;
    final now = DateTime.now();
    if (_lastForegroundPlanRefresh != null &&
        now.difference(_lastForegroundPlanRefresh!) < const Duration(seconds: 12)) {
      return;
    }
    _lastForegroundPlanRefresh = now;
    _loadPlan(silent: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    subscribeRoutePollOnce();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    if (_myPlansOverlayRegistered) {
      PlanService.endHostedPlanDetailOverlay();
    }
    disposeRoutePollSubscription();
    super.dispose();
  }

  Future<void> _loadPlan({bool silent = false}) async {
    if (_planLoadInFlight) return;
    _planLoadInFlight = true;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final p = await _planService.getHostedPlan(widget.hostedPlanId);
      if (!mounted) return;
      setState(() {
        if (p != null || !silent) {
          _plan = p;
          _loadError = p == null ? 'missing' : null;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silent) _loadError = e;
        _loading = false;
      });
    } finally {
      _planLoadInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final topInset = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          RefreshIndicator(
            onRefresh: () => _loadPlan(silent: true),
            child: () {
              final plan = _plan;
              if (_loading && plan == null) {
                return InnPlanDetailBodySkeleton(
                  contentPadding: EdgeInsets.fromLTRB(24, topInset + _kHostedDetailBodyTopGap, 24, 0),
                  leadingScrollGap: 0,
                );
              }
              if (plan != null) {
                return _buildPlanBody(
                  context,
                  plan,
                  isDark,
                  textColor,
                  sub,
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(24, topInset + 56, 24, 24),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.3,
                    child: Center(
                      child: Text(
                        'Couldn\'t load this plan.',
                        style: TextStyle(color: sub),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              );
            }(),
          ),
          Positioned(
            top: topInset,
            left: 0,
            child: IconButton(
              icon: Icon(Icons.chevron_left_rounded, color: textColor, size: 32),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanBody(
    BuildContext context,
    HostedPlan plan,
    bool isDark,
    Color textColor,
    Color sub,
  ) {
    final template = plan.template;
    final displayActivities =
        _hostedDetailActivitiesDisplayOrder(template.activities);
    final completed = plan.status.toLowerCase() == 'completed';

    final topInset = MediaQuery.of(context).padding.top;
    return SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(24, topInset + _kHostedDetailBodyTopGap, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (completed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 12, horizontal: 14),
                      decoration: BoxDecoration(
                        color: innGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle_rounded,
                              color: innGreen, size: 24),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Plan completed',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: innGreen,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Reservation QR Ticket Placeholder
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 24),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Scan to Check-in',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: sub),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.qr_code_2_rounded, size: 140, color: Colors.black87),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '#INN-8472-X',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 2.0,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 20),
                        _DashedLine(color: sub.withValues(alpha: 0.5), dashWidth: 6, height: 1.5),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
                ),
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
                                color: innGreen.withValues(alpha: 0.1),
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
                const SizedBox(height: 20),
                // Activities
                Text(
                  'Activities',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 10),
                if (template.activities.isEmpty)
                  _NoActivitiesEmptyState(
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                  )
                else
                  ...displayActivities.asMap().entries.map((entry) {
                    final index = entry.key;
                    final activity = entry.value;
                    final timeLabel = _formatActivityTime(
                      activity.scheduledStart,
                      activity.scheduledEnd,
                      activity.time,
                      activity.endTime,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Time + description only (vendor row shows venue name)
                              if (timeLabel.isNotEmpty &&
                                      timeLabel != '—' ||
                                  (activity.description != null &&
                                      activity.description!.trim().isNotEmpty &&
                                      activity.description!.trim().toLowerCase() !=
                                          activity.name.trim().toLowerCase()))
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (timeLabel.isNotEmpty &&
                                        timeLabel != '—')
                                      Text(
                                        timeLabel,
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: sub,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    if (activity.description != null &&
                                        activity.description!.trim().isNotEmpty &&
                                        activity.description!.trim().toLowerCase() !=
                                            activity.name.trim().toLowerCase()) ...[
                                      if (timeLabel.isNotEmpty &&
                                          timeLabel != '—')
                                        const SizedBox(height: 4),
                                      Text(
                                        activity.description!,
                                        style: TextStyle(
                                            fontSize: 13, color: sub),
                                      ),
                                    ],
                                  ],
                                ),
                              // Chosen vendor row
                              if (activity.vendorId != null &&
                                  activity.vendorId!.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _ChosenVendorRow(
                                  vendorId: activity.vendorId!,
                                  vendorCheckInComplete: activity.needsReservation &&
                                      (activity.reservationBookingCheckedInAt !=
                                              null &&
                                          activity.reservationBookingCheckedInAt!
                                              .trim()
                                              .isNotEmpty),
                                  isDark: isDark,
                                  textColor: textColor,
                                  sub: sub,
                                ),
                              ] else ...[
                                // No vendor chosen — subtle note
                                Padding(
                                  padding:
                                      const EdgeInsets.only(top: 14, bottom: 4),
                                  child: Row(
                                    children: [
                                      Icon(Icons.store_outlined,
                                          size: 14, color: sub),
                                      const SizedBox(width: 6),
                                      Text(
                                        'No venue selected',
                                        style: TextStyle(
                                            fontSize: 12, color: sub),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (index < displayActivities.length - 1)
                          Divider(
                            height: 32,
                            thickness: 1,
                            color: isDark ? Colors.grey.shade800 : Colors.grey.shade300,
                          ),
                      ],
                    );
                  }),
                const SizedBox(height: 20),
                Divider(
                  height: 1,
                  color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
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
                        hostedPlanId: widget.hostedPlanId,
                        hostUid: plan.hostUid,
                        isDark: isDark,
                        textColor: textColor,
                        sub: sub,
                      )
                    : _PrivateParticipantsList(
                        hostedPlanId: widget.hostedPlanId,
                        hostUid: plan.hostUid,
                        currentUser: widget.user,
                        isDark: isDark,
                        textColor: textColor,
                        sub: sub,
                      ),
                SizedBox(height: MediaQuery.of(context).padding.bottom + 32),
              ],
            ),
          );
  }

  String _formatActivityTime(String? scheduledStart,
      String? scheduledEnd, String fallbackTime, String fallbackEndTime) {
    if (scheduledStart != null && scheduledStart.isNotEmpty) {
      final start = DateTime.tryParse(scheduledStart)?.toLocal();
      if (start != null) {
        final datePart =
            '${start.day} ${_month(start.month)} ${start.year}';
        // Prefer wall times from plan template (what host saw in Pick vendor) so QR
        // matches the slot chips; date still comes from the stored instant.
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
                color: innGreen.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_note_outlined,
                size: 22,
                color: innGreen.withValues(alpha: 0.7),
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

class _PublicParticipantsList extends StatefulWidget {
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
  State<_PublicParticipantsList> createState() =>
      _PublicParticipantsListState();
}

class _PublicParticipantsListState extends State<_PublicParticipantsList>
    with RouteAware, RouteVisiblePollMixin<_PublicParticipantsList> {
  late final PlanService _planService = PlanService();
  late final FriendService _friendService = FriendService();
  late final Stream<List<PlanJoinRequest>> _joinStream;

  @override
  void initState() {
    super.initState();
    _joinStream = _planService.streamJoinRequestsForPlan(
      widget.hostedPlanId,
      shouldPoll: () => routePollVisible && mounted,
      pollInterval: _kHostedDetailParticipantsPoll,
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
    return StreamBuilder<List<PlanJoinRequest>>(
      stream: _joinStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Could not load join requests.',
              style: TextStyle(fontSize: 13, color: widget.sub),
            ),
          );
        }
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
        final sub = widget.sub;
        final isDark = widget.isDark;
        final textColor = widget.textColor;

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
                    planService: _planService,
                    friendService: _friendService,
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
                    friendService: _friendService,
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
    return FutureBuilder<AppUser?>(
      future: friendService.getUserByUidMemo(request.requesterUid),
      builder: (context, userSnap) {
        final u = userSnap.data;
        final name = u != null && u.name.isNotEmpty ? u.name : (u?.username ?? 'Unknown');
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: innGreen.withValues(alpha: 0.15),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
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

class _PrivateParticipantsList extends StatefulWidget {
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
  State<_PrivateParticipantsList> createState() =>
      _PrivateParticipantsListState();
}

class _PrivateParticipantsListState extends State<_PrivateParticipantsList>
    with RouteAware, RouteVisiblePollMixin<_PrivateParticipantsList> {
  late final PlanService _planService = PlanService();
  late final FriendService _friendService = FriendService();
  late final Stream<List<PlanInvite>> _inviteStream;

  @override
  void initState() {
    super.initState();
    _inviteStream = _planService.streamInvitesForPlan(
      widget.hostedPlanId,
      shouldPoll: () => routePollVisible && mounted,
      pollInterval: _kHostedDetailParticipantsPoll,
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
    return StreamBuilder<List<PlanInvite>>(
      stream: _inviteStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Could not load invites.',
              style: TextStyle(fontSize: 13, color: widget.sub),
            ),
          );
        }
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
        final isDark = widget.isDark;
        final textColor = widget.textColor;
        final sub = widget.sub;
        return Column(
          children: [
            _UserTile(
              uid: widget.hostUid,
              friendService: _friendService,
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
                friendService: _friendService,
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
    return FutureBuilder<AppUser?>(
      future: friendService.getUserByUidMemo(uid),
      builder: (context, snap) {
        final u = snap.data;
        final name = u != null && u.name.isNotEmpty ? u.name : (u?.username ?? 'Unknown');
        final username = u?.username ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(vertical: 10),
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
                    if (username.isNotEmpty && username != name)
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
                  color: labelColor.withValues(alpha: 0.12),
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

// ── Chosen Vendor Row ───────────────────────────────────────────────────

class _ChosenVendorRow extends StatelessWidget {
  final String vendorId;
  final bool vendorCheckInComplete;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _ChosenVendorRow({
    required this.vendorId,
    this.vendorCheckInComplete = false,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: InnApiService().getVendorByIdMemo(vendorId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
                ),
                const SizedBox(width: 8),
                Text('Loading venue...', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }

        if (snap.hasError || !snap.hasData || snap.data == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 14, color: Colors.orange.shade400),
                const SizedBox(width: 6),
                Text('Venue info unavailable', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }

        final rawVendor = snap.data;
        if (rawVendor is! Map) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 14, color: Colors.orange.shade400),
                const SizedBox(width: 6),
                Text('Venue info unavailable', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }
        final vendor = Map<String, dynamic>.from(rawVendor as Map);
        final name = (vendor['businessName'] ?? vendor['business_name'] ?? vendor['name'] ?? 'Vendor').toString();
        final imageUrl = (vendor['profilePhotoUrl'] ?? vendor['profile_photo_url'] ?? vendor['coverPhotoUrl'] ?? vendor['cover_photo_url'] ?? '').toString();
        final location = (vendor['location'] ?? '').toString();
        final locationLink = (vendor['locationLink'] ?? vendor['location_link'] ?? '').toString().trim();

        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: _vendorImage(
                    imageUrl,
                    isDark,
                    desaturated: vendorCheckInComplete,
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
                        fontWeight: FontWeight.w700,
                        color:
                            vendorCheckInComplete ? sub : textColor,
                        decoration: vendorCheckInComplete
                            ? TextDecoration.lineThrough
                            : null,
                        decorationColor: sub,
                        decorationThickness: 1.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (location.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.place_rounded,
                              size: 12,
                              color: vendorCheckInComplete
                                  ? sub.withValues(alpha: 0.65)
                                  : sub,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              location,
                              style: TextStyle(
                                fontSize: 12,
                                color: vendorCheckInComplete
                                    ? sub.withValues(alpha: 0.65)
                                    : sub,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Opacity(
                opacity: vendorCheckInComplete ? 0.45 : 1,
                child: GestureDetector(
                  onTap: () async {
                    await _ChosenVendorRow.openDirections(
                      locationLabel: location,
                      locationLink: locationLink,
                    );
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.1)
                          : Colors.black.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Icon(
                      Icons.directions_rounded,
                      color: isDark ? Colors.white : Colors.black87,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Prefer admin/vendor-configured [locationLink] (Maps URL); else search by area label.
  static Future<void> openDirections({
    required String locationLabel,
    required String locationLink,
  }) async {
    if (locationLink.isNotEmpty) {
      var uri = Uri.tryParse(locationLink);
      if (uri != null && !uri.hasScheme && locationLink.contains('.')) {
        uri = Uri.parse(
          locationLink.startsWith('//')
              ? 'https:$locationLink'
              : 'https://$locationLink',
        );
      }
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }
    if (locationLabel.isNotEmpty) {
      final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(locationLabel)}',
      );
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    }
  }

  static Widget _vendorImage(
    String url,
    bool isDark, {
    bool desaturated = false,
  }) {
    final placeholder = Container(
      color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
      child: Icon(Icons.store_outlined, size: 16, color: Colors.grey.shade400),
    );
    Widget child;
    if (url.isEmpty) {
      child = placeholder;
    } else if (url.startsWith('data:image')) {
      try {
        final b64 = url.contains(',') ? url.split(',').last : url;
        child = Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
        );
      } catch (_) {
        child = placeholder;
      }
    } else {
      child = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    if (desaturated) {
      child = ColorFiltered(
        colorFilter: const ColorFilter.matrix(_kVendorCompletedGreyscaleMatrix),
        child: Opacity(opacity: 0.55, child: child),
      );
    }
    return child;
  }
}

class _DashedLine extends StatelessWidget {
  final double height;
  final Color color;
  final double dashWidth;

  const _DashedLine({
    this.height = 1,
    this.color = Colors.black,
    this.dashWidth = 4.0,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color),
              ),
            );
          }),
        );
      },
    );
  }
}
