import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Heart toggle for plan / activity detail app bars.
class DetailFavoriteButton extends StatelessWidget {
  final bool isFavorite;
  final bool enabled;
  final VoidCallback? onPressed;
  final Color iconColor;
  final double iconSize;

  const DetailFavoriteButton({
    super.key,
    required this.isFavorite,
    required this.onPressed,
    this.enabled = true,
    this.iconColor = Colors.white,
    this.iconSize = 26,
  });

  @override
  Widget build(BuildContext context) {
    final active = enabled && onPressed != null;
    return IconButton(
      onPressed: active
          ? () {
              HapticFeedback.lightImpact();
              onPressed!();
            }
          : null,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
      tooltip: isFavorite ? 'Remove from favorites' : 'Add to favorites',
      icon: Icon(
        isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        color: isFavorite
            ? Colors.red
            : iconColor.withValues(alpha: active ? 1 : 0.45),
        size: iconSize,
      ),
    );
  }
}
