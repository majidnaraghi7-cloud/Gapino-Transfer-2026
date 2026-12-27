import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Server-authorized channel and story access.
/// All authorization is enforced by PostgreSQL RLS and ownership triggers.
class SupabaseSocialContentService {
  SupabaseSocialContentService._();
  static final SupabaseSocialContentService instance =
      SupabaseSocialContentService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) {
      throw StateError('برای استفاده از این بخش ابتدا وارد حساب شوید.');
    }
    return id;
  }

  void _requireSameAccount(String expected) {
    if (_client.auth.currentUser?.id != expected) {
      throw StateError('حساب کاربری هنگام انجام عملیات تغییر کرده است.');
    }
  }

  Future<List<Map<String, dynamic>>> listChannels() async {
    final ownerId = _userId;
    final rows = await _client
        .from('channels')
        .select(
          'id, owner_id, name, slug, description, avatar_path, visibility, '
          'created_at, updated_at',
        )
        .order('updated_at', ascending: false)
        .limit(100);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> createChannel({
    required String name,
    required String slug,
    required String description,
    required String visibility,
  }) async {
    final ownerId = _userId;
    final safeName = name.trim();
    final safeSlug = slug.trim().toLowerCase();
    final safeDescription = description.trim();
    if (safeName.length < 2 || safeName.length > 80) {
      throw const FormatException('نام کانال باید بین ۲ تا ۸۰ نویسه باشد.');
    }
    if (!RegExp(r'^[a-z0-9_]{3,32}).hasMatch(safeSlug)) {
      throw const FormatException(
        'شناسه کانال باید ۳ تا ۳۲ نویسه و شامل حروف انگلیسی کوچک، عدد یا زیرخط باشد.',
      );
    }
    if (safeDescription.length > 1000) {
      throw const FormatException('توضیحات کانال حداکثر ۱۰۰۰ نویسه است.');
    }
    if (visibility != 'public' && visibility != 'private') {
      throw const FormatException('نوع دسترسی کانال معتبر نیست.');
    }
    final row = await _client.from('channels').insert({
      'owner_id': ownerId,
      'name': safeName,
      'slug': safeSlug,
      'description': safeDescription,
      'visibility': visibility,
    }).select(
      'id, owner_id, name, slug, description, visibility, created_at',
    ).single();
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>?> myChannelMembership(String channelId) async {
    final ownerId = _userId;
    final row = await _client
        .from('channel_members')
        .select('role, status')
        .eq('channel_id', channelId)
        .eq('user_id', ownerId)
        .maybeSingle();
    _requireSameAccount(ownerId);
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<void> acceptChannelInvitation(String channelId) async {
    final ownerId = _userId;
    final rows = await _client
        .from('channel_members')
        .update({'status': 'active'})
        .eq('channel_id', channelId)
        .eq('user_id', ownerId)
        .eq('status', 'invited')
        .select('channel_id');
    _requireSameAccount(ownerId);
    if (rows.isEmpty) {
      throw StateError('دعوت فعال و معتبری برای این کانال پیدا نشد.');
    }
  }

  Future<void> inviteChannelMemberByUsername(
    String channelId,
    String username,
  ) async {
    final ownerId = _userId;
    final handle = username.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(handle)) {
      throw const FormatException('نام کاربری معتبر نیست.');
    }
    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('username', handle)
        .eq('visibility', 'public')
        .eq('discoverable_by_username', true)
        .maybeSingle();
    _requireSameAccount(ownerId);
    final targetId = profile?['id']?.toString() ?? '';
    if (targetId.isEmpty || targetId == ownerId) {
      throw const FormatException('کاربر قابل دعوت پیدا نشد.');
    }
    await _client.from('channel_members').insert({
      'channel_id': channelId,
      'user_id': targetId,
      'role': 'subscriber',
      'status': 'invited',
    });
    _requireSameAccount(ownerId);
  }

  Future<void> joinPublicChannel(String channelId) async {
    final ownerId = _userId;
    final id = channelId.trim();
    if (id.isEmpty) throw const FormatException('شناسه کانال معتبر نیست.');
    await _client.from('channel_members').insert({
      'channel_id': id,
      'user_id': ownerId,
      'role': 'subscriber',
      'status': 'active',
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listChannelPosts(
    String channelId,
  ) async {
    final ownerId = _userId;
    final rows = await _client
        .from('channel_posts')
        .select('id, channel_id, author_id, body, media_path, created_at')
        .eq('channel_id', channelId)
        .order('created_at', ascending: false)
        .limit(50);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> publishChannelPost({
    required String channelId,
    required String body,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if (text.isEmpty || text.length > 4000) {
      throw const FormatException('متن پیام کانال باید بین ۱ تا ۴۰۰۰ نویسه باشد.');
    }
    await _client.from('channel_posts').insert({
      'channel_id': channelId,
      'author_id': ownerId,
      'body': text,
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listActiveStories() async {
    final ownerId = _userId;
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('stories')
        .select('id, author_id, body, media_path, visibility, expires_at, created_at')
        .gt('expires_at', now)
        .order('created_at', ascending: false)
        .limit(100);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> createTextStory({
    required String body,
    required String visibility,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if (text.isEmpty || text.length > 500) {
      throw const FormatException('متن استوری باید بین ۱ تا ۵۰۰ نویسه باشد.');
    }
    if (visibility != 'public' && visibility != 'followers') {
      throw const FormatException('مخاطبان استوری معتبر نیستند.');
    }
    final expiresAt = DateTime.now().toUtc().add(
      const Duration(hours: 24),
    ).toIso8601String();
    await _client.from('stories').insert({
      'author_id': ownerId,
      'body': text,
      'visibility': visibility,
      'expires_at': expiresAt,
    });
    _requireSameAccount(ownerId);
  }

  Future<void> deleteStory(String storyId) async {
    final ownerId = _userId;
    await _client
        .from('stories')
        .delete()
        .eq('id', storyId)
        .eq('author_id', ownerId);
    _requireSameAccount(ownerId);
  }
}
).hasMatch(safeSlug)) {
      throw const FormatException(
        'شناسه کانال باید ۳ تا ۴۰ نویسه و شامل حروف انگلیسی، عدد، خط تیره یا زیرخط باشد.',
      );
    }
    if (safeDescription.length > 1000) {
      throw const FormatException('توضیحات کانال حداکثر ۱۰۰۰ نویسه است.');
    }
    if (visibility != 'public' && visibility != 'private') {
      throw const FormatException('نوع دسترسی کانال معتبر نیست.');
    }
    final row = await _client.from('channels').insert({
      'owner_id': ownerId,
      'name': safeName,
      'slug': safeSlug,
      'description': safeDescription,
      'visibility': visibility,
    }).select(
      'id, owner_id, name, slug, description, visibility, created_at',
    ).single();
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(row);
  }

  Future<String?> myChannelRole(String channelId) async {
    final ownerId = _userId;
    final row = await _client
        .from('channel_members')
        .select('role, status')
        .eq('channel_id', channelId)
        .eq('user_id', ownerId)
        .maybeSingle();
    _requireSameAccount(ownerId);
    if (row == null || row['status'] != 'active') return null;
    return row['role']?.toString();
  }

  Future<void> joinPublicChannel(String channelId) async {
    final ownerId = _userId;
    final id = channelId.trim();
    if (id.isEmpty) throw const FormatException('شناسه کانال معتبر نیست.');
    await _client.from('channel_members').insert({
      'channel_id': id,
      'user_id': ownerId,
      'role': 'subscriber',
      'status': 'active',
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listChannelPosts(
    String channelId,
  ) async {
    final ownerId = _userId;
    final rows = await _client
        .from('channel_posts')
        .select('id, channel_id, author_id, body, media_path, created_at')
        .eq('channel_id', channelId)
        .order('created_at', ascending: false)
        .limit(50);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> publishChannelPost({
    required String channelId,
    required String body,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if (text.isEmpty || text.length > 4000) {
      throw const FormatException('متن پیام کانال باید بین ۱ تا ۴۰۰۰ نویسه باشد.');
    }
    await _client.from('channel_posts').insert({
      'channel_id': channelId,
      'author_id': ownerId,
      'body': text,
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listActiveStories() async {
    final ownerId = _userId;
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('stories')
        .select('id, author_id, body, media_path, visibility, expires_at, created_at')
        .gt('expires_at', now)
        .order('created_at', ascending: false)
        .limit(100);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> createTextStory({
    required String body,
    required String visibility,
  }) async {
    final ownerId = _userId;
    final text = body.trim();
    if (text.isEmpty || text.length > 500) {
      throw const FormatException('متن استوری باید بین ۱ تا ۵۰۰ نویسه باشد.');
    }
    if (visibility != 'public' && visibility != 'followers') {
      throw const FormatException('مخاطبان استوری معتبر نیستند.');
    }
    final expiresAt = DateTime.now().toUtc().add(
      const Duration(hours: 24),
    ).toIso8601String();
    await _client.from('stories').insert({
      'author_id': ownerId,
      'body': text,
      'visibility': visibility,
      'expires_at': expiresAt,
    });
    _requireSameAccount(ownerId);
  }

  Future<void> deleteStory(String storyId) async {
    final ownerId = _userId;
    await _client
        .from('stories')
        .delete()
        .eq('id', storyId)
        .eq('author_id', ownerId);
    _requireSameAccount(ownerId);
  }
}
