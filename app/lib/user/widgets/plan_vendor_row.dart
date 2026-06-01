import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:app/app_colors.dart';
import 'package:app/app_fonts.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/inn_api_service.dart';
import 'package:app/user/pages/booking_vendor_detail_screen.dart';
import 'package:app/user/widgets/ticket_pass_styles.dart';

/// Grayscale matrix (luminance) for completed vendor row image.
const List<double> kPlanVendorCompletedGreyscaleMatrix =
    TicketPassStyle.finishedThumbnailGreyscaleMatrix;

/// Same layout as the hosted plan ticket vendor block: 52×52 logo, name, place line,
/// optional schedule line, and directions pill ([HostedPlanDetailScreen] legacy `_ChosenVendorRow`).
class PlanVendorRow extends StatelessWidget {
  final String vendorId;
  final bool vendorCheckInComplete;
  final bool isDark;
  final Color textColor;
  final Color sub;
  /// When set (non-empty, not "—"), shown under location next to the logo.
  final String? activityScheduleLine;
  /// When false, schedule line is text-only (no clock icon).
  final bool showScheduleIcon;
  /// When false, hides average rating on the pass (e.g. QR ticket screens).
  final bool showVendorRating;
  /// When set, logo + name open [BookingVendorDetailScreen].
  final AppUser? profileViewer;

  /// Listing/API row fields used when [getVendorByIdMemo] fails or is slow.
  final Map<String, dynamic>? vendorFallback;

  const PlanVendorRow({
    super.key,
    required this.vendorId,
    this.vendorCheckInComplete = false,
    required this.isDark,
    required this.textColor,
    required this.sub,
    this.activityScheduleLine,
    this.showScheduleIcon = true,
    this.showVendorRating = true,
    this.profileViewer,
    this.vendorFallback,
  });

  static void openVendorProfile(
    BuildContext context, {
    required AppUser currentUser,
    required String vendorId,
  }) {
    final id = vendorId.trim();
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This vendor has no profile id yet.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (_) => BookingVendorDetailScreen(
          currentUser: currentUser,
          vendorId: id,
          bookingContext: null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = vendorId.trim();
    if (id.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
        child: Row(
          children: [
            Icon(Icons.error_outline_rounded, size: 14, color: Colors.orange.shade400),
            const SizedBox(width: 6),
            Text('Vendor info unavailable', style: TextStyle(fontSize: 12, color: sub)),
          ],
        ),
      );
    }

    return FutureBuilder<Map<String, dynamic>?>(
      future: InnApiService().getVendorByIdMemo(id),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: innGreen),
                ),
                const SizedBox(width: 8),
                Text('Loading vendor...', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }

        Map<String, dynamic>? vendorMap;
        if (snap.hasData && snap.data is Map) {
          vendorMap = Map<String, dynamic>.from(snap.data as Map);
        } else if (vendorFallback != null && vendorFallback!.isNotEmpty) {
          vendorMap = Map<String, dynamic>.from(vendorFallback!);
        }

        if (vendorMap == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Row(
              children: [
                Icon(Icons.error_outline_rounded, size: 14, color: Colors.orange.shade400),
                const SizedBox(width: 6),
                Text('Vendor info unavailable', style: TextStyle(fontSize: 12, color: sub)),
              ],
            ),
          );
        }
        final vendor = vendorMap;
        final name =
            (vendor['businessName'] ?? vendor['business_name'] ?? vendor['name'] ?? 'Vendor')
                .toString();
        final imageUrl = (vendor['profilePhotoUrl'] ??
                vendor['profile_photo_url'] ??
                vendor['coverPhotoUrl'] ??
                vendor['cover_photo_url'] ??
                '')
            .toString();
        final location = (vendor['location'] ?? '').toString();
        final locationLink =
            (vendor['locationLink'] ?? vendor['location_link'] ?? '').toString().trim();
        final schedule = activityScheduleLine?.trim() ?? '';
        final showSchedule = schedule.isNotEmpty && schedule != '—';
        final avgRatingRaw = vendor['averageRating'] ?? vendor['average_rating'];
        final ratingCountRaw = vendor['ratingCount'] ?? vendor['rating_count'];
        final avgRating = avgRatingRaw is num
            ? avgRatingRaw.toDouble()
            : double.tryParse(avgRatingRaw?.toString() ?? '');
        final ratingCount = ratingCountRaw is num
            ? ratingCountRaw.toInt()
            : int.tryParse(ratingCountRaw?.toString() ?? '');
        final showRating = showVendorRating &&
            avgRating != null &&
            (ratingCount ?? 0) > 0;
        final canOpenProfile = profileViewer != null;

        Widget logoAndDetails = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 52,
                height: 52,
                child: _planVendorImage(
                  imageUrl,
                  isDark,
                  desaturated: vendorCheckInComplete,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontFamily: AppFonts.latinSans(),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: vendorCheckInComplete ? sub : textColor,
                      decoration:
                          vendorCheckInComplete ? TextDecoration.lineThrough : null,
                      decorationColor: sub,
                      decorationThickness: 1.5,
                    ),
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.place_rounded,
                            size: 12,
                            color: vendorCheckInComplete ? sub.withValues(alpha: 0.65) : sub,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            location,
                            style: TextStyle(
                              fontSize: 12,
                              color: vendorCheckInComplete ? sub.withValues(alpha: 0.65) : sub,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (showSchedule) ...[
                    const SizedBox(height: 4),
                    if (showScheduleIcon)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(
                              Icons.schedule_rounded,
                              size: 12,
                              color: vendorCheckInComplete
                                  ? sub.withValues(alpha: 0.65)
                                  : sub,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              schedule,
                              style: TextStyle(
                                fontSize: 12,
                                color: vendorCheckInComplete
                                    ? sub.withValues(alpha: 0.65)
                                    : sub,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        schedule,
                        style: TextStyle(
                          fontSize: 12,
                          color: vendorCheckInComplete
                              ? sub.withValues(alpha: 0.65)
                              : sub,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                  if (showRating) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: vendorCheckInComplete
                              ? sub.withValues(alpha: 0.65)
                              : Colors.amber.shade700,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${avgRating.toStringAsFixed(1)} (${(ratingCount ?? 0).toString()})',
                          style: TextStyle(
                            fontSize: 12,
                            color: vendorCheckInComplete
                                ? sub.withValues(alpha: 0.65)
                                : sub,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        );

        if (canOpenProfile) {
          final viewer = profileViewer!;
          logoAndDetails = Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => PlanVendorRow.openVendorProfile(
                context,
                currentUser: viewer,
                vendorId: id,
              ),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: logoAndDetails,
              ),
            ),
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: logoAndDetails),
            const SizedBox(width: 16),
            Opacity(
              opacity: vendorCheckInComplete ? 0.45 : 1,
              child: Semantics(
                label: 'Get directions to venue',
                hint: 'Opens maps. This is not the check-in QR.',
                button: true,
                child: GestureDetector(
                onTap: () async {
                  await PlanVendorRow.openDirections(
                    locationLabel: location,
                    locationLink: locationLink,
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withValues(alpha: 0.1) : Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(
                    Icons.directions_rounded,
                    color: isDark ? Colors.white : Colors.black87,
                    size: 22,
                  ),
                ),
              ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Prefer admin/vendor-configured [locationLink] (Maps URL); else search by area label.
  static Future<void> openDirections({
    required String locationLabel,
    required String locationLink,
  }) async {
    if (locationLink.isNotEmpty) {
      var uri = Uri.tryParse(locationLink);
      if (uri != null && !uri.hasScheme && locationLink.contains('.')) {
        uri = Uri.parse(
          locationLink.startsWith('//')
              ? 'https:$locationLink'
              : 'https://$locationLink',
        );
      }
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return;
      }
    }
    if (locationLabel.isNotEmpty) {
      final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(locationLabel)}',
      );
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    }
  }

  static Widget _planVendorImage(
    String url,
    bool isDark, {
    bool desaturated = false,
  }) {
    final placeholder = Container(
      color: isDark ? const Color(0xFF2B2B2B) : Colors.grey.shade200,
      child: Icon(Icons.store_outlined, size: 16, color: Colors.grey.shade400),
    );
    Widget child;
    if (url.isEmpty) {
      child = placeholder;
    } else if (url.startsWith('data:image')) {
      try {
        final b64 = url.contains(',') ? url.split(',').last : url;
        child = Image.memory(
          base64Decode(b64),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => placeholder,
        );
      } catch (_) {
        child = placeholder;
      }
    } else {
      child = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      );
    }
    if (desaturated) {
      child = ColorFiltered(
        colorFilter: const ColorFilter.matrix(kPlanVendorCompletedGreyscaleMatrix),
        child: Opacity(opacity: 0.55, child: child),
      );
    }
    return child;
  }
}
