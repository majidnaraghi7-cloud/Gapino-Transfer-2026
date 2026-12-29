import 'package:supabase_flutter/supabase_flutter.dart';
import 'gapino_backend.dart';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();
  SupabaseClient get _client => GapinoBackend.client;
  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('برای مشاهده اعلان‌ها ابتدا وارد شوید.');
    return id;
  }

  Future<List<Map<String, dynamic>>> inbox({int limit = 50}) async {
    final rows = await _client.from('notifications').select().eq('user_id', _userId)
        .order('created_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> markRead(String notificationId) async {
    final updated = await _client.from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId)
        .eq('user_id', _userId)
        .select('id,read_at')
        .maybeSingle();
    if (updated == null || updated['read_at'] == null) {
      throw StateError('وضعیت اعلان ثبت نشد؛ ممکن است اعلان در دسترس حساب شما نباشد.');
    }
  }

  Future<void> registerDeviceToken(String token, {String platform = 'android'}) async {
    await _client.rpc('register_gapino_push_token', params: {'p_token': token, 'p_platform': platform});
  }

  Future<void> unregisterDeviceToken(String token) async {
    await _client.rpc('unregister_gapino_push_token', params: {'p_token': token});
  }
}
