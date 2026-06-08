import 'package:flutter/foundation.dart';

/// Minimal in-app routing hook for push taps.
///
/// Push is not source of truth; tapping a push should bring the user into the in-app
/// notifications experience, which then syncs from the backend.
class PushNotificationRouter {
  static final ValueNotifier<String?> pendingDeepLink = ValueNotifier<String?>(null);

  static void setPendingDeepLink(String? deepLink) {
    final dl = deepLink?.trim();
    pendingDeepLink.value = (dl == null || dl.isEmpty) ? '/notifications' : dl;
  }

  static void clear() {
    pendingDeepLink.value = null;
  }
}

