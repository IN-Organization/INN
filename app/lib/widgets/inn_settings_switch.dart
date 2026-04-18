import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:app/app_colors.dart';

/// Modern pill toggle: white circular thumb, [innGreen] track when on, light gray when off.
/// Matches capsule / iOS-style sliders (rounded track, thumb inset from edges).
class InnSettingsSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  const InnSettingsSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

  static const double _trackW = 52;
  static const double _trackH = 32;
  static const double _thumbD = 26;
  static const double _edgePad = 3;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inactiveTrack =
        isDark ? const Color(0xFF3D4349) : const Color(0xFFE5E7EB);
    final enabled = onChanged != null;

    final thumbLeft = value
        ? _trackW - _edgePad - _thumbD
        : _edgePad;

    Widget pill = SizedBox(
      width: _trackW,
      height: _trackH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            width: _trackW,
            height: _trackH,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(_trackH / 2),
              color: value ? innGreen : inactiveTrack,
            ),
          ),
          AnimatedPositioned(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            left: thumbLeft,
            top: (_trackH - _thumbD) / 2,
            width: _thumbD,
            height: _thumbD,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 3,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    Widget track = Semantics(
      toggled: value,
      enabled: enabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled
            ? () {
                HapticFeedback.lightImpact();
                onChanged!(!value);
              }
            : null,
        // 48px min touch height; pill stays visually 32px tall and centered.
        child: SizedBox(
          width: _trackW,
          height: 48,
          child: Center(child: pill),
        ),
      ),
    );

    if (!enabled) {
      track = Opacity(
        opacity: 0.45,
        child: track,
      );
    }

    return track;
  }
}
