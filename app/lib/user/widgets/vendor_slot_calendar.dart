import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/vendor/vendor_language_controller.dart'
    show VendorLanguageController, vendorSansFont, vendorText;

DateTime? parseSlotIsoLocal(dynamic value) {
  if (value is! String) return null;
  return DateTime.tryParse(value)?.toLocal();
}

/// Parses a slot label from [timeSlotsForDate] (e.g. "9:30 AM") into a [DateTime] on [day].
DateTime? slotStartFromLabel(DateTime day, String label) {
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

int slotLabelSortKey(String label) {
  final parts = label.split(' ');
  if (parts.length != 2) return 0;
  final hm = parts[0].split(':');
  if (hm.length != 2) return 0;
  final h = int.tryParse(hm[0]) ?? 0;
  final m = int.tryParse(hm[1]) ?? 0;
  final period = parts[1].toUpperCase();
  final h24 = period == 'PM' ? (h % 12) + 12 : (h % 12);
  return h24 * 60 + m;
}

/// Week strip + slot chips from [operatingHours]. When [onSlotSelected] is null, slots are display-only.
class VendorSlotCalendar extends StatefulWidget {
  final Color textColor;
  final Color sub;
  final Map<String, DayHours> operatingHours;
  final int slotMinutes;
  final List<Map<String, dynamic>> reserved;
  final DateTime? selectedSlotDay;
  final String? selectedSlotLabel;
  final void Function(DateTime day, String label)? onSlotSelected;

  const VendorSlotCalendar({
    super.key,
    required this.textColor,
    required this.sub,
    required this.operatingHours,
    required this.slotMinutes,
    required this.reserved,
    this.selectedSlotDay,
    this.selectedSlotLabel,
    this.onSlotSelected,
  });

  @override
  State<VendorSlotCalendar> createState() => _VendorSlotCalendarState();
}

class _VendorSlotCalendarState extends State<VendorSlotCalendar> {
  int _dayIndex = 0;

  bool _sameCalendarDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  void didUpdateWidget(covariant VendorSlotCalendar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final sd = widget.selectedSlotDay;
    if (sd != null) {
      final days = _days;
      final si = days.indexWhere((d) => _sameCalendarDate(d, sd));
      if (si >= 0 && si != _dayIndex) {
        setState(() => _dayIndex = si);
      }
    }
  }

  List<DateTime> get _days {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return List.generate(8, (i) => today.add(Duration(days: i)));
  }

  bool _labelInPast(DateTime day, String label) {
    final slotStart = slotStartFromLabel(day, label);
    if (slotStart == null) return false;
    final sm = widget.slotMinutes <= 0 ? 60 : widget.slotMinutes;
    final slotEnd = slotStart.add(Duration(minutes: sm));
    final now = DateTime.now();
    return !slotEnd.isAfter(now);
  }

  bool _labelBooked(DateTime day, String label) {
    final slotStart = slotStartFromLabel(day, label);
    if (slotStart == null) return false;
    final sm = widget.slotMinutes <= 0 ? 60 : widget.slotMinutes;
    final slotEnd = slotStart.add(Duration(minutes: sm));
    for (final r in widget.reserved) {
      final rs = parseSlotIsoLocal(r['scheduledStart'] ?? r['scheduled_start']);
      if (rs == null) continue;
      if (rs.year != day.year || rs.month != day.month || rs.day != day.day) {
        continue;
      }
      DateTime? re = parseSlotIsoLocal(r['scheduledEnd'] ?? r['scheduled_end']);
      re ??= rs.add(Duration(minutes: sm));
      if (!re.isAfter(rs)) {
        re = rs.add(Duration(minutes: sm));
      }
      if (slotStart.isBefore(re) && slotEnd.isAfter(rs)) return true;
    }
    return false;
  }

  static const List<String> _enWeekdayShort = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> _arWeekdayShort = [
    'الإثنين',
    'الثلاثاء',
    'الأربعاء',
    'الخميس',
    'الجمعة',
    'السبت',
    'الأحد',
  ];

  String _weekdayShort(BuildContext context, DateTime d) {
    final i = d.weekday - 1;
    if (i < 0 || i >= 7) return '';
    return VendorLanguageController.isArabic ? _arWeekdayShort[i] : _enWeekdayShort[i];
  }

  String _dayHeader(BuildContext context, DateTime d) {
    final n = DateTime.now();
    final t = DateTime(n.year, n.month, n.day);
    if (DateTime(d.year, d.month, d.day) == t) {
      return vendorText(context, 'Today', 'اليوم');
    }
    return _weekdayShort(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final sans = vendorSansFont();
    final slotChipFill = Theme.of(context).cardColor;
    final days = _days;
    final idx = _dayIndex.clamp(0, days.length - 1);
    final selectedDay = days[idx];
    final sm = widget.slotMinutes <= 0 ? 60 : widget.slotMinutes;
    final slots = timeSlotsForDate(
      widget.operatingHours,
      selectedDay,
      slotMinutes: sm,
    );
    slots.sort((a, b) => slotLabelSortKey(a).compareTo(slotLabelSortKey(b)));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 72,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            itemBuilder: (context, i) {
              final d = days[i];
              final sel = i == idx;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Material(
                  color: sel ? innGreen : slotChipFill,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _dayIndex = i),
                    child: SizedBox(
                      width: 52,
                      height: 72,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _dayHeader(context, d),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: sel ? Colors.white : widget.sub,
                              fontFamily: sans,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: sel ? Colors.white : widget.textColor,
                              fontFamily: sans,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        if (slots.isEmpty)
          Text(
            vendorText(context, 'Closed on this day.', 'مغلق في هذا اليوم.'),
            style: TextStyle(
              fontSize: 13,
              color: widget.sub,
              fontFamily: sans,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: slots.map((label) {
              final booked = _labelBooked(selectedDay, label);
              final past = _labelInPast(selectedDay, label);
              final dimmed = booked || past;
              final selDay = widget.selectedSlotDay;
              final selLabel = widget.selectedSlotLabel;
              final isChosen = selDay != null &&
                  selLabel != null &&
                  _sameCalendarDate(selectedDay, selDay) &&
                  selLabel == label;
              final tappable = !dimmed && widget.onSlotSelected != null;
              final fill = isChosen ? innGreen : slotChipFill;
              final fg = isChosen ? Colors.white : widget.textColor;
              final chip = Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isChosen ? innGreen : Colors.transparent,
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: fg.withValues(alpha: dimmed ? 0.55 : 1.0),
                    fontFamily: sans,
                  ),
                ),
              );
              return Opacity(
                opacity: dimmed ? 0.4 : 1,
                child: tappable
                    ? Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              widget.onSlotSelected!(selectedDay, label),
                          child: chip,
                        ),
                      )
                    : chip,
              );
            }).toList(),
          ),
      ],
    );
  }
}
