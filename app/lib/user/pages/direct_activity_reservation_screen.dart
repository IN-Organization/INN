import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/widgets/inn_settings_switch.dart';
import 'package:app/widgets/inn_profile_photo.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/user/pages/host_flow_title_style.dart';
import 'package:app/user/pages/host_flow_primary_button.dart';
import 'package:app/user/pages/paymob_host_checkout_screen.dart';
import 'package:app/user/widgets/checkout_payment_ui.dart';
import 'package:app/user/widgets/plan_vendor_row.dart';
import 'package:app/user/widgets/ticket_pass_styles.dart';
import 'package:app/user/widgets/vendor_slot_calendar.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';

/// Flow: choose time → checkout → public activity host screen (ticket via app bar).
///
/// When [ticketOnly] is true, opens directly on the ticket step (e.g. from My Bookings → Activities).
class DirectActivityReservationScreen extends StatefulWidget {
  final AppUser user;
  final String vendorId;
  final Map<String, dynamic> vendor;

  /// Skip time/payment and show the pass (requires booking + QR fields below).
  final bool ticketOnly;

  final String? initialBookingId;
  final String? initialConfirmationCode;

  /// If null, derived from confirmation code or booking id like after checkout.
  final String? initialTicketQrPayload;

  /// Shown on the pass as the visit time line when [ticketOnly] (no slot picker state).
  final String? ticketVisitSummary;

  /// Activity/offering label on the pass when [ticketOnly] (no selected offering).
  final String? ticketActivityName;

  /// Line price from booking (`line_price` / activity or offering) when [ticketOnly]; shown as total on pass.
  final double? ticketLinePriceEgp;

  /// When true, pass label is "Total paid" (e.g. `direct_payment_paid_at` set); else "Ticket total" if only price known.
  final bool ticketPaymentRecorded;

  /// When [ticketOnly], set to false for joiners viewing a host booking ticket (hides public-activity controls).
  /// When null, ownership is resolved via GET /bookings/:id/public-activity.
  final bool? isBookingOwner;

  /// Seeds the public-activity switch before the host API loads (e.g. listing status `open`).
  final bool? initialPublicActivityOpen;

  /// Ticket-only: render pass inside a parent bottom sheet (no scaffold/back button).
  final bool embedInBottomSheet;

  /// Hides host public-activity toggle (e.g. ticket opened from public activity detail).
  final bool hideHostPublicPanel;

  const DirectActivityReservationScreen({
    super.key,
    required this.user,
    required this.vendorId,
    required this.vendor,
    this.ticketOnly = false,
    this.initialBookingId,
    this.initialConfirmationCode,
    this.initialTicketQrPayload,
    this.ticketVisitSummary,
    this.ticketActivityName,
    this.ticketLinePriceEgp,
    this.ticketPaymentRecorded = false,
    this.isBookingOwner,
    this.initialPublicActivityOpen,
    this.embedInBottomSheet = false,
    this.hideHostPublicPanel = false,
  });

  @override
  State<DirectActivityReservationScreen> createState() =>
      _DirectActivityReservationScreenState();
}

class _DirectActivityReservationScreenState
    extends State<DirectActivityReservationScreen> {
  int _step = 0;
  int? _selectedOfferingIndex;
  DateTime? _slotDay;
  String? _slotLabel;
  bool _submitting = false;
  bool _payWithCard = false;

  String? _bookingId;
  String? _confirmationCode;
  String? _ticketQrPayload;

  final InnApiService _api = InnApiService();
  final FriendService _friendService = FriendService();
  bool _hostPublicLoading = false;
  bool _isPublicActivity = false;
  /// True after host public-activity API succeeds (booking owner only).
  bool _canManagePublicActivity = false;
  List<Map<String, dynamic>> _hostJoinRequests = [];
  bool _hostPublicToggleBusy = false;
  final Set<String> _hostJoinActing = {};
  final TextEditingController _publicPostTitleController =
      TextEditingController();
  String? _publicListingId;
  bool _publicPostSaveBusy = false;

  final GlobalKey _directTicketClipColumnKey = GlobalKey();
  final GlobalKey _directTicketDividerKey = GlobalKey();
  double? _directTicketNotchCenterY;

  void _measureDirectTicketNotch() {
    if (!mounted) return;
    final col = _directTicketClipColumnKey.currentContext?.findRenderObject()
        as RenderBox?;
    final div = _directTicketDividerKey.currentContext?.findRenderObject()
        as RenderBox?;
    if (col == null || div == null) return;
    final yInColumn = div
            .localToGlobal(Offset(0, div.size.height / 2))
            .dy -
        col.localToGlobal(Offset.zero).dy;
    final yClipper = TicketPassStyle.contentPaddingTop + yInColumn;
    if (_directTicketNotchCenterY == null ||
        (yClipper - _directTicketNotchCenterY!).abs() > 4) {
      setState(() => _directTicketNotchCenterY = yClipper);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.ticketOnly) {
      _step = 2;
      _bookingId = widget.initialBookingId?.trim().isNotEmpty == true
          ? widget.initialBookingId!.trim()
          : null;
      final c = widget.initialConfirmationCode?.trim() ?? '';
      _confirmationCode = c.isNotEmpty ? c : null;
      final rawPayload = widget.initialTicketQrPayload?.trim() ?? '';
      if (rawPayload.isNotEmpty) {
        _ticketQrPayload = rawPayload;
      } else {
        final id = _bookingId ?? '';
        _ticketQrPayload = c.isNotEmpty
            ? 'INN_DIRECT:$c'
            : (id.isNotEmpty ? 'INN_DIRECT_BOOKING:$id' : '');
      }
      if (widget.initialPublicActivityOpen != null) {
        _isPublicActivity = widget.initialPublicActivityOpen!;
      }
      if (widget.isBookingOwner == true) {
        _canManagePublicActivity = true;
      }
      if (widget.isBookingOwner != false) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _loadHostPublicActivity());
      }
    }
  }

  @override
  void dispose() {
    _publicPostTitleController.dispose();
    super.dispose();
  }

  String get _effectiveBookingId =>
      (_bookingId ?? widget.initialBookingId ?? '').trim();

  String _defaultPublicPostTitle() {
    final ticketName = widget.ticketActivityName?.trim() ?? '';
    if (ticketName.isNotEmpty) return ticketName;
    final oi = _selectedOfferingIndex;
    final offerings = _offerings;
    if (oi != null && oi >= 0 && oi < offerings.length) {
      return _activityTitleForOffering(offerings[oi]);
    }
    return _vendorTitle();
  }

  String _resolvedPublicPostTitle() {
    final custom = _publicPostTitleController.text.trim();
    if (custom.isNotEmpty) return custom;
    return _defaultPublicPostTitle();
  }

  void _syncPublicPostTitleFromListing(Map<String, dynamic>? listingRow) {
    if (listingRow == null) return;
    _publicListingId = (listingRow['id'] ?? '').toString().trim();
    final storedTitle = (listingRow['title'] ?? '').toString().trim();
    if (storedTitle.isNotEmpty) {
      _publicPostTitleController.text = storedTitle;
      return;
    }
    if (_publicPostTitleController.text.trim().isEmpty) {
      _publicPostTitleController.text = _defaultPublicPostTitle();
    }
  }

  Future<void> _savePublicPostTitle() async {
    final listingId = _publicListingId?.trim() ?? '';
    if (!_isPublicActivity || listingId.isEmpty || _publicPostSaveBusy) return;
    final title = _resolvedPublicPostTitle();
    if (title.isEmpty) return;
    setState(() => _publicPostSaveBusy = true);
    try {
      await _api.patchPublicActivityListingTitle(
        listingId: listingId,
        title: title,
      );
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _publicPostSaveBusy = false);
    }
  }

  Future<void> _loadHostPublicActivity() async {
    final bid = _effectiveBookingId;
    if (bid.isEmpty || !mounted) return;
    if (widget.isBookingOwner == false) return;
    setState(() => _hostPublicLoading = true);
    try {
      final res = await _api.getBookingPublicActivity(bid);
      final jr = res['joinRequests'] as List<dynamic>? ?? [];
      final codeFromApi = (res['confirmationCode'] ?? res['confirmation_code'])
              ?.toString()
              .trim() ??
          '';
      if (!mounted) return;
      final listingRow = res['listing'];
      setState(() {
        _canManagePublicActivity = true;
        _isPublicActivity = res['isPublic'] == true;
        _hostJoinRequests = jr
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(growable: false);
        if (listingRow is Map) {
          _syncPublicPostTitleFromListing(
            Map<String, dynamic>.from(listingRow),
          );
        } else if (_publicPostTitleController.text.trim().isEmpty) {
          _publicPostTitleController.text = _defaultPublicPostTitle();
        }
        if (codeFromApi.isNotEmpty) {
          _confirmationCode = codeFromApi;
          _ticketQrPayload = 'INN_DIRECT:$codeFromApi';
        }
        _hostPublicLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final forbidden = e is ApiException &&
          (e.statusCode == 403 ||
              e.code == 'FORBIDDEN' ||
              e.toUserMessage().toLowerCase().contains('forbidden'));
      setState(() {
        if (forbidden) _canManagePublicActivity = false;
        _hostPublicLoading = false;
      });
    }
  }

  bool _showHostPublicControls(String bookingId) {
    if (widget.hideHostPublicPanel) return false;
    if (bookingId.isEmpty) return false;
    if (!widget.ticketOnly) return true;
    if (widget.isBookingOwner == false) return false;
    if (widget.isBookingOwner == true) return true;
    return _canManagePublicActivity;
  }

  Future<void> _onHostPublicToggle(bool value) async {
    final bid = _effectiveBookingId;
    if (bid.isEmpty || _hostPublicToggleBusy) return;
    setState(() => _hostPublicToggleBusy = true);
    try {
      final title = _resolvedPublicPostTitle();
      final res = await _api.patchBookingPublicActivityVisibility(
        bookingId: bid,
        isPublic: value,
        title: value ? title : null,
      );
      if (!mounted) return;
      final listingRow = res['listing'];
      if (listingRow is Map) {
        _syncPublicPostTitleFromListing(
          Map<String, dynamic>.from(listingRow),
        );
      }
      await _loadHostPublicActivity();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _hostPublicToggleBusy = false);
    }
  }

  Future<void> _onHostJoinDecision(String requestId, String status) async {
    if (requestId.isEmpty || _hostJoinActing.contains(requestId)) return;
    setState(() => _hostJoinActing.add(requestId));
    try {
      await _api.patchPublicActivityJoinRequest(requestId, status);
      if (!mounted) return;
      await _loadHostPublicActivity();
    } catch (e) {
      if (!mounted) return;
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) {
        setState(() => _hostJoinActing.remove(requestId));
      }
    }
  }

  void _openJoinRequesterProfile(String uid) {
    if (uid.isEmpty) return;
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final theme = Theme.of(ctx);
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            bottom: MediaQuery.of(ctx).padding.bottom + 24,
            top: 8,
          ),
          child: FutureBuilder<AppUser?>(
            future: _friendService.getUserByUid(uid),
            builder: (context, snap) {
              final u = snap.data;
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 120,
                  child: Center(child: CircularProgressIndicator(color: innGreen)),
                );
              }
              if (u == null) {
                return const Text('Could not load profile.');
              }
              return Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      InnProfilePhoto(
                        profilePhotoUrl: u.profilePhotoUrl,
                        radius: 36,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              u.name.isNotEmpty ? u.name : 'Member',
                              style: theme.textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (u.username.isNotEmpty)
                              Text(
                                u.username ?? '',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if ((u.description ?? '').trim().isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      u.description!.trim(),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  static String _joinReqStr(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  List<Map<String, dynamic>> get _offerings {
    final raw = widget.vendor['offerings'];
    if (raw is! List) return [];
    final out = <Map<String, dynamic>>[];
    for (final e in raw) {
      if (e is Map) out.add(Map<String, dynamic>.from(e));
    }
    return out;
  }

  List<Map<String, dynamic>> get _reserved {
    final raw = widget.vendor['reservedSlots'] ?? widget.vendor['reserved_slots'];
    if (raw is! List) return [];
    final out = <Map<String, dynamic>>[];
    for (final e in raw) {
      if (e is Map) out.add(Map<String, dynamic>.from(e));
    }
    return out;
  }

  Map<String, DayHours>? get _hours {
    final oh = widget.vendor['operatingHours'] ?? widget.vendor['operating_hours'];
    if (oh is! Map) return null;
    final out = <String, DayHours>{};
    for (final e in oh.entries) {
      final val = e.value;
      out[e.key.toString()] = DayHours.fromMap(
        val is Map<String, dynamic> ? val : null,
      );
    }
    return out.isEmpty ? null : out;
  }

  int get _slotMinutes {
    final o = widget.vendor['reservationSlotMinutes'] ??
        widget.vendor['reservation_slot_minutes'];
    if (o is int) return o;
    if (o is num) return o.toInt();
    final p = int.tryParse(o?.toString() ?? '');
    return p ?? 60;
  }

  String _vendorTitle() {
    final v = widget.vendor;
    for (final k in ['businessName', 'business_name', 'name']) {
      final s = (v[k] ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return 'Vendor';
  }

  String _offeringName(Map<String, dynamic> o) {
    for (final k in ['name', 'title', 'offeringName', 'offering_name']) {
      final s = (o[k] ?? '').toString().trim();
      if (s.isNotEmpty) return s;
    }
    return 'Activity';
  }

  String _offeringId(Map<String, dynamic> o) {
    return (o['id'] ?? o['offeringId'] ?? o['offering_id'] ?? '').toString().trim();
  }

  int _effectiveOfferingIndex() {
    final o = _offerings;
    if (o.isEmpty) return -1;
    if (o.length == 1) return 0;
    final i = _selectedOfferingIndex;
    if (i != null && i >= 0 && i < o.length) return i;
    return -1;
  }

  String _slotSummary() {
    if (_slotDay == null || (_slotLabel ?? '').isEmpty) return '';
    return '${DateFormat('EEE, MMM d').format(_slotDay!)} · $_slotLabel';
  }

  /// Visit time line on the ticket: from slot picker, or [ticketVisitSummary] when opened ticket-only.
  String _visitLineForTicket() {
    if (widget.ticketOnly) {
      return (widget.ticketVisitSummary ?? '').trim();
    }
    return _slotSummary();
  }

  double? _offeringPriceEgp(Map<String, dynamic>? offering) {
    if (offering == null) return null;
    final p = offering['price'];
    if (p is num) return p.toDouble();
    if (p is String) return double.tryParse(p);
    return null;
  }

  bool _canPayWithCardForOffering(Map<String, dynamic>? offering) {
    final p = _offeringPriceEgp(offering);
    return p != null && p > 0;
  }

  ({String first, String last}) _billingNameParts() {
    final n = widget.user.name.trim();
    if (n.isEmpty) return (first: 'Guest', last: 'User');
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

  /// After Paymob iframe success, wait until webhook creates the booking (no row exists before payment).
  Future<Map<String, dynamic>> _pollDirectBookingIntent(String intentId) async {
    final id = intentId.trim();
    if (id.isEmpty) {
      throw Exception('Missing checkout session');
    }
    for (var i = 0; i < 60; i++) {
      await Future<void>.delayed(const Duration(seconds: 1));
      final s = await _api.getDirectBookingCheckoutIntent(id);
      if (s['expired'] == true) {
        throw Exception('Checkout timed out. Choose the time again.');
      }
      if (s['completed'] == true) {
        final b = s['booking'];
        if (b is Map) {
          return Map<String, dynamic>.from(b);
        }
      }
    }
    throw Exception(
      'Payment is still processing. Check My Bookings in a moment.',
    );
  }

  Future<void> _onCardPay() async {
    final oi = _effectiveOfferingIndex();
    if (oi < 0) return;
    final offering = _offerings[oi];
    if (!_canPayWithCardForOffering(offering)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Card payment needs a priced activity.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    final oid = _offeringId(offering);
    final start = slotStartFromLabel(_slotDay!, _slotLabel!);
    if (start == null || oid.isEmpty) return;

    final sm = _slotMinutes <= 0 ? 60 : _slotMinutes;
    final end = start.add(Duration(minutes: sm));

    setState(() => _submitting = true);
    try {
      final session = await _api.createPaymobPaymentSession(
        purpose: 'direct_booking',
        vendorId: widget.vendorId,
        vendorOfferingId: oid,
        scheduledStart: start.toUtc().toIso8601String(),
        scheduledEnd: end.toUtc().toIso8601String(),
        billingData: _paymobBillingBody(),
      );
      final iframeUrl = session['iframeUrl'] as String?;
      final intentId = (session['directBookingIntentId'] ??
              session['direct_booking_intent_id'])
          ?.toString()
          .trim();
      if (iframeUrl == null || iframeUrl.isEmpty) {
        throw Exception('Missing iframeUrl from payment session');
      }
      if (intentId == null || intentId.isEmpty) {
        throw Exception('Missing checkout session id');
      }
      if (!mounted) return;

      setState(() => _submitting = false);

      final paid = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          fullscreenDialog: true,
          builder: (_) => PaymobHostCheckoutScreen(iframeUrl: iframeUrl),
        ),
      );
      if (paid != true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Card payment was not completed. The time slot stays available.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }

      setState(() => _submitting = true);
      Map<String, dynamic> bookingRow;
      try {
        bookingRow = await _pollDirectBookingIntent(intentId);
      } finally {
        if (mounted) setState(() => _submitting = false);
      }

      if (!mounted) return;
      final id = (bookingRow['id'] ?? bookingRow['booking_id'])?.toString() ?? '';
      final code = (bookingRow['confirmationCode'] ??
              bookingRow['confirmation_code'] ??
              '')
          .toString()
          .trim();
      if (id.isEmpty) throw Exception('No booking id returned');
      await _completeReservationAndOpenActivityDetail(
        bookingId: id,
        start: start,
        end: end,
        offering: offering,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
  }

  Future<void> _onCashPay() async {
    final oi = _effectiveOfferingIndex();
    if (oi < 0) return;
    final offering = _offerings[oi];
    final oid = _offeringId(offering);
    final start = slotStartFromLabel(_slotDay!, _slotLabel!);
    if (start == null || oid.isEmpty) return;

    final sm = _slotMinutes <= 0 ? 60 : _slotMinutes;
    final end = start.add(Duration(minutes: sm));

    setState(() => _submitting = true);
    try {
      // Server creates paid+confirmed booking and confirmation code in one step — slot not taken until then.
      final res = await PlanService().createDirectVendorBooking(
        vendorId: widget.vendorId,
        vendorOfferingId: oid,
        scheduledStartIso: start.toUtc().toIso8601String(),
        scheduledEndIso: end.toUtc().toIso8601String(),
      );
      final id =
          (res['id'] ?? res['bookingId'] ?? res['booking_id'])?.toString() ?? '';
      final code = (res['confirmationCode'] ??
              res['confirmation_code'] ??
              '')
          .toString()
          .trim();
      if (id.isEmpty) throw Exception('No booking id returned');
      if (!mounted) return;
      setState(() => _submitting = false);
      await _completeReservationAndOpenActivityDetail(
        bookingId: id,
        start: start,
        end: end,
        offering: offering,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
  }

  String _activityTitleForOffering(Map<String, dynamic>? offering) {
    final name = offering?['name']?.toString().trim() ?? '';
    if (name.isNotEmpty) return name;
    return _vendorTitle();
  }

  Future<Map<String, dynamic>> _buildHostListingMap({
    required String bookingId,
    required DateTime start,
    required DateTime end,
    Map<String, dynamic>? offering,
  }) async {
    final vendor = widget.vendor;
    final businessName = (vendor['businessName'] ?? vendor['business_name'] ?? '')
        .toString()
        .trim();
    final vendorPhoto = (vendor['profile_photo_url'] ??
            vendor['profilePhotoUrl'] ??
            vendor['cover_photo_url'] ??
            '')
        .toString()
        .trim();
    var map = <String, dynamic>{
      'bookingId': bookingId,
      'booking_id': bookingId,
      'vendorId': widget.vendorId,
      'vendor_id': widget.vendorId,
      'hostUserId': widget.user.uid,
      'host_user_id': widget.user.uid,
      'title': _resolvedPublicPostTitle(),
      'scheduledStart': start.toUtc().toIso8601String(),
      'scheduled_start': start.toUtc().toIso8601String(),
      'scheduledEnd': end.toUtc().toIso8601String(),
      'scheduled_end': end.toUtc().toIso8601String(),
      'status': 'closed',
      if (businessName.isNotEmpty) ...{
        'vendorBusinessName': businessName,
        'vendor_business_name': businessName,
      },
      if (vendorPhoto.isNotEmpty) ...{
        'vendorProfilePhotoUrl': vendorPhoto,
        'vendor_profile_photo_url': vendorPhoto,
      },
    };
    try {
      final res = await _api.getBookingPublicActivity(bookingId);
      final isPublic = res['isPublic'] == true;
      map['status'] = isPublic ? 'open' : 'closed';
      final listingRow = res['listing'];
      if (listingRow is Map) {
        map = {
          ...map,
          ...Map<String, dynamic>.from(listingRow),
          'bookingId': bookingId,
          'booking_id': bookingId,
          'hostUserId': widget.user.uid,
          'host_user_id': widget.user.uid,
        };
      }
    } catch (_) {
      // Host detail still works from booking + vendor fields.
    }
    return map;
  }

  Future<void> _completeReservationAndOpenActivityDetail({
    required String bookingId,
    required DateTime start,
    required DateTime end,
    Map<String, dynamic>? offering,
  }) async {
    PlanService.notifyActivityBookingsChanged();
    if (!mounted) return;
    final listing = await _buildHostListingMap(
      bookingId: bookingId,
      start: start,
      end: end,
      offering: offering,
    );
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PublicActivityDetailScreen(
          user: widget.user,
          listing: listing,
        ),
      ),
    );
  }

  void _finish() {
    PlanService.notifyActivityBookingsChanged();
    if (widget.ticketOnly) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pop();
    Navigator.of(context).pop();
  }

  String _flowStepTitle() {
    switch (_step) {
      case 0:
        return 'Choose time';
      case 1:
        return 'Checkout';
      default:
        return 'Your ticket';
    }
  }

  String _flowStepSubtitle() {
    switch (_step) {
      case 0:
        return 'Pick a slot for your visit at ${_vendorTitle()}.';
      case 1:
        return 'Choose how you\'d like to pay for this reservation.';
      default:
        return 'Show this QR or code at the venue if asked.';
    }
  }

  /// Two-step dash stepper: timing → checkout (ticket is shown after, not a step).
  Widget _directReservationDashStepper(bool isDark) {
    const count = 2;
    final active = _step.clamp(0, count - 1);
    final inactive = isDark ? const Color(0xFF3A3A3A) : Colors.grey.shade300;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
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

  void _onLeadingPressed() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    if (_step == 1) {
      if (_submitting) return;
      setState(() => _step = 0);
      return;
    }
    if (widget.ticketOnly) {
      Navigator.of(context).pop();
      return;
    }
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color ?? Colors.black;
    final sub =
        theme.brightness == Brightness.dark ? Colors.grey.shade400 : Colors.grey.shade600;
    final hours = _hours ?? defaultOperatingHours;
    final offerings = _offerings;
    final oi = _effectiveOfferingIndex();
    final selectedOffering = oi >= 0 ? offerings[oi] : null;

    if (_step == 2) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _measureDirectTicketNotch());
      if (widget.embedInBottomSheet) {
        return ColoredBox(
          color: TicketPassStyle.screenBackground(isDark),
          child: _buildTicketStep(
            context,
            selectedOffering,
            topInset: 0,
            embeddedInBottomSheet: true,
          ),
        );
      }
      return _buildTicketScaffold(context, isDark, selectedOffering);
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 100,
        automaticallyImplyLeading: false,
        leading: Padding(
          padding: const EdgeInsets.only(top: 44, left: 8),
          child: IconButton(
            icon: Icon(Icons.chevron_left_rounded, color: textColor, size: 32),
            onPressed: _onLeadingPressed,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _flowStepTitle(),
                    style: hostFlowStepTitleStyle(textColor),
                  ),
                  const SizedBox(height: hostFlowTitleToSubtitleGap),
                  Text(
                    _flowStepSubtitle(),
                    style: TextStyle(fontSize: 13, color: sub),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (!widget.ticketOnly) ...[
              _directReservationDashStepper(isDark),
              const SizedBox(height: 20),
            ],
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _step == 0
                    ? _buildTimeStep(
                        context, textColor, sub, hours, offerings, selectedOffering)
                    : _buildPaymentStep(
                        context, textColor, sub, selectedOffering),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Same shell as [HostedPlanDetailScreen] ticket (bg, back, scroll, pass shadow).
  Widget _buildTicketScaffold(
    BuildContext context,
    bool isDark,
    Map<String, dynamic>? selectedOffering,
  ) {
    final topInset = MediaQuery.of(context).padding.top;
    final tcMain = TicketPassStyle.ink(isDark);

    return Scaffold(
      backgroundColor: TicketPassStyle.screenBackground(isDark),
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          _buildTicketStep(context, selectedOffering, topInset: topInset),
          Positioned(
            top: topInset,
            left: 0,
            child: IconButton(
              icon: Icon(
                Icons.chevron_left_rounded,
                color: tcMain,
                size: 40,
              ),
              onPressed: _onLeadingPressed,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeStep(
    BuildContext context,
    Color textColor,
    Color sub,
    Map<String, DayHours> hours,
    List<Map<String, dynamic>> offerings,
    Map<String, dynamic>? selectedOffering,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (offerings.length > 1) ...[
          Text(
            'Activity',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(offerings.length, (i) {
              final o = offerings[i];
              final label = _offeringName(o);
              final sel = _selectedOfferingIndex == i;
              return ChoiceChip(
                label: Text(
                  label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: sel ? Colors.white : textColor,
                  ),
                ),
                selected: sel,
                onSelected: (_) => setState(() => _selectedOfferingIndex = i),
                selectedColor: innGreen,
                backgroundColor: Theme.of(context).cardColor,
              );
            }),
          ),
          const SizedBox(height: 24),
        ],
        Text(
          'Available times',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: textColor,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Dimmed slots are taken or have already started.',
          style: TextStyle(fontSize: 12, color: sub),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: SingleChildScrollView(
            child: VendorSlotCalendar(
              textColor: textColor,
              sub: sub,
              operatingHours: hours,
              slotMinutes: _slotMinutes,
              reserved: _reserved,
              selectedSlotDay: _slotDay,
              selectedSlotLabel: _slotLabel,
              onSlotSelected: (day, label) {
                setState(() {
                  _slotDay = DateTime(day.year, day.month, day.day);
                  _slotLabel = label;
                });
              },
            ),
          ),
        ),
        FilledButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            if (offerings.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('This vendor has no bookable activities.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            if (selectedOffering == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Choose an activity first.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            if (_slotDay == null || (_slotLabel ?? '').isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Tap an available time slot.'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              return;
            }
            setState(() => _step = 1);
          },
          style: FilledButton.styleFrom(
            backgroundColor: innGreen,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 16),
          ),
          child: const Text('Continue', style: TextStyle(fontWeight: FontWeight.w700)),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  double? _checkoutLinePriceEgp(Map<String, dynamic>? offering) {
    if (offering != null) {
      final p = offering['price'];
      if (p is num && p > 0) return p.toDouble();
      if (p is String) {
        final parsed = double.tryParse(p);
        if (parsed != null && parsed > 0) return parsed;
      }
    }
    return null;
  }

  Future<void> _onPaymentNext() async {
    if (_submitting) return;
    final oi = _effectiveOfferingIndex();
    final offering = oi >= 0 ? _offerings[oi] : null;
    final activityLabel =
        offering != null ? _offeringName(offering) : 'this activity';
    final when = _slotSummary().isEmpty ? 'your chosen time' : _slotSummary();
    final vendor = _vendorTitle();
    final card = _payWithCard;
    if (card && !_canPayWithCardForOffering(offering)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choose cash or pick a priced activity for card payment.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final payLine = card
        ? 'You’ll pay securely with your card (Paymob) before your visit.'
        : 'You’ll pay cash at the venue. Confirm to complete your booking.';

    final accepted = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final dlgColor =
            Theme.of(ctx).textTheme.bodyLarge?.color ?? Colors.black87;
        return AlertDialog(
          title: const Text('Confirm reservation'),
          content: Text(
            'Reserve $activityLabel at $vendor for $when?\n\n$payLine',
            style: TextStyle(
              height: 1.45,
              color: dlgColor.withValues(alpha: 0.88),
              fontSize: 15,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                HapticFeedback.lightImpact();
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Reserve'),
            ),
          ],
        );
      },
    );

    if (accepted != true || !mounted) return;
    if (card) {
      await _onCardPay();
    } else {
      await _onCashPay();
    }
  }

  Widget _buildPaymentStep(
    BuildContext context,
    Color textColor,
    Color sub,
    Map<String, dynamic>? selectedOffering,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardOk = _canPayWithCardForOffering(selectedOffering);
    final linePrice = _checkoutLinePriceEgp(selectedOffering);
    final payButtonLabel = _payWithCard ? 'Pay with Card' : 'Pay Cash';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Payment method',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 12),
              CheckoutPaymentMethods(
                isDark: isDark,
                textColor: textColor,
                payWithCard: _payWithCard,
                cardEnabled: cardOk && !_submitting,
                cardDisabledSubtitle:
                    'Not available — this activity has no listed price.',
                onSelectCard: () {
                  if (_submitting || !cardOk) return;
                  checkoutSelectPayment(onSelected: () {
                    setState(() => _payWithCard = true);
                  });
                },
                onSelectCash: () {
                  if (_submitting) return;
                  checkoutSelectPayment(onSelected: () {
                    setState(() => _payWithCard = false);
                  });
                },
              ),
              const Spacer(),
              if (linePrice != null)
                CheckoutPriceSummary(
                  totalLabel: 'Total',
                  total: linePrice,
                  isDark: isDark,
                  textColor: textColor,
                  sub: sub,
                ),
            ],
          ),
        ),
        const SizedBox(height: 32),
        SafeArea(
          top: false,
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _submitting ? null : () => _onPaymentNext(),
              style: hostFlowPrimaryElevatedStyle(),
              child: _submitting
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
    );
  }

  /// Same role as plan ticket `#[checkInCode]` (`INN-` + 10 hex from backend).
  /// When `confirmation_code` is missing, derive a display-only `INN-` line from the
  /// booking id so the pass matches the plan ticket shape (QR still uses booking id).
  String _directTicketCodeLabel() {
    final c = (_confirmationCode ?? '').trim();
    if (c.isNotEmpty) return '#$c';
    final bid = _effectiveBookingId;
    if (bid.isEmpty) return '···';
    final hex = bid.replaceAll(RegExp(r'[^0-9a-fA-F]'), '');
    if (hex.isEmpty) return '···';
    final body = hex.length >= 10
        ? hex.substring(0, 10)
        : hex.padRight(10, '0');
    return '#INN-${body.toUpperCase()}';
  }

  double? _ticketLinePriceEgp(Map<String, dynamic>? selectedOffering) {
    final w = widget.ticketLinePriceEgp;
    if (w != null && w > 0) return w;
    if (selectedOffering != null) {
      final p = selectedOffering['price'];
      if (p is num) return p.toDouble();
      if (p is String) return double.tryParse(p);
    }
    return null;
  }

  bool _ticketUseTotalPaidLabel(Map<String, dynamic>? selectedOffering) {
    if (widget.ticketPaymentRecorded) return true;
    if (!widget.ticketOnly) return true;
    return false;
  }

  Widget _directTicketQrWidget(bool isDark, String payload) {
    if (payload.isEmpty) {
      return Icon(
        Icons.qr_code_2_rounded,
        size: TicketPassStyle.qrSize,
        color: isDark ? Colors.white : Colors.black87,
      );
    }
    final fg = isDark ? Colors.white : const Color(0xFF111111);
    return QrImageView(
      data: payload,
      version: QrVersions.auto,
      size: TicketPassStyle.qrSize,
      backgroundColor: Colors.transparent,
      eyeStyle: QrEyeStyle(
        eyeShape: QrEyeShape.square,
        color: fg,
      ),
      dataModuleStyle: QrDataModuleStyle(
        dataModuleShape: QrDataModuleShape.square,
        color: fg,
      ),
    );
  }

  Widget _buildTicketStep(
    BuildContext context,
    Map<String, dynamic>? selectedOffering, {
    required double topInset,
    bool embeddedInBottomSheet = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tcMain = TicketPassStyle.ink(isDark);
    final tcSub = TicketPassStyle.muted(isDark);
    final ticketPaper = TicketPassStyle.paper(isDark);
    final ticketDivider = TicketPassStyle.divider(isDark);
    final qrData = _ticketQrPayload ?? '';
    final bid = _effectiveBookingId;
    final showHostPanel = _showHostPublicControls(bid);
    final lineEgp = _ticketLinePriceEgp(selectedOffering);

    final ticketCard = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: TicketPassStyle.passShadow(isDark),
      ),
      child: ClipPath(
        clipper: _DirectTicketNotchClipper(
          borderRadius: 22,
          notchRadius: 14,
          notchCenterYFromTop: _directTicketNotchCenterY ??
              (TicketPassStyle.contentPaddingTop + 200),
        ),
        child: Container(
          color: ticketPaper,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              TicketPassStyle.contentPaddingTop,
              20,
              TicketPassStyle.contentPaddingBottom,
            ),
              child: Column(
                key: _directTicketClipColumnKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: TicketPassStyle.brandingLogoHeight,
                                  child: SvgPicture.asset(
                                    TicketPassStyle.brandingLogoAsset,
                                    height: TicketPassStyle.brandingLogoHeight,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.centerLeft,
                                    colorFilter: isDark
                                        ? const ColorFilter.mode(
                                            TicketPassStyle.inkDark,
                                            BlendMode.srcIn,
                                          )
                                        : null,
                                    placeholderBuilder: (_) => Icon(
                                      Icons.local_activity_outlined,
                                      size: TicketPassStyle.brandingLogoHeight,
                                      color: tcMain,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text.rich(
                                      TextSpan(
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: tcMain,
                                          letterSpacing: -0.2,
                                          height: 1.1,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: 'Activity',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: tcMain,
                                            ),
                                          ),
                                          TextSpan(
                                            text: ' ticket',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              color: tcMain,
                                            ),
                                          ),
                                        ],
                                      ),
                                      textAlign: TextAlign.right,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _directTicketCodeLabel(),
                                      textAlign: TextAlign.right,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: 1.2,
                                        color: tcSub.withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Center(
                              child: _directTicketQrWidget(isDark, qrData),
                            ),
                            const SizedBox(height: 24),
                            SizedBox(
                              key: _directTicketDividerKey,
                              child: _DirectBookingDashedLine(
                                color: ticketDivider,
                                dashWidth: 5,
                                height: 1.5,
                              ),
                            ),
                            const SizedBox(height: 24),
                            PlanVendorRow(
                              vendorId: widget.vendorId,
                              isDark: isDark,
                              textColor: tcMain,
                              sub: tcSub,
                              showVendorRating: false,
                              activityScheduleLine: _visitLineForTicket().trim().isEmpty
                                  ? null
                                  : _visitLineForTicket(),
                            ),
                            if (lineEgp != null && lineEgp > 0) ...[
                              Padding(
                                padding: const EdgeInsets.only(top: 24),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _ticketUseTotalPaidLabel(selectedOffering)
                                            ? 'Total paid'
                                            : 'Ticket total',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: tcSub,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      formatPriceEgp(lineEgp),
                                      style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                        color: tcMain,
                                        letterSpacing: -0.2,
                                      ),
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

    final ticketBody = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ticketCard,
            if (showHostPanel) ...[
              const SizedBox(height: 20),
              _buildHostPublicPanel(
                context: context,
                isDark: isDark,
                tcMain: tcMain,
                tcSub: tcSub,
              ),
            ],
            // Closing control only after finishing reserve flow — not on ticket opened from My Bookings.
            if (!widget.ticketOnly)
              Padding(
                padding: EdgeInsets.only(
                  top: 16,
                  bottom: 16 + MediaQuery.of(context).padding.bottom,
                ),
                child: FilledButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    _finish();
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: innGreen,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: const Text(
                    'Done',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (embeddedInBottomSheet) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: ticketBody,
      );
    }

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        16,
        TicketPassStyle.bodyTopPadding(topInset),
        16,
        0,
      ),
      child: ticketBody,
    );
  }

  Widget _buildHostPublicPanel({
    required BuildContext context,
    required bool isDark,
    required Color tcMain,
    required Color tcSub,
  }) {
    final surface = isDark ? const Color(0xFF1E2226) : Colors.white;

    // Same max width as the activity pass above (parent [ConstrainedBox] max 440); no extra horizontal inset.
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_hostPublicLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Center(
                    child: CircularProgressIndicator(color: innGreen),
                  ),
                )
              else ...[
                MergeSemantics(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 58),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Show in public activities',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                                height: 1.25,
                                letterSpacing: -0.2,
                                color: tcMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _isPublicActivity
                                  ? 'Listed in public activities. Turn off to stop new join requests.'
                                  : 'This visit is not listed publicly. Turn on below to let others find it and send join requests.',
                              style: TextStyle(
                                fontSize: 13,
                                color: tcSub,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        child: InnSettingsSwitch(
                          value: _isPublicActivity,
                          onChanged: _hostPublicToggleBusy
                              ? null
                              : (v) => _onHostPublicToggle(v),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Activity post',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: tcMain,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _publicPostTitleController,
                  enabled: !_hostPublicToggleBusy && !_publicPostSaveBusy,
                  maxLines: 2,
                  minLines: 1,
                  style: TextStyle(fontSize: 15, color: tcMain, height: 1.35),
                  decoration: InputDecoration(
                    hintText: _defaultPublicPostTitle(),
                    helperText:
                        'Defaults to the offering name. Edit to write your own post.',
                    helperMaxLines: 2,
                    filled: true,
                    fillColor: isDark
                        ? const Color(0xFF14181C)
                        : const Color(0xFFF3F4F6),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                  ),
                  onEditingComplete: _savePublicPostTitle,
                  onTapOutside: (_) => _savePublicPostTitle(),
                ),
                if (_hostJoinRequests.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: isDark
                        ? const Color(0xFF343434)
                        : const Color(0xFFE5E7EB),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Join requests',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: tcMain,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ..._hostJoinRequests.map((r) {
                    final id = _joinReqStr(r, ['id']);
                    final name = _joinReqStr(r, [
                      'requesterFullName',
                      'requester_full_name',
                    ]);
                    final un = _joinReqStr(r, [
                      'requesterUsername',
                      'requester_username',
                    ]);
                    final photo = _joinReqStr(r, [
                      'requesterProfilePhotoUrl',
                      'requester_profile_photo_url',
                    ]);
                    final reqUid = _joinReqStr(r, ['requesterUid', 'requester_uid']);
                    final st =
                        _joinReqStr(r, ['status']).toLowerCase();
                    final pending = st == 'pending';
                    final approved =
                        st == 'accepted' || st == 'approved';
                    final rejected =
                        st == 'rejected' || st == 'declined';
                    final acting = _hostJoinActing.contains(id);

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: reqUid.isNotEmpty
                              ? () => _openJoinRequesterProfile(reqUid)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                InnProfilePhoto(
                                  profilePhotoUrl:
                                      photo.isNotEmpty ? photo : null,
                                  radius: 24,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.max,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name.isNotEmpty ? name : 'Member',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: tcMain,
                                        ),
                                      ),
                                      if (un.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          un,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: tcSub,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (pending)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: acting
                                            ? const Center(
                                                child: SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: innGreen,
                                                  ),
                                                ),
                                              )
                                            : IconButton(
                                                tooltip: 'Approve',
                                                onPressed: () =>
                                                    _onHostJoinDecision(
                                                  id,
                                                  'accepted',
                                                ),
                                                style: IconButton.styleFrom(
                                                  backgroundColor: innGreen,
                                                  foregroundColor: Colors.white,
                                                  shape: const CircleBorder(),
                                                  padding: EdgeInsets.zero,
                                                  tapTargetSize:
                                                      MaterialTapTargetSize
                                                          .shrinkWrap,
                                                  minimumSize:
                                                      const Size(40, 40),
                                                  maximumSize:
                                                      const Size(40, 40),
                                                ),
                                                icon: const Icon(
                                                  Icons.check_rounded,
                                                  size: 22,
                                                  semanticLabel: 'Approve',
                                                ),
                                              ),
                                      ),
                                      const SizedBox(width: 12),
                                      SizedBox(
                                        width: 40,
                                        height: 40,
                                        child: IconButton(
                                          tooltip: 'Decline',
                                          onPressed: acting
                                              ? null
                                              : () => _onHostJoinDecision(
                                                    id,
                                                    'rejected',
                                                  ),
                                          style: IconButton.styleFrom(
                                            foregroundColor: tcSub,
                                            backgroundColor:
                                                Colors.transparent,
                                            disabledForegroundColor:
                                                tcSub.withValues(alpha: 0.45),
                                            padding: EdgeInsets.zero,
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            minimumSize: const Size(40, 40),
                                            maximumSize: const Size(40, 40),
                                          ),
                                          icon: Icon(
                                            Icons.close_rounded,
                                            size: 22,
                                            color: tcSub,
                                            semanticLabel: 'Decline',
                                          ),
                                        ),
                                      ),
                                    ],
                                  )
                                else if (approved || rejected)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Text(
                                      approved ? 'Approved' : 'Rejected',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: approved ? innGreen : tcSub,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Rounded pass with semicircular side notches at the tear line (same idea as plan ticket).
class _DirectTicketNotchClipper extends CustomClipper<Path> {
  final double borderRadius;
  final double notchRadius;
  final double notchCenterYFromTop;

  const _DirectTicketNotchClipper({
    required this.borderRadius,
    required this.notchRadius,
    required this.notchCenterYFromTop,
  });

  @override
  Path getClip(Size size) {
    final double minY = notchRadius + 1.0;
    final double maxY = size.height - notchRadius - 1.0;
    final double cy = notchCenterYFromTop
        .clamp(minY, maxY < minY ? minY : maxY)
        .toDouble();
    final outer = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          Radius.circular(borderRadius),
        ),
      );
    final left = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(0, cy), radius: notchRadius),
      );
    final right = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(size.width, cy), radius: notchRadius),
      );
    return Path.combine(
      PathOperation.difference,
      Path.combine(PathOperation.difference, outer, left),
      right,
    );
  }

  @override
  bool shouldReclip(covariant _DirectTicketNotchClipper oldClipper) {
    return oldClipper.borderRadius != borderRadius ||
        oldClipper.notchRadius != notchRadius ||
        (oldClipper.notchCenterYFromTop - notchCenterYFromTop).abs() > 0.5;
  }
}

/// Same dashed rule as hosted plan ticket ([_DashedLine] in hosted_plan_detail_screen).
class _DirectBookingDashedLine extends StatelessWidget {
  final double height;
  final Color color;
  final double dashWidth;

  const _DirectBookingDashedLine({
    this.height = 1,
    required this.color,
    this.dashWidth = 4,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final boxWidth = constraints.constrainWidth();
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: height,
              child: DecoratedBox(
                decoration: BoxDecoration(color: color),
              ),
            );
          }),
        );
      },
    );
  }
}
