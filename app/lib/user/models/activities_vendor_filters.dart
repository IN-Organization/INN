import 'dart:convert';

/// Smart filters for the Activities vendor directory and public listings.
class ActivitiesVendorFilters {
  static const String allCategories = 'All';

  final String category;
  final String? neighborhood;
  final String? priceRange;
  final String? groupSize;

  const ActivitiesVendorFilters({
    this.category = allCategories,
    this.neighborhood,
    this.priceRange,
    this.groupSize,
  });

  bool get hasActiveFilters =>
      category != allCategories ||
      (neighborhood != null && neighborhood!.isNotEmpty) ||
      (priceRange != null && priceRange!.isNotEmpty) ||
      (groupSize != null &&
          groupSize!.isNotEmpty &&
          groupSize != 'Any size');

  ActivitiesVendorFilters copyWith({
    String? category,
    String? neighborhood,
    bool clearNeighborhood = false,
    String? priceRange,
    bool clearPriceRange = false,
    String? groupSize,
    bool clearGroupSize = false,
  }) {
    return ActivitiesVendorFilters(
      category: category ?? this.category,
      neighborhood: clearNeighborhood ? null : (neighborhood ?? this.neighborhood),
      priceRange: clearPriceRange ? null : (priceRange ?? this.priceRange),
      groupSize: clearGroupSize ? null : (groupSize ?? this.groupSize),
    );
  }

  static const cleared = ActivitiesVendorFilters();

  /// General price range in Egyptian pounds (EGP), based on vendor offering prices.
  static const List<String> priceRangeOptions = [
    'Under 100 EGP',
    '100 – 300 EGP',
    '300+ EGP',
  ];

  static const List<String> groupSizeOptions = [
    'Any size',
    '1 – 2 people',
    '3 – 5 people',
    '6+ people',
  ];
}

String _normalizeKey(String value) {
  return value
      .trim()
      .toLowerCase()
      .replaceAll('–', '-')
      .replaceAll('—', '-')
      .replaceAll(RegExp(r'\s+'), ' ');
}

List<String> _parseStringList(dynamic raw) {
  if (raw == null) return const [];
  if (raw is List) {
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .toList();
  }
  if (raw is String) {
    final s = raw.trim();
    if (s.isEmpty) return const [];
    try {
      final decoded = jsonDecode(s);
      if (decoded is List) {
        return decoded
            .map((e) => e?.toString().trim() ?? '')
            .where((e) => e.isNotEmpty)
            .toList();
      }
    } catch (_) {}
    return [s];
  }
  return [raw.toString().trim()].where((s) => s.isNotEmpty).toList();
}

/// Vendor area label from directory row (same fields as profile / onboarding).
String? vendorNeighborhoodLabel(Map<String, dynamic> vendor) {
  for (final key in [
    'location',
    'businessAddress',
    'business_address',
    'venueLocation',
    'venue_location',
  ]) {
    final v = vendor[key]?.toString().trim() ?? '';
    if (v.isNotEmpty) return v;
  }
  return null;
}

List<String> vendorActivityCategoryNames(Map<String, dynamic> vendor) {
  final fromList = _parseStringList(
    vendor['activityCategories'] ?? vendor['activity_categories'],
  );
  if (fromList.isNotEmpty) return fromList;
  final categoryName = (vendor['categoryName'] ?? vendor['category_name'])
      ?.toString()
      .trim();
  if (categoryName != null && categoryName.isNotEmpty) {
    return [categoryName];
  }
  final single = (vendor['partnerCategory'] ?? vendor['partner_category'])
      ?.toString()
      .trim();
  if (single != null && single.isNotEmpty) return [single];
  return const [];
}

/// Neighborhood options that appear on at least one vendor in the directory.
List<String> neighborhoodOptionsFromVendors(List<Map<String, dynamic>> vendors) {
  final set = <String>{};
  for (final v in vendors) {
    final label = vendorNeighborhoodLabel(v);
    if (label != null) set.add(label);
  }
  final out = set.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return out;
}

bool neighborhoodsMatch(String? vendorArea, String filterArea) {
  if (vendorArea == null || vendorArea.isEmpty) return false;
  final v = _normalizeKey(vendorArea);
  final f = _normalizeKey(filterArea);
  if (v == f) return true;
  return v.contains(f) || f.contains(v);
}

bool activitiesVendorMatchesCategory(
  Map<String, dynamic> vendor,
  String category,
) {
  if (category == ActivitiesVendorFilters.allCategories) return true;
  final names = vendorActivityCategoryNames(vendor);
  if (names.isEmpty) return false;
  final f = _normalizeKey(category);
  for (final name in names) {
    final s = _normalizeKey(name);
    if (s == f || s.contains(f) || f.contains(s)) return true;
  }
  return false;
}

num? _parsePrice(dynamic raw) {
  if (raw == null) return null;
  if (raw is num) return raw;
  final s = raw.toString().trim().replaceAll(',', '');
  if (s.isEmpty) return null;
  return num.tryParse(s);
}

bool _offeringRowIsActive(Map item) {
  final active = item['isActive'] ?? item['is_active'];
  return active != false;
}

/// Every known per-offering price on this vendor row (API array or `offerings`).
List<num> vendorOfferingPrices(Map<String, dynamic> vendor) {
  final raw = vendor['offeringPrices'] ?? vendor['offering_prices'];
  final parsed = <num>[];
  if (raw is List) {
    for (final item in raw) {
      final n = _parsePrice(item);
      if (n != null) parsed.add(n);
    }
  } else if (raw is String && raw.trim().isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        for (final item in decoded) {
          final n = _parsePrice(item);
          if (n != null) parsed.add(n);
        }
      }
    } catch (_) {}
  }
  if (parsed.isNotEmpty) return parsed;

  final offerings = vendor['offerings'];
  if (offerings is List) {
    for (final item in offerings) {
      if (item is! Map) continue;
      if (!_offeringRowIsActive(item)) continue;
      final n = _parsePrice(item['price']);
      if (n != null) parsed.add(n);
    }
  }
  return parsed;
}

/// Price of the offering tied to a public listing, when the listing omits price.
num? listingOfferingPriceFromVendor(
  Map<String, dynamic> listing,
  Map<String, dynamic>? vendor,
) {
  final offeringId = (listing['vendorOfferingId'] ??
          listing['vendor_offering_id'] ??
          '')
      .toString()
      .trim();
  if (offeringId.isEmpty || vendor == null) return null;
  final offerings = vendor['offerings'];
  if (offerings is! List) return null;
  for (final item in offerings) {
    if (item is! Map) continue;
    final id = (item['id'] ?? '').toString().trim();
    if (id != offeringId) continue;
    return _parsePrice(item['price']);
  }
  return null;
}

/// When only min/max aggregates exist, true if any offering could fall in [range].
bool vendorMinMaxOverlapsPriceRange(num? min, num? max, String range) {
  if (min == null && max == null) return false;
  final lo = min ?? max!;
  final hi = max ?? min!;
  final norm = _normalizeKey(range);
  if (norm == 'under 100 egp') {
    return lo > 0 && lo < 100;
  }
  if (norm == '100 - 300 egp') {
    return lo <= 300 && hi >= 100;
  }
  if (norm == '300+ egp') {
    return hi >= 300;
  }
  return true;
}

num? publicListingOfferingPrice(Map<String, dynamic> listing) {
  return _parsePrice(
    listing['offeringPrice'] ??
        listing['offering_price'] ??
        listing['price'],
  );
}

/// True when [price] falls in the selected EGP range label.
bool offeringPriceMatchesRange(num price, String range) {
  switch (range) {
    case 'Under 100 EGP':
      return price > 0 && price < 100;
    case '100 – 300 EGP':
    case '100 - 300 EGP':
      return price >= 100 && price <= 300;
    case '300+ EGP':
      return price >= 300;
    default:
      return true;
  }
}

/// Vendor matches if at least one offering price is in the selected range.
bool activitiesVendorMatchesPriceRange(
  Map<String, dynamic> vendor,
  String range,
) {
  final prices = vendorOfferingPrices(vendor);
  if (prices.isNotEmpty) {
    return prices.any((p) => offeringPriceMatchesRange(p, range));
  }
  final min = _parsePrice(vendor['priceRangeMin'] ?? vendor['price_range_min']);
  final max = _parsePrice(vendor['priceRangeMax'] ?? vendor['price_range_max']);
  return vendorMinMaxOverlapsPriceRange(min, max, range);
}

bool activitiesListingMatchesPriceRange(
  Map<String, dynamic> listing,
  String range, {
  Map<String, dynamic>? vendor,
}) {
  final price = publicListingOfferingPrice(listing) ??
      listingOfferingPriceFromVendor(listing, vendor);
  if (price != null) {
    return offeringPriceMatchesRange(price, range);
  }
  if (vendor != null) {
    return activitiesVendorMatchesPriceRange(vendor, range);
  }
  return false;
}

int? _vendorCapacity(Map<String, dynamic> vendor) {
  final raw = vendor['capacity'] ??
      vendor['defaultCapacity'] ??
      vendor['default_capacity'];
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  return int.tryParse(raw?.toString() ?? '');
}

bool activitiesVendorMatchesGroupSize(
  Map<String, dynamic> vendor,
  String groupSize,
) {
  final cap = _vendorCapacity(vendor);
  if (cap == null || cap <= 0) return true;
  switch (groupSize) {
    case '1 – 2 people':
    case '1 - 2 people':
      return cap >= 2;
    case '3 – 5 people':
    case '3 - 5 people':
      return cap >= 3;
    case '6+ people':
      return cap >= 6;
    default:
      return true;
  }
}

bool activitiesVendorMatchesFilters(
  Map<String, dynamic> vendor,
  ActivitiesVendorFilters filters,
) {
  if (!activitiesVendorMatchesCategory(vendor, filters.category)) {
    return false;
  }
  final hood = filters.neighborhood?.trim();
  if (hood != null && hood.isNotEmpty) {
    final vLoc = vendorNeighborhoodLabel(vendor);
    if (!neighborhoodsMatch(vLoc, hood)) {
      return false;
    }
  }
  final range = filters.priceRange?.trim();
  if (range != null &&
      range.isNotEmpty &&
      !activitiesVendorMatchesPriceRange(vendor, range)) {
    return false;
  }
  final group = filters.groupSize?.trim();
  if (group != null &&
      group.isNotEmpty &&
      group != 'Any size' &&
      !activitiesVendorMatchesGroupSize(vendor, group)) {
    return false;
  }
  return true;
}

bool activitiesVendorMatchesFiltersExceptPrice(
  Map<String, dynamic> vendor,
  ActivitiesVendorFilters filters,
) {
  return activitiesVendorMatchesFilters(
    vendor,
    filters.copyWith(clearPriceRange: true),
  );
}

bool activitiesPublicListingMatchesFilters(
  Map<String, dynamic> listing,
  ActivitiesVendorFilters filters,
  Map<String, Map<String, dynamic>> vendorById,
) {
  final vid = (listing['vendorId'] ?? listing['vendor_id'] ?? '')
      .toString()
      .trim();
  final vendor = vendorById[vid];

  final range = filters.priceRange?.trim();
  if (range != null && range.isNotEmpty) {
    if (!activitiesListingMatchesPriceRange(listing, range, vendor: vendor)) {
      return false;
    }
  }
  if (vendor == null) {
    return range == null || range.isEmpty;
  }
  return activitiesVendorMatchesFiltersExceptPrice(vendor, filters);
}
