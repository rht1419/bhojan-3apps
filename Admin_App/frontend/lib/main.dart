import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app/router.dart';
import 'core/config/app_config.dart';
import 'core/config/app_env_loader.dart';
import 'core/theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadAppEnv();

  // Initialize Firebase
  try {
    if (kIsWeb) {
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

  runApp(const ProviderScope(child: AdminApp()));
}

class AdminApp extends ConsumerWidget {
  const AdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Bhojan Admin',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}



