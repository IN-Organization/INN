import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/navigation/activity_order_listing_cache.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/user/widgets/public_activity_ticket_sheet.dart';

/// Opens [PublicActivityDetailScreen] for an Orders / tickets-feed activity row.
/// Returns true when navigation happened; false when the row cannot be opened.
Future<bool> openActivityOrderDetail({
  required BuildContext context,
  required AppUser user,
  required Map<String, dynamic> row,
}) async {
  final listing = await resolveListingForActivityOrderRow(user: user, row: row);
  if (listing == null) return false;
  if (!context.mounted) return false;

  HapticFeedback.lightImpact();
  await Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => PublicActivityDetailScreen(
        user: user,
        listing: listing,
      ),
    ),
  );
  return true;
}

Future<Map<String, dynamic>?> resolveListingForActivityOrderRow({
  required AppUser user,
  required Map<String, dynamic> row,
}) async {
  final kind =
      (row['ticketKind'] ?? row['ticket_kind'] ?? 'booking').toString().trim();

  if (kind == 'public_activity') {
    var listing = listingMapFromActiveTicketRow(row);
    final listingId = _str(listing, ['id', 'listingId', 'listing_id']);
    if (listingId.isEmpty) return null;

    final cacheKey = ActivityOrderListingCache.listingKey(listingId);
    final cached = ActivityOrderListingCache.get(cacheKey);
    if (cached != null) {
      return _mergePublicActivityListing(
        listing: listing,
        row: row,
        listingId: listingId,
        full: cached,
      );
    }

    try {
      final full = await InnApiService().getPublicActivityByIdForViewer(listingId);
      if (full != null) {
        listing = _mergePublicActivityListing(
          listing: listing,
          row: row,
          listingId: listingId,
          full: full,
        );
        ActivityOrderListingCache.put(cacheKey, listing);
      }
    } catch (_) {
      // Seed detail from order row; screen refreshes on open.
    }
    return listing;
  }

  final bookingId = _str(row, ['bookingId', 'booking_id', 'id']);
  if (bookingId.isEmpty) return null;

  final bookingCacheKey = ActivityOrderListingCache.bookingKey(bookingId);
  final cachedBooking = ActivityOrderListingCache.get(bookingCacheKey);
  if (cachedBooking != null) return cachedBooking;

  try {
    final res = await InnApiService().getBookingPublicActivity(bookingId);
    final listing = _listingFromOrderRowAndBookingApi(
      user: user,
      row: row,
      apiRes: res,
    );
    ActivityOrderListingCache.put(bookingCacheKey, listing);
    return listing;
  } catch (_) {
    final listing =
        _listingFromOrderRowOnly(user: user, row: row, bookingId: bookingId);
    ActivityOrderListingCache.put(bookingCacheKey, listing);
    return listing;
  }
}

Map<String, dynamic> _mergePublicActivityListing({
  required Map<String, dynamic> listing,
  required Map<String, dynamic> row,
  required String listingId,
  required Map<String, dynamic> full,
}) {
  return {
    ...listing,
    ...full,
    'id': listingId,
    'bookingId': _str(row, ['bookingId', 'booking_id', 'id']).isNotEmpty
        ? _str(row, ['bookingId', 'booking_id', 'id'])
        : _str(full, ['bookingId', 'booking_id']),
    'booking_id': _str(row, ['bookingId', 'booking_id', 'id']).isNotEmpty
        ? _str(row, ['bookingId', 'booking_id', 'id'])
        : _str(full, ['bookingId', 'booking_id']),
  };
}

Map<String, dynamic> _listingFromOrderRowAndBookingApi({
  required AppUser user,
  required Map<String, dynamic> row,
  required Map<String, dynamic> apiRes,
}) {
  var listing = listingMapFromActiveTicketRow(row);
  final listingRow = apiRes['listing'];
  final isPublic = apiRes['isPublic'] == true;

  if (listingRow is Map) {
    listing = {
      ...listing,
      ...Map<String, dynamic>.from(listingRow),
    };
  }

  final bookingId = _str(row, ['bookingId', 'booking_id', 'id']);
  listing['bookingId'] = bookingId;
  listing['booking_id'] = bookingId;
  listing['hostUserId'] ??= user.uid;
  listing['host_user_id'] ??= user.uid;
  listing['status'] = isPublic ? 'open' : 'closed';

  _applyScheduleFields(listing, apiRes);
  _applyScheduleFields(listing, row);
  return listing;
}

Map<String, dynamic> _listingFromOrderRowOnly({
  required AppUser user,
  required Map<String, dynamic> row,
  required String bookingId,
}) {
  final listing = listingMapFromActiveTicketRow(row);
  listing['bookingId'] = bookingId;
  listing['booking_id'] = bookingId;
  listing['hostUserId'] ??= user.uid;
  listing['host_user_id'] ??= user.uid;
  listing['status'] = 'closed';
  _applyScheduleFields(listing, row);
  return listing;
}

void _applyScheduleFields(
  Map<String, dynamic> listing,
  Map<String, dynamic> source,
) {
  for (final key in ['scheduledStart', 'scheduled_start']) {
    final v = source[key];
    if (v != null && v.toString().trim().isNotEmpty) {
      listing['scheduledStart'] = v;
      listing['scheduled_start'] = v;
      break;
    }
  }
  for (final key in ['scheduledEnd', 'scheduled_end']) {
    final v = source[key];
    if (v != null && v.toString().trim().isNotEmpty) {
      listing['scheduledEnd'] = v;
      listing['scheduled_end'] = v;
      break;
    }
  }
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
