import 'dart:convert';

import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/models/plan_models.dart';
import 'package:app/services/inn_api_service.dart';

/// Offline copies of plan tickets / itineraries for event day (bad connectivity at venues).
class PlanOfflineCache {
  PlanOfflineCache._();

  static const _kPrefixHostedPlan = 'inn_offline_hosted_plan_v1_';
  static const _kPrefixDirectTicket = 'inn_offline_direct_ticket_v1_';
  static const _kMyBookings = 'inn_offline_my_bookings_v1';

  static String _hostedPlanKey(String planId) => '$_kPrefixHostedPlan$planId';

  static String _directTicketKey(String bookingId) =>
      '$_kPrefixDirectTicket$bookingId';

  /// Local calendar day overlap: event touches today (start before end-of-day, end after start-of-day).
  static bool overlapsLocalToday(DateTime start, DateTime? end) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final todayEnd = todayStart.add(const Duration(days: 1));
    final eventEnd = end ?? start.add(const Duration(hours: 2));
    return start.isBefore(todayEnd) && eventEnd.isAfter(todayStart);
  }

  static DateTime? _parseInstant(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toLocal();
  }

  static DateTime? _parseLocalDay(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    final d = DateTime.tryParse(s);
    if (d != null) return DateTime(d.year, d.month, d.day);
    final dateOnly = RegExp(r'^(\d{4})-(\d{2})-(\d{2})');
    final m = dateOnly.firstMatch(s);
    if (m != null) {
      return DateTime(
        int.parse(m.group(1)!),
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      );
    }
    return null;
  }

  static bool _isToday(DateTime day) {
    final now = DateTime.now();
    return day.year == now.year && day.month == now.month && day.day == now.day;
  }

  /// True when the plan's schedule overlaps today (local time).
  static bool isHostedPlanEventDay(HostedPlan plan) {
    final sd = plan.scheduledDate?.trim();
    if (sd != null && sd.isNotEmpty) {
      final day = _parseLocalDay(sd);
      if (day != null && _isToday(day)) return true;
    }
    for (final a in plan.template.activities) {
      final start = _parseInstant(a.scheduledStart);
      if (start == null) continue;
      final end = _parseInstant(a.scheduledEnd);
      if (overlapsLocalToday(start, end)) return true;
    }
    final last = _parseInstant(plan.lastActivityAt);
    if (last != null && _isToday(DateTime(last.year, last.month, last.day))) {
      return true;
    }
    return false;
  }

  /// Booking row from GET /api/users/me/bookings.
  static bool isBookingEventDay(Map<String, dynamic> booking) {
    final startRaw = booking['scheduledStart'] ??
        booking['scheduled_start'] ??
        booking['scheduledDate'] ??
        booking['scheduled_date'];
    final endRaw =
        booking['scheduledEnd'] ?? booking['scheduled_end'];
    final start = _parseInstant(startRaw?.toString());
    if (start == null) return false;
    final end = _parseInstant(endRaw?.toString());
    return overlapsLocalToday(start, end);
  }

  static Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys().where(
        (k) =>
            k.startsWith(_kPrefixHostedPlan) ||
            k.startsWith(_kPrefixDirectTicket) ||
            k == _kMyBookings,
      );
      for (final k in keys) {
        await prefs.remove(k);
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] clearAll: $e');
      }
    }
  }

  static Future<HostedPlan?> loadHostedPlan(String planId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_hostedPlanKey(planId.trim()));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final planMap = decoded['plan'];
      if (planMap is! Map) return null;
      final id = (planMap['id'] ?? planId).toString();
      final plan = HostedPlan.fromMap(id, Map<String, dynamic>.from(planMap));
      final vendors = decoded['vendorsById'];
      if (vendors is Map) {
        for (final e in vendors.entries) {
          final vid = e.key.toString().trim();
          if (vid.isEmpty) continue;
          final v = e.value;
          if (v is Map) {
            InnApiService.seedVendorByIdMemo(
              vid,
              Map<String, dynamic>.from(v),
            );
          }
        }
      }
      return plan;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] loadHostedPlan: $e');
      }
      return null;
    }
  }

  static Future<void> saveHostedPlan(
    HostedPlan plan, {
    Map<String, Map<String, dynamic>>? vendorsById,
  }) async {
    if (!isHostedPlanEventDay(plan)) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final vendors = <String, Map<String, dynamic>>{};
      if (vendorsById != null) {
        for (final e in vendorsById.entries) {
          if (e.key.trim().isEmpty) continue;
          vendors[e.key] = Map<String, dynamic>.from(e.value);
        }
      }
      final payload = jsonEncode({
        'plan': {...plan.toMap(), 'id': plan.id},
        'vendorsById': vendors,
        'savedAt': DateTime.now().toIso8601String(),
      });
      await prefs.setString(_hostedPlanKey(plan.id), payload);
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] saved hosted plan ${plan.id}');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] saveHostedPlan: $e');
      }
    }
  }

  /// Collect vendor profiles for activities (best-effort; uses in-memory memo).
  static Future<Map<String, Map<String, dynamic>>> vendorsForHostedPlan(
    HostedPlan plan,
  ) async {
    final api = InnApiService();
    final ids = <String>{
      for (final a in plan.template.activities)
        if ((a.vendorId ?? '').trim().isNotEmpty) a.vendorId!.trim(),
    };
    final out = <String, Map<String, dynamic>>{};
    for (final id in ids) {
      try {
        final v = await api.getVendorByIdMemo(id);
        if (v != null && v.isNotEmpty) {
          out[id] = Map<String, dynamic>.from(v);
        }
      } catch (_) {
        /* skip */
      }
    }
    return out;
  }

  static Future<DirectTicketOfflineBundle?> loadDirectTicket(
    String bookingId,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_directTicketKey(bookingId.trim()));
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return DirectTicketOfflineBundle.fromMap(decoded);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] loadDirectTicket: $e');
      }
      return null;
    }
  }

  static Future<void> saveDirectTicket(DirectTicketOfflineBundle bundle) async {
    if (!isBookingEventDay(bundle.toBookingShape())) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _directTicketKey(bundle.bookingId),
        jsonEncode(bundle.toMap()),
      );
      if (kDebugMode) {
        debugPrint(
          '[PlanOfflineCache] saved direct ticket ${bundle.bookingId}',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] saveDirectTicket: $e');
      }
    }
  }

  static Future<void> clearMyBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kMyBookings);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] clearMyBookings: $e');
      }
    }
  }

  static Future<List<Map<String, dynamic>>> loadMyBookings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kMyBookings);
      if (raw == null || raw.isEmpty) return [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> saveMyBookings(List<dynamic> rows) async {
    final maps = rows
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
    final eventDayRows =
        maps.where((m) => isBookingEventDay(m) || _planBookingEventDay(m)).toList();
    if (eventDayRows.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kMyBookings, jsonEncode(eventDayRows));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[PlanOfflineCache] saveMyBookings: $e');
      }
    }
  }

  static bool _planBookingEventDay(Map<String, dynamic> m) {
    final planId = (m['planId'] ?? m['plan_id'] ?? '').toString().trim();
    if (planId.isEmpty) return false;
    return isBookingEventDay(m);
  }
}

/// Direct activity pass payload for offline display.
class DirectTicketOfflineBundle {
  final String bookingId;
  final String vendorId;
  final Map<String, dynamic> vendor;
  final String? confirmationCode;
  final String qrPayload;
  final String? visitSummary;
  final String? activityName;
  final double? linePriceEgp;
  final bool paymentRecorded;
  final String? scheduledStart;
  final String? scheduledEnd;

  const DirectTicketOfflineBundle({
    required this.bookingId,
    required this.vendorId,
    required this.vendor,
    this.confirmationCode,
    required this.qrPayload,
    this.visitSummary,
    this.activityName,
    this.linePriceEgp,
    this.paymentRecorded = false,
    this.scheduledStart,
    this.scheduledEnd,
  });

  Map<String, dynamic> toBookingShape() => {
        'id': bookingId,
        if (scheduledStart != null) 'scheduledStart': scheduledStart,
        if (scheduledEnd != null) 'scheduledEnd': scheduledEnd,
      };

  Map<String, dynamic> toMap() => {
        'bookingId': bookingId,
        'vendorId': vendorId,
        'vendor': vendor,
        if (confirmationCode != null) 'confirmationCode': confirmationCode,
        'qrPayload': qrPayload,
        if (visitSummary != null) 'visitSummary': visitSummary,
        if (activityName != null) 'activityName': activityName,
        if (linePriceEgp != null) 'linePriceEgp': linePriceEgp,
        'paymentRecorded': paymentRecorded,
        if (scheduledStart != null) 'scheduledStart': scheduledStart,
        if (scheduledEnd != null) 'scheduledEnd': scheduledEnd,
        'savedAt': DateTime.now().toIso8601String(),
      };

  static DirectTicketOfflineBundle fromMap(Map<String, dynamic> m) {
    final vendorRaw = m['vendor'];
    return DirectTicketOfflineBundle(
      bookingId: (m['bookingId'] ?? '').toString(),
      vendorId: (m['vendorId'] ?? '').toString(),
      vendor: vendorRaw is Map
          ? Map<String, dynamic>.from(vendorRaw)
          : <String, dynamic>{},
      confirmationCode: m['confirmationCode']?.toString(),
      qrPayload: (m['qrPayload'] ?? '').toString(),
      visitSummary: m['visitSummary']?.toString(),
      activityName: m['activityName']?.toString(),
      linePriceEgp: m['linePriceEgp'] is num
          ? (m['linePriceEgp'] as num).toDouble()
          : double.tryParse(m['linePriceEgp']?.toString() ?? ''),
      paymentRecorded: m['paymentRecorded'] == true,
      scheduledStart: m['scheduledStart']?.toString(),
      scheduledEnd: m['scheduledEnd']?.toString(),
    );
  }
}
