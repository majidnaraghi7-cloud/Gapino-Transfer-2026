import 'package:supabase_flutter/supabase_flutter.dart';

class GapinoBackend {
  GapinoBackend._();
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://jibcjtvvzkixdcxzpzkm.supabase.co');
  static const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY', defaultValue: 'sb_publishable_6U7i_cf8mfrQci5aPQA0Yg_2M2gjU67');
  static bool _initialized = false;
  static String? _error;
  static bool get isInitialized => _initialized;
  static String? get initializationError => _error;

  static Future<void> initialize() async {
    if (_initialized) return;
    if (!supabaseUrl.startsWith('https://') || !publishableKey.startsWith('sb_publishable_')) {
      _error = 'تنظیمات اتصال گپینو کامل نیست.';
      return;
    }
    try {
      await Supabase.initialize(url: supabaseUrl, publishableKey: publishableKey);
      _initialized = true;
      _error = null;
    } catch (error) {
      _error = error.toString();
    }
  }

  static SupabaseClient get client {
    if (!_initialized) throw StateError(_error ?? 'Supabase هنوز راه‌اندازی نشده است.');
    return Supabase.instance.client;
  }

  static User? get currentUser => _initialized ? Supabase.instance.client.auth.currentUser : null;
}
