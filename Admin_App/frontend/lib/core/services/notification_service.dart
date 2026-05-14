import 'package:admin_app/core/api/api_client.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../config/app_config.dart';
import '../api/api_client.dart';
import 'package:admin_app/features/auth/providers/admin_auth_provider.dart';

final notificationServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return NotificationService(apiClient, ref);
});

class _Channels {
  static const general = AndroidNotificationChannel(
    'bhojan_push',
    'General Notifications',
    description: 'Promotions, offers and other app messages.',
    importance: Importance.high,
  );
}

enum PushAppShell { admin }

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
    debugPrint('[NOTIF] Initializing NotificationService for ADMIN...');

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

    _ref.listen<AdminAuthState>(adminAuthNotifierProvider, (previous, next) {
      final wasIn = previous?.isAuthenticated ?? false;
      final isIn = next.isAuthenticated;
      if (!wasIn && isIn) {
        _registerForShell(PushAppShell.admin);
      } else if (wasIn && !isIn) {
        _unregisterShell(PushAppShell.admin);
      }
    });

    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[NOTIF] Foreground message: ${message.notification?.title}');
    final notification = message.notification;
    if (notification != null) {
      _showGeneral(title: notification.title ?? '', body: notification.body ?? '');
    }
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

  Future<void> _registerForShell(PushAppShell shell) async {
    final messaging = _messagingOrNull();
    if (messaging == null) return;
    final token = _lastToken ?? await messaging.getToken();
    if (token != null) {
      _lastToken = token;
      await _registerToken(token);
    }
  }

  Future<void> _registerToken(String token) async {
    final platform = defaultTargetPlatform == TargetPlatform.android ? 'ANDROID' : 'IOS';
    debugPrint('[NOTIF] Registering ADMIN token...');
    try {
      await _apiClient.post('/notifications/register-device', data: {
        'fcm_token': token,
        'platform': platform,
        'app_type': 'ADMIN',
      });
      debugPrint('[NOTIF] Admin Token registered');
    } catch (e) {
      debugPrint('[NOTIF] Register failed: $e');
    }
  }

  Future<void> _unregisterShell(PushAppShell shell) async {
    final token = _lastToken;
    if (token == null) return;
    try {
      await _apiClient.dio.delete('/notifications/register-device', data: {'fcm_token': token});
      debugPrint('[NOTIF] Unregistered token for ADMIN');
    } catch (e) {
      debugPrint('[NOTIF] Unregister failed: $e');
    }
  }
}



