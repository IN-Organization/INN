import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/check_in_branding.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_offline_cache.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/pages/direct_activity_reservation_screen.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/utils/order_ticket_schedule_line.dart';
import 'package:app/user/utils/past_reservation_filters.dart';
import 'package:app/user/widgets/activity_vendor_rating_dialog.dart';
import 'package:app/user/navigation/open_active_ticket.dart';
import 'package:app/user/navigation/open_activity_order.dart';
import 'package:app/user/widgets/ticket_pass_styles.dart';

/// Past direct-activity or plan-slot booking card (profile feed + reservations list).
class PastReservationBookingTile extends StatefulWidget {
  final AppUser user;
  final Map<String, dynamic> booking;

  /// When set, opens the activity pass instead of vendor profile (direct bookings).
  final bool openActivityAsTicket;

  final int? localRatingOverride;
  final ValueChanged<int>? onRatingSubmitted;
  final bool isActive;

  const PastReservationBookingTile({
    super.key,
    required this.user,
    required this.booking,
    this.openActivityAsTicket = false,
    this.localRatingOverride,
    this.onRatingSubmitted,
    this.isActive = false,
  });

  @override
  State<PastReservationBookingTile> createState() =>
      _PastReservationBookingTileState();
}

class _PastReservationBookingTileState extends State<PastReservationBookingTile> {
  bool _opening = false;

  int? get _ratingStars {
    if (widget.localRatingOverride != null) return widget.localRatingOverride;
    final raw = widget.booking['ratingStars'] ?? widget.booking['rating_stars'];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '');
  }

  String get _bookingId =>
      (widget.booking['id'] ?? widget.booking['booking_id'] ?? '')
          .toString()
          .trim();

  static String? _firstNonEmptyStr(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return null;
  }

  static String formatBookingDateTime(dynamic start, dynamic end) {
    if (start == null) return '—';
    final startDtRaw = start is String ? DateTime.tryParse(start) : null;
    final startDt = startDtRaw?.toLocal();
    if (startDt == null) return start.toString();
    final dateStr = DateFormat('d MMM yyyy').format(startDt);
    final timeStr = DateFormat('h:mm a').format(startDt);
    return '$dateStr, $timeStr';
  }

  Future<void> _openRateDialog({
    required String vendorId,
    required String vendorName,
    required String activityName,
    String? vendorProfilePhotoUrl,
    String? hostedPlanId,
  }) async {
    final bookingId = _bookingId;
    if (vendorId.trim().isEmpty || bookingId.isEmpty) return;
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
        bookingId: bookingId,
      ),
    );
    if (submitted != null && mounted) {
      widget.onRatingSubmitted?.call(submitted);
    }
  }

  Future<void> _openDirectActivityTicket({
    required String vendorId,
    required String? confirmationCode,
    required String dateTimeStr,
    required String activityName,
    required String? vendorNameFallback,
    required String? vendorPhotoFallback,
    double? linePriceEgp,
    bool paymentRecorded = false,
    String? scheduledStartIso,
    String? scheduledEndIso,
  }) async {
    final bid = _bookingId;
    DirectTicketOfflineBundle? cached =
        await PlanOfflineCache.loadDirectTicket(bid);
    Map<String, dynamic> vmap;
    if (cached != null &&
        cached.vendor.isNotEmpty &&
        PlanOfflineCache.isBookingEventDay(cached.toBookingShape())) {
      vmap = Map<String, dynamic>.from(cached.vendor);
    } else {
      try {
        final raw =
            await InnApiService().getVendorById(vendorId, bypassCache: true);
        vmap = raw != null && raw.isNotEmpty
            ? Map<String, dynamic>.from(raw)
            : <String, dynamic>{};
      } catch (_) {
        vmap = <String, dynamic>{};
      }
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
    final code = (confirmationCode ?? cached?.confirmationCode ?? '').trim();
    final qr = (cached?.qrPayload ?? '').trim().isNotEmpty
        ? cached!.qrPayload.trim()
        : (code.isNotEmpty
            ? CheckInBranding.qrDirect(code)
            : (bid.isNotEmpty ? CheckInBranding.qrDirectBooking(bid) : ''));
    if (!context.mounted) return;
    if (bid.isNotEmpty && qr.isNotEmpty) {
      unawaited(
        PlanOfflineCache.saveDirectTicket(
          DirectTicketOfflineBundle(
            bookingId: bid,
            vendorId: vendorId,
            vendor: vmap,
            confirmationCode: code.isNotEmpty ? code : null,
            qrPayload: qr,
            visitSummary: dateTimeStr,
            activityName: activityName,
            linePriceEgp: linePriceEgp,
            paymentRecorded: paymentRecorded,
            scheduledStart: scheduledStartIso,
            scheduledEnd: scheduledEndIso,
          ),
        ),
      );
    }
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

  @override
  Widget build(BuildContext context) {
    final map = widget.booking;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final planId =
        map['planId']?.toString() ?? map['plan_id']?.toString() ?? '';
    var planTitle =
        (map['planTitle'] ?? map['plan_title'])?.toString().trim() ?? '';
    if (planTitle.isEmpty && planId.isNotEmpty) planTitle = 'Plan';
    final activityName = map['activityName']?.toString() ??
        map['activity_name']?.toString() ??
        'Activity';
    final isStandaloneActivity = planId.isEmpty;
    final start = map['scheduledStart'] ?? map['scheduled_start'];
    final end = map['scheduledEnd'] ?? map['scheduled_end'];
    final startIso = start?.toString().trim();
    final endIso = end?.toString().trim();
    final dateTimeStr = formatBookingDateTime(start, end);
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
    final bookingConfirmationCode = _firstNonEmptyStr(map, [
      'confirmationCode',
      'confirmation_code',
    ]);
    final ratingStars = _ratingStars;
    final isUnrated = ratingStars == null;
    final canRate =
        isUnrated && isPastFinishedActivityBooking(map);
    final lineRaw = map['linePrice'] ?? map['line_price'];
    double? linePriceEgp;
    if (lineRaw is num) {
      linePriceEgp = lineRaw.toDouble();
    } else if (lineRaw != null) {
      linePriceEgp = double.tryParse(lineRaw.toString());
    }
    final paidAt =
        map['directPaymentPaidAt'] ?? map['direct_payment_paid_at'];
    final paymentRecorded = paidAt != null;
    final tripEnded = isPastFinishedActivityBooking(map);
    final scheduleLine = OrderTicketScheduleLine.forActivityBooking(
      map,
      isActive: widget.isActive,
    );

    final vendorTitle = (vendorNameStr ?? '').trim();
    final hasVendorTitle = vendorTitle.isNotEmpty;
    final photoUrl = (vendorPhotoStr ?? '').trim();

    Future<void> onOpen() async {
      if (_opening) return;
      _opening = true;
      HapticFeedback.lightImpact();
      try {
      final ticketKind = (map['ticketKind'] ?? map['ticket_kind'] ?? 'booking')
          .toString()
          .trim();
      if (widget.openActivityAsTicket) {
        final opened = await openActiveTicketPass(
          context: context,
          user: widget.user,
          row: map,
        );
        if (!context.mounted) return;
        if (!opened) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Could not open this ticket.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      if (ticketKind == 'public_activity') {
        final opened = await openActivityOrderDetail(
          context: context,
          user: widget.user,
          row: map,
        );
        if (opened || !context.mounted) return;
      }
      if (planId.isNotEmpty) {
        Navigator.of(context).push(
          MaterialPageRoute<void>(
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
      if (widget.openActivityAsTicket || isStandaloneActivity) {
        _openDirectActivityTicket(
          vendorId: vendorId,
          confirmationCode: bookingConfirmationCode,
          dateTimeStr: dateTimeStr,
          activityName: activityName,
          vendorNameFallback: vendorNameStr,
          vendorPhotoFallback: vendorPhotoStr,
          linePriceEgp: linePriceEgp,
          paymentRecorded: paymentRecorded,
          scheduledStartIso:
              startIso != null && startIso.isNotEmpty ? startIso : null,
          scheduledEndIso: endIso != null && endIso.isNotEmpty ? endIso : null,
        );
        return;
      }
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => BookingVendorDetailScreen(
            currentUser: widget.user,
            vendorId: vendorId,
            bookingContext: BookingVendorSheetContext(
              planId: planId.isNotEmpty ? planId : null,
              planTitle: isStandaloneActivity ? '' : planTitle,
              activityName: activityName,
              activityLocation: activityLocation,
              reservationTimeLabel: dateTimeStr,
            ),
          ),
        ),
      );
      } finally {
        if (mounted) _opening = false;
      }
    }

    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Semantics(
          button: true,
          label: '$activityName activity order${scheduleLine != null ? ', $scheduleLine' : ''}',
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
                      child: TicketPassStyle.finishedThumbnail(
                        finished: !widget.isActive,
                        child: photoUrl.isEmpty
                            ? const ColoredBox(color: innGreen)
                            : CachedNetworkImage(
                                imageUrl: photoUrl,
                                fit: BoxFit.cover,
                                fadeInDuration:
                                    const Duration(milliseconds: 150),
                                placeholder: (_, __) =>
                                    const ColoredBox(color: innGreen),
                                errorWidget: (_, __, ___) =>
                                    const ColoredBox(color: innGreen),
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
                        Text(
                          activityName,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (hasVendorTitle) ...[
                          const SizedBox(height: 10),
                          Text(
                            vendorTitle,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ] else if (!isStandaloneActivity &&
                            planTitle.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            planTitle,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: sub,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (scheduleLine != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            scheduleLine,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: widget.isActive ? innGreen : sub,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (ratingStars != null || tripEnded) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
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
                                  onTap: isUnrated && canRate
                                      ? () {
                                          if (!canRate) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'You can rate after the activity date/time is completed.',
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                            return;
                                          }
                                          _openRateDialog(
                                            vendorId: vendorId,
                                            vendorName: vendorNameStr ?? '',
                                            activityName: activityName,
                                            vendorProfilePhotoUrl:
                                                vendorPhotoStr,
                                            hostedPlanId: planId
                                                    .trim()
                                                    .isEmpty
                                                ? null
                                                : planId.trim(),
                                          );
                                        }
                                      : null,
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
            ],
          ),
        ),
        ),
      ),
    );
  }
}
