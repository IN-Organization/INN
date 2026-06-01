import 'package:app/models/public_activity_participant.dart';

/// One avatar + label shown in the public-activity joined row.
class PublicActivityJoinedSlot {
  final PublicActivityParticipant participant;
  final String label;

  const PublicActivityJoinedSlot({
    required this.participant,
    required this.label,
  });
}

/// Names + count copy for [PublicActivityJoinedFooter].
class PublicActivityJoinedPresentation {
  static const int defaultMaxAvatarStack = 3;
  static const int defaultMaxNamedInJoinedLine = 2;

  /// Solo viewer/host with no other joiners.
  static const String onlyYouLine = 'You only';

  /// Trailing copy for joined rows — includes an extra space before "joined".
  static const String joinedSuffix = '  joined';

  static const String onlySuffix = ' only';

  final List<PublicActivityJoinedSlot> slots;
  final String namesLine;
  final String countLabel;

  const PublicActivityJoinedPresentation({
    required this.slots,
    required this.namesLine,
    this.countLabel = '',
  });

  static int totalJoinedCount({
    required List<PublicActivityParticipant> participants,
    required int joinedCount,
  }) {
    if (joinedCount > 0) return joinedCount;
    return participants.isNotEmpty ? participants.length : 0;
  }

  static bool isGenericParticipantLabel(String label) {
    switch (label.trim().toLowerCase()) {
      case 'member':
      case 'host':
      case 'guest':
        return true;
      default:
        return false;
    }
  }

  /// At most two names, then a count for the rest.
  ///
  /// - 1: `You only`
  /// - 2: `You, Mohamed  joined`
  /// - 3: `You, Mohamed and 1  joined`
  /// - 4: `You, Mohamed and 2  joined`
  static String formatJoinedLine({
    required List<String> names,
    required int totalJoined,
  }) {
    if (totalJoined <= 0) return '';
    final cleaned = names
        .map((n) => n.trim())
        .where((n) => n.isNotEmpty && !isGenericParticipantLabel(n))
        .take(defaultMaxNamedInJoinedLine)
        .toList();

    if (cleaned.isEmpty) {
      return totalJoined == 1 ? onlyYouLine : '$totalJoined$joinedSuffix';
    }

    if (cleaned.length == 1) {
      final remaining = totalJoined - 1;
      if (remaining <= 0) {
        if (cleaned[0].toLowerCase() == 'you') return onlyYouLine;
        return '${cleaned[0]}$onlySuffix';
      }
      return '${cleaned[0]} and $remaining$joinedSuffix';
    }

    final remaining = totalJoined - cleaned.length;
    if (remaining <= 0) {
      return '${cleaned[0]}, ${cleaned[1]}$joinedSuffix';
    }
    return '${cleaned[0]}, ${cleaned[1]} and $remaining$joinedSuffix';
  }

  static bool hasResolvableName(PublicActivityParticipant participant) {
    if ((participant.displayName ?? '').trim().isNotEmpty) return true;
    return (participant.username ?? '').trim().isNotEmpty;
  }

  static List<String> nameLabelsForJoinedLine({
    required List<PublicActivityParticipant> participants,
    required int joinedCount,
    required String currentUserId,
    required String hostUserId,
    required bool isHost,
    required Set<String> friendIds,
    bool viewerJoinAccepted = false,
  }) {
    final total = totalJoinedCount(
      participants: participants,
      joinedCount: joinedCount,
    );
    if (total <= 0) return const [];

    final maxNames = total >= 2 ? defaultMaxNamedInJoinedLine : 1;
    final viewerParticipant = _findByUserId(participants, currentUserId);
    final viewerJoined =
        isHost || viewerParticipant != null || viewerJoinAccepted;
    final labels = <String>[];

    void addLabel(PublicActivityParticipant p) {
      if (!hasResolvableName(p)) return;
      final label = labelForParticipant(
        participant: p,
        currentUserId: currentUserId,
      );
      if (label.isEmpty || isGenericParticipantLabel(label)) return;
      if (labels.contains(label)) return;
      labels.add(label);
    }

    final useYou =
        (isHost || viewerJoined) && currentUserId.trim().isNotEmpty;

    if (useYou) {
      labels.add('You');
      if (maxNames > 1) {
        final exclude = {currentUserId.trim()};
        if (isHost) {
          final hid = hostUserId.trim();
          if (hid.isNotEmpty) exclude.add(hid);
        }
        for (final p in _rankParticipants(
          participants: participants,
          currentUserId: currentUserId,
          hostUserId: hostUserId,
          friendIds: friendIds,
          excludeUserIds: exclude,
          take: maxNames * 4,
        )) {
          addLabel(p);
          if (labels.length >= maxNames) break;
        }
      }
    } else {
      for (final p in _rankParticipants(
        participants: participants,
        currentUserId: currentUserId,
        hostUserId: hostUserId,
        friendIds: friendIds,
        excludeUserIds: const {},
        take: maxNames * 4,
      )) {
        addLabel(p);
        if (labels.length >= maxNames) break;
      }
    }

    return labels;
  }

  static String joinedLineForListing({
    required List<PublicActivityParticipant> participants,
    required int joinedCount,
    required String currentUserId,
    required String hostUserId,
    required bool isHost,
    required Set<String> friendIds,
    bool viewerJoinAccepted = false,
  }) {
    final total = totalJoinedCount(
      participants: participants,
      joinedCount: joinedCount,
    );
    return formatJoinedLine(
      names: nameLabelsForJoinedLine(
        participants: participants,
        joinedCount: joinedCount,
        currentUserId: currentUserId,
        hostUserId: hostUserId,
        isHost: isHost,
        friendIds: friendIds,
        viewerJoinAccepted: viewerJoinAccepted,
      ),
      totalJoined: total,
    );
  }

  static String displayName(PublicActivityParticipant participant) {
    final resolved = _resolvedName(participant);
    if (resolved != null) return resolved;
    final kind = (participant.participantKind ?? '').toLowerCase();
    if (kind == 'host') return 'Host';
    return 'Member';
  }

  static String? _resolvedName(PublicActivityParticipant participant) {
    final name = (participant.displayName ?? '').trim();
    if (name.isNotEmpty) return name;
    var uname = (participant.username ?? '').trim();
    if (uname.startsWith('@')) uname = uname.substring(1);
    if (uname.isNotEmpty) return uname;
    return null;
  }

  static String labelForParticipant({
    required PublicActivityParticipant participant,
    required String currentUserId,
  }) {
    final uid = participant.userId?.trim() ?? '';
    if (uid.isNotEmpty && uid == currentUserId) return 'You';
    return displayName(participant);
  }

  static PublicActivityParticipant? _findByUserId(
    List<PublicActivityParticipant> participants,
    String userId,
  ) {
    for (final p in participants) {
      if (p.userId?.trim() == userId) return p;
    }
    return null;
  }

  static PublicActivityParticipant? _findHostParticipant(
    List<PublicActivityParticipant> participants,
    String hostUserId,
  ) {
    if (hostUserId.isNotEmpty) {
      final byId = _findByUserId(participants, hostUserId);
      if (byId != null) return byId;
    }
    for (final p in participants) {
      if ((p.participantKind ?? '').toLowerCase() == 'host') return p;
    }
    return participants.isNotEmpty ? participants.first : null;
  }

  static int _interestScore({
    required PublicActivityParticipant participant,
    required String currentUserId,
    required String hostUserId,
    required Set<String> friendIds,
    required int listIndex,
  }) {
    final uid = participant.userId?.trim() ?? '';
    final nameBoost = hasResolvableName(participant) ? 80 : 0;
    if (uid.isEmpty) return 10 + listIndex + nameBoost;

    if (uid == currentUserId) return 1000 + nameBoost;
    if (friendIds.contains(uid)) return 900 - listIndex + nameBoost;
    if (hostUserId.isNotEmpty && uid == hostUserId) return 700 - listIndex + nameBoost;
    if ((participant.participantKind ?? '').toLowerCase() == 'host') {
      return 700 - listIndex + nameBoost;
    }
    return 500 - listIndex + nameBoost;
  }

  static List<PublicActivityParticipant> _rankParticipants({
    required List<PublicActivityParticipant> participants,
    required String currentUserId,
    required String hostUserId,
    required Set<String> friendIds,
    required Set<String> excludeUserIds,
    Set<String> excludePhotoUrls = const {},
    Set<String> excludeIdentityKeys = const {},
    required int take,
  }) {
    final ranked = <({PublicActivityParticipant p, int score, int index})>[];
    for (var i = 0; i < participants.length; i++) {
      final p = participants[i];
      final uid = p.userId?.trim() ?? '';
      if (uid.isNotEmpty && excludeUserIds.contains(uid)) continue;
      final photo = p.profilePhotoUrl?.trim() ?? '';
      if (photo.isNotEmpty && excludePhotoUrls.contains(photo)) continue;
      final identity = PublicActivityParticipant.identityKey(p);
      if (identity.isNotEmpty && excludeIdentityKeys.contains(identity)) {
        continue;
      }
      ranked.add((
        p: p,
        score: _interestScore(
          participant: p,
          currentUserId: currentUserId,
          hostUserId: hostUserId,
          friendIds: friendIds,
          listIndex: i,
        ),
        index: i,
      ));
    }
    ranked.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.index.compareTo(b.index);
    });
    return ranked.take(take).map((e) => e.p).toList();
  }

  /// Host user id from listing fields, falling back to the host row in [participants].
  static String effectiveHostUserId({
    required String listingHostUserId,
    required List<PublicActivityParticipant> participants,
  }) {
    final fromListing = listingHostUserId.trim();
    if (fromListing.isNotEmpty) return fromListing;
    final host = _findHostParticipant(participants, '');
    return host?.userId?.trim() ?? '';
  }

  /// Up to [max] participants for the overlapping avatar stack on feed cards.
  /// The listing host is always included first when known.
  static List<PublicActivityParticipant> participantsForAvatarStack({
    required List<PublicActivityParticipant> participants,
    required String currentUserId,
    required String hostUserId,
    required Set<String> friendIds,
    int max = defaultMaxAvatarStack,
  }) {
    if (max <= 0) return const [];
    final deduped = PublicActivityParticipant.dedupeParticipants(participants);
    if (deduped.isEmpty && hostUserId.trim().isEmpty) return const [];

    final resolvedHostUserId = effectiveHostUserId(
      listingHostUserId: hostUserId,
      participants: deduped,
    );
    final host = _resolveHostParticipant(deduped, resolvedHostUserId);
    final out = <PublicActivityParticipant>[];
    final seenUserIds = <String>{};
    final seenPhotos = <String>{};
    final seenIdentityKeys = <String>{};

    void add(PublicActivityParticipant p) {
      if (out.length >= max) return;
      final uid = p.userId?.trim() ?? '';
      if (uid.isNotEmpty) {
        if (seenUserIds.contains(uid)) return;
        seenUserIds.add(uid);
      }
      final photo = p.profilePhotoUrl?.trim() ?? '';
      if (photo.isNotEmpty) {
        if (seenPhotos.contains(photo)) return;
        seenPhotos.add(photo);
      }
      final identity = PublicActivityParticipant.identityKey(p);
      if (identity.isNotEmpty) {
        if (seenIdentityKeys.contains(identity)) return;
        seenIdentityKeys.add(identity);
      }
      out.add(p);
    }

    if (host != null) add(host);

    final restTake = max - out.length;
    if (restTake > 0 && deduped.isNotEmpty) {
      final excludeUserIds = Set<String>.from(seenUserIds);
      final hid = resolvedHostUserId.trim();
      if (hid.isNotEmpty) excludeUserIds.add(hid);
      for (final p in _rankParticipants(
        participants: deduped,
        currentUserId: currentUserId,
        hostUserId: resolvedHostUserId,
        friendIds: friendIds,
        excludeUserIds: excludeUserIds,
        excludePhotoUrls: seenPhotos,
        excludeIdentityKeys: seenIdentityKeys,
        take: restTake,
      )) {
        add(p);
      }
    }

    return out;
  }

  static PublicActivityParticipant? _resolveHostParticipant(
    List<PublicActivityParticipant> participants,
    String hostUserId,
  ) {
    final found = _findHostParticipant(participants, hostUserId);
    if (found != null) return found;
    final hid = hostUserId.trim();
    if (hid.isEmpty) return null;
    return PublicActivityParticipant(
      userId: hid,
      participantKind: 'host',
    );
  }

  /// Card footer copy: at most two names + "joined" / "and N joined".
  static PublicActivityJoinedPresentation build({
    required List<PublicActivityParticipant> participants,
    required int joinedCount,
    required String currentUserId,
    required String hostUserId,
    required bool isHost,
    required Set<String> friendIds,
    bool viewerJoinAccepted = false,
  }) {
    final namesLine = joinedLineForListing(
      participants: participants,
      joinedCount: joinedCount,
      currentUserId: currentUserId,
      hostUserId: hostUserId,
      isHost: isHost,
      friendIds: friendIds,
      viewerJoinAccepted: viewerJoinAccepted,
    );

    if (namesLine.isEmpty) {
      return const PublicActivityJoinedPresentation(
        slots: [],
        namesLine: '',
      );
    }

    return PublicActivityJoinedPresentation(
      slots: const [],
      namesLine: namesLine,
    );
  }
}
