import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Loads env values with this precedence:
/// 1) `assets/app.env` (local overrides, if present)
/// 2) `assets/app.env.example` (checked-in defaults)
/// 3) `--dart-define` overrides (highest precedence)
Future<void> loadAppEnv() async {
  const dartSupabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  const dartSupabaseAnon =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
  const dartApiBase = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  const dartAutoRejectMins =
      String.fromEnvironment('ORDER_AUTO_REJECT_MINUTES', defaultValue: '');

  final mergeWith = <String, String>{};
  if (dartSupabaseUrl.isNotEmpty) mergeWith['SUPABASE_URL'] = dartSupabaseUrl;
  if (dartSupabaseAnon.isNotEmpty) {
    mergeWith['SUPABASE_ANON_KEY'] = dartSupabaseAnon;
  }
  if (dartApiBase.isNotEmpty) mergeWith['API_BASE_URL'] = dartApiBase;
  if (dartAutoRejectMins.isNotEmpty) {
    mergeWith['ORDER_AUTO_REJECT_MINUTES'] = dartAutoRejectMins;
  }

  try {
    await dotenv.load(
      fileName: 'assets/app.env',
      mergeWith: mergeWith,
      isOptional: false,
    );
    return;
  } catch (_) {
    // Fallback to checked-in defaults when local env is unavailable.
  }

  await dotenv.load(
    fileName: 'assets/app.env.example',
    mergeWith: mergeWith,
    isOptional: false,
  );
}




