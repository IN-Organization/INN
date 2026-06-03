import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local favorites for curated plans and public activities (per user id).
class FavoritesService extends ChangeNotifier {
  FavoritesService._();
  static final FavoritesService instance = FavoritesService._();

  static const _kPlansPrefix = 'inn_favorite_plans_v1_';
  static const _kActivitiesPrefix = 'inn_favorite_activities_v1_';

  String _plansKey(String uid) => '$_kPlansPrefix$uid';
  String _activitiesKey(String uid) => '$_kActivitiesPrefix$uid';

  Future<Map<String, FavoritePlanEntry>> _loadPlans(String uid) async {
    if (uid.trim().isEmpty) return {};
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_plansKey(uid));
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, FavoritePlanEntry>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final plan = FavoritePlanEntry.fromJson(
          Map<String, dynamic>.from(entry.value as Map),
        );
        if (plan.id.isNotEmpty) out[plan.id] = plan;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<Map<String, Map<String, dynamic>>> _loadActivities(String uid) async {
    if (uid.trim().isEmpty) return {};
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_activitiesKey(uid));
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return {};
      final out = <String, Map<String, dynamic>>{};
      for (final entry in decoded.entries) {
        if (entry.value is! Map) continue;
        final listing = Map<String, dynamic>.from(entry.value as Map);
        final id = activityFavoriteKey(listing);
        if (id.isNotEmpty) out[id] = listing;
      }
      return out;
    } catch (_) {
      return {};
    }
  }

  static String listingIdFromMap(Map<String, dynamic> listing) {
    for (final k in ['id', 'listingId', 'listing_id']) {
      final v = listing[k]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return '';
  }

  static String vendorIdFromMap(Map<String, dynamic> m) {
    for (final k in ['vendorId', 'vendor_id']) {
      final v = m[k]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return '';
  }

  /// Public listing id when present; otherwise `vendor:{uid}` for browse/reserve screens.
  static String activityFavoriteKey(Map<String, dynamic> listing) {
    final listingId = listingIdFromMap(listing);
    if (listingId.isNotEmpty) return listingId;
    final vendorId = vendorIdFromMap(listing);
    if (vendorId.isNotEmpty) return 'vendor:$vendorId';
    return '';
  }

  static bool isVendorFavoriteKey(String key) => key.startsWith('vendor:');

  static String vendorIdFromFavoriteKey(String key) {
    if (!isVendorFavoriteKey(key)) return '';
    return key.substring('vendor:'.length).trim();
  }

  /// Minimal listing-shaped map for vendor browse favorites (Activities tab).
  static Map<String, dynamic> listingSnapshotFromVendor({
    required String vendorId,
    required Map<String, dynamic> vendor,
  }) {
    String str(List<String> keys) {
      for (final k in keys) {
        final v = vendor[k]?.toString().trim();
        if (v != null && v.isNotEmpty) return v;
      }
      return '';
    }

    final name = str(['businessName', 'business_name', 'name']);
    final profile = str(['profilePhotoUrl', 'profile_photo_url']);
    final cover = str(['coverPhotoUrl', 'cover_photo_url']);
    final location = str(['location', 'address']);

    return {
      'vendorId': vendorId,
      'vendor_id': vendorId,
      'title': name.isNotEmpty ? name : 'Activity',
      'vendorName': name,
      'vendorProfilePhotoUrl': profile,
      'vendor_profile_photo_url': profile,
      'vendorCoverPhotoUrl': cover,
      'vendor_cover_photo_url': cover,
      if (location.isNotEmpty) 'location': location,
      'status': 'closed',
      'favoriteKind': 'vendor',
    };
  }

  Future<void> _savePlans(String uid, Map<String, FavoritePlanEntry> plans) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = <String, dynamic>{
      for (final e in plans.entries) e.key: e.value.toJson(),
    };
    await prefs.setString(_plansKey(uid), jsonEncode(encoded));
    notifyListeners();
  }

  Future<void> _saveActivities(
    String uid,
    Map<String, Map<String, dynamic>> listings,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = <String, dynamic>{
      for (final e in listings.entries) e.key: e.value,
    };
    await prefs.setString(_activitiesKey(uid), jsonEncode(encoded));
    notifyListeners();
  }

  Future<bool> isPlanFavorite(String uid, String planId) async {
    if (planId.trim().isEmpty) return false;
    final plans = await _loadPlans(uid);
    return plans.containsKey(planId);
  }

  Future<bool> isActivityFavorite(String uid, String favoriteKey) async {
    if (favoriteKey.trim().isEmpty) return false;
    final items = await _loadActivities(uid);
    return items.containsKey(favoriteKey);
  }

  Future<bool> isActivityFavoriteMap(String uid, Map<String, dynamic> listing) {
    return isActivityFavorite(uid, activityFavoriteKey(listing));
  }

  Future<List<FavoritePlanEntry>> listPlanFavorites(String uid) async {
    final plans = await _loadPlans(uid);
    final list = plans.values.toList();
    list.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  Future<List<Map<String, dynamic>>> listActivityFavorites(String uid) async {
    final items = await _loadActivities(uid);
    final list = items.values.toList();
    list.sort((a, b) {
      final ta = _activitySortKey(a);
      final tb = _activitySortKey(b);
      return tb.compareTo(ta);
    });
    return list;
  }

  static String _activitySortKey(Map<String, dynamic> m) {
    for (final k in ['savedAt', 'saved_at', 'updatedAt', 'updated_at']) {
      final v = m[k]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return '';
  }

  Future<bool> togglePlanFavorite({
    required String uid,
    required FavoritePlanEntry entry,
  }) async {
    final id = entry.id.trim();
    if (uid.trim().isEmpty || id.isEmpty) return false;
    final plans = await _loadPlans(uid);
    final wasFavorite = plans.containsKey(id);
    if (wasFavorite) {
      plans.remove(id);
    } else {
      plans[id] = entry.copyWith(savedAt: DateTime.now());
    }
    await _savePlans(uid, plans);
    return !wasFavorite;
  }

  Future<bool> toggleActivityFavorite({
    required String uid,
    required Map<String, dynamic> listing,
  }) async {
    final id = activityFavoriteKey(listing);
    if (uid.trim().isEmpty || id.isEmpty) return false;
    final items = await _loadActivities(uid);
    final wasFavorite = items.containsKey(id);
    if (wasFavorite) {
      items.remove(id);
    } else {
      final copy = Map<String, dynamic>.from(listing);
      copy['savedAt'] = DateTime.now().toIso8601String();
      copy['_favoriteKey'] = id;
      items[id] = copy;
    }
    await _saveActivities(uid, items);
    return !wasFavorite;
  }

  Future<void> removePlanFavorite(String uid, String planId) async {
    final id = planId.trim();
    if (id.isEmpty) return;
    final plans = await _loadPlans(uid);
    if (!plans.containsKey(id)) return;
    plans.remove(id);
    await _savePlans(uid, plans);
  }

  Future<void> removeActivityFavorite(String uid, String favoriteKey) async {
    final id = favoriteKey.trim();
    if (id.isEmpty) return;
    final items = await _loadActivities(uid);
    if (!items.containsKey(id)) return;
    items.remove(id);
    await _saveActivities(uid, items);
  }
}

class FavoritePlanEntry {
  final String id;
  final String title;
  final String description;
  final String imageUrl;
  final List<String> tags;
  final String? location;
  final num? price;
  final int? capacity;
  final DateTime savedAt;

  const FavoritePlanEntry({
    required this.id,
    required this.title,
    required this.description,
    required this.imageUrl,
    required this.tags,
    this.location,
    this.price,
    this.capacity,
    required this.savedAt,
  });

  FavoritePlanEntry copyWith({DateTime? savedAt}) {
    return FavoritePlanEntry(
      id: id,
      title: title,
      description: description,
      imageUrl: imageUrl,
      tags: tags,
      location: location,
      price: price,
      capacity: capacity,
      savedAt: savedAt ?? this.savedAt,
    );
  }

  factory FavoritePlanEntry.fromPlanDetail({
    required String planId,
    required String title,
    required String description,
    required String imageUrl,
    required List<String> tags,
    String? location,
    num? price,
    int? capacity,
  }) {
    return FavoritePlanEntry(
      id: planId,
      title: title,
      description: description,
      imageUrl: imageUrl,
      tags: tags,
      location: location,
      price: price,
      capacity: capacity,
      savedAt: DateTime.now(),
    );
  }

  factory FavoritePlanEntry.fromJson(Map<String, dynamic> json) {
    final tagsRaw = json['tags'];
    final tags = tagsRaw is List
        ? tagsRaw.map((e) => e.toString()).toList()
        : <String>[];
    final savedRaw = json['savedAt'] ?? json['saved_at'];
    DateTime savedAt = DateTime.now();
    if (savedRaw != null) {
      savedAt = DateTime.tryParse(savedRaw.toString()) ?? savedAt;
    }
    return FavoritePlanEntry(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      imageUrl: (json['imageUrl'] ?? json['image_url'] ?? '').toString(),
      tags: tags,
      location: json['location']?.toString(),
      price: json['price'] is num ? json['price'] as num : null,
      capacity: json['capacity'] is int
          ? json['capacity'] as int
          : (json['capacity'] is num ? (json['capacity'] as num).toInt() : null),
      savedAt: savedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'imageUrl': imageUrl,
        'tags': tags,
        if (location != null) 'location': location,
        if (price != null) 'price': price,
        if (capacity != null) 'capacity': capacity,
        'savedAt': savedAt.toIso8601String(),
      };
}
