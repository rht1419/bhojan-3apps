import 'package:user_app/core/api/api_client.dart';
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

final notificationServiceProvider = Provider((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return NotificationService(apiClient, ref);
});

/// Channel IDs — kept as constants so the same names are used everywhere.
class _Channels {
  /// Sticky / evolving order progress notifications.
  static const orderProgress = AndroidNotificationChannel(
    'bhojan_order_progress',
    'Order Progress',
    description:
        'Live updates for your active order — placed, accepted, preparing, ready and completed.',
    importance: Importance.max,
  );

  /// Everything else (promotions, admin broadcasts, system messages).
  static const general = AndroidNotificationChannel(
    'bhojan_push',
    'General Notifications',
    description: 'Promotions, offers and other app messages.',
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
    debugPrint('[NOTIF] Initializing NotificationService...');

    final messaging = _messagingOrNull();
    if (messaging == null) {
      debugPrint(
        '[NOTIF] Skipped FCM setup — Firebase not initialized. '
        'In-app notification list & preferences still work.',
      );
      return;
    }

    // 1. Create both channels up-front.
    final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_Channels.orderProgress);
    await androidPlugin?.createNotificationChannel(_Channels.general);

    const initializationSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _localNotifications.initialize(initializationSettings);

    // 2. Request Permission.
    try {
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint('[NOTIF] Permission Status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized) {
        final token = await messaging.getToken();
        _lastToken = token;
        if (token != null) {
          debugPrint('[NOTIF] Got Token: ${token.substring(0, 10)}...');
          _registerToken(token);
        }
      }
    } catch (e) {
      debugPrint('[NOTIF] Error during initialization: $e');
    }

    // 3. Token refresh.
    messaging.onTokenRefresh.listen((token) {
      _lastToken = token;
      _registerToken(token);
    });

    // 4. Auth state listener — register on login, unregister on logout.
    _ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      final wasIn = previous?.user != null;
      final isIn = next.user != null;
      if (!wasIn && isIn) {
        debugPrint('[NOTIF] User logged in — registering...');
        messaging.getToken().then((token) {
          if (token != null) {
            _lastToken = token;
            _registerToken(token);
          }
        });
      } else if (wasIn && !isIn) {
        debugPrint('[NOTIF] User logged out — unregistering...');
        _unregisterToken();
      }
    });

    // 5. Foreground messages.
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  // ── Foreground rendering ────────────────────────────────────────────────

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[NOTIF] Foreground message: ${message.notification?.title}');
    _ref.read(notificationsProvider.notifier).load();

    final data = message.data;
    final notification = message.notification;
    if (notification == null) {
      if (_looksLikeOrderUpdate(data)) {
        _showOrderProgress(
          title: (data['title'] ?? 'Order update') as String,
          body: (data['body'] ?? '') as String,
          data: data,
        );
      }
      return;
    }

    final title = notification.title ?? '';
    final body = notification.body ?? '';

    if (_looksLikeOrderUpdate(data)) {
      _showOrderProgress(title: title, body: body, data: data);
    } else {
      _showGeneral(title: title, body: body);
    }
  }

  bool _looksLikeOrderUpdate(Map<String, dynamic> data) {
    final type = (data['type'] ?? '').toString();
    return type == 'NEW_ORDER' ||
        type == 'ORDER_STATUS_UPDATE' ||
        type == 'ETA_UPDATE' ||
        type == 'ORDER_CANCELLED_ADMIN' ||
        type == 'ORDER_EDIT';
  }

  Future<void> _showOrderProgress({
    required String title,
    required String body,
    required Map<String, dynamic> data,
  }) async {
    final orderId = (data['order_id'] ?? '').toString();
    if (orderId.isEmpty) {
      await _showGeneral(title: title, body: body);
      return;
    }

    final status = (data['status'] ?? '').toString().toUpperCase();
    final isTerminal = (data['is_terminal'] ?? '').toString() == 'true' ||
        status == 'COMPLETED' ||
        status == 'DELIVERED' ||
        status == 'CANCELLED' ||
        status == 'REJECTED';

    final notificationId = _orderNotificationId(orderId);

    if (isTerminal) {
      await _localNotifications.cancel(notificationId);
    }

    final big = BigTextStyleInformation(
      sanitizeNotificationOrderIds(body),
      contentTitle: sanitizeNotificationOrderIds(title),
    );

    final progress = _progressForStatus(status);

    final android = AndroidNotificationDetails(
      _Channels.orderProgress.id,
      _Channels.orderProgress.name,
      channelDescription: _Channels.orderProgress.description,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.progress,
      ongoing: !isTerminal,
      autoCancel: isTerminal,
      onlyAlertOnce: true,
      tag: 'order:$orderId',
      styleInformation: big,
      showProgress: progress != null,
      maxProgress: 100,
      progress: progress ?? 0,
      indeterminate: false,
    );

    await _localNotifications.show(
      notificationId,
      sanitizeNotificationOrderIds(title),
      sanitizeNotificationOrderIds(body),
      NotificationDetails(android: android),
      payload: orderId,
    );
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
      sanitizeNotificationOrderIds(title),
      sanitizeNotificationOrderIds(body),
      NotificationDetails(android: android),
    );
  }

  int _orderNotificationId(String orderId) {
    var hash = 0;
    for (final code in orderId.codeUnits) {
      hash = 0x1fffffff & (hash * 31 + code);
    }
    return hash == 0 ? 1 : hash;
  }

  int? _progressForStatus(String status) {
    switch (status) {
      case 'PLACED':
        return 10;
      case 'ACCEPTED':
        return 30;
      case 'PREPARING':
        return 60;
      case 'READY':
        return 85;
      case 'PICKED_UP':
      case 'OUT_FOR_DELIVERY':
        return 95;
      case 'COMPLETED':
      case 'DELIVERED':
        return 100;
      default:
        return null;
    }
  }

  // ── Registration ────────────────────────────────────────────────────────

  Future<void> _registerToken(String token) async {
    final authState = _ref.read(authNotifierProvider);
    if (authState.user == null) {
      debugPrint('[NOTIF] Registration skipped: no user session');
      return;
    }

    final platform = kIsWeb
        ? 'WEB'
        : (defaultTargetPlatform == TargetPlatform.android ? 'ANDROID' : 'IOS');

    debugPrint('[NOTIF] Registering token as USER...');
    try {
      await _apiClient.post('/notifications/register-device', data: {
        'fcm_token': token,
        'platform': platform,
        'app_type': 'USER',
      });
      debugPrint('[NOTIF] Token registered (USER)');
    } catch (e) {
      debugPrint('[NOTIF] Register failed: $e');
    }
  }

  Future<void> _unregisterToken() async {
    final token = _lastToken;
    if (token == null) return;
    try {
      await _apiClient.dio.delete('/notifications/register-device', data: {'fcm_token': token});
      debugPrint('[NOTIF] Unregistered USER token');
    } catch (e) {
      debugPrint('[NOTIF] Unregister failed: $e');
    }
  }
}

