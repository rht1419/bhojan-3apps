import 'dart:io';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../../core/api/api_client.dart';
import '../../core/config/app_config.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/notifications/providers/notifications_provider.dart';

final notificationServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return NotificationService(apiClient, ref);
});

class NotificationService {
  final ApiClient _apiClient;
  final Ref _ref;
  
  // Lazy access to avoid crashes if initialization failed
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  NotificationService(this._apiClient, this._ref);

  Future<void> initialize() async {
    if (kIsWeb || !AppConfig.firebaseInitialized) {
      debugPrint('[NOTIF] Skipping NotificationService init (Web or Firebase not ready)');
      return;
    }
    debugPrint('[NOTIF] Initializing NotificationService...');

    // 1. Setup Local Notifications (for Foreground Popups)
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'bhojan_push', // id
      'High Importance Notifications', // title
      description: 'This channel is used for important notifications.',
      importance: Importance.max,
    );

    await _localNotifications
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);

    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initializationSettings =
        InitializationSettings(android: initializationSettingsAndroid);
    
    await _localNotifications.initialize(initializationSettings);
    
    // 2. Request Permission
    try {
      NotificationSettings settings = await _messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('[NOTIF] Permission Status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('[NOTIF] User granted permission. Getting token...');
        
        // 3. Initial registration check
        final token = await _messaging.getToken();
        if (token != null) {
          debugPrint('[NOTIF] Got Token: ${token.substring(0, 10)}...');
          _registerToken(token);
        }
      }
    } catch (e) {
      debugPrint('[NOTIF] Error during initialization: $e');
    }

    // 4. Listen for token refreshes
    _messaging.onTokenRefresh.listen((token) {
      debugPrint('[NOTIF] Token Refreshed');
      _registerToken(token);
    });

    // 5. Listen for Auth Changes
    _ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      if (next.user != null && previous?.user == null) {
        debugPrint('[NOTIF] User just logged in. Registering...');
        _messaging.getToken().then((token) {
          if (token != null) _registerToken(token);
        });
      }
    });

    // 6. Handle foreground messages (SHOW POPUP & REFRESH LIST)
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      debugPrint('[NOTIF] Foreground Message Received: ${message.notification?.title}');
      
      // Refresh the in-app list immediately
      _ref.read(notificationsProvider.notifier).load();

      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      if (notification != null && android != null) {
        _localNotifications.show(
          notification.hashCode,
          notification.title,
          notification.body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              channel.id,
              channel.name,
              channelDescription: channel.description,
              icon: android.smallIcon,
              importance: Importance.max,
              priority: Priority.high,
            ),
          ),
        );
      }
    });
  }

  Future<void> _registerToken(String token) async {
    final authState = _ref.read(authNotifierProvider);
    if (authState.user == null) {
      debugPrint('[NOTIF] Registration skipped: User not logged in');
      return;
    }

    debugPrint('[NOTIF] Sending token to backend...');
    try {
      await _apiClient.post('/notifications/register-device', data: {
        'fcm_token': token,
        'platform': kIsWeb ? 'WEB' : (Platform.isAndroid ? 'ANDROID' : 'IOS'),
        'app_type': 'USER',
      });
      debugPrint('[NOTIF] SUCCESS: Token registered with backend');
    } catch (e) {
      debugPrint('[NOTIF] FAILED: Could not register token: $e');
    }
  }
}
