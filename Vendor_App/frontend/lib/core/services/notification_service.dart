import 'package:vendor_app/core/api/api_client.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../config/app_config.dart';
import '../api/api_client.dart';
import '../../features/auth/providers/vendor_auth_provider.dart';

final notificationServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return NotificationService(apiClient, ref);
});

class _Channels {
  static const general = AndroidNotificationChannel(
    'bhojan_vendor_push',
    'Vendor Notifications',
    description: 'New orders and vendor alerts.',
    importance: Importance.high,
  );
}

class NotificationService {
  final ApiClient _apiClient;
  final Ref _ref;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  String? _lastToken;

  NotificationService(this._apiClient, this._ref);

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
    debugPrint('[NOTIF] Initializing NotificationService for Vendor...');

    final messaging = _messagingOrNull();
    if (messaging == null) return;

    final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_Channels.general);

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(initializationSettings);

    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        final token = await messaging.getToken();
        _lastToken = token;
        if (token != null) {
          _registerToken(token);
        }
      }
    } catch (e) {
      debugPrint('[NOTIF] Error during initialization: $e');
    }

    messaging.onTokenRefresh.listen((token) {
      _lastToken = token;
      _registerToken(token);
    });

    _ref.listen<VendorAuthState>(vendorAuthNotifierProvider, (previous, next) {
      final wasIn = previous?.status == VendorAuthStatus.authenticated;
      final isIn = next.status == VendorAuthStatus.authenticated;
      if (!wasIn && isIn) {
        debugPrint('[NOTIF] Vendor logged in — registering...');
        messaging.getToken().then((token) {
          if (token != null) {
            _lastToken = token;
            _registerToken(token);
          }
        });
      } else if (wasIn && !isIn) {
        debugPrint('[NOTIF] Vendor logged out — unregistering...');
        _unregisterToken();
      }
    });

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  void _handleForegroundMessage(RemoteMessage message) {
    final notification = message.notification;
    if (notification == null) return;
    
    _showGeneral(title: notification.title ?? '', body: notification.body ?? '');
  }

  Future<void> _showGeneral({required String title, required String body}) async {
    final android = AndroidNotificationDetails(
      _Channels.general.id,
      _Channels.general.name,
      channelDescription: _Channels.general.description,
      importance: Importance.high,
      priority: Priority.high,
    );
    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
      title,
      body,
      NotificationDetails(android: android),
    );
  }

  Future<void> _registerToken(String token) async {
    final authState = _ref.read(vendorAuthNotifierProvider);
    if (authState.status != VendorAuthStatus.authenticated) {
      return;
    }

    final platform = kIsWeb
        ? 'WEB'
        : (defaultTargetPlatform == TargetPlatform.android ? 'ANDROID' : 'IOS');

    try {
      await _apiClient.post('/notifications/register-device', data: {
        'fcm_token': token,
        'platform': platform,
        'app_type': 'VENDOR',
      });
    } catch (e) {
      debugPrint('[NOTIF] Register failed: $e');
    }
  }

  Future<void> _unregisterToken() async {
    final token = _lastToken;
    if (token == null) return;
    try {
      await _apiClient.dio.delete('/notifications/register-device', data: {'fcm_token': token});
    } catch (e) {
      debugPrint('[NOTIF] Unregister failed: $e');
    }
  }
}



