import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/host_flow_title_style.dart';
import 'package:app/user/pages/host_flow_primary_button.dart';
import 'package:app/mixins/route_visible_poll_mixin.dart';

class HostPlanPrivateFlowScreen extends StatefulWidget {
  final AppUser user;
  final PlanTemplate template;

  const HostPlanPrivateFlowScreen({
    super.key,
    required this.user,
    required this.template,
  });

  @override
  State<HostPlanPrivateFlowScreen> createState() =>
      _HostPlanPrivateFlowScreenState();
}

class _HostPlanPrivateFlowScreenState extends State<HostPlanPrivateFlowScreen> {
  final PlanService _planService = PlanService();
  final FriendService _friendService = FriendService();
  final InnApiService _apiService = InnApiService();

  // Flow: 0 = pick vendors, 1 = alone or friends, 2 = select friends, 3 = checkout
  int _step = 0;
  bool _withFriends = false;
  final Set<String> _selectedFriendIds = {};
  List<AppUser> _friends = [];
  bool _loadingFriends = true;
  String? _hostedPlanId;
  bool _isCreating = false;

  // Vendor selection state
  List<Map<String, dynamic>> _vendorCategories = [];
  final Map<int, List<Map<String, dynamic>>> _vendorsByActivity = {};
  final Map<int, Map<String, dynamic>> _selectedVendors = {};
  final Map<int, DateTime> _selectedSlotStartByActivity = {};
  final Map<int, DateTime> _selectedSlotEndByActivity = {};
  bool _loadingVendors = true;
  int? _expandedActivityIndex;

  @override
  void initState() {
    super.initState();
    _loadVendorsForActivities();
    _loadFriends();
  }

  // ── Vendor loading ──────────────────────────────────────────────────────

  Future<void> _loadVendorsForActivities() async {
    try {
      _vendorCategories = await _apiService.getVendorCategoriesRaw();

      final activities = widget.template.activities;
      await Future.wait(
        activities.asMap().entries.map((entry) async {
          final index = entry.key;
          final activity = entry.value;
          // Priority 1: Use the explicit category ID from the activity metadata
          // Priority 2: Fall back to matching by activity name/keywords
          final categoryId = activity.vendorCategoryId ??
              _matchActivityToCategory(activity.name, _vendorCategories);

          if (categoryId != null) {
            try {
              final res = await _apiService.getVendorsByCategory(categoryId);
              final items = (res['items'] as List<dynamic>?) ?? [];
              final vendors = items
                  .map((e) => Map<String, dynamic>.from(e as Map))
                  .toList();
              if (mounted) {
                setState(() => _vendorsByActivity[index] = vendors);
              }
            } catch (_) {
              if (mounted) setState(() => _vendorsByActivity[index] = []);
            }
          }
        }),
      );
    } catch (_) {}
    if (mounted) setState(() => _loadingVendors = false);
  }

  /// Match an activity name to a vendor category using direct name comparison
  /// and keyword-based fallback.
  String? _matchActivityToCategory(
      String activityName, List<Map<String, dynamic>> categories) {
    final lower = activityName.toLowerCase();

    for (final cat in categories) {
      final catName = (cat['name'] ?? '').toString();
      final catLower = catName.toLowerCase();
      if (catLower.isNotEmpty &&
          (lower.contains(catLower) || catLower.contains(lower))) {
        return (cat['id'] ?? cat['uuid'])?.toString();
      }
    }

    const keywordMap = <String, List<String>>{
      'restaurants': [
        'restaurant',
        'dinner',
        'lunch',
        'meal',
        'food',
        'dining',
        'brunch',
        'eat',
      ],
      'cafés': ['café', 'cafe', 'coffee', 'karak', 'chai', 'tea', 'catch-up'],
      'cafes': ['café', 'cafe', 'coffee', 'karak', 'chai', 'tea'],
      'dessert': ['dessert', 'sweet', 'ice cream', 'cake'],
      'padel': ['padel'],
      'football': ['football', 'soccer'],
      'gym': ['gym', 'fitness', 'workout'],
      'bowling': ['bowling'],
      'billiards': ['billiards', 'pool', 'snooker'],
      'cinema': ['cinema', 'movie', 'film'],
      'gaming / vr': ['gaming', 'vr', 'virtual reality', 'arcade'],
      'gaming': ['gaming', 'vr', 'virtual reality', 'arcade'],
      'escape room': ['escape room', 'escape'],
      'parks / outdoor': [
        'park',
        'outdoor',
        'garden',
        'walk',
        'explore',
        'adventure',
      ],
      'parks': ['park', 'outdoor', 'garden'],
      'boat trip': ['boat', 'cruise', 'sailing'],
    };

    for (final cat in categories) {
      final catName = (cat['name'] ?? '').toString().toLowerCase();
      final keywords = keywordMap[catName];
      if (keywords != null) {
        for (final kw in keywords) {
          if (lower.contains(kw)) {
            return (cat['id'] ?? cat['uuid'])?.toString();
          }
        }
      }
    }

    return null;
  }

  // ── Friends loading ─────────────────────────────────────────────────────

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

  String _formatHm(DateTime dt) {
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  /// e.g. `8:00 AM` for dialogs (matches slot chip style).
  String _formatUserSlotTime(DateTime start) {
    final h24 = start.hour;
    final hour12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
    final period = h24 < 12 ? 'AM' : 'PM';
    return '$hour12:${start.minute.toString().padLeft(2, '0')} $period';
  }

  String _vendorDisplayName(Map<String, dynamic>? vendor) {
    if (vendor == null) return 'Vendor';
    return (vendor['businessName'] ??
            vendor['business_name'] ??
            vendor['name'] ??
            'Vendor')
        .toString();
  }

  Future<void> _showTimeConflictDialog({required String message}) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Time conflict'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  /// Vendors chosen and required reservation slots picked (ignores time overlap).
  bool _allActivitiesHaveVendorAndSlot() {
    if (_loadingVendors) return false;
    final activities = widget.template.activities;
    for (int i = 0; i < activities.length; i++) {
      final vendor = _selectedVendors[i];
      if (vendor == null) return false;

      final vendorIsReservable =
          vendor['isReservable'] == true || vendor['is_reservable'] == true;
      if (vendorIsReservable && !_selectedSlotStartByActivity.containsKey(i)) {
        return false;
      }
    }
    return true;
  }

  /// Half-open ranges [start, end): overlap iff they share any instant; touching
  /// endpoints (endA == startB) do not count as a conflict.
  static bool _timeRangesOverlap(
    DateTime aStart,
    DateTime aEnd,
    DateTime bStart,
    DateTime bEnd,
  ) {
    return aStart.isBefore(bEnd) && bStart.isBefore(aEnd);
  }

  /// Human-readable line naming the first other plan step that overlaps the
  /// proposed range, or `null` if none.
  String? _proposedSlotConflictMessage(
    int forActivityIndex,
    DateTime start,
    DateTime end,
  ) {
    if (!end.isAfter(start)) return null;
    for (var j = 0; j < widget.template.activities.length; j++) {
      if (j == forActivityIndex) continue;
      final sj = _selectedSlotStartByActivity[j];
      final ej = _selectedSlotEndByActivity[j];
      if (sj == null || ej == null || !ej.isAfter(sj)) continue;
      if (!_timeRangesOverlap(start, end, sj, ej)) continue;
      final act = widget.template.activities[j];
      final v = _selectedVendors[j];
      final vname = _vendorDisplayName(v);
      final slot = _formatUserSlotTime(sj);
      return 'Conflicts with "${act.name}" — $vname — $slot slot.';
    }
    return null;
  }

  /// First overlapping pair among selected slots (for Next).
  String? _describeFirstScheduleConflict() {
    final activities = widget.template.activities;
    final withSlots = <int>[];
    for (var i = 0; i < activities.length; i++) {
      final s = _selectedSlotStartByActivity[i];
      final e = _selectedSlotEndByActivity[i];
      if (s != null && e != null && e.isAfter(s)) withSlots.add(i);
    }
    for (var a = 0; a < withSlots.length; a++) {
      for (var b = a + 1; b < withSlots.length; b++) {
        final i = withSlots[a];
        final j = withSlots[b];
        final si = _selectedSlotStartByActivity[i]!;
        final ei = _selectedSlotEndByActivity[i]!;
        final sj = _selectedSlotStartByActivity[j]!;
        final ej = _selectedSlotEndByActivity[j]!;
        if (!_timeRangesOverlap(si, ei, sj, ej)) continue;
        final ai = activities[i].name;
        final aj = activities[j].name;
        final vi = _vendorDisplayName(_selectedVendors[i]);
        final vj = _vendorDisplayName(_selectedVendors[j]);
        final ti = _formatUserSlotTime(si);
        final tj = _formatUserSlotTime(sj);
        return '"$ai" — $vi ($ti slot) overlaps "$aj" — $vj ($tj slot).';
      }
    }
    return null;
  }

  bool _hasSlotConflictsAmongActivities() {
    final withSlots = <int>[];
    for (var i = 0; i < widget.template.activities.length; i++) {
      final s = _selectedSlotStartByActivity[i];
      final e = _selectedSlotEndByActivity[i];
      if (s != null && e != null && e.isAfter(s)) withSlots.add(i);
    }
    for (var a = 0; a < withSlots.length; a++) {
      for (var b = a + 1; b < withSlots.length; b++) {
        final i = withSlots[a];
        final j = withSlots[b];
        final si = _selectedSlotStartByActivity[i]!;
        final ei = _selectedSlotEndByActivity[i]!;
        final sj = _selectedSlotStartByActivity[j]!;
        final ej = _selectedSlotEndByActivity[j]!;
        if (_timeRangesOverlap(si, ei, sj, ej)) return true;
      }
    }
    return false;
  }

  // ── Build a template with the user's chosen vendor IDs ──────────────────

  PlanTemplate _templateWithSelectedVendors() {
    final updatedActivities =
        widget.template.activities.asMap().entries.map((entry) {
      final index = entry.key;
      final activity = entry.value;
      final vendor = _selectedVendors[index];
      if (vendor != null) {
        final vendorIsReservable =
            vendor['isReservable'] == true || vendor['is_reservable'] == true;
        final selectedStart = _selectedSlotStartByActivity[index];
        final selectedEnd = _selectedSlotEndByActivity[index];

        return PlanActivity(
          id: activity.id,
          name: activity.name,
          time:
              selectedStart != null ? _formatHm(selectedStart) : activity.time,
          endTime:
              selectedEnd != null ? _formatHm(selectedEnd) : activity.endTime,
          location: (vendor['venueLocation'] ??
                  vendor['venue_location'] ??
                  activity.location)
              .toString(),
          description: activity.description,
          imageUrl: activity.imageUrl,
          needsReservation:
              vendorIsReservable ? activity.needsReservation : false,
          // Must be UTC ISO (…Z). Naive local strings are read by Postgres as server TZ (often UTC)
          // and shift vendor/user displays by the device offset (e.g. +2h for Africa/Cairo).
          scheduledStart: selectedStart?.toUtc().toIso8601String(),
          scheduledEnd: selectedEnd?.toUtc().toIso8601String(),
          vendorId: (vendor['uid'] ?? vendor['id'])?.toString(),
          bookingStatus: activity.bookingStatus,
          isAvailable: activity.isAvailable,
        );
      }
      return activity;
    }).toList();

    return PlanTemplate(
      title: widget.template.title,
      description: widget.template.description,
      tags: widget.template.tags,
      imageUrl: widget.template.imageUrl,
      activities: updatedActivities,
    );
  }

  // ── Dash stepper (private flow) ───────────────────────────────────────────

  /// Without friends: 3 segments (vendors → who's in → payment), skipping step 2.
  /// With friends: 4 segments including friend selection.
  int get _privateFlowDashCount => _withFriends ? 4 : 3;

  int get _privateFlowActiveDashIndex {
    if (!_withFriends) {
      switch (_step) {
        case 0:
          return 0;
        case 1:
          return 1;
        case 3:
          return 2;
        default:
          return 0;
      }
    }
    if (_step < 0) return 0;
    if (_step > 3) return 3;
    return _step;
  }

  Widget _privateFlowDashStepper(
    bool isDark, {
    EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(24, 0, 24, 16),
  }) {
    final count = _privateFlowDashCount;
    final active = _privateFlowActiveDashIndex.clamp(0, count - 1);
    final inactive = isDark ? const Color(0xFF3A3A3A) : Colors.grey.shade300;
    return Padding(
      padding: padding,
      child: Row(
        children: List.generate(count, (i) {
          return Expanded(
            child: Padding(
              padding: EdgeInsets.only(right: i < count - 1 ? 8 : 0),
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  color: i == active ? innGreen : inactive,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────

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
        planImageUrl: widget.template.imageUrl,
        onDone: () {
          // Navigate directly to the plan detail screen
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(
              builder: (_) => HostedPlanDetailScreen(
                user: widget.user,
                hostedPlanId: _hostedPlanId!,
              ),
            ),
            (route) => route.isFirst,
          );
        },
      );
    }

    if (_step == 0) return _buildVendorSelectionStep(isDark, textColor, sub);
    if (_step == 1) return _buildAloneOrFriendsStep(isDark, textColor, sub);
    if (_step == 2 && _withFriends) {
      return _buildSelectFriendsStep(isDark, textColor, sub);
    }
    if (_step == 3) return _buildCheckoutStep(isDark, textColor, sub);
    return _buildConfirmStep(isDark, textColor, sub);
  }

  // ── Step 0: Vendor Selection ────────────────────────────────────────────

  Widget _buildVendorSelectionStep(bool isDark, Color textColor, Color sub) {
    final activities = widget.template.activities;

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
      body: _loadingVendors
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pick Vendors',
                        style: hostFlowStepTitleStyle(textColor),
                      ),
                      const SizedBox(height: hostFlowTitleToSubtitleGap),
                      Text(
                        'Choose a vendor for each activity in your plan.',
                        style: TextStyle(fontSize: 13, color: sub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _privateFlowDashStepper(isDark),
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(color: innGreen),
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pick Vendors',
                        style: hostFlowStepTitleStyle(textColor),
                      ),
                      const SizedBox(height: hostFlowTitleToSubtitleGap),
                      Text(
                        'Choose a vendor for each activity in your plan.',
                        style: TextStyle(fontSize: 13, color: sub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _privateFlowDashStepper(isDark),
                const SizedBox(height: 20),
                Expanded(
                  child: activities.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.store_outlined,
                                    size: 56, color: Colors.grey.shade300),
                                const SizedBox(height: 16),
                                Text(
                                  'No activities',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'This plan has no activities to assign vendors to.',
                                  style: TextStyle(
                                      fontSize: 14, color: sub, height: 1.4),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          itemCount: activities.length,
                          itemBuilder: (context, index) {
                            return _buildActivityVendorSection(
                              index,
                              activities[index],
                              isDark,
                              textColor,
                              sub,
                            );
                          },
                        ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: kHostFlowPrimaryButtonPadding,
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _allActivitiesHaveVendorAndSlot()
                            ? () {
                                if (_hasSlotConflictsAmongActivities()) {
                                  HapticFeedback.mediumImpact();
                                  final msg = _describeFirstScheduleConflict() ??
                                      'Two or more selections overlap in time. Change a slot so none conflict.';
                                  _showTimeConflictDialog(message: msg);
                                  return;
                                }
                                HapticFeedback.lightImpact();
                                setState(() => _step = 1);
                              }
                            : null,
                        style: hostFlowPrimaryElevatedStyle(),
                        child: hostFlowPrimaryButtonLabel('Next'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildActivityVendorSection(
    int activityIndex,
    PlanActivity activity,
    bool isDark,
    Color textColor,
    Color sub,
  ) {
    final vendors = _vendorsByActivity[activityIndex] ?? [];
    final selectedVendor = _selectedVendors[activityIndex];
    final isExpanded = _expandedActivityIndex == activityIndex;
    final hasVendors = vendors.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        children: [
          GestureDetector(
            onTap: hasVendors
                ? () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _expandedActivityIndex =
                          isExpanded ? null : activityIndex;
                    });
                  }
                : null,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: isExpanded && hasVendors
                    ? const BorderRadius.vertical(top: Radius.circular(14))
                    : BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activity.name,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        if (selectedVendor != null)
                          Text(
                            (selectedVendor['businessName'] ??
                                    selectedVendor['business_name'] ??
                                    'Selected')
                                .toString(),
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 12,
                              color: innGreen,
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        else
                          Text(
                            hasVendors
                                ? '${vendors.length} vendor${vendors.length == 1 ? '' : 's'} available'
                                : 'No matching vendors',
                            style: TextStyle(fontSize: 12, color: sub),
                          ),
                      ],
                    ),
                  ),
                  if (hasVendors)
                    Icon(
                      isExpanded
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: sub,
                      size: 22,
                    ),
                ],
              ),
            ),
          ),

          // Expanded vendor list
          if (isExpanded && hasVendors)
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(14)),
              ),
              child: Column(
                children: [
                  Divider(
                    height: 1,
                    indent: 14,
                    endIndent: 14,
                    color:
                        isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
                  ),
                  ...vendors.map((vendor) {
                    final vendorUid =
                        (vendor['uid'] ?? vendor['id'])?.toString();
                    final selectedUid =
                        (selectedVendor?['uid'] ?? selectedVendor?['id'])
                            ?.toString();
                    final isSelected =
                        vendorUid != null && vendorUid == selectedUid;
                    final vendorIsReservable = vendor['isReservable'] == true ||
                        vendor['is_reservable'] == true;

                    return Column(
                      children: [
                        _VendorSelectionTile(
                          vendor: vendor,
                          isSelected: isSelected,
                          isDark: isDark,
                          textColor: textColor,
                          sub: sub,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              final previousVendor =
                                  _selectedVendors[activityIndex];
                              _selectedVendors[activityIndex] = vendor;
                              final previousUid = (previousVendor?['uid'] ??
                                      previousVendor?['id'])
                                  ?.toString();
                              if (previousUid != null &&
                                  previousUid != vendorUid) {
                                _selectedSlotStartByActivity
                                    .remove(activityIndex);
                                _selectedSlotEndByActivity
                                    .remove(activityIndex);
                              }
                            });
                          },
                        ),
                        if (vendorIsReservable)
                          _SelectableTimeSlotsView(
                            vendor: vendor,
                            isDark: isDark,
                            textColor: textColor,
                            sub: sub,
                            isSelectedVendor: isSelected,
                            selectedSlotStart: isSelected
                                ? _selectedSlotStartByActivity[activityIndex]
                                : null,
                            onSlotSelected: (start, end) {
                              final conflictMsg = _proposedSlotConflictMessage(
                                  activityIndex, start, end);
                              if (conflictMsg != null) {
                                HapticFeedback.mediumImpact();
                                _showTimeConflictDialog(message: conflictMsg);
                                return;
                              }
                              setState(() {
                                _selectedVendors[activityIndex] = vendor;
                                _selectedSlotStartByActivity[activityIndex] =
                                    start;
                                _selectedSlotEndByActivity[activityIndex] = end;
                              });
                            },
                          ),
                      ],
                    );
                  }),
                ],
              ),
            ),
        ],
      ),
    );
  }

  // ── Step 1: Alone or Friends ────────────────────────────────────────────

  Widget _buildAloneOrFriendsStep(bool isDark, Color textColor, Color sub) {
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
            onPressed: () => setState(() => _step = 0),
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Who\'s in?',
                    style: hostFlowStepTitleStyle(textColor),
                  ),
                  const SizedBox(height: hostFlowTitleToSubtitleGap),
                  Text(
                    'Host this plan just for you or invite friends.',
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.45,
                      color: sub,
                      fontFamily: 'Poppins',
                    ),
                  ),
                  const SizedBox(height: 22),
                  _privateFlowDashStepper(
                    isDark,
                    padding: const EdgeInsets.only(bottom: 20),
                  ),
                  _HostAudienceOptionTile(
                    icon: Icons.person_rounded,
                    title: 'Just me',
                    subtitle: 'Only you on this plan — fastest checkout.',
                    selected: !_withFriends,
                    enabled: true,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _withFriends = false);
                    },
                  ),
                  const SizedBox(height: 14),
                  _HostAudienceOptionTile(
                    icon: Icons.group_add_rounded,
                    title: 'With friends',
                    subtitle: 'Invite people after you finish hosting setup.',
                    selected: false,
                    enabled: false,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                    badgeLabel: 'Soon',
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Invite friends is coming soon — use “Just me” for now.',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: kHostFlowPrimaryButtonPadding,
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isCreating
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          if (_withFriends) {
                            setState(() => _step = 2);
                          } else {
                            setState(() => _step = 3);
                          }
                        },
                  style: hostFlowPrimaryElevatedStyle(),
                  child: _isCreating && !_withFriends
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : hostFlowPrimaryButtonLabel('Next'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _createAlone() async {
    setState(() => _isCreating = true);
    try {
      final id = await _planService.createHostedPlan(
        hostUid: widget.user.uid,
        template: _templateWithSelectedVendors(),
        isPublic: false,
      );
      await _reserveHostSlots(id);
      await _planService.recordHostCashPayment(id, _calculateTotal());
      if (mounted) {
        setState(() => _isCreating = false);
        // Navigate directly to the newly created plan detail screen
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => HostedPlanDetailScreen(
              user: widget.user,
              hostedPlanId: id,
            ),
          ),
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCreating = false);
        final msg = e is ApiException && e.statusCode == 409
            ? e.message
            : 'Error: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  /// Creates bookings for the host (current user) for every selected
  /// reservable activity slot, so vendors can see them as reserved.
  Future<void> _reserveHostSlots(String hostedPlanId) async {
    final hostedPlan = await _planService.getHostedPlan(hostedPlanId);
    if (hostedPlan == null) return;

    for (var i = 0; i < hostedPlan.template.activities.length; i++) {
      final selectedVendor = _selectedVendors[i];
      if (selectedVendor == null) continue;

      final vendorIsReservable = selectedVendor['isReservable'] == true ||
          selectedVendor['is_reservable'] == true;
      if (!vendorIsReservable) continue;

      final slotStart = _selectedSlotStartByActivity[i];
      if (slotStart == null) continue;

      final activity = hostedPlan.template.activities[i];
      final planActivityId = activity.id;
      if (planActivityId == null || planActivityId.isEmpty) continue;

      try {
        await _planService.createBooking(planActivityId);
      } catch (_) {
        // If the slot was taken (rare in this flow), just continue.
      }
    }
  }

  // ── Step 2: Select Friends ──────────────────────────────────────────────

  Widget _buildSelectFriendsStep(bool isDark, Color textColor, Color sub) {
    Widget headerBlock() {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Select friends',
              style: hostFlowStepTitleStyle(textColor),
            ),
            const SizedBox(height: hostFlowTitleToSubtitleGap),
            Text(
              'Tap to select who to invite. They can accept or decline.',
              style: TextStyle(fontSize: 13, color: sub),
            ),
          ],
        ),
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
            icon: Icon(Icons.chevron_left_rounded,
                color: textColor, size: 32),
            onPressed: () => setState(() => _step = 1),
          ),
        ),
      ),
      body: _loadingFriends
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                headerBlock(),
                const SizedBox(height: 20),
                _privateFlowDashStepper(isDark),
                const Expanded(
                  child: Center(
                    child: CircularProgressIndicator(color: innGreen),
                  ),
                ),
              ],
            )
          : Column(
              children: [
                headerBlock(),
                const SizedBox(height: 20),
                _privateFlowDashStepper(isDark),
                Expanded(
                  child: _friends.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.person_add_rounded,
                                    size: 56, color: Colors.grey.shade300),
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
                  top: false,
                  child: Padding(
                    padding: kHostFlowPrimaryButtonPadding,
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _selectedFriendIds.isEmpty || _isCreating
                            ? null
                            : () => setState(() => _step = 3),
                        style: hostFlowPrimaryElevatedStyle(),
                        child: _isCreating
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : hostFlowPrimaryButtonLabel('Next'),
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
        template: _templateWithSelectedVendors(),
        isPublic: false,
        status: 'published',
      );
      await _reserveHostSlots(id);
      await _planService.recordHostCashPayment(id, _calculateTotal());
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
        final msg = e is ApiException && e.statusCode == 409
            ? e.message
            : 'Error: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  /// Amount used for totals and cash recording: first offering price when present.
  double _chargedPriceFromVendor(Map<String, dynamic> vendor) {
    final offerings = vendor['offerings'];
    if (offerings is List && offerings.isNotEmpty) {
      final first = offerings[0];
      if (first is! Map) return 0;
      final val = first['price'];
      if (val is num) return val.toDouble();
      if (val is String) return double.tryParse(val) ?? 0;
    }
    return 0;
  }

  double _calculateTotal() {
    var total = 0.0;
    final activities = widget.template.activities;
    for (var i = 0; i < activities.length; i++) {
      final vendor = _selectedVendors[i];
      if (vendor == null) continue;
      total += _chargedPriceFromVendor(vendor);
    }
    return total;
  }

  Widget _buildCheckoutStep(bool isDark, Color textColor, Color sub) {
    final cardBg = Theme.of(context).cardColor;
    final mutedText = textColor.withValues(alpha: 0.5);
    final mutedSub = sub.withValues(alpha: 0.55);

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
            onPressed: () {
              setState(() {
                if (_withFriends) {
                  _step = 2;
                } else {
                  _step = 1;
                }
              });
            },
          ),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payment',
                    style: hostFlowStepTitleStyle(textColor),
                  ),
                  const SizedBox(height: hostFlowTitleToSubtitleGap),
                  Text(
                    'Review your order, then choose how you pay.',
                    style: TextStyle(fontSize: 13, color: sub, height: 1.35),
                  ),
                  const SizedBox(height: 20),
                  _privateFlowDashStepper(
                    isDark,
                    padding: const EdgeInsets.only(bottom: 20),
                  ),
                  Text(
                    'Order summary',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _PaymentOrderSummaryCard(
                    activities: widget.template.activities,
                    selectedVendors: _selectedVendors,
                    vendorDisplayName: _vendorDisplayName,
                    chargedPriceFromVendor: _chargedPriceFromVendor,
                    total: _calculateTotal(),
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                    cardBg: cardBg,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Payment method',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _OptionTile(
                    icon: Icons.credit_card_rounded,
                    title: 'Pay with Card',
                    subtitle: 'Coming soon',
                    selected: false,
                    isDark: isDark,
                    textColor: mutedText,
                    sub: mutedSub,
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Credit card payment is coming soon!'),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _OptionTile(
                    icon: Icons.payments_outlined,
                    title: 'Pay Cash',
                    subtitle: 'Reserve the plan and pay at each vendor.',
                    selected: true,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                    onTap: () {},
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: kHostFlowPrimaryButtonPadding,
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isCreating
                      ? null
                      : () {
                          HapticFeedback.lightImpact();
                          if (_withFriends) {
                            _sendInvites();
                          } else {
                            _createAlone();
                          }
                        },
                  style: hostFlowPrimaryElevatedStyle(),
                  child: _isCreating
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : hostFlowPrimaryButtonLabel('Reserve and Continue'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmStep(bool isDark, Color textColor, Color sub) {
    return const SizedBox.shrink();
  }
}

// ── Vendor selection tile ─────────────────────────────────────────────────

class _VendorSelectionTile extends StatelessWidget {
  final Map<String, dynamic> vendor;
  final bool isSelected;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final VoidCallback onTap;

  const _VendorSelectionTile({
    required this.vendor,
    required this.isSelected,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name = (vendor['businessName'] ??
            vendor['business_name'] ??
            vendor['name'] ??
            'Vendor')
        .toString();
    final location =
        (vendor['venueLocation'] ?? vendor['venue_location'] ?? '').toString();
    final imageUrl = (vendor['profilePhotoUrl'] ??
            vendor['profile_photo_url'] ??
            vendor['coverPhotoUrl'] ??
            vendor['cover_photo_url'] ??
            '')
        .toString();
    final priceStr = formatVendorPriceLabelFromMap(vendor);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        color: isSelected ? innGreen.withOpacity(0.04) : Colors.transparent,
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 48,
                height: 48,
                child: _vendorImage(imageUrl, isDark),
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
                      fontFamily: 'Poppins',
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (location.isNotEmpty)
                    Text(
                      location,
                      style: TextStyle(fontSize: 12, color: sub),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (priceStr.isNotEmpty)
                    Text(
                      priceStr,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: innGreen,
                      ),
                    ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected
                  ? innGreen
                  : (isDark ? Colors.grey.shade600 : Colors.grey.shade400),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  static Widget _vendorImage(String url, bool isDark) {
    final placeholder = Container(
      color: isDark ? const Color(0xFF252525) : Colors.grey.shade200,
      child: Icon(Icons.store_outlined, size: 20, color: Colors.grey.shade400),
    );
    if (url.isEmpty) return placeholder;
    if (url.startsWith('data:image')) {
      try {
        final b64 = url.contains(',') ? url.split(',').last : url;
        return Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
        );
      } catch (_) {
        return placeholder;
      }
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

// ── Selectable time slots view ────────────────────────────────────────────

class _TimeSlot {
  final DateTime start;
  final DateTime end;
  final String label;
  final String dayLabel;

  const _TimeSlot({
    required this.start,
    required this.end,
    required this.label,
    required this.dayLabel,
  });
}

class _SelectableTimeSlotsView extends StatefulWidget {
  final Map<String, dynamic> vendor;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final bool isSelectedVendor;
  final DateTime? selectedSlotStart;
  final void Function(DateTime start, DateTime end) onSlotSelected;

  const _SelectableTimeSlotsView({
    required this.vendor,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.isSelectedVendor,
    required this.selectedSlotStart,
    required this.onSlotSelected,
  });

  @override
  State<_SelectableTimeSlotsView> createState() =>
      _SelectableTimeSlotsViewState();
}

class _SelectableTimeSlotsViewState extends State<_SelectableTimeSlotsView> {
  /// How many calendar days (starting today) we generate slots for — keep small
  /// to limit UI/API work and avoid overwhelming the user.
  static const int _slotHorizonDays = 5;

  final InnApiService _apiService = InnApiService();
  bool _loadingReserved = false;
  Set<String> _reservedSlotKeys = <String>{};
  int _selectedDayIndex = 0; // Track selected day for horizontal date scroller

  @override
  void initState() {
    super.initState();
    if (widget.isSelectedVendor) {
      _loadReservedSlots();
    }
  }

  @override
  void didUpdateWidget(covariant _SelectableTimeSlotsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId =
        (oldWidget.vendor['uid'] ?? oldWidget.vendor['id'])?.toString();
    final newId = (widget.vendor['uid'] ?? widget.vendor['id'])?.toString();

    if (oldWidget.isSelectedVendor && !widget.isSelectedVendor) {
      if (mounted) {
        setState(() {
          _loadingReserved = false;
          _reservedSlotKeys = {};
          _selectedDayIndex = 0;
        });
      }
      return;
    }

    if (!widget.isSelectedVendor) {
      return;
    }

    if (oldId != newId) {
      _loadReservedSlots();
    } else if (!oldWidget.isSelectedVendor && widget.isSelectedVendor) {
      // User chose this vendor — fetch reserved times (no pre-fetch for others).
      _loadReservedSlots();
    }
  }

  /// UTC calendar minute — matches generated slots to API `scheduled_start` despite ms/ISO quirks.
  static String _slotKeyUtcMinute(DateTime dt) {
    final u = dt.toUtc();
    final mm = u.month.toString().padLeft(2, '0');
    final dd = u.day.toString().padLeft(2, '0');
    final hh = u.hour.toString().padLeft(2, '0');
    final min = u.minute.toString().padLeft(2, '0');
    return '${u.year}-$mm-${dd}T$hh:$min';
  }

  DateTime? _toDate(dynamic v) {
    if (v == null) return null;
    if (v is String) return DateTime.tryParse(v);
    return null;
  }

  Future<void> _loadReservedSlots() async {
    if (!widget.isSelectedVendor) return;

    final embeddedRaw =
        widget.vendor['reservedSlots'] ?? widget.vendor['reserved_slots'];
    final embedded = _extractReservedSlotKeys(embeddedRaw);

    final vendorId = (widget.vendor['uid'] ?? widget.vendor['id'])?.toString();
    if (vendorId == null || vendorId.isEmpty) {
      if (mounted && widget.isSelectedVendor) {
        setState(() {
          _reservedSlotKeys = embedded;
          _loadingReserved = false;
        });
      }
      return;
    }

    if (mounted && widget.isSelectedVendor) {
      setState(() {
        _reservedSlotKeys = embedded;
        _loadingReserved = true;
      });
    }
    try {
      final vendorDetails =
          await _apiService.getVendorById(vendorId, bypassCache: true);
      if (!mounted || !widget.isSelectedVendor) return;
      final remoteRaw =
          vendorDetails?['reservedSlots'] ?? vendorDetails?['reserved_slots'];
      setState(() {
        _reservedSlotKeys = _extractReservedSlotKeys(remoteRaw);
        _loadingReserved = false;
      });
    } catch (_) {
      if (!mounted || !widget.isSelectedVendor) return;
      setState(() {
        _loadingReserved = false;
      });
    }
  }

  Set<String> _extractReservedSlotKeys(dynamic raw) {
    if (raw is! List) return <String>{};
    final keys = <String>{};
    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      final start = _toDate(map['scheduledStart'] ?? map['scheduled_start']);
      if (start != null) {
        keys.add(_slotKeyUtcMinute(start));
      }
    }
    return keys;
  }

  List<_TimeSlot> _buildAvailableSlots(
      Map<String, DayHours> hours, int slotMinutes) {
    final now = DateTime.now();
    final slots = <_TimeSlot>[];

    for (var dayOffset = 0; dayOffset < _slotHorizonDays; dayOffset++) {
      final day = DateTime(now.year, now.month, now.day + dayOffset);
      final dayKey = weekdayToKey(day.weekday);
      final dayHours = hours[dayKey] ?? const DayHours();
      if (!dayHours.isOpen ||
          dayHours.openTime == null ||
          dayHours.closeTime == null) {
        continue;
      }

      final open = timeOfDayFromString(dayHours.openTime);
      final close = timeOfDayFromString(dayHours.closeTime);
      if (open == null || close == null) continue;

      final openMinutes = open.hour * 60 + open.minute;
      var closeMinutes = close.hour * 60 + close.minute;
      if (closeMinutes <= openMinutes) closeMinutes += 24 * 60;

      final startOfDay = DateTime(day.year, day.month, day.day);
      for (var m = openMinutes; m < closeMinutes; m += slotMinutes) {
        final start = startOfDay.add(Duration(minutes: m));
        final end = start.add(Duration(minutes: slotMinutes));
        if (!start.isAfter(now)) continue;
        if (_reservedSlotKeys.contains(_slotKeyUtcMinute(start))) continue;

        final h24 = start.hour;
        final hour12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
        final period = h24 < 12 ? 'AM' : 'PM';
        final dayLabel = dayOffset == 0
            ? 'Today'
            : dayOffset == 1
                ? 'Tomorrow'
                : (kWeekdayLabels[dayKey] ?? 'Day');
        final label =
            '$hour12:${start.minute.toString().padLeft(2, '0')} $period';
        slots.add(_TimeSlot(
            start: start, end: end, label: label, dayLabel: dayLabel));
      }
    }

    return slots;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isSelectedVendor) {
      return const SizedBox.shrink();
    }

    final ohRaw =
        widget.vendor['operatingHours'] ?? widget.vendor['operating_hours'];
    Map<String, DayHours> hours = defaultOperatingHours;
    if (ohRaw is Map) {
      hours = Map<String, dynamic>.from(ohRaw).map((k, v) {
        if (v is Map) {
          return MapEntry(k, DayHours.fromMap(Map<String, dynamic>.from(v)));
        }
        return MapEntry(k, const DayHours());
      });
    }

    final slotMinutes = _intOr(
        widget.vendor['reservationSlotMinutes'] ??
            widget.vendor['reservation_slot_minutes'],
        60);

    final vendorIdForSlots =
        (widget.vendor['uid'] ?? widget.vendor['id'])?.toString();
    if (vendorIdForSlots != null &&
        vendorIdForSlots.isNotEmpty &&
        _loadingReserved) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
        child: Text(
          'Loading available times...',
          style: TextStyle(fontSize: 12, color: widget.sub),
        ),
      );
    }

    final slots = _buildAvailableSlots(hours, slotMinutes);

    if (slots.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
        child: Text(
          _loadingReserved
              ? 'Loading available times...'
              : 'No available times in the next $_slotHorizonDays days.',
          style: TextStyle(fontSize: 12, color: widget.sub),
        ),
      );
    }

    final slotsByDay = <String, List<_TimeSlot>>{};
    for (final slot in slots) {
      slotsByDay.putIfAbsent(slot.dayLabel, () => []).add(slot);
    }

    // Get the list of available days
    final availableDays = slotsByDay.keys.toList();

    // Ensure selected day index is valid
    if (_selectedDayIndex >= availableDays.length) {
      _selectedDayIndex = 0;
    }

    // Get the selected day's time slots
    final selectedDay =
        availableDays.isNotEmpty ? availableDays[_selectedDayIndex] : null;
    final selectedDaySlots =
        selectedDay != null ? slotsByDay[selectedDay] ?? [] : <_TimeSlot>[];

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.access_time_rounded, size: 14, color: widget.sub),
              const SizedBox(width: 4),
              Text(
                'Available Time Slots',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: widget.textColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Horizontal Date Scroller
          if (availableDays.isNotEmpty)
            SizedBox(
              height: 36,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: availableDays.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final day = availableDays[index];
                  final isSelected = index == _selectedDayIndex;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedDayIndex = index;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? innGreen
                            : (widget.isDark
                                ? const Color(0xFF1E1E1E)
                                : Colors.grey.shade100),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected ? innGreen : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        day,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : widget.sub,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 16),
          // Time slots for selected day only
          if (selectedDaySlots.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: selectedDaySlots.map((slot) {
                final isSelected = widget.selectedSlotStart != null &&
                    slot.start == widget.selectedSlotStart;
                final isActiveVendor = widget.isSelectedVendor;
                return InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () {
                    widget.onSlotSelected(slot.start, slot.end);
                  },
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? innGreen.withOpacity(0.12)
                          : (widget.isDark
                              ? const Color(0xFF1E1E1E)
                              : Colors.grey.shade100),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: isSelected
                            ? innGreen
                            : (isActiveVendor
                                ? innGreen.withOpacity(0.2)
                                : Colors.transparent),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      slot.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? innGreen : widget.sub,
                      ),
                    ),
                  ),
                );
              }).toList(),
            )
          else if (availableDays.isEmpty)
            Text(
              'No available times',
              style: TextStyle(fontSize: 12, color: widget.sub),
            ),
        ],
      ),
    );
  }

  static int _intOr(dynamic v, int fallback) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return fallback;
  }
}

// ── Who's in? audience option (modern card; not used on Payment step) ─────

class _HostAudienceOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool enabled;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final String? badgeLabel;
  final VoidCallback onTap;

  const _HostAudienceOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.enabled,
    required this.isDark,
    required this.textColor,
    required this.sub,
    this.badgeLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = !enabled
        ? (isDark ? const Color(0xFF333333) : Colors.grey.shade300)
        : selected
            ? innGreen
            : (isDark ? const Color(0xFF3A3A3A) : Colors.grey.shade300);
    final borderWidth = selected && enabled ? 2.0 : 1.0;
    final fillColor = !enabled
        ? (isDark ? const Color(0xFF1A1A1A) : Colors.grey.shade50)
        : selected
            ? innGreen.withOpacity(isDark ? 0.12 : 0.08)
            : Theme.of(context).cardColor;
    final titleColor = enabled ? textColor : textColor.withOpacity(0.45);
    final subColor = enabled ? sub : sub.withOpacity(0.45);
    final iconBg = !enabled
        ? (isDark ? const Color(0xFF2A2A2A) : Colors.grey.shade200)
        : selected
            ? innGreen.withOpacity(0.18)
            : (isDark ? const Color(0xFF2E2E2E) : Colors.grey.shade100);
    final iconFg = !enabled
        ? sub.withOpacity(0.5)
        : selected
            ? innGreen
            : sub;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
          decoration: BoxDecoration(
            color: fillColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: borderWidth),
            boxShadow: !enabled
                ? null
                : selected
                    ? [
                        BoxShadow(
                          color: innGreen.withOpacity(isDark ? 0.2 : 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ]
                    : (isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ]),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconFg, size: 26),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                              height: 1.2,
                            ),
                          ),
                        ),
                        if (badgeLabel != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: innGreen.withOpacity(0.14),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              badgeLabel!,
                              style: const TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: innGreen,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 13,
                        height: 1.4,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (enabled)
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.circle_outlined,
                  color: selected
                      ? innGreen
                      : (isDark ? Colors.grey.shade600 : Colors.grey.shade400),
                  size: 28,
                )
              else
                Icon(
                  Icons.lock_outline_rounded,
                  color: sub.withOpacity(0.45),
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Payment order summary (per-activity breakdown) ────────────────────────

class _PaymentOrderSummaryCard extends StatelessWidget {
  final List<PlanActivity> activities;
  final Map<int, Map<String, dynamic>> selectedVendors;
  final String Function(Map<String, dynamic>?) vendorDisplayName;
  final double Function(Map<String, dynamic>) chargedPriceFromVendor;
  final double total;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final Color cardBg;

  const _PaymentOrderSummaryCard({
    required this.activities,
    required this.selectedVendors,
    required this.vendorDisplayName,
    required this.chargedPriceFromVendor,
    required this.total,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.cardBg,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor = isDark ? Colors.grey.shade800 : Colors.grey.shade200;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < activities.length; i++) ...[
              if (i > 0) Divider(height: 22, thickness: 1, color: borderColor),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activities[i].name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          vendorDisplayName(selectedVendors[i]),
                          style: TextStyle(
                            fontSize: 13,
                            color: sub,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    formatPriceEgp(
                      selectedVendors[i] != null
                          ? chargedPriceFromVendor(selectedVendors[i]!)
                          : 0,
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Divider(height: 1, thickness: 1, color: borderColor),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Total',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                Text(
                  formatPriceEgp(total),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: innGreen,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Option tile (Payment step) ────────────────────────────────────────────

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

// ── Checklist view ────────────────────────────────────────────────────────

class _ChecklistView extends StatefulWidget {
  final AppUser user;
  final String hostedPlanId;
  final String planTitle;
  final String planImageUrl;
  final VoidCallback onDone;

  const _ChecklistView({
    required this.user,
    required this.hostedPlanId,
    required this.planTitle,
    required this.planImageUrl,
    required this.onDone,
  });

  @override
  State<_ChecklistView> createState() => _ChecklistViewState();
}

class _ChecklistViewState extends State<_ChecklistView>
    with RouteAware, RouteVisiblePollMixin<_ChecklistView> {
  late final PlanService _planService = PlanService();
  late final FriendService _friendService = FriendService();
  late final Stream<List<PlanInvite>> _inviteStream;

  @override
  void initState() {
    super.initState();
    _inviteStream = _planService.streamInvitesForPlan(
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

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 88,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: textColor),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Who\'s in?',
          style: hostFlowStepTitleStyle(textColor),
        ),
      ),
      body: StreamBuilder<List<PlanInvite>>(
        stream: _inviteStream,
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
                friendService: _friendService,
                planService: _planService,
                isDark: isDark,
                textColor: textColor,
              );
            },
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: kHostFlowPrimaryButtonPadding,
          child: ElevatedButton(
            onPressed: widget.onDone,
            style: hostFlowPrimaryElevatedStyle(),
            child: hostFlowPrimaryButtonLabel('View my plan'),
          ),
        ),
      ),
    );
  }
}

// ── Invite tile ───────────────────────────────────────────────────────────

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
