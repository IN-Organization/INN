import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/pages/paymob_host_checkout_screen.dart';
import 'package:app/mixins/route_visible_poll_mixin.dart';
import 'package:app/widgets/inn_profile_photo.dart';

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

  // Flow: 0 = pick vendors, 1 = alone or friends, 3 = checkout (friend picker is a modal, not a step)
  int _step = 0;
  bool _withFriends = false;
  final Set<String> _selectedFriendIds = {};
  List<AppUser> _friends = [];
  bool _loadingFriends = true;
  String? _hostedPlanId;
  bool _isCreating = false;
  /// When false, checkout uses cash (recorded immediately). When true, Paymob card flow runs first.
  bool _payWithCard = false;
  /// True after [_presentPaymobCheckout] showed a SnackBar for an API/config error (avoid duplicate messages).
  bool _paymobErrorSnackShown = false;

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

  bool _isVendorSelectionComplete() {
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

        double? linePrice;
        String? offeringId;
        final offerings = vendor['offerings'];
        if (offerings is List && offerings.isNotEmpty) {
          final first = offerings[0];
          if (first is Map) {
            final oid = (first['id'] ?? first['offeringId'] ?? first['offering_id'])
                ?.toString()
                .trim();
            if (oid != null && oid.isNotEmpty) offeringId = oid;
            final p = first['price'];
            if (p is num) {
              linePrice = p.toDouble();
            } else if (p is String) {
              linePrice = double.tryParse(p);
            }
          }
        }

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
          vendorOfferingId: offeringId,
          price: linePrice,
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

  /// Three segments: vendors → who's in → payment (friend selection is a sheet, not a fourth screen).
  int get _privateFlowDashCount => 3;

  int get _privateFlowActiveDashIndex {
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
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _privateFlowDashStepper(
                  isDark,
                  padding: const EdgeInsets.only(bottom: 32),
                ),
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
                _privateFlowDashStepper(
                  isDark,
                  padding: const EdgeInsets.only(bottom: 32),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pick Vendors',
                        style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: textColor),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Choose a venue for each activity in your plan.',
                        style: TextStyle(fontSize: 13, color: sub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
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
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isVendorSelectionComplete()
                            ? () {
                                HapticFeedback.lightImpact();
                                setState(() => _step = 1);
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: innGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(29),
                          ),
                          elevation: 0,
                        ),
                        child: const Text('Next'),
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
                              fontSize: 12,
                              color: innGreen,
                              fontWeight: FontWeight.w500,
                            ),
                          )
                        else
                          Text(
                            hasVendors
                                ? '${vendors.length} venue${vendors.length == 1 ? '' : 's'} available'
                                : 'No matching venues',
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
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _privateFlowDashStepper(
                      isDark,
                      padding: const EdgeInsets.only(bottom: 32),
                    ),
                    Text(
                      'Who\'s in?',
                      style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: textColor),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Host this plan just for you or invite friends.',
                      style: TextStyle(fontSize: 13, color: sub),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: _OptionTile(
                            icon: Icons.person_outline_rounded,
                            title: 'Just me',
                            subtitle: '',
                            selected: !_withFriends,
                            isDark: isDark,
                            textColor: textColor,
                            sub: sub,
                            onTap: () => setState(() {
                              _withFriends = false;
                              _selectedFriendIds.clear();
                            }),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _OptionTile(
                            icon: Icons.people_outline_rounded,
                            title: 'With friends',
                            subtitle: '',
                            selected: _withFriends,
                            isDark: isDark,
                            textColor: textColor,
                            sub: sub,
                            onTap: () async {
                              HapticFeedback.mediumImpact();
                              setState(() => _withFriends = true);
                              await _showInviteFriendsSheet(isDark, textColor, sub);
                            },
                          ),
                        ),
                      ],
                    ),
                    if (_withFriends && _selectedFriendIds.isNotEmpty) ...[
                      const SizedBox(height: 40),
                      Text(
                        'Invited friends',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 24),
                      ..._friends
                          .where((f) => _selectedFriendIds.contains(f.uid))
                          .map(
                            (f) => Padding(
                              padding: const EdgeInsets.only(bottom: 20),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  ClipOval(
                                    child: InnProfilePhoto(
                                      profilePhotoUrl: f.profilePhotoUrl,
                                      radius: 28,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          f.name,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: textColor,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          f.username,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: sub,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () {
                                      setState(() {
                                        _selectedFriendIds.remove(f.uid);
                                      });
                                    },
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 20,
                                      color: sub,
                                    ),
                                    tooltip: 'Remove',
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ],
                ),
              ),
            ),
            SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isCreating
                      ? null
                      : () async {
                          HapticFeedback.lightImpact();
                          if (_withFriends) {
                            if (_selectedFriendIds.isNotEmpty) {
                              setState(() => _step = 3);
                            } else {
                              await _showInviteFriendsSheet(
                                  isDark, textColor, sub);
                            }
                          } else {
                            setState(() => _step = 3);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: innGreen,
                    disabledBackgroundColor:
                        Color.lerp(innGreen, Colors.black, 0.12),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(29),
                    ),
                    elevation: 0,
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
                      : const Text('Next'),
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
      final id = await _planService.createHostedPlan(
        hostUid: widget.user.uid,
        template: _templateWithSelectedVendors(),
        isPublic: false,
      );
      await _reserveHostSlots(id);
      if (!mounted) return;

      if (_payWithCard) {
        setState(() => _isCreating = false);
        final paid = await _presentPaymobCheckout(planId: id);
        if (!mounted) return;
        if (paid != true) {
          await _planService.cancelHostedPlan(id);
          if (mounted) {
            setState(() {
              _isCreating = false;
              _step = 3;
            });
            if (!_paymobErrorSnackShown) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Payment was cancelled. You are back on checkout.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
          return;
        }
        await _planService.recordHostCashPayment(id, _calculateTotal(),
            method: 'card');
        if (mounted) {
          setState(() => _isCreating = false);
          _goToHostedPlanDetail(id);
        }
        return;
      }

      await _planService.recordHostCashPayment(id, _calculateTotal());
      if (mounted) {
        setState(() => _isCreating = false);
        _goToHostedPlanDetail(id);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isCreating = false);
        final msg = e is ApiException ? e.toUserMessage() : 'Error: $e';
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

  /// Modal sheet to pick friends; on submit, stays on "Who's in" step.
  Future<void> _showInviteFriendsSheet(
    bool isDark,
    Color textColor,
    Color sub,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final maxH = MediaQuery.of(ctx).size.height * 0.72;
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return SizedBox(
                height: maxH,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 10),
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.grey.shade600
                              : Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: Row(
                        children: [
                          const Spacer(),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(),
                            icon: Icon(
                              Icons.close_rounded,
                              color: sub,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Invite friends',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        'Tap to select who to invite.',
                        style: TextStyle(fontSize: 13, color: sub),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: _loadingFriends
                          ? const Center(
                              child: CircularProgressIndicator(color: innGreen),
                            )
                          : _friends.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(32),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.person_add_rounded,
                                          size: 56,
                                          color: Colors.grey.shade300,
                                        ),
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
                                          'Add friends from Community, then try again.',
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
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 24,
                                    vertical: 4,
                                  ),
                                  itemCount: _friends.length,
                                  itemBuilder: (context, i) {
                                    final f = _friends[i];
                                    final selected =
                                        _selectedFriendIds.contains(f.uid);
                                    return ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: Container(
                                        width: 56,
                                        height: 56,
                                        decoration: const BoxDecoration(
                                          shape: BoxShape.circle,
                                        ),
                                        child: ClipOval(
                                          child: InnProfilePhoto(
                                            profilePhotoUrl: f.profilePhotoUrl,
                                            radius: 28,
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
                                      subtitle: Text(
                                        f.username,
                                        style: TextStyle(
                                            fontSize: 13, color: sub),
                                      ),
                                      trailing: Icon(
                                        selected
                                            ? Icons.check_circle_rounded
                                            : Icons
                                                .radio_button_unchecked_rounded,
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
                                        setModalState(() {});
                                      },
                                    );
                                  },
                                ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                        child: SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _selectedFriendIds.isEmpty
                                ? null
                                : () {
                                    HapticFeedback.lightImpact();
                                    Navigator.of(ctx).pop();
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: innGreen,
                              disabledBackgroundColor:
                                  Color.lerp(innGreen, Colors.black, 0.12),
                              foregroundColor: Colors.white,
                              disabledForegroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(29),
                              ),
                              elevation: 0,
                            ),
                            child: const Text('Save'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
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
      if (!mounted) return;

      if (_payWithCard) {
        setState(() => _isCreating = false);
        final paid = await _presentPaymobCheckout(planId: id);
        if (!mounted) return;
        if (paid != true) {
          await _planService.cancelHostedPlan(id);
          if (mounted) {
            setState(() {
              _isCreating = false;
              _step = 3;
            });
            if (!_paymobErrorSnackShown) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Payment was cancelled. You are back on checkout.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            }
          }
          return;
        }
        await _planService.recordHostCashPayment(id, _calculateTotal(),
            method: 'card');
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
        return;
      }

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
        final msg = e is ApiException ? e.toUserMessage() : 'Error: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  double _calculateTotal() {
    double total = 0;
    _selectedVendors.forEach((activityIndex, vendor) {
      final offerings = vendor['offerings'];
      if (offerings is List && offerings.isNotEmpty) {
        final first = offerings[0];
        final val = first['price'];
        if (val is num) {
          total += val.toDouble();
        } else if (val is String) {
          total += double.tryParse(val) ?? 0;
        }
      }
    });
    return total;
  }

  ({String first, String last}) _billingNameParts() {
    final n = widget.user.name.trim();
    if (n.isEmpty) return (first: 'Host', last: 'User');
    final parts = n.split(RegExp(r'\s+'));
    if (parts.length == 1) return (first: parts[0], last: 'User');
    return (first: parts.first, last: parts.sublist(1).join(' '));
  }

  Map<String, dynamic> _paymobBillingBody() {
    final names = _billingNameParts();
    return {
      'email': widget.user.email.trim().isNotEmpty
          ? widget.user.email.trim()
          : 'customer@example.com',
      'phone_number': widget.user.phoneNumber.trim().isNotEmpty
          ? widget.user.phoneNumber.trim()
          : '+201000000000',
      'first_name': names.first,
      'last_name': names.last,
    };
  }

  /// Opens Paymob checkout. Returns `true` if the user completed payment in the webview.
  Future<bool> _presentPaymobCheckout({required String planId}) async {
    _paymobErrorSnackShown = false;
    final total = _calculateTotal();
    if (total <= 0) {
      if (mounted) {
        _paymobErrorSnackShown = true;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Total amount is too small to charge.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return false;
    }
    try {
      final session = await _apiService.createPaymobPaymentSession(
        purpose: 'host_plan',
        planId: planId,
        billingData: _paymobBillingBody(),
      );
      final iframeUrl = session['iframeUrl'] as String?;
      if (iframeUrl == null || iframeUrl.isEmpty) {
        throw Exception('Missing iframeUrl from payment session');
      }
      if (!mounted) return false;
      final paid = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          fullscreenDialog: true,
          builder: (_) => PaymobHostCheckoutScreen(iframeUrl: iframeUrl),
        ),
      );
      return paid == true;
    } catch (e) {
      if (mounted) {
        _paymobErrorSnackShown = true;
        final msg = e is ApiException
            ? e.toUserMessage()
            : 'Could not start card payment: $e';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
        );
      }
      return false;
    }
  }

  void _goToHostedPlanDetail(String planId) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(
        builder: (_) => HostedPlanDetailScreen(
          user: widget.user,
          hostedPlanId: planId,
        ),
      ),
      (route) => route.isFirst,
    );
  }

  Widget _buildCheckoutStep(bool isDark, Color textColor, Color sub) {
    final total = _calculateTotal();
    final participantCount = _withFriends ? (1 + _selectedFriendIds.length) : 1;
    final sharePerPerson = participantCount > 0 ? (total / participantCount) : total;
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
              setState(() => _step = 1);
            },
          ),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _privateFlowDashStepper(
              isDark,
              padding: const EdgeInsets.only(bottom: 32),
            ),
            Text(
              'Payment',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w700, color: textColor),
            ),
            const SizedBox(height: 3),
            Text(
              'How would you like to pay?',
              style: TextStyle(fontSize: 13, color: sub),
            ),
            const SizedBox(height: 32),
            _OptionTile(
              icon: Icons.credit_card_rounded,
              title: 'Pay with Card',
              subtitle: '',
              selected: _payWithCard,
              isDark: isDark,
              textColor: _payWithCard ? textColor : textColor.withOpacity(0.85),
              sub: _payWithCard ? sub : sub.withOpacity(0.85),
              onTap: () {
                HapticFeedback.mediumImpact();
                setState(() => _payWithCard = true);
              },
            ),
            const SizedBox(height: 12),
            _OptionTile(
              icon: Icons.payments_outlined,
              title: 'Pay Cash',
              subtitle: '',
              selected: !_payWithCard,
              isDark: isDark,
              textColor: !_payWithCard ? textColor : textColor.withOpacity(0.85),
              sub: !_payWithCard ? sub : sub.withOpacity(0.85),
              onTap: () {
                HapticFeedback.mediumImpact();
                setState(() => _payWithCard = false);
              },
            ),
            const Spacer(),
            // Total Price Section
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total Price',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      Text(
                        'EGP ${total.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: textColor,
                        ),
                      ),
                    ],
                  ),
                  if (_withFriends) ...[
                    const SizedBox(height: 6),
                    RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 13,
                          color: sub,
                          fontWeight: FontWeight.w500,
                        ),
                        children: [
                          const TextSpan(text: 'Each one will pay '),
                          TextSpan(
                            text: '${sharePerPerson.toStringAsFixed(0)} EGP',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),
            SafeArea(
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
                  style: ElevatedButton.styleFrom(
                    backgroundColor: innGreen,
                    disabledBackgroundColor:
                        Color.lerp(innGreen, Colors.black, 0.12),
                    foregroundColor: Colors.white,
                    disabledForegroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(29),
                    ),
                    elevation: 0,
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
                      : const Text('Reserve and Continue'),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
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
    final minPrice = vendor['priceRangeMin'] ?? vendor['price_range_min'];
    final maxPrice = vendor['priceRangeMax'] ?? vendor['price_range_max'];
    final avgRatingRaw = vendor['averageRating'] ?? vendor['average_rating'];
    final ratingCountRaw = vendor['ratingCount'] ?? vendor['rating_count'];
    final avgRating = avgRatingRaw is num
        ? avgRatingRaw.toDouble()
        : double.tryParse(avgRatingRaw?.toString() ?? '');
    final ratingCount = ratingCountRaw is num
        ? ratingCountRaw.toInt()
        : int.tryParse(ratingCountRaw?.toString() ?? '');
    String priceStr = '';
    if (minPrice != null && maxPrice != null) {
      priceStr = 'EGP $minPrice – $maxPrice';
    } else if (minPrice != null) {
      priceStr = 'From EGP $minPrice';
    }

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
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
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
                  if (avgRating != null && (ratingCount ?? 0) > 0)
                    Text(
                      'Rating ${avgRating.toStringAsFixed(1)} (${ratingCount.toString()})',
                      style: TextStyle(fontSize: 12, color: sub),
                    )
                  else
                    Text(
                      'No ratings yet',
                      style: TextStyle(fontSize: 12, color: sub),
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
      // User chose this venue — fetch reserved times (no pre-fetch for others).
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

    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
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
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Text(
          'Loading available times...',
          style: TextStyle(fontSize: 12, color: widget.sub),
        ),
      );
    }

    final slots = _buildAvailableSlots(hours, slotMinutes);

    if (slots.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Text(
          _loadingReserved
              ? 'Loading available times...'
              : 'No available times in the next 7 days.',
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
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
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
          const SizedBox(height: 8),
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
          const SizedBox(height: 12),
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

// ── Option tile (for "alone or friends") ──────────────────────────────────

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
    final hasSubtitle = subtitle.trim().isNotEmpty;
    return Material(
      color: selected
          ? innGreen.withOpacity(0.08)
          : Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? innGreen
              : (isDark ? Colors.grey.shade800 : Colors.grey.shade200),
          width: selected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(8),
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
                child: hasSubtitle
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: textColor)),
                          const SizedBox(height: 2),
                          Text(subtitle,
                              style: TextStyle(fontSize: 13, color: sub)),
                        ],
                      )
                    : Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
              ),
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
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: ElevatedButton(
            onPressed: widget.onDone,
            style: ElevatedButton.styleFrom(
              backgroundColor: innGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(29),
              ),
              elevation: 0,
            ),
            child: const Text('View my plan'),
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
