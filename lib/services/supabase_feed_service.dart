import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Social feed operations. PostgreSQL RLS is the authorization boundary.
class SupabaseFeedService {
  SupabaseFeedService._();
  static final SupabaseFeedService instance = SupabaseFeedService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('برای استفاده از خوراک اجتماعی ابتدا وارد حساب شوید.');
    return id;
  }

  void _requireSameAccount(String expectedUserId) {
    if (_client.auth.currentUser?.id != expectedUserId) {
      throw StateError('حساب کاربری هنگام انجام عملیات تغییر کرده است.');
    }
  }

  bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  Future<List<Map<String, dynamic>>> listFeedPosts({int limit = 50}) async {
    final ownerId = _userId;
    final rows = await _client.from('posts').select(
      'id, author_id, page_id, body, media_path, visibility, comments_enabled, created_at, '
      'profiles!posts_author_id_fkey(display_name, username, visibility), post_likes(user_id)',
    ).order('created_at', ascending: false).limit(limit.clamp(1, 100).toInt());
    _requireSameAccount(ownerId);
    final follows = await _client.from('follows').select('followed_id')
        .eq('follower_id', ownerId).eq('status', 'accepted').limit(1000);
    _requireSameAccount(ownerId);
    final followingIds = follows.map((row) => row['followed_id'].toString()).toSet();
    return rows.map((row) {
      final post = Map<String, dynamic>.from(row);
      post['is_following_author'] = followingIds.contains(post['author_id']?.toString());
      return post;
    }).toList();
  }

  Future<void> followPublicUser(String targetUserId) async {
    final ownerId = _userId;
    final targetId = targetUserId.trim();
    if (!_isUuid(targetId) || targetId == ownerId) {
      throw const FormatException('شناسه کاربر معتبر نیست.');
    }
    final profile = await _client.from('profiles').select('id, visibility')
        .eq('id', targetId).maybeSingle();
    _requireSameAccount(ownerId);
    if (profile == null || profile['visibility'] != 'public') {
      throw const FormatException('فقط حساب‌های عمومی از این بخش قابل‌دنبال‌کردن هستند.');
    }
    final existing = await _client.from('follows').select('follower_id')
        .eq('follower_id', ownerId).eq('followed_id', targetId).maybeSingle();
    _requireSameAccount(ownerId);
    if (existing == null) {
      await _client.from('follows').insert({
        'follower_id': ownerId, 'followed_id': targetId, 'status': 'accepted',
      });
    }
    _requireSameAccount(ownerId);
  }

  Future<String> requestPrivateFollowByUsername(String username) async {
    final ownerId = _userId;
    final handle = username.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,24}
    final ownerId = _userId;
    final targetId = targetUserId.trim();
    if (!_isUuid(targetId) || targetId == ownerId) {
      throw const FormatException('شناسه کاربر معتبر نیست.');
    }
    await _client.from('follows').delete()
        .eq('follower_id', ownerId).eq('followed_id', targetId);
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listIncomingFollowRequests() async {
    final ownerId = _userId;
    final rows = await _client.from('follows').select(
      'follower_id, created_at, profiles!follows_follower_id_fkey(display_name, username, avatar_path)',
    ).eq('followed_id', ownerId).eq('status', 'pending')
        .order('created_at', ascending: false).limit(100);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> respondToFollowRequest({
    required String followerId,
    required bool accept,
  }) async {
    final ownerId = _userId;
    final id = followerId.trim();
    if (!_isUuid(id) || id == ownerId) {
      throw const FormatException('شناسه درخواست دنبال‌کردن معتبر نیست.');
    }
    if (accept) {
      final rows = await _client.from('follows').update({'status': 'accepted'})
          .eq('follower_id', id).eq('followed_id', ownerId)
          .eq('status', 'pending').select('follower_id');
      _requireSameAccount(ownerId);
      if (rows.isEmpty) throw StateError('درخواست در دسترس نیست یا قبلاً رسیدگی شده است.');
    } else {
      final rows = await _client.from('follows').delete()
          .eq('follower_id', id).eq('followed_id', ownerId)
          .eq('status', 'pending').select('follower_id');
      _requireSameAccount(ownerId);
      if (rows.isEmpty) throw StateError('درخواست در دسترس نیست یا قبلاً رسیدگی شده است.');
    }
  }

  Future<void> createTextPost({
    required String body,
    required String visibility,
    String? mediaPath,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if ((text.isEmpty && (mediaPath == null || mediaPath.isEmpty)) || text.length > 4000) {
      throw const FormatException('نوشته باید متن یا رسانه داشته باشد و متن حداکثر ۴۰۰۰ نویسه باشد.');
    }
    if (visibility != 'public' && visibility != 'followers') {
      throw const FormatException('مخاطبان نوشته معتبر نیستند.');
    }
    await _client.from('posts').insert({
      'author_id': ownerId,
      'body': text,
      'media_path': mediaPath,
      'visibility': visibility,
      'comments_enabled': true,
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listPostComments(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه نوشته معتبر نیست.');
    final rows = await _client.from('post_comments').select(
      'id, post_id, author_id, body, created_at, profiles!post_comments_author_id_fkey(display_name, username)',
    ).eq('post_id', id).order('created_at', ascending: true).limit(200);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> addPostComment({required String postId, required String body}) async {
    final ownerId = _userId;
    final id = postId.trim();
    final text = body.trim();
    if (!_isUuid(id) || text.isEmpty || text.length > 2000) {
      throw const FormatException('دیدگاه باید بین ۱ تا ۲۰۰۰ نویسه باشد.');
    }
    await _client.from('post_comments').insert({
      'post_id': id, 'author_id': ownerId, 'body': text,
    });
    _requireSameAccount(ownerId);
  }

  Future<void> deleteMyPostComment(String commentId) async {
    final ownerId = _userId;
    final id = commentId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه دیدگاه معتبر نیست.');
    final rows = await _client.from('post_comments').delete()
        .eq('id', id).eq('author_id', ownerId).select('id');
    _requireSameAccount(ownerId);
    if (rows.isEmpty) throw StateError('دیدگاه حذف نشد.');
  }

  Future<void> toggleLike(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه نوشته معتبر نیست.');
    final existing = await _client.from('post_likes').select('post_id')
        .eq('post_id', id).eq('user_id', ownerId).maybeSingle();
    _requireSameAccount(ownerId);
    if (existing == null) {
      await _client.from('post_likes').insert({'post_id': id, 'user_id': ownerId});
    } else {
      await _client.from('post_likes').delete()
          .eq('post_id', id).eq('user_id', ownerId);
    }
    _requireSameAccount(ownerId);
  }

  Future<void> deleteMyPost(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه نوشته معتبر نیست.');
    await _client.from('posts').delete().eq('id', id).eq('author_id', ownerId);
    _requireSameAccount(ownerId);
  }
}
).hasMatch(handle)) {
      throw const FormatException('نام کاربری باید ۳ تا ۲۴ نویسه و شامل حروف انگلیسی، عدد یا زیرخط باشد.');
    }
    final result = await _client.rpc('request_gapino_private_follow', params: {
      'p_username': handle,
    });
    _requireSameAccount(ownerId);
    final status = result?.toString() ?? 'pending';
    if (status != 'pending' && status != 'accepted') {
      throw StateError('وضعیت درخواست دنبال‌کردن معتبر نیست.');
    }
    return status;
  }

  Future<void> unfollowUser(String targetUserId) async {
    final ownerId = _userId;
    final targetId = targetUserId.trim();
    if (!_isUuid(targetId) || targetId == ownerId) {
      throw const FormatException('شناسه کاربر معتبر نیست.');
    }
    await _client.from('follows').delete()
        .eq('follower_id', ownerId).eq('followed_id', targetId);
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listIncomingFollowRequests() async {
    final ownerId = _userId;
    final rows = await _client.from('follows').select(
      'follower_id, created_at, profiles!follows_follower_id_fkey(display_name, username, avatar_path)',
    ).eq('followed_id', ownerId).eq('status', 'pending')
        .order('created_at', ascending: false).limit(100);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> respondToFollowRequest({
    required String followerId,
    required bool accept,
  }) async {
    final ownerId = _userId;
    final id = followerId.trim();
    if (!_isUuid(id) || id == ownerId) {
      throw const FormatException('شناسه درخواست دنبال‌کردن معتبر نیست.');
    }
    if (accept) {
      final rows = await _client.from('follows').update({'status': 'accepted'})
          .eq('follower_id', id).eq('followed_id', ownerId)
          .eq('status', 'pending').select('follower_id');
      _requireSameAccount(ownerId);
      if (rows.isEmpty) throw StateError('درخواست در دسترس نیست یا قبلاً رسیدگی شده است.');
    } else {
      final rows = await _client.from('follows').delete()
          .eq('follower_id', id).eq('followed_id', ownerId)
          .eq('status', 'pending').select('follower_id');
      _requireSameAccount(ownerId);
      if (rows.isEmpty) throw StateError('درخواست در دسترس نیست یا قبلاً رسیدگی شده است.');
    }
  }

  Future<void> createTextPost({
    required String body,
    required String visibility,
    String? mediaPath,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if ((text.isEmpty && (mediaPath == null || mediaPath.isEmpty)) || text.length > 4000) {
      throw const FormatException('نوشته باید متن یا رسانه داشته باشد و متن حداکثر ۴۰۰۰ نویسه باشد.');
    }
    if (visibility != 'public' && visibility != 'followers') {
      throw const FormatException('مخاطبان نوشته معتبر نیستند.');
    }
    await _client.from('posts').insert({
      'author_id': ownerId,
      'body': text,
      'media_path': mediaPath,
      'visibility': visibility,
      'comments_enabled': true,
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listPostComments(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه نوشته معتبر نیست.');
    final rows = await _client.from('post_comments').select(
      'id, post_id, author_id, body, created_at, profiles!post_comments_author_id_fkey(display_name, username)',
    ).eq('post_id', id).order('created_at', ascending: true).limit(200);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> addPostComment({required String postId, required String body}) async {
    final ownerId = _userId;
    final id = postId.trim();
    final text = body.trim();
    if (!_isUuid(id) || text.isEmpty || text.length > 2000) {
      throw const FormatException('دیدگاه باید بین ۱ تا ۲۰۰۰ نویسه باشد.');
    }
    await _client.from('post_comments').insert({
      'post_id': id, 'author_id': ownerId, 'body': text,
    });
    _requireSameAccount(ownerId);
  }

  Future<void> deleteMyPostComment(String commentId) async {
    final ownerId = _userId;
    final id = commentId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه دیدگاه معتبر نیست.');
    final rows = await _client.from('post_comments').delete()
        .eq('id', id).eq('author_id', ownerId).select('id');
    _requireSameAccount(ownerId);
    if (rows.isEmpty) throw StateError('دیدگاه حذف نشد.');
  }

  Future<void> toggleLike(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه نوشته معتبر نیست.');
    final existing = await _client.from('post_likes').select('post_id')
        .eq('post_id', id).eq('user_id', ownerId).maybeSingle();
    _requireSameAccount(ownerId);
    if (existing == null) {
      await _client.from('post_likes').insert({'post_id': id, 'user_id': ownerId});
    } else {
      await _client.from('post_likes').delete()
          .eq('post_id', id).eq('user_id', ownerId);
    }
    _requireSameAccount(ownerId);
  }

  Future<void> deleteMyPost(String postId) async {
    final ownerId = _userId;
    final id = postId.trim();
    if (!_isUuid(id)) throw const FormatException('شناسه نوشته معتبر نیست.');
    await _client.from('posts').delete().eq('id', id).eq('author_id', ownerId);
    _requireSameAccount(ownerId);
  }
}
