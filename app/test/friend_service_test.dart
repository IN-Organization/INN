import 'package:flutter_test/flutter_test.dart';
import 'package:app/services/friend_service.dart';

void main() {
  group('FriendService.userFromFriendRequestRow', () {
    test('maps incoming request with camelCase fields', () {
      final user = FriendService.userFromFriendRequestRow(
        {
          'id': 'req-1',
          'fromUid': 'uid-a',
          'fullName': 'Alex Kim',
          'username': 'alex',
          'profilePhotoUrl': 'https://cdn.example/a.jpg',
        },
        incoming: true,
      );

      expect(user, isNotNull);
      expect(user!.uid, 'uid-a');
      expect(user.name, 'Alex Kim');
      expect(user.username, 'alex');
      expect(user.profilePhotoUrl, 'https://cdn.example/a.jpg');
    });

    test('maps outgoing request with snake_case fields', () {
      final user = FriendService.userFromFriendRequestRow(
        {
          'id': 'req-2',
          'to_user_id': 'uid-b',
          'full_name': 'Sam Lee',
          'username': '@samlee',
        },
        incoming: false,
      );

      expect(user, isNotNull);
      expect(user!.uid, 'uid-b');
      expect(user.name, 'Sam Lee');
      expect(user.username, 'samlee');
    });

    test('returns null when uid missing', () {
      expect(
        FriendService.userFromFriendRequestRow(
          {'fullName': 'Nobody'},
          incoming: true,
        ),
        isNull,
      );
    });
  });

  group('FriendService.normalizeFriendSearchQuery', () {
    test('strips leading @', () {
      expect(FriendService.normalizeFriendSearchQuery('  @alex  '), 'alex');
    });
  });

  group('FriendService.usersFromOutgoingRequestRows', () {
    test('maps recipient profile from sent request row', () {
      final users = FriendService.usersFromOutgoingRequestRows([
        {
          'id': 'req-9',
          'toUid': 'uid-z',
          'fullName': 'Jamie',
          'username': 'jamie',
          'profilePhotoUrl': 'https://cdn.example/z.jpg',
        },
      ]);
      expect(users, hasLength(1));
      expect(users.first.uid, 'uid-z');
      expect(users.first.name, 'Jamie');
      expect(users.first.profilePhotoUrl, 'https://cdn.example/z.jpg');
    });
  });

  group('FriendService.loadFriendsScreen', () {
    test('returns empty result when both sections disabled', () async {
      final service = FriendService();
      final result = await service.loadFriendsScreen(
        loadFriends: false,
        loadRequests: false,
        includeSentRequests: false,
      );
      expect(result.friends, isEmpty);
      expect(result.receivedRequests, isEmpty);
      expect(result.friendsError, isNull);
      expect(result.requestsError, isNull);
    });
  });
}
