import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';

/// Green cover band with centered venue logo and white ripple squares.
/// Shared by feed cards and [PublicActivityDetailScreen].
class PublicActivityCardCover extends StatelessWidget {
  static const double defaultHeight = 192;

  /// Profile tab cards — shorter band with smaller logo and ripples.
  static const double profileHeight = 160;

  final double height;
  final String? logoUrl;
  final double logoSize;
  final double coreSquareSize;
  final double coreRadius;
  final double shadowBlur;

  const PublicActivityCardCover({
    super.key,
    this.height = defaultHeight,
    this.logoUrl,
    this.logoSize = 72,
    this.coreSquareSize = 90,
    this.coreRadius = 16,
    this.shadowBlur = 12,
  });

  /// Compact cover for profile public/joined activity lists.
  const PublicActivityCardCover.profile({
    super.key,
    this.logoUrl,
    this.height = profileHeight,
  })  : logoSize = 52,
        coreSquareSize = 64,
        coreRadius = 12,
        shadowBlur = 8;

  /// Concentric white squares — outer rings fade like a water ripple.
  static const List<({double scale, double opacity})> _ripples = [
    (scale: 1.28, opacity: 0.42),
    (scale: 1.56, opacity: 0.26),
    (scale: 1.84, opacity: 0.14),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ColoredBox(
        color: innGreen,
        child: Center(
          child: SizedBox(
            width: coreSquareSize * _ripples.last.scale,
            height: coreSquareSize * _ripples.last.scale,
            child: Stack(
              alignment: Alignment.center,
              children: [
                for (final ring in _ripples)
                  _RippleSquareRing(
                    size: coreSquareSize * ring.scale,
                    opacity: ring.opacity,
                    borderRadius: coreRadius * ring.scale,
                  ),
                Container(
                  width: coreSquareSize,
                  height: coreSquareSize,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(coreRadius),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: shadowBlur,
                        offset: Offset(0, shadowBlur * 0.33),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: PublicActivityVenueLogo(
                    imageUrl: logoUrl,
                    size: logoSize,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RippleSquareRing extends StatelessWidget {
  final double size;
  final double opacity;
  final double borderRadius;

  const _RippleSquareRing({
    required this.size,
    required this.opacity,
    required this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: opacity),
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: Colors.white.withValues(
            alpha: (opacity + 0.15).clamp(0.0, 1.0),
          ),
          width: 1.5,
        ),
      ),
    );
  }
}

/// Square venue logo used in the cover hero and inline card rows.
class PublicActivityVenueLogo extends StatelessWidget {
  final String? imageUrl;
  final double size;

  const PublicActivityVenueLogo({
    super.key,
    required this.imageUrl,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final innerBg = isDark ? innDarkSurface : Theme.of(context).cardColor;
    final radius = size * 0.14;
    final mem = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(
          28,
          512,
        );

    Widget placeholderIcon() => Icon(
          Icons.storefront_rounded,
          color: innGreen.withValues(alpha: 0.9),
          size: size * 0.42,
        );

    return SizedBox(
      width: size,
      height: size,
      child: Material(
        color: Colors.transparent,
        elevation: size >= 32 ? 4 : 0,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: imageUrl == null || imageUrl!.isEmpty
              ? ColoredBox(
                  color: innerBg,
                  child: Center(child: placeholderIcon()),
                )
              : CachedNetworkImage(
                  imageUrl: imageUrl!,
                  fit: BoxFit.cover,
                  width: size,
                  height: size,
                  memCacheWidth: mem,
                  memCacheHeight: mem,
                  placeholder: (_, __) => ColoredBox(
                    color: innerBg,
                    child: Center(
                      child: SizedBox(
                        width: size * 0.55,
                        height: size * 0.55,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: innGreen.withValues(alpha: 0.45),
                        ),
                      ),
                    ),
                  ),
                  errorWidget: (_, __, ___) => ColoredBox(
                    color: innerBg,
                    child: Center(child: placeholderIcon()),
                  ),
                ),
        ),
      ),
    );
  }
}
