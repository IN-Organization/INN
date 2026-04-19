import 'package:flutter/foundation.dart';

import 'package:app/services/inn_api_service.dart';

/// Unread badge for the home header; list data is loaded on the notifications screen.
class UserNotificationProvider extends ChangeNotifier {
  UserNotificationProvider(this._api);

  final InnApiService _api;

  int unreadCount = 0;

  Future<void> refreshUnreadCount() async {
    try {
      final n = await _api.getNotificationsUnreadCount();
      if (unreadCount != n) {
        unreadCount = n;
        notifyListeners();
      }
    } catch (_) {
      // Keep last known count on transient errors.
    }
  }

  void setUnreadCount(int n) {
    if (unreadCount != n) {
      unreadCount = n;
      notifyListeners();
    }
  }
}
