import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:app/widgets/inn_profile_photo.dart';

/// Stacked participant avatars + personalized joined names/count.
class PublicActivityJoinedFooter extends StatefulWidget {
  final String listingKey;
  final List<PublicActivityParticipant> participants;
  final int joinedCount;
  final bool isDark;
  final AppUser? currentUser;
  final String? hostUserId;
  final bool isHost;
  final bool viewerJoinAccepted;

  /// Ring around avatars; defaults to scaffold/card contrast (white / dark bg).
  final Color? avatarRingColor;

  /// Optional vendor logo placed before the overlapping participant avatars.
  final Widget? vendorLogo;

  /// Vendor business name shown above the joined names line, left-aligned with it.
  final String? vendorName;

  const PublicActivityJoinedFooter({
    super.key,
    required this.listingKey,
    required this.participants,
    required this.joinedCount,
    required this.isDark,
    this.currentUser,
    this.hostUserId,
    this.isHost = false,
    this.viewerJoinAccepted = false,
    this.avatarRingColor,
    this.vendorLogo,
    this.vendorName,
  });

  @override
  State<PublicActivityJoinedFooter> createState() =>
      _PublicActivityJoinedFooterState();
}

class _PublicActivityJoinedFooterState extends State<PublicActivityJoinedFooter> {
  Set<String> _friendIds = {};

  @override
  void initState() {
    super.initState();
    final cached = FriendService.cachedFriendIds;
    if (cached != null) {
      _friendIds = cached.toSet();
    }
    _loadFriends();
  }

  Future<void> _loadFriends() async {
    try {
      final ids = await FriendService().getFriends();
      if (!mounted) return;
      setState(() => _friendIds = ids.toSet());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final vendorLabel = widget.vendorName?.trim() ?? '';
    final hasJoinedData = widget.joinedCount > 0 || widget.participants.isNotEmpty;

    if (!hasJoinedData && vendorLabel.isEmpty) {
      return const SizedBox.shrink();
    }

    final joinedLabelColor =
        widget.isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final vendorNameColor = widget.isDark ? Colors.white : Colors.black87;

    if (!hasJoinedData) {
      return _JoinedHeaderRow(
        vendorLogo: widget.vendorLogo,
        textColumn: _JoinedHeaderTextColumn(
          vendorName: vendorLabel,
          vendorNameColor: vendorNameColor,
          joinedLabel: null,
          joinedLabelColor: joinedLabelColor,
        ),
      );
    }

    final viewerId = widget.currentUser?.uid.trim() ?? '';
    final presentation = viewerId.isEmpty
        ? null
        : PublicActivityJoinedPresentation.build(
            participants: widget.participants,
            joinedCount: widget.joinedCount,
            currentUserId: viewerId,
            hostUserId: widget.hostUserId?.trim() ?? '',
            isHost: widget.isHost,
            friendIds: _friendIds,
            viewerJoinAccepted: widget.viewerJoinAccepted,
          );

    if (presentation == null || presentation.namesLine.isEmpty) {
      return _LegacyJoinedRow(
        listingKey: widget.listingKey,
        participants: widget.participants,
        joinedCount: widget.joinedCount,
        joinedLabelColor: joinedLabelColor,
        avatarRingColor: widget.avatarRingColor,
        isDark: widget.isDark,
        vendorLogo: widget.vendorLogo,
        vendorName: vendorLabel.isEmpty ? null : vendorLabel,
        vendorNameColor: vendorNameColor,
      );
    }

    final slots = presentation.slots;
    final ring = widget.avatarRingColor ??
        (widget.isDark ? innDarkBackground : Colors.white);
    final stackWidth = _JoinedAvatarStack.widthFor(
      participantCount: slots.length,
      hasVendorLogo: widget.vendorLogo != null,
    );

    return _JoinedHeaderRow(
      vendorLogo: widget.vendorLogo,
      stackWidth: stackWidth,
      stack: stackWidth > 0
          ? _JoinedAvatarStack(
              ringColor: ring,
              vendorLogo: widget.vendorLogo,
              participantSlots: [
                for (var i = 0; i < slots.length; i++) slots[i].participant,
              ],
              listingKey: widget.listingKey,
            )
          : null,
      textColumn: _JoinedHeaderTextColumn(
        vendorName: vendorLabel.isEmpty ? null : vendorLabel,
        vendorNameColor: vendorNameColor,
        joinedLabel: presentation.namesLine,
        joinedCountLabel: presentation.countLabel,
        joinedLabelColor: joinedLabelColor,
      ),
    );
  }
}

class _LegacyJoinedRow extends StatelessWidget {
  final String listingKey;
  final List<PublicActivityParticipant> participants;
  final int joinedCount;
  final Color joinedLabelColor;
  final Color? avatarRingColor;
  final bool isDark;
  final Widget? vendorLogo;
  final String? vendorName;
  final Color vendorNameColor;

  const _LegacyJoinedRow({
    required this.listingKey,
    required this.participants,
    required this.joinedCount,
    required this.joinedLabelColor,
    required this.avatarRingColor,
    required this.isDark,
    this.vendorLogo,
    this.vendorName,
    required this.vendorNameColor,
  });

  static const int maxStacked = 3;

  @override
  Widget build(BuildContext context) {
    final ring = avatarRingColor ?? (isDark ? innDarkBackground : Colors.white);
    final stackCount = joinedCount > 0
        ? (joinedCount < maxStacked ? joinedCount : maxStacked)
        : (participants.length < maxStacked
            ? participants.length
            : maxStacked);
    final slotParticipants = <PublicActivityParticipant?>[
      for (var i = 0; i < stackCount; i++)
        i < participants.length ? participants[i] : null,
    ];
    final overflowExtra =
        joinedCount > maxStacked ? joinedCount - maxStacked : 0;
    final stackWidth = _JoinedAvatarStack.widthFor(
      participantCount: slotParticipants.length,
      hasVendorLogo: vendorLogo != null,
    );
    final joinedSummary =
        joinedCount == 1 ? '1 joined' : '$joinedCount joined';
    final joinedLine = overflowExtra > 0
        ? '$joinedSummary · +$overflowExtra'
        : joinedSummary;

    return _JoinedHeaderRow(
      vendorLogo: vendorLogo,
      stackWidth: stackWidth,
      stack: stackWidth > 0
          ? _JoinedAvatarStack(
              ringColor: ring,
              vendorLogo: vendorLogo,
              participantSlots: slotParticipants,
              listingKey: listingKey,
            )
          : null,
      textColumn: _JoinedHeaderTextColumn(
        vendorName: vendorName,
        vendorNameColor: vendorNameColor,
        joinedLabel: joinedLine,
        joinedLabelColor: joinedLabelColor,
        joinedUsesLegacyStyle: true,
      ),
    );
  }
}

class _JoinedHeaderRow extends StatelessWidget {
  final Widget? vendorLogo;
  final double? stackWidth;
  final _JoinedAvatarStack? stack;
  final _JoinedHeaderTextColumn textColumn;

  const _JoinedHeaderRow({
    required this.textColumn,
    this.vendorLogo,
    this.stackWidth,
    this.stack,
  });

  @override
  Widget build(BuildContext context) {
    final width = stackWidth ??
        (vendorLogo != null ? _JoinedAvatarStack.vendorLogoSize : 0);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (width > 0) ...[
          SizedBox(
            height: _JoinedAvatarStack.avatarSize,
            width: width,
            child: stack ??
                Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: _JoinedAvatarStack.vendorLogoSize,
                    height: _JoinedAvatarStack.vendorLogoSize,
                    child: vendorLogo,
                  ),
                ),
          ),
          const SizedBox(width: 8),
        ],
        Expanded(child: textColumn),
      ],
    );
  }
}

class _JoinedHeaderTextColumn extends StatelessWidget {
  static const double _vendorNameFontSize = 13;
  static const double _vendorNameLineHeight = 1.25;
  static const double _vendorNameToJoinedTextGap = 2;
  static const double _joinedNamesFontSize = 12;
  static const double _joinedNamesLineHeight = 1.25;

  final String? vendorName;
  final Color vendorNameColor;
  final String? joinedLabel;
  final String? joinedCountLabel;
  final Color joinedLabelColor;
  final bool joinedUsesLegacyStyle;

  const _JoinedHeaderTextColumn({
    required this.vendorNameColor,
    required this.joinedLabelColor,
    this.vendorName,
    this.joinedLabel,
    this.joinedCountLabel,
    this.joinedUsesLegacyStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    final vendor = vendorName?.trim() ?? '';
    final joined = joinedLabel?.trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (vendor.isNotEmpty)
          Text(
            vendor,
            style: TextStyle(
              fontSize: _vendorNameFontSize,
              height: _vendorNameLineHeight,
              fontWeight: FontWeight.w700,
              color: vendorNameColor,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        if (vendor.isNotEmpty && joined.isNotEmpty)
          const SizedBox(height: _vendorNameToJoinedTextGap),
        if (joined.isNotEmpty)
          joinedUsesLegacyStyle
              ? Text(
                  joined,
                  style: TextStyle(
                    fontSize: _joinedNamesFontSize,
                    height: _joinedNamesLineHeight,
                    fontWeight: FontWeight.w600,
                    color: joinedLabelColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                )
              : Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: joined,
                        style: TextStyle(
                          fontSize: _joinedNamesFontSize,
                          height: _joinedNamesLineHeight,
                          fontWeight: FontWeight.w600,
                          color: joinedLabelColor,
                        ),
                      ),
                      if ((joinedCountLabel ?? '').isNotEmpty)
                        TextSpan(
                          text: ' · $joinedCountLabel',
                          style: TextStyle(
                            fontSize: _joinedNamesFontSize,
                            height: _joinedNamesLineHeight,
                            fontWeight: FontWeight.w600,
                            color: joinedLabelColor,
                          ),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
      ],
    );
  }
}

class _JoinedAvatarStack extends StatelessWidget {
  static const double avatarSize = 28;
  static const double avatarStep = 20;
  static const double vendorLogoSize = 28;

  static double widthFor({
    required int participantCount,
    required bool hasVendorLogo,
  }) {
    final total = participantCount + (hasVendorLogo ? 1 : 0);
    if (total == 0) return 0;
    if (hasVendorLogo && participantCount == 0) return vendorLogoSize;
    return (total - 1) * avatarStep + avatarSize;
  }

  final Color ringColor;
  final Widget? vendorLogo;
  final List<PublicActivityParticipant?> participantSlots;
  final String listingKey;

  const _JoinedAvatarStack({
    required this.ringColor,
    required this.vendorLogo,
    required this.participantSlots,
    required this.listingKey,
  });

  @override
  Widget build(BuildContext context) {
    final hasVendor = vendorLogo != null;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.centerLeft,
      children: [
        if (hasVendor)
          Positioned(
            left: 0,
            top: 0,
            child: SizedBox(
              width: vendorLogoSize,
              height: vendorLogoSize,
              child: vendorLogo!,
            ),
          ),
        for (var i = 0; i < participantSlots.length; i++)
          Positioned(
            left: ((hasVendor ? 1 : 0) + i) * avatarStep,
            child: RepaintBoundary(
              child: Container(
                width: avatarSize,
                height: avatarSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: ringColor, width: 2),
                ),
                child: InnProfilePhoto(
                  key: ValueKey<String>(
                    participantSlots[i]?.avatarIdentityKey(listingKey, i) ??
                        'join_fb_${listingKey}_$i',
                  ),
                  cacheNamespace:
                      participantSlots[i]?.avatarIdentityKey(listingKey, i) ??
                          'join_fb_${listingKey}_$i',
                  profilePhotoUrl: participantSlots[i]?.profilePhotoUrl,
                  radius: 14,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
