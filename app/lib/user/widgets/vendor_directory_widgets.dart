import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:app/app_colors.dart';
import 'package:app/formatting/price_display.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/widgets/inn_skeleton.dart';

String vendorDirectoryDisplayName(Map<String, dynamic> v) {
  return (v['businessName'] ??
          v['business_name'] ??
          v['name'] ??
          'Vendor')
      .toString();
}

String vendorDirectoryUid(Map<String, dynamic> v) {
  return (v['id'] ?? v['uid'] ?? v['userId'] ?? v['user_id'])
      .toString()
      .trim();
}

/// Vendor logo (profile photo only — not the Activities card hero).
String? vendorDirectoryImageUrl(Map<String, dynamic> v) {
  final url = (v['profilePhotoUrl'] ?? v['profile_photo_url'] ?? '')
      .toString()
      .trim();
  if (url.isEmpty) return null;
  return url;
}

/// Hero image for Activities browse cards (`cover_photo_url` only).
String? vendorDirectoryCoverImageUrl(Map<String, dynamic> v) {
  final cover = (v['coverPhotoUrl'] ?? v['cover_photo_url'] ?? '')
      .toString()
      .trim();
  if (cover.isEmpty) return null;
  return cover;
}

double vendorDirectoryAverageRating(Map<String, dynamic> v) {
  final raw = v['averageRating'] ?? v['average_rating'];
  if (raw is num) return raw.toDouble();
  return double.tryParse(raw?.toString() ?? '') ?? 0;
}

bool vendorDirectoryMatchesCategory(Map<String, dynamic> v, String filter) {
  final raw = v['activityCategories'] ?? v['activity_categories'];
  if (raw is! List) return false;
  final f = filter.toLowerCase();
  for (final c in raw) {
    final s = c.toString().toLowerCase();
    if (s == f || s.contains(f) || f.contains(s)) return true;
  }
  return false;
}

const double kActivitiesVendorCoverAspectRatio = 1.5;
const double kActivitiesVendorGridPaddingH = 32;
const double kActivitiesVendorGridCrossAxisSpacing = 12;
const double kActivitiesVendorGridMainAxisSpacing = 24;
const double kActivitiesVendorNameToPriceGap = 7;
const double kActivitiesVendorLogoSize = 56;
const double kActivitiesVendorLogoRadius = 10;
/// Bottom quarter of logo on card; top three-quarters on cover.
const double kActivitiesVendorLogoOnCard = kActivitiesVendorLogoSize * 0.25;
const double kActivitiesVendorLogoOverlap =
    kActivitiesVendorLogoSize - kActivitiesVendorLogoOnCard;
const double kActivitiesVendorLogoGapBelow = 16;
const double kActivitiesVendorImageBorderWidth = 1;

/// Activities browse UI chrome (search field, vendor cards) — light theme.
const Color kActivitiesBrowseChromeBgLight = Color(0xFFF2F2F2);

Color activitiesBrowseChromeBackground(
  BuildContext context, {
  required bool isDark,
}) {
  if (isDark) return Theme.of(context).cardColor;
  return kActivitiesBrowseChromeBgLight;
}

/// Grid cell width for the 2-column Activities vendor grid.
double activitiesVendorGridCellWidth(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  return (w - kActivitiesVendorGridPaddingH - kActivitiesVendorGridCrossAxisSpacing) /
      2;
}

/// Footer block height under the cover (must stay in sync with card padding).
double activitiesVendorGridFooterHeight({
  required bool hasLogo,
  required bool hasPrice,
}) {
  final footerTop = hasLogo
      ? kActivitiesVendorLogoOnCard + kActivitiesVendorLogoGapBelow
      : 12.0;
  const titleLineH = 12.0 * 1.2;
  const priceLineH = 14.0 * 1.2;
  const footerBottom = 12.0;
  return footerTop +
      titleLineH +
      (hasPrice ? kActivitiesVendorNameToPriceGap + priceLineH : 0) +
      footerBottom;
}

/// Matches [ActivitiesVendorGridCard] height (cover + footer). Slight slack for border/rounding.
double activitiesVendorGridChildAspectRatio(double cellWidth) {
  const layoutSlack = 3.0;
  final coverH = cellWidth / kActivitiesVendorCoverAspectRatio;
  final footerH = activitiesVendorGridFooterHeight(
    hasLogo: true,
    hasPrice: true,
  );
  return cellWidth / (coverH + footerH + layoutSlack);
}

/// Home Activities strip: same width as the 2-column Activities browse grid.
double homeActivitiesStripCardWidth(BuildContext context) {
  return activitiesVendorGridCellWidth(context);
}

/// Fixed row height for [HomeActivitiesVendorStrip] horizontal lists.
double homeActivitiesStripRowHeight(double cardWidth) {
  const layoutSlack = 3.0;
  final coverH = cardWidth / kActivitiesVendorCoverAspectRatio;
  final footerH = activitiesVendorGridFooterHeight(
    hasLogo: true,
    hasPrice: true,
  );
  return coverH + footerH + layoutSlack;
}

const double kHomeActivitiesStripRowGap = 12;

/// Column count for paired home strip (two cards per column, one scroll).
int homeActivitiesStripColumnCount(int vendorCount) {
  if (vendorCount <= 0) return 0;
  return (vendorCount + 1) ~/ 2;
}

/// Home tab: two rows of [ActivitiesVendorGridCard] in one horizontal scroll.
class HomeActivitiesVendorStrip extends StatelessWidget {
  final AppUser currentUser;
  final List<Map<String, dynamic>> vendors;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const HomeActivitiesVendorStrip({
    super.key,
    required this.currentUser,
    required this.vendors,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
  });

  Widget _card({
    required Map<String, dynamic> vendor,
    required double cardWidth,
    required double rowHeight,
  }) {
    return SizedBox(
      width: cardWidth,
      height: rowHeight,
      child: ActivitiesVendorGridCard(
        currentUser: currentUser,
        vendor: vendor,
        isDark: isDark,
        textColor: textColor,
        secondaryColor: secondaryColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (vendors.isEmpty) return const SizedBox.shrink();

    final cardWidth = homeActivitiesStripCardWidth(context);
    final rowHeight = homeActivitiesStripRowHeight(cardWidth);
    final twoRows = vendors.length > 1;
    final stripHeight =
        twoRows ? rowHeight * 2 + kHomeActivitiesStripRowGap : rowHeight;
    final columnCount = homeActivitiesStripColumnCount(vendors.length);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: stripHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: columnCount,
            separatorBuilder: (_, __) =>
                const SizedBox(width: kActivitiesVendorGridCrossAxisSpacing),
            itemBuilder: (context, col) {
              final topIndex = col * 2;
              final bottomIndex = topIndex + 1;
              return SizedBox(
                width: cardWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _card(
                      vendor: vendors[topIndex],
                      cardWidth: cardWidth,
                      rowHeight: rowHeight,
                    ),
                    if (twoRows) ...[
                      const SizedBox(height: kHomeActivitiesStripRowGap),
                      if (bottomIndex < vendors.length)
                        _card(
                          vendor: vendors[bottomIndex],
                          cardWidth: cardWidth,
                          rowHeight: rowHeight,
                        )
                      else
                        SizedBox(width: cardWidth, height: rowHeight),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// Placeholder for [HomeActivitiesVendorStrip] while vendors load.
class HomeActivitiesVendorStripSkeleton extends StatelessWidget {
  const HomeActivitiesVendorStripSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final cardWidth = homeActivitiesStripCardWidth(context);
    final rowHeight = homeActivitiesStripRowHeight(cardWidth);
    final stripHeight = rowHeight * 2 + kHomeActivitiesStripRowGap;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: stripHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: 3,
            separatorBuilder: (_, __) =>
                const SizedBox(width: kActivitiesVendorGridCrossAxisSpacing),
            itemBuilder: (_, __) {
              return SizedBox(
                width: cardWidth,
                child: Column(
                  children: [
                    SizedBox(
                      width: cardWidth,
                      height: rowHeight,
                      child: const _ActivitiesVendorGridSkeletonTile(),
                    ),
                    const SizedBox(height: kHomeActivitiesStripRowGap),
                    SizedBox(
                      width: cardWidth,
                      height: rowHeight,
                      child: const _ActivitiesVendorGridSkeletonTile(),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

/// 2-column activity cards placeholder (Activities tab).
class ActivitiesVendorGridSkeleton extends StatelessWidget {
  final double height;

  const ActivitiesVendorGridSkeleton({super.key, this.height = 520});

  @override
  Widget build(BuildContext context) {
    final aspectRatio =
        activitiesVendorGridChildAspectRatio(activitiesVendorGridCellWidth(context));
    return SizedBox(
      height: height,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: kActivitiesVendorGridCrossAxisSpacing,
          mainAxisSpacing: kActivitiesVendorGridMainAxisSpacing,
          childAspectRatio: aspectRatio,
        ),
        itemCount: 6,
        itemBuilder: (_, __) => const _ActivitiesVendorGridSkeletonTile(),
      ),
    );
  }
}

class _ActivitiesVendorGridSkeletonTile extends StatelessWidget {
  const _ActivitiesVendorGridSkeletonTile();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InnShimmer(
      child: Container(
        decoration: BoxDecoration(
          color: activitiesBrowseChromeBackground(context, isDark: isDark),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return InnSkeletonBox(
                    height: constraints.maxHeight,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(13),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InnSkeletonBox(
                    height: 11,
                    width: 72,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 8),
                  InnSkeletonBox(
                    height: 14,
                    width: 88,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Activity browse card: cover image, vendor name, offering price (2-column grid).
/// Clips image to rounded rect, then paints border on top (avoids corner bleed).
class _ActivitiesFramedImage extends StatelessWidget {
  const _ActivitiesFramedImage({
    required this.borderRadius,
    required this.borderColor,
    required this.child,
    this.width,
    this.height,
  });

  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final Color borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: borderRadius,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: borderRadius,
                  border: Border.all(
                    color: borderColor,
                    width: kActivitiesVendorImageBorderWidth,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActivitiesVendorGridCard extends StatelessWidget {
  final AppUser? currentUser;
  final Map<String, dynamic> vendor;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;
  final VoidCallback? onTap;

  const ActivitiesVendorGridCard({
    super.key,
    this.currentUser,
    required this.vendor,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
    this.onTap,
  });

  void _handleTap(BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }
    final user = currentUser;
    if (user == null) return;
    _openVendor(context, user);
  }

  void _openVendor(BuildContext context, AppUser user) {
    final vendorUid = vendorDirectoryUid(vendor);
    if (vendorUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This vendor has no profile id yet.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingVendorDetailScreen(
          currentUser: user,
          vendorId: vendorUid,
          bookingContext: null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = vendorDirectoryDisplayName(vendor);
    final coverUrl = vendorDirectoryCoverImageUrl(vendor);
    final logoUrl = vendorDirectoryImageUrl(vendor);
    final priceLabel = formatVendorPriceLabelFromMap(vendor);
    final rating = vendorDirectoryAverageRating(vendor);
    final cardBg =
        activitiesBrowseChromeBackground(context, isDark: isDark);
    final imageBorder =
        isDark ? innDarkDivider(0.5) : const Color(0xFFE5E7EB);

    final hasLogo = logoUrl != null && logoUrl!.isNotEmpty;
    final hasPrice = priceLabel.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final footerH = activitiesVendorGridFooterHeight(
          hasLogo: hasLogo,
          hasPrice: hasPrice,
        );
        final idealCoverH =
            constraints.maxWidth / kActivitiesVendorCoverAspectRatio;
        var coverH = idealCoverH;
        if (constraints.hasBoundedHeight && constraints.maxHeight.isFinite) {
          coverH = (constraints.maxHeight - footerH).clamp(0.0, idealCoverH);
        }

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _handleTap(context),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: coverH,
                    width: double.infinity,
                    child: _ActivitiesFramedImage(
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(13),
                      ),
                      borderColor: imageBorder,
                      child: VendorDirectoryImage(
                        imageUrl: coverUrl,
                        isDark: isDark,
                        secondaryColor: secondaryColor,
                        placeholderColor:
                            isDark ? innDarkBackground : innLightCard,
                      ),
                    ),
                  ),
                  Stack(
                clipBehavior: Clip.none,
                children: [
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      10,
                      hasLogo
                          ? kActivitiesVendorLogoOnCard +
                              kActivitiesVendorLogoGapBelow
                          : 12,
                      10,
                      12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? textColor : Colors.black,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            if (rating > 0) ...[
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.star_rounded,
                                size: 12,
                                color: Color(0xFFFFC107),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                rating.toStringAsFixed(1),
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: secondaryColor,
                                  height: 1.2,
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (priceLabel.isNotEmpty) ...[
                          const SizedBox(
                            height: kActivitiesVendorNameToPriceGap,
                          ),
                          Text(
                            priceLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                              height: 1.2,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (hasLogo)
                    Positioned(
                      top: -kActivitiesVendorLogoOverlap,
                      left: 10,
                      child: _ActivitiesFramedImage(
                        width: kActivitiesVendorLogoSize,
                        height: kActivitiesVendorLogoSize,
                        borderRadius: BorderRadius.circular(
                          kActivitiesVendorLogoRadius,
                        ),
                        borderColor: imageBorder,
                        child: VendorDirectoryImage(
                          imageUrl: logoUrl,
                          isDark: isDark,
                          secondaryColor: secondaryColor,
                          placeholderColor: cardBg,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      },
    );
  }
}

/// 4-column vendor grid placeholder (home Activities strip).
class VendorDirectoryGridSkeleton extends StatelessWidget {
  final double height;

  const VendorDirectoryGridSkeleton({super.key, this.height = 420});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 0.64,
        ),
        itemCount: 12,
        itemBuilder: (_, __) {
          return InnShimmer(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final side = constraints.maxWidth;
                final theme = Theme.of(context);
                const tileFill = Colors.white;
                final tileBorder = theme.brightness == Brightness.dark
                    ? const Color(0xFF343434)
                    : const Color(0xFFE5E7EB);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: side,
                      height: side,
                      decoration: BoxDecoration(
                        color: tileFill,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: tileBorder,
                          width: 1,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InnSkeletonBox(
                        width: side,
                        height: side,
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    const SizedBox(height: 8),
                    InnSkeletonBox(
                      height: 10,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 4),
                    InnSkeletonBox(
                      height: 10,
                      width: 40,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class VendorDirectoryCell extends StatelessWidget {
  final AppUser currentUser;
  final String vendorUid;
  final String name;
  final String? imageUrl;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const VendorDirectoryCell({
    super.key,
    required this.currentUser,
    required this.vendorUid,
    required this.name,
    required this.imageUrl,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
  });

  void _openVendor(BuildContext context) {
    if (vendorUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This vendor has no profile id yet.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingVendorDetailScreen(
          currentUser: currentUser,
          vendorId: vendorUid,
          bookingContext: null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.maxWidth;
        const tileFill = Colors.white;
        final tileBorder = isDark
            ? const Color(0xFF343434)
            : const Color(0xFFE5E7EB);
        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _openVendor(context),
            borderRadius: BorderRadius.circular(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: side,
                  height: side,
                  decoration: BoxDecoration(
                    color: tileFill,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: tileBorder,
                      width: 1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: VendorDirectoryImage(
                    imageUrl: imageUrl,
                    isDark: isDark,
                    secondaryColor: secondaryColor,
                    placeholderColor: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class VendorDirectoryImage extends StatelessWidget {
  final String? imageUrl;
  final bool isDark;
  final Color secondaryColor;
  final Color placeholderColor;

  const VendorDirectoryImage({
    super.key,
    required this.imageUrl,
    required this.isDark,
    required this.secondaryColor,
    required this.placeholderColor,
  });

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url == null || url.isEmpty) {
      return ColoredBox(
        color: placeholderColor,
        child: Icon(
          Icons.store_rounded,
          color: secondaryColor.withOpacity(0.5),
          size: 28,
        ),
      );
    }
    if (url.startsWith('data:image')) {
      try {
        final base64Str = url.contains(',') ? url.split(',').last : url;
        final bytes = base64Decode(base64Str);
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          errorBuilder: (_, __, ___) => _fallback(),
        );
      } catch (_) {
        return _fallback();
      }
    }
    return Image.network(
      url,
      fit: BoxFit.cover,
      alignment: Alignment.center,
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }

  Widget _fallback() {
    return ColoredBox(
      color: placeholderColor,
      child: Icon(
        Icons.store_rounded,
        color: secondaryColor.withOpacity(0.5),
        size: 28,
      ),
    );
  }
}
