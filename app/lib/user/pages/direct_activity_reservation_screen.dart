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
import 'package:app/user/pages/paymob_host_checkout_screen.dart';
import 'package:app/user/widgets/plan_vendor_row.dart';
import 'package:app/user/widgets/vendor_slot_calendar.dart';

/// Screen behind the pass — matches [HostedPlanDetailScreen] ticket tab.
const Color _kDirectPassScreenBg = Color(0xFFEDF2F5);
const Color _kDirectPassScreenBgDark = Color(0xFF121518);
const Color _kDirectPassPaper = Color(0xFFFFFFFF);
const Color _kDirectPassPaperDark = Color(0xFF1E2226);
const Color _kDirectPassInk = Color(0xFF141414);
const Color _kDirectPassInkOnDark = Color(0xFFE8EAED);
const Color _kDirectPassMuted = Color(0xFF666666);
const Color _kDirectPassMutedOnDark = Color(0xFF9AA0A6);
const double _kDirectPassQrSize = 176;
const double _kDirectPassLogoH = 34;
const String _kDirectPassLogoAsset = 'assets/logo=black.svg';

/// Multi-step flow: choose time → payment → ticket with QR.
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
  List<Map<String, dynamic>> _hostJoinRequests = [];
  bool _hostPublicToggleBusy = false;
  final Set<String> _hostJoinActing = {};

  static const double _kDirectTicketContentPaddingTop = 24;
  static const double _kDirectTicketContentPaddingBottom = 24;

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
    final yClipper = _kDirectTicketContentPaddingTop + yInColumn;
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
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadHostPublicActivity());
    }
  }

  String get _effectiveBookingId =>
      (_bookingId ?? widget.initialBookingId ?? '').trim();

  Future<void> _loadHostPublicActivity() async {
    final bid = _effectiveBookingId;
    if (bid.isEmpty || !mounted) return;
    setState(() => _hostPublicLoading = true);
    try {
      final res = await _api.getBookingPublicActivity(bid);
      final jr = res['joinRequests'] as List<dynamic>? ?? [];
      final codeFromApi = (res['confirmationCode'] ?? res['confirmation_code'])
              ?.toString()
              .trim() ??
          '';
      if (!mounted) return;
      setState(() {
        _isPublicActivity = res['isPublic'] == true;
        _hostJoinRequests = jr
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(growable: false);
        if (codeFromApi.isNotEmpty) {
          _confirmationCode = codeFromApi;
          _ticketQrPayload = 'INN_DIRECT:$codeFromApi';
        }
        _hostPublicLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _hostPublicLoading = false);
    }
  }

  Future<void> _onHostPublicToggle(bool value) async {
    final bid = _effectiveBookingId;
    if (bid.isEmpty || _hostPublicToggleBusy) return;
    setState(() => _hostPublicToggleBusy = true);
    try {
      await _api.patchBookingPublicActivityVisibility(
        bookingId: bid,
        isPublic: value,
      );
      if (!mounted) return;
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
      final qr =
          code.isNotEmpty ? 'INN_DIRECT:$code' : 'INN_DIRECT_BOOKING:$id';
      setState(() {
        _bookingId = id;
        _confirmationCode = code.isNotEmpty ? code : null;
        _ticketQrPayload = qr;
        _directTicketNotchCenterY = null;
        _step = 2;
      });
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadHostPublicActivity());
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
      final qr =
          code.isNotEmpty ? 'INN_DIRECT:$code' : 'INN_DIRECT_BOOKING:$id';
      setState(() {
        _submitting = false;
        _bookingId = id;
        _confirmationCode = code.isNotEmpty ? code : null;
        _ticketQrPayload = qr;
        _directTicketNotchCenterY = null;
        _step = 2;
      });
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadHostPublicActivity());
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      final msg = e is ApiException ? e.toUserMessage() : e.toString();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    }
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
        return 'Payment';
      default:
        return 'Your ticket';
    }
  }

  String _flowStepSubtitle() {
    switch (_step) {
      case 0:
        return 'Pick a slot for your visit at ${_vendorTitle()}.';
      case 1:
        return 'Confirm how you\'d like to pay for this reservation.';
      default:
        return 'Show this QR or code at the venue if asked.';
    }
  }

  /// Same dash stepper pattern as [HostPlanPrivateFlowScreen] private flow.
  Widget _directReservationDashStepper(bool isDark) {
    const count = 3;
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

    final ticketScreenBg =
        isDark ? _kDirectPassScreenBgDark : _kDirectPassScreenBg;

    if (_step == 2) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _measureDirectTicketNotch());
    }

    return Scaffold(
      backgroundColor:
          _step == 2 ? ticketScreenBg : theme.scaffoldBackgroundColor,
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
            if (_step != 2) ...[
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
            ],
            if (!widget.ticketOnly) ...[
              _directReservationDashStepper(isDark),
              const SizedBox(height: 20),
            ],
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: _step == 2 ? 16 : 24,
                ),
                child: _step == 0
                    ? _buildTimeStep(
                        context, textColor, sub, hours, offerings, selectedOffering)
                    : _step == 1
                        ? _buildPaymentStep(
                            context, textColor, sub, selectedOffering)
                        : _buildTicketStep(
                            context, selectedOffering),
              ),
            ),
          ],
        ),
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
          'Dimmed slots are taken or in the past.',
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

  Widget _paymentMethodCard(
    BuildContext context, {
    required Color textColor,
    required Color sub,
    required bool isDark,
    required bool selected,
    /// When false (e.g. submitting), tappable options do not respond.
    required bool enabled,
    /// When true, option is read-only: dimmed, no tap, never shows selected styling.
    bool dimmed = false,
    required IconData icon,
    required String title,
    required String subtitle,
    String? badge,
    VoidCallback? onTap,
  }) {
    final borderSubtle = sub.withValues(alpha: isDark ? 0.35 : 0.28);
    final idleSurface = Theme.of(context).cardColor;
    final effectiveSelected = selected && !dimmed;
    final canTap = !dimmed && enabled && onTap != null;

    Widget card = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          width: effectiveSelected ? 2 : 1,
          color: effectiveSelected ? innGreen : borderSubtle,
        ),
        color: effectiveSelected
            ? innGreen.withValues(alpha: isDark ? 0.16 : 0.09)
            : idleSurface,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: canTap ? onTap : null,
          splashColor: innGreen.withValues(alpha: 0.12),
          highlightColor: innGreen.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: effectiveSelected
                        ? innGreen.withValues(alpha: 0.22)
                        : sub.withValues(alpha: isDark ? 0.18 : 0.11),
                  ),
                  child: Icon(
                    icon,
                    size: 26,
                    color: effectiveSelected
                        ? innGreen
                        : textColor.withValues(alpha: dimmed ? 0.45 : 0.9),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              title,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                                letterSpacing: -0.2,
                                color: textColor.withValues(alpha: dimmed ? 0.5 : 1.0),
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (badge != null) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: sub.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                badge,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: sub,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w400,
                          color: sub.withValues(alpha: dimmed ? 0.55 : 1.0),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  child: effectiveSelected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          key: ValueKey<String>('on'),
                          color: innGreen,
                          size: 28,
                        )
                      : Icon(
                          Icons.circle_outlined,
                          key: const ValueKey('off'),
                          color: sub.withValues(alpha: dimmed ? 0.22 : 0.45),
                          size: 26,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (dimmed) {
      card = Opacity(
        opacity: 0.52,
        child: card,
      );
    }
    return card;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (selectedOffering != null) ...[
                  Text(
                    _offeringName(selectedOffering),
                    style: TextStyle(
                      fontSize: 16,
                      color: textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (_slotSummary().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      _slotSummary(),
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        color: sub,
                        height: 1.3,
                      ),
                    ),
                  ],
                ] else if (_slotSummary().isNotEmpty)
                  Text(
                    _slotSummary(),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                      color: sub,
                      height: 1.3,
                    ),
                  ),
                const SizedBox(height: 24),
                Text(
                  'Payment method',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 12),
                _paymentMethodCard(
                  context,
                  textColor: textColor,
                  sub: sub,
                  isDark: isDark,
                  selected: !_payWithCard,
                  enabled: !_submitting,
                  icon: Icons.payments_rounded,
                  title: 'Cash at venue',
                  subtitle: 'Pay when you arrive — no card needed.',
                  onTap: () {
                    if (_submitting) return;
                    HapticFeedback.lightImpact();
                    setState(() => _payWithCard = false);
                  },
                ),
                const SizedBox(height: 12),
                _paymentMethodCard(
                  context,
                  textColor: textColor,
                  sub: sub,
                  isDark: isDark,
                  selected: _payWithCard,
                  enabled: !_submitting && cardOk,
                  dimmed: !cardOk,
                  icon: Icons.credit_card_rounded,
                  title: 'Debit or credit card',
                  subtitle: cardOk
                      ? 'Pay in the app with Paymob before your visit.'
                      : 'Not available — this activity has no listed price.',
                  onTap: !cardOk
                      ? null
                      : () {
                          if (_submitting) return;
                          HapticFeedback.lightImpact();
                          setState(() => _payWithCard = true);
                        },
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _submitting
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            setState(() => _step = 0);
                          },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      foregroundColor: textColor,
                      side: BorderSide(color: sub.withValues(alpha: 0.5)),
                    ),
                    child: const Text(
                      'Back',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed:
                        _submitting ? null : () => _onPaymentNext(),
                    style: FilledButton.styleFrom(
                      backgroundColor: innGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _submitting
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Next',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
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
        size: _kDirectPassQrSize,
        color: isDark ? Colors.white : Colors.black87,
      );
    }
    final fg = isDark ? Colors.white : const Color(0xFF111111);
    return QrImageView(
      data: payload,
      version: QrVersions.auto,
      size: _kDirectPassQrSize,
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
    Map<String, dynamic>? selectedOffering,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tcMain = isDark ? _kDirectPassInkOnDark : _kDirectPassInk;
    final tcSub = isDark ? _kDirectPassMutedOnDark : _kDirectPassMuted;
    final ticketPaper = isDark ? _kDirectPassPaperDark : _kDirectPassPaper;
    final qrData = _ticketQrPayload ?? '';
    final bid = _effectiveBookingId;
    final showHostPanel = bid.isNotEmpty;
    final lineEgp = _ticketLinePriceEgp(selectedOffering);

    final ticketCard = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: ClipPath(
          clipper: _DirectTicketNotchClipper(
            borderRadius: 22,
            notchRadius: 14,
            notchCenterYFromTop: _directTicketNotchCenterY ??
                (_kDirectTicketContentPaddingTop + 200),
          ),
          child: Container(
            color: ticketPaper,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                20,
                _kDirectTicketContentPaddingTop,
                20,
                _kDirectTicketContentPaddingBottom,
              ),
              child: Column(
                key: _directTicketClipColumnKey,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SizedBox(
                                  height: _kDirectPassLogoH,
                                  child: SvgPicture.asset(
                                    _kDirectPassLogoAsset,
                                    height: _kDirectPassLogoH,
                                    fit: BoxFit.contain,
                                    alignment: Alignment.centerLeft,
                                    colorFilter: isDark
                                        ? const ColorFilter.mode(
                                            _kDirectPassInkOnDark,
                                            BlendMode.srcIn,
                                          )
                                        : null,
                                    placeholderBuilder: (_) => Icon(
                                      Icons.local_activity_outlined,
                                      size: _kDirectPassLogoH,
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
                                color: tcSub.withValues(alpha: 0.45),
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
        ),
    );

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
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
      ),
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
                                  ? 'Let others join your activity.'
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
