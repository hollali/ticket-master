/// Build-time configuration.
///
/// Values are supplied with `--dart-define` (or `--dart-define-from-file`),
/// so secrets/endpoints never live in source control. See README for usage.
class Env {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool get isConfigured => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;
}
