import 'dart:async';
import 'dart:math';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/services/inn_api_service.dart';
import 'package:app/push/push_notification_router.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Keep background work minimal; app will sync from backend on open/resume.
}

class PushNotificationManager {
  static final PushNotificationManager instance = PushNotificationManager._();
  PushNotificationManager._();

  final FlutterLocalNotificationsPlugin _local = FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<RemoteMessage>? _onMessageSub;
  StreamSubscription<RemoteMessage>? _onOpenedSub;

  static const String _deviceIdKey = 'inn_device_id_v1';

  Future<void> initialize({required InnApiService api}) async {
    if (_initialized) return;
    _initialized = true;

    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: darwinInit,
      macOS: darwinInit,
    );
    await _local.initialize(
      settings: initSettings,
      onDidReceiveNotificationResponse: (resp) {
        // For foreground local notifications, treat tap like a push tap.
        final dl = resp.payload;
        PushNotificationRouter.setPendingDeepLink(dl);
      },
    );

    // Ask permission (iOS; no-op on Android).
    try {
      await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);
    } catch (_) {}

    // Route: app opened from a notification while terminated.
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      final dl = initial?.data['deeplink'] ?? initial?.data['deepLink'];
      if (dl is String && dl.trim().isNotEmpty) {
        PushNotificationRouter.setPendingDeepLink(dl);
      }
    } catch (_) {}

    _onMessageSub = FirebaseMessaging.onMessage.listen((m) async {
      // Foreground: show a local notification for alert pushes.
      final n = m.notification;
      final title = n?.title?.trim();
      final body = n?.body?.trim();
      if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) return;

      final dl = (m.data['deeplink'] ?? m.data['deepLink'])?.toString();

      const androidDetails = AndroidNotificationDetails(
        'inn_general',
        'General',
        channelDescription: 'IN app notifications',
        icon: 'ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('ic_notification'),
        importance: Importance.max,
        priority: Priority.high,
      );
      const details = NotificationDetails(android: androidDetails);
      await _local.show(
        id: DateTime.now().millisecondsSinceEpoch ~/ 1000,
        title: title ?? 'IN',
        body: body,
        notificationDetails: details,
        payload: dl,
      );
    });

    _onOpenedSub = FirebaseMessaging.onMessageOpenedApp.listen((m) {
      final dl = (m.data['deeplink'] ?? m.data['deepLink'])?.toString();
      PushNotificationRouter.setPendingDeepLink(dl);
    });

    // Keep backend token registration aligned with Firebase auth session.
    _authSub = FirebaseAuth.instance.userChanges().listen((u) async {
      if (u == null) return;
      await _registerCurrentTokenBestEffort(api: api);
    });

    _tokenRefreshSub = FirebaseMessaging.instance.onTokenRefresh.listen((t) async {
      await _registerTokenBestEffort(api: api, token: t);
    });
  }

  Future<String> _getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_deviceIdKey)?.trim();
    if (existing != null && existing.isNotEmpty) return existing;

    final rnd = Random.secure();
    final buf = StringBuffer('dev_');
    for (var i = 0; i < 20; i++) {
      buf.write(rnd.nextInt(16).toRadixString(16));
    }
    final id = buf.toString();
    await prefs.setString(_deviceIdKey, id);
    return id;
  }

  String _platformString() {
    // This app targets Android/iOS; web receives web pushes differently.
    // Keep the backend schema strict: only android|ios.
    if (defaultTargetPlatform == TargetPlatform.iOS) return 'ios';
    return 'android';
  }

  Future<void> _registerCurrentTokenBestEffort({required InnApiService api}) async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.trim().isEmpty) return;
      await _registerTokenBestEffort(api: api, token: token);
    } catch (_) {}
  }

  Future<void> _registerTokenBestEffort({required InnApiService api, required String token}) async {
    try {
      final deviceId = await _getOrCreateDeviceId();
      await api.registerPushToken(
        platform: _platformString(),
        pushToken: token.trim(),
        deviceId: deviceId,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[push] register token skipped: $e');
      }
    }
  }

  Future<void> dispose() async {
    await _tokenRefreshSub?.cancel();
    await _authSub?.cancel();
    await _onMessageSub?.cancel();
    await _onOpenedSub?.cancel();
  }
}

