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

  /// Whether the host listed this activity publicly (persists after schedule ends).
  static bool wasListedPublic(
    Map<String, dynamic> row, {
    List<Map<String, dynamic>> joinRequests = const [],
  }) {
    final raw = row['listedPublic'] ?? row['listed_public'];
    if (raw is bool) return raw;
    if (raw == true || raw == 'true' || raw == 1) return true;
    return false;
  }

  /// Hosted profile tab: only rows the host listed publicly.
  static List<Map<String, dynamic>> onlyListedPublicHosted(
    Iterable<Map<String, dynamic>> rows,
  ) =>
      rows.where(wasListedPublic).toList(growable: false);

  static String visibilityLabel(
    Map<String, dynamic> row, {
    List<Map<String, dynamic>> joinRequests = const [],
  }) =>
      wasListedPublic(row, joinRequests: joinRequests) ? 'Public' : 'Private';
}
