import 'dart:typed_data';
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

  /// Uploads an image to the private story bucket. The caller must insert a story row
  /// referencing the returned path only after the upload succeeds.
  Future<String> uploadImageBytes({
    required List<int> bytes,
    required String extension,
    required String contentType,
  }) async {
    final userId = _userId;
    final ext = extension.toLowerCase().replaceFirst('.', '');
    const allowed = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    };
    if (!allowed.containsKey(ext) || allowed[ext] != contentType.toLowerCase()) {
      throw const FormatException('فرمت تصویر استوری پشتیبانی نمی‌شود.');
    }
    if (bytes.isEmpty || bytes.length > 15 * 1024 * 1024) {
      throw const FormatException('حجم تصویر باید بیشتر از صفر و حداکثر ۱۵ مگابایت باشد.');
    }
    final path = '$userId/story_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('story-media').uploadBinary(
      path,
      Uint8List.fromList(bytes),
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return path;
  }

  /// Returns a short-lived URL. The bucket remains private; visibility is checked
  /// by the storage SELECT policy rather than exposing a public bucket URL.
  Future<String> signedMediaUrl(String path, {int expiresInSeconds = 900}) async {
    _userId;
    final segments = path.split('/');
    if (path.isEmpty ||
        path.startsWith('/') ||
        path.contains('..') ||
        segments.length < 2 ||
        segments.any((segment) => segment.isEmpty)) {
      throw const FormatException('مسیر رسانه معتبر نیست.');
    }
    // The private bucket's SELECT policy decides whether this viewer may
    // access the story media; do not restrict reads to the uploader's own ID.
    return _client.storage.from('story-media').createSignedUrl(
      path,
      expiresInSeconds.clamp(60, 3600).toInt(),
    );
  }

  Future<void> deleteUploadedImage(String path) async {
    final userId = _userId;
    if (!path.startsWith('$userId/') || path.contains('..')) {
      throw const FormatException('مسیر رسانه معتبر نیست.');
    }
    await _client.storage.from('story-media').remove([path]);
  }

  Future<void> deleteStory(String storyId) async {
    await _client.from('stories').delete().eq('id', storyId).eq('author_id', _userId);
  }
}
