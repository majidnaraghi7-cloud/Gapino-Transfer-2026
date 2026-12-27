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

    // The live conversations_add_creator trigger creates the caller's
    // owner membership automatically. Do not insert both memberships from
    // the client: doing so conflicts with the trigger-created primary key.
    // The RPC performs creation and membership writes in one transaction.
    final result = await _client.rpc(
      'get_or_create_direct_conversation',
      params: {'p_peer_id': targetId},
    );
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام ایجاد گفتگو تغییر کرده است.');
    }
    final id = result?.toString() ?? '';
    if (id.isEmpty) {
      throw StateError('سرور شناسه گفتگوی معتبری برنگرداند.');
    }
    return id;
  }

  /// Creates a group using the authenticated owner identity.
  ///
  /// The database owner trigger creates the initial owner membership. The
  /// client intentionally does not insert group_members directly.
  Future<Map<String, dynamic>> createGroup({
    required String name,
    String? description,
    required String visibility,
    required String expectedOwnerId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام ایجاد گروه تغییر کرده است.');
    }
    final normalizedName = name.trim();
    final normalizedDescription = description?.trim() ?? '';
    if (normalizedName.length < 2 || normalizedName.length > 80) {
      throw const FormatException('نام گروه باید بین ۲ تا ۸۰ نویسه باشد.');
    }
    if (normalizedDescription.length > 1000) {
      throw const FormatException('توضیحات گروه حداکثر ۱۰۰۰ نویسه است.');
    }
    if (visibility != 'public' && visibility != 'private') {
      throw const FormatException('نوع دسترسی گروه معتبر نیست.');
    }

    final row = await _client.from('groups').insert({
      'owner_id': ownerId,
      'name': normalizedName,
      'description': normalizedDescription,
      'visibility': visibility,
    }).select(
      'id, owner_id, name, description, visibility, created_at, updated_at',
    ).single();
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری پس از ایجاد گروه تغییر کرده است.');
    }
    return Map<String, dynamic>.from(row);
  }

  /// Lists groups visible under the database's groups SELECT policy.
  Future<List<Map<String, dynamic>>> listVisibleGroups({
    required String expectedUserId,
    int limit = 50,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام دریافت گروه‌ها تغییر کرده است.');
    }
    final rows = await _client
        .from('groups')
        .select(
          'id, owner_id, name, description, avatar_path, visibility, '
          'created_at, updated_at',
        )
        .order('updated_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام دریافت گروه‌ها تغییر کرده است.');
    }
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Joins a public group as a regular active member.
  ///
  /// Private-group invitations and manager/owner role changes are deliberately
  /// excluded; no supported invitation RPC was established in the live audit.
  Future<void> joinPublicGroup(
    String groupId, {
    required String expectedUserId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام عضویت در گروه تغییر کرده است.');
    }
    final targetGroupId = groupId.trim();
    if (targetGroupId.isEmpty) {
      throw const FormatException('شناسه گروه معتبر نیست.');
    }

    await _client.from('group_members').insert({
      'group_id': targetGroupId,
      'user_id': ownerId,
      'role': 'member',
      'status': 'active',
    });
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری پس از عضویت در گروه تغییر کرده است.');
    }
  }

  /// Creates or retrieves the authenticated user's conversation for a group.
  ///
  /// Membership and public/private group rules are enforced by the server RPC;
  /// the client never writes group or conversation membership rows directly.
  Future<String> createOrGetGroupConversation(
    String groupId, {
    required String expectedCreatorId,
  }) async {
    final creatorId = _currentUserId;
    if (creatorId != expectedCreatorId) {
      throw StateError('حساب کاربری هنگام ورود به گفتگوی گروهی تغییر کرده است.');
    }
    final targetGroupId = groupId.trim();
    if (targetGroupId.isEmpty) {
      throw const FormatException('شناسه گروه معتبر نیست.');
    }

    final result = await _client.rpc(
      'get_or_create_group_conversation',
      params: {'p_group_id': targetGroupId},
    );
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام ورود به گفتگوی گروهی تغییر کرده است.');
    }
    final conversationId = result?.toString() ?? '';
    if (conversationId.isEmpty) {
      throw StateError('سرور شناسه گفتگوی گروهی معتبری برنگرداند.');
    }

    final conversation = await _client
        .from('conversations')
        .select('id, group_id, kind')
        .eq('id', conversationId)
        .eq('group_id', targetGroupId)
        .eq('kind', 'group')
        .maybeSingle();
    if (_client.auth.currentUser?.id != creatorId) {
      throw StateError('حساب کاربری هنگام بررسی گفتگوی گروهی تغییر کرده است.');
    }
    if (conversation == null) {
      throw StateError('گفتگوی گروهی ایجاد شد اما دسترسی آن تأیید نشد.');
    }
    return conversationId;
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
  }) async {
    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال تصویر تغییر کرده است.');
    }
    final parts = mediaPath.split('/');
    if (parts.length != 3 ||
        parts[0] != conversationId ||
        parts[1] != senderId ||
        !RegExp(r'^[0-9]+[.](jpg|png|webp)$').hasMatch(parts[2])) {
      throw const FormatException('مسیر تصویر ارسالی معتبر نیست.');
    }
    final clientMessageId =
        '${DateTime.now().microsecondsSinceEpoch}_'
        '${Random.secure().nextInt(1 << 32)}';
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
      // The insert may have committed even if its response was lost.
      // Do not delete media on an ambiguous client exception: a committed
      // messages.media_path may already reference this object. Leave it for
      // reference-aware server reconciliation and cleanup.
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
