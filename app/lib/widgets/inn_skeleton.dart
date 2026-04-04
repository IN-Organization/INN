import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

/// Shimmer palette for light/dark themes.
class InnSkeletonPalette {
  InnSkeletonPalette._();
  static Color baseColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF2A2A2A) : const Color(0xFFDFE3E8);
  }

  static Color highlightColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF3A3A3A) : const Color(0xFFF0F2F5);
  }

  static Color boneColor(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return isDark ? const Color(0xFF2E2E2E) : const Color(0xFFE8ECF0);
  }
}

class InnShimmer extends StatelessWidget {
  final Widget child;

  const InnShimmer({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: InnSkeletonPalette.baseColor(context),
      highlightColor: InnSkeletonPalette.highlightColor(context),
      period: const Duration(milliseconds: 1100),
      child: child,
    );
  }
}

class InnSkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const InnSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(8)),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: InnSkeletonPalette.boneColor(context),
        borderRadius: borderRadius,
      ),
    );
  }
}

/// Home tab: horizontal banner strip (~200 logical px).
class InnHomeBannersSkeleton extends StatelessWidget {
  const InnHomeBannersSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final cardW = w * 0.85;
    return SizedBox(
      height: 200,
      child: InnShimmer(
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          itemCount: 2,
          itemBuilder: (_, i) => Padding(
            padding: EdgeInsets.only(right: i == 0 ? 12 : 0),
            child: InnSkeletonBox(
              width: cardW,
              height: 200,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }
}

/// Home tab: horizontal IN plan cards (~325px tall).
class InnCuratedPlansHorizontalSkeleton extends StatelessWidget {
  const InnCuratedPlansHorizontalSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final cardW = MediaQuery.sizeOf(context).width * 0.75;
    return SizedBox(
      height: 325,
      child: InnShimmer(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          scrollDirection: Axis.horizontal,
          itemCount: 2,
          itemBuilder: (_, i) => Padding(
            padding: EdgeInsets.only(right: i == 0 ? 16 : 0),
            child: SizedBox(
              width: cardW,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InnSkeletonBox(
                    width: cardW,
                    height: 200,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  const SizedBox(height: 12),
                  InnSkeletonBox(
                    width: cardW * 0.88,
                    height: 16,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 8),
                  InnSkeletonBox(
                    width: cardW * 0.55,
                    height: 14,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      InnSkeletonBox(
                        width: 56,
                        height: 24,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      const SizedBox(width: 8),
                      InnSkeletonBox(
                        width: 72,
                        height: 24,
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// My Plans: vertical list of hosted-style tiles.
class InnMyPlansListSkeleton extends StatelessWidget {
  const InnMyPlansListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return InnShimmer(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24),
        children: [
          for (var k = 0; k < 4; k++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InnSkeletonBox(
                      width: double.infinity,
                      height: 140,
                      borderRadius: BorderRadius.zero,
                    ),
                    Container(
                      color: InnSkeletonPalette.boneColor(context),
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          InnSkeletonBox(
                            width: double.infinity,
                            height: 18,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          const SizedBox(height: 8),
                          InnSkeletonBox(
                            width: 200,
                            height: 14,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Community: friend / discover / request rows (matches [_UserTile] layout).
class InnUserListSkeleton extends StatelessWidget {
  final int itemCount;

  const InnUserListSkeleton({super.key, this.itemCount = 8});

  @override
  Widget build(BuildContext context) {
    return InnShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        itemCount: itemCount,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: InnSkeletonPalette.boneColor(context),
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              InnSkeletonBox(
                width: 44,
                height: 44,
                borderRadius: BorderRadius.circular(22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InnSkeletonBox(
                      width: 140,
                      height: 15,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 6),
                    InnSkeletonBox(
                      width: 96,
                      height: 12,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ],
                ),
              ),
              InnSkeletonBox(
                width: 64,
                height: 32,
                borderRadius: BorderRadius.circular(20),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Plan detail activity tab: vendor cards.
class InnVendorListSkeleton extends StatelessWidget {
  final int count;

  const InnVendorListSkeleton({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return InnShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: InnSkeletonPalette.boneColor(context),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InnSkeletonBox(
                width: 72,
                height: 72,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InnSkeletonBox(
                      width: double.infinity,
                      height: 16,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 8),
                    InnSkeletonBox(
                      width: 180,
                      height: 13,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 6),
                    InnSkeletonBox(
                      width: 120,
                      height: 12,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Vendor home: booking slot grid placeholder.
class InnTimeSlotGridSkeleton extends StatelessWidget {
  const InnTimeSlotGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 140,
      child: InnShimmer(
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 4,
            childAspectRatio: 1.5,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: 8,
          itemBuilder: (_, __) => Container(
            decoration: BoxDecoration(
              color: InnSkeletonPalette.boneColor(context),
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hosted / public plan detail first paint.
class InnPlanDetailBodySkeleton extends StatelessWidget {
  final EdgeInsetsGeometry contentPadding;
  /// Gap below [contentPadding.top] before the QR placeholder (default matches legacy layout).
  final double leadingScrollGap;

  const InnPlanDetailBodySkeleton({
    super.key,
    this.contentPadding = const EdgeInsets.symmetric(horizontal: 24),
    this.leadingScrollGap = 10,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: contentPadding,
      child: InnShimmer(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (leadingScrollGap > 0) SizedBox(height: leadingScrollGap),
            Center(
              child: InnSkeletonBox(
                width: MediaQuery.sizeOf(context).width - 48,
                height: 200,
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            const SizedBox(height: 24),
            InnSkeletonBox(
              width: 220,
              height: 22,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 12),
            InnSkeletonBox(
              width: double.infinity,
              height: 14,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 8),
            InnSkeletonBox(
              width: MediaQuery.sizeOf(context).width * 0.7,
              height: 14,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 28),
            InnSkeletonBox(
              width: 160,
              height: 18,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 14),
            ...List.generate(
              3,
              (_) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: InnSkeletonBox(
                  width: double.infinity,
                  height: 72,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Suggested plan “building” screen.
class InnSuggestedPlanSkeleton extends StatelessWidget {
  const InnSuggestedPlanSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final secondaryColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Text(
                'Your plan',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Hang tight — we\'re lining things up',
                style: TextStyle(fontSize: 14, color: secondaryColor),
              ),
              const SizedBox(height: 28),
              Expanded(
                child: InnShimmer(
                  child: ListView(
                    children: [
                      InnSkeletonBox(
                        width: 200,
                        height: 24,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      const SizedBox(height: 20),
                      for (var i = 0; i < 4; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              InnSkeletonBox(
                                width: 88,
                                height: 88,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    InnSkeletonBox(
                                      width: double.infinity,
                                      height: 16,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    const SizedBox(height: 8),
                                    InnSkeletonBox(
                                      width: 120,
                                      height: 13,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    const SizedBox(height: 8),
                                    InnSkeletonBox(
                                      width: double.infinity,
                                      height: 12,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Auth stream waiting: neutral shell under [MaterialApp] theme.
class InnAuthBootstrapSkeleton extends StatelessWidget {
  const InnAuthBootstrapSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: InnShimmer(
        child: Column(
          children: [
            const SizedBox(height: 32),
            InnSkeletonBox(
              width: 120,
              height: 36,
              borderRadius: BorderRadius.circular(10),
            ),
            const Spacer(),
            InnSkeletonBox(
              width: double.infinity,
              height: 52,
              borderRadius: BorderRadius.circular(14),
            ),
            const SizedBox(height: 16),
            InnSkeletonBox(
              width: double.infinity,
              height: 52,
              borderRadius: BorderRadius.circular(14),
            ),
            const SizedBox(height: 24),
            InnSkeletonBox(
              width: 160,
              height: 14,
              borderRadius: BorderRadius.circular(6),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}

/// Onboarding gate on brand green background.
class InnSplashBrandSkeleton extends StatelessWidget {
  const InnSplashBrandSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.white.withValues(alpha: 0.2),
      highlightColor: Colors.white.withValues(alpha: 0.55),
      period: const Duration(milliseconds: 1200),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(22),
              ),
            ),
            const SizedBox(height: 28),
            Container(
              width: 140,
              height: 18,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.25),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Create-plan questionnaire loading.
class InnQuestionnaireLoadSkeleton extends StatelessWidget {
  const InnQuestionnaireLoadSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: InnShimmer(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InnSkeletonBox(
                  width: 100,
                  height: 10,
                  borderRadius: BorderRadius.circular(5),
                ),
                const SizedBox(height: 20),
                InnSkeletonBox(
                  width: double.infinity,
                  height: 22,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 28),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: List.generate(
                    6,
                    (i) => InnSkeletonBox(
                      width: i.isEven ? 108 : 92,
                      height: 40,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                const Spacer(),
                InnSkeletonBox(
                  width: double.infinity,
                  height: 54,
                  borderRadius: BorderRadius.circular(29),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// My reservations list.
class InnMyReservationsListSkeleton extends StatelessWidget {
  const InnMyReservationsListSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return InnShimmer(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        itemCount: 5,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: InnSkeletonPalette.boneColor(context),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              InnSkeletonBox(
                width: 56,
                height: 56,
                borderRadius: BorderRadius.circular(12),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    InnSkeletonBox(
                      width: double.infinity,
                      height: 16,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    const SizedBox(height: 8),
                    InnSkeletonBox(
                      width: 140,
                      height: 13,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
