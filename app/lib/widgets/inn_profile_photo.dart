import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'package:app/widgets/inn_data_aware_image.dart';

/// Shown when [profilePhotoUrl] is missing, invalid, or fails to load.
const String kDefaultProfilePhotoAsset = 'assets/no profile.jpg';

/// User/partner profile image: network, `data:image/...`, or [kDefaultProfilePhotoAsset].
///
/// Provide either [radius] (circular, diameter `2 * radius`) or both [width] and [height].
class InnProfilePhoto extends StatelessWidget {
  final String? profilePhotoUrl;
  final BoxFit fit;
  final double? radius;
  final double? width;
  final double? height;

  const InnProfilePhoto({
    super.key,
    required this.profilePhotoUrl,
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
      inner = CachedNetworkImage(
        imageUrl: url,
        fit: fit,
        width: w,
        height: h,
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
