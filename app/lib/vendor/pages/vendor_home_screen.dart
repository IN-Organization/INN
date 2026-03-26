import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/models/user_model.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_schedule_screen.dart';
import 'package:app/vendor/pages/vendor_profile_screen.dart';
import 'package:app/widgets/inn_skeleton.dart';

class VendorHomeScreen extends StatefulWidget {
  final AppUser vendor;

  const VendorHomeScreen({Key? key, required this.vendor}) : super(key: key);

  @override
  State<VendorHomeScreen> createState() => _VendorHomeScreenState();
}

class _VendorHomeScreenState extends State<VendorHomeScreen> {
  int _currentIndex = 0;
  final AuthService _authService = AuthService();
  late AppUser _vendor;

  @override
  void initState() {
    super.initState();
    _vendor = widget.vendor;
  }

  @override
  void didUpdateWidget(covariant VendorHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.vendor.uid != oldWidget.vendor.uid) _vendor = widget.vendor;
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = [
      VendorScheduleScreen(
        vendor: widget.vendor,
        calendarTab: _VendorHomeTab(vendor: widget.vendor),
      ),
      _ScanTab(vendor: widget.vendor),
      VendorProfileScreen(
        vendor: _vendor,
        onLogout: () => _authService.signOut(),
        onVendorUpdated: (updated) => setState(() => _vendor = updated),
      ),
    ];

    return Scaffold(
      body: tabs[_currentIndex],
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final border = cs.outlineVariant;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(
            color: border,
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        child: Container(
          height: 65,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.calendar_today_rounded,
                label: 'Bookings',
                isSelected: _currentIndex == 0,
                onTap: () => setState(() => _currentIndex = 0),
              ),
              _NavItem(
                icon: Icons.qr_code_scanner_rounded,
                label: 'Scan',
                isSelected: _currentIndex == 1,
                onTap: () => setState(() => _currentIndex = 1),
              ),
              _NavItem(
                icon: Icons.more_horiz_rounded,
                label: 'More',
                isSelected: _currentIndex == 2,
                onTap: () => setState(() => _currentIndex = 2),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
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
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? innGreen : inactive,
            ),
            const SizedBox(height: 2),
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

class _ScanTab extends StatelessWidget {
  final AppUser vendor;

  const _ScanTab({required this.vendor});

  @override
  Widget build(BuildContext context) {
    final textColor = Theme.of(context).colorScheme.onSurface;
    final sub = Theme.of(context).colorScheme.onSurface.withOpacity(0.65);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.qr_code_scanner_rounded,
                size: 120,
                color: innGreen,
              ),
              const SizedBox(height: 24),
              Text(
                'QR Code Scanner',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Coming Soon',
                style: TextStyle(
                  fontSize: 16,
                  color: sub,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VendorHomeTab extends StatefulWidget {
  final AppUser vendor;

  const _VendorHomeTab({required this.vendor});

  @override
  State<_VendorHomeTab> createState() => _VendorHomeTabState();
}

class _VendorHomeTabState extends State<_VendorHomeTab> {
  int _selectedTabIndex = 0; // 0 = Calendar, 1 = Bookings

  @override
  Widget build(BuildContext context) {
    final int notificationCount =
        5; // TODO: Replace with actual notification count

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
                            colorFilter: const ColorFilter.mode(
                              Color(0xFF8B8B8B),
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
              // KPI cards
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: _KPICard(
                        icon: Icons.calendar_today_rounded,
                        value: '12',
                        label: "Today's Bookings",
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KPICard(
                        icon: Icons.people_rounded,
                        value: '45',
                        label: 'Total Guests',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Calendar/Bookings Toggle Tabs
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _ScheduleTab(
                      label: 'Calendar',
                      isSelected: _selectedTabIndex == 0,
                      onTap: () => setState(() => _selectedTabIndex = 0),
                    ),
                    const SizedBox(width: 12),
                    _ScheduleTab(
                      label: 'Bookings',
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
                // Today's Bookings
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Today's Bookings",
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _ActivityCard(
                        title: 'Lunch Special',
                        time: '12:30 PM',
                        participants: 4,
                        status: ActivityStatus.upcoming,
                        onTap: () => showVendorReservationInfoModal(
                          context: context,
                          customerName: 'Sarah Johnson',
                          email: 'sarah.j@email.com',
                          plan: 'Lunch Special',
                          date: DateTime.now(),
                          time: '12:30 PM',
                          guests: 4,
                          attendanceStatus: 'Confirmed',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ActivityCard(
                        title: 'Dinner Reservation',
                        time: '7:00 PM',
                        participants: 2,
                        status: ActivityStatus.upcoming,
                        onTap: () => showVendorReservationInfoModal(
                          context: context,
                          customerName: 'Mike Chen',
                          email: 'mike.chen@email.com',
                          plan: 'Dinner Reservation',
                          date: DateTime.now(),
                          time: '7:00 PM',
                          guests: 2,
                          attendanceStatus: 'Confirmed',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ActivityCard(
                        title: 'Happy Hour',
                        time: '5:30 PM',
                        participants: 6,
                        status: ActivityStatus.upcoming,
                        onTap: () => showVendorReservationInfoModal(
                          context: context,
                          customerName: 'Alex Rivera',
                          email: 'alex.r@email.com',
                          plan: 'Happy Hour',
                          date: DateTime.now(),
                          time: '5:30 PM',
                          guests: 6,
                          attendanceStatus: 'Confirmed',
                        ),
                      ),
                      const SizedBox(height: 12),
                      _ActivityCard(
                        title: 'Breakfast Meeting',
                        time: '9:00 AM',
                        participants: 3,
                        status: ActivityStatus.completed,
                        onTap: () => showVendorReservationInfoModal(
                          context: context,
                          customerName: 'Jordan Lee',
                          email: 'jordan.lee@email.com',
                          plan: 'Breakfast Meeting',
                          date: DateTime.now(),
                          time: '9:00 AM',
                          guests: 3,
                          attendanceStatus: 'Completed',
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
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? innGreen : Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.grey.shade700,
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
                    color: Colors.grey.shade600,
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
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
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
    final isUpcoming = status == ActivityStatus.upcoming;
    return Material(
      color: Colors.white,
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
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.access_time_rounded,
                            size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 6),
                        Text(
                          time,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Icon(Icons.people_rounded,
                            size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 6),
                        Text(
                          '$participants',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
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
                      : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isUpcoming ? 'Upcoming' : 'Completed',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isUpcoming ? innGreen : Colors.grey.shade700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded,
                  color: Colors.grey.shade500, size: 24),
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
        _bookingsError = 'Could not load reserved slots.';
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
      return 'Today';
    }
    return ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'][date.weekday % 7];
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
    final period = h24 < 12 ? 'AM' : 'PM';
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
        const SnackBar(
          content: Text('Slot marked as external reserved'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Failed to mark slot as external'),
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
        const SnackBar(
          content: Text('External reservation removed'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: innGreen,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Failed to remove external reservation'),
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

  Color _getSlotColor(String? bookingType) {
    if (bookingType == null) return Colors.white;
    if (bookingType == 'IN') return innGreen.withOpacity(0.15);
    if (bookingType == 'External') return Color(0xFFE3137A).withOpacity(0.15);
    return Colors.white;
  }

  Color _getSlotTextColor(String? bookingType) {
    if (bookingType == null) return Colors.grey.shade700;
    if (bookingType == 'IN') return innGreen;
    if (bookingType == 'External') return Color(0xFFE3137A);
    return Colors.grey.shade700;
  }

  @override
  Widget build(BuildContext context) {
    final weekDays = _getWeekDays();
    final selectedDate = weekDays[_selectedDayIndex];
    final bookingsBySlot = _bookingsBySlotForDay(selectedDate);
    final timeSlots =
        _timeSlotsForSelectedDay(selectedDate, bookingsBySlot.keys);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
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
                      color: isSelected ? innGreen : Colors.grey.shade100,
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
                                : Colors.grey.shade600,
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
                                : Colors.grey.shade800,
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
                  'Time Slots for Selected Day',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Colors.grey.shade800,
                  ),
                ),
                if (!_loadingBookings)
                  IconButton(
                    onPressed: _loadBookings,
                    icon: Icon(Icons.refresh_rounded,
                        color: Colors.grey.shade700, size: 20),
                    splashRadius: 20,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  ),
                Icon(
                  _isSlotsExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                  color: Colors.grey.shade700,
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
                            color: Colors.grey.shade700,
                            fontSize: 13,
                            fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _loadBookings,
                        child: const Text('Retry'),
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
                    'No slots for this day.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                ),
              )
            else
              SizedBox(
                height: 400,
                child: GridView.builder(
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
                    final slotColor = _getSlotColor(bookingType);
                    final textColor = _getSlotTextColor(bookingType);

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
                              title: const Text('Reserve Externally'),
                              content: Text(
                                  'Mark $timeSlot as externally reserved? It will be hidden from user reservations.'),
                              actions: [
                                CupertinoDialogAction(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancel'),
                                ),
                                CupertinoDialogAction(
                                  isDefaultAction: true,
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _markExternalSlot(startDt, endDt);
                                  },
                                  child: const Text('Mark External'),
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
                              title: const Text('Mark as Available'),
                              content: Text(
                                  'Remove external reservation for $timeSlot and make it available?'),
                              actions: [
                                CupertinoDialogAction(
                                  onPressed: () => Navigator.pop(ctx),
                                  child: const Text('Cancel'),
                                ),
                                CupertinoDialogAction(
                                  isDefaultAction: true,
                                  onPressed: () async {
                                    Navigator.pop(ctx);
                                    await _removeExternalSlot(externalId);
                                  },
                                  child: const Text('Mark Available'),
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
                        final status = (booking['bookingStatus'] ??
                                booking['booking_status'] ??
                                'confirmed')
                            .toString();
                        showVendorReservationInfoModal(
                          context: context,
                          customerName: (booking['guestName'] ??
                                  booking['guest_name'] ??
                                  'Guest')
                              .toString(),
                          email:
                              (booking['guestEmail'] ?? booking['guest_email'] ?? '')
                                  .toString(),
                          plan: (booking['planTitle'] ??
                                  booking['plan_title'] ??
                                  booking['activityName'] ??
                                  booking['activity_name'] ??
                                  'Reservation')
                              .toString(),
                          date: startDt,
                          time: _formatBookingTimeRange(booking),
                          guests: 1,
                          attendanceStatus: status,
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: slotColor,
                          borderRadius: BorderRadius.circular(8),
                          border: bookingType == null
                              ? Border.all(
                                  color: Colors.grey.shade100, width: 1.5)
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
              ),
            const SizedBox(height: 2),
            // Legend
            Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                _LegendItem(
                    color: innGreen.withOpacity(0.15),
                    label: 'IN',
                    borderColor: null),
                const SizedBox(width: 16),
                _LegendItem(
                    color: Color(0xFFE3137A).withOpacity(0.15),
                    label: 'External',
                    borderColor: null),
                const SizedBox(width: 16),
                _LegendItem(
                    color: Colors.white,
                    label: 'Available',
                    borderColor: Colors.grey.shade100),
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
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
}
