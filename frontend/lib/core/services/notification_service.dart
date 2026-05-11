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

/// Channel IDs — kept as constants so the same names are used everywhere
/// (client side `createNotificationChannel`, foreground `show`, and the FCM
/// payload's `android.notification.channel_id`).
class _Channels {
  /// Sticky / evolving order progress notifications (PLACED → ACCEPTED →
  /// PREPARING → READY → COMPLETED). Configured with max importance so the
  /// system surface bar shows them at the top, matching Swiggy / Zomato.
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

/// Which app shell is currently driving FCM registration.
///
/// The Bhojan binary hosts both the consumer and the vendor shells. The same
/// device-FCM token can only "belong" to one of them at a time on the server,
/// so we tag every register / unregister call with the shell making it.
enum PushAppShell { consumer, vendor }

class NotificationService {
  final ApiClient _apiClient;
  final Ref _ref;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();

  /// Last FCM token the OS gave us — kept so we can call DELETE on logout
  /// without re-fetching from Firebase (which can be slow / fail offline).
  String? _lastToken;

  /// Which shell currently owns the device on the server. Used to send the
  /// matching unregister request on logout.
  PushAppShell? _currentShell;

  NotificationService(this._apiClient, this._ref);

  /// FCM is unavailable when [Firebase.initializeApp] was not run (e.g.
  /// `flutter run -d chrome` without `firebase_options.dart`).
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
        'FlutterFire options are configured. In-app notification list & preferences still work.',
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
          _registerForActiveShell(token);
        }
      }
    } catch (e) {
      debugPrint('[NOTIF] Error during initialization: $e');
    }

    // 3. Token refresh — re-register for whichever shell is currently active.
    messaging.onTokenRefresh.listen((token) {
      _lastToken = token;
      _registerForActiveShell(token);
    });

    // 4. Auth state listeners — keep the server's idea of which user owns
    //    this device in sync with the shell the user just entered or left.
    _ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      final wasIn = previous?.user != null;
      final isIn = next.user != null;
      if (!wasIn && isIn) {
        debugPrint('[NOTIF] Consumer logged in — registering as USER');
        _registerForShell(PushAppShell.consumer);
      } else if (wasIn && !isIn) {
        debugPrint('[NOTIF] Consumer logged out — unregistering USER token');
        _unregisterShell(PushAppShell.consumer);
      }
    });
    _ref.listen<VendorAuthState>(vendorAuthNotifierProvider, (previous, next) {
      final wasIn = previous?.status == VendorAuthStatus.authenticated;
      final isIn = next.status == VendorAuthStatus.authenticated;
      if (!wasIn && isIn) {
        debugPrint('[NOTIF] Vendor logged in — registering as VENDOR');
        _registerForShell(PushAppShell.vendor);
      } else if (wasIn && !isIn) {
        debugPrint('[NOTIF] Vendor logged out — unregistering VENDOR token');
        _unregisterShell(PushAppShell.vendor);
      }
    });

    // 5. Foreground messages — show a sticky / evolving local notification
    //    for order events and a normal one for everything else.
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
  }

  // ── Foreground rendering ────────────────────────────────────────────────

  void _handleForegroundMessage(RemoteMessage message) {
    debugPrint('[NOTIF] Foreground message: ${message.notification?.title}');

    // Always pull the in-app inbox so the bell badge stays in sync.
    _ref.read(notificationsProvider.notifier).load();

    final data = message.data;
    final notification = message.notification;
    if (notification == null) {
      // Data-only payload — still try to render it if it's an order update.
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

  /// Build a Swiggy/Zomato-style sticky order notification.
  ///
  /// All updates about the same order share the same `notificationId` (a
  /// stable hash of the order id), so the OS keeps replacing the same row
  /// in the shade instead of stacking a new one per status. Active statuses
  /// are marked `ongoing` so the user can't accidentally swipe them away.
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

    // Terminal: drop the sticky and show a final, dismissible summary.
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

  /// Stable, positive 31-bit int derived from the order id.
  int _orderNotificationId(String orderId) {
    var hash = 0;
    for (final code in orderId.codeUnits) {
      hash = 0x1fffffff & (hash * 31 + code);
    }
    // Reserve 0 for "fallback" notifications so it never collides with one.
    return hash == 0 ? 1 : hash;
  }

  /// Maps a status to a rough progress percentage so the sticky notification
  /// shows a Zomato-style progress bar. Returns null when there's nothing
  /// useful to show (e.g. ETA_UPDATE or terminal states).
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

  /// Re-register based on whichever shell is currently authenticated.
  ///
  /// If both are authenticated we prefer the consumer shell because that's
  /// the one the bottom bar / home screen actually shows by default — vendor
  /// session is treated as a secondary role on the same device.
  void _registerForActiveShell(String token) {
    final vendorState = _ref.read(vendorAuthNotifierProvider);
    final authState = _ref.read(authNotifierProvider);
    final isVendor = vendorState.status == VendorAuthStatus.authenticated;
    final isConsumer = authState.user != null;

    if (!isVendor && !isConsumer) {
      debugPrint('[NOTIF] Registration skipped: no session');
      return;
    }
    // Consumer takes precedence — see docstring above.
    _registerToken(
      token,
      shell: isConsumer ? PushAppShell.consumer : PushAppShell.vendor,
    );
  }

  /// Public helper for callers that already know which shell they're acting
  /// on (e.g. `authNotifierProvider` listener). Re-uses [_lastToken] if FCM
  /// hasn't given us a fresh one yet.
  Future<void> _registerForShell(PushAppShell shell) async {
    final messaging = _messagingOrNull();
    if (messaging == null) return;

    final token = _lastToken ?? await messaging.getToken();
    if (token == null) return;
    _lastToken = token;
    await _registerToken(token, shell: shell);
  }

  Future<void> _registerToken(String token, {required PushAppShell shell}) async {
    final platform = kIsWeb
        ? 'WEB'
        : (defaultTargetPlatform == TargetPlatform.android ? 'ANDROID' : 'IOS');
    final path = shell == PushAppShell.vendor
        ? '/vendor/notifications/register-device'
        : '/notifications/register-device';
    final appType = shell == PushAppShell.vendor ? 'VENDOR' : 'USER';

    debugPrint('[NOTIF] Registering token as $appType...');
    try {
      await _apiClient.post(path, data: {
        'fcm_token': token,
        'platform': platform,
        'app_type': appType,
      });
      _currentShell = shell;
      debugPrint('[NOTIF] Token registered ($appType)');
    } catch (e) {
      debugPrint('[NOTIF] Register failed: $e');
    }
  }

  /// Tell the backend to drop this device's claim for the given shell so
  /// pushes addressed to the previous user no longer ring it.
  Future<void> _unregisterShell(PushAppShell shell) async {
    final token = _lastToken;
    if (token == null) return;
    final path = shell == PushAppShell.vendor
        ? '/vendor/notifications/register-device'
        : '/notifications/register-device';
    try {
      await _apiClient.dio.delete(path, data: {'fcm_token': token});
      if (_currentShell == shell) _currentShell = null;
      debugPrint('[NOTIF] Unregistered token for $shell');
    } catch (e) {
      // Non-fatal — most often hit when the session is already expired on
      // the server (which will have rejected our 401'd DELETE), in which
      // case the backend rotation will eventually evict the row anyway.
      debugPrint('[NOTIF] Unregister failed: $e');
    }
  }

  /// Public hook for logout flows that want to be sure the device is detached
  /// before clearing local credentials.
  Future<void> unregisterCurrentDevice({required PushAppShell shell}) =>
      _unregisterShell(shell);
}
