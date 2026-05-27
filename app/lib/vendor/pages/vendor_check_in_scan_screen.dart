import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:app/debug/agent_debug_log.dart';

/// Normalizes QR text or manual entry to `plans.check_in_code` (e.g. `INN-A1B2C3D4E5`).
String? normalizeCheckInScanInput(String? raw) {
  if (raw == null) return null;
  var s = raw.trim();
  if (s.isEmpty) return null;
  final lower = s.toLowerCase();
  const prefix = 'inn:checkin:';
  if (lower.startsWith(prefix)) {
    s = s.substring(prefix.length).trim();
  }
  s = s.replaceAll(RegExp(r'\s+'), '');
  s = s.replaceFirst(RegExp(r'^#+'), '');
  if (s.isEmpty) return null;
  return s.toUpperCase();
}

/// Dimmed scrim with a clear square so the vendor can align the QR code; matches [scanWindow].
class _QrScanOverlayPainter extends CustomPainter {
  final Rect scanRect;

  _QrScanOverlayPainter({required this.scanRect});

  static const _radius = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final scrim = Paint()..color = const Color(0xAA000000);
    final hole = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(RRect.fromRectAndRadius(scanRect, const Radius.circular(_radius)))
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(hole, scrim);

    final border = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..isAntiAlias = true;
    canvas.drawRRect(
      RRect.fromRectAndRadius(scanRect.deflate(1.5), const Radius.circular(_radius - 1)),
      border,
    );
  }

  @override
  bool shouldRepaint(covariant _QrScanOverlayPainter oldDelegate) {
    return oldDelegate.scanRect != scanRect;
  }
}

class VendorCheckInScanScreen extends StatefulWidget {
  final AppUser vendor;

  const VendorCheckInScanScreen({super.key, required this.vendor});

  @override
  State<VendorCheckInScanScreen> createState() => _VendorCheckInScanScreenState();
}

class _VendorCheckInScanScreenState extends State<VendorCheckInScanScreen> {
  final InnApiService _api = InnApiService();
  late final MobileScannerController _scanner = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  bool _busy = false;
  DateTime? _lastHandled;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _handleRaw(String? raw) async {
    final code = normalizeCheckInScanInput(raw);
    // #region agent log
    agentDebugLog(
      'vendor_check_in_scan_screen.dart:_handleRaw',
      'scan_or_manual_input',
      {
        'rawHint': agentDebugCodeHint(raw),
        'normalizedHint': agentDebugCodeHint(code),
        'rawHasInnDirect': (raw ?? '').toUpperCase().contains('INN_DIRECT'),
        'rawHasInnCheckin': (raw ?? '').toLowerCase().contains('inn:checkin:'),
        'normalizedNull': code == null,
      },
      hypothesisId: 'H2',
    );
    // #endregion
    if (code == null || code.isEmpty) return;

    final now = DateTime.now();
    if (_lastHandled != null &&
        now.difference(_lastHandled!) < const Duration(seconds: 2)) {
      return;
    }
    if (_busy) return;

    setState(() {
      _busy = true;
      _lastHandled = now;
    });

    try {
      await HapticFeedback.mediumImpact();
      final res = await _api.getVendorHostedPlanByCheckInCode(code);
      // #region agent log
      agentDebugLog(
        'vendor_check_in_scan_screen.dart:_handleRaw',
        'lookup_success',
        {
          'normalizedHint': agentDebugCodeHint(code),
          'planId': (res['plan'] is Map
                  ? (res['plan'] as Map)['id']
                  : null)
              ?.toString(),
          'activitiesCount': (res['activities'] as List?)?.length ?? 0,
        },
        hypothesisId: 'H1',
      );
      // #endregion
      if (!mounted) return;
      final plan = res['plan'];
      final activities = res['activities'];
      if (plan is! Map<String, dynamic> || activities is! List<dynamic>) {
        throw ApiException(
          statusCode: 0,
          code: 'INVALID_RESPONSE_SHAPE',
          message: 'Unexpected response',
        );
      }
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => _CheckInPlanBottomSheet(
          plan: plan,
          activities: activities.cast<dynamic>(),
        ),
      );
    } catch (e) {
      // #region agent log
      agentDebugLog(
        'vendor_check_in_scan_screen.dart:_handleRaw',
        'lookup_failed',
        {
          'normalizedHint': agentDebugCodeHint(code),
          'errorType': e.runtimeType.toString(),
          'statusCode': e is ApiException ? e.statusCode : null,
          'code': e is ApiException ? e.code : null,
        },
        hypothesisId: 'H3',
      );
      // #endregion
      if (!mounted) return;
      final msg = e is ApiException
          ? e.toUserMessage()
          : 'Could not load plan';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _onDetect(BarcodeCapture capture) {
    for (final b in capture.barcodes) {
      final v = b.rawValue;
      if (v != null && v.isNotEmpty) {
        unawaited(_handleRaw(v));
        break;
      }
    }
  }

  /// Scan region in **camera preview layout** coordinates (matches [MobileScanner.scanWindow]).
  static Rect _scanWindowRect(Size layoutSize, EdgeInsets padding) {
    final w = layoutSize.width;
    final h = layoutSize.height;
    final shortest = math.min(w, h);
    final side = (shortest * 0.68).clamp(200.0, 320.0);
    // Room above the frame for the centered title + close row; bottom card below.
    final topReserve = padding.top + 88;
    final bottomReserve = padding.bottom + 200;
    final availableMidY = topReserve + (h - topReserve - bottomReserve) / 2;
    return Rect.fromCenter(
      center: Offset(w / 2, availableMidY),
      width: side,
      height: side,
    );
  }

  Future<void> _openManualEntry() async {
    final code = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _ManualCheckInCodeSheet(),
    );
    if (code != null && code.trim().isNotEmpty) {
      await _handleRaw(code.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    return Material(
      color: Colors.black,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          final scanRect = _scanWindowRect(size, pad);
          const gapAboveFrame = 10.0;
          const titleBlockHeight = 72.0;
          final titleTop = math.max(
            pad.top + 4,
            scanRect.top - titleBlockHeight - gapAboveFrame,
          );

          return Stack(
            fit: StackFit.expand,
            children: [
              MobileScanner(
                controller: _scanner,
                onDetect: _onDetect,
                scanWindow: scanRect,
                overlayBuilder: (ctx, cons) {
                  final r =
                      _scanWindowRect(cons.biggest, MediaQuery.paddingOf(ctx));
                  return CustomPaint(
                    size: cons.biggest,
                    painter: _QrScanOverlayPainter(scanRect: r),
                  );
                },
              ),
              Positioned(
                left: 16,
                right: 16,
                top: titleTop,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        vendorText(
                          context,
                          'Scan plan ticket',
                          'امسح تذكرة الخطة',
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.vendor.businessName ?? widget.vendor.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.78),
                          fontSize: 13,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              PositionedDirectional(
                top: pad.top,
                start: 4,
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          vendorText(
                            context,
                            'Center the guest’s QR code inside the square. You can also open the same reservation from Bookings on the calendar.',
                            'ضع رمز الضيف داخل المربع في منتصف الشاشة. يمكنك أيضًا فتح الحجز من الحجوزات في التقويم.',
                          ),
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.92),
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _busy ? null : _openManualEntry,
                          style: FilledButton.styleFrom(
                            backgroundColor: innGreen,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                          icon: const Icon(Icons.keyboard_alt_outlined,
                              size: 22),
                          label: Text(
                            vendorText(
                              context,
                              'Enter code manually',
                              'إدخال الرمز يدويًا',
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (_busy)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: Center(
                      child: SizedBox(
                        width: 40,
                        height: 40,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Manual code entry — owns [TextEditingController] so it is not disposed while the sheet animates.
class _ManualCheckInCodeSheet extends StatefulWidget {
  const _ManualCheckInCodeSheet();

  @override
  State<_ManualCheckInCodeSheet> createState() => _ManualCheckInCodeSheetState();
}

class _ManualCheckInCodeSheetState extends State<_ManualCheckInCodeSheet> {
  late final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final ime = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: ime),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 24,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, 10, 24, 16 + bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.onSurfaceVariant.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        vendorText(
                          context,
                          'Enter ticket code',
                          'أدخل رمز التذكرة',
                        ),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    Material(
                      color: cs.surfaceContainerHighest,
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Icon(
                            Icons.close_rounded,
                            size: 22,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  style: TextStyle(color: cs.onSurface),
                  decoration: InputDecoration(
                    hintText: vendorText(context, 'e.g. INN-…', 'مثال INN-…'),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onSubmitted: (s) =>
                      Navigator.of(context).pop(s.trim()),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(vendorText(context, 'Cancel', 'إلغاء')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.of(context).pop(_controller.text.trim()),
                        style: FilledButton.styleFrom(
                          backgroundColor: innGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: Text(
                          vendorText(context, 'Look up', 'بحث'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Same bottom-sheet shell as calendar [ReservationInfoModal] (handle, surface, close, sections).
class _CheckInPlanBottomSheet extends StatelessWidget {
  final Map<String, dynamic> plan;
  final List<dynamic> activities;

  const _CheckInPlanBottomSheet({
    required this.plan,
    required this.activities,
  });

  static String _str(dynamic v) => v?.toString().trim() ?? '';

  static String _when(dynamic iso) {
    final s = _str(iso);
    if (s.isEmpty) return '—';
    final d = DateTime.tryParse(s);
    if (d == null) return s;
    final l = d.toLocal();
    return '${l.day}/${l.month}/${l.year} ${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  static Widget _detailRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: cs.onSurfaceVariant),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final planTitle = _str(plan['title']);
    final host = _str(plan['hostFullName']);
    final status = _str(plan['status']);
    final code = _str(plan['checkInCode']);

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.12),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.onSurfaceVariant.withOpacity(0.35),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.78,
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(24, 16, 24, 20 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          vendorText(
                            context,
                            'Plan ticket',
                            'تذكرة الخطة',
                          ),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                      Material(
                        color: cs.surfaceContainerHighest,
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => Navigator.of(context).pop(),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Icon(
                              Icons.close_rounded,
                              size: 22,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    planTitle.isEmpty
                        ? vendorText(context, 'Plan', 'خطة')
                        : planTitle,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.2,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cs.outline.withOpacity(0.22)),
                    ),
                    child: Builder(
                      builder: (ctx) {
                        final detailRows = <Widget>[
                          if (host.isNotEmpty)
                            _detailRow(
                              ctx,
                              icon: Icons.person_outline_rounded,
                              label: vendorText(ctx, 'Host', 'المضيف'),
                              value: host,
                            ),
                          if (code.isNotEmpty)
                            _detailRow(
                              ctx,
                              icon: Icons.qr_code_2_rounded,
                              label: vendorText(
                                  ctx, 'Check-in code', 'رمز الدخول'),
                              value: code,
                            ),
                          if (status.isNotEmpty)
                            _detailRow(
                              ctx,
                              icon: Icons.flag_outlined,
                              label: vendorText(ctx, 'Status', 'الحالة'),
                              value: status,
                            ),
                        ];
                        return Column(
                          children: [
                            for (var i = 0; i < detailRows.length; i++) ...[
                              if (i > 0)
                                Divider(
                                  height: 1,
                                  color: cs.outline.withOpacity(0.2),
                                ),
                              detailRows[i],
                            ],
                          ],
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    vendorText(
                      context,
                      'Your activities on this plan',
                      'أنشطتك في هذه الخطة',
                    ),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...activities.map((raw) {
                    if (raw is! Map) return const SizedBox.shrink();
                    final m = Map<String, dynamic>.from(raw);
                    final name = _str(m['name']);
                    final loc = _str(m['location']);
                    final start =
                        _when(m['scheduledStart'] ?? m['scheduled_start']);
                    final checked = _str(
                      m['reservationBookingCheckedInAt'] ??
                          m['reservation_booking_checked_in_at'],
                    );
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: cs.outline.withOpacity(0.18),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name.isEmpty ? 'Activity' : name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                                color: cs.onSurface,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              start,
                              style: TextStyle(
                                fontSize: 13,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            if (loc.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                loc,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                            const SizedBox(height: 6),
                            Text(
                              checked.isNotEmpty
                                  ? vendorText(
                                      context, 'Checked in', 'تم تسجيل الحضور')
                                  : vendorText(context, 'Not checked in yet',
                                      'لم يُسجَّل الحضور بعد'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: checked.isNotEmpty
                                    ? innGreen
                                    : Colors.orange.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: FilledButton.styleFrom(
                        backgroundColor: innGreen,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        vendorText(context, 'Done', 'تم'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
