import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';
import 'package:app/app_colors.dart';
import 'package:app/vendor/pages/vendor_onboarding_screen.dart';
import 'package:app/vendor/pages/vendor_settings_screen.dart';
import 'package:app/vendor/vendor_language_controller.dart'
    show VendorLanguageController, vendorSansFont, vendorText;
import 'package:app/services/api_client.dart';
import 'package:app/services/auth_service.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/widgets/vendor_ratings_list_sheet.dart';
import 'package:app/user/widgets/vendor_slot_calendar.dart';
import 'package:app/widgets/inn_data_aware_image.dart';
import 'package:app/widgets/vendor_place_photo_lightbox.dart';
import 'package:app/widgets/vendor_profile_cover_header.dart';

/// Ratings rows fetched for header aggregate only (keeps payload small).
const int _kProfileRatingsFetchLimit = 1;

class VendorProfileScreen extends StatefulWidget {
  final AppUser vendor;
  final VoidCallback onLogout;
  final void Function(AppUser updatedVendor)? onVendorUpdated;

  const VendorProfileScreen({
    super.key,
    required this.vendor,
    required this.onLogout,
    this.onVendorUpdated,
  });

  @override
  State<VendorProfileScreen> createState() => _VendorProfileScreenState();
}

class _VendorProfileScreenState extends State<VendorProfileScreen> {
  final AuthService _authService = AuthService();
  final InnApiService _api = InnApiService();

  bool _descriptionExpanded = false;
  bool _refreshInFlight = false;
  int _ratingsLoadGen = 0;
  double _averageRating = 0;
  int _ratingCount = 0;

  AppUser get _v => widget.vendor;

  @override
  void initState() {
    super.initState();
    _loadRatingsSummary();
  }

  bool get _isArabic =>
      Directionality.maybeOf(context) == TextDirection.rtl ||
      VendorLanguageController.isArabic;

  String? _logoUrlForVendor(AppUser v) {
    final p = v.profilePhotoUrl?.trim();
    if (p != null && p.isNotEmpty) return p;
    final c = v.coverPhotoUrl?.trim();
    if (c != null && c.isNotEmpty) return c;
    final places = v.placePhotoUrls;
    if (places != null && places.isNotEmpty && places.first.trim().isNotEmpty) {
      return places.first.trim();
    }
    return null;
  }

  List<String> _categoriesForVendor(AppUser v) {
    final c = v.partnerCategory?.trim();
    if (c != null && c.isNotEmpty) return [c];
    return [];
  }

  Widget _buildAddPhotoPlaceholder(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outline.withOpacity(0.25)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.add_photo_alternate_outlined,
            size: 32,
            color: cs.onSurfaceVariant,
          ),
        ],
      ),
    );
  }

  Future<void> _loadRatingsSummary() async {
    final gen = ++_ratingsLoadGen;
    try {
      final page = await _api.getMyVendorRatings(limit: _kProfileRatingsFetchLimit);
      if (!mounted || gen != _ratingsLoadGen) return;
      setState(() {
        _averageRating = page.averageRating;
        _ratingCount = page.total;
      });
    } catch (_) {
      // Keep last known values; header still shows "No ratings yet" when count is 0.
    }
  }

  Future<void> _refreshFromServer() async {
    if (_refreshInFlight) return;
    _refreshInFlight = true;
    try {
      final updated = await _authService.refreshCurrentUser();
      if (mounted && updated != null) {
        widget.onVendorUpdated?.call(updated);
      }
      await _loadRatingsSummary();
    } on ApiException catch (e) {
      if (!mounted) return;
      final msg = e.toUserMessage();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            msg.isNotEmpty
                ? msg
                : vendorText(
                    context,
                    'Could not refresh profile.',
                    'تعذر تحديث الملف.',
                  ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vendorText(
              context,
              'Could not refresh profile.',
              'تعذر تحديث الملف.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      _refreshInFlight = false;
    }
  }

  Future<void> _showSettingsMenu(BuildContext context) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => VendorSettingsScreen(
          vendor: widget.vendor,
          onLogout: widget.onLogout,
          onVendorUpdated: widget.onVendorUpdated,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshFromServer();
  }

  Future<void> _openCompleteProfile(BuildContext context) async {
    if (widget.onVendorUpdated == null) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => VendorOnboardingScreen(
          vendor: widget.vendor,
          onComplete: widget.onVendorUpdated!,
        ),
      ),
    );
    if (!mounted) return;
    await _refreshFromServer();
  }

  void _openRatingsSheet(BuildContext context) {
    if (_ratingCount <= 0) return;
    showVendorRatingsListSheet(
      context: context,
      vendorId: widget.vendor.uid,
      vendorName: _v.vendorDisplayName,
    );
  }

  void _openPlacePhoto(BuildContext context, List<String> urls, int index) {
    final filled = urls.where((s) => s.trim().isNotEmpty).toList();
    if (filled.isEmpty) return;
    showVendorPlacePhotoLightbox(context, urls: filled, initialIndex: index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final textColor = theme.textTheme.bodyLarge?.color ?? colorScheme.onSurface;
    final sub = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final pageBg = theme.scaffoldBackgroundColor;
    final sheetSurface = colorScheme.surface;
    final topInset = MediaQuery.paddingOf(context).top;
    final sans = vendorSansFont();

    final isProfileComplete = VendorOnboardingScreen.isComplete(_v);
    final businessName = _v.vendorDisplayName;
    final description = _v.description?.trim() ?? '';
    final address = _v.businessAddress?.trim() ?? '';
    final hoursMap = _v.operatingHours;
    final hasHours = hoursMap != null && hoursMap.isNotEmpty;
    final checklist = <({String label, bool done})>[
      (
        label: vendorText(context, 'Business name', 'اسم النشاط'),
        done: (_v.businessName ?? '').trim().isNotEmpty
      ),
      (label: vendorText(context, 'Bio', 'نبذة'), done: description.isNotEmpty),
      (label: vendorText(context, 'Location', 'الموقع'), done: address.isNotEmpty),
      (
        label: vendorText(context, 'Guests', 'السعة'),
        done: _v.defaultCapacity != null && _v.defaultCapacity! > 0
      ),
      (label: vendorText(context, 'Working hours', 'ساعات العمل'), done: hasHours),
      (label: vendorText(context, 'Images', 'الصور'),
          done: (_v.placePhotoUrls ?? []).isNotEmpty),
    ];
    final completedCount = checklist.where((x) => x.done).length;

    final isReservable = _v.isReservable != false;
    final slotMin = _v.reservationSlotMinutes ?? 60;
    final placePhotos =
        (_v.placePhotoUrls ?? []).map((s) => s.trim()).where((s) => s.isNotEmpty).take(3).toList();

    Widget scrollContent = CustomScrollView(
      physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: VendorProfileCoverHeader(
            topInset: topInset,
            isDark: isDark,
            textColor: textColor,
            sub: sub,
            displayName: businessName,
            locationLine: address,
            logoUrl: _logoUrlForVendor(_v),
            capacity: _v.defaultCapacity,
            categories: _categoriesForVendor(_v),
            averageRating: _averageRating,
            ratingCount: _ratingCount,
            onRatingTap:
                _ratingCount > 0 ? () => _openRatingsSheet(context) : null,
          ),
        ),
        SliverToBoxAdapter(
          child: Transform.translate(
            offset: const Offset(0, -kVendorProfileCoverLogoSheetOverlap),
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(color: sheetSurface),
              padding: const EdgeInsets.fromLTRB(
                24,
                kVendorProfileSheetTopPaddingUnderLogo,
                24,
                32,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!isProfileComplete) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            vendorText(context,
                                'Profile completed ${completedCount}/${checklist.length}',
                                'اكتمال الملف $completedCount/${checklist.length}'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                              fontFamily: sans,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              value: checklist.isEmpty
                                  ? 0
                                  : completedCount / checklist.length,
                              minHeight: 6,
                              color: innGreen,
                              backgroundColor:
                                  colorScheme.onSurface.withOpacity(0.12),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final item in checklist)
                                _SetupStatusPill(
                                  label: item.label,
                                  done: item.done,
                                  fontFamily: sans,
                                ),
                            ],
                          ),
                          if (widget.onVendorUpdated != null) ...[
                            const SizedBox(height: 12),
                            TextButton(
                              onPressed: () => _openCompleteProfile(context),
                              child:
                                  Text(vendorText(context, 'Complete profile', 'إكمال الملف')),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                  ],
                  VendorProfileSheetSectionTitle(
                    text: vendorText(context, 'About', 'نبذة'),
                    color: textColor,
                  ),
                  const SizedBox(height: 10),
                  if (description.isNotEmpty)
                    Text(
                      description,
                      maxLines: _descriptionExpanded ? null : 5,
                      overflow: _descriptionExpanded
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.45,
                        color: sub,
                        fontFamily: sans,
                      ),
                      textAlign: _isArabic ? TextAlign.right : TextAlign.left,
                    )
                  else
                    Text(
                      vendorText(
                        context,
                        'Add your bio in Complete profile.',
                        'أضف نبذة في "إكمال الملف".',
                      ),
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.45,
                        color: sub,
                        fontFamily: sans,
                      ),
                      textAlign: _isArabic ? TextAlign.right : TextAlign.left,
                    ),
                  if (description.length > 200)
                    TextButton(
                      onPressed: () {
                        setState(() =>
                            _descriptionExpanded = !_descriptionExpanded);
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: innGreen,
                        padding: EdgeInsets.zero,
                      ),
                      child: Text(
                        _descriptionExpanded
                            ? vendorText(context, 'Less', 'أقل')
                            : vendorText(context, 'More', 'المزيد'),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontFamily: sans,
                        ),
                      ),
                    ),
                  if (isProfileComplete && placePhotos.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    VendorProfileSheetSectionTitle(
                      text: vendorText(context, 'Place photos', 'صور المكان'),
                      color: textColor,
                    ),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        const gap = 10.0;
                        const minFitTile = 80.0;
                        const scrollThumb = 100.0;
                        final w = constraints.maxWidth;
                        final urls = placePhotos;
                        final n = urls.length;
                        final cell = (w - gap * (n - 1)) / n;

                        Widget placePhotoTile(String url, int index) {
                          return Material(
                            type: MaterialType.transparency,
                            child: InkWell(
                              onTap: () =>
                                  _openPlacePhoto(context, urls, index),
                              borderRadius: BorderRadius.circular(12),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: InnDataAwareImage(
                                  imageUrl: url,
                                  fit: BoxFit.cover,
                                  placeholder: ColoredBox(color: sheetSurface),
                                  errorWidget: ColoredBox(
                                    color: sheetSurface,
                                    child: Icon(
                                      Icons.image_not_supported_outlined,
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (int i = 0; i < n; i++) ...[
                                if (i > 0) const SizedBox(width: gap),
                                Expanded(
                                  child: AspectRatio(
                                    aspectRatio: 1,
                                    child:
                                        placePhotoTile(urls[i], i),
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
                  ] else if (isProfileComplete) ...[
                    const SizedBox(height: 22),
                    VendorProfileSheetSectionTitle(
                      text: vendorText(context, 'Place photos', 'صور المكان'),
                      color: textColor,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: List.generate(3, (index) {
                        return Expanded(
                          child: Padding(
                            padding:
                                EdgeInsets.only(right: index == 2 ? 0 : 8),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Material(
                                type: MaterialType.transparency,
                                child: InkWell(
                                  onTap: widget.onVendorUpdated != null
                                      ? () => _openCompleteProfile(context)
                                      : null,
                                  borderRadius: BorderRadius.circular(10),
                                  child: _buildAddPhotoPlaceholder(context),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                  const SizedBox(height: 40),
                  VendorProfileSheetSectionTitle(
                    text: vendorText(context, 'Availability', 'التوفر'),
                    color: textColor,
                  ),
                  const SizedBox(height: 6),
                  if (!hasHours)
                    Text(
                      vendorText(
                        context,
                        'Set your working hours after completing profile.',
                        'حدّد ساعات العمل بعد إكمال الملف.',
                      ),
                      style: TextStyle(
                          fontSize: 12, color: sub, fontFamily: sans),
                    )
                  else if (!isReservable)
                    Text(
                      vendorText(
                        context,
                        'Direct reservations are off for your listing.',
                        'الحجز المباشر غير مفعّل لملفك.',
                      ),
                      style: TextStyle(
                          fontSize: 12, color: sub, fontFamily: sans),
                    )
                  else
                    Text(
                      vendorText(
                        context,
                        'Typical weekly slots guests can book (next 8 days).',
                        'الفترات المعتادة التي يمكن للضيوف حجزها (الأيام الثمانية القادمة).',
                      ),
                      style: TextStyle(
                          fontSize: 12, color: sub, fontFamily: sans),
                    ),
                  if (hasHours && isReservable) ...[
                    const SizedBox(height: 16),
                    VendorSlotCalendar(
                      textColor: textColor,
                      sub: sub,
                      operatingHours: hoursMap,
                      slotMinutes: slotMin,
                      reserved: const [],
                    ),
                  ],
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ],
    );

    return Material(
      color: pageBg,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          RefreshIndicator(
            color: innGreen,
            onRefresh: _refreshFromServer,
            child: scrollContent,
          ),
          PositionedDirectional(
            end: 4,
            top: topInset + 4,
            child: Semantics(
              label: vendorText(context, 'Settings', 'الإعدادات'),
              button: true,
              child: IconButton(
                icon: Icon(
                  Icons.more_vert,
                  color: textColor,
                ),
                tooltip: vendorText(context, 'Settings', 'الإعدادات'),
                onPressed: () => _showSettingsMenu(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SetupStatusPill extends StatelessWidget {
  final String label;
  final bool done;
  final String fontFamily;

  const _SetupStatusPill({
    required this.label,
    required this.done,
    required this.fontFamily,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: done ? innGreen.withOpacity(0.14) : cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        done ? '$label ✓' : label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: done ? innGreen : cs.onSurfaceVariant,
          fontFamily: fontFamily,
        ),
      ),
    );
  }
}
