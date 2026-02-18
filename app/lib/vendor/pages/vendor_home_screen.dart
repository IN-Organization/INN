import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_schedule_screen.dart';
import 'package:app/vendor/pages/vendor_revenue_screen.dart';
import 'package:app/vendor/pages/vendor_profile_screen.dart';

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
      _VendorHomeTab(vendor: _vendor),
      VendorScheduleScreen(vendor: _vendor),
      VendorRevenueScreen(vendor: _vendor),
      VendorProfileScreen(
        vendor: _vendor,
        onLogout: () => _authService.signOut(),
        onVendorUpdated: (updated) => setState(() => _vendor = updated),
      ),
    ];

    return Scaffold(
      extendBody: true,
      body: tabs[_currentIndex],
      floatingActionButton: _currentIndex == 0
          ? _buildFAB(context)
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _buildFAB(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 72),
      child: Material(
        color: innGreen,
        borderRadius: BorderRadius.circular(16),
        elevation: 4,
        shadowColor: innGreen.withOpacity(0.4),
        child: InkWell(
          onTap: () {
            // TODO: Mark slot reserved flow
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Mark Slot Reserved – coming soon')),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.add, color: Colors.white, size: 24),
                const SizedBox(width: 10),
                Text(
                  'Mark Slot Reserved',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    const double qrButtonSize = 64;
    const double qrButtonHalf = 32;
    const double navBarContentHeight = 68;
    const double translateUp = navBarContentHeight - qrButtonHalf;
    return Material(
      color: Colors.transparent,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomCenter,
        children: [
        Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.12),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: _NavItem(icon: Icons.home_rounded, label: 'Home', isSelected: _currentIndex == 0, onTap: () => setState(() => _currentIndex = 0))),
                  Expanded(child: _NavItem(icon: Icons.calendar_today_rounded, label: 'Schedule', isSelected: _currentIndex == 1, onTap: () => setState(() => _currentIndex = 1))),
                  SizedBox(width: qrButtonSize, height: qrButtonSize),
                  Expanded(child: _NavItem(icon: Icons.attach_money_rounded, label: 'Revenue', isSelected: _currentIndex == 2, onTap: () => setState(() => _currentIndex = 2))),
                  Expanded(child: _NavItem(icon: Icons.person_rounded, label: 'Profile', isSelected: _currentIndex == 3, onTap: () => setState(() => _currentIndex = 3))),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Center(
            child: Transform.translate(
              offset: const Offset(0, -translateUp),
              child: _CenterQRButton(
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('QR code – coming soon')),
                  );
                },
              ),
            ),
          ),
        ),
        ],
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 22, color: isSelected ? innGreen : Colors.grey.shade600),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? innGreen : Colors.grey.shade600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CenterQRButton extends StatelessWidget {
  final VoidCallback onTap;

  const _CenterQRButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 64,
        height: 64,
        decoration: BoxDecoration(
          color: innGreen,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: innGreen.withOpacity(0.4),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: const Icon(Icons.qr_code_rounded, color: Colors.white, size: 32),
      ),
    );
  }
}

class _VendorHomeTab extends StatelessWidget {
  final AppUser vendor;

  const _VendorHomeTab({required this.vendor});

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  String _initials() {
    final name = vendor.vendorDisplayName;
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    if (name.length >= 2) return name.substring(0, 2).toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : 'V';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        top: true,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(0, 0, 0, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Teal header background (no overlap – cards sit below so text is never hidden)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                decoration: BoxDecoration(
                  color: innGreen,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(24),
                    bottomRight: Radius.circular(24),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.9),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            vendor.vendorDisplayName,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.5,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: innGreen.withOpacity(0.85),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24, width: 1),
                      ),
                      child: Center(
                        child: Text(
                          _initials(),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // KPI cards below header (no overlap, no fixed height = no overflow)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 0, 0),
                child: SizedBox(
                  height: 88,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _KPICard(
                        icon: Icons.calendar_today_rounded,
                        value: '12',
                        label: "Today's Bookings",
                      ),
                      const SizedBox(width: 12),
                      _KPICard(
                        icon: Icons.trending_up_rounded,
                        value: '68%',
                        label: 'Capacity Used',
                      ),
                      const SizedBox(width: 12),
                      _KPICard(
                        icon: Icons.people_rounded,
                        value: '45',
                        label: 'Total Guests',
                      ),
                      const SizedBox(width: 12),
                      _KPICard(
                        icon: Icons.star_rounded,
                        value: '4.8',
                        label: 'Rating',
                      ),
                      const SizedBox(width: 20),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Today's Activity
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Today's Activity",
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: Colors.grey.shade800,
                          ),
                        ),
                        GestureDetector(
                          onTap: () {
                            // TODO: View all activity
                          },
                          child: Text(
                            'View All',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: innGreen,
                            ),
                          ),
                        ),
                      ],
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
      width: 150,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon and number side by side (original design)
          Row(
            children: [
              Icon(icon, color: innGreen, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
      shadowColor: Colors.black.withOpacity(0.06),
      elevation: 2,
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
                        Icon(Icons.access_time_rounded, size: 16, color: Colors.grey.shade600),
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
                        Icon(Icons.people_rounded, size: 16, color: Colors.grey.shade600),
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
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isUpcoming ? innGreen.withOpacity(0.15) : Colors.grey.shade300,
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
              Icon(Icons.chevron_right_rounded, color: Colors.grey.shade500, size: 24),
            ],
          ),
        ),
      ),
    );
  }
}
