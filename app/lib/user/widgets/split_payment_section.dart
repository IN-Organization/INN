import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/api_client.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/widgets/inn_profile_photo.dart';

enum SplitPaymentEntityKind { plan, publicActivity }

enum _SplitAmountSource { reservation, custom }

/// Plan or public activity detail — split payment (host + payers).
class SplitPaymentSection extends StatefulWidget {
  final SplitPaymentEntityKind kind;
  final String entityId;
  final bool isHost;
  final AppUser user;
  final Color textColor;
  final Color subColor;

  /// Shown above “Total you paid” so the host sees what they already paid for the plan/booking.
  final double? reserveReferenceEgp;

  /// When true, waits until the parent sets this to false before fetching split data.
  final bool deferInitialLoad;

  const SplitPaymentSection({
    super.key,
    required this.kind,
    required this.entityId,
    required this.isHost,
    required this.user,
    required this.textColor,
    required this.subColor,
    this.reserveReferenceEgp,
    this.deferInitialLoad = false,
  });

  @override
  State<SplitPaymentSection> createState() => _SplitPaymentSectionState();
}

class _SplitPaymentSectionState extends State<SplitPaymentSection> {
  final InnApiService _api = InnApiService();
  bool _loading = true;
  bool _hidden = false;
  String? _error;
  Map<String, dynamic> _data = {};

  @override
  void initState() {
    super.initState();
    if (!widget.deferInitialLoad) {
      _load();
    } else {
      _loading = false;
    }
  }

  @override
  void didUpdateWidget(covariant SplitPaymentSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deferInitialLoad && !widget.deferInitialLoad && _data.isEmpty) {
      _load();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final m = widget.kind == SplitPaymentEntityKind.plan
          ? await _api.getPlanSplitPayments(widget.entityId)
          : await _api.getPublicActivitySplitPayments(widget.entityId);
      if (!mounted) return;
      setState(() {
        _data = m;
        _loading = false;
        _hidden = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.statusCode == 403 || e.statusCode == 404) {
        setState(() {
          _hidden = true;
          _loading = false;
        });
        return;
      }
      setState(() {
        _error = e.toUserMessage();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<dynamic> _eligible() {
    final raw = _data['eligibleUsers'] ?? _data['eligible_users'];
    if (raw is! List) return [];
    return raw;
  }

  List<dynamic> _requests() {
    final raw = _data['requests'];
    if (raw is! List) return [];
    return raw;
  }

  bool get _canSplit => _data['canSplit'] == true;

  String? get _disabledReason {
    final r = _data['splitDisabledReason'] ?? _data['split_disabled_reason'];
    final s = r?.toString().trim();
    return s != null && s.isNotEmpty ? s : null;
  }

  String _entityTitle() {
    final a = (_data['planTitle'] ?? _data['plan_title'] ?? '').toString().trim();
    final b =
        (_data['listingTitle'] ?? _data['listing_title'] ?? '').toString().trim();
    return a.isNotEmpty ? a : (b.isNotEmpty ? b : 'Event');
  }

  double _readAmount(dynamic v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString().replaceAll(',', '')) ?? 0;
  }

  Future<void> _openSplitModal(BuildContext context) async {
    final eligible = _eligible();
    if (eligible.isEmpty) return;

    final refEgp = widget.reserveReferenceEgp;
    final hasReservationRef = refEgp != null && refEgp > 0;
    final reservationOptionLabel = widget.kind == SplitPaymentEntityKind.plan
        ? 'Plan total'
        : 'Booking total';

    final baseTheme = Theme.of(context);
    final popupTheme = baseTheme.copyWith(
      colorScheme: baseTheme.colorScheme.copyWith(
        primary: innGreen,
        secondary: innGreen,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(5),
        ),
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return innGreen;
          }
          return null;
        }),
        checkColor: WidgetStateProperty.all(Colors.white),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return innGreen;
          }
          return null;
        }),
      ),
    );

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: baseTheme.scaffoldBackgroundColor,
      builder: (ctx) => Theme(
        data: popupTheme,
        child: _SplitPaymentSheet(
          eligible: eligible,
          refEgp: refEgp,
          hasReservationRef: hasReservationRef,
          reservationOptionLabel: reservationOptionLabel,
          kind: widget.kind,
          entityId: widget.entityId,
          textColor: widget.textColor,
          subColor: widget.subColor,
          scaffoldContext: context,
          onConfirm: (total, payerUserIds) async {
            if (widget.kind == SplitPaymentEntityKind.plan) {
              await _api.postPlanSplitPayments(
                widget.entityId,
                totalAmount: total,
                payerUserIds: payerUserIds,
              );
            } else {
              await _api.postPublicActivitySplitPayments(
                widget.entityId,
                totalAmount: total,
                payerUserIds: payerUserIds,
              );
            }
          },
          onReload: _load,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();

    if (_loading) {
      return Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Split payment',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: widget.textColor,
              ),
            ),
            const SizedBox(height: 12),
            LinearProgressIndicator(
              minHeight: 3,
              color: innGreen,
              backgroundColor: innGreen.withOpacity(0.12),
            ),
          ],
        ),
      );
    }

    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(
          _error!,
          style: TextStyle(fontSize: 13, color: Colors.red.shade700),
        ),
      );
    }

    final requests = _requests();
    final showGuest = !widget.isHost &&
        requests.isNotEmpty &&
        requests.any((r) {
          if (r is! Map) return false;
          final pid =
              (r['payerUserId'] ?? r['payer_user_id'] ?? '').toString();
          return pid == widget.user.uid;
        });

    if (!widget.isHost && !showGuest) {
      return const SizedBox.shrink();
    }

    // Public activities: nothing to split when the host is alone (no accepted joiners).
    if (widget.kind == SplitPaymentEntityKind.publicActivity &&
        widget.isHost &&
        !_canSplit &&
        requests.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Split payment',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: widget.textColor,
                  ),
                ),
              ),
              if (widget.isHost) ...[
                if (_canSplit)
                  OutlinedButton.icon(
                    onPressed: () => _openSplitModal(context),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: const Text('Split payment'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: innGreen,
                      side: const BorderSide(color: innGreen, width: 1),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  )
                else
                  Tooltip(
                    message: _disabledReason ?? 'Unavailable',
                    child: OutlinedButton.icon(
                      onPressed: null,
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Split payment'),
                      style: OutlinedButton.styleFrom(
                        disabledForegroundColor:
                            widget.subColor.withOpacity(0.55),
                        side: BorderSide(
                          color: widget.subColor.withOpacity(0.35),
                          width: 1,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
              ],
            ],
          ),
          if (widget.isHost && !_canSplit && _disabledReason != null) ...[
            const SizedBox(height: 6),
            Text(
              _disabledReason!,
              style: TextStyle(fontSize: 13, height: 1.35, color: widget.subColor),
            ),
          ],
          if (showGuest) ...[
            const SizedBox(height: 8),
            ...requests.map((raw) {
              if (raw is! Map) return const SizedBox.shrink();
              final pid =
                  (raw['payerUserId'] ?? raw['payer_user_id'] ?? '').toString();
              if (pid != widget.user.uid) return const SizedBox.shrink();
              final share = _readAmount(
                raw['shareAmount'] ?? raw['share_amount'],
              );
              final st = (raw['status'] ?? 'unpaid').toString().toLowerCase();
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: innGreen.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: innGreen.withOpacity(0.28)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your share',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: widget.subColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'You owe ${formatPriceEgp(share)} for "${_entityTitle()}".',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: widget.textColor,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      st == 'paid'
                          ? 'Marked as paid — thank you!'
                          : 'Send this amount to the host outside the app.',
                      style: TextStyle(fontSize: 13, color: widget.subColor),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }
}

class _SplitPaymentSheet extends StatefulWidget {
  const _SplitPaymentSheet({
    required this.eligible,
    required this.refEgp,
    required this.hasReservationRef,
    required this.reservationOptionLabel,
    required this.kind,
    required this.entityId,
    required this.textColor,
    required this.subColor,
    required this.scaffoldContext,
    required this.onConfirm,
    required this.onReload,
  });

  final List<dynamic> eligible;
  final double? refEgp;
  final bool hasReservationRef;
  final String reservationOptionLabel;
  final SplitPaymentEntityKind kind;
  final String entityId;
  final Color textColor;
  final Color subColor;
  final BuildContext scaffoldContext;
  final Future<void> Function(double total, List<String> payerUserIds)
      onConfirm;
  final Future<void> Function() onReload;

  @override
  State<_SplitPaymentSheet> createState() => _SplitPaymentSheetState();
}

class _SplitPaymentSheetState extends State<_SplitPaymentSheet> {
  late final TextEditingController _amountCtrl;
  late final Set<String> _selected;
  late _SplitAmountSource _amountSource;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController();
    _selected = {};
    for (final row in widget.eligible) {
      if (row is Map) {
        final id =
            (row['userId'] ?? row['user_id'] ?? '').toString().trim();
        if (id.isNotEmpty) _selected.add(id);
      }
    }
    _amountSource = widget.hasReservationRef
        ? _SplitAmountSource.reservation
        : _SplitAmountSource.custom;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double? total;
    if (widget.hasReservationRef &&
        _amountSource == _SplitAmountSource.reservation) {
      total = widget.refEgp;
    } else {
      final t = _amountCtrl.text.trim().replaceAll(',', '');
      if (t.isNotEmpty) {
        total = double.tryParse(t);
      }
    }
    final payerCount = _selected.length;
    final peopleInSplit = 1 + payerCount;
    final double? share = (total != null &&
            total > 0 &&
            payerCount > 0)
        ? total / peopleInSplit
        : null;
    final valid =
        total != null && total > 0 && payerCount > 0;

    final viewInsets = MediaQuery.of(context).viewInsets;
    final cs = Theme.of(context).colorScheme;
    final fieldBorderColor = cs.outline.withOpacity(0.45);

    return SafeArea(
                child: Padding(
                  padding: EdgeInsets.only(bottom: viewInsets.bottom),
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Split payment',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: widget.textColor,
                          ),
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Total you split',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: widget.textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (widget.hasReservationRef) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() =>
                                  _amountSource =
                                      _SplitAmountSource.reservation),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Radio<_SplitAmountSource>(
                                      value: _SplitAmountSource.reservation,
                                      groupValue: _amountSource,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                      onChanged: (v) {
                                        if (v == null) return;
                                        setState(() => _amountSource = v);
                                      },
                                    ),
                                    Expanded(
                                      child: Align(
                                        alignment: Alignment.centerLeft,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerLeft,
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            children: [
                                              Text(
                                                widget.reservationOptionLabel,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  color: widget.textColor,
                                                ),
                                                maxLines: 1,
                                                softWrap: false,
                                              ),
                                              const SizedBox(width: 10),
                                              Text(
                                                formatPriceEgp(widget.refEgp),
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                  color: widget.subColor,
                                                ),
                                                maxLines: 1,
                                                softWrap: false,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 28),
                          Expanded(
                            child: InkWell(
                              onTap: () => setState(() =>
                                  _amountSource =
                                      _SplitAmountSource.custom),
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 2),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Radio<_SplitAmountSource>(
                                      value: _SplitAmountSource.custom,
                                      groupValue: _amountSource,
                                      materialTapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      visualDensity: VisualDensity.compact,
                                      onChanged: (v) {
                                        if (v == null) return;
                                        setState(() => _amountSource = v);
                                      },
                                    ),
                                    Expanded(
                                      child: Text(
                                        'Custom',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w500,
                                          color: widget.textColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (!widget.hasReservationRef ||
                        _amountSource == _SplitAmountSource.custom) ...[
                      SizedBox(
                        height: 54,
                        child: TextField(
                          controller: _amountCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[\d.,]'),
                            ),
                          ],
                          style: TextStyle(color: cs.onSurface),
                          cursorColor: cs.primary,
                          decoration: InputDecoration(
                            hintText: '0',
                            hintStyle:
                                TextStyle(color: cs.onSurfaceVariant),
                            suffixText: 'EGP',
                            suffixStyle: TextStyle(
                              color: cs.onSurfaceVariant,
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: fieldBorderColor,
                                width: 1,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: fieldBorderColor,
                                width: 1,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                              borderSide: BorderSide(
                                color: fieldBorderColor,
                                width: 1,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 16,
                            ),
                            isDense: true,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                      if (_amountSource == _SplitAmountSource.custom &&
                          total != null &&
                          total <= 0)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            'Enter an amount greater than zero.',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 20),
                    Text(
                      'Split between',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: widget.textColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...List<Widget>.generate(widget.eligible.length, (i) {
                          final row = widget.eligible[i];
                          if (row is! Map) return const SizedBox.shrink();
                          final id = (row['userId'] ?? row['user_id'] ?? '')
                              .toString();
                          final name = (row['displayName'] ??
                                  row['display_name'] ??
                                  '')
                              .toString()
                              .trim();
                          final photo =
                              (row['profilePhotoUrl'] ??
                                      row['profile_photo_url'] ??
                                      '')
                                  .toString()
                                  .trim();
                          if (id.isEmpty) return const SizedBox.shrink();
                          final checked = _selected.contains(id);
                          final tile = InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () {
                              setState(() {
                                if (checked) {
                                  _selected.remove(id);
                                } else {
                                  _selected.add(id);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  InnProfilePhoto(
                                    profilePhotoUrl:
                                        photo.isNotEmpty ? photo : null,
                                    radius: 22,
                                    cacheNamespace:
                                        '${widget.entityId}:$id:split_pick',
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      name.isNotEmpty ? name : 'Member',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: widget.textColor,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  Checkbox(
                                    value: checked,
                                    onChanged: (v) {
                                      setState(() {
                                        if (v == true) {
                                          _selected.add(id);
                                        } else {
                                          _selected.remove(id);
                                        }
                                      });
                                    },
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ),
                          );
                          if (i == 0) return tile;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 6),
                              tile,
                            ],
                          );
                        }),
                    if (_selected.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'Select at least one person.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade800,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: cs.outline.withOpacity(0.18),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            'Each one will pay',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: widget.textColor,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            formatPriceEgp(share ?? 0),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: widget.textColor,
                              letterSpacing: -0.35,
                            ),
                            textAlign: TextAlign.end,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 32),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: innGreen,
                              side: const BorderSide(color: innGreen, width: 1.5),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: !valid
                                ? null
                                : () async {
                                    HapticFeedback.lightImpact();
                                    try {
                                      await widget.onConfirm(
                                        total!,
                                        _selected.toList(),
                                      );
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                      }
                                      if (widget.scaffoldContext.mounted) {
                                        ScaffoldMessenger.of(
                                                widget.scaffoldContext)
                                            .showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Split saved. Members were notified.',
                                            ),
                                            behavior:
                                                SnackBarBehavior.floating,
                                          ),
                                        );
                                        await widget.onReload();
                                      }
                                    } on ApiException catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(e.toUserMessage()),
                                            behavior:
                                                SnackBarBehavior.floating,
                                          ),
                                        );
                                      }
                                    }
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: innGreen,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor:
                                  innGreen.withOpacity(0.35),
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            child: const Text('Confirm'),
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
