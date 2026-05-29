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
  final List<PublicActivityJoinedSlot> slots;
  final String namesLine;
  final String countLabel;

  const PublicActivityJoinedPresentation({
    required this.slots,
    required this.namesLine,
    required this.countLabel,
  });

  static String firstName(PublicActivityParticipant participant) {
    final raw = (participant.displayName ?? participant.username ?? '').trim();
    if (raw.isEmpty) return 'Guest';
    return raw.split(RegExp(r'\s+')).first;
  }

  static String labelForParticipant({
    required PublicActivityParticipant participant,
    required String currentUserId,
  }) {
    final uid = participant.userId?.trim() ?? '';
    if (uid.isNotEmpty && uid == currentUserId) return 'You';
    return firstName(participant);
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
    if (uid.isEmpty) return 10 + listIndex;

    if (uid == currentUserId) return 1000;
    if (friendIds.contains(uid)) return 900 - listIndex;
    if (hostUserId.isNotEmpty && uid == hostUserId) return 700 - listIndex;
    if ((participant.participantKind ?? '').toLowerCase() == 'host') {
      return 700 - listIndex;
    }
    return 500 - listIndex;
  }

  static List<PublicActivityParticipant> _rankParticipants({
    required List<PublicActivityParticipant> participants,
    required String currentUserId,
    required String hostUserId,
    required Set<String> friendIds,
    required Set<String> excludeUserIds,
    required int take,
  }) {
    final ranked = <({PublicActivityParticipant p, int score, int index})>[];
    for (var i = 0; i < participants.length; i++) {
      final p = participants[i];
      final uid = p.userId?.trim() ?? '';
      if (uid.isNotEmpty && excludeUserIds.contains(uid)) continue;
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

  static String _countLabel({
    required int totalJoined,
    required int namedCount,
    required bool isHost,
    required bool viewerJoined,
  }) {
    final remaining = totalJoined - namedCount;
    if (remaining <= 0) {
      if (totalJoined <= 1) return 'Joined';
      return '$totalJoined joined';
    }
    if (isHost) {
      return remaining == 1 ? '1 joined' : '$remaining joined';
    }
    if (viewerJoined) {
      return remaining == 1 ? '1 other joined' : '$remaining others joined';
    }
    if (namedCount <= 0) {
      return totalJoined == 1 ? '1 joined' : '$totalJoined joined';
    }
    return remaining == 1 ? '1 other joined' : '$remaining others joined';
  }

  /// Builds up to two highlighted names + a joined count label for the card footer.
  static PublicActivityJoinedPresentation build({
    required List<PublicActivityParticipant> participants,
    required int joinedCount,
    required String currentUserId,
    required String hostUserId,
    required bool isHost,
    required Set<String> friendIds,
    bool viewerJoinAccepted = false,
  }) {
    final totalJoined = joinedCount > 0
        ? joinedCount
        : (participants.isNotEmpty ? participants.length : 0);

    if (totalJoined <= 0 && participants.isEmpty) {
      return const PublicActivityJoinedPresentation(
        slots: [],
        namesLine: '',
        countLabel: '',
      );
    }

    final viewerParticipant = _findByUserId(participants, currentUserId);
    final viewerJoined =
        isHost || viewerParticipant != null || viewerJoinAccepted;

    final slots = <PublicActivityJoinedSlot>[];

    if (isHost) {
      final hostParticipant = _findHostParticipant(participants, hostUserId) ??
          PublicActivityParticipant(
            userId: hostUserId.isNotEmpty ? hostUserId : currentUserId,
            participantKind: 'host',
            displayName: 'You',
          );
      slots.add(
        PublicActivityJoinedSlot(
          participant: hostParticipant,
          label: 'You',
        ),
      );
    } else if (viewerJoined) {
      final self = viewerParticipant ??
          PublicActivityParticipant(
            userId: currentUserId,
            participantKind: 'joiner',
            displayName: 'You',
          );
      slots.add(
        PublicActivityJoinedSlot(
          participant: self,
          label: 'You',
        ),
      );

      final others = _rankParticipants(
        participants: participants,
        currentUserId: currentUserId,
        hostUserId: hostUserId,
        friendIds: friendIds,
        excludeUserIds: {currentUserId},
        take: 1,
      );
      for (final p in others) {
        slots.add(
          PublicActivityJoinedSlot(
            participant: p,
            label: labelForParticipant(
              participant: p,
              currentUserId: currentUserId,
            ),
          ),
        );
      }
    } else {
      final picks = _rankParticipants(
        participants: participants,
        currentUserId: currentUserId,
        hostUserId: hostUserId,
        friendIds: friendIds,
        excludeUserIds: const {},
        take: 2,
      );
      for (final p in picks) {
        slots.add(
          PublicActivityJoinedSlot(
            participant: p,
            label: labelForParticipant(
              participant: p,
              currentUserId: currentUserId,
            ),
          ),
        );
      }
    }

    final namesLine = slots.map((s) => s.label).join(', ');
    final countLabel = _countLabel(
      totalJoined: totalJoined,
      namedCount: slots.length,
      isHost: isHost,
      viewerJoined: viewerJoined,
    );

    return PublicActivityJoinedPresentation(
      slots: slots,
      namesLine: namesLine,
      countLabel: countLabel,
    );
  }
}
