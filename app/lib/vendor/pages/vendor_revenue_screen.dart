import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:app/vendor/utils/vendor_revenue_logic.dart';
import 'package:app/services/api_client.dart';
import 'package:intl/intl.dart';
import 'package:app/widgets/inn_profile_photo.dart';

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

String _revenuePeriodLabel(BuildContext context, VendorRevenuePeriod period) {
  switch (period) {
    case VendorRevenuePeriod.today:
      return vendorText(context, 'Today', 'اليوم');
    case VendorRevenuePeriod.lastWeek:
      return vendorText(context, 'Last week', 'آخر أسبوع');
    case VendorRevenuePeriod.lastMonth:
      return vendorText(context, 'Last month', 'آخر شهر');
    case VendorRevenuePeriod.lastYear:
      return vendorText(context, 'Last year', 'آخر سنة');
  }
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
  VendorRevenuePeriod _revenuePeriod = VendorRevenuePeriod.lastMonth;
  List<VendorRevenueTransaction> _transactions = const [];
  bool _hasBookingsWithoutListPrice = false;
  bool _hasUnpaidReservations = false;
  int _loadGeneration = 0;

  double get _filteredRevenueTotal => vendorRevenueTotalForPeriod(
        _revenueBookings,
        _revenuePeriod,
      );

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

      final snap = computeVendorRevenueSnapshot(
        raw,
        isArabic: VendorLanguageController.isArabic,
      );
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _revenueBookings = snap.revenueBookings;
        _transactions = snap.transactions;
        _hasBookingsWithoutListPrice = snap.hasBookingsWithoutListPrice;
        _hasUnpaidReservations = snap.hasUnpaidReservations;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || gen != _loadGeneration) return;
      setState(() {
        _error = _vendorRevenueErrorMessage(context, e);
        _loading = false;
        _hasBookingsWithoutListPrice = false;
        _hasUnpaidReservations = false;
      });
    }
  }

  String _emptyTransactionsMessage(BuildContext context) {
    if (_hasBookingsWithoutListPrice) {
      return vendorText(
        context,
        'No list price on these reservations yet—set prices on the plan activity or offering. External blocks are not counted as revenue.',
        'لا يوجد سعر محدد لهذه الحجوزات—عيّن السعر للنشاط أو للعرض. الحجز الخارجي لا يُحسب كإيراد هنا.',
      );
    }
    if (_hasUnpaidReservations) {
      return vendorText(
        context,
        'You have reservations that are not paid yet. Revenue appears after card payment succeeds or cash is marked paid.',
        'لديك حجوزات لم تُدفع بعد. تظهر الإيرادات بعد نجاح الدفع بالبطاقة أو تأكيد الدفع نقداً.',
      );
    }
    return vendorText(context, 'No transactions yet.', 'لا توجد معاملات حتى الآن.');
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
                        children: VendorRevenuePeriod.values.map((period) {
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
                    _emptyTransactionsMessage(context),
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
                      hostName: t.guestName,
                      hostImageUrl: t.guestImageUrl,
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
