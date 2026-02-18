import 'package:flutter/material.dart';

/// Keys for each day (Monday = 1 in DateTime.weekday).
const List<String> kWeekdayKeys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];

const Map<String, String> kWeekdayLabels = {
  'mon': 'Monday',
  'tue': 'Tuesday',
  'wed': 'Wednesday',
  'thu': 'Thursday',
  'fri': 'Friday',
  'sat': 'Saturday',
  'sun': 'Sunday',
};

/// One day's operating hours: open/closed and optional open/close times.
class DayHours {
  final bool isOpen;
  final String? openTime;  // "HH:mm" e.g. "08:00"
  final String? closeTime; // "HH:mm" e.g. "20:00"

  const DayHours({
    this.isOpen = false,
    this.openTime,
    this.closeTime,
  });

  Map<String, dynamic> toMap() {
    return {
      'isOpen': isOpen,
      if (openTime != null) 'openTime': openTime,
      if (closeTime != null) 'closeTime': closeTime,
    };
  }

  factory DayHours.fromMap(Map<String, dynamic>? map) {
    if (map == null) return const DayHours();
    return DayHours(
      isOpen: map['isOpen'] as bool? ?? false,
      openTime: map['openTime'] as String?,
      closeTime: map['closeTime'] as String?,
    );
  }

  DayHours copyWith({bool? isOpen, String? openTime, String? closeTime}) {
    return DayHours(
      isOpen: isOpen ?? this.isOpen,
      openTime: openTime ?? this.openTime,
      closeTime: closeTime ?? this.closeTime,
    );
  }
}

/// Parses "HH:mm" to TimeOfDay. Returns null if invalid.
TimeOfDay? timeOfDayFromString(String? s) {
  if (s == null || s.isEmpty) return null;
  final parts = s.split(':');
  if (parts.length < 2) return null;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) return null;
  return TimeOfDay(hour: h, minute: m);
}

/// Formats TimeOfDay to "HH:mm".
String timeOfDayToString(TimeOfDay t) {
  return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// Default operating hours: Mon–Fri 8am–8pm, Sat–Sun 9am–6pm.
Map<String, DayHours> get defaultOperatingHours {
  return {
    'mon': const DayHours(isOpen: true, openTime: '08:00', closeTime: '20:00'),
    'tue': const DayHours(isOpen: true, openTime: '08:00', closeTime: '20:00'),
    'wed': const DayHours(isOpen: true, openTime: '08:00', closeTime: '20:00'),
    'thu': const DayHours(isOpen: true, openTime: '08:00', closeTime: '20:00'),
    'fri': const DayHours(isOpen: true, openTime: '08:00', closeTime: '20:00'),
    'sat': const DayHours(isOpen: true, openTime: '09:00', closeTime: '18:00'),
    'sun': const DayHours(isOpen: true, openTime: '09:00', closeTime: '18:00'),
  };
}

/// Converts weekday from DateTime (1=Mon, 7=Sun) to our key.
String weekdayToKey(int weekday) {
  const keys = ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
  final index = weekday - 1;
  return keys[index.clamp(0, 6)];
}

/// Generates time slot labels (e.g. "9:00 AM") between open and close for a day.
/// [slotMinutes] interval (default 30). Used by booking screens to show available slots.
List<String> timeSlotsForDay(DayHours day, {int slotMinutes = 30}) {
  if (!day.isOpen || day.openTime == null || day.closeTime == null) return [];
  final open = timeOfDayFromString(day.openTime!);
  final close = timeOfDayFromString(day.closeTime!);
  if (open == null || close == null) return [];
  final openMinutes = open.hour * 60 + open.minute;
  var closeMinutes = close.hour * 60 + close.minute;
  if (closeMinutes <= openMinutes) closeMinutes += 24 * 60;
  final slots = <String>[];
  for (var m = openMinutes; m < closeMinutes; m += slotMinutes) {
    final h = (m ~/ 60) % 24;
    final min = m % 60;
    final hour12 = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    final period = h < 12 ? 'AM' : 'PM';
    slots.add('$hour12:${min.toString().padLeft(2, '0')} $period');
  }
  return slots;
}

/// Returns available time slot labels for a given date based on [operatingHours].
List<String> timeSlotsForDate(Map<String, DayHours> operatingHours, DateTime date, {int slotMinutes = 30}) {
  final key = weekdayToKey(date.weekday);
  final day = operatingHours[key] ?? const DayHours();
  return timeSlotsForDay(day, slotMinutes: slotMinutes);
}
