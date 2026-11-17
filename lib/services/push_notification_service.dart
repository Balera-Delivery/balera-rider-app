import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'auth_service.dart';

/// Push received while the app is in the background or closed. The backend sends data-only
/// messages, so the app builds the notification itself (with the Balera logo).
/// Must be a top-level function; it runs in a separate background isolate.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await RiderNotifications.init();
  await RiderNotifications.showFromMessage(message);
}

/// Branded rider notifications: one-color truck as the small status-bar icon (Android rule),
/// the full-color Balera logo as the large picture, and a high-importance "Delivery jobs"
/// channel so new assignments pop up at the top of the screen.
class RiderNotifications {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const AndroidNotificationChannel _channel = AndroidNotificationChannel(
    'balera_rider_jobs',
    'Delivery jobs',
    description: 'New delivery assignments, account approval and order updates',
    importance: Importance.high,
  );

  static Future<void> init() async {
    if (_ready || kIsWeb) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notification'),
      ),
    );
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(_channel);
    _ready = true;
  }

  static Future<void> showFromMessage(RemoteMessage message) async {
    if (!_ready) return;
    final title = message.data['title'] ?? message.notification?.title ?? '';
    final body = message.data['body'] ?? message.notification?.body ?? '';
    if (title.isEmpty && body.isEmpty) return;

    await _plugin.show(
      id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title: title,
      body: body,
      payload: message.data['deliveryId'],
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notification',
          largeIcon: const DrawableResourceAndroidBitmap('ic_notification_logo'),
          color: const Color(0xFF0047BA),
          styleInformation: BigTextStyleInformation(body),
        ),
      ),
    );
  }
}

/// Firebase Cloud Messaging for the rider app.
///
/// - [tokenForSignUp] is sent with the registration form, so a new (pending) rider can receive
///   the "Account Approved" notification even though they can't log in before approval.
/// - [registerDevice] saves the token after login (new delivery assignments, updates).
/// - Tapping a notification simply opens the app (the dashboard shows the assigned job).
///
/// Safe by design: on web (Chrome) or without Firebase config, everything quietly does nothing.
class PushNotificationService {
  static bool _available = false;
  static bool _listening = false;
  static StreamSubscription<String>? _tokenRefreshSub;

  /// Call once in main() before runApp.
  static Future<void> initialize() async {
    if (kIsWeb) return; // Push works on the Android app only
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
      await RiderNotifications.init();
      _available = true;
    } catch (e) {
      _available = false;
      debugPrint('[Push] Firebase not available: $e');
    }
  }

  /// Asks for notification permission and returns this phone's push token (or null).
  static Future<String?> _permissionAndToken() async {
    if (!_available) return null;
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(alert: true, badge: true, sound: true);
      if (settings.authorizationStatus == AuthorizationStatus.denied) return null;
      return await messaging.getToken();
    } catch (e) {
      debugPrint('[Push] Could not get token: $e');
      return null;
    }
  }

  /// Token to include in the rider registration request (for the approval notification).
  static Future<String?> tokenForSignUp() => _permissionAndToken();

  /// Saves this phone's token for the logged-in rider. Call after login and on app start.
  static Future<void> registerDevice(AuthService authService) async {
    if (!_available || !authService.isLoggedIn) return;
    final token = await _permissionAndToken();
    if (token != null && token.isNotEmpty) {
      await authService.updateFcmToken(token);
    }
    _tokenRefreshSub ??= FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      if (authService.isLoggedIn) authService.updateFcmToken(newToken);
    });
    _startListening();
  }

  static void _startListening() {
    if (_listening) return;
    _listening = true;
    // App open: show the same branded notification (pops up at the top of the screen).
    FirebaseMessaging.onMessage.listen(RiderNotifications.showFromMessage);
  }
}
