import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';

/// Bundled PNGs declared under `flutter.assets` in `pubspec.yaml`.
const String kInnSplitPaymentIntroAsset = 'assets/Split payment.png';
const String kInnRatingIntroAsset = 'assets/rating.png';

/// Intro image **width** (@1× / dp). Split height: [kInnFeatureAnnouncementImageHeight].
/// Rating (stars): [kInnFeatureAnnouncementRatingImageHeight].
const double kInnFeatureAnnouncementImageWidth = 320;

/// Split payment intro image height (logical dp).
const double kInnFeatureAnnouncementImageHeight = 260;

/// Rating intro image height (logical dp); stars asset is shorter.
const double kInnFeatureAnnouncementRatingImageHeight = 140;

/// How far the image is shifted **upward** above the popup’s top rounded edge (3D “peek”).
/// Tune 16–28. Capped vs image height so layout stays sane.
const double kInnFeatureImageTopOverflow = 22;

/// **`true`** = ignore session guards; repeat intros whenever triggered (Home load / Activities tab).
/// Production uses once-per-process session flags in [UserHomeScreen]. Set to **`false`** before shipping.
const bool kInnFeatureIntroDesignValidationMode = false;

Future<void> showSplitPaymentFeatureIntroPopup(BuildContext context) {
  return showInnFeatureAnnouncementDialog(
    context,
    imageAssetPath: kInnSplitPaymentIntroAsset,
    title: 'Split payment',
    description:
        'Split the bill with your group. The host invites payers from plan or '
        'booking details so everyone pays their share.',
  );
}

Future<void> showActivitiesRatingFeatureIntroPopup(BuildContext context) {
  return showInnFeatureAnnouncementDialog(
    context,
    imageAssetPath: kInnRatingIntroAsset,
    imageHeight: kInnFeatureAnnouncementRatingImageHeight,
    title: 'Rate vendors & activities',
    description:
        'After your visit, rate from My Bookings → Activities. Your '
        'feedback helps others choose great venues.',
  );
}

Future<void> showInnFeatureAnnouncementDialog(
  BuildContext context, {
  required String imageAssetPath,
  double? imageHeight,
  required String title,
  required String description,
}) async {
  if (!context.mounted) return;
  final double resolvedImageHeight =
      imageHeight ?? kInnFeatureAnnouncementImageHeight;
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierColor:
        Theme.of(context).brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.72)
            : Colors.black.withValues(alpha: 0.45),
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final cs = theme.colorScheme;
      final isDark = theme.brightness == Brightness.dark;
      final onSurface = cs.onSurface;
      final onSurfaceVariant = cs.onSurfaceVariant;
      final dialogSurface =
          isDark ? cs.surfaceContainerHigh : cs.surface;
      final double overflow = kInnFeatureImageTopOverflow
          .clamp(0.0, resolvedImageHeight > 48 ? resolvedImageHeight - 48 : 0.0)
          .toDouble();

      // Image band that overlaps the sheet below its top rounded edge (`H − overflow`).
      final double leadingOverlap = resolvedImageHeight - overflow;

      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.none,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Material(
          color: dialogSurface,
          elevation: 0,
          shadowColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.none,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxImgW =
                  constraints.maxWidth.isFinite ? constraints.maxWidth : 320;
              final double imgW =
                  kInnFeatureAnnouncementImageWidth > maxImgW
                      ? maxImgW.toDouble()
                      : kInnFeatureAnnouncementImageWidth;

              return SingleChildScrollView(
                child: SizedBox(
                  width: constraints.maxWidth.isFinite
                      ? constraints.maxWidth
                      : double.infinity,
                  child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.topCenter,
                  children: [
                    Padding(
                      padding: EdgeInsets.only(
                        top: leadingOverlap,
                        bottom: 0,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding:
                                const EdgeInsets.fromLTRB(20, 24, 20, 16),
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: onSurface,
                                height: 1.25,
                              ),
                            ),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.fromLTRB(30, 0, 30, 20),
                            child: Text(
                              description,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.7,
                                color: onSurfaceVariant,
                              ),
                            ),
                          ),
                          Padding(
                            padding:
                                const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                backgroundColor: innGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                minimumSize: const Size.fromHeight(46),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(29),
                                ),
                              ),
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Got it'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Transform.translate(
                      offset: Offset(0, -overflow),
                      child: Container(
                        width: imgW,
                        height: resolvedImageHeight,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.asset(
                            imageAssetPath,
                            width: imgW,
                            height: resolvedImageHeight,
                            fit: BoxFit.cover,
                            alignment: Alignment.center,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (_, __, ___) => Icon(
                              Icons.image_not_supported_outlined,
                              size: 40,
                              color: onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      right: 14,
                      child: IconButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        tooltip: 'Close',
                        style: IconButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.all(4),
                          minimumSize: const Size(28, 28),
                          foregroundColor:
                              onSurface.withValues(alpha: 0.65),
                        ),
                        icon: const Icon(Icons.close, size: 18),
                      ),
                    ),
                  ],
                ),
                ),
              );
            },
          ),
        ),
      );
    },
  );
}
