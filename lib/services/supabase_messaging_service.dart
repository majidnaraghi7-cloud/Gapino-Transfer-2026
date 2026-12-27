import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Supabase-backed private messaging data access.
///
/// All reads and writes are subject to the database's conversation-membership
/// RLS policies. This class never accepts a sender id from the UI.
class SupabaseMessagingService {
  SupabaseMessagingService._();

  static final SupabaseMessagingService instance =
      SupabaseMessagingService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _currentUserId {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('برای استفاده از پیام‌رسانی ابتدا وارد حساب شوید.');
    }
    return user.id;
  }

  Future<List<Map<String, dynamic>>> listMyConversations() async {
    final userId = _currentUserId;
    final rows = await _client
        .from('conversations')
        .select('id, kind, created_at, conversation_members!inner(user_id)')
        .eq('conversation_members.user_id', userId)
        .order('created_at', ascending: false);

    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> findPublicProfileByUsername(
    String username,
  ) async {
    final handle = username.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,24}
    final creatorId = _currentUserId;
    final targetId = recipientId.trim();
    if (targetId.isEmpty || targetId == creatorId) {
      throw const FormatException('شناسه مخاطب معتبر نیست.');
    }

    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('id', targetId)
        .maybeSingle();
    if (profile == null) {
      throw const FormatException('حساب مخاطب پیدا نشد یا قابل دسترسی نیست.');
    }

    final blocked = await _client
        .from('blocks')
        .select('blocker_id')
        .or('and(blocker_id.eq.$creatorId,blocked_id.eq.$targetId),'
            'and(blocker_id.eq.$targetId,blocked_id.eq.$creatorId)')
        .limit(1);
    if (blocked.isNotEmpty) {
      throw const FormatException('به دلیل تنظیمات مسدودسازی، گفتگو ممکن نیست.');
    }

    final conversation = await _client
        .from('conversations')
        .insert({
          'created_by': creatorId,
          'kind': 'direct',
          'group_id': null,
        })
        .select('id')
        .single();
    final id = conversation['id'].toString();

    try {
      await _client.from('conversation_members').insert([
        {'conversation_id': id, 'user_id': creatorId, 'role': 'member'},
        {'conversation_id': id, 'user_id': targetId, 'role': 'member'},
      ]);
      return id;
    } catch (_) {
      // The creator may delete an incompletely initialized direct conversation.
      await _client.from('conversations').delete().eq('id', id);
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> loadMessages(
    String conversationId, {
    int limit = 50,
  }) async {
    final safeLimit = limit.clamp(1, 100).toInt();
    final rows = await _client
        .from('messages')
        .select(
          'id, conversation_id, sender_id, body, media_path, '
          'message_type, reply_to_id, created_at, edited_at, deleted_at, '
          'client_message_id',
        )
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .limit(safeLimit);

    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchMessages(
    String conversationId,
  ) {
    _currentUserId; // Fail immediately if there is no authenticated session.
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .map((rows) {
          final result = rows
              .map((row) => Map<String, dynamic>.from(row))
              .toList();
          result.sort((a, b) {
            final left = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final right = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return left.compareTo(right);
          });
          return result;
        });
  }

  Future<Map<String, dynamic>> sendTextMessage({
    required String conversationId,
    required String text,
  }) async {
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }

    final senderId = _currentUserId;
    final clientMessageId =
        '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}';

    final row = await _client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': body,
          'message_type': 'text',
          'client_message_id': clientMessageId,
        })
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .single();

    return Map<String, dynamic>.from(row);
  }
}
).hasMatch(handle)) {
      throw const FormatException('نام کاربری معتبر نیست.');
    }
    final row = await _client
        .from('profiles')
        .select('id, username, display_name, avatar_path')
        .eq('username', handle)
        .eq('visibility', 'public')
        .eq('discoverable_by_username', true)
        .maybeSingle();
    if (row == null) {
      throw const FormatException('کاربر عمومی با این نام کاربری پیدا نشد.');
    }
    return Map<String, dynamic>.from(row);
  }

  Future<String> createDirectConversation(String recipientId) async {
    final creatorId = _currentUserId;
    final targetId = recipientId.trim();
    if (targetId.isEmpty || targetId == creatorId) {
      throw const FormatException('شناسه مخاطب معتبر نیست.');
    }

    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('id', targetId)
        .maybeSingle();
    if (profile == null) {
      throw const FormatException('حساب مخاطب پیدا نشد یا قابل دسترسی نیست.');
    }

    final blocked = await _client
        .from('blocks')
        .select('blocker_id')
        .or('and(blocker_id.eq.$creatorId,blocked_id.eq.$targetId),'
            'and(blocker_id.eq.$targetId,blocked_id.eq.$creatorId)')
        .limit(1);
    if (blocked.isNotEmpty) {
      throw const FormatException('به دلیل تنظیمات مسدودسازی، گفتگو ممکن نیست.');
    }

    final conversation = await _client
        .from('conversations')
        .insert({
          'created_by': creatorId,
          'kind': 'direct',
          'group_id': null,
        })
        .select('id')
        .single();
    final id = conversation['id'].toString();

    try {
      await _client.from('conversation_members').insert([
        {'conversation_id': id, 'user_id': creatorId, 'role': 'member'},
        {'conversation_id': id, 'user_id': targetId, 'role': 'member'},
      ]);
      return id;
    } catch (_) {
      // The creator may delete an incompletely initialized direct conversation.
      await _client.from('conversations').delete().eq('id', id);
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> loadMessages(
    String conversationId, {
    int limit = 50,
  }) async {
    final safeLimit = limit.clamp(1, 100).toInt();
    final rows = await _client
        .from('messages')
        .select(
          'id, conversation_id, sender_id, body, media_path, '
          'message_type, reply_to_id, created_at, edited_at, deleted_at, '
          'client_message_id',
        )
        .eq('conversation_id', conversationId)
        .order('created_at', ascending: true)
        .limit(safeLimit);

    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchMessages(
    String conversationId,
  ) {
    _currentUserId; // Fail immediately if there is no authenticated session.
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .map((rows) {
          final result = rows
              .map((row) => Map<String, dynamic>.from(row))
              .toList();
          result.sort((a, b) {
            final left = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final right = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            return left.compareTo(right);
          });
          return result;
        });
  }

  Future<Map<String, dynamic>> sendTextMessage({
    required String conversationId,
    required String text,
  }) async {
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }

    final senderId = _currentUserId;
    final clientMessageId =
        '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}';

    final row = await _client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': body,
          'message_type': 'text',
          'client_message_id': clientMessageId,
        })
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .single();

    return Map<String, dynamic>.from(row);
  }
}
