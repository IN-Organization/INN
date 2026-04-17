import 'dart:async';

import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/plan_models.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'dart:convert';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/widgets/inn_skeleton.dart';
import 'package:app/mixins/route_visible_poll_mixin.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Activities with vendor check-in complete are shown last; order otherwise preserved.
List<PlanActivity> _hostedDetailActivitiesDisplayOrder(
    List<PlanActivity> activities) {
  bool vendorCompleted(PlanActivity a) {
    if (a.vendorId == null || a.vendorId!.isEmpty) return false;
    if (!a.needsReservation) return false;
    final t = a.reservationBookingCheckedInAt?.trim() ?? '';
    return t.isNotEmpty;
  }

  final entries = activities.asMap().entries.toList();
  entries.sort((a, b) {
    final ca = vendorCompleted(a.value);
    final cb = vendorCompleted(b.value);
    if (ca != cb) {
      return ca ? 1 : -1;
    }
    return a.key.compareTo(b.key);
  });
  return entries.map((e) => e.value).toList();
}

/// Invites / join-requests polling while this route is visible (plan itself: initial load,
/// pull-to-refresh, and app-resume only — no periodic GET to avoid DB + jank).
const Duration _kHostedDetailParticipantsPoll = Duration(minutes: 2);
/// After plan JSON loads, wait this long before first invites/join GET so the UI
/// can paint and we avoid stacking decode + HTTP on the same janky frame.
const Duration _kHostedDetailParticipantsFirstPollDelay =
    Duration(milliseconds: 450);

/// Space below status bar + title bar before scroll content.
double _hostedPlanBodyTopPadding(double topInset) =>
    topInset + kToolbarHeight + 8;

/// Hosted plan “ticket” screen — neutral grey behind the white pass.
const Color _kHostedTicketScreenBg = Color(0xFFEDF2F5);
const Color _kHostedTicketScreenBgDark = Color(0xFF121518);
const Color _kHostedTicketDividerColor = Color(0xFFE6E6E6);
const Color _kHostedTicketDividerColorDark = Color(0xFF343A40);

Color _hostedPlanStatusColor(String status) {
  switch (status.toLowerCase()) {
    case 'published':
      return innGreen;
    case 'cancelled':
      return Colors.red.shade600;
    case 'completed':
      return _kHostedPlanCompletedGreen;
    default:
      return Colors.grey.shade600;
  }
}

String _hostedPlanStatusLabel(String status) {
  switch (status.toLowerCase()) {
    case 'published':
      return 'Active';
    case 'cancelled':
      return 'Cancelled';
    case 'completed':
      return 'Completed';
    default:
      return status.isEmpty ? 'Draft' : status;
  }
}

/// Status next to “Activities”: compact glyph + label (no strip background).
Widget _hostedPlanActivitiesStatusBadge(HostedPlan plan) {
  final s = plan.status.toLowerCase();
  final color = _hostedPlanStatusColor(plan.status);
  final label = _hostedPlanStatusLabel(plan.status);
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

const Color _kHostedTicketPaper = Color(0xFFFFFFFF);
const Color _kHostedTicketPaperDark = Color(0xFF1E2226);
const Color _kHostedTicketInk = Color(0xFF141414);
/// Primary ticket text on [dark] pass background.
const Color _kHostedTicketInkOnDark = Color(0xFFE8EAED);
const Color _kHostedTicketMuted = Color(0xFF666666);
const Color _kHostedTicketMutedOnDark = Color(0xFF9AA0A6);
/// Completed plan status (badge + label).
const Color _kHostedPlanCompletedGreen = Color(0xFF01A669);
/// Top padding on the white ticket (stub above notch; must match [_buildPlanBody]).
const double _kHostedTicketContentPaddingTop = 24;
/// Bottom padding on the white ticket (must match [_buildPlanBody]).
const double _kHostedTicketContentPaddingBottom = 24;
/// QR placeholder size in the ticket stub.
const double _kHostedTicketQrSize = 176;
/// Branding strip: logo height in logical pixels.
const double _kHostedTicketBrandingLogoHeight = 34;
/// Black IN logo (filename uses `=` per asset on disk).
const String _kHostedTicketBrandingLogoAsset = 'assets/logo=black.svg';

/// Grayscale matrix (luminance) for completed vendor row image.
const List<double> _kVendorCompletedGreyscaleMatrix = <double>[
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0.2126, 0.7152, 0.0722, 0, 0,
  0, 0, 0, 1, 0,
];

class HostedPlanDetailScreen extends StatefulWidget {
  final AppUser user;
  final String hostedPlanId;

  const HostedPlanDetailScreen({
    super.key,
    required this.user,
    required this.hostedPlanId,
  });

  @override
  State<HostedPlanDetailScreen> createState() => _HostedPlanDetailScreenState();
}

class _HostedPlanDetailScreenState extends State<HostedPlanDetailScreen>
    with RouteAware, RouteVisiblePollMixin<HostedPlanDetailScreen>, WidgetsBindingObserver {
  final PlanService _planService = PlanService();
  HostedPlan? _plan;
  Object? _loadError;
  bool _loading = true;
  bool _planLoadInFlight = false;
  /// Set after every successful plan GET; avoids duplicate silent refresh on
  /// [AppLifecycleState.resumed] (e.g. hot reload / quick task switcher).
  DateTime? _lastPlanFetchedAt;
  /// True after [PlanService.beginHostedPlanDetailOverlay] ran (post-frame).
  bool _myPlansOverlayRegistered = false;

  final GlobalKey _ticketClipColumnKey = GlobalKey();
  final GlobalKey _ticketDividerKey = GlobalKey();
  double? _ticketNotchCenterY;

  void _measureTicketNotch() {
    if (!mounted) return;
    final col = _ticketClipColumnKey.currentContext?.findRenderObject() as RenderBox?;
    final div = _ticketDividerKey.currentContext?.findRenderObject() as RenderBox?;
    if (col == null || div == null) return;
    final yInColumn = div
            .localToGlobal(Offset(0, div.size.height / 2))
            .dy -
        col.localToGlobal(Offset.zero).dy;
    // [_TicketNotchClipper] uses coordinates of the full ticket [Container], not the
    // inner [Column]; add the ticket's top padding so notches sit on the dashed line.
    final yClipper = _kHostedTicketContentPaddingTop + yInColumn;
    // Avoid tiny layout oscillations re-triggering setState every frame.
    if (_ticketNotchCenterY == null || (yClipper - _ticketNotchCenterY!).abs() > 4) {
      setState(() => _ticketNotchCenterY = yClipper);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Defer so we don't cancel/restart the My Plans poller during the same frame as
    // [Navigator.push] (avoids races / instability when opening from My Plans).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      PlanService.beginHostedPlanDetailOverlay();
      _myPlansOverlayRegistered = true;
    });
    _loadPlan();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state != AppLifecycleState.resumed) return;
    if (!routePollVisible || !mounted) return;
    final now = DateTime.now();
    if (_lastPlanFetchedAt != null &&
        now.difference(_lastPlanFetchedAt!) < const Duration(seconds: 12)) {
      return;
    }
    _loadPlan(silent: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    subscribeRoutePollOnce();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_myPlansOverlayRegistered) {
      PlanService.endHostedPlanDetailOverlay();
    }
    disposeRoutePollSubscription();
    super.dispose();
  }

  Future<void> _loadPlan({bool silent = false}) async {
    if (_planLoadInFlight) return;
    _planLoadInFlight = true;
    if (!silent && mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final p = await _planService.getHostedPlan(widget.hostedPlanId);
      if (!mounted) return;
      final shouldRemeasureTicket = !silent && p != null;
      setState(() {
        if (p != null || !silent) {
          _plan = p;
          _loadError = p == null ? 'missing' : null;
          // Silent polls: keep notch Y stable (no layout reset / rebuild storm).
          if (!silent) _ticketNotchCenterY = null;
        }
        _loading = false;
      });
      _lastPlanFetchedAt = DateTime.now();
      if (shouldRemeasureTicket && mounted) {
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _measureTicketNotch());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (!silent) _loadError = e;
        _loading = false;
      });
    } finally {
      _planLoadInFlight = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    final topInset = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor:
          isDark ? _kHostedTicketScreenBgDark : _kHostedTicketScreenBg,
      body: Stack(
        clipBehavior: Clip.none,
        children: [
          RefreshIndicator(
            onRefresh: () => _loadPlan(silent: true),
            child: () {
              final plan = _plan;
              if (_loading && plan == null) {
                return InnPlanDetailBodySkeleton(
                  contentPadding: EdgeInsets.fromLTRB(
                      24, _hostedPlanBodyTopPadding(topInset), 24, 0),
                  leadingScrollGap: 0,
                );
              }
              if (plan != null) {
                return _buildPlanBody(
                  context,
                  plan,
                  isDark,
                  textColor,
                  sub,
                );
              }
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                    24, _hostedPlanBodyTopPadding(topInset), 24, 24),
                children: [
                  SizedBox(
                    height: MediaQuery.of(context).size.height * 0.3,
                    child: Center(
                      child: Text(
                        'Couldn\'t load this plan.',
                        style: TextStyle(color: Colors.grey.shade400),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
              );
            }(),
          ),
          Positioned(
            top: topInset,
            left: 0,
            child: IconButton(
              icon: Icon(
                Icons.chevron_left_rounded,
                color: isDark ? _kHostedTicketInkOnDark : _kHostedTicketInk,
                size: 40,
              ),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlanBody(
    BuildContext context,
    HostedPlan plan,
    bool isDark,
    Color textColor,
    Color sub,
  ) {
    final template = plan.template;
    final displayActivities =
        _hostedDetailActivitiesDisplayOrder(template.activities);

    final topInset = MediaQuery.of(context).padding.top;
    final tcMain =
        isDark ? _kHostedTicketInkOnDark : _kHostedTicketInk;
    final tcSub =
        isDark ? _kHostedTicketMutedOnDark : _kHostedTicketMuted;
    final ticketPaper = isDark ? _kHostedTicketPaperDark : _kHostedTicketPaper;
    final ticketDivider =
        isDark ? _kHostedTicketDividerColorDark : _kHostedTicketDividerColor;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
          16, _hostedPlanBodyTopPadding(topInset), 16, 0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: isDark
                      ? Colors.black.withOpacity(0.45)
                      : Colors.black.withOpacity(0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipPath(
              clipper: _TicketNotchClipper(
                borderRadius: 22,
                notchRadius: 14,
                notchCenterYFromTop: _ticketNotchCenterY ??
                    (_kHostedTicketContentPaddingTop + 300),
              ),
              child: Container(
                color: ticketPaper,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    20,
                    _kHostedTicketContentPaddingTop,
                    20,
                    _kHostedTicketContentPaddingBottom,
                  ),
                  child: Column(
                    key: _ticketClipColumnKey,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            height: _kHostedTicketBrandingLogoHeight,
                            child: SvgPicture.asset(
                              _kHostedTicketBrandingLogoAsset,
                              height: _kHostedTicketBrandingLogoHeight,
                              fit: BoxFit.contain,
                              alignment: Alignment.centerLeft,
                              colorFilter: isDark
                                  ? const ColorFilter.mode(
                                      _kHostedTicketInkOnDark,
                                      BlendMode.srcIn,
                                    )
                                  : null,
                              placeholderBuilder: (_) => Icon(
                                Icons.local_activity_outlined,
                                size: _kHostedTicketBrandingLogoHeight,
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
                                      text: 'Plan',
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
                                _hostedTicketCodeLabel(plan),
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  letterSpacing: 1.2,
                                  color: tcSub.withOpacity(0.85),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Center(
                        child: _hostedTicketQrWidget(plan, isDark),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        key: _ticketDividerKey,
                        child: _DashedLine(
                          color: tcSub.withOpacity(0.45),
                          dashWidth: 5,
                          height: 1.5,
                        ),
                      ),
                      if (template.tags.isNotEmpty) ...[
                        const SizedBox(height: 18),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: template.tags
                              .take(4)
                              .map((t) => Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 5),
                                    decoration: BoxDecoration(
                                      color: innGreen.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      t,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: innGreen,
                                      ),
                                    ),
                                  ))
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 32),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Text(
                              'Activities',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: tcMain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          _hostedPlanActivitiesStatusBadge(plan),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (template.activities.isEmpty)
                        _NoActivitiesEmptyState(
                          isDark: isDark,
                          textColor: tcMain,
                          sub: tcSub,
                        )
                      else
                        ...displayActivities.map((activity) {
                          final timeLabel = _formatActivityTime(
                            activity.scheduledStart,
                            activity.scheduledEnd,
                            activity.time,
                            activity.endTime,
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                    0, 10, 0, 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Date/time moves into [_ChosenVendorRow] when a vendor is chosen.
                                    if (activity.vendorId == null ||
                                        activity.vendorId!.isEmpty) ...[
                                      if (timeLabel.isNotEmpty &&
                                          timeLabel != '—')
                                        Text(
                                          timeLabel,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: tcSub,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      if (activity.description != null &&
                                          activity.description!.trim().isNotEmpty &&
                                          activity.description!.trim().toLowerCase() !=
                                              activity.name.trim().toLowerCase()) ...[
                                        if (timeLabel.isNotEmpty &&
                                            timeLabel != '—')
                                          const SizedBox(height: 4),
                                        Text(
                                          activity.description!,
                                          style: TextStyle(
                                              fontSize: 13, color: tcSub),
                                        ),
                                      ],
                                    ] else if (activity.description != null &&
                                        activity.description!.trim().isNotEmpty &&
                                        activity.description!.trim().toLowerCase() !=
                                            activity.name.trim().toLowerCase())
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            activity.description!,
                                            style: TextStyle(
                                                fontSize: 13, color: tcSub),
                                          ),
                                          const SizedBox(height: 8),
                                        ],
                                      ),
                                    if (activity.vendorId != null &&
                                        activity.vendorId!.isNotEmpty) ...[
                                      _ChosenVendorRow(
                                        vendorId: activity.vendorId!,
                                        vendorCheckInComplete: activity
                                                    .needsReservation &&
                                                (activity.reservationBookingCheckedInAt !=
                                                        null &&
                                                    activity
                                                        .reservationBookingCheckedInAt!
                                                        .trim()
                                                        .isNotEmpty),
                                        isDark: isDark,
                                        textColor: tcMain,
                                        sub: tcSub,
                                        activityScheduleLine:
                                            _formatActivityTime(
                                          activity.scheduledStart,
                                          activity.scheduledEnd,
                                          activity.time,
                                          activity.endTime,
                                        ),
                                      ),
                                    ] else ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                            top: 14, bottom: 4),
                                        child: Row(
                                          children: [
                                            Icon(Icons.store_outlined,
                                                size: 14, color: tcSub),
                                            const SizedBox(width: 6),
                                            Text(
                                              'No vendor selected',
                                              style: TextStyle(
                                                  fontSize: 12, color: tcSub),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Divider(
                                height: 40,
                                thickness: 0.5,
                                color: ticketDivider,
                              ),
                            ],
                          );
                        }),
                      const SizedBox(height: 20),
                      if (template.activities.isEmpty) ...[
                        Divider(
                          height: 1,
                          thickness: 0.5,
                          color: ticketDivider,
                        ),
                        const SizedBox(height: 20),
                      ],
                      Text(
                        plan.isPublic ? 'Who\'s joining' : 'Who\'s in',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: tcMain,
                        ),
                      ),
                      const SizedBox(height: 12),
                      plan.isPublic
                          ? _PublicParticipantsList(
                              hostedPlanId: widget.hostedPlanId,
                              hostUid: plan.hostUid,
                              currentUserUid: widget.user.uid,
                              isDark: isDark,
                              textColor: tcMain,
                              sub: tcSub,
                            )
                          : _PrivateParticipantsList(
                              hostedPlanId: widget.hostedPlanId,
                              hostUid: plan.hostUid,
                              currentUser: widget.user,
                              isDark: isDark,
                              textColor: tcMain,
                              sub: tcSub,
                            ),
                      SizedBox(
                          height: MediaQuery.of(context).padding.bottom + 32),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _hostedTicketCodeLabel(HostedPlan plan) {
    final c = plan.checkInCode?.trim();
    if (c == null || c.isEmpty) return '···';
    return '#$c';
  }

  String? _hostedTicketQrPayload(HostedPlan plan) {
    final c = plan.checkInCode?.trim();
    if (c == null || c.isEmpty) return null;
    return 'inn:checkin:$c';
  }

  Widget _hostedTicketQrWidget(HostedPlan plan, bool isDark) {
    final payload = _hostedTicketQrPayload(plan);
    if (payload == null) {
      return Icon(
        Icons.qr_code_2_rounded,
        size: _kHostedTicketQrSize,
        color: isDark ? Colors.white : Colors.black87,
      );
    }
    final fg = isDark ? Colors.white : const Color(0xFF111111);
    return QrImageView(
      data: payload,
      version: QrVersions.auto,
      size: _kHostedTicketQrSize,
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

  String _formatActivityTime(String? scheduledStart,
      String? scheduledEnd, String fallbackTime, String fallbackEndTime) {
    if (scheduledStart != null && scheduledStart.isNotEmpty) {
      final start = DateTime.tryParse(scheduledStart)?.toLocal();
      if (start != null) {
        final datePart =
            '${start.day} ${_month(start.month)} ${start.year}';
        // Prefer wall times from plan template (what host saw in Pick vendor) so QR
        // matches the slot chips; date still comes from the stored instant.
        if (fallbackTime.isNotEmpty) {
          if (fallbackEndTime.isNotEmpty) {
            return '$datePart, $fallbackTime – $fallbackEndTime';
          }
          return '$datePart, $fallbackTime';
        }
        final clock =
            '${start.hour.toString().padLeft(2, '0')}:${start.minute.toString().padLeft(2, '0')}';
        if (scheduledEnd != null && scheduledEnd.isNotEmpty) {
          final end = DateTime.tryParse(scheduledEnd)?.toLocal();
          if (end != null) {
            return '$datePart, $clock – ${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
          }
        }
        return '$datePart, $clock';
      }
    }
    if (fallbackTime.isNotEmpty) {
      return fallbackEndTime.isNotEmpty
          ? '$fallbackTime – $fallbackEndTime'
          : fallbackTime;
    }
    return '—';
  }

  static String _month(int m) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    return months[m - 1];
  }

}

class _NoActivitiesEmptyState extends StatelessWidget {
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _NoActivitiesEmptyState({
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: innGreen.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.event_note_outlined,
                size: 22,
                color: innGreen.withOpacity(0.7),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No activities yet',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'There are no activities for this plan right now.',
              style: TextStyle(
                fontSize: 14,
                color: sub,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PublicParticipantsList extends StatefulWidget {
  final String hostedPlanId;
  final String hostUid;
  final String currentUserUid;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _PublicParticipantsList({
    required this.hostedPlanId,
    required this.hostUid,
    required this.currentUserUid,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  State<_PublicParticipantsList> createState() =>
      _PublicParticipantsListState();
}

class _PublicParticipantsListState extends State<_PublicParticipantsList>
    with RouteAware, RouteVisiblePollMixin<_PublicParticipantsList> {
  late final PlanService _planService = PlanService();
  late final FriendService _friendService = FriendService();
  late final Stream<List<PlanJoinRequest>> _joinStream;

  @override
  void initState() {
    super.initState();
    _joinStream = _planService.streamJoinRequestsForPlan(
      widget.hostedPlanId,
      shouldPoll: () => routePollVisible && mounted,
      pollInterval: _kHostedDetailParticipantsPoll,
      firstPollDelay: _kHostedDetailParticipantsFirstPollDelay,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    subscribeRoutePollOnce();
  }

  @override
  void dispose() {
    disposeRoutePollSubscription();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PlanJoinRequest>>(
      stream: _joinStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Could not load join requests.',
              style: TextStyle(fontSize: 13, color: widget.sub),
            ),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: innGreen,
                ),
              ),
            ),
          );
        }
        final requests = snap.data!;
        final pending = requests.where((r) => r.status == 'pending').toList();
        final approved = requests.where((r) => r.status == 'approved').toList();
        final sub = widget.sub;
        final isDark = widget.isDark;
        final textColor = widget.textColor;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (pending.isNotEmpty) ...[
              Text(
                'Pending requests',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: sub,
                ),
              ),
              const SizedBox(height: 6),
              ...pending.map((r) => _JoinRequestTile(
                    request: r,
                    planService: _planService,
                    friendService: _friendService,
                    currentUserUid: widget.currentUserUid,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                  )),
              const SizedBox(height: 16),
            ],
            if (approved.isNotEmpty) ...[
              Text(
                'Who\'s in',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: sub,
                ),
              ),
              const SizedBox(height: 6),
              ...approved.map((r) => _UserTile(
                    uid: r.requesterUid,
                    friendService: _friendService,
                    currentUserUid: widget.currentUserUid,
                    label: 'In',
                    labelColor: innGreen,
                    isDark: isDark,
                    textColor: textColor,
                    sub: sub,
                  )),
            ],
            if (approved.isEmpty && pending.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'No join requests yet.',
                  style: TextStyle(fontSize: 13, color: sub),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _JoinRequestTile extends StatelessWidget {
  final PlanJoinRequest request;
  final PlanService planService;
  final FriendService friendService;
  final String currentUserUid;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _JoinRequestTile({
    required this.request,
    required this.planService,
    required this.friendService,
    required this.currentUserUid,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: friendService.getUserByUidMemo(request.requesterUid),
      builder: (context, userSnap) {
        final u = userSnap.data;
        final name = u != null && u.name.isNotEmpty ? u.name : (u?.username ?? 'Unknown');
        final isYou = request.requesterUid == currentUserUid;
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              _hostedPlanParticipantAvatar(
                profilePhotoUrl: u?.profilePhotoUrl,
                radius: 18,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: name,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                        ),
                      ),
                      if (isYou)
                        TextSpan(
                          text: ' (you)',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: sub,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton(
                onPressed: () async {
                  await planService.approveJoinRequest(request.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Request approved'),
                        behavior: SnackBarBehavior.floating,
                        backgroundColor: innGreen,
                      ),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: innGreen,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Approve'),
              ),
              TextButton(
                onPressed: () async {
                  await planService.rejectJoinRequest(request.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Request rejected'),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                  }
                },
                style: TextButton.styleFrom(
                  foregroundColor: sub,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                child: const Text('Reject'),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PrivateParticipantsList extends StatefulWidget {
  final String hostedPlanId;
  final String hostUid;
  final AppUser currentUser;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _PrivateParticipantsList({
    required this.hostedPlanId,
    required this.hostUid,
    required this.currentUser,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  State<_PrivateParticipantsList> createState() =>
      _PrivateParticipantsListState();
}

class _PrivateParticipantsListState extends State<_PrivateParticipantsList>
    with RouteAware, RouteVisiblePollMixin<_PrivateParticipantsList> {
  late final PlanService _planService = PlanService();
  late final FriendService _friendService = FriendService();
  late final Stream<List<PlanInvite>> _inviteStream;

  @override
  void initState() {
    super.initState();
    _inviteStream = _planService.streamInvitesForPlan(
      widget.hostedPlanId,
      shouldPoll: () => routePollVisible && mounted,
      pollInterval: _kHostedDetailParticipantsPoll,
      firstPollDelay: _kHostedDetailParticipantsFirstPollDelay,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    subscribeRoutePollOnce();
  }

  @override
  void dispose() {
    disposeRoutePollSubscription();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<PlanInvite>>(
      stream: _inviteStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              'Could not load invites.',
              style: TextStyle(fontSize: 13, color: widget.sub),
            ),
          );
        }
        if (!snap.hasData) {
          return const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Center(
              child: SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: innGreen,
                ),
              ),
            ),
          );
        }
        final invites = snap.data!;
        final isDark = widget.isDark;
        final textColor = widget.textColor;
        final sub = widget.sub;
        return Column(
          children: [
            _UserTile(
              uid: widget.hostUid,
              friendService: _friendService,
              currentUserUid: widget.currentUser.uid,
              label: '',
              labelColor: innGreen,
              isDark: isDark,
              textColor: textColor,
              sub: sub,
            ),
            ...invites.map((inv) {
              String label;
              Color labelColor;
              if (inv.status == 'accepted') {
                label = 'In';
                labelColor = innGreen;
              } else if (inv.status == 'declined') {
                label = 'Out';
                labelColor =
                    isDark ? Colors.grey.shade500 : Colors.grey.shade600;
              } else {
                label = 'Pending';
                labelColor =
                    isDark ? Colors.grey.shade500 : Colors.grey.shade600;
              }
              return _UserTile(
                uid: inv.inviteeUid,
                friendService: _friendService,
                currentUserUid: widget.currentUser.uid,
                label: label,
                labelColor: labelColor,
                isDark: isDark,
                textColor: textColor,
                sub: sub,
              );
            }),
          ],
        );
      },
    );
  }
}

/// Profile photo when available; otherwise `assets/no profile.jpg`.
Widget _hostedPlanParticipantAvatar({
  required String? profilePhotoUrl,
  double radius = 22,
}) {
  final dim = radius * 2;
  final url = profilePhotoUrl?.trim() ?? '';

  Widget placeholder() {
    return Image.asset(
      'assets/no profile.jpg',
      fit: BoxFit.cover,
    );
  }

  Widget clipped(Widget child) {
    return ClipOval(
      child: SizedBox(width: dim, height: dim, child: child),
    );
  }

  if (url.isEmpty) {
    return clipped(placeholder());
  }
  if (url.startsWith('data:image')) {
    try {
      final base64Data = url.contains(',') ? url.split(',').last : url;
      final bytes = base64Decode(base64Data);
      return clipped(
        Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder(),
        ),
      );
    } catch (_) {
      return clipped(placeholder());
    }
  }
  if (url.startsWith('http')) {
    return clipped(
      Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder(),
      ),
    );
  }
  return clipped(placeholder());
}

class _UserTile extends StatelessWidget {
  final String uid;
  final FriendService friendService;
  final String currentUserUid;
  final String label;
  final Color labelColor;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _UserTile({
    required this.uid,
    required this.friendService,
    required this.currentUserUid,
    required this.label,
    required this.labelColor,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: friendService.getUserByUidMemo(uid),
      builder: (context, snap) {
        final u = snap.data;
        final name = u != null && u.name.isNotEmpty ? u.name : (u?.username ?? 'Unknown');
        final username = u?.username ?? '';
        final isYou = uid == currentUserUid;

        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              _hostedPlanParticipantAvatar(
                profilePhotoUrl: u?.profilePhotoUrl,
                radius: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                          if (isYou)
                            TextSpan(
                              text: ' (you)',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: sub,
                              ),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (username.isNotEmpty && username != name)
                      Text(
                        '@$username',
                        style: TextStyle(fontSize: 13, color: sub),
                      ),
                  ],
                ),
              ),
              if (label.isNotEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: labelColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: labelColor,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ── Chosen Vendor Row ───────────────────────────────────────────────────

class _ChosenVendorRow extends StatelessWidget {
  final String vendorId;
  final bool vendorCheckInComplete;
  final bool isDark;
  final Color textColor;
  final Color sub;
  /// When set (non-empty, not "—"), shown under location next to the logo.
  final String? activityScheduleLine;

  const _ChosenVendorRow({
    required this.vendorId,
    this.vendorCheckInComplete = false,
    required this.isDark,
    required this.textColor,
    required this.sub,
    this.activityScheduleLine,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>?>(
      future: InnApiService().getVendorByIdMemo(vendorId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
                ),
                const SizedBox(width: 8),
                Text('Loading vendor...', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }

        if (snap.hasError || !snap.hasData || snap.data == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 14, color: Colors.orange.shade400),
                const SizedBox(width: 6),
                Text('Vendor info unavailable', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }

        final rawVendor = snap.data;
        if (rawVendor is! Map) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 14, color: Colors.orange.shade400),
                const SizedBox(width: 6),
                Text('Vendor info unavailable', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }
        final vendor = Map<String, dynamic>.from(rawVendor as Map);
        final name = (vendor['businessName'] ?? vendor['business_name'] ?? vendor['name'] ?? 'Vendor').toString();
        final imageUrl = (vendor['profilePhotoUrl'] ?? vendor['profile_photo_url'] ?? vendor['coverPhotoUrl'] ?? vendor['cover_photo_url'] ?? '').toString();
        final location = (vendor['location'] ?? '').toString();
        final locationLink = (vendor['locationLink'] ?? vendor['location_link'] ?? '').toString().trim();
        final schedule = activityScheduleLine?.trim() ?? '';
        final showSchedule = schedule.isNotEmpty && schedule != '—';

        return Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 52,
                height: 52,
                child: _vendorImage(
                  imageUrl,
                  isDark,
                  desaturated: vendorCheckInComplete,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color:
                          vendorCheckInComplete ? sub : textColor,
                      decoration: vendorCheckInComplete
                          ? TextDecoration.lineThrough
                          : null,
                      decorationColor: sub,
                      decorationThickness: 1.5,
                    ),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.place_rounded,
                            size: 12,
                            color: vendorCheckInComplete
                                ? sub.withOpacity(0.65)
                                : sub,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              fontSize: 12,
                              color: vendorCheckInComplete
                                  ? sub.withOpacity(0.65)
                                  : sub,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (showSchedule) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.schedule_rounded,
                            size: 12,
                            color: vendorCheckInComplete
                                ? sub.withOpacity(0.65)
                                : sub,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            schedule,
                            style: TextStyle(
                              fontSize: 12,
                              color: vendorCheckInComplete
                                  ? sub.withOpacity(0.65)
                                  : sub,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 16),
            Opacity(
              opacity: vendorCheckInComplete ? 0.45 : 1,
              child: GestureDetector(
                onTap: () async {
                  await _ChosenVendorRow.openDirections(
                    locationLabel: location,
                    locationLink: locationLink,
                  );
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withOpacity(0.1)
                        : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(
                    Icons.directions_rounded,
                    color: isDark ? Colors.white : Colors.black87,
                    size: 22,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Prefer admin/vendor-configured [locationLink] (Maps URL); else search by area label.
  static Future<void> openDirections({
    required String locationLabel,
    required String locationLink,
  }) async {
    if (locationLink.isNotEmpty) {
      var uri = Uri.tryParse(locationLink);
      if (uri != null && !uri.hasScheme && locationLink.contains('.')) {
        uri = Uri.parse(
          locationLink.startsWith('//')
              ? 'https:$locationLink'
              : 'https://$locationLink',
        );
      }
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }
    if (locationLabel.isNotEmpty) {
      final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(locationLabel)}',
      );
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    }
  }

  static Widget _vendorImage(
    String url,
    bool isDark, {
    bool desaturated = false,
  }) {
    final placeholder = Container(
      color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
      child: Icon(Icons.store_outlined, size: 16, color: Colors.grey.shade400),
    );
    Widget child;
    if (url.isEmpty) {
      child = placeholder;
    } else if (url.startsWith('data:image')) {
      try {
        final b64 = url.contains(',') ? url.split(',').last : url;
        child = Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
        );
      } catch (_) {
        child = placeholder;
      }
    } else {
      child = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    if (desaturated) {
      child = ColorFiltered(
        colorFilter: const ColorFilter.matrix(_kVendorCompletedGreyscaleMatrix),
        child: Opacity(opacity: 0.55, child: child),
      );
    }
    return child;
  }
}

/// Rounded card with semicircular side notches at the tear line (divider).
class _TicketNotchClipper extends CustomClipper<Path> {
  final double borderRadius;
  final double notchRadius;
  final double notchCenterYFromTop;

  const _TicketNotchClipper({
    required this.borderRadius,
    required this.notchRadius,
    required this.notchCenterYFromTop,
  });

  @override
  Path getClip(Size size) {
    final double minY = notchRadius + 1.0;
    final double maxY = size.height - notchRadius - 1.0;
    final double cy = notchCenterYFromTop.clamp(minY, maxY < minY ? minY : maxY).toDouble();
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
  bool shouldReclip(covariant _TicketNotchClipper oldClipper) {
    return oldClipper.borderRadius != borderRadius ||
        oldClipper.notchRadius != notchRadius ||
        (oldClipper.notchCenterYFromTop - notchCenterYFromTop).abs() > 0.5;
  }
}

class _DashedLine extends StatelessWidget {
  final double height;
  final Color color;
  final double dashWidth;

  const _DashedLine({
    this.height = 1,
    this.color = Colors.black,
    this.dashWidth = 4.0,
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
