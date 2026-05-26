import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Stacked participant avatars + “N joined” ([PlanFeedAvatarStack]-style overlap).
class PublicActivityJoinedFooter extends StatelessWidget {
  final String listingKey;
  final List<PublicActivityParticipant> participants;
  final int joinedCount;
  final bool isDark;

  /// Ring around avatars; defaults to scaffold/card contrast (white / dark bg).
  final Color? avatarRingColor;

  const PublicActivityJoinedFooter({
    super.key,
    required this.listingKey,
    required this.participants,
    required this.joinedCount,
    required this.isDark,
    this.avatarRingColor,
  });

  static const int maxStacked = 3;

  @override
  Widget build(BuildContext context) {
    if (joinedCount <= 0 && participants.isEmpty) {
      return const SizedBox.shrink();
    }

    final ring =
        avatarRingColor ?? (isDark ? innDarkBackground : Colors.white);
    final overflowExtra =
        joinedCount > maxStacked ? joinedCount - maxStacked : 0;

    final int stackCount;
    if (joinedCount > 0) {
      stackCount = math.min(maxStacked, joinedCount);
    } else {
      stackCount = math.min(maxStacked, participants.length);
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
                final idKey = p?.avatarIdentityKey(listingKey, index) ??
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
            joinedCount == 1 ? '1 joined' : '$joinedCount joined',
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
