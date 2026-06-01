import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/direct_activity_reservation_screen.dart';
import 'package:app/user/widgets/ticket_pass_styles.dart';

/// Opens the activity pass for a public listing in a bottom sheet.
/// Fetches check-in credentials from the server (host or approved joiner only).
Future<void> showPublicActivityTicketBottomSheet({
  required BuildContext context,
  required AppUser user,
  required Map<String, dynamic> listing,
}) async {
  final api = InnApiService();
  Map<String, dynamic> ticket;
  try {
    ticket = await _fetchPublicActivityTicket(api, listing);
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_ticketErrorMessage(e)),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }

  final bookingId = _str(ticket, ['bookingId', 'booking_id']);
  final qrPayload = _str(ticket, ['qrPayload', 'qr_payload']);
  if (bookingId.isEmpty || qrPayload.isEmpty) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Check-in QR could not be loaded. Pull to refresh and try again.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }

  final vendorId = _str(listing, ['vendorId', 'vendor_id']);
  final businessName = _str(listing, ['vendorBusinessName', 'vendor_business_name']);
  final vendorPhoto = _str(listing, ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']);
  final vendorMap = <String, dynamic>{
    if (businessName.isNotEmpty) ...{
      'businessName': businessName,
      'business_name': businessName,
    },
    if (vendorPhoto.isNotEmpty) ...{
      'profile_photo_url': vendorPhoto,
      'profilePhotoUrl': vendorPhoto,
    },
  };
  final role = _str(ticket, ['role']).toLowerCase();
  final isHost = role == 'host' ||
      (role.isEmpty &&
          (_str(listing, ['hostUserId', 'host_user_id']).isNotEmpty
              ? user.uid == _str(listing, ['hostUserId', 'host_user_id'])
              : user.uid == vendorId));
  final listingStatus = _str(listing, ['status']).toLowerCase();

  HapticFeedback.lightImpact();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final sheetBg = TicketPassStyle.screenBackground(isDark);
      final handleColor =
          isDark ? Colors.grey.shade700 : Colors.grey.shade300;
      final bottomInset = MediaQuery.paddingOf(sheetContext).bottom;
      return Material(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(bottom: 40 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: handleColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              DirectActivityReservationScreen(
                ticketOnly: true,
                embedInBottomSheet: true,
                hideHostPublicPanel: true,
                user: user,
                vendorId: vendorId,
                vendor: vendorMap,
                initialBookingId: bookingId,
                initialTicketQrPayload: qrPayload,
                ticketVisitSummary: _formatTicketVisitSummary(listing),
                ticketActivityName: _str(listing, ['title']),
                isBookingOwner: isHost,
                initialPublicActivityOpen: isHost && listingStatus == 'open',
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<Map<String, dynamic>> _fetchPublicActivityTicket(
  InnApiService api,
  Map<String, dynamic> listing,
) async {
  final listingId = _str(listing, ['id', 'listingId', 'listing_id']);
  final bookingId = _str(listing, ['bookingId', 'booking_id']);

  if (listingId.isNotEmpty) {
    try {
      return await api.getPublicActivityTicket(listingId);
    } on ApiException catch (e) {
      if (bookingId.isEmpty) rethrow;
      if (e.statusCode != 404 && e.code != 'TICKET_NOT_READY') rethrow;
    }
  }

  if (bookingId.isNotEmpty) {
    return api.getBookingCheckInTicket(bookingId);
  }

  throw ApiException(
    statusCode: 400,
    code: 'BAD_REQUEST',
    message: 'Missing activity id for check-in',
  );
}

/// Builds a listing-shaped map from GET /api/users/me/active-tickets row.
Map<String, dynamic> listingMapFromActiveTicketRow(Map<String, dynamic> row) {
  return {
    'id': row['listingId'] ?? row['listing_id'] ?? '',
    'listingId': row['listingId'] ?? row['listing_id'] ?? '',
    'listing_id': row['listingId'] ?? row['listing_id'] ?? '',
    'bookingId': row['bookingId'] ?? row['booking_id'] ?? row['id'],
    'booking_id': row['bookingId'] ?? row['booking_id'] ?? row['id'],
    'hostUserId': row['hostUserId'] ?? row['host_user_id'],
    'host_user_id': row['hostUserId'] ?? row['host_user_id'],
    'vendorId': row['vendorId'] ?? row['vendor_id'],
    'vendor_id': row['vendorId'] ?? row['vendor_id'],
    'title': row['activityName'] ?? row['activity_name'] ?? 'Activity',
    'scheduledStart': row['scheduledStart'] ?? row['scheduled_start'],
    'scheduled_start': row['scheduledStart'] ?? row['scheduled_start'],
    'scheduledEnd': row['scheduledEnd'] ?? row['scheduled_end'],
    'scheduled_end': row['scheduledEnd'] ?? row['scheduled_end'],
    'vendorBusinessName': row['vendorName'] ?? row['vendor_name'],
    'vendor_business_name': row['vendorName'] ?? row['vendor_name'],
    'vendorProfilePhotoUrl':
        row['vendorProfilePhotoUrl'] ?? row['vendor_profile_photo_url'],
    'vendor_profile_photo_url':
        row['vendorProfilePhotoUrl'] ?? row['vendor_profile_photo_url'],
    'status': row['listingStatus'] ??
        row['listing_status'] ??
        row['status'] ??
        'closed',
    'ticketAvailable': true,
    'ticket_available': true,
  };
}

String _ticketErrorMessage(Object e) {
  if (e is ApiException) {
    if (e.code == 'TICKET_NOT_READY' || e.statusCode == 404) {
      return 'Check-in QR is not ready yet. Complete your venue reservation first.';
    }
    if (e.code == 'PAYMENT_REQUIRED') {
      return 'Complete payment to get your check-in ticket.';
    }
    if (e.statusCode == 403) {
      return 'Check-in QR unlocks after the host approves your join request.';
    }
    return e.toUserMessage();
  }
  return 'Could not load check-in QR. Pull to refresh and try again.';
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

String _formatTicketVisitSummary(Map<String, dynamic> listing) {
  final start = _parseDt(listing, ['scheduledStart', 'scheduled_start']);
  final end = _parseDt(listing, ['scheduledEnd', 'scheduled_end']);
  if (start == null) return '';
  final dateStr = DateFormat('d MMM yyyy').format(start.toLocal());
  final fromStr = DateFormat('HH:mm').format(start.toLocal());
  if (end != null) {
    final toStr = DateFormat('HH:mm').format(end.toLocal());
    return '$dateStr, $fromStr – $toStr';
  }
  return '$dateStr, $fromStr';
}

DateTime? _parseDt(Map<String, dynamic> m, List<String> keys) {
  final s = _str(m, keys);
  if (s.isEmpty) return null;
  return DateTime.tryParse(s);
}
