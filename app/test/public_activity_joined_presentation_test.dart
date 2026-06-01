import 'package:app/models/public_activity_participant.dart';
import 'package:app/user/utils/public_activity_joined_presentation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatJoinedLine', () {
    test('solo viewer is You only', () {
      expect(
        PublicActivityJoinedPresentation.formatJoinedLine(
          names: const ['You'],
          totalJoined: 1,
        ),
        PublicActivityJoinedPresentation.onlyYouLine,
      );
    });

    test('two people: comma then joined', () {
      expect(
        PublicActivityJoinedPresentation.formatJoinedLine(
          names: const ['You', 'Mohamed'],
          totalJoined: 2,
        ),
        'You, Mohamed  joined',
      );
    });

    test('three people: two names and count', () {
      expect(
        PublicActivityJoinedPresentation.formatJoinedLine(
          names: const ['You', 'Mohamed'],
          totalJoined: 3,
        ),
        'You, Mohamed and 1  joined',
      );
    });

    test('four people: two names and count of rest', () {
      expect(
        PublicActivityJoinedPresentation.formatJoinedLine(
          names: const ['You', 'Mohamed'],
          totalJoined: 4,
        ),
        'You, Mohamed and 2  joined',
      );
    });

    test('strips generic Member and uses count', () {
      expect(
        PublicActivityJoinedPresentation.formatJoinedLine(
          names: const ['You', 'Member'],
          totalJoined: 3,
        ),
        'You and 2  joined',
      );
    });

    test('at most two names in output', () {
      final line = PublicActivityJoinedPresentation.formatJoinedLine(
        names: const ['You', 'Mohamed', 'Ali'],
        totalJoined: 5,
      );
      expect(line, 'You, Mohamed and 3  joined');
      expect(line.contains('Ali'), isFalse);
    });
  });

  group('nameLabelsForJoinedLine', () {
    test('host sees You not their own display name', () {
      final participants = [
        const PublicActivityParticipant(
          userId: 'host-1',
          participantKind: 'host',
          displayName: 'Zeyad Waleed',
        ),
        const PublicActivityParticipant(
          userId: 'joiner-1',
          participantKind: 'joiner',
          displayName: 'Mohamed',
        ),
      ];
      final labels = PublicActivityJoinedPresentation.nameLabelsForJoinedLine(
        participants: participants,
        joinedCount: 2,
        currentUserId: 'host-1',
        hostUserId: 'host-1',
        isHost: true,
        friendIds: const {},
      );
      expect(labels, ['You', 'Mohamed']);
    });
  });

  group('applyJoinRequestNames', () {
    test('fills missing joiner name from join requests', () {
      final listing = {
        'joinRequests': [
          {
            'requesterUid': 'j1',
            'status': 'accepted',
            'requesterFullName': 'Ahmed Taha',
          },
        ],
      };
      final slots = [
        const PublicActivityParticipant(
          userId: 'j1',
          participantKind: 'joiner',
        ),
      ];
      final out =
          PublicActivityParticipant.applyJoinRequestNames(listing, slots);
      expect(out.single.displayName, 'Ahmed Taha');
    });
  });
}
