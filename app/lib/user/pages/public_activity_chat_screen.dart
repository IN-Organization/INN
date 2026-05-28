import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/user/widgets/public_activity_chat_widget.dart';

class PublicActivityChatScreen extends StatelessWidget {
  final AppUser user;
  final String listingId;

  const PublicActivityChatScreen({
    super.key,
    required this.user,
    required this.listingId,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        Theme.of(context).textTheme.bodyLarge?.color ?? Colors.black;
    final subColor = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final availableHeight = MediaQuery.sizeOf(context).height -
        kToolbarHeight -
        MediaQuery.paddingOf(context).top -
        32;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Activity chat',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: PublicActivityChatWidget(
          listingId: listingId,
          currentUser: user,
          textColor: textColor,
          subColor: subColor,
          isDark: isDark,
          showHeader: false,
          expandedHeight: availableHeight < 320 ? 320 : availableHeight,
          transparentContainer: true,
        ),
      ),
    );
  }
}

