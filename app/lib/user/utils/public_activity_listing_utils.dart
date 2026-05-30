/// Shared helpers for public activity listing rows (profile, feed cards).
class PublicActivityListingUtils {
  PublicActivityListingUtils._();

  static DateTime? scheduledStart(Map<String, dynamic> row) {
    final raw = row['scheduledStart'] ?? row['scheduled_start'];
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw)?.toLocal();
    }
    return null;
  }

  static DateTime? scheduledEnd(Map<String, dynamic> row) {
    final raw = row['scheduledEnd'] ?? row['scheduled_end'];
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.isNotEmpty) {
      return DateTime.tryParse(raw)?.toLocal();
    }
    return scheduledStart(row)?.add(const Duration(hours: 1));
  }

  /// Open listing whose schedule window has not ended.
  static bool isActiveOpenListing(Map<String, dynamic> row) {
    final status = (row['status'] ?? '').toString().trim().toLowerCase();
    if (status != 'open') return false;
    return isScheduleStillActive(row);
  }

  /// Schedule window has not ended (independent of public/private status).
  static bool isScheduleStillActive(Map<String, dynamic> row) {
    final end = scheduledEnd(row);
    if (end == null) return true;
    return end.isAfter(DateTime.now());
  }
}
