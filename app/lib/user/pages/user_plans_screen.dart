import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/widgets/activity_vendor_rating_dialog.dart';
import 'package:app/user/widgets/curated_in_plans_list.dart';

/// Same completed / published / cancelled styling as [HostedPlanDetailScreen] Activities badge.
const Color _kHostedPlanCompletedGreen = Color(0xFF01A669);


class UserPlansScreen extends StatefulWidget {
  final AppUser user;

  const UserPlansScreen({super.key, required this.user});

  @override
  State<UserPlansScreen> createState() => _UserPlansScreenState();
}

class _UserPlansScreenState extends State<UserPlansScreen>
{
  final PlanService _planService = PlanService();
  final ScrollController _plansScrollController = ScrollController();

  final Map<String, int> _localSubmittedVendorRatings = <String, int>{};
  List<Map<String, dynamic>> _myBookingsForRatings =
      const <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    _plansScrollController.addListener(_onPlansScrollNearEnd);
    unawaited(_loadMyBookingsForRatings());
  }

  @override
  void dispose() {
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
    final effectiveEnd =
        tripEndAt ?? scheduledStart?.add(const Duration(hours: 3));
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
    required String activityName,
    String? vendorProfilePhotoUrl,
    required String? hostedPlanId,
    required String bookingId,
  }) async {
    if (vendorId.trim().isEmpty || bookingId.trim().isEmpty) return;
    final trimmedPhoto = vendorProfilePhotoUrl?.trim();
    final submitted = await showActivityVendorRatingDialog(
      context: context,
      activityName: activityName,
      vendorProfilePhotoUrl:
          trimmedPhoto?.isEmpty ?? true ? null : trimmedPhoto,
      vendorName: vendorName.trim().isEmpty ? 'Vendor' : vendorName.trim(),
      onSubmit: (stars, comment) => PlanService().submitVendorRating(
        vendorId: vendorId.trim(),
        stars: stars,
        comment: comment,
        hostedPlanId: hostedPlanId,
        bookingId: bookingId.trim(),
      ),
    );
    if (submitted != null && mounted && bookingId.trim().isNotEmpty) {
      setState(() {
        _localSubmittedVendorRatings[bookingId.trim()] = submitted;
      });
      unawaited(_loadMyBookingsForRatings());
    }
  }

  Future<void> _openPlanVendorRatingsSheet(HostedPlan plan) async {
    final planId = plan.id.trim();
    if (planId.isEmpty) return;
    final isPlanCompleted = plan.status.toLowerCase().trim() == 'completed';
    if (!isPlanCompleted) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('You can rate vendors only after the plan is completed.'),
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
            (m['planId']?.toString() ?? m['plan_id']?.toString() ?? '')
                .trim() ==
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
            final rowPlanActivityId = (row['planActivityId']?.toString() ??
                    row['plan_activity_id']?.toString() ??
                    '')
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
          'vendorProfilePhotoUrl':
              (matchedBooking?['vendorProfilePhotoUrl']?.toString() ??
                      matchedBooking?['vendor_profile_photo_url']?.toString() ??
                      activity.vendorProfilePhotoUrl ??
                      '')
                  .trim(),
          'activityName':
              activity.name.trim().isEmpty ? 'Activity' : activity.name.trim(),
          'planActivityId': effectivePlanActivityId,
        });
      }
    } else {
      for (final row in filtered) {
        final bookingId =
            (row['id']?.toString() ?? row['booking_id']?.toString() ?? '')
                .trim();
        targets.add({
          'booking': row,
          'bookingId': bookingId,
          'vendorId': (row['vendorId']?.toString() ??
                  row['vendor_id']?.toString() ??
                  '')
              .trim(),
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
          'activityName': (row['activityName']?.toString() ??
                  row['activity_name']?.toString() ??
                  'Activity')
              .trim(),
          'planActivityId': (row['planActivityId']?.toString() ??
                  row['plan_activity_id']?.toString() ??
                  '')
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
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {
            int remaining = 0;
            for (final target in targets) {
              final map = target['booking'] as Map<String, dynamic>? ??
                  <String, dynamic>{};
              final bookingId = (target['bookingId']?.toString() ?? '').trim();
              final ratingStarsRaw = map['ratingStars'] ?? map['rating_stars'];
              final backendRatingStars = ratingStarsRaw is num
                  ? ratingStarsRaw.toInt()
                  : int.tryParse(ratingStarsRaw?.toString() ?? '');
              final ratingStars =
                  _localSubmittedVendorRatings[bookingId] ?? backendRatingStars;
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
                              target['booking'] as Map<String, dynamic>? ??
                                  <String, dynamic>{};
                          final bookingId =
                              (target['bookingId']?.toString() ?? '').trim();
                          final vendorId =
                              (target['vendorId']?.toString() ?? '').trim();
                          final vendorName =
                              (target['vendorName']?.toString() ?? 'Vendor')
                                  .trim();
                          final vendorProfilePhotoUrl =
                              (target['vendorProfilePhotoUrl']?.toString() ??
                                      '')
                                  .trim();
                          final ratingStarsRaw =
                              map['ratingStars'] ?? map['rating_stars'];
                          final backendRatingStars = ratingStarsRaw is num
                              ? ratingStarsRaw.toInt()
                              : int.tryParse(ratingStarsRaw?.toString() ?? '');
                          final ratingStars =
                              _localSubmittedVendorRatings[bookingId] ??
                                  backendRatingStars;
                          final isUnrated = ratingStars == null;
                          final canRate =
                              isPlanCompleted || _canRateBooking(map);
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
                                final fetched = vendorSnap.data ??
                                    const <String, dynamic>{};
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
                                              fetched[
                                                  'vendor_profile_photo_url'] ??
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
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(5),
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
                                                  imageUrl:
                                                      resolvedVendorPhotoUrl,
                                                  width: 28,
                                                  height: 28,
                                                  fit: BoxFit.cover,
                                                  errorWidget: (_, __, ___) =>
                                                      Container(
                                                    width: 28,
                                                    height: 28,
                                                    color: Colors.grey.shade300,
                                                    child: Icon(
                                                      Icons.storefront_rounded,
                                                      size: 16,
                                                      color:
                                                          Colors.grey.shade700,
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
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Wrap(
                                          spacing: 2,
                                          children:
                                              List.generate(5, (starIndex) {
                                            final selected = ratingStars != null
                                                ? starIndex < ratingStars
                                                : false;
                                            return GestureDetector(
                                              onTap: !isUnrated
                                                  ? null
                                                  : () async {
                                                      if (!canRate) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(
                                                          const SnackBar(
                                                            content: Text(
                                                              'You can rate after the activity date/time is completed.',
                                                            ),
                                                            behavior:
                                                                SnackBarBehavior
                                                                    .floating,
                                                          ),
                                                        );
                                                        return;
                                                      }
                                                      if (bookingId.isEmpty) {
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(
                                                          const SnackBar(
                                                            content: Text(
                                                              'This activity has no booking yet, so it cannot be rated.',
                                                            ),
                                                            behavior:
                                                                SnackBarBehavior
                                                                    .floating,
                                                          ),
                                                        );
                                                        return;
                                                      }
                                                      await _openRateBookingDialog(
                                                        context: context,
                                                        vendorId: vendorId,
                                                        vendorName:
                                                            resolvedVendorName,
                                                        activityName:
                                                            (target['activityName']
                                                                        ?.toString() ??
                                                                    'Activity')
                                                                .trim(),
                                                        vendorProfilePhotoUrl:
                                                            resolvedVendorPhotoUrl,
                                                        hostedPlanId: planId,
                                                        bookingId: bookingId,
                                                      );
                                                      if (sheetContext
                                                          .mounted) {
                                                        setSheetState(() {});
                                                      }
                                                    },
                                              child: Icon(
                                                selected
                                                    ? Icons.star_rounded
                                                    : Icons
                                                        .star_outline_rounded,
                                                color: selected
                                                    ? Colors.amber.shade700
                                                    : Colors.grey.shade500,
                                                size: 24,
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
                          allRated ? 'Done' : 'Rate all vendors to continue',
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

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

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
              child: Text(
                'Plans',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: CuratedInPlansListView(user: widget.user),
            ),
          ],
        ),
      ),
    );
  }
}

