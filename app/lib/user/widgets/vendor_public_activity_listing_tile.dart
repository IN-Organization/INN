import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/user/pages/public_activity_detail_screen.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:app/user/widgets/public_activity_feed_card.dart';
import 'package:app/user/widgets/public_activity_joined_footer.dart';
import 'package:app/user/widgets/vendor_directory_widgets.dart';

/// Compact public-activity row on the vendor profile screen.
class VendorPublicActivityListingTile extends StatelessWidget {
  final AppUser currentUser;
  final Map<String, dynamic> listing;
  final bool isDark;
  final Color textColor;
  final Color secondaryColor;

  const VendorPublicActivityListingTile({
    super.key,
    required this.currentUser,
    required this.listing,
    required this.isDark,
    required this.textColor,
    required this.secondaryColor,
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
    final title = _str(listing, ['title']);
    final startRaw = listing['scheduledStart'] ?? listing['scheduled_start'];
    DateTime? start;
    if (startRaw is String) start = DateTime.tryParse(startRaw);
    final timeLabel = start != null
        ? DateFormat('EEE, MMM d · h:mm a').format(start.toLocal())
        : '';
    final joined = _joinedCount(listing);
    final listingKey =
        _str(listing, ['id', 'listingId', 'listing_id']).trim();
    final profile = _str(listing,
        ['vendorProfilePhotoUrl', 'vendor_profile_photo_url']).trim();
    final cover = _str(listing,
        ['vendorCoverPhotoUrl', 'vendor_cover_photo_url']).trim();
    final participants = PublicActivityParticipant.fromListingMap(
      listing,
      vendorProfileUrl: profile,
      vendorCoverUrl: cover,
    );
    final hostUserId = PublicActivityJoinedPresentation.effectiveHostUserId(
      listingHostUserId: VendorPublicActivityListingTile._str(
        listing,
        ['hostUserId', 'host_user_id'],
      ),
      participants: participants,
    );
    final isHost = PublicActivityFeedCard.isListingHost(listing, currentUser);
    final cardBg = activitiesBrowseChromeBackground(context, isDark: isDark);
    final showJoined = joined > 0 || participants.isNotEmpty;

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          Navigator.of(context, rootNavigator: true).push(
            MaterialPageRoute<void>(
              builder: (_) => PublicActivityDetailScreen(
                user: currentUser,
                listing: Map<String, dynamic>.from(listing),
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.isEmpty ? 'Public activity' : title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                        height: 1.25,
                      ),
                    ),
                    if (timeLabel.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.schedule_rounded,
                              size: 14, color: secondaryColor),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              timeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: secondaryColor,
                                height: 1.2,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (showJoined) ...[
                      const SizedBox(height: 8),
                      PublicActivityJoinedFooter(
                        listingKey:
                            listingKey.isNotEmpty ? listingKey : title,
                        participants: participants,
                        joinedCount: joined,
                        isDark: isDark,
                        currentUser: currentUser,
                        hostUserId: hostUserId,
                        isHost: isHost,
                        avatarRingColor: cardBg,
                      ),
                    ],
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: secondaryColor, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
