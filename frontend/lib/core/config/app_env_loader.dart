import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Loads bundled [assets/app.env.example] and merges `--dart-define` overrides
/// (dart-define wins on duplicate keys). [assets/app.env] is gitignored for local
/// copies only — it is not bundled; use `--dart-define` / IDE run args for secrets.
Future<void> loadAppEnv() async {
  const dartSupabaseUrl =
      String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  const dartSupabaseAnon =
      String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
  const dartApiBase = String.fromEnvironment('API_BASE_URL', defaultValue: '');

  final mergeWith = <String, String>{};
  if (dartSupabaseUrl.isNotEmpty) mergeWith['SUPABASE_URL'] = dartSupabaseUrl;
  if (dartSupabaseAnon.isNotEmpty)
    mergeWith['SUPABASE_ANON_KEY'] = dartSupabaseAnon;
  if (dartApiBase.isNotEmpty) mergeWith['API_BASE_URL'] = dartApiBase;

  await dotenv.load(
    fileName: 'assets/app.env.example',
    mergeWith: mergeWith,
    isOptional: false,
  );
}
