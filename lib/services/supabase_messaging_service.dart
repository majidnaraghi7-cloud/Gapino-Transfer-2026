import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';
import 'supabase_media_service.dart';

/// Supabase-backed private messaging data access.
///
/// All reads and writes are subject to the database's conversation-membership
/// RLS policies. Sender identity is always derived from the authenticated user.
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

  /// Generates a client message key that callers can retain across retries.
  String createClientMessageId() =>
      '${DateTime.now().microsecondsSinceEpoch}_${Random.secure().nextInt(1 << 32)}';

  Future<List<Map<String, dynamic>>> listMyConversations() async {
    final userId = _currentUserId;
    final rows = await _client
        .from('conversations')
        .select('id, kind, created_at, conversation_members!inner(user_id)')
        .eq('conversation_members.user_id', userId)
        .order('created_at', ascending: false);
    if (_client.auth.currentUser?.id != userId) {
      throw StateError('حساب کاربری هنگام دریافت گفتگوها تغییر کرده است.');
    }
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> findPublicProfileByUsername(
    String username, {
    required String expectedUserId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام جستجوی مخاطب تغییر کرده است.');
    }
    final handle =
        username.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(handle)) {
      throw const FormatException('نام کاربری معتبر نیست.');
    }

    final row = await _client
        .from('profiles')
        .select('id, username, display_name, avatar_path')
        .eq('username', handle)
        .eq('visibility', 'public')
        .eq('discoverable_by_username', true)
        .maybeSingle();
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام جستجوی مخاطب تغییر کرده است.');
    }
    if (row == null) {
      throw const FormatException('کاربر عمومی با این نام کاربری پیدا نشد.');
    }
    return Map<String, dynamic>.from(row);
  }

  Future<String> createDirectConversation(
    String recipientId, {
    required String expectedCreatorId,
  }) async {
    final creatorId = _currentUserId;
    if (creatorId != expectedCreatorId) {
      throw StateError('حساب کاربری هنگام ایجاد گفتگو تغییر کرده است.');
    }
    final targetId = recipientId.trim();
    if (targetId.isEmpty || targetId == creatorId) {
      throw const FormatException('شناسه مخاطب معتبر نیست.');
    }

    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('id', targetId)
        .eq('visibility', 'public')
        .eq('discoverable_by_username', true)
        .maybeSingle();
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام ایجاد گفتگو تغییر کرده است.');
    }
    if (profile == null) {
      throw const FormatException('حساب مخاطب پیدا نشد یا قابل دسترسی نیست.');
    }

    final blocked = await _client
        .from('blocks')
        .select('blocker_id')
        .or(
          'and(blocker_id.eq.$creatorId,blocked_id.eq.$targetId),'
          'and(blocker_id.eq.$targetId,blocked_id.eq.$creatorId)',
        )
        .limit(1);
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام ایجاد گفتگو تغییر کرده است.');
    }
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
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام ایجاد گفتگو تغییر کرده است.');
    }
    final id = conversation['id'].toString();

    try {
      await _client.from('conversation_members').insert([
        {'conversation_id': id, 'user_id': creatorId, 'role': 'member'},
        {'conversation_id': id, 'user_id': targetId, 'role': 'member'},
      ]);
    } catch (_) {
      // Cleanup is safe only while the creator's original session is active.
      // A server-side transactional RPC is still needed to prevent orphan rows.
      if (_client.auth.currentUser?.id == creatorId) {
        try {
          await _client.from('conversations').delete().eq('id', id);
        } catch (_) {
          // Preserve the original membership-insert error.
        }
      }
      rethrow;
    }
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام ایجاد گفتگو تغییر کرده است.');
    }
    return id;
  }

  Future<List<Map<String, dynamic>>> loadMessages(
    String conversationId, {
    int limit = 50,
  }) async {
    final ownerId = _currentUserId;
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
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام دریافت پیام‌ها تغییر کرده است.');
    }
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Stream<List<Map<String, dynamic>>> watchMessages(
    String conversationId,
  ) {
    final ownerId = _currentUserId;
    return _client
        .from('messages')
        .stream(primaryKey: ['id'])
        .eq('conversation_id', conversationId)
        .map((rows) {
          if (_client.auth.currentUser?.id != ownerId) {
            throw StateError('حساب کاربری هنگام دریافت پیام‌ها تغییر کرده است.');
          }
          final result =
              rows.map((row) => Map<String, dynamic>.from(row)).toList();
          result.sort((a, b) {
            final left = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0);
            final right =
                DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
            return left.compareTo(right);
          });
          return result;
        });
  }

  Future<Map<String, dynamic>> sendImageMessage({
    required String conversationId,
    required String mediaPath,
    required String expectedSenderId,
    required String clientMessageId,
  }) async {
    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال تصویر تغییر کرده است.');
    }
    if (!RegExp(r'^[0-9]{10,20}_[0-9]{1,10}
    // Do not delete the object if the insert succeeded but the session changed:
    // the committed message still references this media path.
    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری پس از ارسال تصویر تغییر کرده است.');
    }
    return inserted;
  }

  Future<Map<String, dynamic>> sendTextMessage({
    required String conversationId,
    required String text,
    required String expectedSenderId,
    String? clientMessageId,
  }) async {
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }

    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال پیام تغییر کرده است.');
    }

    final messageKey = clientMessageId ?? createClientMessageId();
    if (!RegExp(r'^[0-9]{10,20}_[0-9]{1,10}$').hasMatch(messageKey)) {
      throw const FormatException('شناسه پیام معتبر نیست.');
    }

    // Best-effort recovery for a retry after the previous insert committed
    // but its response was lost. A database unique constraint is still needed
    // to close concurrent-request races.
    final existing = await _client
        .from('messages')
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .eq('conversation_id', conversationId)
        .eq('sender_id', senderId)
        .eq('client_message_id', messageKey)
        .maybeSingle();

    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری هنگام بررسی پیام تغییر کرده است.');
    }
    if (existing != null) {
      if (existing['body'] != body || existing['message_type'] != 'text') {
        throw const FormatException(
          'شناسه پیام قبلاً برای محتوای دیگری استفاده شده است.',
        );
      }
      return Map<String, dynamic>.from(existing);
    }

    final row = await _client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': body,
          'message_type': 'text',
          'client_message_id': messageKey,
        })
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .single();

    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری پس از ارسال پیام تغییر کرده است.');
    }
    return Map<String, dynamic>.from(row);
  }
}
).hasMatch(clientMessageId)) {
      throw const FormatException('شناسه عملیات تصویر معتبر نیست.');
    }
    final parts = mediaPath.split('/');
    if (parts.length != 3 ||
        parts[0] != conversationId ||
        parts[1] != senderId ||
        !RegExp(r'^[0-9]{10,20}_[0-9]{1,10}[.](jpg|png|webp)
    // Do not delete the object if the insert succeeded but the session changed:
    // the committed message still references this media path.
    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری پس از ارسال تصویر تغییر کرده است.');
    }
    return inserted;
  }

  Future<Map<String, dynamic>> sendTextMessage({
    required String conversationId,
    required String text,
    required String expectedSenderId,
    String? clientMessageId,
  }) async {
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }

    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال پیام تغییر کرده است.');
    }

    final messageKey = clientMessageId ?? createClientMessageId();
    if (!RegExp(r'^[0-9]{10,20}_[0-9]{1,10}$').hasMatch(messageKey)) {
      throw const FormatException('شناسه پیام معتبر نیست.');
    }

    // Best-effort recovery for a retry after the previous insert committed
    // but its response was lost. A database unique constraint is still needed
    // to close concurrent-request races.
    final existing = await _client
        .from('messages')
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .eq('conversation_id', conversationId)
        .eq('sender_id', senderId)
        .eq('client_message_id', messageKey)
        .maybeSingle();

    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری هنگام بررسی پیام تغییر کرده است.');
    }
    if (existing != null) {
      if (existing['body'] != body || existing['message_type'] != 'text') {
        throw const FormatException(
          'شناسه پیام قبلاً برای محتوای دیگری استفاده شده است.',
        );
      }
      return Map<String, dynamic>.from(existing);
    }

    final row = await _client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': body,
          'message_type': 'text',
          'client_message_id': messageKey,
        })
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .single();

    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری پس از ارسال پیام تغییر کرده است.');
    }
    return Map<String, dynamic>.from(row);
  }
}
)
            .hasMatch(parts[2]) ||
        parts[2].split('.').first != clientMessageId) {
      throw const FormatException('مسیر تصویر ارسالی با شناسه عملیات مطابقت ندارد.');
    }

    Future<Map<String, dynamic>?> findExisting() async {
      final row = await _client
          .from('messages')
          .select(
            'id, conversation_id, sender_id, body, media_path, message_type, '
            'created_at, client_message_id',
          )
          .eq('conversation_id', conversationId)
          .eq('sender_id', senderId)
          .eq('client_message_id', clientMessageId)
          .maybeSingle();
      if (_client.auth.currentUser?.id != senderId) {
        throw StateError('حساب کاربری هنگام بازیابی پیام تصویر تغییر کرده است.');
      }
      if (row == null) return null;
      if (row['media_path'] != mediaPath || row['message_type'] != 'image') {
        throw const FormatException(
          'شناسه عملیات قبلاً برای تصویر دیگری استفاده شده است.',
        );
      }
      return Map<String, dynamic>.from(row);
    }

    final existing = await findExisting();
    if (existing != null) return existing;

    late final Map<String, dynamic> inserted;
    try {
      final row = await _client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': senderId,
        'body': '',
        'message_type': 'image',
        'media_path': mediaPath,
        'client_message_id': clientMessageId,
      }).select(
        'id, conversation_id, sender_id, body, media_path, message_type, '
        'created_at, client_message_id',
      ).single();
      inserted = Map<String, dynamic>.from(row);
    } catch (error, stackTrace) {
      // The insert may have committed even if its response was lost. Resolve
      // only an exact same-operation/same-object match; preserve the original
      // error if no committed row can be found.
      try {
        final recovered = await findExisting();
        if (recovered != null) return recovered;
      } catch (_) {
        // Preserve the original insert failure for the caller.
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    // Do not delete the object if the insert succeeded but the session changed:
    // the committed message still references this media path.
    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری پس از ارسال تصویر تغییر کرده است.');
    }
    return inserted;
  }

  Future<Map<String, dynamic>> sendTextMessage({
    required String conversationId,
    required String text,
    required String expectedSenderId,
    String? clientMessageId,
  }) async {
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }

    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال پیام تغییر کرده است.');
    }

    final messageKey = clientMessageId ?? createClientMessageId();
    if (!RegExp(r'^[0-9]{10,20}_[0-9]{1,10}$').hasMatch(messageKey)) {
      throw const FormatException('شناسه پیام معتبر نیست.');
    }

    // Best-effort recovery for a retry after the previous insert committed
    // but its response was lost. A database unique constraint is still needed
    // to close concurrent-request races.
    final existing = await _client
        .from('messages')
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .eq('conversation_id', conversationId)
        .eq('sender_id', senderId)
        .eq('client_message_id', messageKey)
        .maybeSingle();

    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری هنگام بررسی پیام تغییر کرده است.');
    }
    if (existing != null) {
      if (existing['body'] != body || existing['message_type'] != 'text') {
        throw const FormatException(
          'شناسه پیام قبلاً برای محتوای دیگری استفاده شده است.',
        );
      }
      return Map<String, dynamic>.from(existing);
    }

    final row = await _client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': body,
          'message_type': 'text',
          'client_message_id': messageKey,
        })
        .select(
          'id, conversation_id, sender_id, body, message_type, '
          'created_at, client_message_id',
        )
        .single();

    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری پس از ارسال پیام تغییر کرده است.');
    }
    return Map<String, dynamic>.from(row);
  }
}
