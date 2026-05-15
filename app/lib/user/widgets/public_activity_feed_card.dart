import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Plan-feed-style card for a public activity listing (horizontal carousel).
///
/// Matches [PlanFeedCard] shell (hero strip, rounded card) with
/// real listing fields and a stacked-avatar + “N joined” footer.
class PublicActivityFeedCard extends StatelessWidget {
  /// Brand-colored thumbnail strip at the top of the card (fixed height).
  static const double _thumbnailHeight = 90;

  /// Vendor logo: sits on the thumbnail/body seam (half above, half below); left-aligned.
  static const double _vendorLogoSize = 64;

  final Map<String, dynamic> listing;
  final AppUser currentUser;

  const PublicActivityFeedCard({
    super.key,
    required this.listing,
    required this.currentUser,
  });

  static String _str(Map<String, dynamic> m, List<String> keys) {
    for (final k in keys) {
      final o = m[k];
      if (o == null) continue;
      final s = o.toString().trim();
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  static int _joinedCount(Map<String, dynamic> listing) {
    final v = listing['joinedCount'] ?? listing['joined_count'];
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final title = _str(listing, ['title']).trim();
    final vendor = _str(listing,
        ['vendorBusinessName', 'vendor_business_name']).trim();
    final offering =
        _str(listing, ['offeringName', 'offering_name']).trim();
    final cover = _str(listing,
        ['vendorCoverPhotoUrl', 'vendor_cover_photo_url']).trim();
    final profile = _str(listing,
        ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']).trim();
    /// Prefer profile for square logo; fall back to cover if needed.
    final vendorLogoUrl =
        profile.isNotEmpty ? profile : cover;

    final startRaw = listing['scheduledStart'] ?? listing['scheduled_start'];
    DateTime? start;
    if (startRaw is String) start = DateTime.tryParse(startRaw);
    final timeStr = start != null
        ? DateFormat('EEE, MMM d · h:mm a').format(start.toLocal())
        : '';

    final parts = <String>[];
    if (timeStr.isNotEmpty) parts.add(timeStr);
    if (vendor.isNotEmpty) parts.add(vendor);
    // Offering often equals listing title from the API — avoid duplicating the headline.
    if (offering.isNotEmpty &&
        offering.toLowerCase() != title.toLowerCase()) {
      parts.add(offering);
    }
    final description = parts.join(' · ');

    final joinedCount = _joinedCount(listing);
    final listingKey =
        _str(listing, ['id', 'listingId', 'listing_id']).trim();
    final participants = PublicActivityParticipant.fromListingMap(
      listing,
      vendorProfileUrl: profile,
      vendorCoverUrl: cover,
    );
    if (kDebugMode) {
      debugPrint(
        '[PublicActivityFeedCard] listingId=$listingKey joined=$joinedCount '
        'participants=${participants.map((p) => '${p.userId}:${p.profilePhotoUrl}').join('|')}',
      );
    }

    /// IN brand teal — [ColorScheme.primary] from seed is often a different tone.
    const thumbBg = innGreen;

    final bodyLarge = theme.textTheme.bodyLarge?.color ??
        (isDark ? Colors.white : Colors.black87);

    void openDetail() {
      HapticFeedback.lightImpact();
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          builder: (_) => PublicActivityDetailScreen(
            user: currentUser,
            listing: Map<String, dynamic>.from(listing),
          ),
        ),
      );
    }

    const thumbH = _thumbnailHeight;
    const bodyTopPad = (_vendorLogoSize / 2) + 18;
    /// Same horizontal inset as the vendor logo (`Positioned` `left: 16`).
    const bodyLeftPad = 16.0;
    const footerTopGap = 20.0;
    const footerBottomPad = 20.0;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: openDetail,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(
                      height: thumbH,
                      width: double.infinity,
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: thumbBg),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        bodyLeftPad,
                        bodyTopPad,
                        16,
                        footerBottomPad,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title.isNotEmpty ? title : 'Activity',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: bodyLarge,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (description.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              description,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.25,
                                color: isDark
                                    ? Colors.grey.shade400
                                    : Colors.grey.shade600,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          const SizedBox(height: footerTopGap),
                          _PublicActivityJoinedFooter(
                            listingKey: listingKey.isNotEmpty
                                ? listingKey
                                : title,
                            participants: participants,
                            joinedCount: joinedCount,
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Positioned(
                  top: thumbH - (_vendorLogoSize / 2),
                  left: 16,
                  width: _vendorLogoSize,
                  height: _vendorLogoSize,
                  child: _VendorLogoSquare(
                    imageUrl:
                        vendorLogoUrl.isNotEmpty ? vendorLogoUrl : null,
                    size: _vendorLogoSize,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Square vendor logo (no border); centered on thumbnail/card seam when positioned outside.
class _VendorLogoSquare extends StatelessWidget {
  final String? imageUrl;
  final double size;

  const _VendorLogoSquare({
    required this.imageUrl,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final innerBg =
        isDark ? const Color(0xFF2C2C2E) : Theme.of(context).cardColor;
    final radius = size * 0.14;
    final mem = (size * MediaQuery.devicePixelRatioOf(context)).round().clamp(
          80,
          512,
        );

    Widget placeholderIcon() => Icon(
          Icons.storefront_rounded,
          color: innGreen.withValues(alpha: 0.9),
          size: size * 0.42,
        );

    return Material(
      color: Colors.transparent,
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(radius),
      clipBehavior: Clip.antiAlias,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: imageUrl == null || imageUrl!.isEmpty
            ? ColoredBox(
                color: innerBg,
                child: Center(child: placeholderIcon()),
              )
            : CachedNetworkImage(
                imageUrl: imageUrl!,
                fit: BoxFit.cover,
                width: size,
                height: size,
                memCacheWidth: mem,
                memCacheHeight: mem,
                placeholder: (_, __) => ColoredBox(
                  color: innerBg,
                  child: Center(
                    child: SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: innGreen.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ),
                errorWidget: (_, __, ___) => ColoredBox(
                  color: innerBg,
                  child: Center(child: placeholderIcon()),
                ),
              ),
      ),
    );
  }
}

/// Stacked participant avatars + “N joined” ([PlanFeedAvatarStack]-style overlap).
class _PublicActivityJoinedFooter extends StatelessWidget {
  final String listingKey;
  final List<PublicActivityParticipant> participants;
  final int joinedCount;
  final bool isDark;

  const _PublicActivityJoinedFooter({
    required this.listingKey,
    required this.participants,
    required this.joinedCount,
    required this.isDark,
  });

  static const int _maxStacked = 3;

  @override
  Widget build(BuildContext context) {
    final ring =
        isDark ? const Color(0xFF1C1C1E) : Colors.white;
    final overflowExtra =
        joinedCount > _maxStacked ? joinedCount - _maxStacked : 0;

    final int stackCount;
    if (joinedCount > 0) {
      stackCount = math.min(_maxStacked, joinedCount);
    } else if (participants.isNotEmpty) {
      stackCount = math.min(_maxStacked, participants.length);
    } else {
      stackCount = 0;
    }
    final slotParticipants = <PublicActivityParticipant?>[
      for (var i = 0; i < stackCount; i++)
        i < participants.length ? participants[i] : null,
    ];

    final joinedLabelColor =
        isDark ? Colors.grey.shade400 : Colors.grey.shade600;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (slotParticipants.isNotEmpty) ...[
          SizedBox(
            height: 28,
            width: (slotParticipants.length - 1) * 20.0 + 28,
            child: Stack(
              clipBehavior: Clip.none,
              children: List.generate(slotParticipants.length, (index) {
                final p = slotParticipants[index];
                final idKey =
                    p?.avatarIdentityKey(listingKey, index) ??
                    'join_fb_${listingKey}_$index';
                return Positioned(
                  left: index * 20.0,
                  child: RepaintBoundary(
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: ring, width: 2),
                      ),
                      child: InnProfilePhoto(
                        key: ValueKey<String>(idKey),
                        cacheNamespace: idKey,
                        profilePhotoUrl: p?.profilePhotoUrl,
                        radius: 14,
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(width: 8),
          if (overflowExtra > 0)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Text(
                '+$overflowExtra',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: joinedLabelColor,
                ),
              ),
            ),
        ],
        Expanded(
          child: Text(
            '$joinedCount joined',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: joinedLabelColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}
