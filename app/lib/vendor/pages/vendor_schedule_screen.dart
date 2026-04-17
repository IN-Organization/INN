import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/services/plan_service.dart';
import 'package:app/vendor/vendor_language_controller.dart';
import 'package:intl/intl.dart';

class VendorScheduleScreen extends StatefulWidget {
  final AppUser vendor;

  /// When set, the Calendar tab shows this widget (e.g. old vendor home UI) instead of the API calendar.
  final Widget? calendarTab;

  const VendorScheduleScreen({super.key, required this.vendor, this.calendarTab});

  @override
  State<VendorScheduleScreen> createState() => _VendorScheduleScreenState();
}

class _VendorScheduleScreenState extends State<VendorScheduleScreen> {
  int _selectedTabIndex = 0; // 0 = Calendar, 1 = Bookings
  late DateTime _currentMonth;
  late DateTime _selectedDate;
  List<Map<String, dynamic>> _bookings = [];
  bool _loading = true;
  String? _error;

  final PlanService _planService = PlanService();

  String get _monthYearLabel => DateFormat('MMMM yyyy').format(_currentMonth);
  String get _bookingsDateLabel => DateFormat('d MMM').format(_selectedDate);

  /// Dots per day of month for current calendar month (from API bookings).
  Map<int, List<ScheduleDotType>> get _dotsByDay {
    final map = <int, List<ScheduleDotType>>{};
    for (final b in _bookings) {
      final dt = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
      if (dt != null &&
          dt.year == _currentMonth.year &&
          dt.month == _currentMonth.month) {
        final rawType = (b['scheduleType'] ?? b['schedule_type'] ?? 'in')
            .toString()
            .toLowerCase();
        final ScheduleDotType dotType;
        if (rawType == 'external') {
          dotType = ScheduleDotType.external;
        } else if (_bookingCheckedIn(b)) {
          dotType = ScheduleDotType.checkedIn;
        } else {
          dotType = ScheduleDotType.inPending;
        }
        map.putIfAbsent(dt.day, () => []).add(dotType);
      }
    }
    return map;
  }

  static bool _bookingCheckedIn(Map<String, dynamic> b) {
    final v = b['checkedInAt'] ?? b['checked_in_at'];
    if (v == null) return false;
    return v.toString().trim().isNotEmpty;
  }

  static DateTime? _parseDate(dynamic v) {
    if (v == null) return null;
    if (v is String) {
      final dt = DateTime.tryParse(v);
      if (dt == null) return null;
      return dt.toLocal();
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _currentMonth = DateTime(now.year, now.month, 1);
    _selectedDate = now;
    _loadBookings();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _planService.getVendorBookings();
      final maps =
          list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (mounted) {
        setState(() {
          _bookings = maps;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // When calendarTab is provided, show it directly without header/tabs
    if (widget.calendarTab != null) {
      return widget.calendarTab!;
    }

    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Schedule',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 20),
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
              child: _selectedTabIndex == 0
                  ? (_loading
                      ? const Center(
                          child: CircularProgressIndicator(color: innGreen),
                        )
                      : _error != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Could not load bookings.',
                                      style: TextStyle(
                                        color: cs.onSurfaceVariant,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    TextButton(
                                      onPressed: _loadBookings,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadBookings,
                              color: innGreen,
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(20, 0, 20, 24),
                                child: _buildCalendarTab(),
                              ),
                            ))
                  : (_loading
                      ? const Center(
                          child: CircularProgressIndicator(color: innGreen),
                        )
                      : _error != null
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Could not load bookings.',
                                      style: TextStyle(
                                        color: cs.onSurfaceVariant,
                                      ),
                                      textAlign: TextAlign.center,
                                    ),
                                    const SizedBox(height: 12),
                                    TextButton(
                                      onPressed: _loadBookings,
                                      child: const Text('Retry'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              onRefresh: _loadBookings,
                              color: innGreen,
                              child: SingleChildScrollView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(20, 0, 20, 24),
                                child: _buildBookingsTab(),
                              ),
                            )),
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

  List<Map<String, dynamic>> _bookingsForDate(DateTime date) {
    return _bookings.where((b) {
      final dt = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
      return dt != null &&
          dt.year == date.year &&
          dt.month == date.month &&
          dt.day == date.day;
    }).toList();
  }

  static String _formatBookingTime(Map<String, dynamic> b) {
    final start = b['scheduledStart'] ?? b['scheduled_start'];
    final startDt =
        _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
    if (startDt == null) return start.toString();
    final timeStr = DateFormat('h:mm a').format(startDt);
    final endDt = _parseDate(b['scheduledEnd'] ?? b['scheduled_end']);
    if (endDt != null) {
      return '$timeStr – ${DateFormat('h:mm a').format(endDt)}';
    }
    return timeStr;
  }

  static String _guestName(Map<String, dynamic> b) =>
      b['guestName']?.toString() ?? b['guest_name']?.toString() ?? 'Guest';
  static String _activityName(Map<String, dynamic> b) =>
      b['activityName']?.toString() ??
      b['activity_name']?.toString() ??
      'Activity';
  static String _bookingStatus(Map<String, dynamic> b) {
    if (_bookingCheckedIn(b)) return 'Checked in';
    return b['bookingStatus']?.toString() ??
        b['booking_status']?.toString() ??
        'Confirmed';
  }

  Widget _buildBookingsTab() {
    final cs = Theme.of(context).colorScheme;
    if (_bookings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No bookings yet.',
            style: TextStyle(color: cs.onSurfaceVariant),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'All bookings',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 16),
        ..._bookings.map((b) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildBookingCard(b),
            )),
      ],
    );
  }

  Widget _buildMonthNavigation() {
    final cs = Theme.of(context).colorScheme;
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
          icon: Icon(Icons.chevron_left_rounded,
              color: cs.onSurfaceVariant, size: 28),
        ),
        const SizedBox(width: 16),
        Text(
          _monthYearLabel,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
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
          icon: Icon(Icons.chevron_right_rounded,
              color: cs.onSurfaceVariant, size: 28),
        ),
      ],
    );
  }

  Widget _buildCalendarGrid() {
    const weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
    final first = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final daysInMonth =
        DateUtils.getDaysInMonth(_currentMonth.year, _currentMonth.month);
    final startWeekday = first.weekday % 7; // Sun=0
    final leadingEmpty = startWeekday;
    final totalCells = leadingEmpty + daysInMonth;
    final rows = (totalCells / 7).ceil();
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outline.withOpacity(0.18)),
        boxShadow: isLight
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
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
                          color: cs.onSurfaceVariant,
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
                  final date =
                      DateTime(_currentMonth.year, _currentMonth.month, day);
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
        const _LegendItem(color: innCheckInSuccessGreen, label: 'Checked in'),
        const SizedBox(width: 12),
        _LegendItem(color: Colors.amber.shade700, label: 'Pending'),
        const SizedBox(width: 12),
        const _LegendItem(color: Colors.orange, label: 'External'),
      ],
    );
  }

  Widget _buildBookingsForDateSection() {
    final cs = Theme.of(context).colorScheme;
    final forDate = _bookingsForDate(_selectedDate);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Bookings for $_bookingsDateLabel',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 16),
        if (forDate.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'No bookings on this day.',
              style: TextStyle(
                fontSize: 14,
                color: cs.onSurfaceVariant,
              ),
            ),
          )
        else
          ...forDate.map((b) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _buildBookingCard(b),
              )),
      ],
    );
  }

  Widget _buildBookingCard(Map<String, dynamic> b) {
    final startDt = _parseDate(b['scheduledStart'] ?? b['scheduled_start']);
    final timeStr = _formatBookingTime(b);
    final activityName = _activityName(b);
    final status = _bookingStatus(b);
    final checkedIn = _bookingCheckedIn(b);
    return _ScheduleBookingCard(
      time: timeStr,
      title: activityName,
      guests: 1,
      status: status,
      isCheckedIn: checkedIn,
      onTap: () {
        final date = startDt ?? _selectedDate;
        final rawType =
            (b['scheduleType'] ?? b['schedule_type'] ?? 'in').toString();
        final isExternal = rawType.toLowerCase() == 'external';
        final bid = (b['id'] ?? '').toString();
        showVendorReservationInfoModal(
          context: context,
          customerName: _guestName(b),
          guestPhotoUrl: (b['guestProfilePhotoUrl'] ?? b['guest_profile_photo_url'])
              ?.toString(),
          date: date,
          time: timeStr,
          guests: 1,
          bookingId: (!isExternal && bid.isNotEmpty) ? bid : null,
          checkedInInitially: checkedIn,
          onMarkedCheckedIn: _loadBookings,
        );
      },
    );
  }
}

enum ScheduleDotType { inPending, checkedIn, external }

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
    return Material(
      color: isSelected ? innGreen : cs.surfaceContainerHighest,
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
              color: isSelected ? Colors.white : cs.onSurface,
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
      case ScheduleDotType.inPending:
        return Colors.amber.shade700;
      case ScheduleDotType.checkedIn:
        return innCheckInSuccessGreen;
      case ScheduleDotType.external:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
                    color: isSelected ? Colors.white : cs.onSurface,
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
            color: Theme.of(context).colorScheme.onSurfaceVariant,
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
  final bool isCheckedIn;
  final VoidCallback onTap;

  const _ScheduleBookingCard({
    required this.time,
    required this.title,
    required this.guests,
    required this.status,
    this.isCheckedIn = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    return Material(
      color: cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      shadowColor: Colors.black.withOpacity(isLight ? 0.06 : 0),
      elevation: isLight ? 2 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cs.outline.withOpacity(0.2)),
      ),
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
                          '$guests',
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
                  color: isCheckedIn
                      ? innCheckInSuccessGreen
                      : innGreen.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isCheckedIn
                      ? [
                          BoxShadow(
                            color: innCheckInSuccessGreen.withOpacity(0.35),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isCheckedIn ? Colors.white : innGreen,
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

/// Shows the Reservation Info bottom sheet when a booking is tapped. Reusable from Schedule and Home.
void showVendorReservationInfoModal({
  required BuildContext context,
  required String customerName,
  String? guestPhotoUrl,
  required DateTime date,
  required String time,
  required int guests,
  String? bookingId,
  bool checkedInInitially = false,
  VoidCallback? onMarkedCheckedIn,
}) {
  final planService = PlanService();
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ReservationInfoModal(
      rootContext: context,
      planService: planService,
      bookingId: bookingId,
      customerName: customerName,
      guestPhotoUrl: guestPhotoUrl,
      date: date,
      time: time,
      guests: guests,
      checkedInInitially: checkedInInitially,
      onMarkedCheckedIn: onMarkedCheckedIn,
      onClose: () => Navigator.pop(ctx),
    ),
  );
}

/// Modal shown when tapping a booking. Displays reservation details and actions.
class ReservationInfoModal extends StatefulWidget {
  final BuildContext rootContext;
  final PlanService planService;
  final String? bookingId;
  final String customerName;
  final String? guestPhotoUrl;
  final DateTime date;
  final String time;
  final int guests;
  final bool checkedInInitially;
  final VoidCallback? onMarkedCheckedIn;
  final VoidCallback onClose;

  const ReservationInfoModal({
    super.key,
    required this.rootContext,
    required this.planService,
    this.bookingId,
    required this.customerName,
    this.guestPhotoUrl,
    required this.date,
    required this.time,
    required this.guests,
    this.checkedInInitially = false,
    this.onMarkedCheckedIn,
    required this.onClose,
  });

  @override
  State<ReservationInfoModal> createState() => _ReservationInfoModalState();
}

class _ReservationInfoModalState extends State<ReservationInfoModal> {
  bool _checkInBusy = false;

  String _dateTimeLabel(BuildContext context) {
    final dateStr = DateFormat('MMM d, yyyy').format(widget.date);
    final at = vendorText(context, 'at', 'في');
    return '$dateStr $at ${widget.time}';
  }

  String _displayName(BuildContext context) {
    final t = widget.customerName.trim();
    if (t.isEmpty) {
      return vendorText(context, 'Guest', 'ضيف');
    }
    return t;
  }

  static bool _usablePhotoUrl(String? url) {
    final u = url?.trim() ?? '';
    if (u.isEmpty) return false;
    final lower = u.toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = _displayName(context);
    final initial = name.isNotEmpty
        ? name.characters.first.toUpperCase()
        : '?';
    final photoUrl = widget.guestPhotoUrl?.trim();
    final showPhoto = _usablePhotoUrl(photoUrl);
    final bottomInset = MediaQuery.of(context).padding.bottom;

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
                            'Reservation',
                            'تفاصيل الحجز',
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
                          onTap: widget.onClose,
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
                  const SizedBox(height: 22),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _ReservationGuestAvatar(
                        showPhoto: showPhoto,
                        photoUrl: photoUrl ?? '',
                        initial: initial,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                            color: cs.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: cs.outline.withOpacity(0.22)),
                    ),
                    child: Column(
                      children: [
                        _ReservationInfoDetailRow(
                          icon: Icons.schedule_rounded,
                          label: vendorText(
                            context,
                            'Date & time',
                            'التاريخ والوقت',
                          ),
                          value: _dateTimeLabel(context),
                        ),
                        Divider(height: 1, color: cs.outline.withOpacity(0.2)),
                        _ReservationInfoDetailRow(
                          icon: Icons.people_outline_rounded,
                          label: vendorText(context, 'Guests', 'الضيوف'),
                          value: vendorText(
                            context,
                            widget.guests == 1 ? '1 guest' : '${widget.guests} guests',
                            widget.guests == 1 ? 'ضيف واحد' : '${widget.guests} ضيوف',
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.bookingId != null &&
                      widget.bookingId!.trim().isNotEmpty) ...[
                    const SizedBox(height: 26),
                    SizedBox(
                      height: 52,
                      child: widget.checkedInInitially
                          ? ElevatedButton.icon(
                              onPressed: null,
                              icon: const Icon(
                                Icons.check_circle_rounded,
                                size: 22,
                                color: Colors.white,
                              ),
                              label: Text(
                                vendorText(
                                  context,
                                  'Checked in',
                                  'تم تسجيل الحضور',
                                ),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: innCheckInSuccessGreen,
                                foregroundColor: Colors.white,
                                disabledBackgroundColor: innCheckInSuccessGreen,
                                disabledForegroundColor: Colors.white,
                                elevation: 0,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            )
                          : ElevatedButton.icon(
                              onPressed: _checkInBusy
                                  ? null
                                  : () async {
                                      setState(() => _checkInBusy = true);
                                      try {
                                        await widget.planService
                                            .vendorMarkBookingCheckedIn(
                                                widget.bookingId!.trim());
                                        if (!mounted || !context.mounted) {
                                          return;
                                        }
                                        widget.onMarkedCheckedIn?.call();
                                        Navigator.of(context).pop();
                                        final root = widget.rootContext;
                                        if (root.mounted) {
                                          ScaffoldMessenger.of(root)
                                              .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                vendorText(
                                                  root,
                                                  'Guest checked in',
                                                  'تم تسجيل حضور الضيف',
                                                ),
                                              ),
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        if (!mounted) return;
                                        setState(() => _checkInBusy = false);
                                        if (!context.mounted) return;
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              '${vendorText(context, 'Could not check in', 'تعذر تسجيل الحضور')}: $e',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                              icon: _checkInBusy
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.how_to_reg_outlined,
                                      size: 22,
                                    ),
                              label: Text(
                                vendorText(
                                  context,
                                  'Mark as checked in',
                                  'تسجيل الحضور',
                                ),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: innGreen,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReservationGuestAvatar extends StatelessWidget {
  final bool showPhoto;
  final String photoUrl;
  final String initial;

  const _ReservationGuestAvatar({
    required this.showPhoto,
    required this.photoUrl,
    required this.initial,
  });

  static const double _size = 56;

  @override
  Widget build(BuildContext context) {
    if (showPhoto) {
      return ClipOval(
        child: CachedNetworkImage(
          imageUrl: photoUrl,
          width: _size,
          height: _size,
          fit: BoxFit.cover,
          placeholder: (context, url) => Container(
            width: _size,
            height: _size,
            color: innGreen.withOpacity(0.18),
            alignment: Alignment.center,
            child: const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: innGreen,
              ),
            ),
          ),
          errorWidget: (context, url, error) => _letterFallback(initial),
        ),
      );
    }
    return _letterFallback(initial);
  }

  Widget _letterFallback(String letter) {
    return CircleAvatar(
      radius: _size / 2,
      backgroundColor: innGreen.withOpacity(0.18),
      child: Text(
        letter,
        style: const TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: innGreen,
        ),
      ),
    );
  }
}

class _ReservationInfoDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _ReservationInfoDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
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
}
