import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_media_service.dart';

import 'supabase_bootstrap.dart';

/// Profile, notification and user-report access under the project's RLS rules.
class SupabaseAccountService {
  SupabaseAccountService._();
  static final SupabaseAccountService instance = SupabaseAccountService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('ابتدا وارد حساب شوید.');
    return id;
  }

  Future<void> ensureProfile() async {
    await _client.from('profiles').upsert(
      {'id': _userId},
      onConflict: 'id',
      ignoreDuplicates: true,
    );
  }

  Future<Map<String, dynamic>> myProfile() async {
    final row = await _client
        .from('profiles')
        .select('id, username, display_name, bio, avatar_path, visibility, discoverable_by_username')
        .eq('id', _userId)
        .single();
    return Map<String, dynamic>.from(row);
  }

  Future<void> updateMyProfile({
    required String displayName,
    required String bio,
    String? username,
    bool? discoverableByUsername,
    String? visibility,
  }) async {
    final name = displayName.trim();
    final about = bio.trim();
    final handle = username?.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (visibility != null && !{'public', 'private'}.contains(visibility)) {
      throw const FormatException('سطح نمایش پروفایل معتبر نیست.');
    }
    if (name.isEmpty || name.length > 80 || about.length > 500) {
      throw const FormatException('نام نمایشی یا توضیحات پروفایل معتبر نیست.');
    }
    if (handle != null && handle.isNotEmpty &&
        !RegExp(r'^[a-z0-9_]{3,24}
    final patch = <String, dynamic>{
      'display_name': name,
      'bio': about,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (handle != null && handle.isNotEmpty) patch['username'] = handle;
    if (discoverableByUsername != null) {
      patch['discoverable_by_username'] = discoverableByUsername;
    }
    if (visibility != null) patch['visibility'] = visibility;
    await _client.from('profiles').update(patch).eq('id', _userId);
  }

  Future<String> updateAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final path = await SupabaseMediaService.instance.uploadAvatar(
      bytes: bytes,
      mimeType: mimeType,
    );
    await _client.from('profiles').update({
      'avatar_path': path,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', _userId);
    return path;
  }

  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    String details = '',
  }) async {
    const allowed = {'profile', 'post', 'message', 'story', 'group', 'page'};
    final type = targetType.trim();
    final why = reason.trim();
    if (!allowed.contains(type) || why.isEmpty || why.length > 120 ||
        details.trim().length > 2000) {
      throw const FormatException('اطلاعات گزارش تخلف معتبر نیست.');
    }
    await _client.from('reports').insert({
      'reporter_id': _userId,
      'target_type': type,
      'target_id': targetId,
      'reason': why,
      'details': details.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> notifications({int limit = 50}) async {
    final rows = await _client
        .from('notifications')
        .select('id, actor_id, kind, title, body, target_type, target_id, read_at, created_at')
        .eq('user_id', _userId)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId)
        .eq('user_id', _userId);
  }
}
).hasMatch(handle)) {
      throw const FormatException('نام کاربری باید ۳ تا ۲۴ حرف انگلیسی، عدد یا زیرخط باشد.');
    }
    if (discoverableByUsername == true &&
        (handle == null || handle.isEmpty) &&
        (username == null || username.trim().isEmpty)) {
      throw const FormatException('برای قابل جستجو شدن، ابتدا نام کاربری تعیین کنید.');
    }
    if (discoverableByUsername == true && visibility == 'private') {
      throw const FormatException('برای جستجوی عمومی، نمایش پروفایل باید عمومی باشد.');
    }
    final patch = <String, dynamic>{
      'display_name': name,
      'bio': about,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (handle != null && handle.isNotEmpty) patch['username'] = handle;
    if (discoverableByUsername != null) {
      patch['discoverable_by_username'] = discoverableByUsername;
    }
    if (visibility != null) patch['visibility'] = visibility;
    await _client.from('profiles').update(patch).eq('id', _userId);
  }

  Future<String> updateAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final path = await SupabaseMediaService.instance.uploadAvatar(
      bytes: bytes,
      mimeType: mimeType,
    );
    await _client.from('profiles').update({
      'avatar_path': path,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', _userId);
    return path;
  }

  Future<void> submitReport({
    required String targetType,
    required String targetId,
    required String reason,
    String details = '',
  }) async {
    const allowed = {'profile', 'post', 'message', 'story', 'group', 'page'};
    final type = targetType.trim();
    final why = reason.trim();
    if (!allowed.contains(type) || why.isEmpty || why.length > 120 ||
        details.trim().length > 2000) {
      throw const FormatException('اطلاعات گزارش تخلف معتبر نیست.');
    }
    await _client.from('reports').insert({
      'reporter_id': _userId,
      'target_type': type,
      'target_id': targetId,
      'reason': why,
      'details': details.trim(),
    });
  }

  Future<List<Map<String, dynamic>>> notifications({int limit = 50}) async {
    final rows = await _client
        .from('notifications')
        .select('id, actor_id, kind, title, body, target_type, target_id, read_at, created_at')
        .eq('user_id', _userId)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId)
        .eq('user_id', _userId);
  }
}
