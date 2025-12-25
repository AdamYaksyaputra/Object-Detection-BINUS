import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:object_detection_app/app/modules/bahaya/views/bahaya_view.dart';
import 'package:get_storage/get_storage.dart';
import 'package:vibration/vibration.dart';
import 'dart:typed_data';

class NotificationService {
  static final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  static final GetStorage _storage = GetStorage();
  static final FlutterLocalNotificationsPlugin _localNotifications = 
      FlutterLocalNotificationsPlugin();

  // Base URL server
  static const String baseUrl = 'http://192.168.1.15:3002';

  // Initialize FCM and Local Notifications
  static Future<void> initialize() async {
    // Initialize local notifications
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    
    await _localNotifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    // Create notification channel for Android with vibration pattern
    final androidChannel = AndroidNotificationChannel(
      'alarm_channel',
      'Alarm Keamanan',
      description: 'Notifikasi alarm dari sensor keamanan',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]), // 3 second total vibration
    );
    
    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(androidChannel);

    // Request FCM permission
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      debugPrint('User granted permission');

      // Get FCM token
      String? token = await _messaging.getToken();
      debugPrint('FCM Token: $token');

      // Save token locally for later use
      if (token != null) {
        await _storage.write('fcm_token', token);
      }

      // Listen for token refresh
      _messaging.onTokenRefresh.listen((newToken) {
        debugPrint('FCM Token refreshed: $newToken');
        _storage.write('fcm_token', newToken);
      });

      // Setup message handlers
      _setupMessageHandlers();
    } else {
      debugPrint('User declined permission');
    }
  }

  // Handle notification tap
  static void _onNotificationTapped(NotificationResponse response) {
    debugPrint('Notification tapped: ${response.payload}');
    if (response.payload != null) {
      final parts = response.payload!.split('|');
      if (parts.length >= 2) {
        Get.to(
          () => BahayaView(
            sensorId: parts[0],
            branchId: parts[1],
            historyId: parts.length >= 3 ? parts[2] : null,
            alarmMessage: 'Sensor mendeteksi gerakan!',
          ),
        );
      }
    }
  }

  // Setup foreground and background message handlers
  static void _setupMessageHandlers() {
    // Handle foreground messages - show local notification
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      debugPrint('Foreground message received: ${message.data}');
      await _showLocalNotification(message);
      _handleMessage(message);
    });

    // Handle when app is opened from background via notification
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      debugPrint('App opened from notification: ${message.data}');
      _handleMessage(message);
    });
  }

  // Show local notification with vibration
  static Future<void> _showLocalNotification(RemoteMessage message) async {
    // Vibrate the phone for 3 seconds (pattern: wait, vibrate, wait, vibrate...)
    if (await Vibration.hasVibrator() ?? false) {
      // Vibrate for 3000ms (3 seconds)
      Vibration.vibrate(duration: 3000);
    }

    final notification = message.notification;
    final data = message.data;

    const androidDetails = AndroidNotificationDetails(
      'alarm_channel',
      'Alarm Keamanan',
      channelDescription: 'Notifikasi alarm dari sensor keamanan',
      importance: Importance.max,
      priority: Priority.max,
      playSound: true,
      enableVibration: true,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      visibility: NotificationVisibility.public,
    );

    const notificationDetails = NotificationDetails(android: androidDetails);

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      notification?.title ?? '⚠️ ALARM KEAMANAN!',
      notification?.body ?? 'Sensor mendeteksi gerakan mencurigakan!',
      notificationDetails,
      payload: '${data['sensor_id']}|${data['branch_id']}|${data['history_id'] ?? ''}',
    );
  }

  // Handle incoming message
  static void _handleMessage(RemoteMessage message) {
    final data = message.data;

    // Check if this is an alarm notification
    if (data['type'] == 'alarm') {
      final sensorId = data['sensor_id'];
      final branchId = data['branch_id'];
      final historyId = data['history_id'];
      final messageText = data['message'] ?? 'Sensor mendeteksi gerakan!';

      debugPrint('ALARM! Sensor ID: $sensorId, Branch ID: $branchId, History ID: $historyId');

      // Navigate to BahayaView with sensor data and trigger time
      Get.to(
        () => BahayaView(
          sensorId: sensorId,
          branchId: branchId,
          historyId: historyId,
          alarmMessage: messageText,
          triggerTime: DateTime.now(),
        ),
      );
    }
  }

  // Check for initial message (app opened from terminated state)
  static Future<void> checkInitialMessage() async {
    RemoteMessage? initialMessage = await _messaging.getInitialMessage();

    if (initialMessage != null) {
      debugPrint('App opened from terminated state via notification');
      _handleMessage(initialMessage);
    }
  }
}

// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  debugPrint('Background message received: ${message.data}');
  // Background notifications are handled by system tray automatically
  // when notification payload is included in FCM message
}
