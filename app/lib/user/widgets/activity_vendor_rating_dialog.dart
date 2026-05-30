import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:app/app_colors.dart';

/// Light, card-style rating sheet: vendor logo → activity title → yellow stars
/// → optional comment → primary Submit.
///
/// Returns the submitted star count, or `null` if the user dismissed without submitting.
Future<int?> showActivityVendorRatingDialog({
  required BuildContext context,
  required String activityName,
  String? vendorProfilePhotoUrl,
  required String vendorName,
  required Future<void> Function(int stars, String? comment) onSubmit,
}) {
  final rootContext = context;
  int stars = 0;
  String comment = '';
  bool sending = false;

  const int kCommentMaxLength = 1000;

  const fillYellow = Color(0xFFFFC107);
  const outlineYellow = Color(0xFFFFE082);
  const double kCardMaxWidth = 300;
  const double kLogoSize = 64;
  const double kStarIconSize = 32;

  return showDialog<int?>(
    context: context,
    barrierDismissible: !sending,
    // Default `useSafeArea: true` adds OS bottom inset inside the dialog and stacks
    // with our own spacing — disable so the card controls bottom inset exactly.
    useSafeArea: false,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          final theme = Theme.of(ctx);
          final cs = theme.colorScheme;
          final isDark = theme.brightness == Brightness.dark;
          final dialogSurface =
              isDark ? cs.surfaceContainerHigh : cs.surface;
          final onSurface = cs.onSurface;
          final onSurfaceVariant = cs.onSurfaceVariant;

          final title =
              activityName.trim().isEmpty ? 'Activity' : activityName.trim();
          final vendorPhoto = vendorProfilePhotoUrl?.trim() ?? '';
          final vendor =
              vendorName.trim().isEmpty ? 'this vendor' : vendorName.trim();

          final screenW = MediaQuery.sizeOf(ctx).width;
          final cardWidth = math.min(kCardMaxWidth, screenW - 40);

          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: cardWidth),
                  child: Material(
                    color: dialogSurface,
                    elevation: 0,
                    surfaceTintColor: Colors.transparent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22)),
                    clipBehavior: Clip.antiAlias,
                    child: Container(
                      decoration: BoxDecoration(
                        color: dialogSurface,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: isDark
                            ? null
                            : [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.12),
                                  blurRadius: 28,
                                  offset: const Offset(0, 12),
                                ),
                              ],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: math.min(
                                  MediaQuery.sizeOf(ctx).height * 0.52,
                                  420,
                                ),
                              ),
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  SingleChildScrollView(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: Container(
                                            width: kLogoSize,
                                            height: kLogoSize,
                                            color: cs.surfaceContainerHighest,
                                            child: vendorPhoto.isEmpty
                                                ? Icon(
                                                    Icons.storefront_rounded,
                                                    size: 32,
                                                    color: onSurfaceVariant,
                                                  )
                                                : CachedNetworkImage(
                                                    imageUrl: vendorPhoto,
                                                    width: kLogoSize,
                                                    height: kLogoSize,
                                                    fit: BoxFit.cover,
                                                    errorWidget: (_, __, ___) =>
                                                        Icon(
                                                      Icons.storefront_rounded,
                                                      size: 32,
                                                      color: onSurfaceVariant,
                                                    ),
                                                  ),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Text(
                                          title,
                                          textAlign: TextAlign.left,
                                          style: TextStyle(
                                            fontSize: 20,
                                            fontWeight: FontWeight.w700,
                                            color: onSurface,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Rate your experience with $vendor',
                                          textAlign: TextAlign.left,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w400,
                                            color: onSurfaceVariant,
                                            height: 1.35,
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        Divider(
                                            height: 1,
                                            color: innMutedDividerColor(ctx)),
                                        const SizedBox(height: 16),
                                        Center(
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: List.generate(5, (i) {
                                              final selected = stars >= i + 1;
                                              return Material(
                                                color: Colors.transparent,
                                                child: InkWell(
                                                  onTap: sending
                                                      ? null
                                                      : () =>
                                                          setDialogState(() {
                                                            stars = i + 1;
                                                          }),
                                                  customBorder:
                                                      const CircleBorder(),
                                                  child: Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 3,
                                                    ),
                                                    child: Icon(
                                                      selected
                                                          ? Icons.star_rounded
                                                          : Icons
                                                              .star_outline_rounded,
                                                      size: kStarIconSize,
                                                      color: selected
                                                          ? fillYellow
                                                          : outlineYellow,
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }),
                                          ),
                                        ),
                                        const SizedBox(height: 16),
                                        TextField(
                                          maxLines: 3,
                                          maxLength: kCommentMaxLength,
                                          onChanged: (value) => comment = value,
                                          enabled: !sending,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: onSurface,
                                          ),
                                          buildCounter: (
                                            BuildContext context, {
                                            required int currentLength,
                                            required bool isFocused,
                                            required int? maxLength,
                                          }) =>
                                              null,
                                          decoration: InputDecoration(
                                            hintText: 'Add a comment (optional)',
                                            hintStyle: TextStyle(
                                              color: onSurfaceVariant
                                                  .withValues(alpha: 0.7),
                                            ),
                                            filled: true,
                                            fillColor: cs.surfaceContainerLow
                                                .withValues(alpha: 0.35),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 12,
                                            ),
                                            border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              borderSide: BorderSide(
                                                color: cs.outline
                                                    .withValues(alpha: 0.2),
                                              ),
                                            ),
                                            enabledBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              borderSide: BorderSide(
                                                color: cs.outline
                                                    .withValues(alpha: 0.2),
                                              ),
                                            ),
                                            focusedBorder: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              borderSide: BorderSide(
                                                color: innGreen
                                                    .withValues(alpha: 0.55),
                                                width: 1.2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: IconButton(
                                      visualDensity: VisualDensity.compact,
                                      onPressed: sending
                                          ? null
                                          : () => Navigator.of(ctx).pop(),
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 48,
                              child: FilledButton(
                                onPressed: sending
                                    ? null
                                    : () async {
                                        if (stars <= 0) {
                                          ScaffoldMessenger.of(rootContext)
                                              .showSnackBar(
                                            const SnackBar(
                                              content: Text(
                                                'Please select a star rating first.',
                                              ),
                                              behavior:
                                                  SnackBarBehavior.floating,
                                            ),
                                          );
                                          return;
                                        }
                                        setDialogState(() => sending = true);
                                        try {
                                          final trimmedComment = comment.trim();
                                          await onSubmit(
                                            stars,
                                            trimmedComment.isEmpty
                                                ? null
                                                : trimmedComment,
                                          );
                                          if (rootContext.mounted) {
                                            ScaffoldMessenger.of(rootContext)
                                                .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Thanks! Your rating was submitted.',
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                          if (ctx.mounted) {
                                            Navigator.of(ctx).pop(stars);
                                          }
                                        } catch (e) {
                                          if (rootContext.mounted) {
                                            ScaffoldMessenger.of(rootContext)
                                                .showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Could not submit rating: $e',
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                          }
                                          if (ctx.mounted) {
                                            setDialogState(
                                                () => sending = false);
                                          }
                                        }
                                      },
                                style: FilledButton.styleFrom(
                                  backgroundColor: innGreen,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      cs.surfaceContainerHighest,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  minimumSize: const Size(double.infinity, 48),
                                  maximumSize: const Size(double.infinity, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(25),
                                  ),
                                  elevation: 0,
                                ),
                                child: sending
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Text(
                                        'Submit',
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
