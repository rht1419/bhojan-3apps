import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app/router.dart';
import 'core/config/app_config.dart';
import 'core/config/app_env_loader.dart';
import 'core/theme/app_theme.dart';
import 'core/services/notification_service.dart';
import 'features/notifications/providers/push_bootstrap_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadAppEnv();

  // Initialize Firebase
  try {
    if (kIsWeb) {
      // On Web, options are required. If you have them, pass them here.
      // Otherwise, we skip to avoid crashing the app.
      debugPrint('[FIREBASE] Web detected. Skipping default init without options.');
    } else {
      await Firebase.initializeApp();
      AppConfig.firebaseInitialized = true;
    }
  } catch (e) {
    debugPrint('Failed to initialize Firebase: $e');
  }

  if (!AppConfig.useMockServices &&
      AppConfig.supabaseUrl.isNotEmpty &&
      AppConfig.supabaseAnonKey.isNotEmpty) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
    AppConfig.supabaseClientInitialized = true;
  }

  runApp(const ProviderScope(child: BhojanApp()));
}

class BhojanApp extends ConsumerStatefulWidget {
  const BhojanApp({super.key});

  @override
  ConsumerState<BhojanApp> createState() => _BhojanAppState();
}

class _BhojanAppState extends ConsumerState<BhojanApp> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (AppConfig.firebaseInitialized) {
        ref.read(notificationServiceProvider).initialize();
      } else {
        debugPrint(
          '[NOTIF] Skipped NotificationService.initialize — add FlutterFire web options to enable FCM on web.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(pushBootstrapProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Bhojan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
