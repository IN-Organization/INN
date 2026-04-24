import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_schedule_screen.dart';
import 'package:app/vendor/pages/vendor_check_in_scan_screen.dart';
import 'package:app/vendor/pages/vendor_revenue_screen.dart';
import 'package:app/vendor/pages/vendor_profile_screen.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:app/widgets/inn_skeleton.dart';

class VendorHomeScreen extends StatefulWidget {
  final AppUser vendor;
  final void Function(AppUser updatedVendor)? onVendorUpdated;

  const VendorHomeScreen({
    super.key,
    required this.vendor,
    this.onVendorUpdated,
  });

  @override
  State<VendorHomeScreen> createState() => _VendorHomeScreenState();
}

class _VendorHomeScreenState extends State<VendorHomeScreen> {
  int _currentIndex = 0;
  final AuthService _authService = AuthService();
  late AppUser _vendor;
  bool _showApprovedBanner = false;

  @override
  void initState() {
    super.initState();
    _vendor = widget.vendor;
    _syncApprovedBannerVisibility();
  }

  @override
  void didUpdateWidget(covariant VendorHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final vendorChanged = widget.vendor.uid != oldWidget.vendor.uid ||
        widget.vendor.vendorAccountStatus != oldWidget.vendor.vendorAccountStatus;
    if (vendorChanged) {
      _vendor = widget.vendor;
      _syncApprovedBannerVisibility();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Locale>(
      valueListenable: VendorLanguageController.locale,
      builder: (context, locale, _) {
        final isArabic = locale.languageCode == 'ar';
        final showProfilePrompt = !VendorOnboardingScreen.isComplete(_vendor);
        final List<Widget> tabs = [
          VendorScheduleScreen(
            vendor: _vendor,
            calendarTab: _VendorHomeTab(
              vendor: _vendor,
              showProfilePrompt: showProfilePrompt,
              onCompleteProfileTap: _openCompleteProfile,
            ),
          ),
          VendorRevenueScreen(
            vendor: _vendor,
            showAppBar: false,
            onCompleteProfileTap: _openCompleteProfile,
          ),
          VendorCheckInScanScreen(vendor: _vendor),
          _StatsTab(
            vendor: _vendor,
            onCompleteProfileTap: _openCompleteProfile,
          ),
          VendorProfileScreen(
            vendor: _vendor,
            onLogout: () => _authService.signOut(),
            onVendorUpdated: _handleVendorUpdated,
          ),
        ];

        return Directionality(
          textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
          child: Theme(
            data: Theme.of(context).copyWith(
              textTheme: isArabic
                  ? Theme.of(context).textTheme.apply(fontFamily: 'Cairo')
                  : Theme.of(context).textTheme,
              primaryTextTheme: isArabic
                  ? Theme.of(context).primaryTextTheme.apply(fontFamily: 'Cairo')
                  : Theme.of(context).primaryTextTheme,
            ),
            child: CupertinoTheme(
              data: CupertinoTheme.of(context).copyWith(
                textTheme: CupertinoTextThemeData(
                  textStyle: TextStyle(fontFamily: isArabic ? 'Cairo' : null),
                ),
              ),
              child: DefaultTextStyle.merge(
                style: TextStyle(fontFamily: isArabic ? 'Cairo' : null),
                child: Scaffold(
                  body: Column(
                    children: [
                      _buildApprovalBanner(context),
                      Expanded(child: tabs[_currentIndex]),
                    ],
                  ),
                  bottomNavigationBar: _buildBottomNav(context),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildApprovalBanner(BuildContext context) {
    final status = (_vendor.vendorAccountStatus ?? '').toLowerCase();
    final isComplete = VendorOnboardingScreen.isComplete(_vendor);
    late final String text;
    late final Color bg;
    late final Color fg;

    if (!isComplete) {
      text = 'Complete your info to get reviewed for approval.';
      bg = const Color(0xFFFFF7E6);
      fg = const Color(0xFF8A5A00);
    } else if (status == 'approved' || status == 'active') {
      if (!_showApprovedBanner) {
        return const SizedBox.shrink();
      }
      text = 'Approved';
      bg = const Color(0xFFE9F9F4);
      fg = const Color(0xFF066A43);
    } else if (status == 'rejected' || status == 'suspended') {
      text = 'Application rejected';
      bg = const Color(0xFFFDECEC);
      fg = const Color(0xFF9F1D1D);
    } else {
      text = 'Profile under review for approval.';
      bg = const Color(0xFFEAF2FF);
      fg = const Color(0xFF174EA6);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: bg,
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Icon(Icons.info_outline, size: 16, color: fg),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (status == 'approved' || status == 'active')
              InkWell(
                onTap: _dismissApprovedBanner,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(2),
                  child: Icon(Icons.close, size: 16, color: fg),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _handleVendorUpdated(AppUser updated) {
    setState(() => _vendor = updated);
    _syncApprovedBannerVisibility();
    widget.onVendorUpdated?.call(updated);
  }

  String _approvedBannerSeenKey(String uid) => 'vendor_approved_banner_seen_$uid';

  bool _isApprovedVendor(AppUser v) {
    final s = (v.vendorAccountStatus ?? '').toLowerCase();
    return s == 'approved' || s == 'active';
  }

  Future<void> _syncApprovedBannerVisibility() async {
    if (!_isApprovedVendor(_vendor)) {
      if (mounted) setState(() => _showApprovedBanner = false);
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool(_approvedBannerSeenKey(_vendor.uid)) ?? false;
    if (!mounted) return;
    setState(() => _showApprovedBanner = !seen);
  }

  Future<void> _dismissApprovedBanner() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_approvedBannerSeenKey(_vendor.uid), true);
    if (!mounted) return;
    setState(() => _showApprovedBanner = false);
  }

  Future<void> _openCompleteProfile() async {
    final current = _vendor;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VendorOnboardingScreen(
          vendor: current,
          onComplete: _handleVendorUpdated,
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = cs.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          top: BorderSide(
            color: isDark ? Colors.transparent : border,
            width: isDark ? 0 : 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Container(
          height: 82,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: _NavItem(
                  iconAsset: 'assets/bookings (1).svg',
                  label: vendorText(context, 'Bookings', 'الحجوزات'),
                  isSelected: _currentIndex == 0,
                  onTap: () => setState(() => _currentIndex = 0),
                ),
              ),
              Expanded(
                child: _NavItem(
                  iconAsset: 'assets/revenue.svg',
                  label: vendorText(context, 'Revenue', 'الإيرادات'),
                  isSelected: _currentIndex == 1,
                  onTap: () => setState(() => _currentIndex = 1),
                ),
              ),
              Expanded(
                child: _CenterScanNavItem(
                  iconAsset: 'assets/scan.svg',
                  isSelected: _currentIndex == 2,
                  onTap: () => setState(() => _currentIndex = 2),
                ),
              ),
              Expanded(
                child: _NavItem(
                  iconAsset: 'assets/stats.svg',
                  label: vendorText(context, 'Stats', 'الإحصائيات'),
                  isSelected: _currentIndex == 3,
                  onTap: () => setState(() => _currentIndex = 3),
                ),
              ),
              Expanded(
                child: _NavItem(
                  iconAsset: 'assets/menu.svg',
                  label: vendorText(context, 'More', 'المزيد'),
                  isSelected: _currentIndex == 4,
                  onTap: () => setState(() => _currentIndex = 4),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CenterScanNavItem extends StatelessWidget {
  final String iconAsset;
  final bool isSelected;
  final VoidCallback onTap;

  const _CenterScanNavItem({
    required this.iconAsset,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(28),
      child: Center(
        child: Container(
          width: 48,
          height: 48,
          decoration: const BoxDecoration(
            color: innGreen,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: SvgPicture.asset(
              iconAsset,
              width: 24,
              height: 24,
              colorFilter:
                  const ColorFilter.mode(Colors.white, BlendMode.srcIn),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final String iconAsset;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.iconAsset,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final inactive = Theme.of(context).colorScheme.onSurface.withOpacity(0.55);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SvgPicture.asset(
              iconAsset,
              width: 24,
              height: 24,
              colorFilter: ColorFilter.mode(
                isSelected ? innGreen : inactive,
                BlendMode.srcIn,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? innGreen : inactive,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsTab extends StatefulWidget {
  final AppUser vendor;
  final VoidCallback onCompleteProfileTap;

  const _StatsTab({
    required this.vendor,
    required this.onCompleteProfileTap,
  });

  @override
  State<_StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<_StatsTab> {
  final PlanService _planService = PlanService();
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _bookings = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  DateTime? _parseDate(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    final dt = DateTime.tryParse(value);
    return dt?.toLocal();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await _planService.getVendorBookings();
      final items = raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (!mounted) return;
      setState(() {
        _bookings = items;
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

  int _todayBookingsCount() {
    final now = DateTime.now();
    return _bookings.where((b) {
      final dt = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
      return dt != null &&
          dt.year == now.year &&
          dt.month == now.month &&
          dt.day == now.day;
    }).length;
  }

  int _checkedInCount() {
    return _bookings.where((b) {
      final v = b['checkedInAt'] ?? b['checked_in_at'];
      return v != null && v.toString().trim().isNotEmpty;
    }).length;
  }

  List<({String label, int value})> _last7DaysSeries() {
    final now = DateTime.now();
    final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day - (6 - i)));
    return days.map((d) {
      final count = _bookings.where((b) {
        final dt = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
        return dt != null &&
            dt.year == d.year &&
            dt.month == d.month &&
            dt.day == d.day;
      }).length;
      final label = '${d.month}/${d.day}';
      return (label: label, value: count);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isProfileComplete = VendorOnboardingScreen.isComplete(widget.vendor);
    final cs = Theme.of(context).colorScheme;

    if (!isProfileComplete) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 35),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    vendorText(context, 'Stats', 'الإحصائيات'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.bar_chart_rounded,
                            size: 56,
                            color: cs.onSurfaceVariant,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            vendorText(
                              context,
                              'Stats functionality will be available after your account setup is completed.',
                              'ستظهر وظائف الإحصائيات بعد إكمال إعداد الحساب.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: cs.onSurfaceVariant,
                              height: 1.45,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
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
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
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
          ),
        ),
      );
    }

    final today = _todayBookingsCount();
    final checkedIn = _checkedInCount();
    final total = _bookings.length;
    final series = _last7DaysSeries();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: innGreen,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 35),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    vendorText(context, 'Stats', 'الإحصائيات'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                if (_loading)
                  const Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: CircularProgressIndicator(color: innGreen),
                    ),
                  )
                else if (_error != null)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Column(
                        children: [
                          Text(
                            vendorText(context, 'Could not load stats.', 'تعذر تحميل الإحصائيات.'),
                            style: TextStyle(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 8),
                          TextButton(onPressed: _load, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _KPICard(
                          icon: Icons.calendar_today_rounded,
                          value: '$today',
                          label: vendorText(context, "Today's Bookings", 'حجوزات اليوم'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _KPICard(
                          icon: Icons.check_circle_outline_rounded,
                          value: '$checkedIn',
                          label: vendorText(context, 'Checked in', 'تم تسجيل الحضور'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _KPICard(
                    icon: Icons.list_alt_rounded,
                    value: '$total',
                    label: vendorText(context, 'Total bookings', 'إجمالي الحجوزات'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    vendorText(context, 'Bookings (last 7 days)', 'الحجوزات (آخر 7 أيام)'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _SimpleBookingsChart(series: series),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SimpleBookingsChart extends StatelessWidget {
  final List<({String label, int value})> series;

  const _SimpleBookingsChart({required this.series});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final maxVal = series.isEmpty
        ? 1
        : series.map((x) => x.value).reduce((a, b) => a > b ? a : b).clamp(1, 9999);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outline.withOpacity(0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final item in series)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${item.value}',
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      height: 90,
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: (item.value / maxVal) * 90,
                        decoration: BoxDecoration(
                          color: innGreen,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.label,
                      style: TextStyle(
                        fontSize: 10,
                        color: cs.onSurfaceVariant,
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

class _VendorHomeTab extends StatefulWidget {
  final AppUser vendor;
  final bool showProfilePrompt;
  final VoidCallback onCompleteProfileTap;

  const _VendorHomeTab({
    required this.vendor,
    required this.showProfilePrompt,
    required this.onCompleteProfileTap,
  });

  @override
  State<_VendorHomeTab> createState() => _VendorHomeTabState();
}

class _VendorHomeTabState extends State<_VendorHomeTab> {
  int _selectedTabIndex = 0; // 0 = Calendar, 1 = Bookings

  @override
  Widget build(BuildContext context) {
    const int notificationCount =
        5; // TODO: Replace with actual notification count
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        top: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 32),
              // Header with app logo and notification
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // App Logo
                    Image.asset(
                      'assets/Partner-Logo.png',
                      width: 120,
                      height: 55,
                      fit: BoxFit.contain,
                      alignment: Alignment.centerLeft,
                    ),
                    const Spacer(),
                    // Notification Icon with Badge
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        IconButton(
                          icon: SvgPicture.asset(
                            'assets/notification.svg',
                            width: 28,
                            height: 28,
                            colorFilter: ColorFilter.mode(
                              Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              BlendMode.srcIn,
                            ),
                          ),
                          onPressed: () {
                            // TODO: Navigate to notifications screen
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('Notifications – coming soon')),
                            );
                          },
                        ),
                        // Notification Badge
                        if (notificationCount > 0)
                          Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 18,
                              ),
                              child: Text(
                                notificationCount > 9
                                    ? '+9'
                                    : notificationCount.toString(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              if (widget.showProfilePrompt) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    vendorText(context, 'Bookings', 'الحجوزات'),
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: cs.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.calendar_month_rounded,
                          size: 56,
                          color: cs.onSurfaceVariant,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          vendorText(
                            context,
                            'Bookings functionality will be available after your account setup is completed.',
                            'ستظهر وظائف الحجوزات بعد إكمال إعداد الحساب.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: cs.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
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
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Text(
                    vendorText(context, 'Calendar', 'التقويم'),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      vendorText(
                        context,
                        'Calendar is available after completing your profile.',
                        'التقويم متاح بعد إكمال الملف.',
                      ),
                      style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
                    ),
                  ),
                ),
              ] else ...[
                // Calendar/Bookings Toggle Tabs
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _ScheduleTab(
                        label: vendorText(context, 'Calendar', 'التقويم'),
                        isSelected: _selectedTabIndex == 0,
                        onTap: () => setState(() => _selectedTabIndex = 0),
                      ),
                      const SizedBox(width: 12),
                      _ScheduleTab(
                        label: vendorText(context, 'Bookings', 'الحجوزات'),
                        isSelected: _selectedTabIndex == 1,
                        onTap: () => setState(() => _selectedTabIndex = 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                // Show Calendar or Bookings based on selection
                if (_selectedTabIndex == 0) ...[
                  // Weekly Calendar with Time Slots
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: _CalendarWithTimeSlots(vendor: widget.vendor),
                  ),
                ] else ...[
                  // Cards moved to Stats tab
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      height: 180,
                      child: Center(
                        child: Text(
                          vendorText(context, 'Open Stats tab for booking cards.',
                              'افتح تبويب الإحصائيات لبطاقات الحجوزات.'),
                          style: TextStyle(
                            fontSize: 14,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _ScheduleTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? innGreen : cs.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : cs.onSurface,
          ),
        ),
      ),
    );
  }
}

class _KPICard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _KPICard({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline.withOpacity(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon and label
          Row(
            children: [
              Icon(icon, color: innGreen, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: cs.onSurface,
            ),
            overflow: TextOverflow.ellipsis,
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}

enum ActivityStatus { upcoming, completed }

class _ActivityCard extends StatelessWidget {
  final String title;
  final String time;
  final int participants;
  final ActivityStatus status;
  final VoidCallback onTap;

  const _ActivityCard({
    required this.title,
    required this.time,
    required this.participants,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isUpcoming = status == ActivityStatus.upcoming;
    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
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
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 16, color: cs.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          time,
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Icon(Icons.people_rounded,
                            size: 16, color: cs.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Text(
                          '$participants',
                          style: TextStyle(
                            fontSize: 13,
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isUpcoming
                      ? innGreen.withOpacity(0.15)
                      : cs.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isUpcoming
                      ? vendorText(context, 'Upcoming', 'قادمة')
                      : vendorText(context, 'Completed', 'مكتملة'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isUpcoming ? innGreen : cs.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded,
                  color: cs.onSurfaceVariant, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}

// Calendar with Time Slots Widget
class _CalendarWithTimeSlots extends StatefulWidget {
  final AppUser vendor;

  const _CalendarWithTimeSlots({required this.vendor});

  @override
  State<_CalendarWithTimeSlots> createState() => _CalendarWithTimeSlotsState();
}

class _CalendarWithTimeSlotsState extends State<_CalendarWithTimeSlots> {
  final PlanService _planService = PlanService();
  int _selectedDayIndex = 0;
  bool _isSlotsExpanded = true;
  bool _loadingBookings = true;
  String? _bookingsError;
  List<Map<String, dynamic>> _vendorBookings = [];

  @override
  void initState() {
    super.initState();
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    if (mounted) {
      setState(() {
        _loadingBookings = true;
        _bookingsError = null;
      });
    }
    try {
      final raw = await _planService.getVendorBookings();
      final items = raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _vendorBookings = items;
        _loadingBookings = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _bookingsError =
            vendorText(context, 'Could not load reserved slots.', 'تعذر تحميل الحجوزات.');
        _loadingBookings = false;
      });
    }
  }

  List<DateTime> _getWeekDays() {
    final today = DateTime.now();
    return List.generate(7, (index) => today.add(Duration(days: index)));
  }

  String _getDayLabel(DateTime date) {
    final now = DateTime.now();
    if (date.year == now.year &&
        date.month == now.month &&
        date.day == now.day) {
      return vendorText(context, 'Today', 'اليوم');
    }
    return VendorLanguageController.isArabic
        ? ['الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت'][date.weekday % 7]
        : ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][date.weekday % 7];
  }

  DateTime? _parseDate(dynamic value) {
    if (value is String) {
      final dt = DateTime.tryParse(value);
      if (dt == null) return null;
      return dt.toLocal();
    }
    return null;
  }

  String _slotLabelFromDate(DateTime dt) {
    final h24 = dt.hour;
    final hour12 = h24 == 0 ? 12 : (h24 > 12 ? h24 - 12 : h24);
    final period = h24 < 12
        ? vendorText(context, 'AM', 'ص')
        : vendorText(context, 'PM', 'م');
    return '$hour12:${dt.minute.toString().padLeft(2, '0')} $period';
  }

  int _slotLabelToMinutes(String label) {
    final parts = label.split(' ');
    if (parts.length != 2) return 0;
    final hm = parts[0].split(':');
    if (hm.length != 2) return 0;
    final h = int.tryParse(hm[0]) ?? 0;
    final m = int.tryParse(hm[1]) ?? 0;
    final period = parts[1].toUpperCase();
    final h24 = (period == 'PM' ? (h % 12) + 12 : (h % 12));
    return h24 * 60 + m;
  }

  DateTime? _slotDateTimeFromLabel(DateTime day, String label) {
    final parts = label.split(' ');
    if (parts.length != 2) return null;
    final hm = parts[0].split(':');
    if (hm.length != 2) return null;
    final h = int.tryParse(hm[0]);
    final m = int.tryParse(hm[1]);
    if (h == null || m == null) return null;
    final period = parts[1].toUpperCase();
    final hour24 = period == 'PM' ? (h % 12) + 12 : (h % 12);
    return DateTime(day.year, day.month, day.day, hour24, m);
  }

  Future<void> _markExternalSlot(DateTime start, DateTime end) async {
    try {
      await _planService.createVendorExternalSlot(
        scheduledStart: start,
        scheduledEnd: end,
      );
      if (!mounted) return;
      await _loadBookings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vendorText(
              context, 'Slot marked as external reserved', 'تم حجز الفترة كخارجي')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vendorText(context, 'Failed to mark slot as external',
              'فشل تعيين الفترة كحجز خارجي')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _removeExternalSlot(String id) async {
    try {
      await _planService.deleteVendorExternalSlot(id);
      if (!mounted) return;
      await _loadBookings();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vendorText(
              context, 'External reservation removed', 'تمت إزالة الحجز الخارجي')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vendorText(context, 'Failed to remove external reservation',
              'فشل إزالة الحجز الخارجي')),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  String _bookingType(Map<String, dynamic> booking) {
    final rawType = (booking['scheduleType'] ?? booking['schedule_type'] ?? 'in')
        .toString()
        .toLowerCase();
    return rawType == 'external' ? 'External' : 'IN';
  }

  bool _bookingCheckedIn(Map<String, dynamic> booking) {
    final v = booking['checkedInAt'] ?? booking['checked_in_at'];
    if (v == null) return false;
    return v.toString().trim().isNotEmpty;
  }

  Map<String, Map<String, dynamic>> _bookingsBySlotForDay(DateTime day) {
    final map = <String, Map<String, dynamic>>{};
    for (final b in _vendorBookings) {
      final start = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
      if (start == null) continue;
      if (start.year != day.year ||
          start.month != day.month ||
          start.day != day.day) {
        continue;
      }
      map[_slotLabelFromDate(start)] = b;
    }
    return map;
  }

  List<String> _timeSlotsForSelectedDay(
      DateTime selectedDate, Iterable<String> bookedLabels) {
    final hours = widget.vendor.operatingHours ?? defaultOperatingHours;
    final slotMinutes = widget.vendor.reservationSlotMinutes ?? 60;
    final baseSlots = timeSlotsForDate(hours, selectedDate,
        slotMinutes: slotMinutes <= 0 ? 60 : slotMinutes);
    final all = <String>{...baseSlots, ...bookedLabels};
    final sorted = all.toList()
      ..sort((a, b) => _slotLabelToMinutes(a).compareTo(_slotLabelToMinutes(b)));
    return sorted;
  }

  String _formatBookingTimeRange(Map<String, dynamic> booking) {
    final start = _parseDate(booking['scheduledStart'] ?? booking['scheduled_start']);
    if (start == null) return '—';
    final end = _parseDate(booking['scheduledEnd'] ?? booking['scheduled_end']);
    final startLabel = _slotLabelFromDate(start);
    if (end == null) return startLabel;
    return '$startLabel - ${_slotLabelFromDate(end)}';
  }

  Color _getSlotColor(Map<String, dynamic>? booking, ColorScheme cs) {
    if (booking == null) {
      return cs.surfaceContainerHighest.withOpacity(0.45);
    }
    if (_bookingType(booking) == 'External') {
      return const Color(0xFFE3137A).withOpacity(0.15);
    }
    if (_bookingCheckedIn(booking)) {
      return innCheckInSuccessGreen.withOpacity(0.28);
    }
    return innGreen.withOpacity(0.15);
  }

  Color _getSlotTextColor(Map<String, dynamic>? booking, ColorScheme cs) {
    if (booking == null) return cs.onSurfaceVariant;
    if (_bookingType(booking) == 'External') return const Color(0xFFE3137A);
    if (_bookingCheckedIn(booking)) return innCheckInSuccessGreen;
    return innGreen;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final weekDays = _getWeekDays();
    final selectedDate = weekDays[_selectedDayIndex];
    final bookingsBySlot = _bookingsBySlotForDay(selectedDate);
    final timeSlots =
        _timeSlotsForSelectedDay(selectedDate, bookingsBySlot.keys);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline.withOpacity(0.18)),
      ),
      child: Column(
        children: [
          // Day selector
          SizedBox(
            height: 70,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 7,
              itemBuilder: (context, index) {
                final date = weekDays[index];
                final isSelected = index == _selectedDayIndex;

                return GestureDetector(
                  onTap: () => setState(() => _selectedDayIndex = index),
                  child: Container(
                    width: 50,
                    margin: const EdgeInsets.only(right: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? innGreen
                          : cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _getDayLabel(date),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${date.day}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? Colors.white
                                : cs.onSurface,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 32),
          // Time slots header with toggle
          GestureDetector(
            onTap: () => setState(() => _isSlotsExpanded = !_isSlotsExpanded),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  vendorText(context, 'Time Slots for Selected Day',
                      'الفترات الزمنية لليوم المحدد'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                if (!_loadingBookings)
                  IconButton(
                    onPressed: _loadBookings,
                    icon: Icon(Icons.refresh_rounded,
                        color: cs.onSurfaceVariant, size: 20),
                    splashRadius: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  ),
                Icon(
                  _isSlotsExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: cs.onSurfaceVariant,
                  size: 24,
                ),
              ],
            ),
          ),
          if (_isSlotsExpanded) ...[
            const SizedBox(height: 16),
            if (_loadingBookings)
              const InnTimeSlotGridSkeleton()
            else if (_bookingsError != null)
              SizedBox(
                height: 140,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _bookingsError!,
                        style: TextStyle(
                            color: cs.onSurfaceVariant,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loadBookings,
                        child: Text(vendorText(context, 'Retry', 'إعادة المحاولة')),
                      ),
                    ],
                  ),
                ),
              )
            else if (timeSlots.isEmpty)
              SizedBox(
                height: 120,
                child: Center(
                  child: Text(
                    vendorText(
                        context, 'No slots for this day.', 'لا توجد فترات لهذا اليوم.'),
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                ),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  childAspectRatio: 1.5,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: timeSlots.length,
                itemBuilder: (context, index) {
                    final timeSlot = timeSlots[index];
                    final booking = bookingsBySlot[timeSlot];
                    final bookingType =
                        booking == null ? null : _bookingType(booking);
                    final slotColor = _getSlotColor(booking, cs);
                    final textColor = _getSlotTextColor(booking, cs);

                    final timeParts = timeSlot.split(' ');
                    final time = timeParts[0];
                    final period = timeParts.length > 1 ? timeParts[1] : '';

                    return GestureDetector(
                      onTap: () {
                        if (booking == null) {
                          final startDt =
                              _slotDateTimeFromLabel(selectedDate, timeSlot);
                          if (startDt == null) return;
                          final slotMinutes =
                              widget.vendor.reservationSlotMinutes ?? 60;
                          final endDt =
                              startDt.add(Duration(minutes: slotMinutes));
                          showDialog(
                            context: context,
                            builder: (ctx) => CupertinoAlertDialog(
                              title: Text(vendorText(
                                  context, 'Reserve Externally', 'حجز خارجي')),
                              content: Text(
                                  vendorText(
                                context,
                                'Mark $timeSlot as externally reserved? It will be hidden from user reservations.',
                                'تعيين $timeSlot كحجز خارجي؟ سيتم إخفاؤه من حجوزات المستخدمين.',
                              )),
                              actions: [
                                CupertinoDialogAction(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(vendorText(context, 'Cancel', 'إلغاء')),
                                ),
                                CupertinoDialogAction(
                                  isDefaultAction: true,
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _markExternalSlot(startDt, endDt);
                                  },
                                  child: Text(vendorText(
                                      context, 'Mark External', 'تعيين كخارجي')),
                                ),
                              ],
                            ),
                          );
                          return;
                        }
                        if (bookingType == 'External') {
                          final externalId =
                              (booking['id'] ?? booking['bookingId'] ?? '')
                                  .toString();
                          if (externalId.isEmpty) return;
                          showDialog(
                            context: context,
                            builder: (ctx) => CupertinoAlertDialog(
                              title: Text(vendorText(
                                  context, 'Mark as Available', 'تعيين كمتاح')),
                              content: Text(
                                  vendorText(
                                context,
                                'Remove external reservation for $timeSlot and make it available?',
                                'إزالة الحجز الخارجي للفترة $timeSlot وجعلها متاحة؟',
                              )),
                              actions: [
                                CupertinoDialogAction(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: Text(vendorText(context, 'Cancel', 'إلغاء')),
                                ),
                                CupertinoDialogAction(
                                  isDefaultAction: true,
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _removeExternalSlot(externalId);
                                  },
                                  child: Text(vendorText(
                                      context, 'Mark Available', 'تعيين كمتاح')),
                                ),
                              ],
                            ),
                          );
                          return;
                        }
                        final startDt = _parseDate(
                                booking['scheduledStart'] ??
                                    booking['scheduled_start']) ??
                            selectedDate;
                        final bid = (booking['id'] ?? '').toString();
                        showVendorReservationInfoModal(
                          context: context,
                          customerName: (booking['guestName'] ??
                                  booking['guest_name'] ??
                                  'Guest')
                              .toString(),
                          guestPhotoUrl: (booking['guestProfilePhotoUrl'] ??
                                  booking['guest_profile_photo_url'])
                              ?.toString(),
                          date: startDt,
                          time: _formatBookingTimeRange(booking),
                          guests: 1,
                          bookingId: (bookingType == 'External' || bid.isEmpty)
                              ? null
                              : bid,
                          checkedInInitially: _bookingCheckedIn(booking),
                          onMarkedCheckedIn: _loadBookings,
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: slotColor,
                          borderRadius: BorderRadius.circular(8),
                          border: bookingType == null
                              ? Border.all(
                                  color: cs.outline.withOpacity(0.35),
                                  width: 1.5)
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              time,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: textColor,
                              ),
                            ),
                            Text(
                              period,
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: textColor.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
            const SizedBox(height: 16),
            // Legend
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                _LegendItem(
                    color: innGreen.withOpacity(0.15),
                    label: vendorText(context, 'IN', 'داخل IN'),
                    borderColor: null),
                const SizedBox(width: 16),
                _LegendItem(
                    color: const Color(0xFFE3137A).withOpacity(0.15),
                    label: vendorText(context, 'External', 'خارجي'),
                    borderColor: null),
                const SizedBox(width: 16),
                _LegendItem(
                    color: cs.surfaceContainerHighest,
                    label: vendorText(context, 'Available', 'متاح'),
                    borderColor: cs.outline.withOpacity(0.4)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;
  final Color? borderColor;

  const _LegendItem(
      {required this.color, required this.label, this.borderColor});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
            border: borderColor != null
                ? Border.all(color: borderColor!, width: 1.5)
                : null,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
