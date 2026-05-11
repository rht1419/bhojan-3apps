import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../config/app_config.dart';
import '../api/api_client.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../../features/notifications/providers/notifications_provider.dart';
import '../../features/orders/utils/order_display_utils.dart';
import '../../vendor_app/auth/providers/vendor_auth_provider.dart';

final notificationServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return NotificationService(apiClient, ref);
});

class NotificationService {
  final ApiClient _apiClient;
  final Ref _ref;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  NotificationService(this._apiClient, this._ref);

  /// FCM is unavailable when [Firebase.initializeApp] was not run (e.g. `flutter run -d chrome` without `firebase_options.dart`).
  FirebaseMessaging? _messagingOrNull() {
    if (!AppConfig.firebaseInitialized) return null;
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseMessaging.instance;
    } catch (_) {
      return null;
    }
  }

  Future<void> initialize() async {
    if (kIsWeb || !AppConfig.firebaseInitialized) {
      debugPrint('[NOTIF] Skipping NotificationService init (Web or Firebase not ready)');
      return;
    }
    debugPrint('[NOTIF] Initializing NotificationService...');

    final messaging = _messagingOrNull();
    if (messaging == null) {
      debugPrint(
        '[NOTIF] Skipped FCM setup — Firebase not initialized. This is expected on web until '
        'FlutterFire options are configured (`flutterfire configure` + `Firebase.initializeApp(options: …)`). '
        'In-app notification list & preferences still work via the API.',
      );
      return;
    }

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
      NotificationSettings settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('[NOTIF] Permission Status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        debugPrint('[NOTIF] User granted permission. Getting token...');
        
        // 3. Initial registration check
        final token = await messaging.getToken();
        if (token != null) {
          debugPrint('[NOTIF] Got Token: ${token.substring(0, 10)}...');
          _registerToken(token);
        }
      }
    } catch (e) {
      debugPrint('[NOTIF] Error during initialization: $e');
    }

    // 4. Listen for token refreshes
    messaging.onTokenRefresh.listen((token) {
      debugPrint('[NOTIF] Token Refreshed');
      _registerToken(token);
    });

    // 5. Listen for Auth Changes (consumer + vendor shells share one binary)
    _ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      if (next.user != null && previous?.user == null) {
        debugPrint('[NOTIF] User just logged in. Registering...');
        messaging.getToken().then((token) {
          if (token != null) _registerToken(token);
        });
      }
    });
    _ref.listen<VendorAuthState>(vendorAuthNotifierProvider, (previous, next) {
      if (next.status == VendorAuthStatus.authenticated &&
          previous?.status != VendorAuthStatus.authenticated) {
        debugPrint('[NOTIF] Vendor just logged in. Registering FCM...');
        messaging.getToken().then((token) {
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
          notification.title != null
              ? sanitizeNotificationOrderIds(notification.title!)
              : null,
          notification.body != null
              ? sanitizeNotificationOrderIds(notification.body!)
              : null,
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
    final vendorState = _ref.read(vendorAuthNotifierProvider);
    final authState = _ref.read(authNotifierProvider);
    final isVendor = vendorState.status == VendorAuthStatus.authenticated;
    final isConsumer = authState.user != null;

    if (!isVendor && !isConsumer) {
      debugPrint('[NOTIF] Registration skipped: no consumer or vendor session');
      return;
    }

    final platform = kIsWeb
        ? 'WEB'
        : (defaultTargetPlatform == TargetPlatform.android ? 'ANDROID' : 'IOS');
    final path = isVendor ? '/vendor/notifications/register-device' : '/notifications/register-device';
    final appType = isVendor ? 'VENDOR' : 'USER';

    debugPrint('[NOTIF] Sending token to backend ($appType)...');
    try {
      await _apiClient.post(path, data: {
        'fcm_token': token,
        'platform': platform,
        'app_type': appType,
      });
      debugPrint('[NOTIF] SUCCESS: Token registered with backend');
    } catch (e) {
      debugPrint('[NOTIF] FAILED: Could not register token: $e');
    }
  }
}
