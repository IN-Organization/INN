import 'package:app/models/plan_models.dart';

/// Human-friendly EGP amounts: `250` not `250.00`; keeps real decimals (`199.5`).
String formatPriceNumber(dynamic value) {
  if (value == null) return '0';
  num? n;
  if (value is num) {
    n = value;
  } else {
    final s = value.toString().trim().replaceAll(',', '');
    if (s.isEmpty) return '0';
    n = num.tryParse(s);
  }
  if (n == null) return value.toString();
  final d = n.toDouble();
  if (d.isNaN || d.isInfinite) return value.toString();
  if (d == d.roundToDouble()) return d.toInt().toString();
  final fixed = d.toStringAsFixed(10);
  return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
}

String formatPriceEgp(dynamic value) => 'EGP ${formatPriceNumber(value)}';

num? _parsePriceField(dynamic value) {
  if (value == null) return null;
  if (value is num) return value;
  final s = value.toString().trim().replaceAll(',', '');
  if (s.isEmpty) return null;
  return num.tryParse(s);
}

/// Vendor tiles (host flow, plan detail): `250 EGP` or `100 – 300 EGP`.
/// Empty when there is no usable price.
String formatVendorPriceEgpLabel(dynamic minPrice, dynamic maxPrice) {
  final minN = _parsePriceField(minPrice);
  final maxN = _parsePriceField(maxPrice);
  if (minN == null && maxN == null) return '';
  if (minN != null && maxN != null) {
    final a = formatPriceNumber(minN);
    final b = formatPriceNumber(maxN);
    if (a == b) return '$a EGP';
    return '$a – $b EGP';
  }
  final v = minN ?? maxN!;
  return '${formatPriceNumber(v)} EGP';
}

/// Uses [vendor] `offerings` prices when present (min–max across all), else
/// `priceRangeMin` / `priceRangeMax` (camel or snake_case keys).
String formatVendorPriceLabelFromMap(Map<String, dynamic> vendor) {
  final offerings = vendor['offerings'];
  if (offerings is List && offerings.isNotEmpty) {
    final prices = <num>[];
    for (final o in offerings) {
      if (o is! Map) continue;
      final n = _parsePriceField(o['price']);
      if (n != null) prices.add(n);
    }
    if (prices.isNotEmpty) {
      prices.sort();
      return formatVendorPriceEgpLabel(prices.first, prices.last);
    }
  }
  final min = vendor['priceRangeMin'] ?? vendor['price_range_min'];
  final max = vendor['priceRangeMax'] ?? vendor['price_range_max'];
  return formatVendorPriceEgpLabel(min, max);
}

/// Real ticket total in EGP: cash paid at checkout when set, else sum of
/// activity line prices, else API [activitiesPriceSum].
double hostedPlanTotalEgp(HostedPlan p) {
  if (p.hostPaidAmount != null && p.hostPaidAmount! > 0) {
    return p.hostPaidAmount!;
  }
  double sumActivities = 0;
  for (final a in p.template.activities) {
    final pr = a.price;
    if (pr != null && pr > 0) sumActivities += pr;
  }
  if (sumActivities > 0) return sumActivities;
  if (p.activitiesPriceSum != null && p.activitiesPriceSum! > 0) {
    return p.activitiesPriceSum!;
  }
  if (p.planPrice != null && p.planPrice! > 0) {
    return p.planPrice!;
  }
  return 0;
}

/// e.g. `EGP 250` — same basis as [hostedPlanTotalEgp].
String hostedPlanTotalPriceLabel(HostedPlan p) =>
    formatPriceEgp(hostedPlanTotalEgp(p));
