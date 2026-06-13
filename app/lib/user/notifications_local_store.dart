import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Persists the latest merged notification list for fast first paint; server remains source of truth.
class NotificationsLocalStore {
  static const _maxStored = 300;

  static String _itemsKey(String scope) => 'inn_notif_items_json_v2_$scope';
  static String _anchorCreatedKey(String scope) => 'inn_notif_anchor_created_v2_$scope';
  static String _anchorIdKey(String scope) => 'inn_notif_anchor_id_v2_$scope';

  static Future<List<Map<String, dynamic>>> loadItems({String scope = 'user'}) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_itemsKey(scope));
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }

  static Future<({String? created, String? id})> loadAnchor({String scope = 'user'}) async {
    final p = await SharedPreferences.getInstance();
    return (
      created: p.getString(_anchorCreatedKey(scope)),
      id: p.getString(_anchorIdKey(scope)),
    );
  }

  static Future<void> saveItemsAndAnchor(
    List<Map<String, dynamic>> items, {
    String scope = 'user',
  }) async {
    final p = await SharedPreferences.getInstance();
    final capped = items.length > _maxStored ? items.sublist(0, _maxStored) : items;
    await p.setString(_itemsKey(scope), jsonEncode(capped));
    if (capped.isEmpty) {
      await p.remove(_anchorCreatedKey(scope));
      await p.remove(_anchorIdKey(scope));
      return;
    }
    final newest = capped.first;
    final created = newest['createdAt'] as String? ?? newest['created_at'] as String?;
    final id = newest['id'] as String?;
    if (created != null && id != null) {
      await p.setString(_anchorCreatedKey(scope), created);
      await p.setString(_anchorIdKey(scope), id);
    }
  }

  /// Descending by (createdAt, id); merges [incoming] over existing keys.
  static List<Map<String, dynamic>> mergeById(
    Iterable<Map<String, dynamic>> base,
    Iterable<Map<String, dynamic>> incoming,
  ) {
    final map = <String, Map<String, dynamic>>{};
    void put(Map<String, dynamic> m) {
      final id = m['id'] as String?;
      if (id == null) return;
      map[id] = Map<String, dynamic>.from(m);
    }

    for (final m in base) {
      put(m);
    }
    for (final m in incoming) {
      put(m);
    }
    final out = map.values.toList();
    out.sort((a, b) {
      final ca = a['createdAt'] as String? ?? a['created_at'] as String? ?? '';
      final cb = b['createdAt'] as String? ?? b['created_at'] as String? ?? '';
      final cmp = cb.compareTo(ca);
      if (cmp != 0) return cmp;
      final ia = a['id'] as String? ?? '';
      final ib = b['id'] as String? ?? '';
      return ib.compareTo(ia);
    });
    return out;
  }
}
