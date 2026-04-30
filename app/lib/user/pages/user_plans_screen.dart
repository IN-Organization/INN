import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/create_plan_screen.dart';
import 'package:app/widgets/hosting_blocked_dialog.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/user/pages/my_reservations_screen.dart';

/// Same completed / published / cancelled styling as [HostedPlanDetailScreen] Activities badge.
const Color _kHostedPlanCompletedGreen = Color(0xFF01A669);

/// My Bookings → Plans tab: same 108×108 tile image as Activities cards ([MyBookingsListView]).
const String _kHostedPlanTileImageAsset = 'assets/hosted plan.png';

Widget _myPlansHostedStatusBadge(String status) {
  final s = status.toLowerCase();
  Color color;
  String label;
  switch (s) {
    case 'published':
      color = innGreen;
      label = 'Active';
      break;
    case 'cancelled':
      color = Colors.red.shade600;
      label = 'Cancelled';
      break;
    case 'completed':
      color = _kHostedPlanCompletedGreen;
      label = 'Completed';
      break;
    default:
      color = Colors.grey.shade600;
      label = status.isEmpty ? 'Draft' : status;
  }

  const double dot = 16;
  const double iconSz = 11;

  Widget leadingGlyph() {
    if (s == 'completed') {
      return Container(
        width: dot,
        height: dot,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: _kHostedPlanCompletedGreen,
          shape: BoxShape.circle,
        ),
        child: const Icon(Icons.check_rounded, size: iconSz, color: Colors.white),
      );
    }
    if (s == 'published') {
      return Container(
        width: dot,
        height: dot,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: innGreen.withOpacity(0.18),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.bolt_rounded, size: iconSz, color: innGreen),
      );
    }
    if (s == 'cancelled') {
      return Container(
        width: dot,
        height: dot,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.red.shade600.withOpacity(0.18),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.close_rounded, size: iconSz, color: Colors.red.shade600),
      );
    }
    return Container(
      width: dot,
      height: dot,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.flag_outlined, size: iconSz, color: color),
    );
  }

  final Color labelColor = s == 'completed' ? _kHostedPlanCompletedGreen : color;

  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      leadingGlyph(),
      const SizedBox(width: 5),
      Text(
        label,
        style: TextStyle(
          color: labelColor,
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
          height: 1.1,
          letterSpacing: -0.15,
        ),
      ),
    ],
  );
}

class UserPlansScreen extends StatefulWidget {
  final AppUser user;

  const UserPlansScreen({super.key, required this.user});

  @override
  State<UserPlansScreen> createState() => _UserPlansScreenState();
}

class _UserPlansScreenState extends State<UserPlansScreen>
    with SingleTickerProviderStateMixin {
  final PlanService _planService = PlanService();
  final ScrollController _plansScrollController = ScrollController();
  /// Nullable so hot reload can recover: [initState] is not re-run, but [reassemble] is.
  TabController? _bookingsTabController;

  void _ensureBookingsTabController() {
    _bookingsTabController ??= TabController(length: 2, vsync: this);
  }

  ({bool canHostNew, String? blockingPlanId})? _cachedHostingStatus;
  DateTime? _cachedHostingStatusAt;
  static const Duration _hostingStatusTtl = Duration(seconds: 45);
  final Map<String, int> _localSubmittedVendorRatings = <String, int>{};
  final Map<String, int> _localSubmittedPlanActivityRatings = <String, int>{};
  List<Map<String, dynamic>> _myBookingsForRatings = const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _ensureBookingsTabController();
    _plansScrollController.addListener(_onPlansScrollNearEnd);
    unawaited(_loadMyBookingsForRatings());
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureBookingsTabController();
  }

  @override
  void dispose() {
    _bookingsTabController?.dispose();
    _plansScrollController.removeListener(_onPlansScrollNearEnd);
    _plansScrollController.dispose();
    super.dispose();
  }

  void _onPlansScrollNearEnd() {
    if (!_plansScrollController.hasClients) return;
    final pos = _plansScrollController.position;
    if (!pos.hasPixels || !pos.hasViewportDimension) return;
    if (pos.maxScrollExtent <= 0) return;
    if (pos.pixels < pos.maxScrollExtent - 400) return;
    PlanService.loadMoreMyHostedPlansSession();
  }

  DateTime? _parseLocalTime(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    return DateTime.tryParse(s)?.toLocal();
  }

  bool _canRateBooking(Map<String, dynamic> map) {
    final stars = map['ratingStars'] ?? map['rating_stars'];
    if (stars != null) return false;
    final tripEndAt = _parseLocalTime(map['tripEndAt'] ?? map['trip_end_at']);
    final scheduledStart =
        _parseLocalTime(map['scheduledStart'] ?? map['scheduled_start']);
    final effectiveEnd = tripEndAt ?? scheduledStart?.add(const Duration(hours: 3));
    if (effectiveEnd == null) return false;
    return DateTime.now().isAfter(effectiveEnd);
  }

  Future<void> _loadMyBookingsForRatings() async {
    try {
      final rows = await _planService.getMyBookings();
      final items = rows
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      if (!mounted) return;
      setState(() {
        _myBookingsForRatings = items;
      });
    } catch (_) {}
  }

  Future<void> _openRateBookingDialog({
    required BuildContext context,
    required String vendorId,
    required String vendorName,
    required String? hostedPlanId,
    required String? planActivityId,
    String? bookingId,
  }) async {
    if (vendorId.trim().isEmpty) return;
    int stars = 0;
    String comment = '';
    bool sending = false;
    final rootContext = context;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade400,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Rate ${vendorName.trim().isEmpty ? 'vendor' : vendorName.trim()}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(5, (i) {
                    final selected = stars >= i + 1;
                    return IconButton(
                      onPressed:
                          sending ? null : () => setDialogState(() => stars = i + 1),
                      icon: Icon(
                        selected ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: selected ? Colors.amber.shade700 : Colors.grey.shade500,
                        size: 30,
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                TextField(
                  enabled: !sending,
                  maxLength: 300,
                  maxLines: 3,
                  onChanged: (v) => comment = v,
                  decoration: const InputDecoration(
                    hintText: 'Add a comment (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: sending ? null : () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: sending
                            ? null
                            : () async {
                                if (stars <= 0) {
                                  ScaffoldMessenger.of(rootContext).showSnackBar(
                                    const SnackBar(
                                      content: Text('Please select a star rating first.'),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                  return;
                                }
                                setDialogState(() => sending = true);
                                try {
                                  await PlanService().submitVendorRating(
                                    vendorId: vendorId.trim(),
                                    stars: stars,
                                    comment: comment.trim(),
                                    hostedPlanId: hostedPlanId,
                                    planActivityId: planActivityId,
                                    bookingId: bookingId?.trim().isNotEmpty == true
                                        ? bookingId!.trim()
                                        : null,
                                  );
                                  if (mounted && bookingId?.trim().isNotEmpty == true) {
                                    setState(() {
                                      _localSubmittedVendorRatings[bookingId!.trim()] = stars;
                                    });
                                  }
                                  if (mounted &&
                                      planActivityId != null &&
                                      planActivityId.trim().isNotEmpty) {
                                    setState(() {
                                      _localSubmittedPlanActivityRatings[
                                          planActivityId.trim()] = stars;
                                    });
                                  }
                                  unawaited(_loadMyBookingsForRatings());
                                  if (ctx.mounted) Navigator.of(ctx).pop();
                                  if (rootContext.mounted) {
                                    ScaffoldMessenger.of(rootContext).showSnackBar(
                                      const SnackBar(
                                        content: Text('Thanks! Your rating was submitted.'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                } catch (e) {
                                  if (rootContext.mounted) {
                                    ScaffoldMessenger.of(rootContext).showSnackBar(
                                      SnackBar(
                                        content: Text('Could not submit rating: $e'),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                  if (ctx.mounted) {
                                    setDialogState(() => sending = false);
                                  }
                                }
                              },
                        child: sending
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('Submit'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openPlanVendorRatingsSheet(HostedPlan plan) async {
    final planId = plan.id.trim();
    if (planId.isEmpty) return;
    final isPlanCompleted = plan.status.toLowerCase().trim() == 'completed';
    if (!isPlanCompleted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You can rate vendors only after the plan is completed.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    List<dynamic> rows;
    try {
      rows = await _planService.getMyBookings();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not load plan bookings: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HostedPlan resolvedPlan = plan;
    try {
      final fresh = await _planService.getHostedPlan(planId);
      if (fresh != null) {
        resolvedPlan = fresh;
      }
    } catch (_) {}
    final filtered = rows
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .where((m) =>
            (m['planId']?.toString() ?? m['plan_id']?.toString() ?? '').trim() ==
            planId)
        .toList();
    final targets = <Map<String, dynamic>>[];
    final activities = resolvedPlan.template.activities;
    if (activities.isNotEmpty) {
      for (final activity in activities) {
        final activityVendorId = (activity.vendorId ?? '').trim();
        final activityId = (activity.id ?? '').trim();
        Map<String, dynamic>? matchedBooking;
        if (activityId.isNotEmpty) {
          for (final row in filtered) {
            final rowPlanActivityId =
                (row['planActivityId']?.toString() ?? row['plan_activity_id']?.toString() ?? '')
                    .trim();
            if (rowPlanActivityId == activityId) {
              matchedBooking = row;
              break;
            }
          }
        }
        final bookingId = (matchedBooking?['id']?.toString() ??
                matchedBooking?['booking_id']?.toString() ??
                '')
            .trim();
        final resolvedVendorId = (activityVendorId.isNotEmpty
                ? activityVendorId
                : (matchedBooking?['vendorId']?.toString() ??
                    matchedBooking?['vendor_id']?.toString() ??
                    ''))
            .trim();
        if (resolvedVendorId.isEmpty) continue;
        final vendorName = (matchedBooking?['vendorName']?.toString() ??
                matchedBooking?['vendor_name']?.toString() ??
                matchedBooking?['businessName']?.toString() ??
                matchedBooking?['business_name']?.toString() ??
                'Vendor')
            .trim();
        final effectivePlanActivityId = activityId.isNotEmpty
            ? activityId
            : (matchedBooking?['planActivityId']?.toString() ??
                    matchedBooking?['plan_activity_id']?.toString() ??
                    '')
                .trim();
        targets.add({
          'booking': matchedBooking,
          'bookingId': bookingId,
          'vendorId': resolvedVendorId,
          'vendorName': vendorName,
          'vendorProfilePhotoUrl': (matchedBooking?['vendorProfilePhotoUrl']?.toString() ??
                  matchedBooking?['vendor_profile_photo_url']?.toString() ??
                  activity.vendorProfilePhotoUrl ??
                  '')
              .trim(),
          'activityName': activity.name.trim().isEmpty ? 'Activity' : activity.name.trim(),
          'planActivityId': effectivePlanActivityId,
        });
      }
    } else {
      for (final row in filtered) {
        final bookingId =
            (row['id']?.toString() ?? row['booking_id']?.toString() ?? '').trim();
        targets.add({
          'booking': row,
          'bookingId': bookingId,
          'vendorId':
              (row['vendorId']?.toString() ?? row['vendor_id']?.toString() ?? '').trim(),
          'vendorName': (row['vendorName']?.toString() ??
                  row['vendor_name']?.toString() ??
                  row['businessName']?.toString() ??
                  row['business_name']?.toString() ??
                  'Vendor')
              .trim(),
          'vendorProfilePhotoUrl': (row['vendorProfilePhotoUrl']?.toString() ??
                  row['vendor_profile_photo_url']?.toString() ??
                  '')
              .trim(),
          'activityName':
              (row['activityName']?.toString() ?? row['activity_name']?.toString() ?? 'Activity')
                  .trim(),
          'planActivityId':
              (row['planActivityId']?.toString() ?? row['plan_activity_id']?.toString() ?? '')
                  .trim(),
        });
      }
    }
    if (targets.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No vendor activities found for this plan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        final textColor =
            Theme.of(sheetContext).textTheme.bodyLarge?.color ?? Colors.black;
        final sub = Theme.of(sheetContext).brightness == Brightness.dark
            ? Colors.grey.shade400
            : Colors.grey.shade600;
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            int remaining = 0;
            for (final target in targets) {
              final map = target['booking'] as Map<String, dynamic>? ?? <String, dynamic>{};
              final bookingId = (target['bookingId']?.toString() ?? '').trim();
              final planActivityId = (target['planActivityId']?.toString() ?? '').trim();
              final ratingStarsRaw = map['ratingStars'] ?? map['rating_stars'];
              final backendRatingStars = ratingStarsRaw is num
                  ? ratingStarsRaw.toInt()
                  : int.tryParse(ratingStarsRaw?.toString() ?? '');
              final ratingStars = _localSubmittedVendorRatings[bookingId] ??
                  _localSubmittedPlanActivityRatings[planActivityId] ??
                  backendRatingStars;
              if (ratingStars == null) remaining++;
            }
            final allRated = remaining == 0;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade400,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Rate Vendors',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: targets.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, index) {
                          final target = targets[index];
                          final map =
                              target['booking'] as Map<String, dynamic>? ?? <String, dynamic>{};
                          final bookingId = (target['bookingId']?.toString() ?? '').trim();
                          final vendorId = (target['vendorId']?.toString() ?? '').trim();
                          final vendorName = (target['vendorName']?.toString() ?? 'Vendor').trim();
                          final vendorProfilePhotoUrl =
                              (target['vendorProfilePhotoUrl']?.toString() ?? '').trim();
                          final activityName =
                              (target['activityName']?.toString() ?? 'Activity').trim();
                          final planActivityId = target['planActivityId']?.toString();
                          final ratingStarsRaw = map['ratingStars'] ?? map['rating_stars'];
                          final backendRatingStars = ratingStarsRaw is num
                              ? ratingStarsRaw.toInt()
                              : int.tryParse(ratingStarsRaw?.toString() ?? '');
                          final ratingStars = _localSubmittedVendorRatings[bookingId] ??
                              _localSubmittedPlanActivityRatings[
                                  (planActivityId ?? '').trim()] ??
                              backendRatingStars;
                          final isUnrated = ratingStars == null;
                          final canRate = isPlanCompleted || _canRateBooking(map);
                          return Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(sheetContext).cardColor,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: FutureBuilder<Map<String, dynamic>?>(
                              future: (vendorId.isNotEmpty &&
                                      (vendorName.toLowerCase() == 'vendor' ||
                                          vendorProfilePhotoUrl.isEmpty))
                                  ? InnApiService().getVendorByIdMemo(vendorId)
                                  : Future.value(null),
                              builder: (context, vendorSnap) {
                                final fetched = vendorSnap.data ?? const <String, dynamic>{};
                                final resolvedVendorName = (() {
                                  if (vendorName.isNotEmpty &&
                                      vendorName.toLowerCase() != 'vendor') {
                                    return vendorName;
                                  }
                                  final b = (fetched['businessName'] ??
                                              fetched['business_name'] ??
                                              fetched['name'])
                                          ?.toString()
                                          .trim() ??
                                      '';
                                  return b.isEmpty ? 'Vendor' : b;
                                })();
                                final resolvedVendorPhotoUrl = (() {
                                  if (vendorProfilePhotoUrl.isNotEmpty) {
                                    return vendorProfilePhotoUrl;
                                  }
                                  return (fetched['vendorProfilePhotoUrl'] ??
                                              fetched['vendor_profile_photo_url'] ??
                                              fetched['profilePhotoUrl'] ??
                                              fetched['profile_photo_url'])
                                          ?.toString()
                                          .trim() ??
                                      '';
                                })();
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        ClipOval(
                                          child: resolvedVendorPhotoUrl.isEmpty
                                              ? Container(
                                                  width: 28,
                                                  height: 28,
                                                  color: Colors.grey.shade300,
                                                  child: Icon(
                                                    Icons.storefront_rounded,
                                                    size: 16,
                                                    color: Colors.grey.shade700,
                                                  ),
                                                )
                                              : CachedNetworkImage(
                                                  imageUrl: resolvedVendorPhotoUrl,
                                                  width: 28,
                                                  height: 28,
                                                  fit: BoxFit.cover,
                                                  errorWidget: (_, __, ___) => Container(
                                                    width: 28,
                                                    height: 28,
                                                    color: Colors.grey.shade300,
                                                    child: Icon(
                                                      Icons.storefront_rounded,
                                                      size: 16,
                                                      color: Colors.grey.shade700,
                                                    ),
                                                  ),
                                                ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            resolvedVendorName,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                              color: textColor,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                const SizedBox(height: 4),
                                Text(
                                  activityName,
                                  style: TextStyle(fontSize: 13, color: sub),
                                ),
                                const SizedBox(height: 8),
                                if (ratingStars != null)
                                  Row(
                                    children: [
                                      Text(
                                        'You rated ${ratingStars.toString()}/5',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: sub,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Icon(
                                        Icons.star_rounded,
                                        color: Colors.amber.shade700,
                                        size: 20,
                                      ),
                                    ],
                                  )
                                else
                                  Row(
                                    children: [
                                      Text(
                                        canRate
                                            ? 'Rate'
                                            : 'Available after activity ends',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: canRate ? textColor : sub,
                                        ),
                                      ),
                                      const Spacer(),
                                      Wrap(
                                        spacing: 2,
                                        children: List.generate(5, (starIndex) {
                                          return GestureDetector(
                                            onTap: !isUnrated
                                                ? null
                                                : () async {
                                                    if (!canRate) {
                                                      ScaffoldMessenger.of(context)
                                                          .showSnackBar(
                                                        SnackBar(
                                                          content: Text(
                                                            'You can rate after the activity date/time is completed.',
                                                          ),
                                                          behavior: SnackBarBehavior.floating,
                                                        ),
                                                      );
                                                      return;
                                                    }
                                                    await _openRateBookingDialog(
                                                      context: context,
                                                      vendorId: vendorId,
                                                      vendorName: resolvedVendorName,
                                                      hostedPlanId: planId,
                                                      planActivityId:
                                                          planActivityId?.trim().isEmpty ??
                                                                  true
                                                              ? null
                                                              : planActivityId!.trim(),
                                                      bookingId:
                                                          bookingId.isEmpty ? null : bookingId,
                                                    );
                                                    if (sheetContext.mounted) {
                                                      setSheetState(() {});
                                                    }
                                                  },
                                            child: Icon(
                                              Icons.star_outline_rounded,
                                              color: Colors.grey.shade500,
                                              size: 26,
                                            ),
                                          );
                                        }),
                                      ),
                                    ],
                                  ),
                                  ],
                                );
                              },
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: allRated
                            ? () => Navigator.of(sheetContext).pop()
                            : null,
                        child: Text(
                          allRated
                              ? 'Done'
                              : 'Rate all vendors to continue',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openCreatePlan() async {
    HapticFeedback.lightImpact();
    final now = DateTime.now();
    final cached = _cachedHostingStatus;
    final cachedAt = _cachedHostingStatusAt;
    if (cached != null &&
        cachedAt != null &&
        now.difference(cachedAt) < _hostingStatusTtl) {
      if (!mounted) return;
      if (!cached.canHostNew && cached.blockingPlanId != null) {
        await showHostingBlockedDialog(
          context,
          user: widget.user,
          blockingPlanId: cached.blockingPlanId!,
        );
        return;
      }
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => CreatePlanScreen(
            user: widget.user,
            onPlanCreated: (_) {
              PlanService.refreshMyHostedPlansSession();
            },
          ),
        ),
      );
      return;
    }
    try {
      final status = await _planService.getHostingStatus(widget.user.uid);
      if (!mounted) return;
      _cachedHostingStatus = (
        canHostNew: status.canHostNew,
        blockingPlanId: status.blockingPlanId,
      );
      _cachedHostingStatusAt = DateTime.now();
      if (!status.canHostNew && status.blockingPlanId != null) {
        await showHostingBlockedDialog(
          context,
          user: widget.user,
          blockingPlanId: status.blockingPlanId!,
        );
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not verify hosting status: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CreatePlanScreen(
          user: widget.user,
          onPlanCreated: (_) {
            PlanService.refreshMyHostedPlansSession();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _ensureBookingsTabController();
    final tabs = _bookingsTabController!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Scaffold(
      primary: false,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 35),
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Text(
                    'My Bookings',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _openCreatePlan,
                    icon: const Icon(Icons.add_rounded,
                        size: 18, color: innGreen),
                    label: const Text(
                      'New Plan',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: innGreen,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: innGreen,
                      iconColor: innGreen,
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      surfaceTintColor: Colors.transparent,
                      elevation: 0,
                      overlayColor: innGreen.withOpacity(0.12),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2C2C2E)
                      : const Color(0xFFF2F2F7),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TabBar(
                  controller: tabs,
                  indicator: BoxDecoration(
                    color: isDark
                        ? Theme.of(context).colorScheme.surface
                        : Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: isDark
                        ? null
                        : [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicatorWeight: 0,
                  dividerColor: Colors.transparent,
                  splashFactory: NoSplash.splashFactory,
                  overlayColor: WidgetStateProperty.all(Colors.transparent),
                  labelColor: innGreen,
                  unselectedLabelColor: secondaryColor,
                  labelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  unselectedLabelStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  labelPadding: EdgeInsets.zero,
                  tabs: const [
                    Tab(text: 'Plans'),
                    Tab(text: 'Activities'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Tab content
            Expanded(
              child: TabBarView(
                controller: tabs,
                children: [
                  RefreshIndicator(
                    color: innGreen,
                    onRefresh: () async {
                      await PlanService.refreshMyHostedPlansSession();
                      await _loadMyBookingsForRatings();
                    },
                    child: StreamBuilder<List<HostedPlan>>(
                      stream: PlanService.myHostedPlansSessionStream,
                      initialData: PlanService.myHostedPlansSessionCache,
                      builder: (context, snap) {
                        final isLoading =
                            snap.connectionState == ConnectionState.waiting &&
                                !snap.hasData;
                        if (isLoading) {
                          return const InnMyPlansListSkeleton();
                        }
                        if (snap.hasError) {
                          debugPrint('[MyPlans] stream error: ${snap.error}');
                          return ListView(
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              SizedBox(
                                height:
                                    MediaQuery.of(context).size.height * 0.4,
                                child: Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 32),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          'Couldn\'t load plans.',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: secondaryColor,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                        const SizedBox(height: 16),
                                        TextButton.icon(
                                          onPressed: () async {
                                            await PlanService
                                                .refreshMyHostedPlansSession();
                                          },
                                          icon: const Icon(
                                              Icons.refresh_rounded),
                                          label: const Text('Try again'),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        }
                        final hosted = snap.data ?? [];
                        final hasAny = hosted.isNotEmpty;
                        if (!hasAny) {
                          return SingleChildScrollView(
                            primary: false,
                            physics: const AlwaysScrollableScrollPhysics(),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight:
                                    MediaQuery.of(context).size.height - 260,
                              ),
                              child: _buildEmptyState(
                                  isDark, textColor, secondaryColor),
                            ),
                          );
                        }
                        return _buildPlansList(
                          isDark,
                          textColor,
                          secondaryColor,
                          hostedPlans: hosted,
                        );
                      },
                    ),
                  ),
                  MyBookingsListView(
                    user: widget.user,
                    onlyDirectVendorBookings: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark, Color textColor, Color secondaryColor) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.explore_rounded,
                size: 36,
                color: innGreen.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No hosted plans yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Plans you host appear here after you finish hosting setup and pay at checkout (cash).',
              style: TextStyle(
                fontSize: 14,
                color: secondaryColor,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: _openCreatePlan,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Text(
                  'Create Your First Plan',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPlansList(
    bool isDark,
    Color textColor,
    Color secondaryColor, {
    required List<HostedPlan> hostedPlans,
  }) {
    if (hostedPlans.isNotEmpty && PlanService.myHostedPlansSessionHasMore) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_plansScrollController.hasClients) return;
        final maxExt = _plansScrollController.position.maxScrollExtent;
        if (maxExt < 8) {
          PlanService.loadMoreMyHostedPlansSession();
        }
      });
    }
    return ListView.builder(
      controller: _plansScrollController,
      physics: const AlwaysScrollableScrollPhysics(
        parent: BouncingScrollPhysics(),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 24),
      itemCount: hostedPlans.length,
      itemBuilder: (context, index) {
        final plan = hostedPlans[index];
        final planId = plan.id.trim();
        final relatedBookings = _myBookingsForRatings.where((m) {
          return (m['planId']?.toString() ?? m['plan_id']?.toString() ?? '')
                  .trim() ==
              planId;
        }).toList();
        final totalActivities = (plan.activityCount != null && plan.activityCount! > 0)
            ? plan.activityCount!
            : plan.template.activities.length;
        var ratedActivities = 0;
        if (plan.template.activities.isNotEmpty) {
          for (final activity in plan.template.activities) {
            final planActivityId = (activity.id ?? '').trim();
            Map<String, dynamic>? bookingMap;
            if (planActivityId.isNotEmpty) {
              for (final b in relatedBookings) {
                final rowPlanActivityId =
                    (b['planActivityId']?.toString() ?? b['plan_activity_id']?.toString() ?? '')
                        .trim();
                if (rowPlanActivityId == planActivityId) {
                  bookingMap = b;
                  break;
                }
              }
            }
            final bookingId = (bookingMap?['id']?.toString() ??
                    bookingMap?['booking_id']?.toString() ??
                    '')
                .trim();
            final ratingStarsRaw = bookingMap?['ratingStars'] ?? bookingMap?['rating_stars'];
            final backendRatingStars = ratingStarsRaw is num
                ? ratingStarsRaw.toInt()
                : int.tryParse(ratingStarsRaw?.toString() ?? '');
            final ratingStars = _localSubmittedVendorRatings[bookingId] ??
                _localSubmittedPlanActivityRatings[planActivityId] ??
                backendRatingStars;
            if (ratingStars != null) ratedActivities++;
          }
        } else {
          final ratedActivityIds = <String>{};
          for (final row in relatedBookings) {
            final planActivityId =
                (row['planActivityId']?.toString() ?? row['plan_activity_id']?.toString() ?? '')
                    .trim();
            if (planActivityId.isEmpty) continue;
            final bookingId =
                (row['id']?.toString() ?? row['booking_id']?.toString() ?? '').trim();
            final ratingStarsRaw = row['ratingStars'] ?? row['rating_stars'];
            final backendRatingStars = ratingStarsRaw is num
                ? ratingStarsRaw.toInt()
                : int.tryParse(ratingStarsRaw?.toString() ?? '');
            final ratingStars = _localSubmittedVendorRatings[bookingId] ??
                _localSubmittedPlanActivityRatings[planActivityId] ??
                backendRatingStars;
            if (ratingStars != null) ratedActivityIds.add(planActivityId);
          }
          ratedActivities = ratedActivityIds.length;
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: _HostedPlanTile(
            hostedPlan: plan,
            user: widget.user,
            isDark: isDark,
            textColor: textColor,
            secondaryColor: secondaryColor,
            showVendorRatingCta:
                plan.status.toLowerCase().trim() == 'completed',
            totalVendorRatingRows: totalActivities,
            ratedVendorRows: ratedActivities,
            onVendorRatePressed: () => _openPlanVendorRatingsSheet(plan),
          ),
        );
      },
    );
  }
}

class _HostedPlanTile extends StatelessWidget {
  final HostedPlan hostedPlan;
  final AppUser user;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final bool showVendorRatingCta;
  final int totalVendorRatingRows;
  final int ratedVendorRows;
  final VoidCallback? onVendorRatePressed;

  const _HostedPlanTile({
    required this.hostedPlan,
    required this.user,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    required this.showVendorRatingCta,
    required this.totalVendorRatingRows,
    required this.ratedVendorRows,
    required this.onVendorRatePressed,
  });

  @override
  Widget build(BuildContext context) {
    final t = hostedPlan.template;
    final activityCount =
        hostedPlan.activityCount ?? t.activities.length;
    final vendorPhotoUrls = hostedPlan.vendorPreviewPhotoUrls.isNotEmpty
        ? hostedPlan.vendorPreviewPhotoUrls
        : _orderedVendorPhotoUrls(t.activities);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final avatarMem = (24 * dpr).round();
    final completionDate = _completionDateLine(hostedPlan);
    final isCompleted =
        hostedPlan.status.toLowerCase().trim() == 'completed';

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => HostedPlanDetailScreen(
                user: user,
                hostedPlanId: hostedPlan.id,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 108,
                    height: 108,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        _kHostedPlanTileImageAsset,
                        width: 108,
                        height: 108,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (context, _, __) => const ColoredBox(
                          color: innGreen,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                t.title,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                            ),
                            if (!hostedPlan.isHosting) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: innGreen.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Guest',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: innGreen,
                                  ),
                                ),
                              ),
                            ],
                            if (!isCompleted) ...[
                              const SizedBox(width: 8),
                              _myPlansHostedStatusBadge(hostedPlan.status),
                            ],
                          ],
                        ),
                        if (isCompleted) ...[
                          const SizedBox(height: 10),
                          Text(
                            (completionDate != null &&
                                    completionDate.isNotEmpty)
                                ? '$completionDate. Completed'
                                : 'Completed',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: secondaryColor,
                            ),
                          ),
                        ] else if (completionDate != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            completionDate,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: secondaryColor,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            if (vendorPhotoUrls.isNotEmpty) ...[
                              _VendorAvatarStack(
                                imageUrls: vendorPhotoUrls,
                                isDark: isDark,
                                borderColor: Theme.of(context).cardColor,
                                memCacheSize: avatarMem,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                '$activityCount activit${activityCount == 1 ? 'y' : 'ies'}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: secondaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (hostedPlan.maxParticipants != null ||
                  hostedPlan.scheduledDate != null) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (hostedPlan.maxParticipants != null) ...[
                      Icon(Icons.people_outline_rounded,
                          size: 14, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        'Up to ${hostedPlan.maxParticipants}',
                        style:
                            TextStyle(fontSize: 12, color: secondaryColor),
                      ),
                    ],
                    if (hostedPlan.maxParticipants != null &&
                        hostedPlan.scheduledDate != null)
                      const SizedBox(width: 14),
                    if (hostedPlan.scheduledDate != null) ...[
                      Icon(Icons.calendar_today_rounded,
                          size: 13, color: secondaryColor),
                      const SizedBox(width: 4),
                      Text(
                        _formatDate(hostedPlan.scheduledDate!),
                        style:
                            TextStyle(fontSize: 12, color: secondaryColor),
                      ),
                    ],
                  ],
                ),
              ],
              if (showVendorRatingCta) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark
                        ? const Color(0xFF1F1F1F)
                        : const Color(0xFFF5F5F5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      if (totalVendorRatingRows > 0 &&
                          ratedVendorRows >= totalVendorRatingRows) ...[
                        Icon(
                          Icons.check_circle_rounded,
                          color: innGreen,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Rated',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: innGreen,
                          ),
                        ),
                      ] else ...[
                        Text(
                          'Rate vendors',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$ratedVendorRows/$totalVendorRatingRows',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: secondaryColor,
                          ),
                        ),
                        const Spacer(),
                        Wrap(
                          spacing: 2,
                          children: List.generate(5, (index) {
                            return GestureDetector(
                              onTap: onVendorRatePressed,
                              child: Icon(
                                Icons.star_outline_rounded,
                                color: Colors.grey.shade500,
                                size: 28,
                              ),
                            );
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatDate(String raw) {
    final d = DateTime.tryParse(raw);
    if (d == null) return raw;
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day} ${months[d.month - 1]}';
  }

  /// Latest activity instant (end if set, else start), then plan [scheduledDate].
  String? _completionDateLine(HostedPlan p) {
    final la = p.lastActivityAt;
    if (la != null && la.trim().isNotEmpty) {
      return _formatDate(la.trim());
    }
    final acts = p.template.activities;
    if (acts.isNotEmpty) {
      DateTime? best;
      for (final a in acts) {
        DateTime? t;
        final end = a.scheduledEnd;
        final start = a.scheduledStart;
        if (end != null && end.trim().isNotEmpty) {
          t = DateTime.tryParse(end);
        }
        t ??= (start != null && start.trim().isNotEmpty)
            ? DateTime.tryParse(start)
            : null;
        if (t != null && (best == null || t.isAfter(best))) {
          best = t;
        }
      }
      if (best != null) {
        return _formatDate(best.toIso8601String());
      }
    }
    final sd = p.scheduledDate;
    if (sd != null && sd.trim().isNotEmpty) {
      return _formatDate(sd);
    }
    return null;
  }
}

/// Unique vendor profile photo URLs in activity order (full plan payloads).
List<String> _orderedVendorPhotoUrls(List<PlanActivity> activities) {
  final seen = <String>{};
  final out = <String>[];
  for (final a in activities) {
    final u = (a.vendorProfilePhotoUrl ?? '').trim();
    if (u.isEmpty) continue;
    if (seen.add(u)) out.add(u);
  }
  return out;
}

/// Overlapping vendor avatars (max 4 + "+N").
class _VendorAvatarStack extends StatelessWidget {
  final List<String> imageUrls;
  final bool isDark;
  final Color borderColor;
  final int memCacheSize;

  const _VendorAvatarStack({
    required this.imageUrls,
    required this.isDark,
    required this.borderColor,
    required this.memCacheSize,
  });

  @override
  Widget build(BuildContext context) {
    const double size = 24;
    const double overlap = 14;
    final show = imageUrls.take(4).toList();
    final extra = imageUrls.length - show.length;
    if (show.isEmpty) return const SizedBox.shrink();

    final w = size +
        (show.length > 1 ? (show.length - 1) * overlap : 0) +
        (extra > 0 ? overlap : 0);

    return SizedBox(
      width: w,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (int i = 0; i < show.length; i++)
            Positioned(
              left: i * overlap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: borderColor, width: 2),
                  color: isDark ? const Color(0xFF2A2A2A) : Colors.grey.shade200,
                ),
                child: ClipOval(
                  child: CachedNetworkImage(
                    imageUrl: show[i],
                    fit: BoxFit.cover,
                    memCacheWidth: memCacheSize,
                    memCacheHeight: memCacheSize,
                    placeholder: (_, __) => ColoredBox(
                      color: isDark
                          ? const Color(0xFF2A2A2A)
                          : Colors.grey.shade200,
                    ),
                    errorWidget: (_, __, ___) => Icon(
                      Icons.storefront_rounded,
                      size: 13,
                      color: isDark ? Colors.white54 : Colors.grey.shade600,
                    ),
                  ),
                ),
              ),
            ),
          if (extra > 0)
            Positioned(
              left: show.length * overlap,
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isDark
                      ? const Color(0xFF3D3D3D)
                      : Colors.grey.shade400,
                  border: Border.all(color: borderColor, width: 2),
                ),
                alignment: Alignment.center,
                child: Text(
                  '+$extra',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

