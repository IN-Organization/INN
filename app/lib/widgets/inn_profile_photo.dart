import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:app/widgets/inn_data_aware_image.dart';

/// Shown when [profilePhotoUrl] is missing, invalid, or fails to load.
const String kDefaultProfilePhotoAsset = 'assets/no profile.jpg';

/// User/partner profile image: network, `data:image/...`, or [kDefaultProfilePhotoAsset].
///
/// Provide either [radius] (circular, diameter `2 * radius`) or both [width] and [height].
///
/// Callers showing lists of avatars should pass a unique [Key] (e.g. [ValueKey]) **and**
/// optional [cacheNamespace] (listing + user identity) so decoded pixels never bleed across slots.
class InnProfilePhoto extends StatelessWidget {
  final String? profilePhotoUrl;
  /// Optional logical identity for [CachedNetworkImage.cacheKey], e.g. `listingId:userId:slot`.
  final String? cacheNamespace;
  final BoxFit fit;
  final double? radius;
  final double? width;
  final double? height;

  const InnProfilePhoto({
    super.key,
    required this.profilePhotoUrl,
    this.cacheNamespace,
    this.fit = BoxFit.cover,
    this.radius,
    this.width,
    this.height,
  }) : assert(
          (radius != null) != (width != null && height != null),
          'Provide either radius or both width and height.',
        );

  Widget _placeholder(double? w, double? h) => Image.asset(
        kDefaultProfilePhotoAsset,
        fit: fit,
        width: w,
        height: h,
      );

  @override
  Widget build(BuildContext context) {
    final url = profilePhotoUrl?.trim() ?? '';
    final double? w = radius != null ? radius! * 2 : width;
    final double? h = radius != null ? radius! * 2 : height;

    Widget inner;
    if (url.isEmpty) {
      inner = _placeholder(w, h);
    } else if (url.startsWith('data:image')) {
      final bytes = decodeDataImageUriBytes(url);
      if (bytes != null) {
        inner = Image.memory(
          bytes,
          fit: fit,
          width: w,
          height: h,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _placeholder(w, h),
        );
      } else {
        inner = _placeholder(w, h);
      }
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final memW = w != null ? (w * dpr).round().clamp(48, 1024) : null;
      final memH = h != null ? (h * dpr).round().clamp(48, 1024) : null;
      final ns = cacheNamespace?.trim();
      inner = CachedNetworkImage(
        imageUrl: url,
        cacheKey: (ns != null && ns.isNotEmpty) ? '$ns|$url' : url,
        memCacheWidth: memW,
        memCacheHeight: memH,
        fit: fit,
        width: w,
        height: h,
        // Avoid showing a previous row’s bitmap when [profilePhotoUrl] changes (lists / recycling).
        useOldImageOnUrlChange: false,
        fadeInDuration: Duration.zero,
        fadeOutDuration: Duration.zero,
        placeholder: (_, __) => _placeholder(w, h),
        errorWidget: (_, __, ___) => _placeholder(w, h),
      );
    } else {
      inner = _placeholder(w, h);
    }

    final framed = SizedBox(width: w, height: h, child: inner);
    if (radius != null) {
      return ClipOval(child: framed);
    }
    return framed;
  }
}
