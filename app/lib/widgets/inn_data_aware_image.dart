import 'dart:convert';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Decodes `data:image/...;base64,...` payloads for in-memory display.
Uint8List? decodeDataImageUriBytes(String source) {
  final s = source.trim();
  if (!s.startsWith('data:image')) return null;
  final comma = s.indexOf(',');
  if (comma < 0 || comma >= s.length - 1) return null;
  final header = s.substring(0, comma);
  final body = s.substring(comma + 1);
  if (!header.contains('base64')) return null;
  try {
    return base64Decode(body);
  } catch (_) {
    return null;
  }
}

/// Shows network images via [CachedNetworkImage], or in-memory images when the
/// source is a `data:image/...;base64,...` URI (e.g. stored before Firebase upload).
class InnDataAwareImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final Widget placeholder;
  final Widget errorWidget;

  const InnDataAwareImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    required this.placeholder,
    required this.errorWidget,
  });

  @override
  Widget build(BuildContext context) {
    final bytes = decodeDataImageUriBytes(imageUrl);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => errorWidget,
      );
    }
    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => errorWidget,
    );
  }
}
