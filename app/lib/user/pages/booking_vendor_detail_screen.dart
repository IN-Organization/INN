import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:app/app_colors.dart';
import 'package:app/models/operating_hours.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/public_plan_detail_screen.dart';
import 'package:app/widgets/inn_data_aware_image.dart';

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

  const _VendorProfileLoad({required this.vendor, this.user});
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

/// Short line for header category card (first few names, comma-separated).
String _vendorCategoryLine(List<String> categories) {
  if (categories.isEmpty) return '—';
  return categories.take(4).join(', ');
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

List<Map<String, dynamic>> _vReservedSlots(Map<String, dynamic> m) {
  final raw = m['reservedSlots'] ?? m['reserved_slots'];
  if (raw is! List) return [];
  final out = <Map<String, dynamic>>[];
  for (final e in raw) {
    if (e is Map) out.add(Map<String, dynamic>.from(e));
  }
  return out;
}

Map<String, DayHours>? _vOperatingHours(Map<String, dynamic> m) {
  final oh = m['operatingHours'] ?? m['operating_hours'];
  if (oh is! Map) return null;
  final out = <String, DayHours>{};
  for (final e in oh.entries) {
    final val = e.value;
    out[e.key.toString()] = DayHours.fromMap(
      val is Map<String, dynamic> ? val : null,
    );
  }
  return out.isEmpty ? null : out;
}

DateTime? _parseIsoLocal(dynamic value) {
  if (value is! String) return null;
  return DateTime.tryParse(value)?.toLocal();
}

DateTime? _slotStartFromLabel(DateTime day, String label) {
  final parts = label.split(' ');
  if (parts.length != 2) return null;
  final hm = parts[0].split(':');
  if (hm.length != 2) return null;
  final h = int.tryParse(hm[0]);
  final m = int.tryParse(hm[1]);
  if (h == null || m == null) return null;
  final period = parts[1].toUpperCase();
  final hour24 = period == 'PM' ? (h % 12) + 12 : (h % 12);
  return DateTime(day.year, day.month, day.day, hour24, m);
}

int _slotLabelSortKey(String label) {
  final parts = label.split(' ');
  if (parts.length != 2) return 0;
  final hm = parts[0].split(':');
  if (hm.length != 2) return 0;
  final h = int.tryParse(hm[0]) ?? 0;
  final m = int.tryParse(hm[1]) ?? 0;
  final period = parts[1].toUpperCase();
  final h24 = period == 'PM' ? (h % 12) + 12 : (h % 12);
  return h24 * 60 + m;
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
  if (price is int) return 'EGP $price';
  if (price is double) {
    if (price == price.roundToDouble()) return 'EGP ${price.toInt()}';
    return 'EGP ${price.toStringAsFixed(2)}';
  }
  final s = price.toString().trim();
  if (s.isEmpty) return null;
  return 'EGP $s';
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
  if (ctx != null && ctx.planTitle.trim().isNotEmpty) return ctx.planTitle;
  return displayName;
}

String? _footerOfferingPriceLine(List<Map<String, dynamic>> offerings) {
  if (offerings.isEmpty) return null;
  return _formatOfferingPrice(offerings.first['price']);
}

/// Header logo size; only the top quarter sits on the gradient; the rest overlaps the sheet.
const double _kVendorCoverLogoSize = 100;

const String _kLocationPinAsset = 'assets/location.svg';
const double _kVendorCoverLogoHalf = _kVendorCoverLogoSize / 2;
const double _kVendorCoverLogoQuarter = _kVendorCoverLogoSize / 4;
/// Pull sheet up by the portion of the logo below the gradient (bottom ¾).
const double _kVendorCoverLogoSheetOverlap =
    _kVendorCoverLogoSize - _kVendorCoverLogoQuarter;

/// White sheet top padding: ~40 logical px from stat cards to first sheet section.
const double _kVendorSheetTopPaddingUnderLogo =
    _kVendorCoverLogoSheetOverlap + 20;

/// Borders on this screen in dark mode (footer, calendar, stat cards, logo tile).
const Color _kVendorDetailDarkBorder = Color(0xFF343434);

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

  @override
  void initState() {
    super.initState();
    _ensureProfileFuture();
  }

  @override
  void reassemble() {
    super.reassemble();
    _ensureProfileFuture();
  }

  Future<_VendorProfileLoad?> _loadVendorProfile() async {
    final raw = await _api.getVendorById(widget.vendorId);
    if (raw == null) return null;
    final user = await _friendService.getUserByUid(widget.vendorId);
    return _VendorProfileLoad(
      vendor: Map<String, dynamic>.from(raw),
      user: user,
    );
  }

  void _openPlacePhotoViewer(List<String> urls, int initialIndex) {
    if (urls.isEmpty) return;
    final i = initialIndex.clamp(0, urls.length - 1);
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      useSafeArea: false,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: EdgeInsets.zero,
          backgroundColor: Colors.transparent,
          child: SizedBox(
            width: MediaQuery.sizeOf(dialogContext).width,
            height: MediaQuery.sizeOf(dialogContext).height,
            child: _PlacePhotosViewer(urls: urls, initialIndex: i),
          ),
        );
      },
    );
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
              final slotMin = _vInt(v, ['reservationSlotMinutes', 'reservation_slot_minutes']);
              final categories = _vActivityCategories(v);
              final offerings = _vOfferings(v);
              final footerPriceLine = _footerOfferingPriceLine(offerings);
              final footerTitleLine =
                  _footerOfferingTitle(offerings, ctx, displayName);
              final reserved = _vReservedSlots(v);
              final hoursMap =
                  _vOperatingHours(v) ?? defaultOperatingHours;
              final placePhotos = _vPlacePhotos(v);

              main = Stack(
                fit: StackFit.expand,
                children: [
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: _VendorCoverHeader(
                          topInset: topInset,
                          isDark: isDark,
                          textColor: textColor,
                          sub: sub,
                          displayName: displayName,
                          locationLine: locationLine,
                          logoUrl: logoUrl,
                          capacity: capacity,
                          categories: categories,
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Transform.translate(
                          offset:
                              const Offset(0, -_kVendorCoverLogoSheetOverlap),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: sheetSurface,
                            ),
                            padding: const EdgeInsets.fromLTRB(
                              24,
                              _kVendorSheetTopPaddingUnderLogo,
                              24,
                              120,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (desc.isNotEmpty) ...[
                                  _SectionTitle(text: 'About', color: textColor),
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
                                _SectionTitle(
                                  text: 'Availability',
                                  color: textColor,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Next 8 days · dimmed = reserved or already ended.',
                                  style: TextStyle(fontSize: 12, color: sub),
                                ),
                                const SizedBox(height: 16),
                                _VendorSlotCalendar(
                                  isDark: isDark,
                                  textColor: textColor,
                                  sub: sub,
                                  operatingHours: hoursMap,
                                  slotMinutes: slotMin ?? 60,
                                  reserved: reserved,
                                ),
                                if (ctx != null) ...[
                                  const SizedBox(height: 22),
                                  _SectionTitle(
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
                              ? _kVendorDetailDarkBorder
                              : Colors.black.withValues(alpha: 0.12),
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
                                onPressed: (ctx?.planId != null &&
                                        ctx!.planId!.isNotEmpty)
                                    ? () {
                                        HapticFeedback.lightImpact();
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                PublicPlanDetailScreen(
                                              user: widget.currentUser,
                                              hostedPlanId: ctx.planId!,
                                            ),
                                          ),
                                        );
                                      }
                                    : () {
                                        HapticFeedback.lightImpact();
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              offerings.isEmpty
                                                  ? 'This vendor has no offerings listed yet.'
                                                  : 'Open a plan that includes this vendor to reserve.',
                                            ),
                                            behavior:
                                                SnackBarBehavior.floating,
                                          ),
                                        );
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
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: main),
              Positioned(
                top: math.max(topInset, 32),
                left: 0,
                child: IconButton(
                  icon: Icon(Icons.chevron_left_rounded,
                      color: textColor, size: 40),
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Fullscreen-style viewer for vendor place photos (swipe between, tap outside closes).
class _PlacePhotosViewer extends StatefulWidget {
  final List<String> urls;
  final int initialIndex;

  const _PlacePhotosViewer({
    required this.urls,
    required this.initialIndex,
  });

  @override
  State<_PlacePhotosViewer> createState() => _PlacePhotosViewerState();
}

class _PlacePhotosViewerState extends State<_PlacePhotosViewer> {
  late final PageController _pageController;
  late int _current;

  @override
  void initState() {
    super.initState();
    _current =
        widget.initialIndex.clamp(0, widget.urls.length - 1);
    _pageController = PageController(initialPage: _current);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pageController,
            itemCount: widget.urls.length,
            onPageChanged: (idx) => setState(() => _current = idx),
            itemBuilder: (context, idx) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: InnDataAwareImage(
                    imageUrl: widget.urls[idx],
                    fit: BoxFit.contain,
                    placeholder: const Center(
                      child: SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                    errorWidget: const Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.white54,
                      size: 56,
                    ),
                  ),
                ),
              );
            },
          ),
          SafeArea(
            child: Stack(
              children: [
                if (widget.urls.length > 1)
                  Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 0, 0),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          child: Text(
                            '${_current + 1} / ${widget.urls.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, 4, 4, 0),
                    child: IconButton(
                      style: IconButton.styleFrom(
                        backgroundColor:
                            Colors.black.withValues(alpha: 0.45),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Week strip + slot chips: open hours from [operatingHours], reserved windows dimmed.
class _VendorSlotCalendar extends StatefulWidget {
  final bool isDark;
  final Color textColor;
  final Color sub;
  final Map<String, DayHours> operatingHours;
  final int slotMinutes;
  final List<Map<String, dynamic>> reserved;

  const _VendorSlotCalendar({
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.operatingHours,
    required this.slotMinutes,
    required this.reserved,
  });

  @override
  State<_VendorSlotCalendar> createState() => _VendorSlotCalendarState();
}

class _VendorSlotCalendarState extends State<_VendorSlotCalendar> {
  int _dayIndex = 0;

  List<DateTime> get _days {
    final n = DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    return List.generate(8, (i) => today.add(Duration(days: i)));
  }

  bool _labelInPast(DateTime day, String label) {
    final slotStart = _slotStartFromLabel(day, label);
    if (slotStart == null) return false;
    final sm = widget.slotMinutes <= 0 ? 60 : widget.slotMinutes;
    final slotEnd = slotStart.add(Duration(minutes: sm));
    final now = DateTime.now();
    return !slotEnd.isAfter(now);
  }

  bool _labelBooked(DateTime day, String label) {
    final slotStart = _slotStartFromLabel(day, label);
    if (slotStart == null) return false;
    final sm = widget.slotMinutes <= 0 ? 60 : widget.slotMinutes;
    final slotEnd = slotStart.add(Duration(minutes: sm));
    for (final r in widget.reserved) {
      final rs = _parseIsoLocal(r['scheduledStart'] ?? r['scheduled_start']);
      if (rs == null) continue;
      if (rs.year != day.year || rs.month != day.month || rs.day != day.day) {
        continue;
      }
      DateTime? re = _parseIsoLocal(r['scheduledEnd'] ?? r['scheduled_end']);
      re ??= rs.add(Duration(minutes: sm));
      if (!re.isAfter(rs)) {
        re = rs.add(Duration(minutes: sm));
      }
      if (slotStart.isBefore(re) && slotEnd.isAfter(rs)) return true;
    }
    return false;
  }

  String _dayHeader(DateTime d) {
    final n = DateTime.now();
    final t = DateTime(n.year, n.month, n.day);
    if (DateTime(d.year, d.month, d.day) == t) return 'Today';
    return DateFormat('EEE').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final slotChipFill = Theme.of(context).cardColor;
    final days = _days;
    final idx = _dayIndex.clamp(0, days.length - 1);
    final selected = days[idx];
    final sm = widget.slotMinutes <= 0 ? 60 : widget.slotMinutes;
    final slots = timeSlotsForDate(
      widget.operatingHours,
      selected,
      slotMinutes: sm,
    );
    slots.sort((a, b) => _slotLabelSortKey(a).compareTo(_slotLabelSortKey(b)));

    final chipBorder = widget.isDark
        ? _kVendorDetailDarkBorder
        : Colors.grey.shade300;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 72,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            itemBuilder: (context, i) {
              final d = days[i];
              final sel = i == idx;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Material(
                  color: sel ? innGreen : surface,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: sel
                        ? BorderSide.none
                        : BorderSide(color: chipBorder, width: 1),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _dayIndex = i),
                    child: SizedBox(
                      width: 52,
                      height: 72,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _dayHeader(d),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: sel ? Colors.white : widget.sub,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${d.day}',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: sel ? Colors.white : widget.textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        if (slots.isEmpty)
          Text(
            'Closed on this day.',
            style: TextStyle(fontSize: 13, color: widget.sub),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: slots.map((label) {
              final booked = _labelBooked(selected, label);
              final past = _labelInPast(selected, label);
              final dimmed = booked || past;
              return Opacity(
                opacity: dimmed ? 0.4 : 1,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: slotChipFill,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: chipBorder, width: 1),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: widget.textColor
                          .withValues(alpha: dimmed ? 0.55 : 1),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final Color color;

  const _SectionTitle({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w800,
        color: color,
        fontFamily: 'Poppins',
      ),
    );
  }
}

/// Rounded stat card under the vendor header (capacity / category).
class _VendorHeaderStatCard extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;
  final Color textColor;
  final Color sub;

  const _VendorHeaderStatCard({
    required this.label,
    required this.value,
    required this.isDark,
    required this.textColor,
    required this.sub,
  });

  @override
  Widget build(BuildContext context) {
    final border =
        isDark ? _kVendorDetailDarkBorder : Colors.grey.shade300;
    final fill = Theme.of(context).cardColor;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: sub,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: textColor,
              height: 1.2,
              fontFamily: 'Poppins',
            ),
          ),
        ],
      ),
    );
  }
}

/// Brand gradient cover: primary at top → [ColorScheme.surface] (sheet line).
/// Only the top quarter of the logo sits on the gradient; the sheet meets the rest.
class _VendorCoverHeader extends StatelessWidget {
  /// Colored band height below safe top. With [_belowSafe] and logo overlap math,
  /// gradient paint height below status bar = 110 logical px (79 + 56 − 50 + 25).
  static const double _gradientBodyHeight = 79;

  static const double _belowSafe = 56.0;

  /// Gap below logo row + two stat cards + bottom spacing (includes 24px gap).
  static const double _cardsBlockHeight = 116;

  final double topInset;
  final bool isDark;
  final Color textColor;
  final Color sub;
  final String displayName;
  final String locationLine;
  final String? logoUrl;
  final int? capacity;
  final List<String> categories;

  const _VendorCoverHeader({
    required this.topInset,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.displayName,
    required this.locationLine,
    required this.logoUrl,
    required this.capacity,
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    final logoAnchorBottom = topInset + _belowSafe + _gradientBodyHeight;
    final logoTop = logoAnchorBottom - _kVendorCoverLogoHalf;
    /// Bottom of painted gradient: only the top quarter of the logo is on the cover.
    final gradientPaintBottom = logoTop + _kVendorCoverLogoQuarter;
    final stackHeight =
        logoAnchorBottom + _kVendorCoverLogoHalf + _cardsBlockHeight;

    final cap = capacity;
    final capacityValue = (cap != null && cap > 0)
        ? 'Up to $cap guests'
        : '—';

    return SizedBox(
      height: stackHeight,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: gradientPaintBottom,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    isDark
                        ? innGreen.withValues(alpha: 0.92)
                        : innGreen,
                    Theme.of(context).colorScheme.surface,
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            top: logoTop,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _VendorLogoTile(
                      url: logoUrl,
                      displayName: displayName,
                      isDark: isDark,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayName,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                              height: 1.2,
                              fontFamily: 'Poppins',
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (locationLine.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                SvgPicture.asset(
                                  _kLocationPinAsset,
                                  width: 16,
                                  height: 16,
                                  colorFilter: ColorFilter.mode(
                                      sub, BlendMode.srcIn),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    locationLine,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: sub,
                                      height: 1.25,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _VendorHeaderStatCard(
                        label: 'Capacity',
                        value: capacityValue,
                        isDark: isDark,
                        textColor: textColor,
                        sub: sub,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _VendorHeaderStatCard(
                        label: 'Category',
                        value: _vendorCategoryLine(categories),
                        isDark: isDark,
                        textColor: textColor,
                        sub: sub,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorLogoTile extends StatelessWidget {
  final String? url;
  final String displayName;
  final bool isDark;

  const _VendorLogoTile({
    required this.url,
    required this.displayName,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    final border = isDark
        ? _kVendorDetailDarkBorder
        : Colors.white.withValues(alpha: 0.85);
    return Container(
      width: _kVendorCoverLogoSize,
      height: _kVendorCoverLogoSize,
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(_kVendorCoverLogoSize * 16 / 76),
        border: Border.all(color: border, width: 1.5),
        color: surface,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(_kVendorCoverLogoSize * 0.19),
        child: url != null && url!.isNotEmpty
            ? InnDataAwareImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: ColoredBox(color: surface),
                errorWidget:
                    _VendorLogoPlaceholder(displayName: displayName, isDark: isDark),
              )
            : _VendorLogoPlaceholder(displayName: displayName, isDark: isDark),
      ),
    );
  }
}

class _VendorLogoPlaceholder extends StatelessWidget {
  final String displayName;
  final bool isDark;

  const _VendorLogoPlaceholder({
    required this.displayName,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surface,
      child: Center(
        child: Text(
          _vendorInitialGlyph(displayName),
          style: TextStyle(
            fontSize: _kVendorCoverLogoSize * 28 / 76,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white70 : innGreen.withValues(alpha: 0.75),
            fontFamily: 'Poppins',
          ),
        ),
      ),
    );
  }
}

String _vendorInitialGlyph(String name) {
  final t = name.trim();
  if (t.isEmpty) return '?';
  final it = t.runes.iterator;
  if (!it.moveNext()) return '?';
  final ch = String.fromCharCode(it.current);
  return ch.toUpperCase();
}
