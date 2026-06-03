import 'package:app/vendor/utils/vendor_stats_logic.dart';

/// Normalized guest rating row for vendor stats and user-facing rating lists.
class VendorRatingRow {
  final String displayName;
  final String? usernameHandle;
  final String profilePhotoUrl;
  final int stars;
  final String comment;
  final String? activityName;
  final DateTime? createdAt;

  const VendorRatingRow({
    required this.displayName,
    this.usernameHandle,
    required this.profilePhotoUrl,
    required this.stars,
    required this.comment,
    this.activityName,
    required this.createdAt,
  });

  static String _pick(Map<String, dynamic> row, List<String> keys) {
    for (final key in keys) {
      final value = row[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty) return text;
    }
    return '';
  }

  /// Hides migration / SQL fallback copy that is not a real guest review.
  static bool isPlaceholderDisplayText(String text) {
    final t = text.trim().toLowerCase();
    if (t.isEmpty) return false;
    return t.contains('backfill') ||
        t.contains('back-filled') ||
        t == 'reservation' ||
        t == 'backfilled rating';
  }

  static String _guestVisibleText(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || isPlaceholderDisplayText(trimmed)) return '';
    return trimmed;
  }

  static int _stars(Map<String, dynamic> row) {
    final raw = row['stars'];
    final int? value;
    if (raw is num) {
      value = raw.toInt();
    } else {
      value = int.tryParse(raw?.toString() ?? '');
    }
    if (value == null || value < 1 || value > 5) return 0;
    return value;
  }

  /// Maps API rating JSON (camelCase or snake_case) to a display model.
  /// Returns null when [stars] is not in 1..5 (invalid / placeholder rows).
  static VendorRatingRow? fromMap(
    Map<String, dynamic> row, {
    String guestFallback = 'Guest',
  }) {
    final stars = _stars(row);
    if (stars < 1 || stars > 5) return null;

    final fullName = _pick(row, ['fullName', 'full_name']);
    final username = _pick(row, ['username']);
    final guestName = _pick(row, ['guestName', 'guest_name', 'name']);

    String displayName = fullName;
    if (displayName.isEmpty) displayName = guestName;
    if (displayName.isEmpty && username.isNotEmpty) displayName = username;
    if (displayName.isEmpty) displayName = guestFallback;

    final handle = username.isNotEmpty && username != displayName
        ? (username.startsWith('@') ? username : '@$username')
        : null;

    final activityRaw = _pick(row, ['activityName', 'activity_name']);
    final activityVisible = _guestVisibleText(activityRaw);
    final comment = _guestVisibleText(_pick(row, ['comment']));
    final photo = _pick(row, ['profilePhotoUrl', 'profile_photo_url']);
    final createdAt = vendorStatsParseDate(row['createdAt'] ?? row['created_at']);

    return VendorRatingRow(
      displayName: displayName,
      usernameHandle: handle,
      profilePhotoUrl: photo,
      stars: stars,
      comment: comment,
      activityName: activityVisible.isEmpty ? null : activityVisible,
      createdAt: createdAt,
    );
  }

  static List<VendorRatingRow> listFromMaps(
    List<Map<String, dynamic>> rows, {
    String guestFallback = 'Guest',
  }) {
    final out = <VendorRatingRow>[];
    for (final row in rows) {
      final parsed = fromMap(row, guestFallback: guestFallback);
      if (parsed != null) out.add(parsed);
    }
    return out;
  }
}

class VendorRatingsPage {
  final List<VendorRatingRow> items;
  final int total;
  final double averageRating;

  const VendorRatingsPage({
    required this.items,
    required this.total,
    required this.averageRating,
  });
}

VendorRatingsPage parseVendorRatingsPage(
  Map<String, dynamic> res, {
  String guestFallback = 'Guest',
}) {
  final rawItems = res['items'];
  final items = rawItems is List
      ? rawItems
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false)
      : const <Map<String, dynamic>>[];

  final totalRaw = res['total'] ?? res['ratingCount'] ?? res['rating_count'];
  final total = totalRaw is num
      ? totalRaw.toInt()
      : int.tryParse(totalRaw?.toString() ?? '') ?? items.length;

  final avgRaw = res['averageRating'] ?? res['average_rating'];
  final averageRating = avgRaw is num
      ? avgRaw.toDouble()
      : double.tryParse(avgRaw?.toString() ?? '') ?? 0;

  return VendorRatingsPage(
    items: VendorRatingRow.listFromMaps(items, guestFallback: guestFallback),
    total: total,
    averageRating: averageRating,
  );
}
