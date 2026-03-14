import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';

class HostPlanPrivateFlowScreen extends StatefulWidget {
  final AppUser user;
  final PlanTemplate template;

  const HostPlanPrivateFlowScreen({
    Key? key,
    required this.user,
    required this.template,
  }) : super(key: key);

  @override
  State<HostPlanPrivateFlowScreen> createState() =>
      _HostPlanPrivateFlowScreenState();
}

class _HostPlanPrivateFlowScreenState extends State<HostPlanPrivateFlowScreen> {
  final PlanService _planService = PlanService();
  final FriendService _friendService = FriendService();

  int _step = 0;
  bool _withFriends = true;
  final Set<String> _selectedFriendIds = {};
  List<AppUser> _friends = [];
  bool _loadingFriends = true;
  String? _hostedPlanId;
  bool _isCreating = false;

  @override
  void initState() {
    super.initState();
    _loadFriends();
  }

  void _loadFriends() async {
    final uids = await _friendService.getFriends();
    final list = <AppUser>[];
    for (final uid in uids) {
      final u = await _friendService.getUserByUid(uid);
      if (u != null) list.add(u);
    }
    if (mounted) {
      setState(() {
        _friends = list;
        _loadingFriends = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    if (_hostedPlanId != null) {
      return _ChecklistView(
        user: widget.user,
        hostedPlanId: _hostedPlanId!,
        planTitle: widget.template.title,
        onDone: () {
          Navigator.of(context).popUntil((r) => r.isFirst);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Plan saved. Find it in My Plans.'),
              behavior: SnackBarBehavior.floating,
              backgroundColor: innGreen,
            ),
          );
        },
      );
    }

    if (_step == 0) {
      return _buildAloneOrFriendsStep(isDark, textColor, sub);
    }

    if (_step == 1 && _withFriends) {
      return _buildSelectFriendsStep(isDark, textColor, sub);
    }

    return _buildConfirmStep(isDark, textColor, sub);
  }

  Widget _buildAloneOrFriendsStep(bool isDark, Color textColor, Color sub) {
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
          'Who\'s in?',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w600, color: textColor),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),
            Text(
              'Host this plan just for you or invite friends.',
              style: TextStyle(fontSize: 14, color: sub),
            ),
            const SizedBox(height: 24),
            _OptionTile(
              icon: Icons.person_outline_rounded,
              title: 'Just me',
              subtitle: 'You\'re going alone.',
              selected: !_withFriends,
              isDark: isDark,
              textColor: textColor,
              sub: sub,
              onTap: () => setState(() => _withFriends = false),
            ),
            const SizedBox(height: 12),
            _OptionTile(
              icon: Icons.people_outline_rounded,
              title: 'With friends',
              subtitle: 'Invite people from your friends list.',
              selected: _withFriends,
              isDark: isDark,
              textColor: textColor,
              sub: sub,
              onTap: () => setState(() => _withFriends = true),
            ),
            const Spacer(),
            SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isCreating
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          if (_withFriends) {
                            setState(() => _step = 1);
                          } else {
                            _createAlone();
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: innGreen,
                    disabledBackgroundColor: Color.lerp(innGreen, Colors.black, 0.12),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(29),
                    ),
                  ),
                  child: _isCreating && !_withFriends
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(_withFriends ? 'Next' : 'Create plan'),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Future<void> _createAlone() async {
    setState(() => _isCreating = true);
    try {
      await _planService.createHostedPlan(
        hostUid: widget.user.uid,
        template: widget.template,
        isPublic: false,
      );
      if (mounted) {
        setState(() => _isCreating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Plan created. Find it in My Plans.'),
            behavior: SnackBarBehavior.floating,
            backgroundColor: innGreen,
          ),
        );
        Navigator.of(context).popUntil((r) => r.isFirst);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCreating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  Widget _buildSelectFriendsStep(bool isDark, Color textColor, Color sub) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => setState(() => _step = 0),
        ),
        title: Text(
          'Select friends',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w600, color: textColor),
        ),
      ),
      body: _loadingFriends
          ? const Center(child: CircularProgressIndicator(color: innGreen))
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  child: Text(
                    'Tap to select who to invite. They can accept or decline.',
                    style: TextStyle(fontSize: 13, color: sub),
                  ),
                ),
                Expanded(
                  child: _friends.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.person_add_rounded, size: 56,
                                    color: Colors.grey.shade300),
                                const SizedBox(height: 16),
                                Text(
                                  'No friends yet',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Add friends so you can invite them to your plans. Go to Community to find and add friends.',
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
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          itemCount: _friends.length,
                          itemBuilder: (context, i) {
                            final f = _friends[i];
                            final selected = _selectedFriendIds.contains(f.uid);
                            return ListTile(
                              leading: CircleAvatar(
                                backgroundColor: innGreen,
                                child: Text(
                                  f.name.isNotEmpty
                                      ? f.name[0].toUpperCase()
                                      : '?',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              title: Text(
                                f.name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: textColor,
                                ),
                              ),
                              subtitle: Text('@${f.username}',
                                  style: TextStyle(fontSize: 13, color: sub)),
                              trailing: Icon(
                                selected
                                    ? Icons.check_circle_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected
                                    ? innGreen
                                    : (isDark
                                        ? Colors.grey.shade600
                                        : Colors.grey.shade400),
                                size: 24,
                              ),
                              onTap: () {
                                setState(() {
                                  if (selected) {
                                    _selectedFriendIds.remove(f.uid);
                                  } else {
                                    _selectedFriendIds.add(f.uid);
                                  }
                                });
                              },
                            );
                          },
                        ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _selectedFriendIds.isEmpty || _isCreating
                            ? null
                            : () => _sendInvites(),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: innGreen,
                          disabledBackgroundColor: Color.lerp(innGreen, Colors.black, 0.12),
                          foregroundColor: Colors.white,
                          disabledForegroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(29),
                          ),
                        ),
                        child: _isCreating
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                'Send invites (${_selectedFriendIds.length})'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Future<void> _sendInvites() async {
    setState(() => _isCreating = true);
    try {
      final id = await _planService.createHostedPlan(
        hostUid: widget.user.uid,
        template: widget.template,
        isPublic: false,
        status: 'published',
      );
      await _planService.createInvites(
        hostedPlanId: id,
        inviterUid: widget.user.uid,
        inviteeUids: _selectedFriendIds.toList(),
      );
      if (mounted) {
        setState(() {
          _hostedPlanId = id;
          _isCreating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCreating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  Widget _buildConfirmStep(bool isDark, Color textColor, Color sub) {
    return const SizedBox.shrink();
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: selected
                      ? innGreen.withOpacity(0.15)
                      : (isDark ? Colors.grey.shade800 : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: selected ? innGreen : sub,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: textColor)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: TextStyle(fontSize: 13, color: sub)),
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check_circle_rounded,
                    color: innGreen, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChecklistView extends StatelessWidget {
  final AppUser user;
  final String hostedPlanId;
  final String planTitle;
  final VoidCallback onDone;

  const _ChecklistView({
    required this.user,
    required this.hostedPlanId,
    required this.planTitle,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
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
          'Who\'s in?',
          style: TextStyle(
              fontSize: 18, fontWeight: FontWeight.w600, color: textColor),
        ),
      ),
      body: StreamBuilder<List<PlanInvite>>(
        stream: planService.streamInvitesForPlan(hostedPlanId),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(
                child: CircularProgressIndicator(color: innGreen));
          }
          final invites = snap.data!;
          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            itemCount: invites.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Text(
                    'Invited friends. Tap "View plan" when ready.',
                    style: TextStyle(
                      fontSize: 13,
                      color:
                          isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                );
              }
              final inv = invites[i - 1];
              return _InviteTile(
                invite: inv,
                friendService: friendService,
                planService: planService,
                isDark: isDark,
                textColor: textColor,
              );
            },
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: ElevatedButton(
            onPressed: onDone,
            style: ElevatedButton.styleFrom(
              backgroundColor: innGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(29),
              ),
            ),
            child: const Text('View plan in My Plans'),
          ),
        ),
      ),
    );
  }
}

class _InviteTile extends StatelessWidget {
  final PlanInvite invite;
  final FriendService friendService;
  final PlanService planService;
  final bool isDark;
  final Color textColor;

  const _InviteTile({
    required this.invite,
    required this.friendService,
    required this.planService,
    required this.isDark,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<dynamic>(
      future: friendService.getUserByUid(invite.inviteeUid),
      builder: (context, snap) {
        final u = snap.data;
        final name = u?.name ?? 'Friend';
        final username = u?.username ?? '';
        final status = invite.status;
        Color statusColor;
        String statusText;
        if (status == 'accepted') {
          statusColor = innGreen;
          statusText = 'In';
        } else if (status == 'declined') {
          statusColor = Colors.grey;
          statusText = 'Out';
        } else {
          statusColor = isDark ? Colors.grey.shade500 : Colors.grey.shade600;
          statusText = 'Pending';
        }

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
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
                            : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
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
