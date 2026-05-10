import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../auth/providers/auth_provider.dart';
import '../../../vendor_app/auth/providers/vendor_auth_provider.dart';
import '../services/notification_service.dart';

final pushBootstrapProvider = Provider<void>((ref) {
  final bootstrap = _PushBootstrap(ref);
  bootstrap.start();
  ref.onDispose(bootstrap.dispose);
});

class _PushBootstrap {
  _PushBootstrap(this._ref);

  final Ref _ref;
  bool _started = false;
  bool _firebaseReady = false;
  bool _permissionsAsked = false;

  void start() {
    if (_started) return;
    _started = true;
    _ref.listen<AuthState>(authNotifierProvider, (prev, next) async {
      if (next.status == AuthStatus.authenticated) {
        await _ensureRegistered();
      }
    });
    _ref.listen<VendorAuthState>(vendorAuthNotifierProvider, (prev, next) async {
      if (next.status == VendorAuthStatus.authenticated) {
        await _ensureRegistered();
      }
    });

    final auth = _ref.read(authNotifierProvider);
    if (auth.status == AuthStatus.authenticated) {
      _ensureRegistered();
    }
    final vendorAuth = _ref.read(vendorAuthNotifierProvider);
    if (vendorAuth.status == VendorAuthStatus.authenticated) {
      _ensureRegistered();
    }
  }

  Future<void> _ensureRegistered() async {
    final ready = await _initFirebaseMessaging();
    if (!ready) return;

    final messaging = FirebaseMessaging.instance;
    if (!_permissionsAsked) {
      _permissionsAsked = true;
      try {
        await messaging.requestPermission();
      } catch (_) {
        // Best effort only.
      }
    }

    Future<void> sendToken(String token) async {
      if (token.isEmpty) return;
      try {
        await _ref.read(notificationServiceProvider).registerDevice(
              fcmToken: token,
              platform: _platform(),
            );
      } catch (_) {
        // Non-blocking.
      }
    }

    try {
      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await sendToken(token);
      }
    } catch (_) {
      // Ignore token failures.
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((token) {
      sendToken(token);
    });
  }

  Future<bool> _initFirebaseMessaging() async {
    if (_firebaseReady) return true;
    if (!AppConfig.firebaseInitialized || Firebase.apps.isEmpty) {
      debugPrint(
        '[PushBootstrap] FCM skipped — Firebase not initialized (typical for Chrome/web without FlutterFire options).',
      );
      return false;
    }
    _firebaseReady = true;
    return true;
  }

  String _platform() {
    if (kIsWeb) return 'WEB';
    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return 'IOS';
      case TargetPlatform.android:
        return 'ANDROID';
      default:
        return 'WEB';
    }
  }

  void dispose() {}
}
