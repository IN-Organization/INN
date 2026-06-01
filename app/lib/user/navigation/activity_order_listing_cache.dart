/// Short-lived in-memory cache for activity order detail resolution (Orders tab).
class ActivityOrderListingCache {
  ActivityOrderListingCache._();

  static const Duration ttl = Duration(minutes: 2);

  static final Map<String, _CacheEntry> _store = <String, _CacheEntry>{};

  static String listingKey(String listingId) => 'listing:$listingId';

  static String bookingKey(String bookingId) => 'booking:$bookingId';

  static Map<String, dynamic>? get(String key) {
    final entry = _store[key];
    if (entry == null) return null;
    if (DateTime.now().difference(entry.storedAt) > ttl) {
      _store.remove(key);
      return null;
    }
    return Map<String, dynamic>.from(entry.value);
  }

  static void put(String key, Map<String, dynamic> value) {
    _store[key] = _CacheEntry(
      Map<String, dynamic>.from(value),
      DateTime.now(),
    );
  }

  static void clear() => _store.clear();
}

class _CacheEntry {
  final Map<String, dynamic> value;
  final DateTime storedAt;

  const _CacheEntry(this.value, this.storedAt);
}
