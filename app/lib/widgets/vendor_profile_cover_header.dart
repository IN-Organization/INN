import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:app/app_colors.dart';
import 'package:app/widgets/inn_data_aware_image.dart';
import 'package:app/vendor/vendor_language_controller.dart'
    show vendorSansFont, vendorText;

/// Header logo size; only the top quarter sits on the gradient; the rest overlaps the sheet.
const double kVendorProfileCoverLogoSize = 100;

const double _kVendorCoverLogoHalf = kVendorProfileCoverLogoSize / 2;

const double _kVendorCoverLogoQuarter = kVendorProfileCoverLogoSize / 4;

/// Pull sheet up by the portion of the logo below the gradient (bottom ¾).
const double kVendorProfileCoverLogoSheetOverlap =
    kVendorProfileCoverLogoSize - _kVendorCoverLogoQuarter;

/// White sheet top padding: ~40 logical px from stat cards to first sheet section.
const double kVendorProfileSheetTopPaddingUnderLogo =
    kVendorProfileCoverLogoSheetOverlap + 20;

const String kVendorProfileLocationPinAsset = 'assets/location.svg';

/// Borders on vendor profile chrome in dark mode.
const Color kVendorProfileDetailDarkBorder = Color(0xFF343434);

/// Section title typography (booking vendor sheet + vendor app profile).
class VendorProfileSheetSectionTitle extends StatelessWidget {
  final String text;
  final Color color;

  const VendorProfileSheetSectionTitle({
    super.key,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: color,
        fontFamily: vendorSansFont(),
      ),
    );
  }
}

/// Brand gradient cover: primary at top → [ColorScheme.surface] (sheet line).
class VendorProfileCoverHeader extends StatelessWidget {
  static const double _gradientBodyHeight = 79;

  static const double _belowSafe = 56.0;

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
  final double averageRating;
  final int ratingCount;
  final VoidCallback? onRatingTap;
  final double belowSafe;
  final Color? gradientEndColor;
  final bool showGradient;
  final bool showStatCards;

  const VendorProfileCoverHeader({
    super.key,
    required this.topInset,
    required this.isDark,
    required this.textColor,
    required this.sub,
    required this.displayName,
    required this.locationLine,
    required this.logoUrl,
    required this.capacity,
    required this.categories,
    required this.averageRating,
    required this.ratingCount,
    this.onRatingTap,
    this.belowSafe = _belowSafe,
    this.gradientEndColor,
    this.showGradient = true,
    this.showStatCards = true,
  });

  @override
  Widget build(BuildContext context) {
    final sans = vendorSansFont();
    final logoAnchorBottom = topInset + belowSafe + _gradientBodyHeight;
    final logoTop = logoAnchorBottom - _kVendorCoverLogoHalf;
    final gradientPaintBottom = logoTop + _kVendorCoverLogoQuarter;
    final stackHeight = logoAnchorBottom +
        _kVendorCoverLogoHalf +
        (showStatCards ? _cardsBlockHeight : 16);
    final fadeEnd =
        gradientEndColor ?? Theme.of(context).colorScheme.surface;

    final cap = capacity;
    final capacityValue = (cap != null && cap > 0)
        ? vendorText(context, 'Up to $cap guests', 'حتى $cap ضيفاً')
        : '—';
    final categoryValue =
        categories.isNotEmpty ? categories.join(', ') : '—';

    return SizedBox(
      height: stackHeight,
      width: double.infinity,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (showGradient)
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
                      isDark ? innGreen.withOpacity(0.92) : innGreen,
                      fadeEnd,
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
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                              height: 1.2,
                              fontFamily: sans,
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
                                  kVendorProfileLocationPinAsset,
                                  width: 16,
                                  height: 16,
                                  colorFilter:
                                      ColorFilter.mode(sub, BlendMode.srcIn),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    locationLine,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: sub,
                                      height: 1.25,
                                      fontFamily: sans,
                                    ),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          _VendorRatingLine(
                            averageRating: averageRating,
                            ratingCount: ratingCount,
                            sub: sub,
                            sans: sans,
                            onTap: onRatingTap,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (showStatCards) ...[
                  const SizedBox(height: 24),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _VendorHeaderStatCard(
                          label: vendorText(context, 'Capacity', 'السعة'),
                          value: capacityValue,
                          textColor: textColor,
                          sub: sub,
                          fontFamily: sans,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _VendorHeaderStatCard(
                          label: vendorText(context, 'Category', 'التصنيف'),
                          value: categoryValue,
                          textColor: textColor,
                          sub: sub,
                          fontFamily: sans,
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
    );
  }
}

class _VendorHeaderStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color textColor;
  final Color sub;
  final String fontFamily;

  const _VendorHeaderStatCard({
    required this.label,
    required this.value,
    required this.textColor,
    required this.sub,
    required this.fontFamily,
  });

  @override
  Widget build(BuildContext context) {
    final fill = Theme.of(context).cardColor;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(16),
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
              fontFamily: fontFamily,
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
              fontFamily: fontFamily,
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
        ? kVendorProfileDetailDarkBorder
        : Colors.white.withOpacity(0.85);
    return Container(
      width: kVendorProfileCoverLogoSize,
      height: kVendorProfileCoverLogoSize,
      decoration: BoxDecoration(
        borderRadius:
            BorderRadius.circular(kVendorProfileCoverLogoSize * 16 / 76),
        border: Border.all(color: border, width: 1.5),
        color: surface,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(kVendorProfileCoverLogoSize * 0.19),
        child: url != null && url!.isNotEmpty
            ? InnDataAwareImage(
                imageUrl: url!,
                fit: BoxFit.cover,
                placeholder: ColoredBox(color: surface),
                errorWidget: _VendorLogoPlaceholder(
                    displayName: displayName, isDark: isDark),
              )
            : _VendorLogoPlaceholder(displayName: displayName, isDark: isDark),
      ),
    );
  }
}

class _VendorRatingLine extends StatelessWidget {
  final double averageRating;
  final int ratingCount;
  final Color sub;
  final String sans;
  final VoidCallback? onTap;

  const _VendorRatingLine({
    required this.averageRating,
    required this.ratingCount,
    required this.sub,
    required this.sans,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasRatings = ratingCount > 0;
    final tappable = hasRatings && onTap != null;
    final label = hasRatings
        ? '${averageRating.toStringAsFixed(1)} (${ratingCount.toString()})'
        : vendorText(context, 'No ratings yet', 'لا توجد تقييمات بعد');

    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.star_rounded,
          size: 16,
          color: Colors.amber.shade700,
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: sub,
            fontFamily: sans,
            decoration: tappable ? TextDecoration.underline : null,
            decorationColor: sub,
          ),
        ),
      ],
    );

    if (!tappable) return row;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: row,
        ),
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
            fontSize: kVendorProfileCoverLogoSize * 28 / 76,
            fontWeight: FontWeight.w800,
            color: isDark ? Colors.white70 : innGreen.withOpacity(0.75),
            fontFamily: vendorSansFont(),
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
