import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Text-first social feed. PostgreSQL RLS controls post visibility and writes.
class SupabaseFeedService {
  SupabaseFeedService._();

  static final SupabaseFeedService instance = SupabaseFeedService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw StateError('برای استفاده از خوراک اجتماعی ابتدا وارد حساب شوید.');
    }
    return id;
  }

  void _requireSameAccount(String expectedUserId) {
    if (_client.auth.currentUser?.id != expectedUserId) {
      throw StateError('حساب کاربری هنگام انجام عملیات تغییر کرده است.');
    }
  }

  Future<List<Map<String, dynamic>>> listFeedPosts({int limit = 50}) async {
    final ownerId = _userId;
    final rows = await _client
        .from('posts')
        .select(
          'id, author_id, page_id, body, visibility, comments_enabled, created_at, '
          'profiles!posts_author_id_fkey(display_name, username), '
          'post_likes(user_id)',
        )
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> createTextPost({
    required String body,
    required String visibility,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if (text.isEmpty || text.length > 4000) {
      throw const FormatException('متن نوشته باید بین ۱ تا ۴۰۰۰ نویسه باشد.');
    }
    if (visibility != 'public' && visibility != 'followers') {
      throw const FormatException('مخاطبان نوشته معتبر نیستند.');
    }
    await _client.from('posts').insert({
      'author_id': ownerId,
      'body': text,
      'visibility': visibility,
      'comments_enabled': false,
    });
    _requireSameAccount(ownerId);
  }

  Future<void> toggleLike(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه نوشته معتبر نیست.');
    }
    final existing = await _client
        .from('post_likes')
        .select('post_id')
        .eq('post_id', id)
        .eq('user_id', ownerId)
        .maybeSingle();
    _requireSameAccount(ownerId);
    if (existing == null) {
      await _client.from('post_likes').insert({
        'post_id': id,
        'user_id': ownerId,
      });
    } else {
      await _client
          .from('post_likes')
          .delete()
          .eq('post_id', id)
          .eq('user_id', ownerId);
    }
    _requireSameAccount(ownerId);
  }

  Future<void> deleteMyPost(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه نوشته معتبر نیست.');
    }
    await _client
        .from('posts')
        .delete()
        .eq('id', id)
        .eq('author_id', ownerId);
    _requireSameAccount(ownerId);
  }
}
