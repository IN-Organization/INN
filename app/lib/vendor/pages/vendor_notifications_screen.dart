import 'package:flutter/material.dart';

import 'package:app/models/user_model.dart';
import 'package:app/user/pages/user_notifications_screen.dart';

/// Vendor shell uses the same notifications list/sync implementation as the user app.
class VendorNotificationsScreen extends StatelessWidget {
  final AppUser vendor;
  final VoidCallback? onOpenSchedule;

  const VendorNotificationsScreen({
    super.key,
    required this.vendor,
    this.onOpenSchedule,
  });

  @override
  Widget build(BuildContext context) {
    return UserNotificationsScreen(
      user: vendor,
      storageScope: 'vendor',
      onVendorBookingTap: onOpenSchedule,
    );
  }
}
