// Unit tests for AppUser model.
// Pure Dart — no Firebase, no network, no Flutter widgets required.
// Run: flutter test test/unit/app_user_test.dart

import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/models/user_model.dart';

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

AppUser _minimalUser({
  String uid = 'uid-001',
  String userType = 'user',
  Map<String, dynamic> extra = const {},
}) {
  final base = <String, dynamic>{
    'uid': uid,
    'name': 'Alice',
    'username': 'alice',
    'email': 'alice@test.com',
    'phoneNumber': '01012345678',
    'userType': userType,
    'createdAt': '2024-01-15T10:00:00.000Z',
    'isVerified': false,
  };
  base.addAll(extra);
  return AppUser.fromMap(base, uid);
}

void main() {
  // -------------------------------------------------------------------------
  group('AppUser.fromMap — camelCase keys (standard API shape)', () {
    test('parses all required fields correctly', () {
      final u = _minimalUser(uid: 'abc123');
      expect(u.uid, 'abc123');
      expect(u.name, 'Alice');
      expect(u.username, 'alice');
      expect(u.email, 'alice@test.com');
      expect(u.phoneNumber, '01012345678');
      expect(u.userType, 'user');
      expect(u.isVerified, isFalse);
    });

    test('parses ISO 8601 createdAt string', () {
      final u = _minimalUser(extra: {'createdAt': '2024-06-01T08:30:00Z'});
      expect(u.createdAt.year, 2024);
      expect(u.createdAt.month, 6);
      expect(u.createdAt.day, 1);
    });

    test('falls back to DateTime.now() when createdAt is null', () {
      final before = DateTime.now().subtract(const Duration(seconds: 2));
      final u = _minimalUser(extra: {'createdAt': null});
      expect(u.createdAt.isAfter(before), isTrue);
    });

    test('falls back to DateTime.now() when createdAt is invalid string', () {
      final before = DateTime.now().subtract(const Duration(seconds: 2));
      final u = _minimalUser(extra: {'createdAt': 'not-a-date'});
      expect(u.createdAt.isAfter(before), isTrue);
    });

    test('parses Firestore Timestamp map (seconds key)', () {
      // 1704067200 = 2024-01-01 00:00:00 UTC
      final u = _minimalUser(extra: {
        'createdAt': {'seconds': 1704067200},
      });
      expect(u.createdAt.year, 2024);
      expect(u.createdAt.month, 1);
      expect(u.createdAt.day, 1);
    });

    test('parses Firestore Timestamp map (_seconds key)', () {
      final u = _minimalUser(extra: {
        'createdAt': {'_seconds': 1704067200},
      });
      expect(u.createdAt.year, 2024);
    });

    test('all optional vendor fields are null for plain user', () {
      final u = _minimalUser();
      expect(u.businessName, isNull);
      expect(u.businessAddress, isNull);
      expect(u.description, isNull);
      expect(u.defaultCapacity, isNull);
      expect(u.operatingHours, isNull);
      expect(u.coverPhotoUrl, isNull);
      expect(u.profilePhotoUrl, isNull);
      expect(u.placePhotoUrls, isNull);
      expect(u.isReservable, isNull);
      expect(u.reservationSlotMinutes, isNull);
      expect(u.partnerCategory, isNull);
      expect(u.locationLink, isNull);
      expect(u.priceRangeMin, isNull);
      expect(u.priceRangeMax, isNull);
      expect(u.offerings, isNull);
      expect(u.vendorAccountStatus, isNull);
    });

    test('parses isVerified as true', () {
      final u = _minimalUser(extra: {'isVerified': true});
      expect(u.isVerified, isTrue);
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser.fromMap — snake_case keys (alternative API shape)', () {
    test('accepts snake_case userType and phone', () {
      final map = <String, dynamic>{
        'uid': 'u99',
        'name': 'Bob',
        'username': 'bob',
        'email': 'bob@inn.com',
        'phone_number': '01099999999',
        'user_type': 'vendor',
        'created_at': '2023-05-20T00:00:00Z',
        'is_verified': true,
      };
      final u = AppUser.fromMap(map, 'u99');
      expect(u.phoneNumber, '01099999999');
      expect(u.userType, 'vendor');
      expect(u.isVerified, isTrue);
    });

    test('accepts full_name alias for name', () {
      final map = <String, dynamic>{
        'uid': 'u1',
        'full_name': 'Carol Smith',
        'username': 'carol',
        'email': 'carol@inn.com',
        'user_type': 'user',
        'created_at': '2024-01-01T00:00:00Z',
      };
      final u = AppUser.fromMap(map, 'u1');
      expect(u.name, 'Carol Smith');
    });

    test('accepts business_name and business_address', () {
      final u = _minimalUser(userType: 'vendor', extra: {
        'business_name': 'Cool Cafe',
        'business_address': '123 Main St',
      });
      expect(u.businessName, 'Cool Cafe');
      expect(u.businessAddress, '123 Main St');
    });

    test('accepts cover_photo_url and profile_photo_url', () {
      final u = _minimalUser(extra: {
        'cover_photo_url': 'https://cdn.test/cover.jpg',
        'profile_photo_url': 'https://cdn.test/profile.jpg',
      });
      expect(u.coverPhotoUrl, 'https://cdn.test/cover.jpg');
      expect(u.profilePhotoUrl, 'https://cdn.test/profile.jpg');
    });

    test('accepts location alias for businessAddress', () {
      final u = _minimalUser(extra: {'location': 'Cairo, Egypt'});
      expect(u.businessAddress, 'Cairo, Egypt');
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser.fromMap — placePhotoUrls parsing', () {
    test('accepts JSON array', () {
      final u = _minimalUser(extra: {
        'placePhotoUrls': [
          'https://cdn/a.jpg',
          'https://cdn/b.jpg',
        ],
      });
      expect(u.placePhotoUrls, ['https://cdn/a.jpg', 'https://cdn/b.jpg']);
    });

    test('accepts JSON-encoded string (stringified jsonb)', () {
      final encoded = jsonEncode(['https://cdn/x.jpg', 'https://cdn/y.jpg']);
      final u = _minimalUser(extra: {'placePhotoUrls': encoded});
      expect(u.placePhotoUrls, ['https://cdn/x.jpg', 'https://cdn/y.jpg']);
    });

    test('caps at 3 photos', () {
      final u = _minimalUser(extra: {
        'placePhotoUrls': [
          'https://cdn/1.jpg',
          'https://cdn/2.jpg',
          'https://cdn/3.jpg',
          'https://cdn/4.jpg',
        ],
      });
      expect(u.placePhotoUrls!.length, 3);
    });

    test('returns null when list is empty', () {
      final u = _minimalUser(extra: {'placePhotoUrls': <dynamic>[]});
      expect(u.placePhotoUrls, isNull);
    });

    test('returns null when value is null', () {
      final u = _minimalUser(extra: {'placePhotoUrls': null});
      expect(u.placePhotoUrls, isNull);
    });

    test('filters out empty-string entries', () {
      final u = _minimalUser(extra: {
        'placePhotoUrls': ['https://cdn/a.jpg', '', '  '],
      });
      expect(u.placePhotoUrls, ['https://cdn/a.jpg']);
    });

    test('returns null for invalid JSON string', () {
      final u = _minimalUser(extra: {'placePhotoUrls': 'not-json'});
      expect(u.placePhotoUrls, isNull);
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser.fromMap — partnerCategory parsing', () {
    test('picks first item from activityCategories list', () {
      final u = _minimalUser(extra: {
        'activityCategories': ['Padel', 'Tennis'],
      });
      expect(u.partnerCategory, 'Padel');
    });

    test('uses activityCategories string directly', () {
      final u = _minimalUser(extra: {'activityCategories': 'Café'});
      expect(u.partnerCategory, 'Café');
    });

    test('falls back to partnerCategory key', () {
      final u = _minimalUser(extra: {'partnerCategory': 'Restaurant'});
      expect(u.partnerCategory, 'Restaurant');
    });

    test('returns null when no category present', () {
      final u = _minimalUser();
      expect(u.partnerCategory, isNull);
    });

    test('uses partner_category snake_case key', () {
      final u = _minimalUser(extra: {'partner_category': 'Gym'});
      expect(u.partnerCategory, 'Gym');
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser.fromMap — numeric coercion', () {
    test('parses int defaultCapacity', () {
      final u = _minimalUser(extra: {'defaultCapacity': 50});
      expect(u.defaultCapacity, 50);
    });

    test('parses double defaultCapacity to int', () {
      final u = _minimalUser(extra: {'defaultCapacity': 50.0});
      expect(u.defaultCapacity, 50);
    });

    test('parses priceRangeMin and priceRangeMax', () {
      final u = _minimalUser(extra: {'priceRangeMin': 100, 'priceRangeMax': 500});
      expect(u.priceRangeMin, 100);
      expect(u.priceRangeMax, 500);
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser — vendorCanUseApp', () {
    test('returns true for non-vendor user', () {
      final u = _minimalUser(userType: 'user');
      expect(u.vendorCanUseApp, isTrue);
    });

    test('returns true for admin user', () {
      final u = _minimalUser(userType: 'admin');
      expect(u.vendorCanUseApp, isTrue);
    });

    test('returns true for vendor with status active', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': 'active'});
      expect(u.vendorCanUseApp, isTrue);
    });

    test('returns true for vendor with status approved', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': 'approved'});
      expect(u.vendorCanUseApp, isTrue);
    });

    test('returns false for vendor with status pending', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': 'pending'});
      expect(u.vendorCanUseApp, isFalse);
    });

    test('returns false for vendor with status suspended', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': 'suspended'});
      expect(u.vendorCanUseApp, isFalse);
    });

    test('returns false for vendor with status rejected', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': 'rejected'});
      expect(u.vendorCanUseApp, isFalse);
    });

    test('returns true for vendor with null status (legacy backend)', () {
      final u = _minimalUser(userType: 'vendor');
      expect(u.vendorCanUseApp, isTrue);
    });

    test('returns true for vendor with empty-string status', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': ''});
      expect(u.vendorCanUseApp, isTrue);
    });

    test('is case-insensitive for status comparison', () {
      final u = _minimalUser(userType: 'vendor', extra: {'vendorAccountStatus': 'ACTIVE'});
      expect(u.vendorCanUseApp, isTrue);
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser — vendorDisplayName', () {
    test('returns businessName when set', () {
      final u = _minimalUser(extra: {'businessName': 'The Cozy Cafe'});
      expect(u.vendorDisplayName, 'The Cozy Cafe');
    });

    test('falls back to name when businessName is null', () {
      final u = _minimalUser();
      expect(u.vendorDisplayName, 'Alice');
    });

    test('falls back to name when businessName is empty string', () {
      final u = _minimalUser(extra: {'businessName': ''});
      expect(u.vendorDisplayName, 'Alice');
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser — userType defaults', () {
    test('defaults to "user" when userType key is absent', () {
      final map = <String, dynamic>{
        'uid': 'x1',
        'name': 'Dan',
        'username': 'dan',
        'email': 'dan@inn.com',
      };
      final u = AppUser.fromMap(map, 'x1');
      expect(u.userType, 'user');
    });

    test('email defaults to empty string when absent', () {
      final map = <String, dynamic>{
        'uid': 'x2',
        'name': 'Eve',
        'username': 'eve',
      };
      final u = AppUser.fromMap(map, 'x2');
      expect(u.email, '');
    });
  });

  // -------------------------------------------------------------------------
  group('AppUser.copyWith', () {
    test('produces updated fields while preserving the rest', () {
      final original = _minimalUser(uid: 'u1');
      final updated = original.copyWith(name: 'Updated Name', isVerified: true);
      expect(updated.name, 'Updated Name');
      expect(updated.isVerified, isTrue);
      expect(updated.uid, 'u1');
      expect(updated.email, original.email);
    });
  });
}
