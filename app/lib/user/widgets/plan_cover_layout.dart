/// Shared plan cover / thumbnail proportions for feed cards and detail hero.
///
/// Design baseline: 390×300 logical px (13:10). Images use [BoxFit.cover] so
/// the same asset crops consistently across list cards and the plan detail screen.
abstract final class PlanCoverLayout {
  /// Hero height on the plan detail screen (logical px).
  static const double detailCoverHeight = 300;

  /// Width ÷ height (e.g. 390 / 300).
  static const double aspectRatio = 390 / 300;

  /// Dark gradient height at the bottom of the detail hero.
  static const double detailGradientHeight = 220;

  /// Max cover height on feed cards (same 390:300 crop, shorter than detail hero).
  static const double feedCoverMaxHeight = 200;

  /// Cover image height for a given layout width.
  static double imageHeightForWidth(double width) => width / aspectRatio;

  /// Visible cover height on list/carousel cards (capped, same aspect crop).
  static double feedCoverDisplayHeight(double width) {
    final natural = imageHeightForWidth(width);
    return natural > feedCoverMaxHeight ? feedCoverMaxHeight : natural;
  }

  /// Decode size hints for network thumbnails ([devicePixelRatio] from [MediaQuery]).
  static ({int width, int height}) memCacheSize(
    double logicalWidth,
    double devicePixelRatio,
  ) {
    final memW = (logicalWidth * devicePixelRatio).round().clamp(200, 1600);
    final memH = (memW / aspectRatio).round().clamp(120, 1200);
    return (width: memW, height: memH);
  }
}
