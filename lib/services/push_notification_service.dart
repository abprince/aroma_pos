import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class PushNotificationService {
  static final FlutterLocalNotificationsPlugin _local =
  FlutterLocalNotificationsPlugin();

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'kitchen_ready_channel',
    'Kitchen Ready',
    description: 'Order ready notifications for waiters',
    importance: Importance.high,
    playSound: true,
  );

  static final StreamController<String> _tapController =
  StreamController<String>.broadcast();

  /// Emits the order_id when the user taps a notification.
  static Stream<String> get onNotificationTap => _tapController.stream;

  static bool _initialized = false;

  /// True only on Android/iOS — the only platforms where FCM works.
  static bool get _isMobile =>
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);

  // ─── INIT (call once from main()) ───
  static Future<void> init() async {
    if (!_isMobile) return;
    if (_initialized) return;
    _initialized = true;

    // 1. Local notifications plugin — used to display foreground FCM messages.
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );
    await _local.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
      onDidReceiveNotificationResponse: (resp) {
        final p = resp.payload;
        if (p != null && p.isNotEmpty) _tapController.add(p);
      },
    );

    // 2. Notification channel (Android).
    await _local
        .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);

    // 3. Request permission (Android 13+ and iOS).
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 4. Foreground messages → show as a local notification.
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final n = message.notification;
      if (n == null) return;
      _showLocal(
        id: message.hashCode,
        title: n.title ?? 'Order Ready',
        body: n.body ?? '',
        payload: message.data['order_id']?.toString() ?? '',
      );
    });

    // 5. User taps a notification while app is backgrounded (but not killed).
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      final orderId = message.data['order_id']?.toString();
      if (orderId != null) _tapController.add(orderId);
    });

    // 6. App was fully killed, user tapped notification → cold start.
    final launch = await FirebaseMessaging.instance.getInitialMessage();
    if (launch != null) {
      final orderId = launch.data['order_id']?.toString();
      if (orderId != null) {
        // Defer until UI is ready.
        Future.delayed(const Duration(seconds: 1), () {
          _tapController.add(orderId);
        });
      }
    }
  }

  /// Current device FCM token. Use after login to report to backend.
  /// Returns null on platforms where FCM doesn't exist (desktop/web).
  static Future<String?> getToken() async {
    if (!_isMobile) return null;
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      debugPrint('getToken failed: $e');
      return null;
    }
  }

  static Future<void> _showLocal({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'kitchen_ready_channel',
        'Kitchen Ready',
        channelDescription: 'Order ready notifications for waiters',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        category: AndroidNotificationCategory.message,
        visibility: NotificationVisibility.public,
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
    await _local.show(id, title, body, details, payload: payload);
  }
}