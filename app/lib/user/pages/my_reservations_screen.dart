import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/pages/direct_activity_reservation_screen.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:intl/intl.dart';
import 'package:app/widgets/inn_skeleton.dart';

/// Lists the current user's reservations (GET /api/users/me/bookings).
class MyReservationsScreen extends StatelessWidget {
  final AppUser user;

  const MyReservationsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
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
          'My reservations',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
        ),
      ),
      body: MyBookingsListView(user: user),
    );
  }
}

/// Activity reservations from the API — used on [MyReservationsScreen], My Bookings (Activities tab), etc.
class MyBookingsListView extends StatefulWidget {
  final AppUser user;
  /// When true, list is shrink-wrapped inside a parent scroll view (no pull-to-refresh).
  final bool embedded;
  /// When true, only rows without a plan (direct vendor / activity bookings), not plan slots.
  final bool onlyDirectVendorBookings;

  const MyBookingsListView({
    super.key,
    required this.user,
    this.embedded = false,
    this.onlyDirectVendorBookings = false,
  });

  @override
  State<MyBookingsListView> createState() => _MyBookingsListViewState();
}

class _MyBookingsListViewState extends State<MyBookingsListView> {
  late Future<List<dynamic>> _future;
  static const Duration _kFallbackTripDuration = Duration(hours: 3);
  final Map<String, int> _localSubmittedRatings = <String, int>{};

  void _onActivityBookingsRevision() {
    if (mounted) _reload();
  }

  @override
  void initState() {
    super.initState();
    _future = PlanService().getMyBookings();
    PlanService.activityBookingsRevision.addListener(_onActivityBookingsRevision);
  }

  @override
  void dispose() {
    PlanService.activityBookingsRevision.removeListener(_onActivityBookingsRevision);
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = PlanService().getMyBookings();
    });
  }

  DateTime? _parseLocalTime(dynamic raw) {
    final s = raw?.toString().trim() ?? '';
    if (s.isEmpty) return null;
    return DateTime.tryParse(s)?.toLocal();
  }

  /// Returns true when the trip has ended and no rating has been submitted
  /// (checking both the backend-returned stars and any locally-submitted rating
  /// that hasn't yet been reflected by a fresh reload).
  bool _canRateBooking(Map<String, dynamic> map, {int? resolvedStars}) {
    // If we already have stars (from server or local submit), nothing to rate.
    if (resolvedStars != null) return false;
    final tripEndAt = _parseLocalTime(map['tripEndAt'] ?? map['trip_end_at']);
    final scheduledStart = _parseLocalTime(map['scheduledStart'] ?? map['scheduled_start']);
    final effectiveEnd = tripEndAt ?? scheduledStart?.add(_kFallbackTripDuration);
    if (effectiveEnd == null) return false;
    return DateTime.now().isAfter(effectiveEnd);
  }

  Future<void> _openRateBookingDialog({
    required BuildContext context,
    required String vendorId,
    required String vendorName,
    required String? hostedPlanId,
    required String? planActivityId,
    required String bookingId,
  }) async {
    if (vendorId.trim().isEmpty) return;
    int stars = 0;
    String comment = '';
    bool sending = false;
    final rootContext = context;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Rate ${vendorName.trim().isEmpty ? 'vendor' : vendorName.trim()}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final selected = stars >= i + 1;
                  return IconButton(
                    onPressed: sending ? null : () => setDialogState(() => stars = i + 1),
                    icon: Icon(
                      selected ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: selected ? Colors.amber.shade700 : Colors.grey.shade500,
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
            ],
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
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
                          bookingId: bookingId.trim().isEmpty ? null : bookingId.trim(),
                        );
                        if (mounted && bookingId.trim().isNotEmpty) {
                          setState(() {
                            _localSubmittedRatings[bookingId.trim()] = stars;
                          });
                        }
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (rootContext.mounted) {
                          ScaffoldMessenger.of(rootContext).showSnackBar(
                            const SnackBar(
                              content: Text('Thanks! Your rating was submitted.'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                        _reload();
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
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Submit'),
            ),
          ],
        ),
      ),
    );
  }

  /// Activities tab: show the same pass as after checkout instead of vendor profile.
  Future<void> _openDirectActivityTicket(
    BuildContext context, {
    required String vendorId,
    required String bookingId,
    required String? confirmationCode,
    required String dateTimeStr,
    required String activityName,
    required String? vendorNameFallback,
    required String? vendorPhotoFallback,
    double? linePriceEgp,
    bool paymentRecorded = false,
  }) async {
    Map<String, dynamic> vmap;
    try {
      final raw = await InnApiService().getVendorById(vendorId, bypassCache: true);
      vmap = raw != null && raw.isNotEmpty
          ? Map<String, dynamic>.from(raw)
          : <String, dynamic>{};
    } catch (_) {
      vmap = <String, dynamic>{};
    }
    if (vmap.isEmpty) {
      final n = (vendorNameFallback ?? '').trim();
      vmap = {
        if (n.isNotEmpty) ...{
          'businessName': n,
          'business_name': n,
        },
        if ((vendorPhotoFallback ?? '').trim().isNotEmpty)
          'profile_photo_url': vendorPhotoFallback!.trim(),
      };
    }
    if (vmap.isEmpty) {
      vmap = {
        'businessName': activityName,
        'business_name': activityName,
      };
    }
    final code = (confirmationCode ?? '').trim();
    final bid = bookingId.trim();
    final qr = code.isNotEmpty
        ? 'INN_DIRECT:$code'
        : (bid.isNotEmpty ? 'INN_DIRECT_BOOKING:$bid' : '');
    if (!context.mounted) return;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => DirectActivityReservationScreen(
          ticketOnly: true,
          user: widget.user,
          vendorId: vendorId,
          vendor: vmap,
          initialBookingId: bid.isNotEmpty ? bid : null,
          initialConfirmationCode: code.isNotEmpty ? code : null,
          initialTicketQrPayload: qr,
          ticketVisitSummary: dateTimeStr,
          ticketActivityName: activityName,
          ticketLinePriceEgp: linePriceEgp,
          ticketPaymentRecorded: paymentRecorded,
        ),
      ),
    );
  }

  /// Same layout as hosted plan cards on [UserPlansScreen]; title shows vendor name when available.
  Widget _bookingTileHostedPlanStyle({
    required BuildContext context,
    required bool isDark,
    required Color textColor,
    required Color sub,
    required String planId,
    required String planTitle,
    required String activityName,
    required bool isStandaloneActivity,
    required String dateTimeStr,
    required String vendorId,
    required String? vendorName,
    required String? vendorProfilePhotoUrl,
    required BookingVendorSheetContext bookingCtx,
    required String bookingRowId,
    required String? bookingConfirmationCode,
    required int? ratingStars,
    required bool canRateBooking,
    required bool isUnrated,
    required VoidCallback? onRatePressed,
    double? linePriceEgp,
    bool paymentRecorded = false,
  }) {
    final vendorTitle = (vendorName ?? '').trim();
    final hasVendorTitle = vendorTitle.isNotEmpty;
    final photoUrl = (vendorProfilePhotoUrl ?? '').trim();

    void onOpen() {
      HapticFeedback.lightImpact();
      if (planId.isNotEmpty) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PublicPlanDetailScreen(
              user: widget.user,
              hostedPlanId: planId,
            ),
          ),
        );
        return;
      }
      if (vendorId.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No vendor is linked to this booking yet.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }
      if (widget.onlyDirectVendorBookings) {
        _openDirectActivityTicket(
          context,
          vendorId: vendorId,
          bookingId: bookingRowId,
          confirmationCode: bookingConfirmationCode,
          dateTimeStr: dateTimeStr,
          activityName: activityName,
          vendorNameFallback: vendorName,
          vendorPhotoFallback: vendorProfilePhotoUrl,
          linePriceEgp: linePriceEgp,
          paymentRecorded: paymentRecorded,
        );
        return;
      }
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => BookingVendorDetailScreen(
            currentUser: widget.user,
            vendorId: vendorId,
            bookingContext: bookingCtx,
          ),
        ),
      );
    }

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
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
                      child: photoUrl.isEmpty
                          ? const ColoredBox(color: innGreen)
                          : CachedNetworkImage(
                              imageUrl: photoUrl,
                              fit: BoxFit.cover,
                              fadeInDuration: const Duration(milliseconds: 150),
                              placeholder: (_, __) =>
                                  const ColoredBox(color: innGreen),
                              errorWidget: (_, __, ___) =>
                                  const ColoredBox(color: innGreen),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                          Text(
                            hasVendorTitle
                                ? vendorTitle
                                : (isStandaloneActivity
                                    ? activityName
                                    : planTitle),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 10),
                          if (hasVendorTitle) ...[
                            Text(
                              activityName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(Icons.schedule_rounded,
                                    size: 14, color: sub),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    dateTimeStr,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: sub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else if (isStandaloneActivity) ...[
                            Text(
                              dateTimeStr,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ] else ...[
                            Text(
                              activityName,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Icon(Icons.schedule_rounded,
                                    size: 14, color: sub),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    dateTimeStr,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: sub,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                        ),
                      ),
                    ),
                  ],
                ),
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
                child: ratingStars != null
                    ? Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'You rated ${ratingStars.toString()}/5',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: sub,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            Icons.star_rounded,
                            color: Colors.amber.shade700,
                            size: 22,
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Text(
                            'Rate',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                          const Spacer(),
                          Wrap(
                            spacing: 2,
                            children: List.generate(5, (index) {
                              return GestureDetector(
                                onTap: isUnrated ? onRatePressed : null,
                                child: Icon(
                                  Icons.star_outline_rounded,
                                  color: Colors.grey.shade500,
                                  size: 28,
                                ),
                              );
                            }),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Direct vendor bookings have no `planId`; plan activity reservations always do.
  static bool _isDirectVendorBooking(dynamic raw) {
    if (raw is! Map) return false;
    final m = Map<String, dynamic>.from(raw);
    final pid = (m['planId'] ?? m['plan_id'] ?? '').toString().trim();
    return pid.isEmpty;
  }

  static String? _firstNonEmptyStr(
      Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final embedded = widget.embedded;
    final directOnly = widget.onlyDirectVendorBookings;

    final listBody = FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting && !snap.hasData) {
            return ListView(
              shrinkWrap: embedded,
              physics: embedded
                  ? const NeverScrollableScrollPhysics()
                  : const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: embedded ? 140 : MediaQuery.sizeOf(context).height * 0.35,
                  child: const InnMyReservationsListSkeleton(),
                ),
              ],
            );
          }
          if (snap.hasError) {
            return ListView(
              shrinkWrap: embedded,
              physics: embedded
                  ? const NeverScrollableScrollPhysics()
                  : const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: embedded ? 120 : MediaQuery.sizeOf(context).height * 0.35,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Could not load reservations.',
                        style: TextStyle(color: sub),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          final raw = snap.data;
          final rawItems =
              raw is List ? List<dynamic>.from(raw) : <dynamic>[];
          final items = directOnly
              ? rawItems.where(_isDirectVendorBooking).toList()
              : rawItems;
          if (items.isEmpty) {
            final hadPlanRows =
                directOnly && rawItems.isNotEmpty && rawItems.any((e) => !_isDirectVendorBooking(e));
            return ListView(
              shrinkWrap: embedded,
              physics: embedded
                  ? const NeverScrollableScrollPhysics()
                  : const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(
                  height: embedded ? 160 : MediaQuery.sizeOf(context).height * 0.45,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.calendar_today_rounded,
                              size: 64, color: sub.withOpacity(0.6)),
                          const SizedBox(height: 16),
                          Text(
                            directOnly
                                ? (hadPlanRows
                                    ? 'No activity bookings here'
                                    : 'No activity bookings yet')
                                : 'No reservations yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            directOnly
                                ? (hadPlanRows
                                    ? 'Plan reservations stay under the Plans tab.'
                                    : 'Open Activities from the home flow, pick a vendor, and tap Reserve to book a time.')
                                : 'Reserve from a public plan or book an activity from the Activities tab.',
                            style: TextStyle(fontSize: 14, color: sub),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          // Prune local overrides for bookings the server now confirms as rated.
          if (_localSubmittedRatings.isNotEmpty) {
            for (final item in items) {
              if (item is! Map) continue;
              final m = Map<String, dynamic>.from(item);
              final bid = m['id']?.toString() ?? m['booking_id']?.toString() ?? '';
              if (bid.isEmpty) continue;
              final serverStarsRaw = m['ratingStars'] ?? m['rating_stars'];
              if (serverStarsRaw != null) {
                _localSubmittedRatings.remove(bid.trim());
              }
            }
          }

          return ListView.builder(
            shrinkWrap: embedded,
            physics: embedded
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
            padding: EdgeInsets.symmetric(horizontal: embedded ? 0 : 24),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final map = Map<String, dynamic>.from(items[index] as Map);
              final planId =
                  map['planId']?.toString() ?? map['plan_id']?.toString() ?? '';
              var planTitle = (map['planTitle'] ?? map['plan_title'])
                      ?.toString()
                      .trim() ??
                  '';
              if (planTitle.isEmpty && planId.isNotEmpty) {
                planTitle = 'Plan';
              }
              final activityName = map['activityName']?.toString() ??
                  map['activity_name']?.toString() ??
                  'Activity';
              final isStandaloneActivity = planId.isEmpty;
              final start = map['scheduledStart'] ?? map['scheduled_start'];
              final end = map['scheduledEnd'] ?? map['scheduled_end'];
              final dateTimeStr = _formatBookingDateTime(start, end);
              // Prefer booking.vendor_id; backend also coalesces plan_activities.vendor_id for older rows.
              final vendorId = [
                map['vendorId'],
                map['vendor_id'],
              ].whereType<Object>().map((e) => e.toString().trim()).firstWhere(
                    (s) => s.isNotEmpty,
                    orElse: () => '',
                  );
              final activityLocation = map['activityLocation']?.toString() ??
                  map['activity_location']?.toString();
              final vendorNameStr = _firstNonEmptyStr(map, [
                'vendorName',
                'vendor_name',
                'businessName',
                'business_name',
              ]);
              final vendorPhotoStr = _firstNonEmptyStr(map, [
                'vendorProfilePhotoUrl',
                'vendor_profile_photo_url',
              ]);
              final bookingRowId =
                  map['id']?.toString() ?? map['booking_id']?.toString() ?? '';
              final planActivityId = map['planActivityId']?.toString() ??
                  map['plan_activity_id']?.toString();
              final bookingConfirmationCode = _firstNonEmptyStr(map, [
                'confirmationCode',
                'confirmation_code',
              ]);
              final ratingStarsRaw = map['ratingStars'] ?? map['rating_stars'];
              final backendRatingStars = ratingStarsRaw is num
                  ? ratingStarsRaw.toInt()
                  : int.tryParse(ratingStarsRaw?.toString() ?? '');
              final ratingStars =
                  _localSubmittedRatings[bookingRowId.trim()] ?? backendRatingStars;
              final isUnrated = ratingStars == null;
              final canRateBooking = _canRateBooking(map, resolvedStars: ratingStars);
              final lineRaw = map['linePrice'] ?? map['line_price'];
              double? linePriceEgp;
              if (lineRaw is num) {
                linePriceEgp = lineRaw.toDouble();
              } else if (lineRaw != null) {
                linePriceEgp = double.tryParse(lineRaw.toString());
              }
              final paidAt = map['directPaymentPaidAt'] ?? map['direct_payment_paid_at'];
              final paymentRecorded = paidAt != null;
              final bookingCtx = BookingVendorSheetContext(
                planId: planId.isNotEmpty ? planId : null,
                planTitle: isStandaloneActivity ? '' : planTitle,
                activityName: activityName,
                activityLocation: activityLocation,
                reservationTimeLabel: dateTimeStr,
              );
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _bookingTileHostedPlanStyle(
                  context: context,
                  isDark: isDark,
                  textColor: textColor,
                  sub: sub,
                  planId: planId,
                  planTitle: planTitle,
                  activityName: activityName,
                  isStandaloneActivity: isStandaloneActivity,
                  dateTimeStr: dateTimeStr,
                  vendorId: vendorId,
                  vendorName: vendorNameStr,
                  vendorProfilePhotoUrl: vendorPhotoStr,
                  bookingCtx: bookingCtx,
                  bookingRowId: bookingRowId,
                  bookingConfirmationCode: bookingConfirmationCode,
                  ratingStars: ratingStars,
                  canRateBooking: canRateBooking,
                  isUnrated: isUnrated,
                  onRatePressed: isUnrated
                      ? () {
                          if (!canRateBooking) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'You can rate after the activity date/time is completed.',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            return;
                          }
                          _openRateBookingDialog(
                            context: context,
                            vendorId: vendorId,
                            vendorName: vendorNameStr ?? '',
                            hostedPlanId: planId.trim().isEmpty ? null : planId.trim(),
                            planActivityId: planActivityId?.trim().isEmpty ?? true
                                ? null
                                : planActivityId!.trim(),
                            bookingId: bookingRowId,
                          );
                        }
                      : null,
                  linePriceEgp: linePriceEgp,
                  paymentRecorded: paymentRecorded,
                ),
              );
            },
          );
        },
    );

    if (embedded) {
      return listBody;
    }
    return RefreshIndicator(
      color: innGreen,
      onRefresh: () async {
        setState(() {
          _future = PlanService().getMyBookings();
        });
        await _future;
      },
      child: listBody,
    );
  }

  static String _formatBookingDateTime(dynamic start, dynamic end) {
    if (start == null) return '—';
    final startDtRaw = start is String ? DateTime.tryParse(start) : null;
    final startDt = startDtRaw?.toLocal();
    if (startDt == null) return start.toString();
    final dateStr = DateFormat('d MMM yyyy').format(startDt);
    final timeStr = DateFormat('HH:mm').format(startDt);
    if (end != null) {
      final endDtRaw = end is String ? DateTime.tryParse(end) : null;
      final endDt = endDtRaw?.toLocal();
      if (endDt != null) {
        return '$dateStr, $timeStr – ${DateFormat('HH:mm').format(endDt)}';
      }
    }
    return '$dateStr, $timeStr';
  }
}
