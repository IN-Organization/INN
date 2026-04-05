import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/mixins/route_visible_poll_mixin.dart';

class HostPlanPublicFlowScreen extends StatefulWidget {
  final AppUser user;
  final PlanTemplate template;

  const HostPlanPublicFlowScreen({
    super.key,
    required this.user,
    required this.template,
  });

  @override
  State<HostPlanPublicFlowScreen> createState() =>
      _HostPlanPublicFlowScreenState();
}

class _HostPlanPublicFlowScreenState extends State<HostPlanPublicFlowScreen> {
  final PlanService _planService = PlanService();

  int _step = 0;
  int _maxPeople = 6;
  String? _scheduledDate;
  Map<String, String>? _activityTimes;
  String? _hostedPlanId;
  bool _isPublishing = false;

  bool get _hasTimeActivities =>
      widget.template.activities.any((a) => a.needsReservation);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    if (_hostedPlanId != null) {
      return _JoinRequestsView(
        user: widget.user,
        hostedPlanId: _hostedPlanId!,
        planTitle: widget.template.title,
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 100,
        leading: Padding(
          padding: const EdgeInsets.only(top: 44, left: 8),
          child: IconButton(
            icon: Icon(Icons.chevron_left_rounded, color: textColor, size: 32),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _step == 0
                      ? 'Activity times'
                      : _step == 1
                          ? 'Group size'
                          : 'Publish',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _step == 0
                      ? 'Set the time for each activity in your plan.'
                      : _step == 1
                          ? 'Choose how many people can join.'
                          : 'Review and publish your plan.',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: _step == 0 && _hasTimeActivities
                  ? _buildTimeStep(isDark, textColor, sub)
                  : _step == 0
                      ? _buildSkipToMaxPeople()
                      : _step == 1
                          ? _buildMaxPeopleStep(isDark, textColor, sub)
                          : _buildPublishStep(isDark, textColor, sub),
            ),
          ),
          _buildBottomButton(isDark, textColor),
        ],
      ),
    );
  }

  Widget _buildSkipToMaxPeople() {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Text(
        'This plan doesn\'t need time slots. Set how many people can join.',
        style: TextStyle(
          fontSize: 14,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.grey.shade400
              : Colors.grey.shade600,
        ),
      ),
    );
  }

  Widget _buildTimeStep(bool isDark, Color textColor, Color sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          'Pick a date and times for activities that need reservation.',
          style: TextStyle(fontSize: 14, color: sub, height: 1.4),
        ),
        const SizedBox(height: 20),
        ...widget.template.activities.where((a) => a.needsReservation).map((a) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.name,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  decoration: InputDecoration(
                    hintText: 'e.g. ${a.time}',
                    hintStyle: TextStyle(color: sub, fontSize: 14),
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                  ),
                  onChanged: (v) {
                    setState(() {
                      _activityTimes ??= {};
                      _activityTimes![a.name] = v;
                    });
                  },
                ),
              ],
            ),
          );
        }),
        if (widget.template.activities.every((a) => !a.needsReservation))
          const SizedBox.shrink()
        else
          const SizedBox(height: 16),
        Text(
          'Date for the plan',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          decoration: InputDecoration(
            hintText: 'e.g. Sat, Mar 15',
            hintStyle: TextStyle(color: sub, fontSize: 14),
            filled: true,
            fillColor: Theme.of(context).cardColor,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (v) =>
              setState(() => _scheduledDate = v.isEmpty ? null : v),
        ),
      ],
    );
  }

  Widget _buildMaxPeopleStep(bool isDark, Color textColor, Color sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          'Maximum number of people (including you).',
          style: TextStyle(fontSize: 14, color: sub),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            _NumberChip(
              value: 2,
              selected: _maxPeople == 2,
              onTap: () => setState(() => _maxPeople = 2),
            ),
            const SizedBox(width: 10),
            _NumberChip(
              value: 4,
              selected: _maxPeople == 4,
              onTap: () => setState(() => _maxPeople = 4),
            ),
            const SizedBox(width: 10),
            _NumberChip(
              value: 6,
              selected: _maxPeople == 6,
              onTap: () => setState(() => _maxPeople = 6),
            ),
            const SizedBox(width: 10),
            _NumberChip(
              value: 10,
              selected: _maxPeople == 10,
              onTap: () => setState(() => _maxPeople = 10),
            ),
            const SizedBox(width: 10),
            _NumberChip(
              value: 20,
              selected: _maxPeople == 20,
              onTap: () => setState(() => _maxPeople = 20),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPublishStep(bool isDark, Color textColor, Color sub) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Text(
          'Your plan will be visible to everyone. People can request to join; you approve or reject.',
          style: TextStyle(fontSize: 14, color: sub, height: 1.45),
        ),
      ],
    );
  }

  Widget _buildBottomButton(bool isDark, Color textColor) {
    String label;
    if (_step == 0 && _hasTimeActivities) {
      label = 'Next';
    } else if (_step == 0) {
      label = 'Next';
    } else if (_step == 1) {
      label = 'Next';
    } else {
      label = 'Publish';
    }

    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom + 14,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
          ),
        ),
      ),
      child: GestureDetector(
        onTap: _isPublishing ? null : _onNextOrPublish,
        child: Container(
          width: double.infinity,
          height: 54,
          decoration: BoxDecoration(
            color: _isPublishing
                ? (isDark ? Colors.grey.shade800 : Colors.grey.shade300)
                : innGreen,
            borderRadius: BorderRadius.circular(29),
          ),
          child: Center(
            child: _isPublishing
                ? SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isDark ? Colors.grey.shade400 : Colors.white,
                    ),
                  )
                : Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _onNextOrPublish() {
    if (_step == 0) {
      setState(() => _step = 1);
    } else if (_step == 1) {
      setState(() => _step = 2);
    } else {
      _publish();
    }
  }

  Future<void> _publish() async {
    setState(() => _isPublishing = true);
    try {
      final id = await _planService.createHostedPlan(
        hostUid: widget.user.uid,
        template: widget.template,
        isPublic: true,
        maxParticipants: _maxPeople,
        scheduledDate: _scheduledDate,
        activityTimes: _activityTimes,
      );
      if (mounted) {
        setState(() {
          _hostedPlanId = id;
          _isPublishing = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Plan published. Others can request to join.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: innGreen,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isPublishing = false);
        final msg = e is ApiException && e.statusCode == 409
            ? e.message
            : 'Could not publish: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

// Helper widgets and classes
class _NumberChip extends StatelessWidget {
  final int value;
  final bool selected;
  final VoidCallback onTap;

  const _NumberChip({
    required this.value,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: selected
              ? innGreen
              : (Theme.of(context).brightness == Brightness.dark
                  ? const Color(0xFF252525)
                  : Colors.grey.shade100),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$value',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : null,
          ),
        ),
      ),
    );
  }
}

class _JoinRequestsView extends StatefulWidget {
  final AppUser user;
  final String hostedPlanId;
  final String planTitle;

  const _JoinRequestsView({
    required this.user,
    required this.hostedPlanId,
    required this.planTitle,
  });

  @override
  State<_JoinRequestsView> createState() => _JoinRequestsViewState();
}

class _JoinRequestsViewState extends State<_JoinRequestsView>
    with RouteAware, RouteVisiblePollMixin<_JoinRequestsView> {
  late final PlanService _planService = PlanService();
  late final FriendService _friendService = FriendService();
  late final Stream<List<PlanJoinRequest>> _joinStream;

  @override
  void initState() {
    super.initState();
    _joinStream = _planService.streamJoinRequestsForPlan(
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 100,
        leading: Padding(
          padding: const EdgeInsets.only(top: 44, left: 8),
          child: IconButton(
            icon: Icon(Icons.chevron_left_rounded,
                color: Theme.of(context).textTheme.bodyLarge?.color, size: 32),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Join requests',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Review and manage people who want to join.',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<List<PlanJoinRequest>>(
              stream: _joinStream,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(
                      child: CircularProgressIndicator(color: innGreen));
                }
                final list = snap.data!;

                if (list.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person_add_alt_1_outlined,
                            size: 48,
                            color: isDark
                                ? Colors.grey.shade600
                                : Colors.grey.shade400,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'No join requests yet',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'When someone requests to join, they\'ll show up here.',
                            style: TextStyle(
                                fontSize: 13,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final r = list[i];
                    return FutureBuilder(
                      future: _friendService.getUserByUid(r.requesterUid),
                      builder: (context, userSnap) {
                        final u = userSnap.data;
                        final name = u?.name ?? 'Unknown';
                        final username = u?.username ?? '';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: innGreen,
                                child: Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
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
                                      style: TextStyle(
                                          fontSize: 13,
                                          color: isDark
                                              ? Colors.grey.shade400
                                              : Colors.grey.shade600),
                                    ),
                                  ],
                                ),
                              ),
                              if (r.status == 'pending') ...[
                                TextButton(
                                  onPressed: () async {
                                    await _planService.rejectJoinRequest(r.id);
                                  },
                                  child: Text('Delete',
                                      style: TextStyle(
                                          color: Colors.grey.shade600,
                                          fontSize: 13)),
                                ),
                                const SizedBox(width: 4),
                                TextButton(
                                  onPressed: () async {
                                    await _planService.approveJoinRequest(r.id);
                                  },
                                  style: TextButton.styleFrom(
                                    backgroundColor: innGreen,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: const Text('Confirm',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600)),
                                ),
                              ] else
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: r.status == 'approved'
                                        ? innGreen.withValues(alpha: 0.1)
                                        : Colors.grey.withValues(alpha: 0.1),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    r.status == 'approved' ? 'In' : 'Rejected',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: r.status == 'approved'
                                          ? innGreen
                                          : Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: GestureDetector(
            onTap: () {
              Navigator.of(context).popUntil((r) => r.isFirst);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Plan saved. Find it in My Plans.'),
                  behavior: SnackBarBehavior.floating,
                  backgroundColor: innGreen,
                ),
              );
            },
            child: Container(
              height: 54,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(29),
                border: Border.all(
                  color:
                      isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
                ),
              ),
              child: Center(
                child: Text(
                  'Done – view in My Plans',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
