import 'package:flutter_dotenv/flutter_dotenv.dart';

/// App-wide configuration flags.
/// Flip [useMockServices] to false when connecting to the staging/real API.
class AppConfig {
  /// When true, Riverpod providers inject MockXxxService implementations.
  /// When false, they inject RealXxxService implementations backed by Dio.
  static const bool useMockServices = false;

  /// API base URL — `--dart-define=API_BASE_URL` wins, then [assets/app.env.example] `API_BASE_URL`, else VPS backend.
  static String get apiBaseUrl {
    const fromDart = String.fromEnvironment('API_BASE_URL', defaultValue: '');
    if (fromDart.isNotEmpty) return fromDart;
    if (dotenv.isInitialized) {
      final v = dotenv.maybeGet('API_BASE_URL')?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return 'http://13.232.126.171:3000';
  }

  /// Socket base URL — defaults to API base unless explicitly overridden.
  static String get socketBaseUrl {
    const fromDart = String.fromEnvironment('SOCKET_BASE_URL', defaultValue: '');
    if (fromDart.isNotEmpty) return fromDart;
    if (dotenv.isInitialized) {
      final v = dotenv.maybeGet('SOCKET_BASE_URL')?.trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return apiBaseUrl;
  }

  /// Supabase project URL — `--dart-define=SUPABASE_URL` wins, then [assets/app.env.example].
  static String get supabaseUrl {
    const fromDart = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
    if (fromDart.isNotEmpty) return fromDart;
    if (!dotenv.isInitialized) return '';
    return dotenv.maybeGet('SUPABASE_URL')?.trim() ?? '';
  }

  /// Supabase anon key — `--dart-define=SUPABASE_ANON_KEY` wins, then [assets/app.env.example].
  static String get supabaseAnonKey {
    const fromDart =
        String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
    if (fromDart.isNotEmpty) return fromDart;
    if (!dotenv.isInitialized) return '';
    return dotenv.maybeGet('SUPABASE_ANON_KEY')?.trim() ?? '';
  }

  /// Set to `true` in [main] after a successful [Supabase.initialize]. Enables menu OOS realtime.
  static bool supabaseClientInitialized = false;

  /// Set to `true` in [main] after a successful [Firebase.initializeApp].
  static bool firebaseInitialized = false;

  /// Menu broadcast `menu:{vendor_id}` / event `oos` (Module 2 DISC) when Supabase is ready and not in mock mode.
  static bool get supabaseRealtimeEnabled =>
      !useMockServices &&
      supabaseUrl.isNotEmpty &&
      supabaseAnonKey.isNotEmpty &&
      supabaseClientInitialized;

  /// Vendor PLACED-order auto-reject window (minutes). Keep in sync with backend `ORDER_AUTO_REJECT_MINUTES`.
  static int get orderAutoRejectMinutes {
    const fromDart =
        int.fromEnvironment('ORDER_AUTO_REJECT_MINUTES', defaultValue: 0);
    if (fromDart > 0) return fromDart;
    if (dotenv.isInitialized) {
      final raw = dotenv.maybeGet('ORDER_AUTO_REJECT_MINUTES')?.trim();
      final parsed = int.tryParse(raw ?? '');
      if (parsed != null && parsed > 0) return parsed;
    }
    return 30;
  }
}




