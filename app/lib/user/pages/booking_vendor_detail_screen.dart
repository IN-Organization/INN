import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/favorites_service.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/detail_favorite_button.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/user/pages/direct_activity_reservation_screen.dart';
import 'package:app/user/widgets/vendor_public_activity_listing_tile.dart';
import 'package:app/user/widgets/vendor_ratings_list_sheet.dart';
import 'package:app/widgets/inn_data_aware_image.dart';
import 'package:app/widgets/vendor_place_photo_lightbox.dart';
import 'package:app/widgets/vendor_profile_cover_header.dart';

/// Context from a booking row (API fields) shown alongside vendor profile.
class BookingVendorSheetContext {
  final String? planId;
  final String planTitle;
  final String activityName;
  final String? activityLocation;
  final String reservationTimeLabel;

  const BookingVendorSheetContext({
    this.planId,
    required this.planTitle,
    required this.activityName,
    this.activityLocation,
    required this.reservationTimeLabel,
  });
}

class _VendorProfileLoad {
  final Map<String, dynamic> vendor;
  final AppUser? user;
  final List<Map<String, dynamic>> publicActivitiesAtVenue;

  const _VendorProfileLoad({
    required this.vendor,
    this.user,
    this.publicActivitiesAtVenue = const [],
  });
}

// ─── GET /api/vendors/:id + user map helpers ─────────────────────────

String _vStr(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    final s = o.toString().trim();
    if (s.isNotEmpty) return s;
  }
  return '';
}

int? _vInt(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    if (o is int) return o;
    if (o is num) return o.toInt();
    final p = int.tryParse(o.toString());
    if (p != null) return p;
  }
  return null;
}

double? _vDouble(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    if (o is double) return o;
    if (o is num) return o.toDouble();
    final p = double.tryParse(o.toString());
    if (p != null) return p;
  }
  return null;
}

bool? _vBool(Map<String, dynamic> m, List<String> keys) {
  for (final k in keys) {
    final o = m[k];
    if (o == null) continue;
    if (o is bool) return o;
    final s = o.toString().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return null;
}

List<String> _vPlacePhotos(Map<String, dynamic> m) {
  final raw = m['placePhotoUrls'] ?? m['place_photo_urls'];
  if (raw == null) return [];
  final List<dynamic> list;
  if (raw is List) {
    list = raw;
  } else if (raw is String) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      list = decoded;
    } catch (_) {
      return [];
    }
  } else {
    return [];
  }
  return list
      .map((e) => e.toString().trim())
      .where((s) => s.isNotEmpty)
      .take(3)
      .toList();
}

List<String> _vActivityCategories(Map<String, dynamic> m) {
  final raw = m['activityCategories'] ?? m['activity_categories'];
  if (raw is! List) return [];
  return raw
      .map((e) => e.toString().trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

List<Map<String, dynamic>> _vOfferings(Map<String, dynamic> m) {
  final raw = m['offerings'];
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final e in raw) {
    if (e is Map) out.add(Map<String, dynamic>.from(e));
  }
  return out;
}

String _offeringIdFromMap(Map<String, dynamic> o) {
  return (o['id'] ?? o['offeringId'] ?? o['offering_id'] ?? '').toString().trim();
}

String _vendorDisplayTitle(Map<String, dynamic> v, AppUser? u) {
  final bn = _vStr(v, ['businessName', 'business_name']);
  if (bn.isNotEmpty) return bn;
  final n = _vStr(v, ['name']);
  if (n.isNotEmpty) return n;
  if (u != null) return u.vendorDisplayName;
  return 'Vendor';
}

String? _formatOfferingPrice(dynamic price) {
  if (price == null) return null;
  final s = price.toString().trim();
  if (s.isEmpty) return null;
  return formatPriceEgp(price);
}

/// Primary line for the sticky footer (first offering, else plan / vendor name).
String _footerOfferingTitle(
  List<Map<String, dynamic>> offerings,
  BookingVendorSheetContext? ctx,
  String displayName,
) {
  if (offerings.isNotEmpty) {
    final o = offerings.first;
    final n =
        _vStr(o, ['name', 'title', 'offeringName', 'offering_name']).trim();
    if (n.isNotEmpty) return n;
    return 'Offering';
  }
  if (ctx != null) {
    final pt = ctx.planTitle.trim();
    if (pt.isNotEmpty) return pt;
    final an = ctx.activityName.trim();
    if (an.isNotEmpty) return an;
  }
  return displayName;
}

String? _footerOfferingPriceLine(List<Map<String, dynamic>> offerings) {
  if (offerings.isEmpty) return null;
  return _formatOfferingPrice(offerings.first['price']);
}

/// Prefer profile photo for the header logo; fall back to cover / place photos.
String? _vendorLogoUrlFromVendor(Map<String, dynamic> v) {
  for (final key in [
    ['profilePhotoUrl', 'profile_photo_url'],
    ['coverPhotoUrl', 'cover_photo_url'],
  ]) {
    final s = _vStr(v, key);
    if (s.isNotEmpty) return s;
  }
  final places = _vPlacePhotos(v);
  if (places.isNotEmpty) return places.first;
  return null;
}

/// Full-screen vendor profile: [GET /api/vendors/:id] + user row for contact.
class BookingVendorDetailScreen extends StatefulWidget {
  final AppUser currentUser;
  final String vendorId;
  final BookingVendorSheetContext? bookingContext;

  const BookingVendorDetailScreen({
    super.key,
    required this.currentUser,
    required this.vendorId,
    this.bookingContext,
  });

  @override
  State<BookingVendorDetailScreen> createState() =>
      _BookingVendorDetailScreenState();
}

class _BookingVendorDetailScreenState extends State<BookingVendorDetailScreen> {
  final FriendService _friendService = FriendService();
  final InnApiService _api = InnApiService();
  /// Nullable so hot reload can recover: [initState] is not re-run, but [reassemble] is.
  Future<_VendorProfileLoad?>? _profileFuture;

  void _ensureProfileFuture() {
    _profileFuture ??= _loadVendorProfile();
  }

  bool _descriptionExpanded = false;
  bool _isFavorite = false;
  bool _favoriteBusy = false;

  String get _favoriteKey => 'vendor:${widget.vendorId.trim()}';

  @override
  void initState() {
    super.initState();
    _ensureProfileFuture();
    _loadFavoriteState();
  }

  Future<void> _loadFavoriteState() async {
    final key = _favoriteKey;
    if (key == 'vendor:') return;
    final saved = await FavoritesService.instance.isActivityFavorite(
      widget.currentUser.uid,
      key,
    );
    if (!mounted) return;
    setState(() => _isFavorite = saved);
  }

  Future<void> _toggleFavorite(Map<String, dynamic> vendor) async {
    if (_favoriteBusy) return;
    setState(() => _favoriteBusy = true);
    final snapshot = FavoritesService.listingSnapshotFromVendor(
      vendorId: widget.vendorId,
      vendor: vendor,
    );
    final nowFavorite = await FavoritesService.instance.toggleActivityFavorite(
      uid: widget.currentUser.uid,
      listing: snapshot,
    );
    if (!mounted) return;
    setState(() {
      _isFavorite = nowFavorite;
      _favoriteBusy = false;
    });
  }

  @override
  void reassemble() {
    super.reassemble();
    // Hot reload does not re-run [initState]. Re-fetch so [_VendorProfileLoad]
    // instances match the current class shape (e.g. after adding fields).
    _profileFuture = _loadVendorProfile();
  }

  Future<_VendorProfileLoad?> _loadVendorProfile() async {
    // Bypass HTTP cache so offerings include `id` and reserved_slots are current.
    final raw = await _api.getVendorById(widget.vendorId, bypassCache: true);
    if (raw == null) return null;
    var vendor = Map<String, dynamic>.from(raw);
    final offList = _vOfferings(vendor);
    final missingOfferingId = offList.isEmpty ||
        offList.every((o) => _offeringIdFromMap(o).isEmpty);
    if (missingOfferingId) {
      try {
        final fromEndpoint = await _api.getVendorOfferingsList(widget.vendorId);
        if (fromEndpoint.isNotEmpty) {
          vendor['offerings'] = fromEndpoint;
        }
      } catch (_) {
        /* keep embedded offerings if any */
      }
    }
    final user = await _friendService.getUserByUid(widget.vendorId);
    List<Map<String, dynamic>> publicAtVenue = const [];
    try {
      publicAtVenue = await _api.listPublicActivitiesForVendor(
        widget.vendorId,
        bypassCache: true,
      );
    } catch (e) {
      debugPrint('[BookingVendorDetail] public activities: $e');
    }
    return _VendorProfileLoad(
      vendor: vendor,
      user: user,
      publicActivitiesAtVenue: publicAtVenue,
    );
  }

  void _openPlacePhotoViewer(List<String> urls, int initialIndex) {
    showVendorPlacePhotoLightbox(context, urls: urls, initialIndex: initialIndex);
  }

  @override
  Widget build(BuildContext context) {
    _ensureProfileFuture();
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color ?? colorScheme.onSurface;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final pageBg = theme.scaffoldBackgroundColor;
    final sheetSurface = colorScheme.surface;
    final ctx = widget.bookingContext;
    final topInset = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: pageBg,
      body: FutureBuilder<_VendorProfileLoad?>(
        future: _profileFuture!,
        builder: (context, snap) {
          Widget main;
          if (snap.connectionState == ConnectionState.waiting) {
            main = const Center(
                child: CircularProgressIndicator(color: innGreen));
          } else if (snap.hasError) {
            debugPrint('[BookingVendorDetail] load error: ${snap.error}');
            main = Padding(
              padding: EdgeInsets.fromLTRB(24, topInset + 52, 24, 24),
              child: Center(
                child: Text(
                  'Something went wrong loading this vendor.',
                  style: TextStyle(color: sub),
                  textAlign: TextAlign.center,
                ),
              ),
            );
          } else {
            final load = snap.data;
            if (load == null) {
              main = Padding(
                padding: EdgeInsets.fromLTRB(24, topInset + 52, 24, 24),
                child: Center(
                  child: Text(
                    'Could not load this vendor.',
                    style: TextStyle(color: sub),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            } else {
              final v = load.vendor;
              final u = load.user;
              final displayName = _vendorDisplayTitle(v, u);
              final logoUrl = _vendorLogoUrlFromVendor(v);
              final address = _vStr(v, ['location', 'businessAddress', 'business_address']).trim();
              final activityLoc = (ctx?.activityLocation ?? '').trim();
              final locationLine =
                  address.isNotEmpty ? address : activityLoc;
              final desc = _vStr(v, ['description']);
              final capacity = _vInt(v, ['capacity', 'defaultCapacity', 'default_capacity']);
              final categories = _vActivityCategories(v);
              final ratingCount = _vInt(v, ['ratingCount', 'rating_count']) ?? 0;
              final averageRating =
                  _vDouble(v, ['averageRating', 'average_rating']) ?? 0;
              final offerings = _vOfferings(v);
              final isReservable = _vBool(v, ['isReservable', 'is_reservable']) == true;
              final String footerTitleLine;
              final String? footerPriceLine;
              if (ctx != null) {
                footerTitleLine =
                    _footerOfferingTitle(offerings, ctx, displayName);
                footerPriceLine = _footerOfferingPriceLine(offerings);
              } else {
                footerTitleLine =
                    _footerOfferingTitle(offerings, null, displayName);
                footerPriceLine = _footerOfferingPriceLine(offerings);
              }
              final placePhotos = _vPlacePhotos(v);
              final publicAtVenue = load.publicActivitiesAtVenue;

              main = Stack(
                fit: StackFit.expand,
                children: [
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: VendorProfileCoverHeader(
                          topInset: topInset,
                          isDark: isDark,
                          textColor: textColor,
                          sub: sub,
                          displayName: displayName,
                          locationLine: locationLine,
                          logoUrl: logoUrl,
                          capacity: capacity,
                          categories: categories,
                          averageRating: averageRating,
                          ratingCount: ratingCount,
                          onRatingTap: ratingCount > 0
                              ? () => showVendorRatingsListSheet(
                                    context: context,
                                    vendorId: widget.vendorId,
                                    vendorName: displayName,
                                    initialRatings:
                                        InnApiService.parseVendorRatingsFromVendor(
                                      v,
                                    ),
                                  )
                              : null,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Transform.translate(
                          offset: const Offset(
                              0, -kVendorProfileCoverLogoSheetOverlap),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: sheetSurface,
                            ),
                            padding: const EdgeInsets.fromLTRB(
                              24,
                              kVendorProfileSheetTopPaddingUnderLogo,
                              24,
                              120,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (desc.isNotEmpty) ...[
                                  VendorProfileSheetSectionTitle(
                                      text: 'About', color: textColor),
                                  const SizedBox(height: 10),
                                  Text(
                                    desc,
                                    maxLines: _descriptionExpanded ? null : 5,
                                    overflow: _descriptionExpanded
                                        ? TextOverflow.visible
                                        : TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      height: 1.45,
                                      color: sub,
                                    ),
                                  ),
                                  if (desc.length > 200)
                                    TextButton(
                                      onPressed: () {
                                        setState(() => _descriptionExpanded =
                                            !_descriptionExpanded);
                                      },
                                      style: TextButton.styleFrom(
                                        foregroundColor: innGreen,
                                        padding: EdgeInsets.zero,
                                      ),
                                      child: Text(
                                        _descriptionExpanded ? 'Less' : 'More',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                                if (placePhotos.isNotEmpty) ...[
                                  if (desc.isNotEmpty) const SizedBox(height: 22),
                                  LayoutBuilder(
                                    builder: (context, constraints) {
                                      const gap = 10.0;
                                      const minFitTile = 80.0;
                                      const scrollThumb = 100.0;
                                      final w = constraints.maxWidth;
                                      final urls = placePhotos;
                                      final n = urls.length;
                                      final cell =
                                          (w - gap * (n - 1)) / n;

                                      Widget placePhotoTile(String url, int index) {
                                        return Material(
                                          type: MaterialType.transparency,
                                          child: InkWell(
                                            onTap: () =>
                                                _openPlacePhotoViewer(urls, index),
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: InnDataAwareImage(
                                                imageUrl: url,
                                                fit: BoxFit.cover,
                                                placeholder: ColoredBox(
                                                  color: sheetSurface,
                                                ),
                                                errorWidget: ColoredBox(
                                                  color: sheetSurface,
                                                  child: Icon(
                                                    Icons
                                                        .image_not_supported_outlined,
                                                    color: sub,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        );
                                      }

                                      if (cell >= minFitTile) {
                                        return Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            for (int i = 0; i < n; i++) ...[
                                              if (i > 0) const SizedBox(width: gap),
                                              Expanded(
                                                child: AspectRatio(
                                                  aspectRatio: 1,
                                                  child: placePhotoTile(
                                                      urls[i], i),
                                                ),
                                              ),
                                            ],
                                          ],
                                        );
                                      }

                                      return SizedBox(
                                        height: scrollThumb,
                                        child: ListView.separated(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: n,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(width: gap),
                                          itemBuilder: (context, i) {
                                            return SizedBox(
                                              width: scrollThumb,
                                              height: scrollThumb,
                                              child: placePhotoTile(urls[i], i),
                                            );
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                ],
                                if (desc.isNotEmpty || placePhotos.isNotEmpty)
                                  const SizedBox(height: 40),
                                if (publicAtVenue.isNotEmpty) ...[
                                  VendorProfileSheetSectionTitle(
                                    text: 'Public activities',
                                    color: textColor,
                                  ),
                                  const SizedBox(height: 16),
                                  ...publicAtVenue.map(
                                    (listing) {
                                      final listingId = _vStr(listing, [
                                        'id',
                                        'listingId',
                                        'listing_id',
                                      ]);
                                      return Padding(
                                        key: ValueKey(
                                          listingId.isNotEmpty
                                              ? listingId
                                              : listing.hashCode,
                                        ),
                                        padding:
                                            const EdgeInsets.only(bottom: 12),
                                        child: VendorPublicActivityListingTile(
                                          currentUser: widget.currentUser,
                                          listing: listing,
                                          isDark: isDark,
                                          textColor: textColor,
                                          secondaryColor: sub,
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 40),
                                ],
                                if (ctx != null) ...[
                                  const SizedBox(height: 22),
                                  VendorProfileSheetSectionTitle(
                                      text: 'Your booking', color: textColor),
                                  const SizedBox(height: 6),
                                  Text(
                                    ctx.activityName,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    ctx.reservationTimeLabel,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: innGreen,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Material(
                      elevation: 0,
                      color: pageBg,
                      shape: Border(
                        top: BorderSide(
                          color: isDark
                              ? kVendorProfileDetailDarkBorder
                              : const Color(0xFFE0E0E0),
                          width: 1,
                        ),
                      ),
                      child: SafeArea(
                        top: false,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      footerTitleLine,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: sub,
                                      ),
                                    ),
                                    if (footerPriceLine != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        footerPriceLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: textColor,
                                          height: 1.1,
                                        ),
                                      ),
                                    ] else if (ctx != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        ctx.reservationTimeLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: innGreen,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              FilledButton(
                                onPressed: () {
                                  HapticFeedback.lightImpact();
                                  if (ctx != null &&
                                      ctx.planId != null &&
                                      ctx.planId!.isNotEmpty) {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => PublicPlanDetailScreen(
                                          user: widget.currentUser,
                                          hostedPlanId: ctx.planId!,
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  if (ctx != null) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Manage this booking from My reservations.',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    return;
                                  }
                                  if (!isReservable) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'This venue is closed and is not accepting reservations.',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    return;
                                  }
                                  if (offerings.isEmpty) {
                                    ScaffoldMessenger.of(context)
                                        .showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'This vendor has no offerings listed yet.',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                    return;
                                  }
                                  Navigator.of(context)
                                      .push(
                                    MaterialPageRoute<void>(
                                      builder: (_) =>
                                          DirectActivityReservationScreen(
                                        user: widget.currentUser,
                                        vendorId: widget.vendorId,
                                        vendor: Map<String, dynamic>.from(v),
                                      ),
                                    ),
                                  )
                                      .then((_) {
                                    if (mounted) {
                                      setState(() {
                                        _profileFuture = _loadVendorProfile();
                                      });
                                    }
                                  });
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: innGreen,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 28,
                                    vertical: 16,
                                  ),
                                  minimumSize: const Size(0, 52),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: const StadiumBorder(),
                                ),
                                child: const Text(
                                  'Reserve',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
          }
          final vendorMap = snap.data?.vendor;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: main),
              Positioned(
                top: math.max(topInset, 32),
                left: 0,
                right: 0,
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.chevron_left_rounded,
                          color: textColor, size: 40),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const Spacer(),
                    if (vendorMap != null)
                      DetailFavoriteButton(
                        isFavorite: _isFavorite,
                        enabled: !_favoriteBusy,
                        onPressed: () => _toggleFavorite(vendorMap),
                        iconColor: textColor,
                        iconSize: 28,
                      ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

