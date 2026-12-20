import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/logging/telemetry_service.dart';

/// Top-level background message handler required by Firebase Messaging
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    debugPrint('FCM Background message received: ${message.messageId}');
  }
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  static final FlutterLocalNotificationsPlugin _localNotificationsPlugin = FlutterLocalNotificationsPlugin();
  static bool _isInitialized = false;
  static String? _fcmToken;

  /// High importance notification channel for Geofence and Store notifications
  static const AndroidNotificationChannel _storeGeofenceChannel = AndroidNotificationChannel(
    'scan_and_go_geofence_channel',
    'Mağaza & Fırsat Bildirimleri',
    description: 'Market şubesine yaklaştığınızda ve kampanya olduğunda bildirim gönderir.',
    importance: Importance.max,
    playSound: true,
    enableVibration: true,
  );

  static String? get fcmToken => _fcmToken;

  /// Initialize Firebase Messaging and Local Notifications
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Initialize Local Notifications Plugin
      const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
      
      const DarwinInitializationSettings initializationSettingsDarwin = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestBadgePermission: true,
        requestSoundPermission: true,
      );

      const InitializationSettings initializationSettings = InitializationSettings(
        android: initializationSettingsAndroid,
        iOS: initializationSettingsDarwin,
        macOS: initializationSettingsDarwin,
      );

      await _localNotificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: _onNotificationTapped,
      );

      // Create Android Notification Channel
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        await _localNotificationsPlugin
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(_storeGeofenceChannel);
      }

      // 2. Initialize Firebase Cloud Messaging (if supported on platform)
      await _initializeFCM();

      _isInitialized = true;
      if (kDebugMode) {
        debugPrint('NotificationService initialized successfully.');
      }
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('NotificationService initialization failed: $e');
      }
      TelemetryService.logError('NotificationService', 'Initialization failed', error: e, stackTrace: stackTrace);
    }
  }

  static Future<void> _initializeFCM() async {
    try {
      final messaging = FirebaseMessaging.instance;

      // Request User Notification Permission
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      if (kDebugMode) {
        debugPrint('User notification permission status: ${settings.authorizationStatus}');
      }

      // Register background handler
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      // Get FCM Token (Guvenlik: Ham token release loglarina asla yazdirilmaz)
      try {
        _fcmToken = await messaging.getToken();
        if (kDebugMode && _fcmToken != null && _fcmToken!.length > 8) {
          debugPrint('Device FCM Token acquired (${_fcmToken!.substring(0, 6)}...)');
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Could not retrieve FCM token: $e');
        }
      }

      // Token refresh listener
      messaging.onTokenRefresh.listen((newToken) {
        _fcmToken = newToken;
        if (kDebugMode && newToken.length > 8) {
          debugPrint('FCM Token refreshed (${newToken.substring(0, 6)}...)');
        }
      });

      // Handle Foreground FCM Notifications
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('Foreground FCM message received: ${message.messageId}');
        }
        
        final notification = message.notification;
        if (notification != null) {
          showNotification(
            id: message.hashCode,
            title: notification.title ?? 'Scan & Go Bildirimi',
            body: notification.body ?? '',
            payload: jsonEncode(message.data),
          );
        }
      });

      // Handle notification interaction when app opened from background
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        if (kDebugMode) {
          debugPrint('Notification clicked (App opened from background): ${message.messageId}');
        }
      });

      // Subscribe to default topics
      try {
        await subscribeToTopic('all_stores_discounts');
      } catch (e) {
        if (kDebugMode) {
          debugPrint('FCM topic aboneliği atlandı: $e');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('FirebaseMessaging setup error: $e');
      }
    }
  }

  /// Display a local instant push notification (heads-up banner)
  static Future<void> showNotification({
    int? id,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      final notificationId = id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000);

      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        'scan_and_go_geofence_channel',
        'Mağaza & Fırsat Bildirimleri',
        channelDescription: 'Market şubesine yaklaştığınızda ve kampanya olduğunda bildirim gönderir.',
        importance: Importance.max,
        priority: Priority.high,
        showWhen: true,
        enableVibration: true,
        playSound: true,
        icon: '@mipmap/ic_launcher',
      );

      const DarwinNotificationDetails darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
        iOS: darwinDetails,
      );

      await _localNotificationsPlugin.show(
        id: notificationId,
        title: title,
        body: body,
        notificationDetails: platformDetails,
        payload: payload,
      );

      if (kDebugMode) {
        debugPrint('Local Notification Sent: "$title"');
      }
      TelemetryService.logAnalytics('notification_sent', parameters: {
        'hasPayload': payload != null,
      });
    } catch (e, stackTrace) {
      if (kDebugMode) {
        debugPrint('Error showing local notification: $e');
      }
      TelemetryService.logError('NotificationService', 'Error showing notification', error: e, stackTrace: stackTrace);
    }
  }

  /// Subscribe to a specific FCM topic (e.g. store campaigns)
  static Future<void> subscribeToTopic(String topic) async {
    try {
      if (!kIsWeb) {
        await FirebaseMessaging.instance.subscribeToTopic(topic);
        if (kDebugMode) {
          debugPrint('Subscribed to FCM topic: $topic');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error subscribing to topic $topic: $e');
      }
    }
  }

  /// Unsubscribe from a specific FCM topic
  static Future<void> unsubscribeFromTopic(String topic) async {
    try {
      if (!kIsWeb) {
        await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
        if (kDebugMode) {
          debugPrint('Unsubscribed from FCM topic: $topic');
        }
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error unsubscribing from topic $topic: $e');
      }
    }
  }

  /// Subscribe to store-specific deals
  static Future<void> subscribeToStore(String storeId) async {
    final sanitized = storeId.replaceAll(RegExp(r'[^a-zA-Z0-9-_.~%]'), '_');
    await subscribeToTopic('store_$sanitized');
  }

  /// Callback when a user taps a local notification
  static void _onNotificationTapped(NotificationResponse response) {
    if (kDebugMode) {
      debugPrint('Local notification tapped! id=${response.id}');
    }
    TelemetryService.logAnalytics('notification_clicked', parameters: {'hasPayload': response.payload != null});
  }
}
