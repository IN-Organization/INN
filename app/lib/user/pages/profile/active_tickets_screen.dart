import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/user/pages/my_reservations_screen.dart';
import 'package:app/user/pages/profile/profile_scaffold.dart';

/// Profile entrypoint for quick access to currently active tickets.
class ActiveTicketsScreen extends StatelessWidget {
  final AppUser user;

  const ActiveTicketsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return ProfileScaffold(
      title: 'Your active tickets',
      disableScroll: true,
      child: MyBookingsListView(
        user: user,
        onlyActiveTickets: true,
      ),
    );
  }
}
