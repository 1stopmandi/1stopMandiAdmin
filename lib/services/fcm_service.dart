import 'dart:async';
import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/providers/providers.dart';

/// Top-level handler required by firebase_messaging for background messages.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Background processing; Firebase is already initialised by the plugin.
}

/// Holds the app-scoped [FcmService] created in `main.dart`.
/// Used by auth to re-register after login and unregister on logout.
FcmService? appFcmService;

/// Android channel for order pushes. Must match `channelId` in the backend
/// FCM payload (Backend/src/services/fcmService.js).
const String kOrdersChannelId = 'orders_channel';

final FlutterLocalNotificationsPlugin _localNotifications =
    FlutterLocalNotificationsPlugin();

class FcmService {
  final ProviderContainer _container;

  FcmService(this._container);

  static final _tapOrderIdController =
      StreamController<String>.broadcast();

  static Stream<String> get onOrderTap => _tapOrderIdController.stream;

  Future<void> init() async {
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

    await _initLocalNotifications();

    // Request permission (iOS / macOS / Android 13+)
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      // iOS: show banner + play sound even when the app is in the foreground.
      await FirebaseMessaging.instance
          .setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (_) {}

    await registerCurrentToken();

    // Token refresh
    FirebaseMessaging.instance.onTokenRefresh.listen(_registerToken);

    // Foreground messages: Android displays nothing by default — show a
    // local notification with sound instead.
    FirebaseMessaging.onMessage.listen(_showForegroundNotification);

    // App opened from background notification
    FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

    // App was terminated, opened from notification
    try {
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null) _handleTap(initial);
    } catch (_) {}
  }

  /// Fetch the current FCM token and POST it to the backend.
  /// Safe to call before login (silently fails on 401) and again after login.
  Future<void> registerCurrentToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        await _registerToken(token);
      }
    } catch (_) {
      // Emulators without Play Services, or Firebase not configured.
    }
  }

  /// Best-effort DELETE of the current device token from the backend.
  Future<void> unregisterCurrentToken() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await _container
          .read(deviceTokensRepositoryProvider)
          .unregister(token);
    } catch (_) {
      // Best-effort
    }
  }

  Future<void> _registerToken(String token) async {
    try {
      final platform = Platform.isIOS ? 'ios' : 'android';
      await _container
          .read(deviceTokensRepositoryProvider)
          .register(token: token, platform: platform);
    } catch (_) {
      // Non-fatal (e.g. not logged in yet)
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinInit = DarwinInitializationSettings();
    await _localNotifications.initialize(
      const InitializationSettings(android: androidInit, iOS: darwinInit),
      onDidReceiveNotificationResponse: (response) {
        final orderId = response.payload;
        if (orderId != null && orderId.isNotEmpty) {
          _tapOrderIdController.add(orderId);
        }
      },
    );

    // High-importance channel so background pushes play sound.
    await _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(
          const AndroidNotificationChannel(
            kOrdersChannelId,
            'Order alerts',
            description: 'New orders and order updates',
            importance: Importance.max,
          ),
        );
  }

  Future<void> _showForegroundNotification(RemoteMessage message) async {
    // iOS already shows these natively via setForegroundNotificationPresentationOptions.
    if (Platform.isIOS) return;
    final notification = message.notification;
    if (notification == null) return;

    await _localNotifications.show(
      notification.hashCode,
      notification.title,
      notification.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          kOrdersChannelId,
          'Order alerts',
          channelDescription: 'New orders and order updates',
          importance: Importance.max,
          priority: Priority.high,
        ),
      ),
      payload: message.data['order_id'] as String?,
    );
  }

  void _handleTap(RemoteMessage message) {
    final orderId = message.data['order_id'];
    if (orderId is String && orderId.isNotEmpty) {
      _tapOrderIdController.add(orderId);
    }
  }
}
