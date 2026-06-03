import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:app/services/api_client.dart';
import 'package:intl/intl.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Max rows rendered in "Recent Transactions".
const int _kRecentTransactionsLimit = 50;

enum _RevenuePeriod { today, lastWeek, lastMonth, lastYear }

String _formatVendorRevenueAmount(double value) {
  try {
    final loc = VendorLanguageController.isArabic ? 'ar' : 'en';
    return NumberFormat('#,##0', loc).format(value.round());
  } catch (_) {
    return NumberFormat('#,##0', 'en').format(value.round());
  }
}

String _formatTransactionRowDate(BuildContext context, DateTime? d) {
  if (d == null) {
    return vendorText(context, '—', '—');
  }
  try {
    final loc = VendorLanguageController.isArabic ? 'ar' : 'en';
    return DateFormat('d MMM yyyy', loc).format(d);
  } catch (_) {
    return '${d.day}/${d.month}/${d.year}';
  }
}

/// English: `EGP 1,234` · Arabic: `1,234 ج.م.`
String _formatVendorCurrencyLine(
  BuildContext context,
  double amount, {
  bool showPlus = false,
}) {
  final cur = vendorCurrencyCode(context);
  final amt = _formatVendorRevenueAmount(amount);
  final body = vendorText(context, '$cur $amt', '$amt $cur');
  if (showPlus && amount > 0) {
    return '+ $body';
  }
  return body;
}

String _vendorRevenueErrorMessage(BuildContext context, Object e) {
  if (e is ApiException) {
    switch (e.code) {
      case 'UNAUTHORIZED':
        return vendorText(
          context,
          'Your session expired. Please sign in again.',
          'انتهت جلستك. يرجى تسجيل الدخول مرة أخرى.',
        );
      case 'FORBIDDEN':
        return vendorText(
          context,
          'You do not have permission to do this action.',
          'ليس لديك صلاحية لتنفيذ هذا الإجراء.',
        );
      case 'CONFLICT':
        return e.message.isNotEmpty
            ? e.message
            : vendorText(
                context,
                'This action conflicts with current data. Please refresh and try again.',
                'هذا الإجراء يتعارض مع البيانات الحالية. يرجى التحديث والمحاولة مرة أخرى.',
              );
      default:
        return e.message.isNotEmpty
            ? e.message
            : vendorText(
                context,
                'Could not load revenue.',
                'تعذّر تحميل الإيرادات.',
              );
    }
  }
  return vendorText(
    context,
    'Could not load revenue.',
    'تعذّر تحميل الإيرادات.',
  );
}

class VendorRevenueScreen extends StatefulWidget {
  final AppUser vendor;
  final bool showAppBar;
  final VoidCallback? onCompleteProfileTap;

  const VendorRevenueScreen({
    super.key,
    required this.vendor,
    this.showAppBar = true,
    this.onCompleteProfileTap,
  });

  @override
  State<VendorRevenueScreen> createState() => _VendorRevenueScreenState();
}

class _VendorRevenueScreenState extends State<VendorRevenueScreen> {
  final PlanService _planService = PlanService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _revenueBookings = const [];
  _RevenuePeriod _revenuePeriod = _RevenuePeriod.lastMonth;
  List<_TransactionItem> _transactions = const [];
  /// True when we have reservations but none carry a list price (amount would be 0).
  bool _hasBookingsWithoutListPrice = false;
  int _loadGeneration = 0;

  double get _filteredRevenueTotal {
    var sum = 0.0;
    for (final b in _revenueBookings) {
      final date = _bookingSortDate(b);
      if (date != null && _isDateInRevenuePeriod(date, _revenuePeriod)) {
        sum += _bookingAmount(b);
      }
    }
    return sum;
  }

  @override
  void initState() {
    super.initState();
    if (!VendorOnboardingScreen.isComplete(widget.vendor)) {
      _loading = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadRevenue();
    });
  }

  static bool _isCancelledBooking(Map<String, dynamic> b) {
    final status =
        (b['bookingStatus'] ?? b['booking_status'] ?? '').toString().toLowerCase();
    return status == 'cancelled' || status == 'canceled';
  }

  static bool _isExternalBlock(Map<String, dynamic> b) {
    final type =
        (b['scheduleType'] ?? b['schedule_type'] ?? '').toString().toLowerCase();
    return type == 'external';
  }

  /// ISO strings, SQL-style `"YYYY-MM-DD HH:mm:ss"`, epoch ms/sec, or Firestore-style maps.
  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value.toLocal();
    if (value is int) {
      // > ~year 2286 in seconds → treat as milliseconds since epoch.
      if (value > 9999999999) {
        return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true).toLocal();
      }
      return DateTime.fromMillisecondsSinceEpoch(value * 1000, isUtc: true)
          .toLocal();
    }
    if (value is double) {
      final i = value.round();
      if (i > 9999999999) {
        return DateTime.fromMillisecondsSinceEpoch(i, isUtc: true).toLocal();
      }
      return DateTime.fromMillisecondsSinceEpoch(i * 1000, isUtc: true)
          .toLocal();
    }
    if (value is String) {
      final s = value.trim();
      if (s.isEmpty) return null;
      var dt = DateTime.tryParse(s);
      if (dt != null) return dt.toLocal();
      // e.g. Postgres without `T`: "2024-05-01 14:30:00"
      final normalized = s.contains('T') ? s : s.replaceFirst(RegExp(r'\s+'), 'T');
      dt = DateTime.tryParse(normalized);
      if (dt != null) return dt.toLocal();
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) {
        dt = DateTime.tryParse('${s}T00:00:00');
        if (dt != null) return dt.toLocal();
      }
      return null;
    }
    if (value is Map) {
      final sec = value['_seconds'] ?? value['seconds'];
      if (sec is int) {
        final nanos = value['_nanoseconds'] ?? value['nanoseconds'];
        final extraMs = nanos is int ? (nanos / 1000000).round() : 0;
        return DateTime.fromMillisecondsSinceEpoch(sec * 1000 + extraMs,
                isUtc: true)
            .toLocal();
      }
    }
    return null;
  }

  static double _asDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) {
      return double.tryParse(value.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;
    }
    return 0;
  }

  static double _bookingAmount(Map<String, dynamic> booking) {
    final keys = [
      'lineAmountEgp',
      'line_amount_egp',
      'hostPaidAmount',
      'host_paid_amount',
      'paidAmount',
      'paid_amount',
      'amount',
      'price',
      'total',
      'totalAmount',
      'total_amount',
      'offeringPrice',
      'offering_price',
    ];
    for (final key in keys) {
      final amount = _asDouble(booking[key]);
      if (amount > 0) return amount;
    }
    return 0;
  }

  /// Prefer scheduled slot time; fall back to end time, then booking creation.
  static DateTime? _bookingSortDate(Map<String, dynamic> b) {
    final sched = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
    if (sched != null) return sched;
    final end = _parseDate(b['scheduledEnd'] ?? b['scheduled_end']);
    if (end != null) return end;
    return _parseDate(
      b['bookingCreatedAt'] ??
          b['booking_created_at'] ??
          b['createdAt'] ??
          b['created_at'],
    );
  }

  static DateTime _dateOnly(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  /// Whether [dt] falls in the selected period (local dates; rolling windows for week/month/year).
  static bool _isDateInRevenuePeriod(DateTime dt, _RevenuePeriod period) {
    final today = _dateOnly(DateTime.now());
    final scheduled = _dateOnly(dt.toLocal());

    switch (period) {
      case _RevenuePeriod.today:
        return scheduled == today;
      case _RevenuePeriod.lastWeek:
        final weekStart = today.subtract(const Duration(days: 6));
        return !scheduled.isBefore(weekStart) && !scheduled.isAfter(today);
      case _RevenuePeriod.lastMonth:
        final monthStart = today.subtract(const Duration(days: 29));
        return !scheduled.isBefore(monthStart) && !scheduled.isAfter(today);
      case _RevenuePeriod.lastYear:
        final yearStart = today.subtract(const Duration(days: 364));
        return !scheduled.isBefore(yearStart) && !scheduled.isAfter(today);
    }
  }

  String _revenuePeriodLabel(BuildContext context, _RevenuePeriod period) {
    switch (period) {
      case _RevenuePeriod.today:
        return vendorText(context, 'Today', 'اليوم');
      case _RevenuePeriod.lastWeek:
        return vendorText(context, 'Last week', 'آخر أسبوع');
      case _RevenuePeriod.lastMonth:
        return vendorText(context, 'Last month', 'آخر شهر');
      case _RevenuePeriod.lastYear:
        return vendorText(context, 'Last year', 'آخر سنة');
    }
  }

  static String _pickString(
    Map<String, dynamic> booking,
    List<String> keys,
    String fallback,
  ) {
    for (final key in keys) {
      final value = booking[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return fallback;
  }

  /// Avoid [vendorText] / [Directionality.of] during async work (unsafe after await & during hot reload).
  String _vendorFallback(String en, String ar) =>
      VendorLanguageController.isArabic ? ar : en;

  ({
    List<_TransactionItem> transactions,
    bool hasBookingsWithoutListPrice,
  }) _deriveRevenueFromBookings(List<Map<String, dynamic>> items) {
    final sorted = List<Map<String, dynamic>>.from(items)
      ..sort((a, b) {
        final aDate = _bookingSortDate(a);
        final bDate = _bookingSortDate(b);
        return (bDate?.millisecondsSinceEpoch ?? 0)
            .compareTo(aDate?.millisecondsSinceEpoch ?? 0);
      });

    var pricedBookingCount = 0;
    for (final b in sorted) {
      if (_bookingAmount(b) > 0) pricedBookingCount++;
    }

    final transactions = <_TransactionItem>[];
    for (final b in sorted) {
      final amt = _bookingAmount(b);
      if (amt <= 0) continue;
      transactions.add(
        _TransactionItem(
          title: _pickString(
            b,
            [
              'activityName',
              'activity_name',
              'offeringTitle',
              'offering_title',
              'planTitle',
              'plan_title',
            ],
            _vendorFallback('Reservation', 'حجز'),
          ),
          transactionDate: _bookingSortDate(b),
          amountEgp: amt,
          hostName: _pickString(
            b,
            [
              'guestName',
              'guest_name',
              'hostName',
              'host_name',
              'userName',
              'user_name',
            ],
            _vendorFallback('Guest', 'ضيف'),
          ),
          hostImageUrl: _pickString(
            b,
            [
              'guestProfilePhotoUrl',
              'guest_profile_photo_url',
              'hostImageUrl',
              'host_image_url',
              'guestImageUrl',
              'guest_image_url',
              'guestPhotoUrl',
              'profilePhotoUrl',
            ],
            '',
          ),
        ),
      );
      if (transactions.length >= _kRecentTransactionsLimit) break;
    }

    final hasRevenueBookings = sorted.isNotEmpty;
    return (
      transactions: transactions,
      hasBookingsWithoutListPrice:
          transactions.isEmpty && hasRevenueBookings && pricedBookingCount == 0,
    );
  }

  Future<void> _loadRevenue({bool forceRefresh = false}) async {
    if (!VendorOnboardingScreen.isComplete(widget.vendor)) return;

    final gen = ++_loadGeneration;
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final raw =
          await _planService.getVendorBookings(forceRefresh: forceRefresh);
      if (!mounted || gen != _loadGeneration) return;

      final items = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .where((b) => !_isCancelledBooking(b) && !_isExternalBlock(b))
          .toList();

      final derived = _deriveRevenueFromBookings(items);
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _revenueBookings = items;
        _transactions = derived.transactions;
        _hasBookingsWithoutListPrice = derived.hasBookingsWithoutListPrice;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _error = _vendorRevenueErrorMessage(context, e);
        _loading = false;
        _hasBookingsWithoutListPrice = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isProfileComplete = VendorOnboardingScreen.isComplete(widget.vendor);
    final cs = Theme.of(context).colorScheme;

    if (!isProfileComplete) {
      final body = SafeArea(
        top: !widget.showAppBar,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            widget.showAppBar ? 16 : 0,
            16,
            100,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.showAppBar) ...[
                const SizedBox(height: 35),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    vendorText(context, 'Revenue', 'الإيرادات'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                      fontFamily: vendorSansFont(),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.attach_money_rounded,
                          size: 56,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          vendorText(
                            context,
                            'Revenue functionality will be available after your account setup is completed.',
                            'ستظهر وظائف الإيرادات بعد إكمال إعداد الحساب.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: cs.onSurfaceVariant,
                            height: 1.45,
                            fontWeight: FontWeight.w500,
                            fontFamily: vendorSansFont(),
                          ),
                        ),
                        if (widget.onCompleteProfileTap != null) ...[
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: widget.onCompleteProfileTap,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: innGreen,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                            child: Text(
                              vendorText(context, 'Complete profile', 'أكمل الملف'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFamily: vendorSansFont(),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      if (!widget.showAppBar) {
        return Material(
          color: Theme.of(context).scaffoldBackgroundColor,
          child: body,
        );
      }
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back, color: cs.onSurface),
            onPressed: () => Navigator.pop(context),
          ),
          title: Text(
            vendorText(context, 'Revenue', 'الإيرادات'),
            style: TextStyle(
              color: cs.onSurface,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              fontFamily: vendorSansFont(),
            ),
          ),
          centerTitle: false,
        ),
        body: body,
      );
    }

    final revenueBody = SafeArea(
      top: !widget.showAppBar,
      child: RefreshIndicator(
        onRefresh: () => _loadRevenue(forceRefresh: true),
        color: innGreen,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            widget.showAppBar ? 16 : 0,
            16,
            100,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!widget.showAppBar) ...[
                const SizedBox(height: 35),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    vendorText(context, 'Revenue', 'الإيرادات'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color:
                          Theme.of(context).textTheme.bodyLarge?.color ??
                              Colors.black,
                      fontFamily: vendorSansFont(),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
              // Total Revenue card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vendorText(context, 'Total Revenue', 'إجمالي الإيرادات'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.95),
                        fontFamily: vendorSansFont(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _loading
                          ? '—'
                          : _formatVendorCurrencyLine(
                              context,
                              _filteredRevenueTotal,
                            ),
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                        fontFamily: vendorSansFont(),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _revenuePeriodLabel(context, _revenuePeriod),
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.white.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w500,
                        fontFamily: vendorSansFont(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _RevenuePeriod.values.map((period) {
                          final selected = period == _revenuePeriod;
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: Material(
                              color: selected
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(20),
                              child: InkWell(
                                onTap: _loading
                                    ? null
                                    : () {
                                        if (period == _revenuePeriod) return;
                                        setState(() => _revenuePeriod = period);
                                      },
                                borderRadius: BorderRadius.circular(20),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  child: Text(
                                    _revenuePeriodLabel(context, period),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? innGreen
                                          : Colors.white,
                                      fontFamily: vendorSansFont(),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Recent Transactions header
              Text(
                vendorText(context, 'Recent Transactions', 'أحدث المعاملات'),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                  fontFamily: vendorSansFont(),
                ),
              ),
              const SizedBox(height: 16),
              // Transaction list
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Semantics(
                    label: vendorText(context, 'Loading revenue', 'جاري تحميل الإيرادات'),
                    child: const Center(
                      child: CircularProgressIndicator(color: innGreen),
                    ),
                  ),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontFamily: vendorSansFont(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: _loadRevenue,
                        icon: const Icon(Icons.refresh, color: innGreen),
                        label: Text(
                          vendorText(context, 'Try again', 'إعادة المحاولة'),
                          style: TextStyle(
                            color: innGreen,
                            fontWeight: FontWeight.w600,
                            fontFamily: vendorSansFont(),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else if (_transactions.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      _hasBookingsWithoutListPrice
                          ? vendorText(
                              context,
                              'No list price on these reservations yet—set prices on the plan activity or offering. External blocks are not counted as revenue.',
                              'لا يوجد سعر محدد لهذه الحجوزات—عيّن السعر للنشاط أو للعرض. الحجز الخارجي لا يُحسب كإيراد هنا.',
                            )
                          : vendorText(context, 'No transactions yet.',
                              'لا توجد معاملات حتى الآن.'),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                        fontFamily: vendorSansFont(),
                      ),
                    ),
                  )
              else
                ...List.generate(_transactions.length, (i) {
                  final t = _transactions[i];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _TransactionCard(
                      title: t.title,
                      transactionDate: t.transactionDate,
                      amountEgp: t.amountEgp,
                      hostName: t.hostName,
                      hostImageUrl: t.hostImageUrl,
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );

    if (!widget.showAppBar) {
      return Material(
        color: Colors.grey.shade50,
        child: revenueBody,
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          vendorText(context, 'Revenue', 'الإيرادات'),
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFamily: vendorSansFont(),
          ),
        ),
        centerTitle: false,
      ),
      body: revenueBody,
    );
  }
}

class _TransactionItem {
  final String title;
  final DateTime? transactionDate;
  final double amountEgp;
  final String hostName;
  final String hostImageUrl;

  const _TransactionItem({
    required this.title,
    required this.transactionDate,
    required this.amountEgp,
    required this.hostName,
    required this.hostImageUrl,
  });
}

class _TransactionCard extends StatelessWidget {
  final String title;
  final DateTime? transactionDate;
  final double amountEgp;
  final String hostName;
  final String hostImageUrl;

  const _TransactionCard({
    required this.title,
    required this.transactionDate,
    required this.amountEgp,
    required this.hostName,
    required this.hostImageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    fontFamily: vendorSansFont(),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatTransactionRowDate(context, transactionDate),
                  style: TextStyle(
                    fontSize: 13,
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w500,
                    fontFamily: vendorSansFont(),
                  ),
                ),
                const SizedBox(height: 10),
                Divider(
                  height: 1,
                  thickness: 1,
                  color: Colors.grey.shade400.withOpacity(0.25),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    InnProfilePhoto(
                      profilePhotoUrl:
                          hostImageUrl.isNotEmpty ? hostImageUrl : null,
                      radius: 10,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      hostName,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                        fontFamily: vendorSansFont(),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            _formatVendorCurrencyLine(context, amountEgp, showPlus: true),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              fontFamily: vendorSansFont(),
              color: const Color(0xFF01A669),
            ),
          ),
        ],
      ),
    );
  }
}
