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
