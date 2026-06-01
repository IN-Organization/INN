import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/services/friend_service.dart';

void main() {
  testWidgets('request row renders from API payload without extra fetch',
      (tester) async {
    final req = {
      'id': 'req-99',
      'fromUid': 'user-42',
      'fullName': 'Jordan',
      'username': 'jordan',
    };
    final user = FriendService.userFromFriendRequestRow(req, incoming: true);
    expect(user, isNotNull);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListTile(
            title: Text(user!.name),
            subtitle: Text(user.username),
          ),
        ),
      ),
    );

    expect(find.text('Jordan'), findsOneWidget);
    expect(find.text('jordan'), findsOneWidget);
  });
}
