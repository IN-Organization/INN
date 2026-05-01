// Unit tests for price display / formatting utilities.
// Pure Dart — no Firebase, no network, no Flutter widgets required.
// Run: flutter test test/unit/price_display_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:app/formatting/price_display.dart';

void main() {
  // -------------------------------------------------------------------------
  group('formatPriceNumber', () {
    test('returns integer string for whole double', () {
      expect(formatPriceNumber(250.0), '250');
    });

    test('returns integer string for int input', () {
      expect(formatPriceNumber(199), '199');
    });

    test('preserves meaningful decimals', () {
      expect(formatPriceNumber(199.5), '199.5');
    });

    test('strips trailing zeros beyond decimal point', () {
      expect(formatPriceNumber(100.00), '100');
    });

    test('returns "0" for null', () {
      expect(formatPriceNumber(null), '0');
    });

    test('parses numeric string', () {
      expect(formatPriceNumber('350'), '350');
    });

    test('parses decimal string', () {
      expect(formatPriceNumber('49.99'), '49.99');
    });

    test('strips commas from string', () {
      expect(formatPriceNumber('1,000'), '1000');
    });

    test('returns original string for non-numeric input', () {
      expect(formatPriceNumber('abc'), 'abc');
    });

    test('returns "0" for empty string', () {
      expect(formatPriceNumber(''), '0');
    });

    test('handles zero', () {
      expect(formatPriceNumber(0), '0');
    });

    test('handles large integer', () {
      expect(formatPriceNumber(10000), '10000');
    });

    test('handles negative number', () {
      expect(formatPriceNumber(-50), '-50');
    });
  });

  // -------------------------------------------------------------------------
  group('formatPriceEgp', () {
    test('formats integer with EGP prefix', () {
      expect(formatPriceEgp(250), 'EGP 250');
    });

    test('formats decimal with EGP prefix', () {
      expect(formatPriceEgp(99.5), 'EGP 99.5');
    });

    test('formats null as EGP 0', () {
      expect(formatPriceEgp(null), 'EGP 0');
    });

    test('formats string price', () {
      expect(formatPriceEgp('300'), 'EGP 300');
    });
  });

  // -------------------------------------------------------------------------
  group('formatVendorPriceEgpLabel', () {
    test('returns empty string when both min and max are null', () {
      expect(formatVendorPriceEgpLabel(null, null), '');
    });

    test('shows single price when only min is provided', () {
      expect(formatVendorPriceEgpLabel(200, null), '200 EGP');
    });

    test('shows single price when only max is provided', () {
      expect(formatVendorPriceEgpLabel(null, 400), '400 EGP');
    });

    test('shows single price when min equals max', () {
      expect(formatVendorPriceEgpLabel(300, 300), '300 EGP');
    });

    test('shows range when min and max differ', () {
      expect(formatVendorPriceEgpLabel(100, 500), '100 – 500 EGP');
    });

    test('shows range with decimal min', () {
      expect(formatVendorPriceEgpLabel(99.5, 200), '99.5 – 200 EGP');
    });

    test('accepts string inputs', () {
      expect(formatVendorPriceEgpLabel('150', '350'), '150 – 350 EGP');
    });

    test('returns empty string when both inputs are non-numeric strings', () {
      expect(formatVendorPriceEgpLabel('abc', 'xyz'), '');
    });

    test('returns empty string for empty strings', () {
      expect(formatVendorPriceEgpLabel('', ''), '');
    });
  });

  // -------------------------------------------------------------------------
  group('formatVendorPriceLabelFromMap', () {
    test('uses offerings prices when present (min–max)', () {
      final vendor = {
        'offerings': [
          {'price': 100},
          {'price': 300},
          {'price': 200},
        ],
      };
      expect(formatVendorPriceLabelFromMap(vendor), '100 – 300 EGP');
    });

    test('uses single offering price when all equal', () {
      final vendor = {
        'offerings': [
          {'price': 250},
          {'price': 250},
        ],
      };
      expect(formatVendorPriceLabelFromMap(vendor), '250 EGP');
    });

    test('falls back to priceRangeMin/Max when offerings is empty', () {
      final vendor = <String, dynamic>{
        'offerings': <dynamic>[],
        'priceRangeMin': 150,
        'priceRangeMax': 400,
      };
      expect(formatVendorPriceLabelFromMap(vendor), '150 – 400 EGP');
    });

    test('falls back to snake_case price_range_min/max', () {
      final vendor = <String, dynamic>{
        'price_range_min': 120,
        'price_range_max': 320,
      };
      expect(formatVendorPriceLabelFromMap(vendor), '120 – 320 EGP');
    });

    test('returns empty string when no price data', () {
      expect(formatVendorPriceLabelFromMap({}), '');
    });

    test('ignores offering entries with null price', () {
      final vendor = {
        'offerings': [
          {'price': null},
          {'price': 200},
        ],
      };
      expect(formatVendorPriceLabelFromMap(vendor), '200 EGP');
    });

    test('falls back to priceRangeMin/Max when all offerings have null price', () {
      final vendor = {
        'offerings': [
          {'price': null},
        ],
        'priceRangeMin': 50,
        'priceRangeMax': 150,
      };
      expect(formatVendorPriceLabelFromMap(vendor), '50 – 150 EGP');
    });
  });
}
