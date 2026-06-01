import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/check_in_branding.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_offline_cache.dart';
import 'package:app/user/navigation/open_activity_order.dart';
import 'package:app/user/pages/direct_activity_reservation_screen.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/user/widgets/public_activity_ticket_sheet.dart';

/// Opens the check-in pass for an active-tickets feed row (not activity/plan detail).
Future<bool> openActiveTicketPass({
  required BuildContext context,
  required AppUser user,
  required Map<String, dynamic> row,
}) async {
  final planId = _str(row, ['planId', 'plan_id']);
  final ticketKind =
      _str(row, ['ticketKind', 'ticket_kind']).isEmpty ? 'booking' : _str(row, ['ticketKind', 'ticket_kind']);

  if (ticketKind == 'public_activity') {
    final listing = await resolveListingForActivityOrderRow(user: user, row: row);
    if (listing == null) return false;
    if (!context.mounted) return false;
    HapticFeedback.lightImpact();
    await showPublicActivityTicketBottomSheet(
      context: context,
      user: user,
      listing: listing,
    );
    return true;
  }

  if (planId.isNotEmpty) {
    if (!context.mounted) return false;
    HapticFeedback.lightImpact();
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => HostedPlanDetailScreen(
          user: user,
          hostedPlanId: planId,
        ),
      ),
    );
    return true;
  }

  final vendorId = _str(row, ['vendorId', 'vendor_id']);
  final bookingId = _str(row, ['bookingId', 'booking_id', 'id']);
  if (vendorId.isEmpty || bookingId.isEmpty) return false;

  final activityName = _str(row, ['activityName', 'activity_name']).isEmpty
      ? 'Activity'
      : _str(row, ['activityName', 'activity_name']);
  final dateTimeStr = _formatBookingDateTime(
    row['scheduledStart'] ?? row['scheduled_start'],
    row['scheduledEnd'] ?? row['scheduled_end'],
  );
  final confirmationCode = _str(row, ['confirmationCode', 'confirmation_code']);
  final vendorName = _str(row, ['vendorName', 'vendor_name', 'businessName', 'business_name']);
  final vendorPhoto =
      _str(row, ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']);
  final lineRaw = row['linePrice'] ?? row['line_price'];
  double? linePriceEgp;
  if (lineRaw is num) {
    linePriceEgp = lineRaw.toDouble();
  } else if (lineRaw != null) {
    linePriceEgp = double.tryParse(lineRaw.toString());
  }
  final paidAt = row['directPaymentPaidAt'] ?? row['direct_payment_paid_at'];
  final paymentRecorded = paidAt != null;

  if (!context.mounted) return false;
  await openDirectActivityTicketPass(
    context: context,
    user: user,
    vendorId: vendorId,
    bookingId: bookingId,
    confirmationCode: confirmationCode.isEmpty ? null : confirmationCode,
    dateTimeStr: dateTimeStr,
    activityName: activityName,
    vendorNameFallback: vendorName.isEmpty ? null : vendorName,
    vendorPhotoFallback: vendorPhoto.isEmpty ? null : vendorPhoto,
    linePriceEgp: linePriceEgp,
    paymentRecorded: paymentRecorded,
    scheduledStartIso: _str(row, ['scheduledStart', 'scheduled_start']).isEmpty
        ? null
        : _str(row, ['scheduledStart', 'scheduled_start']),
    scheduledEndIso: _str(row, ['scheduledEnd', 'scheduled_end']).isEmpty
        ? null
        : _str(row, ['scheduledEnd', 'scheduled_end']),
  );
  return true;
}

/// Direct vendor booking pass (ticket-only full screen).
Future<void> openDirectActivityTicketPass({
  required BuildContext context,
  required AppUser user,
  required String vendorId,
  required String bookingId,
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
  final bid = bookingId.trim();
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
  HapticFeedback.lightImpact();
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => DirectActivityReservationScreen(
        ticketOnly: true,
        user: user,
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

String _str(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    final s = o.toString().trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

String _formatBookingDateTime(dynamic start, dynamic end) {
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
