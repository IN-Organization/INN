import 'package:flutter/material.dart';

import 'package:app/app_colors.dart';
import 'package:app/models/public_activity_participant.dart';
import 'package:app/models/user_model.dart';
import 'package:app/services/friend_service.dart';
import 'package:app/user/navigation/open_user_profile.dart';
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

  /// Max overlapping participant avatars in the stack (feed cards use 3).
  final int maxStackedAvatars;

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
    this.maxStackedAvatars = PublicActivityJoinedPresentation.defaultMaxAvatarStack,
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
    final joinedLine = PublicActivityJoinedPresentation.joinedLineForListing(
      participants: widget.participants,
      joinedCount: widget.joinedCount,
      currentUserId: viewerId,
      hostUserId: widget.hostUserId?.trim() ?? '',
      isHost: widget.isHost,
      friendIds: _friendIds,
      viewerJoinAccepted: widget.viewerJoinAccepted,
    );

    final stackParticipants =
        PublicActivityJoinedPresentation.participantsForAvatarStack(
      participants: widget.participants,
      currentUserId: viewerId,
      hostUserId: widget.hostUserId?.trim() ?? '',
      friendIds: _friendIds,
      max: widget.maxStackedAvatars,
    );
    final ring = widget.avatarRingColor ??
        (widget.isDark ? innDarkBackground : Colors.white);
    final stackWidth = _JoinedAvatarStack.widthFor(
      participantCount: stackParticipants.length,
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
                for (final p in stackParticipants) p,
              ],
              listingKey: widget.listingKey,
              viewer: widget.currentUser,
            )
          : null,
      textColumn: _JoinedHeaderTextColumn(
        vendorName: vendorLabel.isEmpty ? null : vendorLabel,
        vendorNameColor: vendorNameColor,
        joinedLabel: joinedLine.isNotEmpty ? joinedLine : null,
        joinedLabelColor: joinedLabelColor,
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

  final String? vendorName;
  final Color vendorNameColor;
  final String? joinedLabel;
  final Color joinedLabelColor;

  const _JoinedHeaderTextColumn({
    required this.vendorNameColor,
    required this.joinedLabelColor,
    this.vendorName,
    this.joinedLabel,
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
          _JoinedNamesText(
            joinedLine: joined,
            color: joinedLabelColor,
          ),
      ],
    );
  }
}

class _JoinedNamesText extends StatelessWidget {
  static const double _fontSize = 12;
  static const double _lineHeight = 1.25;
  static const double _gapBeforeJoined = 6;

  final String joinedLine;
  final Color color;

  const _JoinedNamesText({
    required this.joinedLine,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    const suffix = PublicActivityJoinedPresentation.joinedSuffix;
    final style = TextStyle(
      fontSize: _fontSize,
      height: _lineHeight,
      fontWeight: FontWeight.w400,
      color: color,
    );

    if (joinedLine == PublicActivityJoinedPresentation.onlyYouLine) {
      return Text(
        joinedLine,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    final onlySuffix = PublicActivityJoinedPresentation.onlySuffix;
    if (joinedLine.endsWith(onlySuffix) &&
        !joinedLine.endsWith(suffix)) {
      return Text(
        joinedLine,
        style: style,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    if (joinedLine.endsWith(suffix)) {
      final beforeJoined =
          joinedLine.substring(0, joinedLine.length - suffix.length);
      final andCount = RegExp(r' and (\d+)$').firstMatch(beforeJoined);
      if (andCount != null) {
        final namesPart =
            beforeJoined.substring(0, beforeJoined.length - andCount.group(0)!.length);
        final count = andCount.group(1)!;
        return Text.rich(
          TextSpan(
            style: style,
            children: [
              TextSpan(text: namesPart),
              TextSpan(text: ' and $count'),
              const WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: SizedBox(width: _gapBeforeJoined),
              ),
              const TextSpan(text: 'joined'),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      }
      return Text.rich(
        TextSpan(
          style: style,
          children: [
            TextSpan(text: beforeJoined),
            const WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: SizedBox(width: _gapBeforeJoined),
            ),
            const TextSpan(text: 'joined'),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    }

    return Text(
      joinedLine,
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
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
  final AppUser? viewer;

  const _JoinedAvatarStack({
    required this.ringColor,
    required this.vendorLogo,
    required this.participantSlots,
    required this.listingKey,
    this.viewer,
  });

  void _openParticipantProfile(
    BuildContext context,
    PublicActivityParticipant? participant,
  ) {
    final v = viewer;
    if (v == null || participant == null) return;
    final uid = participant.userId?.trim() ?? '';
    if (uid.isEmpty) return;
    UserProfileNavigation.open(
      context,
      viewer: v,
      participant: participant,
    );
  }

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
              child: GestureDetector(
                onTap: () => _openParticipantProfile(
                  context,
                  participantSlots[i],
                ),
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
          ),
      ],
    );
  }
}
