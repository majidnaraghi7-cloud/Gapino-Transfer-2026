import 'package:supabase_flutter/supabase_flutter.dart';

/// Centralized, build-time Supabase configuration.
///
/// Supply values with:
/// --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co
/// --dart-define=SUPABASE_PUBLISHABLE_KEY=<publishable-key>
class SupabaseBootstrap {
  SupabaseBootstrap._();

  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String publishableKey =
      String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

  static bool _initialized = false;

  static bool get isConfigured =>
      url.startsWith('https://') && publishableKey.isNotEmpty;

  static bool get isInitialized => _initialized;

  static Future<void> initializeIfConfigured() async {
    if (!isConfigured) return;

    await Supabase.initialize(
      url: url,
      publishableKey: publishableKey,
    );
    _initialized = true;
  }

  static SupabaseClient get client {
    if (!_initialized) {
      throw StateError(
        'Supabase is not configured. Provide SUPABASE_URL and '
        'SUPABASE_PUBLISHABLE_KEY at build time.',
      );
    }
    return Supabase.instance.client;
  }
}
