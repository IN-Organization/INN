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
import 'package:app/formatting/price_display.dart';
import 'package:app/user/widgets/vendor_slot_calendar.dart';
import 'package:app/widgets/inn_data_aware_image.dart';
import 'package:app/widgets/vendor_place_photo_lightbox.dart';
import 'package:app/widgets/vendor_profile_cover_header.dart';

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

  String _formatHm12(DateTime dt) {
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    return '$hour12:$min $period';
  }

  String _formatSlotRangeLabel(DateTime start, DateTime end) {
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
      'Dec',
    ];
    final date = '${months[start.month - 1]} ${start.day}';
    final startLabel = _formatHm12(start);
    final endLabel = _formatHm12(end);
    if (startLabel == endLabel) return '$date at $startLabel';
    return '$date, $startLabel–$endLabel';
  }

  bool _slotsOverlap(
    DateTime startA,
    DateTime endA,
    DateTime startB,
    DateTime endB,
  ) {
    return startA.isBefore(endB) && startB.isBefore(endA);
  }

  /// First other activity whose selected slot overlaps [start]–[end], if any.
  PlanActivity? _conflictingActivityForSlot(
    int activityIndex,
    DateTime start,
    DateTime end,
  ) {
    final activities = widget.template.activities;
    for (final entry in _selectedSlotStartByActivity.entries) {
      final otherIndex = entry.key;
      if (otherIndex == activityIndex) continue;
      final otherStart = entry.value;
      final otherEnd = _selectedSlotEndByActivity[otherIndex];
      if (otherEnd == null) continue;
      if (_slotsOverlap(start, end, otherStart, otherEnd)) {
        return activities[otherIndex];
      }
    }
    return null;
  }

  Future<void> _showSlotConflictDialog({
    required String conflictingActivityName,
    required String slotLabel,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final dlgColor =
            Theme.of(ctx).textTheme.bodyLarge?.color ?? Colors.black87;
        return AlertDialog(
          title: const Text('Time already booked'),
          content: Text(
            '$slotLabel is already set for “$conflictingActivityName”. '
            'Pick a different time.',
            style: TextStyle(
              height: 1.45,
              color: dlgColor.withValues(alpha: 0.88),
              fontSize: 15,
            ),
          ),
          actions: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  Future<bool> _trySelectActivitySlot(
    int activityIndex,
    Map<String, dynamic> vendor,
    DateTime start,
    DateTime end,
  ) async {
    final conflict = _conflictingActivityForSlot(activityIndex, start, end);
    if (conflict != null) {
      HapticFeedback.mediumImpact();
      await _showSlotConflictDialog(
        conflictingActivityName: conflict.name,
        slotLabel: _formatSlotRangeLabel(start, end),
      );
      return false;
    }
    HapticFeedback.selectionClick();
    if (!mounted) return false;
    setState(() {
      _selectedVendors[activityIndex] = vendor;
      _selectedSlotStartByActivity[activityIndex] = start;
      _selectedSlotEndByActivity[activityIndex] = end;
    });
    return true;
  }

  void _onActivityVendorTapped(
    int activityIndex,
    Map<String, dynamic> vendor,
    bool isDark,
    Color textColor,
    Color sub,
  ) {
    final vendorUid = (vendor['uid'] ?? vendor['id'])?.toString();
    final vendorIsReservable =
        vendor['isReservable'] == true || vendor['is_reservable'] == true;

    HapticFeedback.selectionClick();

    if (!vendorIsReservable) {
      setState(() {
        final previousVendor = _selectedVendors[activityIndex];
        _selectedVendors[activityIndex] = vendor;
        final previousUid =
            (previousVendor?['uid'] ?? previousVendor?['id'])?.toString();
        if (previousUid != null && previousUid != vendorUid) {
          _selectedSlotStartByActivity.remove(activityIndex);
          _selectedSlotEndByActivity.remove(activityIndex);
        }
      });
      return;
    }

    final previousVendor = _selectedVendors[activityIndex];
    final previousUid =
        (previousVendor?['uid'] ?? previousVendor?['id'])?.toString();
    final vendorChanged = previousUid != null && previousUid != vendorUid;

    setState(() {
      _selectedVendors[activityIndex] = vendor;
      if (vendorChanged) {
        _selectedSlotStartByActivity.remove(activityIndex);
        _selectedSlotEndByActivity.remove(activityIndex);
      }
    });

    _showVendorSlotBottomSheet(
      activityIndex: activityIndex,
      vendor: vendor,
      isDark: isDark,
      textColor: textColor,
      sub: sub,
      initialSlotStart: vendorChanged
          ? null
          : _selectedSlotStartByActivity[activityIndex],
    );
  }

  Future<void> _showVendorSlotBottomSheet({
    required int activityIndex,
    required Map<String, dynamic> vendor,
    required bool isDark,
    required Color textColor,
    required Color sub,
    DateTime? initialSlotStart,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _PlanVendorSlotPickSheet(
        vendor: vendor,
        isDark: isDark,
        textColor: textColor,
        sub: sub,
        initialSlotStart: initialSlotStart,
        onConfirm: (start, end) =>
            _trySelectActivitySlot(activityIndex, vendor, start, end),
      ),
    );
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
      body: Padding(
        padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
        child: _loadingVendors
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
                      padding: const EdgeInsets.fromLTRB(0, 12, 0, 16),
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
    final hasVendors = vendors.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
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
          const SizedBox(height: 12),
          if (!hasVendors)
            Text(
              'No matching venues',
              style: TextStyle(fontSize: 14, color: sub),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < vendors.length; i++) ...[
                    if (i > 0) const SizedBox(width: 12),
                    Builder(
                      builder: (context) {
                        final vendor = vendors[i];
                        final vendorUid =
                            (vendor['uid'] ?? vendor['id'])?.toString();
                        final selectedUid = (selectedVendor?['uid'] ??
                                selectedVendor?['id'])
                            ?.toString();
                        final vendorIsReservable =
                            vendor['isReservable'] == true ||
                                vendor['is_reservable'] == true;
                        final isSelected = vendorUid != null &&
                            vendorUid == selectedUid &&
                            (!vendorIsReservable ||
                                _selectedSlotStartByActivity
                                    .containsKey(activityIndex));

                        return _VendorSelectionCard(
                          vendor: vendor,
                          isSelected: isSelected,
                          isDark: isDark,
                          textColor: textColor,
                          sub: sub,
                          onTap: () => _onActivityVendorTapped(
                            activityIndex,
                            vendor,
                            isDark,
                            textColor,
                            sub,
                          ),
                        );
                      },
                    ),
                  ],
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
    final payButtonLabel =
        _payWithCard ? 'Pay with Card' : 'Pay Cash';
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
              'Checkout',
              style: TextStyle(
                  fontSize: 22, fontWeight: FontWeight.w700, color: textColor),
            ),
            const SizedBox(height: 32),
            Text(
              'Payment method',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
            const SizedBox(height: 12),
            _CheckoutPaymentMethods(
              isDark: isDark,
              textColor: textColor,
              payWithCard: _payWithCard,
              onSelectCard: () {
                HapticFeedback.mediumImpact();
                setState(() => _payWithCard = true);
              },
              onSelectCash: () {
                HapticFeedback.mediumImpact();
                setState(() => _payWithCard = false);
              },
            ),
            const Spacer(),
            _CheckoutPriceSummary(
              total: total,
              host: widget.user,
              participantCount: participantCount,
              invitedFriends: _withFriends && _selectedFriendIds.isNotEmpty
                  ? _friends
                      .where((f) => _selectedFriendIds.contains(f.uid))
                      .toList()
                  : const [],
              sharePerPerson: sharePerPerson,
              isDark: isDark,
              textColor: textColor,
              sub: sub,
            ),
            const SizedBox(height: 32),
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
                      : Text(payButtonLabel),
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

// ── Vendor selection card (horizontal scroll) ─────────────────────────────

class _VendorSelectionCard extends StatelessWidget {
  final Map<String, dynamic> vendor;
  final bool isSelected;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final VoidCallback onTap;

  const _VendorSelectionCard({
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
        width: 148,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: ColoredBox(
                      color: isDark
                          ? const Color(0xFF252525)
                          : Colors.grey.shade100,
                      child: SizedBox(
                        width: 70,
                        height: 70,
                        child: _VendorSelectionCard._vendorImage(
                          imageUrl,
                          isDark,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: textColor,
                      height: 1.2,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (priceStr.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      priceStr,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: sub,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: Icon(
                isSelected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: isSelected
                    ? innGreen
                    : (isDark ? Colors.grey.shade600 : Colors.grey.shade400),
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _vendorImage(
    String url,
    bool isDark, {
    BoxFit fit = BoxFit.cover,
  }) {
    final placeholder = Container(
      color: isDark ? const Color(0xFF252525) : Colors.grey.shade100,
      child: Icon(Icons.store_outlined, size: 20, color: Colors.grey.shade400),
    );
    if (url.isEmpty) return placeholder;
    if (url.startsWith('data:image')) {
      try {
        final b64 = url.contains(',') ? url.split(',').last : url;
        return Image.memory(
          base64Decode(b64),
          fit: fit,
          errorBuilder: (_, __, ___) => placeholder,
        );
      } catch (_) {
        return placeholder;
      }
    }
    return Image.network(
      url,
      fit: fit,
      errorBuilder: (_, __, ___) => placeholder,
    );
  }
}

// ── Vendor slot pick bottom sheet (single-activity style) ───────────────

String _planVendorStr(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    final s = o.toString().trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

int? _planVendorInt(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    if (o is int) return o;
    if (o is num) return o.toInt();
    final p = int.tryParse(o.toString());
    if (p != null) return p;
  }
  return null;
}

double? _planVendorDouble(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    if (o is double) return o;
    if (o is num) return o.toDouble();
    final p = double.tryParse(o.toString());
    if (p != null) return p;
  }
  return null;
}

List<String> _planVendorPlacePhotos(Map<String, dynamic> m) {
  final raw = m['placePhotoUrls'] ?? m['place_photo_urls'];
  if (raw == null) return [];
  final List<dynamic> list;
  if (raw is List) {
    list = raw;
  } else if (raw is String) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      list = decoded;
    } catch (_) {
      return [];
    }
  } else {
    return [];
  }
  return list
      .map((e) => e.toString().trim())
      .where((s) => s.isNotEmpty)
      .take(3)
      .toList();
}

List<String> _planVendorCategories(Map<String, dynamic> m) {
  final raw = m['activityCategories'] ?? m['activity_categories'];
  if (raw is! List) return [];
  return raw
      .map((e) => e.toString().trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

List<Map<String, dynamic>> _planVendorReservedSlots(Map<String, dynamic> m) {
  final raw = m['reservedSlots'] ?? m['reserved_slots'];
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final e in raw) {
    if (e is Map) out.add(Map<String, dynamic>.from(e));
  }
  return out;
}

Map<String, DayHours> _planVendorOperatingHours(Map<String, dynamic> m) {
  final oh = m['operatingHours'] ?? m['operating_hours'];
  if (oh is! Map) return defaultOperatingHours;
  final out = <String, DayHours>{};
  for (final e in oh.entries) {
    final val = e.value;
    out[e.key.toString()] = DayHours.fromMap(
      val is Map<String, dynamic> ? val : null,
    );
  }
  return out.isEmpty ? defaultOperatingHours : out;
}

List<Map<String, dynamic>> _planVendorOfferings(Map<String, dynamic> m) {
  final raw = m['offerings'];
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final e in raw) {
    if (e is Map) out.add(Map<String, dynamic>.from(e));
  }
  return out;
}

String _planFooterOfferingTitle(
  List<Map<String, dynamic>> offerings,
  String displayName,
) {
  if (offerings.isNotEmpty) {
    final n = _planVendorStr(offerings.first,
        ['name', 'title', 'offeringName', 'offering_name']);
    if (n.isNotEmpty) return n;
    return 'Offering';
  }
  return displayName;
}

String _planFooterOfferingPriceLine(
  List<Map<String, dynamic>> offerings,
  Map<String, dynamic> vendor,
) {
  if (offerings.isNotEmpty) {
    final price = offerings.first['price'];
    if (price != null) return formatPriceEgp(price);
  }
  return formatVendorPriceLabelFromMap(vendor);
}

String _planVendorSlotLabelFromStart(DateTime start) {
  final h24 = start.hour;
  final hour12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
  final period = h24 < 12 ? 'AM' : 'PM';
  return '$hour12:${start.minute.toString().padLeft(2, '0')} $period';
}

class _PlanVendorSlotPickSheet extends StatefulWidget {
  final Map<String, dynamic> vendor;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final DateTime? initialSlotStart;
  final Future<bool> Function(DateTime start, DateTime end) onConfirm;

  const _PlanVendorSlotPickSheet({
    required this.vendor,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.initialSlotStart,
    required this.onConfirm,
  });

  @override
  State<_PlanVendorSlotPickSheet> createState() =>
      _PlanVendorSlotPickSheetState();
}

class _PlanVendorSlotPickSheetState extends State<_PlanVendorSlotPickSheet> {
  final InnApiService _api = InnApiService();
  late Map<String, dynamic> _vendor;
  bool _loading = true;
  DateTime? _slotDay;
  String? _slotLabel;
  bool _confirming = false;

  @override
  void initState() {
    super.initState();
    _vendor = Map<String, dynamic>.from(widget.vendor);
    final init = widget.initialSlotStart;
    if (init != null) {
      _slotDay = DateTime(init.year, init.month, init.day);
      _slotLabel = _planVendorSlotLabelFromStart(init);
    }
    _loadVendor();
  }

  Future<void> _loadVendor() async {
    final vendorId =
        (_vendor['uid'] ?? _vendor['id'])?.toString().trim() ?? '';
    if (vendorId.isEmpty) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final details =
          await _api.getVendorById(vendorId, bypassCache: true);
      if (!mounted) return;
      if (details != null) {
        setState(() {
          _vendor = {..._vendor, ...details};
          _loading = false;
        });
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _onConfirmPressed() async {
    if (_confirming) return;
    if (_slotDay == null || (_slotLabel ?? '').isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tap an available time slot.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final start = slotStartFromLabel(_slotDay!, _slotLabel!);
    if (start == null) return;
    final slotMin = _planVendorInt(_vendor,
            ['reservationSlotMinutes', 'reservation_slot_minutes']) ??
        60;
    final end = start.add(Duration(minutes: slotMin <= 0 ? 60 : slotMin));
    setState(() => _confirming = true);
    final ok = await widget.onConfirm(start, end);
    if (!mounted) return;
    setState(() => _confirming = false);
    if (ok) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final sheetSurface = widget.isDark
        ? const Color(0xFF1A1A1A)
        : Theme.of(context).colorScheme.surface;
    final displayName = _planVendorStr(
        _vendor, ['businessName', 'business_name', 'name']);
    final logoUrl = _planVendorStr(_vendor, [
      'profilePhotoUrl',
      'profile_photo_url',
      'coverPhotoUrl',
      'cover_photo_url',
    ]);
    final locationLine = _planVendorStr(_vendor, [
      'venueLocation',
      'venue_location',
      'location',
      'businessAddress',
      'business_address',
    ]);
    final desc = _planVendorStr(_vendor, ['description']);
    final capacity =
        _planVendorInt(_vendor, ['capacity', 'defaultCapacity', 'default_capacity']);
    final categories = _planVendorCategories(_vendor);
    final ratingCount =
        _planVendorInt(_vendor, ['ratingCount', 'rating_count']) ?? 0;
    final averageRating =
        _planVendorDouble(_vendor, ['averageRating', 'average_rating']) ?? 0;
    final placePhotos = _planVendorPlacePhotos(_vendor);
    final reserved = _planVendorReservedSlots(_vendor);
    final hoursMap = _planVendorOperatingHours(_vendor);
    final slotMin =
        _planVendorInt(_vendor, ['reservationSlotMinutes', 'reservation_slot_minutes']) ??
            60;
    final offerings = _planVendorOfferings(_vendor);
    final footerTitle =
        _planFooterOfferingTitle(offerings, displayName);
    final priceLine = _planFooterOfferingPriceLine(offerings, _vendor);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: ColoredBox(
          color: sheetSurface,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(
                    child: CircularProgressIndicator(color: innGreen),
                  ),
                )
              else ...[
                VendorProfileCoverHeader(
                  topInset: 0,
                  belowSafe: 8,
                  showGradient: false,
                  showStatCards: false,
                  isDark: widget.isDark,
                  textColor: widget.textColor,
                  sub: widget.sub,
                  displayName:
                      displayName.isNotEmpty ? displayName : 'Vendor',
                  locationLine: locationLine,
                  logoUrl: logoUrl.isEmpty ? null : logoUrl,
                  capacity: capacity,
                  categories: categories,
                  averageRating: averageRating,
                  ratingCount: ratingCount,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (desc.isNotEmpty)
                        Text(
                          desc,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.45,
                            color: widget.sub,
                          ),
                        ),
                      if (placePhotos.isNotEmpty) ...[
                        if (desc.isNotEmpty) const SizedBox(height: 22),
                        SizedBox(
                          height: 100,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: placePhotos.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, i) {
                              final urls = placePhotos;
                              return SizedBox(
                                width: 100,
                                height: 100,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: InkWell(
                                    onTap: () =>
                                        showVendorPlacePhotoLightbox(
                                      context,
                                      urls: urls,
                                      initialIndex: i,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: InnDataAwareImage(
                                        imageUrl: urls[i],
                                        fit: BoxFit.cover,
                                        placeholder:
                                            ColoredBox(color: sheetSurface),
                                        errorWidget: ColoredBox(
                                          color: sheetSurface,
                                          child: Icon(
                                            Icons.image_not_supported_outlined,
                                            color: widget.sub,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (desc.isNotEmpty || placePhotos.isNotEmpty)
                        const SizedBox(height: 40),
                      VendorSlotCalendar(
                        textColor: widget.textColor,
                        sub: widget.sub,
                        operatingHours: hoursMap,
                        slotMinutes: slotMin,
                        reserved: reserved,
                        selectedSlotDay: _slotDay,
                        selectedSlotLabel: _slotLabel,
                        onSlotSelected: (day, label) {
                          setState(() {
                            _slotDay =
                                DateTime(day.year, day.month, day.day);
                            _slotLabel = label;
                          });
                        },
                      ),
                      const SizedBox(height: 32),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: widget.isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade300,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              footerTitle,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: widget.textColor,
                              ),
                            ),
                          ),
                          if (priceLine.isNotEmpty)
                            Text(
                              priceLine,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                                color: widget.textColor,
                                height: 1.1,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              Material(
                color: sheetSurface,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                    child: Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _confirming
                                ? null
                                : () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: widget.textColor,
                              side: BorderSide(
                                color: widget.isDark
                                    ? Colors.grey.shade700
                                    : Colors.grey.shade300,
                              ),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text(
                              'Cancel',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed:
                                _confirming ? null : _onConfirmPressed,
                            style: FilledButton.styleFrom(
                              backgroundColor: innGreen,
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: _confirming
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text(
                                    'Confirm',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Checkout price summary ────────────────────────────────────────────────

class _CheckoutPriceSummary extends StatelessWidget {
  final double total;
  final AppUser host;
  final int participantCount;
  final List<AppUser> invitedFriends;
  final double sharePerPerson;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _CheckoutPriceSummary({
    required this.total,
    required this.host,
    required this.participantCount,
    required this.invitedFriends,
    required this.sharePerPerson,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final showSplit = invitedFriends.isNotEmpty;
    final participantPhotos = <String?>[
      host.profilePhotoUrl,
      ...invitedFriends.map((f) => f.profilePhotoUrl),
    ];
    final totalParticipants = participantPhotos.length;
    final displayCount =
        showSplit ? (totalParticipants > 3 ? 3 : totalParticipants) : 0;
    final overflow = showSplit ? totalParticipants - displayCount : 0;
    final ringColor =
        isDark ? Theme.of(context).scaffoldBackgroundColor : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                'Total plan price',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
            ),
            Text(
              '${total.toStringAsFixed(0)} EGP',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ],
        ),
        if (showSplit) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                height: 28,
                width: (displayCount - 1) * 20.0 + 28,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: List.generate(displayCount, (index) {
                    return Positioned(
                      left: index * 20.0,
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: ringColor, width: 2),
                        ),
                        child: InnProfilePhoto(
                          profilePhotoUrl: participantPhotos[index],
                          radius: 14,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 10),
              if (overflow > 0) ...[
                Text(
                  '+$overflow',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: sub,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  'Divided on $participantCount · ${sharePerPerson.toStringAsFixed(0)} EGP each',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: sub,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

// ── Checkout payment methods ──────────────────────────────────────────────

class _CheckoutPaymentMethods extends StatelessWidget {
  final bool isDark;
  final Color textColor;
  final bool payWithCard;
  final VoidCallback onSelectCard;
  final VoidCallback onSelectCash;

  const _CheckoutPaymentMethods({
    required this.isDark,
    required this.textColor,
    required this.payWithCard,
    required this.onSelectCard,
    required this.onSelectCash,
  });

  @override
  Widget build(BuildContext context) {
    final borderColor =
        isDark ? Colors.grey.shade700 : Colors.grey.shade300;
    final dividerColor =
        isDark ? Colors.grey.shade800 : Colors.grey.shade200;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        children: [
          _CheckoutPaymentMethodRow(
            title: 'Pay Cash',
            selected: !payWithCard,
            textColor: textColor,
            isDark: isDark,
            onTap: onSelectCash,
          ),
          Divider(height: 1, thickness: 1, color: dividerColor),
          _CheckoutPaymentMethodRow(
            title: 'Pay with Card',
            selected: payWithCard,
            textColor: textColor,
            isDark: isDark,
            onTap: onSelectCard,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'assets/visa-logo',
                  height: 14,
                  fit: BoxFit.contain,
                ),
                const SizedBox(width: 8),
                Image.asset(
                  'assets/mastercard-logo.png',
                  height: 18,
                  fit: BoxFit.contain,
                ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: dividerColor),
          _CheckoutPaymentMethodRow(
            title: 'Pay with Valu',
            titleBadge: '(soon)',
            subtitle: 'Pay in 4 payments at 0% interest.',
            selected: false,
            enabled: false,
            textColor: textColor,
            isDark: isDark,
            onTap: () {},
            trailing: Image.asset(
              'assets/valu-logo',
              height: 18,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutPaymentMethodRow extends StatelessWidget {
  final String title;
  final String? titleBadge;
  final String? subtitle;
  final bool selected;
  final bool enabled;
  final Color textColor;
  final bool isDark;
  final VoidCallback onTap;
  final Widget? trailing;

  const _CheckoutPaymentMethodRow({
    required this.title,
    this.titleBadge,
    this.subtitle,
    required this.selected,
    this.enabled = true,
    required this.textColor,
    required this.isDark,
    required this.onTap,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final radioBorder =
        isDark ? Colors.grey.shade500 : Colors.grey.shade400;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final effectiveTextColor = enabled
        ? textColor
        : textColor.withValues(alpha: isDark ? 0.38 : 0.42);
    final effectiveSubColor = enabled
        ? sub
        : sub.withValues(alpha: isDark ? 0.38 : 0.42);
    final effectiveRadioBorder = enabled
        ? radioBorder
        : radioBorder.withValues(alpha: isDark ? 0.45 : 0.55);
    final hasSubtitle = subtitle != null && subtitle!.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(
            crossAxisAlignment:
                hasSubtitle ? CrossAxisAlignment.start : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.only(top: hasSubtitle ? 1 : 0),
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected && enabled ? innGreen : Colors.transparent,
                      border: selected && enabled
                          ? null
                          : Border.all(color: effectiveRadioBorder, width: 1.5),
                    ),
                    child: selected && enabled
                        ? Center(
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.white,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: hasSubtitle
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  title,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: effectiveTextColor,
                                  ),
                                ),
                              ),
                              if (titleBadge != null &&
                                  titleBadge!.trim().isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Text(
                                  titleBadge!,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: effectiveSubColor,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: effectiveSubColor,
                              height: 1.3,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: effectiveTextColor,
                        ),
                      ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                Padding(
                  padding: EdgeInsets.only(top: hasSubtitle ? 1 : 0),
                  child: Opacity(
                    opacity: enabled ? 1 : (isDark ? 0.38 : 0.42),
                    child: trailing!,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Option tile (for "alone or friends") ──────────────────────────────────

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final bool showIcon;
  final bool highlightBackground;
  final Color textColor;
  final Color sub;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    this.showIcon = true,
    this.highlightBackground = true,
    required this.textColor,
    required this.sub,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasSubtitle = subtitle.trim().isNotEmpty;
    final surfaceColor = highlightBackground && selected
        ? innGreen.withOpacity(0.08)
        : Theme.of(context).cardColor;
    return Material(
      color: surfaceColor,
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
              if (showIcon) ...[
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
              ],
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
                      username,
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
