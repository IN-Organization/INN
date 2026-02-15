import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:intl/intl.dart';

class VendorScheduleScreen extends StatefulWidget {
  final AppUser vendor;

  const VendorScheduleScreen({Key? key, required this.vendor}) : super(key: key);

  @override
  State<VendorScheduleScreen> createState() => _VendorScheduleScreenState();
}

class _VendorScheduleScreenState extends State<VendorScheduleScreen> {
  int _selectedTabIndex = 0; // 0 = Calendar, 1 = Bookings
  DateTime _currentMonth = DateTime(2026, 2, 1);
  DateTime _selectedDate = DateTime(2026, 2, 14);

  // Sample dot indicators per day: IN (green), External (orange), Full (grey), Blocked (red)
  final Map<int, List<ScheduleDotType>> _dotsByDay = {
    14: [ScheduleDotType.in_, ScheduleDotType.in_],
    15: [ScheduleDotType.in_, ScheduleDotType.in_],
    16: [ScheduleDotType.in_, ScheduleDotType.in_],
    17: [ScheduleDotType.blocked],
  };

  String get _monthYearLabel => DateFormat('MMMM yyyy').format(_currentMonth);
  String get _bookingsDateLabel => DateFormat('d MMM').format(_selectedDate);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Schedule',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: Colors.grey.shade800,
                ),
              ),
            ),
            const SizedBox(height: 20),
            // Tab bar: Calendar | Bookings
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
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
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                child: _selectedTabIndex == 0
                    ? _buildCalendarTab()
                    : _buildBookingsTab(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildMonthNavigation(),
        const SizedBox(height: 20),
        _buildCalendarGrid(),
        const SizedBox(height: 20),
        _buildLegend(),
        const SizedBox(height: 28),
        _buildBookingsForDateSection(),
      ],
    );
  }

  Widget _buildBookingsTab() {
    return _buildBookingsForDateSection();
  }

  Widget _buildMonthNavigation() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () {
            setState(() {
              _currentMonth = DateTime(
                _currentMonth.year,
                _currentMonth.month - 1,
                1,
              );
            });
          },
          icon: Icon(Icons.chevron_left_rounded, color: Colors.grey.shade700, size: 28),
        ),
        const SizedBox(width: 16),
        Text(
          _monthYearLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Colors.grey.shade800,
          ),
        ),
        const SizedBox(width: 16),
        IconButton(
          onPressed: () {
            setState(() {
              _currentMonth = DateTime(
                _currentMonth.year,
                _currentMonth.month + 1,
                1,
              );
            });
          },
          icon: Icon(Icons.chevron_right_rounded, color: Colors.grey.shade700, size: 28),
        ),
      ],
    );
  }

  Widget _buildCalendarGrid() {
    const weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final first = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final daysInMonth = DateUtils.getDaysInMonth(_currentMonth.year, _currentMonth.month);
    final startWeekday = first.weekday % 7; // Sun=0
    final leadingEmpty = startWeekday;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = (totalCells / 7).ceil();

    return Container(
      padding: const EdgeInsets.all(16),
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
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: weekdays
                .map((d) => SizedBox(
                      width: 36,
                      child: Text(
                        d,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          ...List.generate(rows, (row) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: List.generate(7, (col) {
                  final cellIndex = row * 7 + col;
                  if (cellIndex < leadingEmpty) {
                    return const SizedBox(width: 36, height: 46);
                  }
                  final day = cellIndex - leadingEmpty + 1;
                  if (day > daysInMonth) {
                    return const SizedBox(width: 36, height: 46);
                  }
                  final date = DateTime(_currentMonth.year, _currentMonth.month, day);
                  final isSelected = _selectedDate.year == date.year &&
                      _selectedDate.month == date.month &&
                      _selectedDate.day == date.day;
                  final dots = _dotsByDay[day] ?? [];
                  return _CalendarDayCell(
                    day: day,
                    isSelected: isSelected,
                    dots: dots,
                    onTap: () => setState(() => _selectedDate = date),
                  );
                }),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildLegend() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _LegendItem(color: innGreen, label: 'IN'),
        const SizedBox(width: 16),
        _LegendItem(color: Colors.orange, label: 'External'),
        const SizedBox(width: 16),
        _LegendItem(color: Colors.grey, label: 'Full'),
        const SizedBox(width: 16),
        _LegendItem(color: Colors.red, label: 'Blocked'),
      ],
    );
  }

  Widget _buildBookingsForDateSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Bookings for $_bookingsDateLabel',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                ),
              ),
            ),
            Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey.shade600, size: 28),
          ],
        ),
        const SizedBox(height: 16),
        _ScheduleBookingCard(
          time: '12:30 PM',
          title: 'Lunch Special',
          guests: 4,
          status: 'Upcoming',
          onTap: () => _showReservationInfo(
            context,
            customerName: 'Sarah Johnson',
            email: 'sarah.j@email.com',
            plan: 'Lunch Special',
            date: _selectedDate,
            time: '12:30 PM',
            guests: 4,
            attendanceStatus: 'Confirmed',
          ),
        ),
        const SizedBox(height: 12),
        _ScheduleBookingCard(
          time: '7:00 PM',
          title: 'Dinner Reservation',
          guests: 2,
          status: 'Upcoming',
          onTap: () => _showReservationInfo(
            context,
            customerName: 'Mike Chen',
            email: 'mike.chen@email.com',
            plan: 'Dinner Reservation',
            date: _selectedDate,
            time: '7:00 PM',
            guests: 2,
            attendanceStatus: 'Confirmed',
          ),
        ),
      ],
    );
  }

  void _showReservationInfo(
    BuildContext context, {
    required String customerName,
    required String email,
    required String plan,
    required DateTime date,
    required String time,
    required int guests,
    required String attendanceStatus,
  }) {
    showVendorReservationInfoModal(
      context: context,
      customerName: customerName,
      email: email,
      plan: plan,
      date: date,
      time: time,
      guests: guests,
      attendanceStatus: attendanceStatus,
    );
  }
}

enum ScheduleDotType { in_, external, full, blocked }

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
    return Material(
      color: isSelected ? innGreen : Colors.grey.shade200,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  final int day;
  final bool isSelected;
  final List<ScheduleDotType> dots;
  final VoidCallback onTap;

  const _CalendarDayCell({
    required this.day,
    required this.isSelected,
    required this.dots,
    required this.onTap,
  });

  Color _dotColor(ScheduleDotType t) {
    switch (t) {
      case ScheduleDotType.in_:
        return innGreen;
      case ScheduleDotType.external:
        return Colors.orange;
      case ScheduleDotType.full:
        return Colors.grey;
      case ScheduleDotType.blocked:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 36,
        height: 46,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: isSelected
                  ? BoxDecoration(
                      color: innGreen,
                      shape: BoxShape.circle,
                      border: Border.all(color: innGreen, width: 1),
                    )
                  : null,
              child: Center(
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : Colors.grey.shade800,
                  ),
                ),
              ),
            ),
            if (dots.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: dots.take(3).map((d) {
                  return Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      color: _dotColor(d),
                      shape: BoxShape.circle,
                    ),
                  );
                }).toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade700,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _ScheduleBookingCard extends StatelessWidget {
  final String time;
  final String title;
  final int guests;
  final String status;
  final VoidCallback onTap;

  const _ScheduleBookingCard({
    required this.time,
    required this.title,
    required this.guests,
    required this.status,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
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
                          '$guests',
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
                  color: innGreen.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: innGreen,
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

/// Shows the Reservation Info bottom sheet when a booking is tapped. Reusable from Schedule and Home.
void showVendorReservationInfoModal({
  required BuildContext context,
  required String customerName,
  required String email,
  required String plan,
  required DateTime date,
  required String time,
  required int guests,
  required String attendanceStatus,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ReservationInfoModal(
      customerName: customerName,
      email: email,
      plan: plan,
      date: date,
      time: time,
      guests: guests,
      attendanceStatus: attendanceStatus,
      onClose: () => Navigator.pop(ctx),
      onMarkCheckedIn: () {
        Navigator.pop(ctx);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marked as Checked In')),
        );
      },
      onMarkNoShow: () {
        Navigator.pop(ctx);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Marked as No Show')),
        );
      },
    ),
  );
}

/// Modal shown when tapping a booking. Displays reservation details and actions.
class ReservationInfoModal extends StatelessWidget {
  final String customerName;
  final String email;
  final String plan;
  final DateTime date;
  final String time;
  final int guests;
  final String attendanceStatus;
  final VoidCallback onClose;
  final VoidCallback onMarkCheckedIn;
  final VoidCallback onMarkNoShow;

  const ReservationInfoModal({
    Key? key,
    required this.customerName,
    required this.email,
    required this.plan,
    required this.date,
    required this.time,
    required this.guests,
    required this.attendanceStatus,
    required this.onClose,
    required this.onMarkCheckedIn,
    required this.onMarkNoShow,
  }) : super(key: key);

  String get _dateTimeLabel =>
      '${DateFormat('MMM d, yyyy').format(date)} at $time';

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: 24 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Title + close
          Row(
            children: [
              Text(
                'Reservation Info',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.grey.shade800,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onClose,
                icon: Icon(Icons.close, color: Colors.grey.shade700, size: 24),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              ),
            ],
          ),
          const SizedBox(height: 20),
          // Customer: small label + icon, then name large
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: innGreen.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    customerName.isNotEmpty ? customerName[0].toUpperCase() : '?',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: innGreen,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                customerName,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            customerName,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.black87,
            ),
          ),
          const SizedBox(height: 20),
          // Details: Plan, Date & Time, Guests, Email
          _DetailRow(label: 'Plan', value: plan),
          const SizedBox(height: 10),
          _DetailRow(label: 'Date & Time', value: _dateTimeLabel),
          const SizedBox(height: 10),
          _DetailRow(label: 'Guests', value: '$guests people'),
          const SizedBox(height: 10),
          _DetailRow(label: 'Email', value: email),
          const SizedBox(height: 24),
          // Attendance Status
          Text(
            'Attendance Status',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFE3F2FD),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              attendanceStatus,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF1976D2),
              ),
            ),
          ),
          const SizedBox(height: 28),
          // Mark as Checked In
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: onMarkCheckedIn,
              style: ElevatedButton.styleFrom(
                backgroundColor: innGreen,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Mark as Checked In',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Mark as No Show
          SizedBox(
            height: 52,
            child: OutlinedButton(
              onPressed: onMarkNoShow,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade700,
                side: BorderSide(color: Colors.red.shade300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'Mark as No Show',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 90,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
        ),
      ],
    );
  }
}
