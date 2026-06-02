import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app/models/user_model.dart';

/// Instagram wordmark gradient (purple → pink → orange).
const LinearGradient _instagramBrandGradient = LinearGradient(
  colors: [
    Color(0xFF833AB4),
    Color(0xFFC13584),
    Color(0xFFE1306C),
    Color(0xFFF77737),
  ],
  begin: Alignment.centerLeft,
  end: Alignment.centerRight,
);

/// Tappable Instagram handle on user profile headers.
class ProfileInstagramLink extends StatelessWidget {
  final AppUser user;

  /// When set, uses a solid color instead of the Instagram brand gradient.
  final Color? color;

  const ProfileInstagramLink({
    super.key,
    required this.user,
    this.color,
  });

  Future<void> _open(BuildContext context) async {
    final url = user.instagramUrl?.trim();
    if (url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    HapticFeedback.lightImpact();
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open Instagram'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = user.instagramDisplayLabel;
    if (label == null) return const SizedBox.shrink();

    return GestureDetector(
        onTap: () => _open(context),
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Image.asset(
              'assets/Instagram-Logo.png',
              width: 16,
              height: 16,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 8),
            _instagramHandleLabel(label, color),
          ],
        ),
    );
  }

  Widget _instagramHandleLabel(String label, Color? overrideColor) {
    const style = TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
    );
    if (overrideColor != null) {
      return Text(
        label,
        style: style.copyWith(color: overrideColor),
      );
    }
    return ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (bounds) => _instagramBrandGradient.createShader(
        Rect.fromLTWH(0, 0, bounds.width, bounds.height),
      ),
      child: Text(
        label,
        style: style.copyWith(color: Colors.white),
      ),
    );
  }
}
