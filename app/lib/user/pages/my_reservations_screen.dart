import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_offline_cache.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/pages/direct_activity_reservation_screen.dart';
import 'package:app/user/pages/hosted_plan_detail_screen.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/paymob_host_checkout_screen.dart';
import 'package:intl/intl.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/user/utils/past_reservation_filters.dart';
import 'package:app/user/widgets/activity_vendor_rating_dialog.dart';
import 'package:app/user/widgets/public_activity_ticket_sheet.dart';

/// Same plan thumbnail as profile past tickets and My Plans tab.
const String _kActivePlanTicketImageAsset = 'assets/hosted plan.png';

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

  /// When true, only finished activity windows (past trip end).
  final bool onlyPastFinished;
  /// When true, only upcoming/active reserved tickets.
  final bool onlyActiveTickets;

  /// Preloaded active tickets (avoids duplicate fetch from home bottom sheet).
  final List<Map<String, dynamic>>? initialActiveTickets;

  const MyBookingsListView({
    super.key,
    required this.user,
    this.embedded = false,
    this.onlyDirectVendorBookings = false,
    this.onlyPastFinished = false,
    this.onlyActiveTickets = false,
    this.initialActiveTickets,
  });

  @override
  State<MyBookingsListView> createState() => _MyBookingsListViewState();
}

class _MyBookingsListViewState extends State<MyBookingsListView> {
  late Future<List<dynamic>> _future;
  final Map<String, int> _localSubmittedRatings = <String, int>{};

  void _onActivityBookingsRevision() {
    if (mounted) _reload();
  }

  /// Active tickets need a live list; offline cache can lag behind a new reservation.
  bool get _preferOfflineBookings =>
      !widget.onlyActiveTickets && !widget.embedded;

  Future<List<dynamic>> _loadBookings({bool forceRefresh = false}) {
    if (widget.onlyActiveTickets) {
      return PlanService().getMyActiveTickets(forceRefresh: forceRefresh);
    }
    return PlanService().getMyBookings(preferOfflineFirst: _preferOfflineBookings);
  }

  @override
  void initState() {
    super.initState();
    if (widget.onlyActiveTickets && widget.initialActiveTickets != null) {
      _future = Future.value(widget.initialActiveTickets);
    } else {
      _future = _loadBookings();
    }
    PlanService.activityBookingsRevision
        .addListener(_onActivityBookingsRevision);
  }

  @override
  void dispose() {
    PlanService.activityBookingsRevision
        .removeListener(_onActivityBookingsRevision);
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = _loadBookings(forceRefresh: widget.onlyActiveTickets);
    });
  }

  /// Direct activity + card checkout: row exists before Paymob succeeds — not a confirmed reservation yet.
  bool _isAwaitingCardPayment(Map<String, dynamic> map) {
    final planId = (map['planId'] ?? map['plan_id'] ?? '').toString().trim();
    if (planId.isNotEmpty) return false;
    final paidAt = map['directPaymentPaidAt'] ?? map['direct_payment_paid_at'];
    if (paidAt != null) return false;
    final awaiting = map['awaitingPaymobCard'] == true ||
        map['awaiting_paymob_card'] == true;
    final legacyStatus = (map['bookingStatus'] ?? map['booking_status'] ?? '')
        .toString()
        .toLowerCase();
    final unifiedState =
        (map['state'] ?? map['bookingState'] ?? '').toString().toLowerCase();
    return awaiting ||
        legacyStatus == 'pending' ||
        unifiedState == 'held' ||
        unifiedState == 'payment_pending';
  }

  /// The booking was cancelled because its hold timed out, not because the guest
  /// actively cancelled. Rendered with a different chip/message so users can tell.
  bool _isExpiryCancelled(Map<String, dynamic> map) {
    final state =
        (map['state'] ?? map['bookingState'] ?? '').toString().toLowerCase();
    if (state != 'cancelled') return false;
    final paidAt = map['directPaymentPaidAt'] ?? map['direct_payment_paid_at'];
    return paidAt == null;
  }

  /// Operations marked this booking as requiring a manual refund (very late webhook
  /// vs. expired hold, etc). The mobile app surfaces it so the guest is not left
  /// wondering why they were charged.
  bool _refundRequired(Map<String, dynamic> map) {
    return map['refundRequired'] == true || map['refund_required'] == true;
  }

  Map<String, dynamic> _paymobBillingForUser() {
    final u = widget.user;
    final name = u.name.trim();
    String first = 'Guest';
    String last = 'User';
    if (name.isNotEmpty) {
      final parts = name.split(RegExp(r'\s+'));
      first = parts.first;
      last = parts.length > 1 ? parts.sublist(1).join(' ') : 'User';
    }
    return {
      'email':
          u.email.trim().isNotEmpty ? u.email.trim() : 'customer@example.com',
      'phone_number': u.phoneNumber.trim().isNotEmpty
          ? u.phoneNumber.trim()
          : '+201000000000',
      'first_name': first,
      'last_name': last,
    };
  }

  Future<void> _resumeDirectBookingPayment(
    BuildContext context,
    String bookingId,
  ) async {
    final bid = bookingId.trim();
    if (bid.isEmpty) return;
    HapticFeedback.lightImpact();
    try {
      final api = InnApiService();
      final session = await api.createPaymobPaymentSession(
        purpose: 'direct_booking',
        bookingId: bid,
        billingData: _paymobBillingForUser(),
      );
      final iframeUrl = session['iframeUrl'] as String?;
      if (iframeUrl == null || iframeUrl.isEmpty) {
        throw Exception('Missing payment session URL');
      }
      if (!context.mounted) return;
      final paid = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          fullscreenDialog: true,
          builder: (_) => PaymobHostCheckoutScreen(iframeUrl: iframeUrl),
        ),
      );
      if (paid != true || !context.mounted) return;
      for (var i = 0; i < 30; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        final b = await api.getBooking(bid);
        final done = b['directPaymentPaidAt'] ?? b['direct_payment_paid_at'];
        final state =
            (b['state'] ?? b['bookingState'] ?? '').toString().toLowerCase();
        // Backend webhook flips state -> 'confirmed' and direct_payment_paid_at
        // under the same transaction, so either signal confirms the booking.
        if (done != null || state == 'confirmed') break;
        // Hold expired before Paymob callback landed — stop polling early so
        // the user gets "reservation cancelled" messaging instead of spinning.
        if (state == 'cancelled') break;
      }
      if (context.mounted) {
        _reload();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payment recorded. Your reservation is confirmed.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (!context.mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
  }

  Future<void> _confirmCancelUnpaidHold(
    BuildContext context,
    String bookingId,
  ) async {
    final bid = bookingId.trim();
    if (bid.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this hold?'),
        content: const Text(
          'You have not finished card payment. Cancel to release the time slot.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: innGreen),
            child: const Text('Cancel hold'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      await InnApiService().cancelBooking(bid);
      if (!context.mounted) return;
      _reload();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reservation cancelled.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
  }

  /// Activity window considered finished — same basis as when we show the rating UI.
  bool _hasTripEnded(Map<String, dynamic> map) =>
      isPastFinishedActivityBooking(map);

  /// Returns true when the trip has ended and no rating has been submitted
  /// (checking both the backend-returned stars and any locally-submitted rating
  /// that hasn't yet been reflected by a fresh reload).
  bool _canRateBooking(Map<String, dynamic> map, {int? resolvedStars}) {
    if (resolvedStars != null) return false;
    return _hasTripEnded(map);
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
      onSubmit: (stars) => PlanService().submitVendorRating(
        vendorId: vendorId.trim(),
        stars: stars,
        hostedPlanId: hostedPlanId,
        bookingId: bookingId.trim(),
      ),
    );
    if (submitted != null && mounted && bookingId.trim().isNotEmpty) {
      setState(() {
        _localSubmittedRatings[bookingId.trim()] = submitted;
      });
      _reload();
    }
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
            ? 'INN_DIRECT:$code'
            : (bid.isNotEmpty ? 'INN_DIRECT_BOOKING:$bid' : ''));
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
    bool awaitingCardPayment = false,
    VoidCallback? onResumePayment,
    VoidCallback? onCancelHold,

    /// When false and unrated, the rating strip is hidden (activity still in the future / in progress).
    required bool tripEnded,
    String? scheduledStartIso,
    String? scheduledEndIso,
    String ticketKind = 'booking',
    Map<String, dynamic>? activeTicketRow,
  }) {
    final vendorTitle = (vendorName ?? '').trim();
    final hasVendorTitle = vendorTitle.isNotEmpty;
    final photoUrl = (vendorProfilePhotoUrl ?? '').trim();
    final showPlanTicketChrome = widget.onlyActiveTickets &&
        !isStandaloneActivity &&
        planId.isNotEmpty;

    void onOpen() {
      HapticFeedback.lightImpact();
      // Active tickets: open the QR pass (plan ticket or direct activity ticket).
      if (widget.onlyActiveTickets) {
        if (ticketKind == 'public_activity' && activeTicketRow != null) {
          showPublicActivityTicketBottomSheet(
            context: context,
            user: widget.user,
            listing: listingMapFromActiveTicketRow(activeTicketRow),
          );
          return;
        }
        if (planId.isNotEmpty) {
          Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(
              builder: (_) => HostedPlanDetailScreen(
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
          scheduledStartIso: scheduledStartIso,
          scheduledEndIso: scheduledEndIso,
        );
        return;
      }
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
      if (widget.onlyDirectVendorBookings || widget.onlyPastFinished) {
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
          scheduledStartIso: scheduledStartIso,
          scheduledEndIso: scheduledEndIso,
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
      color: isDark ? Theme.of(context).cardColor : Colors.white,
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
              if (awaitingCardPayment) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF3D2800)
                        : Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? Colors.orange.shade700
                          : Colors.orange.shade200,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.hourglass_top_rounded,
                            size: 22,
                            color: Colors.orange.shade800,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Card payment not finished — the slot is held until you pay or cancel.',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (onResumePayment != null) ...[
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: onResumePayment,
                          style: FilledButton.styleFrom(
                            backgroundColor: innGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          child: const Text(
                            'Pay with card',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      if (onCancelHold != null) ...[
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: onCancelHold,
                          child: Text(
                            'Cancel and release slot',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 108,
                    height: 108,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: showPlanTicketChrome
                          ? Image.asset(
                              _kActivePlanTicketImageAsset,
                              width: 108,
                              height: 108,
                              fit: BoxFit.cover,
                              gaplessPlayback: true,
                              errorBuilder: (_, __, ___) =>
                                  const ColoredBox(color: innGreen),
                            )
                          : photoUrl.isEmpty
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            showPlanTicketChrome
                                ? planTitle
                                : (hasVendorTitle
                                    ? vendorTitle
                                    : (isStandaloneActivity
                                        ? activityName
                                        : planTitle)),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 10),
                          if (showPlanTicketChrome) ...[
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
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: sub,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ] else if (hasVendorTitle) ...[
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
              if (awaitingCardPayment || ratingStars != null || tripEnded) ...[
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
                  child: awaitingCardPayment
                      ? Row(
                          children: [
                            Icon(Icons.info_outline_rounded,
                                size: 18, color: sub),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Rating opens after the activity time has finished.',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: sub,
                                ),
                              ),
                            ),
                          ],
                        )
                      : ratingStars != null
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
            ],
          ),
        ),
      ),
    );
  }

  /// Direct vendor bookings have no `planId`; plan activity reservations always do.
  static bool _isDirectVendorBooking(dynamic raw) {
    if (raw is! Map) return false;
    return isDirectVendorBookingMap(Map<String, dynamic>.from(raw));
  }

  static bool _matchesPastFinishedFilter(Map<String, dynamic> map) {
    if (isCancelledActivityBooking(map)) return false;
    if (isAwaitingActivityBookingPayment(map)) return false;
    return isPastFinishedActivityBooking(map);
  }

  static bool _matchesActiveTicketFilter(Map<String, dynamic> map) {
    return isActiveTicketEntry(map);
  }

  static String? _firstNonEmptyStr(Map<String, dynamic> m, List<String> keys) {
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
    final pastOnly = widget.onlyPastFinished;
    final activeOnly = widget.onlyActiveTickets;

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
                height:
                    embedded ? 140 : MediaQuery.sizeOf(context).height * 0.35,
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
                height:
                    embedded ? 120 : MediaQuery.sizeOf(context).height * 0.35,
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
        final rawItems = raw is List ? List<dynamic>.from(raw) : <dynamic>[];
        var items = directOnly
            ? rawItems.where(_isDirectVendorBooking).toList()
            : rawItems;
        if (pastOnly) {
          items = items
              .where((e) =>
                  e is Map &&
                  _matchesPastFinishedFilter(Map<String, dynamic>.from(e)))
              .toList();
          items.sort((a, b) {
            final ta = pastActivityBookingSortTime(
              Map<String, dynamic>.from(a as Map),
            );
            final tb = pastActivityBookingSortTime(
              Map<String, dynamic>.from(b as Map),
            );
            if (ta == null && tb == null) return 0;
            if (ta == null) return 1;
            if (tb == null) return -1;
            return tb.compareTo(ta);
          });
        }
        if (activeOnly) {
          items = items
              .where((e) =>
                  e is Map &&
                  _matchesActiveTicketFilter(Map<String, dynamic>.from(e)))
              .toList();
          items.sort((a, b) {
            final ma = Map<String, dynamic>.from(a as Map);
            final mb = Map<String, dynamic>.from(b as Map);
            final ta =
                parsePastReservationLocalTime(ma['scheduledStart'] ?? ma['scheduled_start']) ??
                parsePastReservationLocalTime(ma['tripEndAt'] ?? ma['trip_end_at']);
            final tb =
                parsePastReservationLocalTime(mb['scheduledStart'] ?? mb['scheduled_start']) ??
                parsePastReservationLocalTime(mb['tripEndAt'] ?? mb['trip_end_at']);
            if (ta == null && tb == null) return 0;
            if (ta == null) return 1;
            if (tb == null) return -1;
            return ta.compareTo(tb);
          });
        }
        if (items.isEmpty) {
          final hadPlanRows = directOnly &&
              !pastOnly &&
              !activeOnly &&
              rawItems.isNotEmpty &&
              rawItems.any((e) => !_isDirectVendorBooking(e));
          final compactEmpty = embedded && activeOnly;
          final emptyTitle = activeOnly
              ? 'No active tickets'
              : pastOnly
                  ? 'No past activity tickets'
                  : directOnly
                      ? (hadPlanRows
                          ? 'No activity bookings here'
                          : 'No activity bookings yet')
                      : 'No reservations yet';
          final emptySubtitle = activeOnly
              ? 'Your bookings, accepted plan invites, and approved public activities will appear here.'
              : pastOnly
                  ? 'Finished activity bookings will show up here after your visit time.'
                  : directOnly
                      ? (hadPlanRows
                          ? 'Plan reservations stay under the Plans tab.'
                          : 'Open Activities from the home flow, pick a vendor, and tap Reserve to book a time.')
                      : 'Reserve from a public plan or book an activity from the Activities tab.';

          if (compactEmpty) {
            return ListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                Icon(Icons.confirmation_number_outlined,
                    size: 40, color: sub.withOpacity(0.7)),
                const SizedBox(height: 12),
                Text(
                  emptyTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 6),
                Text(
                  emptySubtitle,
                  style: TextStyle(fontSize: 13, color: sub, height: 1.35),
                  textAlign: TextAlign.center,
                ),
              ],
            );
          }

          return ListView(
            shrinkWrap: embedded,
            physics: embedded
                ? const NeverScrollableScrollPhysics()
                : const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height:
                    embedded ? 160 : MediaQuery.sizeOf(context).height * 0.45,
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
                          emptyTitle,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: textColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          emptySubtitle,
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
            final bid =
                m['id']?.toString() ?? m['booking_id']?.toString() ?? '';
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
            var planTitle =
                (map['planTitle'] ?? map['plan_title'])?.toString().trim() ??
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
            final startIso = start?.toString().trim();
            final endIso = end?.toString().trim();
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
            final bookingConfirmationCode = _firstNonEmptyStr(map, [
              'confirmationCode',
              'confirmation_code',
            ]);
            final ratingStarsRaw = map['ratingStars'] ?? map['rating_stars'];
            final backendRatingStars = ratingStarsRaw is num
                ? ratingStarsRaw.toInt()
                : int.tryParse(ratingStarsRaw?.toString() ?? '');
            final ratingStars = _localSubmittedRatings[bookingRowId.trim()] ??
                backendRatingStars;
            final isUnrated = ratingStars == null;
            final canRateBooking =
                _canRateBooking(map, resolvedStars: ratingStars);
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
            final awaitingCardPayment =
                isStandaloneActivity && _isAwaitingCardPayment(map);
            final tripEnded = _hasTripEnded(map);
            final ticketKind = (map['ticketKind'] ?? map['ticket_kind'] ?? 'booking')
                .toString()
                .trim();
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
                scheduledStartIso:
                    startIso != null && startIso.isNotEmpty ? startIso : null,
                scheduledEndIso: endIso != null && endIso.isNotEmpty ? endIso : null,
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
                          activityName: activityName,
                          vendorProfilePhotoUrl: vendorPhotoStr,
                          hostedPlanId:
                              planId.trim().isEmpty ? null : planId.trim(),
                          bookingId: bookingRowId,
                        );
                      }
                    : null,
                linePriceEgp: linePriceEgp,
                paymentRecorded: paymentRecorded,
                awaitingCardPayment: awaitingCardPayment,
                onResumePayment: awaitingCardPayment && bookingRowId.isNotEmpty
                    ? () => _resumeDirectBookingPayment(
                          context,
                          bookingRowId,
                        )
                    : null,
                onCancelHold: awaitingCardPayment && bookingRowId.isNotEmpty
                    ? () => _confirmCancelUnpaidHold(
                          context,
                          bookingRowId,
                        )
                    : null,
                tripEnded: tripEnded,
                ticketKind: ticketKind,
                activeTicketRow: widget.onlyActiveTickets ? map : null,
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
          _future = _loadBookings(forceRefresh: widget.onlyActiveTickets);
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
