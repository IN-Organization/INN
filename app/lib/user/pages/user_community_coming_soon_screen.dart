import 'package:flutter/material.dart';
import 'package:app/models/user_model.dart';

class UserCommunityComingSoonScreen extends StatelessWidget {
  final AppUser user;

  const UserCommunityComingSoonScreen({Key? key, required this.user})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Center(
          child: Text(
            'Coming soon',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}
