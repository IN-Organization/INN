import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/services/api_client.dart';
import 'package:app/user/models/activities_vendor_filters.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:app/user/utils/public_activity_listing_utils.dart';
import 'package:app/utils/vendor_rating_row.dart';

/// Curated IN plans + home banners (from [InnApiService.loadHomeFeed]).
class InnHomeFeedData {
  final List<dynamic> curated;
  final List<dynamic> banners;

  const InnHomeFeedData({required this.curated, required this.banners});
}

class _SplitPaymentsCacheEntry {
  final Map<String, dynamic> data;
  final DateTime fetchedAt;

  _SplitPaymentsCacheEntry(this.data, this.fetchedAt);
}

/// All backend API calls for IN. Backend verifies Firebase ID token and uses uid.
/// Source of truth for app data is PostgreSQL; this service does not use Firestore.
class InnApiService {
  final ApiClient _client = ApiClient();

  /// Session cache for home tab ([loadHomeFeed]); cleared by pull-to-refresh / [invalidateHomeFeedCache].
  static InnHomeFeedData? _cachedHomeFeed;
  static DateTime? _homeFeedFetchedAt;
  static const Duration _homeFeedTtl = Duration(minutes: 10);

  static bool _homeFeedCacheValid() {
    if (_cachedHomeFeed == null || _homeFeedFetchedAt == null) return false;
    return DateTime.now().difference(_homeFeedFetchedAt!) < _homeFeedTtl;
  }

  static void invalidateHomeFeedCache() {
    _cachedHomeFeed = null;
    _homeFeedFetchedAt = null;
  }

  /// Clears on-disk home feed (call on logout so the next user never sees stale data).
  static Future<void> clearPersistedHomeFeed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPersistedHomeFeedJson);
    } catch (_) {}
  }

  /// Increment after a background home-feed refresh completes (disk / SWR path).
  static final ValueNotifier<int> homeFeedRefreshNotifier = ValueNotifier<int>(0);

  static const String _kPersistedHomeFeedJson = 'inn_home_feed_json_v1';

  static Future<void> _persistHomeFeedToDisk(InnHomeFeedData data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'curated': data.curated,
        'banners': data.banners,
      });
      await prefs.setString(_kPersistedHomeFeedJson, payload);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[InnApiService] persist home feed: $e');
      }
    }
  }

  static Future<InnHomeFeedData?> _readPersistedHomeFeed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kPersistedHomeFeedJson);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final curated = _parseCuratedOrBannersList(decoded['curated']);
      final banners = _parseCuratedOrBannersList(decoded['banners']);
      return InnHomeFeedData(curated: curated, banners: banners);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[InnApiService] read persisted home feed: $e');
      }
      return null;
    }
  }

  void _applyHomeFeedToSessionCache(InnHomeFeedData data) {
    _cachedHomeFeed = InnHomeFeedData(
      curated: List<dynamic>.from(data.curated),
      banners: List<dynamic>.from(data.banners),
    );
    _homeFeedFetchedAt = DateTime.now();
  }

  /// Fetches home feed from network (single `/api/home-feed` or legacy fallback).
  Future<InnHomeFeedData> _fetchHomeFeedFromNetwork(
      {required bool bypassCache}) async {
    try {
      final decoded = await _client.getJson(
        '/api/home-feed',
        bypassCache: bypassCache,
      );
      if (decoded is Map<String, dynamic>) {
        if (kDebugMode) {
          debugPrint('[InnApiService] loadHomeFeed: OK via GET /api/home-feed');
        }
        final curated = _parseCuratedOrBannersList(decoded['curated']);
        final banners = _parseCuratedOrBannersList(decoded['banners']);
        return InnHomeFeedData(curated: curated, banners: banners);
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) rethrow;
      if (kDebugMode) {
        debugPrint(
          '[InnApiService] loadHomeFeed: /api/home-feed failed (${e.statusCode}), '
          'using legacy GET /api/plans/curated + banners (heavier). Deploy home-feed in prod.',
        );
      }
    }

    final pair = await Future.wait([
      getCuratedPlans(bypassCache: bypassCache),
      getBanners(bypassCache: bypassCache),
    ]);
    if (kDebugMode) {
      debugPrint(
        '[InnApiService] loadHomeFeed: loaded via fallback endpoints (2 requests).',
      );
    }
    return InnHomeFeedData(curated: pair[0], banners: pair[1]);
  }

  /// One round-trip when backend exposes `GET /api/home-feed`; falls back to curated + banners.
  /// Respects [_homeFeedTtl] when [bypassCache] is false.
  /// When offline disk exists, returns persisted data immediately and refreshes in background.
  Future<InnHomeFeedData> loadHomeFeed({bool bypassCache = false}) async {
    if (!bypassCache && _homeFeedCacheValid()) {
      final c = _cachedHomeFeed!;
      return InnHomeFeedData(
        curated: List<dynamic>.from(c.curated),
        banners: List<dynamic>.from(c.banners),
      );
    }

    if (!bypassCache) {
      final stale = await _readPersistedHomeFeed();
      if (stale != null) {
        if (kDebugMode) {
          debugPrint(
            '[InnApiService] loadHomeFeed: showing persisted feed; refreshing in background.',
          );
        }
        unawaited(
          _fetchHomeFeedFromNetwork(bypassCache: false).then((fresh) async {
            _applyHomeFeedToSessionCache(fresh);
            await _persistHomeFeedToDisk(fresh);
            homeFeedRefreshNotifier.value++;
          }).catchError((Object e, StackTrace _) {
            if (kDebugMode) {
              debugPrint('[InnApiService] background home feed refresh: $e');
            }
          }),
        );
        return stale;
      }
    }

    final data = await _fetchHomeFeedFromNetwork(bypassCache: bypassCache);
    if (!bypassCache) {
      _applyHomeFeedToSessionCache(data);
      await _persistHomeFeedToDisk(data);
    }
    return data;
  }

  static List<dynamic> _parseCuratedOrBannersList(dynamic raw) {
    if (raw is List<dynamic>) return raw;
    if (raw is Map<String, dynamic>) {
      return (raw['items'] as List<dynamic>?) ??
          (raw['banners'] as List<dynamic>?) ??
          (raw['plans'] as List<dynamic>?) ??
          [];
    }
    return [];
  }

  /// Vendor grid + category chips (Activities tab). Cleared by pull-to-refresh or
  /// [invalidateVendorDirectoryCache].
  static List<Map<String, dynamic>>? _cachedVendorsDirectory;
  static List<Map<String, dynamic>>? _cachedVendorCategoriesRaw;
  static List<Map<String, dynamic>>? _cachedPlanCategoriesRaw;

  static bool get hasCachedVendorDirectoryData =>
      _cachedVendorsDirectory != null && _cachedVendorCategoriesRaw != null;

  static void invalidateVendorDirectoryCache() {
    _cachedVendorsDirectory = null;
    _cachedVendorCategoriesRaw = null;
  }

  static void invalidatePlanCategoriesCache() {
    _cachedPlanCategoriesRaw = null;
  }

  /// When [hasCachedVendorDirectoryData], resolves [vendorCategoryId] to a category name
  /// and returns vendors whose [activity_categories] match (same logic as Activities tab).
  /// Returns null if the id is unknown in the cached category list (caller should use API).
  static List<Map<String, dynamic>>? vendorsFromDirectoryForCategoryId(
    String vendorCategoryId,
  ) {
    final cid = vendorCategoryId.trim();
    if (cid.isEmpty) return [];
    if (_cachedVendorsDirectory == null || _cachedVendorCategoriesRaw == null) {
      return null;
    }
    String? catName;
    for (final m in _cachedVendorCategoriesRaw!) {
      if ((m['id'] ?? '').toString() == cid) {
        catName = (m['name'] ?? '').toString().trim();
        break;
      }
    }
    if (catName == null || catName.isEmpty) return null;
    final f = catName.toLowerCase();
    final out = <Map<String, dynamic>>[];
    for (final v in _cachedVendorsDirectory!) {
      final raw = v['activityCategories'] ?? v['activity_categories'];
      if (raw is! List) continue;
      var match = false;
      for (final c in raw) {
        final s = c.toString().toLowerCase();
        if (s == f || s.contains(f) || f.contains(s)) {
          match = true;
          break;
        }
      }
      if (match) out.add(Map<String, dynamic>.from(v));
    }
    return out;
  }

  /// Resolve explicit vendor ids (plan activity slots) from the cached directory.
  /// Returns null when the directory cache is empty (caller should load vendors).
  static List<Map<String, dynamic>>? vendorsFromDirectoryForIds(
    List<String> vendorIds,
  ) {
    if (_cachedVendorsDirectory == null) return null;
    final ids = vendorIds.map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    if (ids.isEmpty) return [];
    final byId = <String, Map<String, dynamic>>{};
    for (final v in _cachedVendorsDirectory!) {
      final id = (v['id'] ?? '').toString();
      if (id.isNotEmpty) byId[id] = v;
    }
    final out = <Map<String, dynamic>>[];
    for (final id in ids) {
      final hit = byId[id];
      if (hit != null) out.add(Map<String, dynamic>.from(hit));
    }
    return out;
  }

  static Map<String, dynamic>? _cachedQuestionnaire;
  static bool _questionnaireCacheInitialized = false;

  static void invalidateQuestionnaireCache() {
    _cachedQuestionnaire = null;
    _questionnaireCacheInitialized = false;
  }

  // ─── Users ─────────────────────────────────────────────────────────────

  /// GET /api/users/me — current user (uid from token).
  Future<Map<String, dynamic>> getCurrentUser() async {
    return _client.get('/api/users/me');
  }

  /// GET /api/users/:uid — also used for hosts/vendors on public plans (not only self).
  Future<Map<String, dynamic>> getUser(String uid, {bool bypassCache = false}) async {
    final id = uid.trim();
    if (id.isEmpty) return {};
    return _client.get(
      '/api/users/${Uri.encodeComponent(id)}',
      bypassCache: bypassCache,
    );
  }

  static int? countFieldFromMap(
    Map<String, dynamic> map, {
    List<String> keys = const ['count', 'friendsCount', 'friends_count'],
  }) {
    for (final key in keys) {
      final raw = map[key];
      if (raw is int) return raw;
      if (raw is num) return raw.toInt();
      final parsed = int.tryParse(raw?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    final data = map['data'];
    if (data is Map) {
      return countFieldFromMap(Map<String, dynamic>.from(data), keys: keys);
    }
    return null;
  }

  /// POST /api/users — create user (call after Firebase signup; body has uid from token or passed).
  /// [adminProvisioningKey] required when body userType is admin and backend ADMIN_KEY is set.
  Future<Map<String, dynamic>> createUser(
    Map<String, dynamic> body, {
    String? adminProvisioningKey,
  }) async {
    final headers = adminProvisioningKey != null &&
            adminProvisioningKey.trim().isNotEmpty
        ? {'X-Admin-Key': adminProvisioningKey.trim()}
        : null;
    return _client.post('/api/users', body: body, headers: headers);
  }

  /// PATCH /api/users/:uid — update user profile (name, phoneNumber, etc.)
  Future<void> updateUser(String uid, Map<String, dynamic> body) async {
    await _client.patch('/api/users/$uid', body: body);
  }

  /// PATCH /api/vendors/:uid — update vendor profile (businessName, operatingHours, photos, etc.)
  Future<void> updateVendor(String uid, Map<String, dynamic> body) async {
    await _client.patch('/api/vendors/$uid', body: body);
  }

  /// GET /api/admin/validate-key?key=... — validate admin key.
  Future<Map<String, dynamic>> validateAdminKey(String key) async {
    return _client.get(
      '/api/admin/validate-key?key=${Uri.encodeComponent(key)}',
    );
  }

  /// GET /api/users/username-available?username=...
  Future<Map<String, dynamic>> usernameAvailable(String username) async {
    return _client.get(
      '/api/users/username-available?username=${Uri.encodeComponent(username)}',
    );
  }

  /// GET /api/users/email-available?email=...
  Future<Map<String, dynamic>> emailAvailable(String email) async {
    return _client.get(
      '/api/users/email-available?email=${Uri.encodeComponent(email)}',
    );
  }

  /// GET /api/users?userType=user — list regular users (Discover suggestions).
  /// [limit] defaults to 50 to avoid loading the full user table on open.
  Future<List<dynamic>> getAllUsers({int limit = 50, int offset = 0}) async {
    final res = await _client.get(
      '/api/users?userType=user&limit=$limit&offset=$offset',
    );
    return (res['items'] as List<dynamic>?) ??
        (res['users'] as List<dynamic>?) ??
        (res['data'] as List<dynamic>?) ??
        [];
  }

  // ─── Plans ──────────────────────────────────────────────────────────────

  /// POST /api/plans — create hosted plan. Returns { "id": "..." }.
  Future<Map<String, dynamic>> createPlan(Map<String, dynamic> body) async {
    return _client.post('/api/plans', body: body);
  }

  /// PATCH /api/plans/:id
  Future<void> updatePlan(String id, Map<String, dynamic> body) async {
    await _client.patch('/api/plans/$id', body: body);
  }

  /// GET /api/plans/:id
  Future<Map<String, dynamic>> getPlan(String id) async {
    return _client.get('/api/plans/$id');
  }

  /// POST /api/plans/:id/host-payment — host completed cash checkout; required for My Plans list.
  Future<Map<String, dynamic>> recordHostCashPayment(
    String planId, {
    required double amount,
    String method = 'cash',
  }) async {
    return _client.post(
      '/api/plans/${Uri.encodeComponent(planId)}/host-payment',
      body: {'amount': amount, 'method': method},
    );
  }

  /// POST /api/payments/paymob/session — server computes amount. Returns `iframeUrl`, `merchantOrderId`, etc.
  ///
  /// Direct activity card checkout: pass [vendorId], [vendorOfferingId], [scheduledStart] (+ optional [scheduledEnd])
  /// and omit [bookingId] — booking is created only after payment succeeds (`directBookingIntentId` in response).
  Future<Map<String, dynamic>> createPaymobPaymentSession({
    required String purpose,
    String? planId,
    String? bookingId,
    String? vendorId,
    String? vendorOfferingId,
    String? scheduledStart,
    String? scheduledEnd,
    Map<String, dynamic>? billingData,
  }) async {
    return _client.post('/api/payments/paymob/session', body: {
      'purpose': purpose,
      if (planId != null) 'planId': planId,
      if (bookingId != null) 'bookingId': bookingId,
      if (vendorId != null) 'vendorId': vendorId,
      if (vendorOfferingId != null) 'vendorOfferingId': vendorOfferingId,
      if (scheduledStart != null) 'scheduledStart': scheduledStart,
      if (scheduledEnd != null) 'scheduledEnd': scheduledEnd,
      if (billingData != null) 'billingData': billingData,
    });
  }

  /// GET /api/payments/paymob/direct-booking-intent/:id — poll after Paymob until [completed] and [booking] exist.
  Future<Map<String, dynamic>> getDirectBookingCheckoutIntent(String intentId) {
    return _client.get(
      '/api/payments/paymob/direct-booking-intent/${Uri.encodeComponent(intentId)}',
    );
  }

  /// GET /api/plans?hostUserId=:uid — list hosted plans for user (exclude cancelled if desired).
  /// When [limit] is set, backend returns `{ items, hasMore, nextOffset }`.
  Future<Map<String, dynamic>> getPlansByHost(
    String hostUserId, {
    int? limit,
    int? offset,
  }) async {
    final q =
        '/api/plans?hostUserId=${Uri.encodeComponent(hostUserId)}'
        '${limit != null ? '&limit=$limit' : ''}'
        '${limit != null && offset != null ? '&offset=$offset' : limit != null ? '&offset=0' : ''}'
        '&fields=summary';
    return _client.get(q);
  }

  /// GET /api/plans/joined — plans the user joined as a guest (accepted private invite).
  Future<Map<String, dynamic>> getJoinedPlans({
    int? limit,
    int? offset,
  }) async {
    final buf = StringBuffer('/api/plans/joined?fields=summary');
    if (limit != null) {
      buf.write('&limit=$limit');
      buf.write('&offset=${offset ?? 0}');
    } else if (offset != null) {
      buf.write('&offset=$offset');
    }
    return _client.get(buf.toString());
  }

  /// GET /api/plans/hosting-status — whether the host may create another plan (one active published plan).
  Future<Map<String, dynamic>> getHostingStatus(String hostUserId) async {
    return _client.get(
      '/api/plans/hosting-status?hostUserId=${Uri.encodeComponent(hostUserId)}',
    );
  }

  /// GET /api/plans/curated — full curated catalog (not the home tab slice).
  /// Does not read [_cachedHomeFeed]: home feed caps curated count; this endpoint returns up to 400.
  Future<List<dynamic>> getCuratedPlans({bool bypassCache = false}) async {
    final decoded = await _client.getJson(
      '/api/plans/curated',
      bypassCache: bypassCache,
    );
    if (decoded == null) return [];
    if (decoded is List<dynamic>) return decoded;
    if (decoded is! Map<String, dynamic>) return [];
    final res = decoded;
    final dynamic raw =
        res['items'] ?? res['data']?['items'] ?? res['plans'] ?? res['data'];

    if (raw is List<dynamic>) return raw;
    if (raw is Map<String, dynamic> && raw['items'] is List<dynamic>) {
      return raw['items'] as List<dynamic>;
    }
    return [];
  }

  /// GET /api/vendors?categoryId=<uuid> — list vendors in a vendor category.
  /// Used by plan_detail_screen to fetch real vendor cards per activity slot.
  Future<Map<String, dynamic>> getVendorsByCategory(String categoryId,
      {bool bypassCache = false}) async {
    return _client.get(
      '/api/vendors?categoryId=${Uri.encodeComponent(categoryId)}',
      bypassCache: bypassCache,
    );
  }

  static List<Map<String, dynamic>> _directoryItemsFromResponse(
    Map<String, dynamic> res,
  ) {
    final raw = res['items'] as List<dynamic>? ?? [];
    return raw
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
  }

  /// GET /api/vendors/all — all active/approved vendors (Activities browse grid).
  ///
  /// Fetches paginated pages when the API returns `meta.hasMore` (limit 100 per page).
  Future<List<Map<String, dynamic>>> getAllVendorsForDirectory({
    bool bypassCache = false,
  }) async {
    if (!bypassCache && _cachedVendorsDirectory != null) {
      return _cachedVendorsDirectory!
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }

    const pageSize = 100;
    var offset = 0;
    final out = <Map<String, dynamic>>[];

    while (true) {
      final res = await _client.get(
        '/api/vendors/all?limit=$pageSize&offset=$offset',
        bypassCache: bypassCache,
      );
      out.addAll(_directoryItemsFromResponse(res));

      final meta = res['meta'];
      if (meta is! Map || meta['paginated'] != true) {
        break;
      }
      final hasMore = meta['hasMore'] == true;
      if (!hasMore) break;
      offset += pageSize;
      if (offset > 10000) break;
    }

    if (!bypassCache) {
      _cachedVendorsDirectory =
          out.map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
    }
    return out;
  }

  /// True when `/api/vendors/all` is the legacy payload (no filter fields).
  static bool directoryRowsNeedFilterEnrichment(
    List<Map<String, dynamic>> rows,
  ) {
    if (rows.isEmpty) return false;
    final sample = rows.first;
    return !sample.containsKey('location') &&
        !sample.containsKey('offeringPrices') &&
        !sample.containsKey('offering_prices');
  }

  /// Lightweight vendor slice for the home tab Activities strip (one request, no per-vendor offerings fan-out).
  Future<List<Map<String, dynamic>>> getHomeActivitiesVendors({
    int limit = 24,
    bool bypassCache = false,
  }) async {
    final res = await _client.get(
      '/api/vendors/all?limit=$limit&offset=0',
      bypassCache: bypassCache,
    );
    return _directoryItemsFromResponse(res);
  }

  /// Activities directory with location, prices, and capacity for smart filters.
  ///
  /// Uses `/api/vendors/all` when the backend returns filter fields; otherwise
  /// merges rows from per-category vendor lists (works on older deployed APIs).
  Future<List<Map<String, dynamic>>> getActivitiesVendorDirectory({
    bool bypassCache = false,
  }) async {
    if (!bypassCache && _cachedVendorsDirectory != null) {
      final cached = _cachedVendorsDirectory!
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      if (!directoryRowsNeedFilterEnrichment(cached)) {
        return _backfillVendorOfferingPricesIfMissing(
          cached,
          bypassCache: false,
        );
      }
    }

    var directory = await getAllVendorsForDirectory(bypassCache: bypassCache);
    if (directoryRowsNeedFilterEnrichment(directory)) {
      final categories =
          await getVendorCategoriesRaw(bypassCache: bypassCache);
      directory = await _enrichVendorDirectoryForFilters(
        directory,
        categories,
        bypassCache: bypassCache,
      );
    }
    directory = await _backfillVendorOfferingPricesIfMissing(
      directory,
      bypassCache: bypassCache,
    );
    if (!bypassCache) {
      _cachedVendorsDirectory = directory
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    return directory;
  }

  static bool _vendorRowNeedsOfferingPriceBackfill(Map<String, dynamic> row) {
    if (vendorOfferingPrices(row).isNotEmpty) return false;
    final min = row['priceRangeMin'] ?? row['price_range_min'];
    final max = row['priceRangeMax'] ?? row['price_range_max'];
    return min == null && max == null;
  }

  Future<List<Map<String, dynamic>>> _backfillVendorOfferingPricesIfMissing(
    List<Map<String, dynamic>> directory, {
    required bool bypassCache,
  }) async {
    final byId = <String, Map<String, dynamic>>{
      for (final row in directory)
        if ((row['id'] ?? '').toString().trim().isNotEmpty)
          (row['id'] ?? '').toString(): Map<String, dynamic>.from(row),
    };
    final needIds = byId.entries
        .where((e) => _vendorRowNeedsOfferingPriceBackfill(e.value))
        .map((e) => e.key)
        .toList();
    if (needIds.isEmpty) return directory;

    const batchSize = 8;
    for (var i = 0; i < needIds.length; i += batchSize) {
      final end = (i + batchSize < needIds.length) ? i + batchSize : needIds.length;
      final batch = needIds.sublist(i, end);
      await Future.wait(
        batch.map((id) async {
          try {
            final items =
                await getVendorOfferingsList(id, bypassCache: bypassCache);
            if (items.isEmpty) return;
            final row = byId[id];
            if (row == null) return;
            row['offerings'] = items;
            final prices = vendorOfferingPrices(row);
            if (prices.isNotEmpty) {
              row['offeringPrices'] = prices;
            }
          } catch (_) {}
        }),
      );
    }

    return byId.values.toList(growable: false)
      ..sort(
        (a, b) => (a['businessName'] ?? a['name'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo(
              (b['businessName'] ?? b['name'] ?? '').toString().toLowerCase(),
            ),
      );
  }

  Future<List<Map<String, dynamic>>> _enrichVendorDirectoryForFilters(
    List<Map<String, dynamic>> directory,
    List<Map<String, dynamic>> categories, {
    required bool bypassCache,
  }) async {
    final byId = <String, Map<String, dynamic>>{
      for (final row in directory)
        if ((row['id'] ?? '').toString().trim().isNotEmpty)
          (row['id'] ?? '').toString(): Map<String, dynamic>.from(row),
    };

    final categoryIds = categories
        .map((c) => (c['id'] ?? '').toString().trim())
        .where((id) => id.isNotEmpty)
        .toList();

    final responses = await Future.wait<Map<String, dynamic>>(
      categoryIds.map((id) async {
        try {
          return await getVendorsByCategory(id, bypassCache: bypassCache);
        } catch (_) {
          return <String, dynamic>{};
        }
      }),
    );

    for (final res in responses) {
      final items = res['items'] as List<dynamic>? ?? [];
      for (final raw in items) {
        if (raw is! Map) continue;
        final rich = Map<String, dynamic>.from(raw);
        final id = (rich['id'] ?? '').toString().trim();
        if (id.isEmpty) continue;
        byId[id] = _mergeVendorDirectoryFilterFields(byId[id], rich);
      }
    }

    final out = byId.values.toList(growable: false)
      ..sort(
        (a, b) => (a['businessName'] ?? a['name'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo(
              (b['businessName'] ?? b['name'] ?? '').toString().toLowerCase(),
            ),
      );
    return out;
  }

  static Map<String, dynamic> _mergeVendorDirectoryFilterFields(
    Map<String, dynamic>? base,
    Map<String, dynamic> rich,
  ) {
    final out = Map<String, dynamic>.from(base ?? rich);
    void copyIfPresent(String camel, String snake) {
      if (rich[camel] != null) out[camel] = rich[camel];
      if (rich[snake] != null) out[snake] = rich[snake];
    }

    copyIfPresent('location', 'location');
    copyIfPresent('businessAddress', 'business_address');
    copyIfPresent('coverPhotoUrl', 'cover_photo_url');
    copyIfPresent('capacity', 'capacity');
    copyIfPresent('priceRangeMin', 'price_range_min');
    copyIfPresent('priceRangeMax', 'price_range_max');
    copyIfPresent('offeringPrices', 'offering_prices');
    copyIfPresent('activityCategories', 'activity_categories');
    copyIfPresent('categoryName', 'category_name');

    final offerings = rich['offerings'];
    if (offerings is List && offerings.isNotEmpty) {
      out['offerings'] = offerings;
      final prices = <num>[];
      for (final item in offerings) {
        if (item is! Map) continue;
        final raw = item['price'];
        if (raw is num) {
          prices.add(raw);
        } else if (raw != null) {
          final n = num.tryParse(raw.toString().replaceAll(',', ''));
          if (n != null) prices.add(n);
        }
      }
      if (prices.isNotEmpty) {
        out['offeringPrices'] = prices;
      }
    } else {
      final fromApi = rich['offeringPrices'] ?? rich['offering_prices'];
      if (fromApi != null) {
        out['offeringPrices'] = fromApi;
      }
    }

    if (out['name'] == null && out['businessName'] != null) {
      out['name'] = out['businessName'];
    }
    return out;
  }

  /// Shared client for [getVendorByIdMemo] so memo keys are global, not per-widget instance.
  static final InnApiService _vendorByIdMemoApi = InnApiService();
  static final Map<String, Future<Map<String, dynamic>?>> _vendorByIdMemoFutures =
      {};

  /// Clears memoized vendor profile futures (e.g. after logout).
  static void clearVendorByIdMemo() {
    _vendorByIdMemoFutures.clear();
  }

  /// Preload vendor profile for offline ticket rows ([PlanOfflineCache]).
  static void seedVendorByIdMemo(String id, Map<String, dynamic> vendor) {
    final key = id.trim();
    if (key.isEmpty) return;
    _vendorByIdMemoFutures[key] =
        Future<Map<String, dynamic>?>.value(Map<String, dynamic>.from(vendor));
  }

  /// GET /api/vendors/:id — fetch a single vendor's public profile.
  Future<Map<String, dynamic>?> getVendorById(String id,
      {bool bypassCache = false}) async {
    try {
      return await _client.get(
        '/api/vendors/${Uri.encodeComponent(id)}',
        bypassCache: bypassCache,
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// Stable [Future] per vendor id for [FutureBuilder] (same instance across rebuilds).
  /// When [bypassCache] is true, always hits the network (not memoized).
  Future<Map<String, dynamic>?> getVendorByIdMemo(String id,
      {bool bypassCache = false}) {
    final key = id.trim();
    if (key.isEmpty) return Future<Map<String, dynamic>?>.value(null);
    if (bypassCache) {
      return getVendorById(key, bypassCache: true);
    }
    return _vendorByIdMemoFutures.putIfAbsent(key, () {
      final future = _vendorByIdMemoApi.getVendorById(key, bypassCache: false);
      return future.then((result) {
        if (result == null) {
          _vendorByIdMemoFutures.remove(key);
        }
        return result;
      }).catchError((Object error, StackTrace stackTrace) {
        _vendorByIdMemoFutures.remove(key);
        return Future<Map<String, dynamic>?>.error(error, stackTrace);
      });
    });
  }

  /// GET /api/plans/public — list all public (published, non-cancelled) plans from all hosts.
  /// Do not pass excludeHostUserId so the backend returns every public plan.
  Future<Map<String, dynamic>> getPublicPlans(
      {String? excludeHostUserId, bool bypassCache = false}) async {
    if (excludeHostUserId != null && excludeHostUserId.isNotEmpty) {
      final q =
          '?excludeHostUserId=${Uri.encodeComponent(excludeHostUserId)}';
      return _client.get('/api/plans/public$q', bypassCache: bypassCache);
    }
    return _client.get('/api/plans/public', bypassCache: bypassCache);
  }

  /// GET /api/plans/:planId/join-requests/me — my join request for a plan (if any).
  Future<Map<String, dynamic>?> getMyJoinRequest(String planId) async {
    try {
      return await _client.get('/api/plans/$planId/join-requests/me');
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// POST /api/plans/:planId/invites — create invites (body: { "inviteeUids": [...] }).
  Future<void> createInvites(String planId, List<String> inviteeUids) async {
    await _client.post(
      '/api/plans/$planId/invites',
      body: {'inviteeUids': inviteeUids},
    );
  }

  /// GET /api/plans/:planId/invites
  Future<List<dynamic>> getInvitesForPlan(String planId) async {
    final res = await _client.get('/api/plans/$planId/invites');
    return (res['items'] as List<dynamic>?) ??
        (res['invites'] as List<dynamic>?) ??
        [];
  }

  /// PATCH /api/plans/invites/:inviteId — respond (body: { "status": "accepted"|"declined" }).
  Future<void> respondToInvite(String inviteId, String status) async {
    await _client.patch(
      '/api/plans/invites/${Uri.encodeComponent(inviteId)}',
      body: {'status': status},
    );
  }

  /// POST /api/plans/:planId/join-requests — create join request (requester from token).
  Future<void> createJoinRequest(String planId) async {
    await _client.post('/api/plans/$planId/join-requests');
  }

  /// GET /api/vendors/categories — list dynamic vendor categories
  Future<List<String>> getVendorCategories({bool bypassCache = false}) async {
    final res = await _client.get(
      '/api/vendors/categories',
      bypassCache: bypassCache,
    );
    final items = (res['items'] as List<dynamic>?) ?? [];
    return items.map((e) => (e['name'] ?? '').toString()).toList();
  }

  /// GET /api/vendors/categories — list vendor categories with full data (id + name).
  Future<List<Map<String, dynamic>>> getVendorCategoriesRaw(
      {bool bypassCache = false}) async {
    if (!bypassCache && _cachedVendorCategoriesRaw != null) {
      return _cachedVendorCategoriesRaw!
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    final res = await _client.get(
      '/api/vendors/categories',
      bypassCache: bypassCache,
    );
    final items = (res['items'] as List<dynamic>?) ?? [];
    final out = items
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList(growable: false);
    if (!bypassCache) {
      _cachedVendorCategoriesRaw =
          out.map((e) => Map<String, dynamic>.from(e)).toList(growable: false);
    }
    return out;
  }

  /// GET /api/admin/categories — plan categories managed from dashboard.
  ///
  /// Returns empty when this endpoint is not accessible for current role so
  /// callers can fallback safely.
  Future<List<Map<String, dynamic>>> getPlanCategoriesRaw({
    bool bypassCache = false,
  }) async {
    if (!bypassCache && _cachedPlanCategoriesRaw != null) {
      return _cachedPlanCategoriesRaw!
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    }
    try {
      final res = await _client.get(
        '/api/admin/categories',
        bypassCache: bypassCache,
      );
      final items = (res['items'] as List<dynamic>?) ??
          (res['categories'] as List<dynamic>?) ??
          const <dynamic>[];
      final out = items
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
      if (!bypassCache) {
        _cachedPlanCategoriesRaw = out
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
      }
      return out;
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403 || e.statusCode == 404) {
        return const <Map<String, dynamic>>[];
      }
      rethrow;
    }
  }

  /// GET /api/plans/:planId/join-requests
  Future<List<dynamic>> getJoinRequestsForPlan(String planId) async {
    final res = await _client.get('/api/plans/$planId/join-requests');
    return (res['items'] as List<dynamic>?) ??
        (res['requests'] as List<dynamic>?) ??
        [];
  }

  /// PATCH /api/plans/join-requests/:requestId — approve (body: { "status": "approved" }).
  Future<void> approveJoinRequest(String requestId) async {
    await _client.patch('/api/plans/join-requests/$requestId',
        body: {'status': 'approved'});
  }

  /// PATCH /api/plans/join-requests/:requestId — reject (body: { "status": "rejected" }).
  Future<void> rejectJoinRequest(String requestId) async {
    await _client.patch('/api/plans/join-requests/$requestId',
        body: {'status': 'rejected'});
  }

  // ─── Split payments (host splits upfront cost across joined users) ───────

  /// In-memory GET cache to avoid repeat network/DB work when reopening Who’s-in, etc.
  static final Map<String, _SplitPaymentsCacheEntry> _splitPaymentsGetCache = {};
  static const Duration _splitPaymentsGetTtl = Duration(seconds: 60);

  static String _splitPaymentsCacheKeyPlan(String planId) =>
      'split:plan:${planId.trim()}';
  static String _splitPaymentsCacheKeyActivity(String listingId) =>
      'split:pubact:${listingId.trim()}';

  /// Clears split-payment GET cache (call on sign-out; also cleared after mutations).
  static void clearSplitPaymentsCache() {
    _splitPaymentsGetCache.clear();
  }

  /// GET /api/split-payments/plans/:planId — eligible users + requests (host sees all).
  Future<Map<String, dynamic>> getPlanSplitPayments(String planId) async {
    final key = _splitPaymentsCacheKeyPlan(planId);
    final now = DateTime.now();
    final hit = _splitPaymentsGetCache[key];
    if (hit != null &&
        now.difference(hit.fetchedAt) < _splitPaymentsGetTtl) {
      return Map<String, dynamic>.from(hit.data);
    }
    final data = await _client.get(
      '/api/split-payments/plans/${Uri.encodeComponent(planId)}',
    );
    _splitPaymentsGetCache[key] = _SplitPaymentsCacheEntry(
      Map<String, dynamic>.from(data),
      now,
    );
    return data;
  }

  /// POST /api/split-payments/plans/:planId — body: totalAmount, payerUserIds.
  Future<Map<String, dynamic>> postPlanSplitPayments(
    String planId, {
    required double totalAmount,
    required List<String> payerUserIds,
  }) async {
    final res = await _client.post(
      '/api/split-payments/plans/${Uri.encodeComponent(planId)}',
      body: {
        'totalAmount': totalAmount,
        'payerUserIds': payerUserIds,
      },
    );
    _splitPaymentsGetCache.remove(_splitPaymentsCacheKeyPlan(planId));
    return res;
  }

  /// GET /api/split-payments/public-activities/:listingId
  Future<Map<String, dynamic>> getPublicActivitySplitPayments(
    String listingId) async {
    final key = _splitPaymentsCacheKeyActivity(listingId);
    final now = DateTime.now();
    final hit = _splitPaymentsGetCache[key];
    if (hit != null &&
        now.difference(hit.fetchedAt) < _splitPaymentsGetTtl) {
      return Map<String, dynamic>.from(hit.data);
    }
    final data = await _client.get(
      '/api/split-payments/public-activities/${Uri.encodeComponent(listingId)}',
    );
    _splitPaymentsGetCache[key] = _SplitPaymentsCacheEntry(
      Map<String, dynamic>.from(data),
      now,
    );
    return data;
  }

  /// POST /api/split-payments/public-activities/:listingId
  Future<Map<String, dynamic>> postPublicActivitySplitPayments(
    String listingId, {
    required double totalAmount,
    required List<String> payerUserIds,
  }) async {
    final res = await _client.post(
      '/api/split-payments/public-activities/${Uri.encodeComponent(listingId)}',
      body: {
        'totalAmount': totalAmount,
        'payerUserIds': payerUserIds,
      },
    );
    _splitPaymentsGetCache.remove(_splitPaymentsCacheKeyActivity(listingId));
    return res;
  }

  /// PATCH /api/split-payments/requests/:requestId — host only; status paid|unpaid.
  Future<Map<String, dynamic>> patchSplitPaymentRequest(
    String requestId, {
    required String status,
  }) async {
    final res = await _client.patch(
      '/api/split-payments/requests/${Uri.encodeComponent(requestId)}',
      body: {'status': status},
    );
    // Request id does not encode plan/listing; invalidate all split GET caches.
    clearSplitPaymentsCache();
    return res;
  }

  // ─── Bookings (reservation slots) ─────────────────────────────────────────

  /// POST /api/bookings — reserve a slot. Body: { "planActivityId": "uuid" }. Throws on 409 (already reserved).
  Future<Map<String, dynamic>> createBooking(String planActivityId) async {
    return _client.post(
      '/api/bookings',
      body: {'planActivityId': planActivityId},
    );
  }

  /// GET /api/bookings/:id — booking owner only (poll Paymob / payment status).
  Future<Map<String, dynamic>> getBooking(String bookingId) async {
    return _client.get('/api/bookings/${Uri.encodeComponent(bookingId)}');
  }

  /// POST /api/bookings — direct vendor reservation (no plan). [paymentMethod] `cash` (default) or `card` (Paymob).
  Future<Map<String, dynamic>> createDirectVendorBooking({
    required String vendorId,
    required String vendorOfferingId,
    required String scheduledStartIso,
    String? scheduledEndIso,
    String paymentMethod = 'cash',
  }) async {
    return _client.post('/api/bookings', body: {
      'vendorId': vendorId,
      'vendorOfferingId': vendorOfferingId,
      'scheduledStart': scheduledStartIso,
      if (scheduledEndIso != null) 'scheduledEnd': scheduledEndIso,
      'paymentMethod': paymentMethod,
    });
  }

  /// PATCH /api/bookings/:id — user marks cash / in-person payment done for direct bookings only.
  Future<Map<String, dynamic>> markDirectBookingPaymentPaid(String bookingId) async {
    return _client.patch(
      '/api/bookings/${Uri.encodeComponent(bookingId)}',
      body: {'markDirectPaymentPaid': true},
    );
  }

  /// GET /api/bookings/:id/public-activity — host: join requests for this direct booking.
  Future<Map<String, dynamic>> getBookingPublicActivity(String bookingId) async {
    return _client.get(
      '/api/bookings/${Uri.encodeComponent(bookingId)}/public-activity',
    );
  }

  /// PATCH /api/bookings/:id — public vs private activity listing (direct bookings; booking owner only).
  Future<Map<String, dynamic>> patchBookingPublicActivityVisibility({
    required String bookingId,
    required bool isPublic,
  }) async {
    return _client.patch(
      '/api/bookings/${Uri.encodeComponent(bookingId)}',
      body: {
        'publicActivityVisibility': isPublic ? 'public' : 'private',
      },
    );
  }

  /// PATCH /api/public-activities/join-requests/:requestId — host accepts/rejects join request.
  Future<Map<String, dynamic>> patchPublicActivityJoinRequest(
    String requestId,
    String status,
  ) async {
    return _client.patch(
      '/api/public-activities/join-requests/${Uri.encodeComponent(requestId)}',
      body: {'status': status},
    );
  }

  /// PATCH /api/bookings/:id — cancel a reservation. Body: { "status": "cancelled" }. Only the user who booked can cancel.
  Future<Map<String, dynamic>> cancelBooking(String bookingId) async {
    return _client.patch(
      '/api/bookings/${Uri.encodeComponent(bookingId)}',
      body: {'status': 'cancelled'},
    );
  }

  /// POST /api/bookings/:id/check-in — vendor marks guest checked in (sets checked_in_at).
  Future<Map<String, dynamic>> vendorMarkBookingCheckedIn(String bookingId) async {
    return _client.post('/api/bookings/$bookingId/check-in', body: {});
  }

  /// GET /api/users/me/bookings — current user's reservations.
  Future<List<dynamic>> getMyBookings() async {
    // Ratings can change immediately after submit; always bypass intermediaries cache.
    final res = await _client.get(
      '/api/users/me/bookings',
      bypassCache: true,
    );
    return _listFromResponse(res, keys: ['items', 'bookings', 'data']);
  }

  /// GET /api/users/me/active-tickets/count — lightweight count for home card visibility.
  Future<int> getMyActiveTicketCount() async {
    final res = await _client.get(
      '/api/users/me/active-tickets/count',
      bypassCache: true,
    );
    final raw = res['count'] ?? res['data']?['count'];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  /// GET /api/users/me/active-tickets — bookings + accepted plan joins + accepted public activities.
  Future<List<dynamic>> getMyActiveTickets({bool summary = true}) async {
    final path = summary
        ? '/api/users/me/active-tickets?fields=summary'
        : '/api/users/me/active-tickets';
    final res = await _client.get(
      path,
      bypassCache: true,
    );
    return _listFromResponse(res, keys: ['items', 'data']);
  }

  /// GET /api/users/me/tickets-feed — parallel tickets tab payload.
  Future<Map<String, dynamic>> getMyTicketsFeed() async {
    final res = await _client.get(
      '/api/users/me/tickets-feed',
      bypassCache: true,
    );
    return res;
  }

  /// GET /api/users/me/past-tickets — finished direct bookings + past public-activity joins.
  Future<List<dynamic>> getMyPastTickets() async {
    final res = await _client.get(
      '/api/users/me/past-tickets',
      bypassCache: true,
    );
    return _listFromResponse(res, keys: ['items', 'data']);
  }

  /// GET /api/vendors/me/bookings — current vendor's reservations (schedule + revenue).
  ///
  /// Backend: return every IN/direct booking for this vendor (exclude external blocks
  /// or set `scheduleType: "external"`). Each row should include at minimum:
  /// - `id`, `scheduledStart`, `scheduleType` (`in` | `direct` | `external`)
  /// - `bookingStatus` / `status` (`confirmed`, `cancelled`, …)
  /// - `lineAmountEgp` or `linePrice` (EGP, > 0 for paid revenue)
  /// - `paymentStatus` (`paid` | `pending` | `unpaid`) and/or `directPaymentPaidAt`
  /// - `paymentMethod` (`card` | `cash`) — cash counts only after `directPaymentPaidAt`
  /// - `guestName`, `guestProfilePhotoUrl`, `activityName` / `offeringTitle` (display)
  Future<List<dynamic>> getVendorBookings() async {
    final res = await _client.get('/api/vendors/me/bookings');
    return _listFromResponse(res, keys: ['items', 'bookings', 'data']);
  }

  Future<Map<String, dynamic>> createVendorExternalSlot({
    required String scheduledStart,
    String? scheduledEnd,
    String? note,
  }) async {
    return _client.post('/api/vendors/me/external-slots', body: {
      'scheduledStart': scheduledStart,
      if (scheduledEnd != null) 'scheduledEnd': scheduledEnd,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
  }

  Future<void> deleteVendorExternalSlot(String externalSlotId) async {
    await _client.delete('/api/vendors/me/external-slots/$externalSlotId');
  }

  static List<dynamic> _listFromResponse(Map<String, dynamic> res,
      {List<String> keys = const ['items']}) {
    for (final k in keys) {
      final v = res[k];
      if (v is List) return v;
      if (v is Map && (v['items'] != null || v['bookings'] != null)) {
        final list = v['items'] ?? v['bookings'];
        if (list is List) return list;
      }
    }
    return [];
  }

  // ─── Questionnaire (create-plan flow) ────────────────────────────────────

  /// GET /api/questionnaire — active questionnaire with questions (for dynamic create-plan steps).
  /// Returns null if no active questionnaire (404). Session-cached until [invalidateQuestionnaireCache].
  Future<Map<String, dynamic>?> getQuestionnaire() async {
    if (_questionnaireCacheInitialized) {
      final c = _cachedQuestionnaire;
      return c == null ? null : Map<String, dynamic>.from(c);
    }
    try {
      final data = await _client.get('/api/questionnaire');
      _cachedQuestionnaire = Map<String, dynamic>.from(data);
      _questionnaireCacheInitialized = true;
      return Map<String, dynamic>.from(_cachedQuestionnaire!);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        _cachedQuestionnaire = null;
        _questionnaireCacheInitialized = true;
        return null;
      }
      rethrow;
    }
  }

  // ─── Friends ────────────────────────────────────────────────────────────

  /// GET /api/friends/search?q=... — search users by name or username (substring match).
  Future<List<dynamic>> searchUsers(String query) async {
    final res = await _client.get(
      '/api/friends/search?q=${Uri.encodeComponent(query)}',
    );
    return (res['items'] as List<dynamic>?) ??
        (res['users'] as List<dynamic>?) ??
        [];
  }

  /// POST /api/friends/requests — send request (body: { "toUserId": "..." }).
  /// Response may include `{ "becameFriends": true }` when the other user had already sent you a request.
  Future<Map<String, dynamic>> sendFriendRequest(String toUserId) async {
    return _client.post('/api/friends/requests', body: {'toUserId': toUserId});
  }

  /// POST /api/friends/requests/:requestId/accept
  Future<void> acceptFriendRequest(String requestId) async {
    await _client.post(
      '/api/friends/requests/${Uri.encodeComponent(requestId)}/accept',
    );
  }

  /// DELETE /api/friends/requests/:requestId — cancel or decline.
  Future<void> cancelFriendRequest(String requestId) async {
    await _client.delete(
      '/api/friends/requests/${Uri.encodeComponent(requestId)}',
    );
  }

  /// DELETE /api/friends/:otherUserId — remove friendship.
  Future<void> removeFriend(String otherUserId) async {
    await _client.delete(
      '/api/friends/${Uri.encodeComponent(otherUserId)}',
    );
  }

  /// GET /api/friends/check?userId=:otherUserId — are we friends? Returns { "friends": true|false }.
  Future<bool> areFriends(String otherUserId) async {
    final res = await _client.get(
      '/api/friends/check?userId=${Uri.encodeComponent(otherUserId)}',
    );
    return res['friends'] as bool? ?? false;
  }

  /// GET /api/friends/discover — users to add (excludes friends and pending requests).
  Future<({List<dynamic> items, bool hasMore})> getDiscoverUsers({
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _client.get(
      '/api/friends/discover?limit=$limit&offset=$offset',
    );
    final items = (res['items'] as List<dynamic>?) ??
        (res['users'] as List<dynamic>?) ??
        [];
    final hasMore = res['hasMore'] == true || res['has_more'] == true;
    return (items: items, hasMore: hasMore);
  }

  static List<dynamic> _friendListItemsFromMap(Map<String, dynamic> res) {
    final raw = res['items'] ?? res['friends'] ?? res['requests'];
    if (raw is List) return raw;
    return [];
  }

  /// Tries paths in order (404 → next), for older deploys on `/api` vs `/api/v1`.
  Future<Map<String, dynamic>> _getFirstAvailable(
    List<String> paths, {
    bool bypassCache = false,
    int? maxAttempts,
  }) async {
    ApiException? last;
    for (var i = 0; i < paths.length; i++) {
      try {
        return await _client.get(
          paths[i],
          bypassCache: bypassCache,
          maxAttempts: maxAttempts,
        );
      } on ApiException catch (e) {
        last = e;
        if (e.statusCode == 404 && i < paths.length - 1) continue;
        rethrow;
      }
    }
    throw last ??
        ApiException(
          statusCode: 0,
          code: 'NETWORK_ERROR',
          message: 'Request failed',
        );
  }

  /// GET /api/friends — list friend summaries (id, name, username, photo).
  Future<List<dynamic>> getFriends({
    bool bypassCache = false,
    int? maxAttempts,
  }) async {
    final res = await _getFirstAvailable(
      ['/api/friends', '/api/v1/friends'],
      bypassCache: bypassCache,
      maxAttempts: maxAttempts,
    );
    return _friendListItemsFromMap(res);
  }

  /// GET /api/friends/count — friend count only (profile header).
  Future<int> getFriendsCount({bool bypassCache = false}) async {
    final res = await _client.get(
      '/api/friends/count',
      bypassCache: bypassCache,
    );
    return countFieldFromMap(res) ?? 0;
  }

  /// GET /api/users/:uid/friends/count — friend count for another user (friends only).
  Future<int> getUserFriendsCount(String uid) async {
    final id = uid.trim();
    if (id.isEmpty) return 0;
    final encoded = Uri.encodeComponent(id);
    final res = await _client.get(
      '/api/users/$encoded/friends/count',
      bypassCache: true,
    );
    return countFieldFromMap(res) ?? 0;
  }

  /// GET /api/users/:uid/friends — friend list for another user (friends only).
  Future<List<dynamic>> getUserFriends(
    String uid, {
    bool bypassCache = false,
  }) async {
    final id = uid.trim();
    if (id.isEmpty) return [];
    final encoded = Uri.encodeComponent(id);
    final res = await _client.get(
      '/api/users/$encoded/friends',
      bypassCache: bypassCache,
    );
    return _friendListItemsFromMap(res);
  }

  /// GET /api/friends/requests/received
  Future<List<dynamic>> getReceivedRequests({int? maxAttempts}) async {
    final res = await _getFirstAvailable(
      [
        '/api/friends/requests/received',
        '/api/v1/friends/requests/received',
      ],
      maxAttempts: maxAttempts,
    );
    return _friendListItemsFromMap(res);
  }

  /// GET /api/friends/requests/sent
  Future<List<dynamic>> getSentRequests({int? maxAttempts}) async {
    final res = await _getFirstAvailable(
      [
        '/api/friends/requests/sent',
        '/api/v1/friends/requests/sent',
      ],
      maxAttempts: maxAttempts,
    );
    return _friendListItemsFromMap(res);
  }

  /// GET /api/banners — list active banners for home screen.
  /// Uses home feed session cache when fresh ([loadHomeFeed]).
  Future<List<dynamic>> getBanners({bool bypassCache = false}) async {
    if (!bypassCache && _homeFeedCacheValid()) {
      return List<dynamic>.from(_cachedHomeFeed!.banners);
    }
    final decoded = await _client.getJson(
      '/api/banners',
      bypassCache: bypassCache,
    );
    if (decoded == null) return [];
    if (decoded is List<dynamic>) return decoded;
    if (decoded is Map<String, dynamic>) {
      return (decoded['items'] as List<dynamic>?) ??
          (decoded['banners'] as List<dynamic>?) ??
          [];
    }
    return [];
  }

  // ─── Vendor Offerings ──────────────────────────────────────────────────

  /// GET /api/vendors/:id/offerings — list a vendor's offerings.
  Future<List<dynamic>> getVendorOfferings(String vendorId,
      {bool bypassCache = false}) async {
    final res = await _client.get(
      '/api/vendors/$vendorId/offerings',
      bypassCache: bypassCache,
    );
    return (res['items'] as List<dynamic>?) ?? [];
  }

  /// Same as [getVendorOfferings] with stable `Map` typing (booking / vendor detail screens).
  Future<List<Map<String, dynamic>>> getVendorOfferingsList(String vendorId,
      {bool bypassCache = false}) async {
    final raw =
        await getVendorOfferings(vendorId, bypassCache: bypassCache);
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  /// GET /api/public-activities — open future public activity listings.
  ///
  /// Default `fields=feed` (lighter payload). Set [fields] to `full` for legacy shape.
  /// Pages until `hasMore` is false (cap [maxItems]).
  Future<List<Map<String, dynamic>>> listPublicActivities({
    bool bypassCache = false,
    String fields = 'feed',
    int maxItems = 200,
  }) async {
    const pageSize = 40;
    var offset = 0;
    final out = <Map<String, dynamic>>[];
    final fieldsParam = Uri.encodeQueryComponent(fields.trim().isEmpty ? 'feed' : fields);

    while (out.length < maxItems) {
      final limit = (maxItems - out.length).clamp(1, pageSize);
      final res = await _client.get(
        '/api/public-activities?fields=$fieldsParam&limit=$limit&offset=$offset',
        bypassCache: bypassCache,
      );
      final raw = (res['items'] as List<dynamic>?) ?? [];
      for (final item in raw) {
        if (item is Map) {
          out.add(Map<String, dynamic>.from(item));
        }
      }
      final meta = res['meta'];
      final hasMore = meta is Map && meta['hasMore'] == true;
      if (!hasMore || raw.isEmpty) break;
      offset += limit;
    }

    return out;
  }

  /// GET /api/public-activities/mine — current user's public listings (host).
  ///
  /// [includeAll] loads active + past/closed listings for profile (`scope=all`).
  /// Server merges hosted listings from direct bookings; no client-side booking fan-out.
  Future<List<Map<String, dynamic>>> listMyPublicActivities({
    required String hostUserId,
    bool bypassCache = true,
    bool summary = true,
    bool includeAll = false,
    /// Use `profile` for scope=all (avatars, no heavy joined_participants JSON).
    String? fields,
  }) async {
    final uid = hostUserId.trim();
    if (uid.isEmpty) return [];

    try {
      final fieldsParam = fields ??
          (includeAll ? 'full' : (summary ? 'summary' : 'full'));
      final query = <String>[
        if (fieldsParam.isNotEmpty) 'fields=$fieldsParam',
        if (includeAll) 'scope=all',
      ];
      final path = query.isEmpty
          ? '/api/public-activities/mine'
          : '/api/public-activities/mine?${query.join('&')}';
      final res = await _client.get(
        path,
        bypassCache: includeAll ? true : bypassCache,
      );
      final items = _publicActivityItemsFromMap(res);
      if (!includeAll) return items;

      final publicOnly =
          PublicActivityListingUtils.onlyListedPublicHosted(items);
      if (publicOnly.isNotEmpty) {
        return _sortPublicListingsForProfile(publicOnly);
      }
      // Server returned nothing (often missing host_user_id in DB) — one booking pass only.
      return _mergeHostedPublicActivitiesFromBookings(
        existing: publicOnly,
        bypassCache: true,
      );
    } on ApiException catch (e) {
      if (_shouldFallbackMyPublicActivities(e)) {
        final fallback = await _filterPublicActivitiesForHost(
          uid,
          bypassCache: bypassCache,
        );
        if (includeAll && fallback.isEmpty) {
          return _mergeHostedPublicActivitiesFromBookings(
            existing: fallback,
            bypassCache: bypassCache,
          );
        }
        final scoped = includeAll
            ? PublicActivityListingUtils.onlyListedPublicHosted(fallback)
            : fallback;
        return includeAll ? _sortPublicListingsForProfile(scoped) : scoped;
      }
      return [];
    } catch (_) {
      return [];
    }
  }

  /// GET /api/public-activities/joined — accepted join listings for profile (not hosted by user).
  Future<List<Map<String, dynamic>>> listMyJoinedPublicActivities({
    bool bypassCache = true,
    bool summary = false,
    bool includeAll = true,
    String? fields,
  }) async {
    var usedFallback = false;
    List<Map<String, dynamic>> items = [];
    try {
      final fieldsParam = fields ??
          (includeAll ? 'full' : (summary ? 'summary' : 'full'));
      final query = <String>[
        if (fieldsParam.isNotEmpty) 'fields=$fieldsParam',
        if (includeAll) 'scope=all',
      ];
      final path = query.isEmpty
          ? '/api/public-activities/joined'
          : '/api/public-activities/joined?${query.join('&')}';
      final res = await _client.get(
        path,
        bypassCache: includeAll ? true : bypassCache,
      );
      items = _publicActivityItemsFromMap(res);
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        usedFallback = true;
      } else {
        return [];
      }
    } catch (_) {
      usedFallback = true;
    }

    if (usedFallback || items.isEmpty) {
      final fallback = await _joinedPublicActivitiesFromTickets(
        includeAll: includeAll,
      );
      if (fallback.isNotEmpty) {
        items = _mergePublicListingRows(items, fallback);
      }
    }

    return includeAll ? _sortPublicListingsForProfile(items) : items;
  }

  /// Profile header: hosted public activity count (`scope=all`, `fields=count`).
  Future<int> getMyHostedPublicActivityCount({required String hostUserId}) async {
    try {
      final res = await _client.get(
        '/api/public-activities/mine?scope=all&fields=count',
        bypassCache: true,
      );
      return countFieldFromMap(
            res,
            keys: const ['count', 'hostedCount', 'hosted_count'],
          ) ??
          0;
    } on ApiException {
      final uid = hostUserId.trim();
      if (uid.isEmpty) return 0;
      final items = await listMyPublicActivities(
        hostUserId: uid,
        includeAll: true,
        fields: 'profile',
      );
      return items.length;
    }
  }

  /// Profile header: joined public activity count (`scope=all`, `fields=count`).
  Future<int> getMyJoinedPublicActivityCount() async {
    try {
      final res = await _client.get(
        '/api/public-activities/joined?scope=all&fields=count',
        bypassCache: true,
      );
      return countFieldFromMap(
            res,
            keys: const ['count', 'joinedCount', 'joined_count'],
          ) ??
          0;
    } on ApiException {
      final items = await listMyJoinedPublicActivities(
        includeAll: true,
        fields: 'profile',
      );
      return items.length;
    }
  }

  /// Hosted + joined counts for own profile (parallel).
  Future<({int hosted, int joined})> getMyPublicActivityCounts({
    required String hostUserId,
  }) async {
    final results = await Future.wait([
      getMyHostedPublicActivityCount(hostUserId: hostUserId),
      getMyJoinedPublicActivityCount(),
    ]);
    return (hosted: results[0], joined: results[1]);
  }

  /// Fallback when GET /public-activities/joined is missing or empty — uses tickets APIs
  /// that already surface accepted public-activity joins.
  Future<List<Map<String, dynamic>>> _joinedPublicActivitiesFromTickets({
    required bool includeAll,
  }) async {
    final listingIds = <String>{};

    void collectListingIds(List<dynamic> rows) {
      for (final raw in rows) {
        if (raw is! Map) continue;
        final row = Map<String, dynamic>.from(raw);
        final kind =
            (row['ticketKind'] ?? row['ticket_kind'] ?? '').toString().trim();
        if (kind != 'public_activity') continue;
        final listingId =
            (row['listingId'] ?? row['listing_id'] ?? '').toString().trim();
        if (listingId.isNotEmpty) listingIds.add(listingId);
      }
    }

    try {
      collectListingIds(await getMyActiveTickets(summary: true));
      if (includeAll) {
        collectListingIds(await getMyPastTickets());
      }
    } catch (_) {
      return [];
    }

    if (listingIds.isEmpty) return [];

    final fetched = await Future.wait(
      listingIds.map((listingId) async {
        try {
          return await getPublicActivityByIdForViewer(listingId);
        } catch (_) {
          return null;
        }
      }),
    );
    return fetched
        .whereType<Map<String, dynamic>>()
        .where((m) => m.isNotEmpty)
        .map((m) => Map<String, dynamic>.from(m))
        .toList(growable: false);
  }

  static List<Map<String, dynamic>> _mergePublicListingRows(
    List<Map<String, dynamic>> primary,
    List<Map<String, dynamic>> extra,
  ) {
    final byId = <String, Map<String, dynamic>>{};
    for (final row in primary) {
      final id = _publicListingId(row);
      if (id.isNotEmpty) byId[id] = row;
    }
    for (final row in extra) {
      final id = _publicListingId(row);
      if (id.isEmpty || byId.containsKey(id)) continue;
      byId[id] = row;
    }
    return byId.values.toList(growable: false);
  }

  /// Merges hosted + joined listings for own profile (deduped by listing id).
  static List<Map<String, dynamic>> mergeProfilePublicActivities({
    required List<Map<String, dynamic>> hosted,
    required List<Map<String, dynamic>> joined,
  }) {
    final byId = <String, Map<String, dynamic>>{};
    for (final row in hosted) {
      final id = _publicListingId(row);
      if (id.isNotEmpty) byId[id] = row;
    }
    for (final row in joined) {
      final id = _publicListingId(row);
      if (id.isEmpty || byId.containsKey(id)) continue;
      byId[id] = row;
    }
    return _sortPublicListingsForProfile(byId.values.toList(growable: false));
  }

  static Set<String> joinedPublicListingIds(List<Map<String, dynamic>> joined) {
    return joined
        .map(_publicListingId)
        .where((id) => id.isNotEmpty)
        .toSet();
  }

  /// Re-fetches listings that lack joiner display names (feed/profile payloads).
  Future<List<Map<String, dynamic>>> enrichPublicActivityListingsForJoinedNames(
    List<Map<String, dynamic>> listings,
  ) async {
    if (listings.isEmpty) return listings;
    final out = await Future.wait(
      listings.map(_enrichListingJoinedNamesIfNeeded),
    );
    return out;
  }

  Future<Map<String, dynamic>> _enrichListingJoinedNamesIfNeeded(
    Map<String, dynamic> row,
  ) async {
    final profile = _strListing(row, [
      'vendorProfilePhotoUrl',
      'vendor_profile_photo_url',
    ]);
    final cover = _strListing(row, [
      'vendorCoverPhotoUrl',
      'vendor_cover_photo_url',
    ]);
    final participants = PublicActivityParticipant.fromListingMap(
      row,
      vendorProfileUrl: profile,
      vendorCoverUrl: cover,
    );
    final joinedCountRaw = row['joinedCount'] ?? row['joined_count'];
    final joinedCount = joinedCountRaw is int
        ? joinedCountRaw
        : joinedCountRaw is num
            ? joinedCountRaw.toInt()
            : int.tryParse(joinedCountRaw?.toString() ?? '') ?? 0;
    final total = PublicActivityJoinedPresentation.totalJoinedCount(
      participants: participants,
      joinedCount: joinedCount,
    );
    if (total < 2) return row;

    final named = participants
        .where(PublicActivityJoinedPresentation.hasResolvableName)
        .length;
    if (named >= 2) return row;

    final listingId = _publicListingId(row);
    if (listingId.isEmpty) return row;

    try {
      final full = await getPublicActivityByIdForViewer(listingId);
      if (full == null || full.isEmpty) return row;
      final fullParticipants = PublicActivityParticipant.fromListingMap(
        full,
        vendorProfileUrl: profile,
        vendorCoverUrl: cover,
      );
      final fullNamed = fullParticipants
          .where(PublicActivityJoinedPresentation.hasResolvableName)
          .length;
      if (fullNamed > named) return full;
    } catch (_) {}
    return row;
  }

  static String _strListing(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  /// GET /api/public-activities/host/:uid — another user's hosted listings (friends only).
  Future<List<Map<String, dynamic>>> listPublicActivitiesForHost({
    required String hostUserId,
    bool bypassCache = true,
    bool summary = false,
    bool includeAll = true,
    String? fields,
  }) async {
    final uid = hostUserId.trim();
    if (uid.isEmpty) return [];

    final fieldsParam = fields ??
        (includeAll ? 'full' : (summary ? 'summary' : 'full'));
    final query = <String>[
      if (fieldsParam.isNotEmpty) 'fields=$fieldsParam',
      if (includeAll) 'scope=all',
    ];
    final querySuffix = query.isEmpty ? '' : '?${query.join('&')}';
    final encoded = Uri.encodeComponent(uid);
    final paths = [
      '/api/users/$encoded/public-activities$querySuffix',
      '/api/public-activities/host/$encoded$querySuffix',
    ];

    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      try {
        final res = await _client.get(path, bypassCache: bypassCache);
        final items = _publicActivityItemsFromMap(res);
        final scoped = includeAll
            ? PublicActivityListingUtils.onlyListedPublicHosted(items)
            : items;
        return includeAll ? _sortPublicListingsForProfile(scoped) : scoped;
      } on ApiException catch (e) {
        if (e.statusCode == 404 && i < paths.length - 1) continue;
        return [];
      } catch (_) {
        if (i < paths.length - 1) continue;
        return [];
      }
    }
    return [];
  }

  /// GET /api/public-activities/joined/:uid — self only (joined activities are private).
  Future<List<Map<String, dynamic>>> listPublicActivitiesJoinedForUser({
    required String userId,
    bool bypassCache = true,
    bool summary = false,
    bool includeAll = true,
    String? fields,
  }) async {
    final uid = userId.trim();
    if (uid.isEmpty) return [];

    final fieldsParam = fields ??
        (includeAll ? 'full' : (summary ? 'summary' : 'full'));
    final query = <String>[
      if (fieldsParam.isNotEmpty) 'fields=$fieldsParam',
      if (includeAll) 'scope=all',
    ];
    final querySuffix = query.isEmpty ? '' : '?${query.join('&')}';
    final encoded = Uri.encodeComponent(uid);
    final paths = [
      '/api/users/$encoded/joined-public-activities$querySuffix',
      '/api/public-activities/joined/$encoded$querySuffix',
    ];

    for (var i = 0; i < paths.length; i++) {
      final path = paths[i];
      try {
        final res = await _client.get(path, bypassCache: bypassCache);
        final items = _publicActivityItemsFromMap(res);
        return includeAll ? _sortPublicListingsForProfile(items) : items;
      } on ApiException catch (e) {
        if (e.statusCode == 404 && i < paths.length - 1) continue;
        return [];
      } catch (_) {
        if (i < paths.length - 1) continue;
        return [];
      }
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> _mergeHostedPublicActivitiesFromBookings({
    required List<Map<String, dynamic>> existing,
    required bool bypassCache,
  }) async {
    final byId = <String, Map<String, dynamic>>{};
    for (final row in existing) {
      final id = _publicListingId(row);
      if (id.isNotEmpty) byId[id] = row;
    }

    try {
      final bookings = await getMyBookings();
      for (final raw in bookings) {
        if (raw is! Map) continue;
        final booking = Map<String, dynamic>.from(raw);
        final bookingId = (booking['id'] ?? '').toString().trim();
        if (bookingId.isEmpty || !_isDirectHostedBooking(booking)) continue;

        try {
          final res = await getBookingPublicActivity(bookingId);
          final listedPublic =
              res['listedPublic'] == true || res['listed_public'] == true;
          final listingRaw = res['listing'];
          if (listingRaw is! Map) continue;
          var listing = Map<String, dynamic>.from(listingRaw);
          if (!listedPublic &&
              !PublicActivityListingUtils.wasListedPublic(listing)) {
            continue;
          }
          final listingId = _publicListingId(listing);
          if (listingId.isEmpty || byId.containsKey(listingId)) continue;
          // Booking endpoint returns raw listing row without joined_participants.
          try {
            final full = await getPublicActivityByIdForViewer(listingId);
            if (full != null && full.isNotEmpty) {
              listing = full;
            }
          } catch (_) {}
          byId[listingId] = listing;
        } catch (_) {}
      }
    } catch (_) {}

    return _sortPublicListingsForProfile(
      PublicActivityListingUtils.onlyListedPublicHosted(byId.values),
    );
  }

  static bool _isDirectHostedBooking(Map<String, dynamic> booking) {
    final planActivityId =
        booking['planActivityId'] ?? booking['plan_activity_id'];
    if (planActivityId != null &&
        planActivityId.toString().trim().isNotEmpty) {
      return false;
    }
    final status = (booking['status'] ?? '').toString().trim().toLowerCase();
    return status != 'cancelled';
  }

  static String _publicListingId(Map<String, dynamic> row) =>
      (row['id'] ?? row['listingId'] ?? row['listing_id'] ?? '')
          .toString()
          .trim();

  static List<Map<String, dynamic>> _sortPublicListingsForProfile(
    List<Map<String, dynamic>> items,
  ) {
    final sorted = List<Map<String, dynamic>>.from(items);
    sorted.sort((a, b) {
      final aActive = PublicActivityListingUtils.isActiveOpenListing(a);
      final bActive = PublicActivityListingUtils.isActiveOpenListing(b);
      if (aActive != bActive) return aActive ? -1 : 1;
      final aStart = PublicActivityListingUtils.scheduledStart(a);
      final bStart = PublicActivityListingUtils.scheduledStart(b);
      if (aStart == null && bStart == null) return 0;
      if (aStart == null) return 1;
      if (bStart == null) return -1;
      if (aActive && bActive) return aStart.compareTo(bStart);
      return bStart.compareTo(aStart);
    });
    return sorted;
  }

  bool _shouldFallbackMyPublicActivities(ApiException e) {
    // Only fall back to scanning the public feed when the dedicated endpoint is missing.
    // On 502/503/504 the server is overloaded or waking up — extra requests make it worse.
    if (e.statusCode == 404) return true;
    return e.code == 'INVALID_JSON';
  }

  List<Map<String, dynamic>> _publicActivityItemsFromMap(
    Map<String, dynamic> res,
  ) {
    final raw = res['items'] as List<dynamic>?;
    if (raw != null) {
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    // Misrouted GET /:id returns a single listing object (not a feed).
    final id = res['id']?.toString().trim() ?? '';
    final idLower = id.toLowerCase();
    if (id.isNotEmpty && idLower != 'mine' && idLower != 'joined') {
      return [Map<String, dynamic>.from(res)];
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> _filterPublicActivitiesForHost(
    String hostUserId, {
    required bool bypassCache,
  }) async {
    try {
      final all = await listPublicActivities(bypassCache: bypassCache);
      return all
          .where((l) => _publicListingHostUid(l) == hostUserId)
          .toList(growable: false);
    } catch (_) {
      return [];
    }
  }

  static String _publicListingHostUid(Map<String, dynamic> listing) {
    final host = listing['hostUserId'] ?? listing['host_user_id'];
    if (host != null && host.toString().trim().isNotEmpty) {
      return host.toString().trim();
    }
    final bookingUser = listing['bookingUserId'] ?? listing['booking_user_id'];
    return bookingUser?.toString().trim() ?? '';
  }

  /// GET /api/vendors/:vendorId/public-activities — open listings hosted at this venue.
  Future<List<Map<String, dynamic>>> listPublicActivitiesForVendor(
    String vendorId, {
    bool bypassCache = false,
  }) async {
    final id = vendorId.trim();
    if (id.isEmpty) return [];
    try {
      final res = await _client.get(
        '/api/vendors/${Uri.encodeComponent(id)}/public-activities',
        bypassCache: bypassCache,
      );
      final raw = (res['items'] as List<dynamic>?) ?? [];
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } on ApiException catch (e) {
      if (e.statusCode != 404) rethrow;
      final all = await listPublicActivities(bypassCache: bypassCache);
      return all
          .where(
            (row) =>
                (row['vendorId'] ?? row['vendor_id'] ?? '').toString().trim() ==
                id,
          )
          .toList();
    }
  }

  /// GET /api/public-activities/:id — one listing when the user may view it (host, joiner, split payer). 403/404 on failure.
  Future<Map<String, dynamic>?> getPublicActivityByIdForViewer(
    String listingId,
  ) async {
    try {
      final res = await _client.get(
        '/api/public-activities/${Uri.encodeComponent(listingId)}',
      );
      if (res.isEmpty) return null;
      return Map<String, dynamic>.from(res);
    } on ApiException catch (e) {
      if (e.statusCode == 403 || e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// GET /api/public-activities/:id/ticket — host or approved joiner check-in QR.
  Future<Map<String, dynamic>> getPublicActivityTicket(String listingId) async {
    return _client.get(
      '/api/public-activities/${Uri.encodeComponent(listingId)}/ticket',
    );
  }

  /// GET /api/bookings/:id/ticket — host check-in QR for a paid direct booking.
  Future<Map<String, dynamic>> getBookingCheckInTicket(String bookingId) async {
    return _client.get(
      '/api/bookings/${Uri.encodeComponent(bookingId)}/ticket',
    );
  }

  static final Map<String, Map<String, dynamic>?> _publicJoinRequestCache = {};
  static final Map<String, Future<Map<String, dynamic>?>>
      _publicJoinRequestInFlight = {};

  static void invalidatePublicJoinRequestCache([String? listingId]) {
    final id = listingId?.trim() ?? '';
    if (id.isEmpty) {
      _publicJoinRequestCache.clear();
      _publicJoinRequestInFlight.clear();
      return;
    }
    _publicJoinRequestCache.remove(id);
    _publicJoinRequestInFlight.remove(id);
  }

  /// GET /api/public-activities/:listingId/join-requests/me — current user's request (if any).
  /// Returns `null` when there is no row (404).
  Future<Map<String, dynamic>?> getMyPublicActivityJoinRequest(
    String listingId, {
    bool bypassCache = false,
  }) async {
    final id = listingId.trim();
    if (id.isEmpty) return null;

    if (!bypassCache) {
      if (_publicJoinRequestCache.containsKey(id)) {
        final cached = _publicJoinRequestCache[id];
        return cached == null ? null : Map<String, dynamic>.from(cached);
      }
      final inFlight = _publicJoinRequestInFlight[id];
      if (inFlight != null) return inFlight;
    }

    Future<Map<String, dynamic>?> fetch() async {
      try {
        final res = await _client.get(
          '/api/public-activities/${Uri.encodeComponent(id)}/join-requests/me',
        );
        return Map<String, dynamic>.from(res);
      } on ApiException catch (e) {
        if (e.statusCode == 404) return null;
        rethrow;
      }
    }

    final future = fetch();
    if (!bypassCache) {
      _publicJoinRequestInFlight[id] = future;
    }
    try {
      final result = await future;
      if (!bypassCache) {
        _publicJoinRequestCache[id] =
            result == null ? null : Map<String, dynamic>.from(result);
      }
      return result;
    } finally {
      if (!bypassCache) {
        _publicJoinRequestInFlight.remove(id);
      }
    }
  }

  /// POST /api/public-activities/:listingId/join-requests — request to join a listing.
  Future<Map<String, dynamic>> createPublicActivityJoinRequest(
    String listingId,
  ) async {
    final row = await _client.post(
      '/api/public-activities/${Uri.encodeComponent(listingId)}/join-requests',
      body: {},
    );
    invalidatePublicJoinRequestCache(listingId);
    return row;
  }

  /// DELETE join request — prefers [requestId], falls back to listing id.
  Future<void> cancelPublicActivityJoinRequest({
    required String listingId,
    String? requestId,
  }) async {
    final rid = requestId?.trim() ?? '';
    if (rid.isNotEmpty) {
      try {
        await _client.delete(
          '/api/public-activities/join-requests/${Uri.encodeComponent(rid)}',
        );
        invalidatePublicJoinRequestCache(listingId);
        return;
      } on ApiException catch (e) {
        if (e.statusCode != 404 && e.statusCode != 405) rethrow;
      }
    }
    await _client.delete(
      '/api/public-activities/${Uri.encodeComponent(listingId)}/join-requests/me',
    );
    invalidatePublicJoinRequestCache(listingId);
  }

  /// GET /api/vendors/me/hosted-plan-check-in?code=... — vendor resolves host plan QR / code.
  Future<Map<String, dynamic>> getVendorHostedPlanByCheckInCode(
      String code) async {
    return _client.get(
      '/api/vendors/me/hosted-plan-check-in?code=${Uri.encodeComponent(code)}',
    );
  }

  /// GET /api/vendors/me/ratings — authenticated partner's own ratings.
  Future<VendorRatingsPage> getMyVendorRatings({
    int limit = 50,
    int offset = 0,
  }) async {
    final res = await _client.get(
      '/api/vendors/me/ratings?limit=$limit&offset=$offset',
      bypassCache: true,
    );
    return parseVendorRatingsPage(res);
  }

  /// GET /api/vendors/:vendorId/ratings — list user ratings for a vendor.
  Future<List<Map<String, dynamic>>> getVendorRatings(
    String vendorId, {
    int limit = 50,
    int offset = 0,
    List<Map<String, dynamic>>? preloaded,
  }) async {
    final cached = preloaded;
    if (cached != null && cached.isNotEmpty) return cached;

    final res = await _client.get(
      '/api/vendors/${Uri.encodeComponent(vendorId)}/ratings'
      '?limit=$limit&offset=$offset',
      bypassCache: true,
    );
    return parseVendorRatingsList(res['items']);
  }

  /// Normalizes rating rows from GET /api/vendors/:id/ratings or vendor profile.
  static List<Map<String, dynamic>> parseVendorRatingsList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }

  /// Reads embedded `ratings` from GET /api/vendors/:id profile payload.
  static List<Map<String, dynamic>> parseVendorRatingsFromVendor(
    Map<String, dynamic>? vendor,
  ) {
    if (vendor == null || vendor.isEmpty) return const [];
    return parseVendorRatingsList(vendor['ratings']);
  }

  /// POST /api/vendors/:vendorId/ratings — submit post-trip user rating.
  Future<void> submitVendorRating({
    required String vendorId,
    required int stars,
    String? comment,
    String? hostedPlanId,
    required String bookingId,
  }) async {
    await _client.post(
      '/api/vendors/${Uri.encodeComponent(vendorId)}/ratings',
      body: {
        'stars': stars,
        if (comment != null && comment.trim().isNotEmpty)
          'comment': comment.trim(),
        if (hostedPlanId != null && hostedPlanId.trim().isNotEmpty)
          'hostedPlanId': hostedPlanId.trim(),
        'bookingId': bookingId.trim(),
      },
    );
    // Rating changes vendor aggregates; clear in-memory vendor/profile directories.
    invalidateVendorDirectoryCache();
    clearVendorByIdMemo();
  }

  /// POST /api/plans/:id/ratings — submit overall plan rating (1..5).
  Future<Map<String, dynamic>> submitPlanRating({
    required String planId,
    required int stars,
    String? comment,
  }) async {
    final res = await _client.post(
      '/api/plans/${Uri.encodeComponent(planId)}/ratings',
      body: {
        'stars': stars,
        if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
      },
    );
    final agg = res['aggregate'];
    if (agg is Map) {
      final aggregate = Map<String, dynamic>.from(agg);
      final avgRaw = aggregate['averageRating'] ?? aggregate['average_rating'];
      final cntRaw = aggregate['ratingCount'] ?? aggregate['rating_count'];
      final avg = avgRaw is num ? avgRaw.toDouble() : double.tryParse('$avgRaw');
      final cnt = cntRaw is num ? cntRaw.toInt() : int.tryParse('$cntRaw');
      if (avg != null && cnt != null && _cachedHomeFeed != null) {
        final curated = List<dynamic>.from(_cachedHomeFeed!.curated);
        var touched = false;
        for (var i = 0; i < curated.length; i++) {
          final row = curated[i];
          if (row is! Map) continue;
          final m = Map<String, dynamic>.from(row);
          final id = (m['id'] ?? '').toString().trim();
          if (id != planId.trim()) continue;
          m['averageRating'] = avg;
          m['ratingCount'] = cnt;
          curated[i] = m;
          touched = true;
          break;
        }
        if (touched) {
          final updated = InnHomeFeedData(
            curated: curated,
            banners: List<dynamic>.from(_cachedHomeFeed!.banners),
          );
          _applyHomeFeedToSessionCache(updated);
          await _persistHomeFeedToDisk(updated);
        }
      }
    }
    // Rebuild home cards from the updated session/disk feed right away.
    homeFeedRefreshNotifier.value++;
    return res;
  }

  /// POST /api/vendors/me/offerings — sync current vendor's offerings.
  ///
  /// Uses legacy `/api/...` only. Body matches [offerings.controller] `normalizeOfferings`.
  Future<void> syncVendorOfferings(List<Map<String, dynamic>> offerings) async {
    final uuidLooksLike = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
      caseSensitive: false,
    );
    final clean = <Map<String, dynamic>>[];
    for (final o in offerings) {
      final name = (o['name'] ?? '').toString().trim();
      final raw = o['price'];
      final p = raw is num
          ? raw.toDouble()
          : double.tryParse(raw?.toString().replaceAll(',', '').trim() ?? '') ??
              double.nan;
      if (name.isEmpty || p.isNaN || p < 0) continue;
      final desc = (o['description'] ?? '').toString().trim();
      String? idStr;
      for (final key in ['id', 'offeringId', 'offering_id']) {
        final v = o[key]?.toString().trim();
        if (v != null && v.isNotEmpty) {
          idStr = v;
          break;
        }
      }
      clean.add({
        'name': name,
        'price': p,
        if (desc.isNotEmpty) 'description': desc,
        if (idStr != null && uuidLooksLike.hasMatch(idStr)) 'id': idStr.toLowerCase(),
      });
    }
    if (clean.length > 1) {
      throw ApiException(
        statusCode: 400,
        code: 'BAD_REQUEST',
        message:
            'Only one offering is allowed. Remove extra offerings and try again.',
      );
    }
    await _client.post('/api/vendors/me/offerings', body: {
      'offerings': clean,
    });
  }

  // ─── Feedback ─────────────────────────────────────────────────────────

  /// POST /api/feedback — authenticated user; message 2–8000 chars.
  Future<void> submitFeedback({
    required String message,
    String category = 'general',
    String? source,
    String? appPlatform,
  }) async {
    await _client.post('/api/feedback', body: {
      'message': message,
      'category': category,
      if (source != null) 'source': source,
      if (appPlatform != null) 'app_platform': appPlatform,
    });
  }

  // ─── Notifications ───────────────────────────────────────────────────────

  /// GET /api/notifications — cursor page (default limit 20); first page materializes reminders server-side.
  Future<InnNotificationsPage> getNotificationsPage({
    int limit = 20,
    String? cursorCreatedAt,
    String? cursorId,
  }) async {
    final qp = <String, String>{'limit': '$limit'};
    if (cursorCreatedAt != null &&
        cursorId != null &&
        cursorCreatedAt.isNotEmpty &&
        cursorId.isNotEmpty) {
      qp['cursorCreatedAt'] = cursorCreatedAt;
      qp['cursorId'] = cursorId;
    }
    final q = qp.entries
        .map((e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}')
        .join('&');
    final res = await _client.get('/api/notifications?$q');
    return InnNotificationsPage.fromJson(res);
  }

  /// GET /api/notifications/sync — rows newer than (afterCreatedAt, afterId), ascending merge order.
  Future<List<Map<String, dynamic>>> syncNotifications({
    required String afterCreatedAt,
    required String afterId,
  }) async {
    final res = await _client.get(
      '/api/notifications/sync?afterCreatedAt=${Uri.encodeQueryComponent(afterCreatedAt)}&afterId=${Uri.encodeQueryComponent(afterId)}',
    );
    final raw = res['items'];
    if (raw is! List) return [];
    return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<int> getNotificationsUnreadCount() async {
    final res = await _client.get('/api/notifications/unread-count');
    final u = res['unreadCount'];
    if (u is int) return u;
    if (u is num) return u.toInt();
    return 0;
  }

  Future<void> markNotificationRead(String id) async {
    await _client.patch('/api/notifications/${Uri.encodeComponent(id)}/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _client.patch('/api/notifications/read-all');
  }

  Future<void> clearNotification(String id) async {
    await _client.patch('/api/notifications/${Uri.encodeComponent(id)}/clear');
  }

  // ─── Push tokens (FCM) ───────────────────────────────────────────────────

  Future<void> registerPushToken({
    required String platform,
    required String pushToken,
    required String deviceId,
    String? appVersion,
  }) async {
    await _client.post('/api/push-tokens/register', body: {
      'platform': platform,
      'pushToken': pushToken,
      'deviceId': deviceId,
      if (appVersion != null) 'appVersion': appVersion,
    });
  }

  Future<void> heartbeatPushToken({
    required String platform,
    required String deviceId,
    String? appVersion,
  }) async {
    await _client.post('/api/push-tokens/heartbeat', body: {
      'platform': platform,
      'deviceId': deviceId,
      if (appVersion != null) 'appVersion': appVersion,
    });
  }

  Future<void> logoutPushToken({
    required String platform,
    required String deviceId,
  }) async {
    await _client.post('/api/push-tokens/logout', body: {
      'platform': platform,
      'deviceId': deviceId,
    });
  }

  Future<void> sendPushTestToMe() async {
    await _client.post('/api/push-test/send-to-me', body: {});
  }
}

/// Parsed GET /api/notifications response.
class InnNotificationsPage {
  InnNotificationsPage({
    required this.items,
    required this.unreadCount,
    this.nextCursor,
  });

  final List<Map<String, dynamic>> items;
  final int unreadCount;
  final InnNotificationCursor? nextCursor;

  factory InnNotificationsPage.fromJson(Map<String, dynamic> m) {
    final raw = m['items'];
    final list = raw is List
        ? raw
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList()
        : <Map<String, dynamic>>[];
    final u = m['unreadCount'];
    final unread = u is int ? u : (u is num ? u.toInt() : 0);
    InnNotificationCursor? next;
    final nc = m['nextCursor'];
    if (nc is Map) {
      final mm = Map<String, dynamic>.from(nc);
      final ca = mm['createdAt'] as String? ?? mm['created_at'] as String?;
      final id = mm['id'] as String?;
      if (ca != null && id != null) {
        next = InnNotificationCursor(createdAt: ca, id: id);
      }
    }
    return InnNotificationsPage(
      items: list,
      unreadCount: unread,
      nextCursor: next,
    );
  }
}

class InnNotificationCursor {
  InnNotificationCursor({required this.createdAt, required this.id});

  final String createdAt;
  final String id;
}
