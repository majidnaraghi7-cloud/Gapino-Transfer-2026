import 'package:supabase_flutter/supabase_flutter.dart';
import 'gapino_backend.dart';

class StoryService {
  StoryService._();
  static final instance = StoryService._();
  SupabaseClient get _client => GapinoBackend.client;
  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('برای استفاده از استوری ابتدا وارد شوید.');
    return id;
  }

  Future<List<Map<String, dynamic>>> feed({int limit = 100}) async {
    final rows = await _client.from('stories').select('id,author_id,body,media_path,visibility,expires_at,created_at,author:profiles!stories_author_id_fkey(display_name,username)')
        .gt('expires_at', DateTime.now().toUtc().toIso8601String())
        .order('created_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<String> createStory({required String body, String? mediaPath, String visibility = 'public', Duration lifetime = const Duration(hours: 24)}) async {
    if (!const {'public', 'followers'}.contains(visibility)) throw const FormatException('محدوده نمایش استوری معتبر نیست.');
    if (body.trim().isEmpty && (mediaPath == null || mediaPath.isEmpty)) throw const FormatException('استوری باید متن یا تصویر داشته باشد.');
    final hours = lifetime.inHours.clamp(1, 168).toInt();
    final row = await _client.from('stories').insert({
      'author_id': _userId, 'body': body.trim(), 'media_path': mediaPath, 'visibility': visibility,
      'expires_at': DateTime.now().toUtc().add(Duration(hours: hours)).toIso8601String(),
    }).select('id').single();
    return row['id'].toString();
  }

  Future<void> deleteStory(String storyId) async {
    await _client.from('stories').delete().eq('id', storyId).eq('author_id', _userId);
  }
}
