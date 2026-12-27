import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';
import 'durable_message_outbox.dart';
import 'durable_media_outbox.dart';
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

  String createMediaClientMessageId() =>
      DateTime.now().microsecondsSinceEpoch.toString() +
      Random.secure().nextInt(1 << 32).toString().padLeft(10, '0');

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
  /// Private invitations are accepted through the restricted status-only RLS policy.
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

  Future<Map<String, dynamic>?> myGroupMembership(
    String groupId, {
    required String expectedUserId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام بررسی عضویت گروه تغییر کرده است.');
    }
    final row = await _client
        .from('group_members')
        .select('role, status')
        .eq('group_id', groupId)
        .eq('user_id', ownerId)
        .maybeSingle();
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام بررسی عضویت گروه تغییر کرده است.');
    }
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  Future<void> acceptGroupInvitation(
    String groupId, {
    required String expectedUserId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام پذیرش دعوت گروه تغییر کرده است.');
    }
    final rows = await _client
        .from('group_members')
        .update({'status': 'active'})
        .eq('group_id', groupId)
        .eq('user_id', ownerId)
        .eq('status', 'invited')
        .select('group_id');
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام پذیرش دعوت گروه تغییر کرده است.');
    }
    if (rows.isEmpty) {
      throw StateError('دعوت فعال و معتبری برای این گروه پیدا نشد.');
    }
  }

  Future<void> inviteGroupMemberByUsername(
    String groupId,
    String username, {
    required String expectedOwnerId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام دعوت عضو تغییر کرده است.');
    }
    final target = await findPublicProfileByUsername(
      username,
      expectedUserId: ownerId,
    );
    final targetId = target['id']?.toString() ?? '';
    if (targetId.isEmpty || targetId == ownerId) {
      throw const FormatException('شناسه عضو دعوت‌شونده معتبر نیست.');
    }
    await _client.from('group_members').insert({
      'group_id': groupId,
      'user_id': targetId,
      'role': 'member',
      'status': 'invited',
    });
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری پس از دعوت عضو تغییر کرده است.');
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

  Future<String?> directPeerId(
    String conversationId, {
    required String expectedUserId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام بررسی مخاطب تغییر کرده است.');
    }
    final conversation = await _client
        .from('conversations')
        .select('kind')
        .eq('id', conversationId)
        .maybeSingle();
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام بررسی گفتگو تغییر کرده است.');
    }
    if (conversation == null || conversation['kind'] != 'direct') return null;
    final rows = await _client
        .from('conversation_members')
        .select('user_id')
        .eq('conversation_id', conversationId)
        .neq('user_id', ownerId)
        .limit(1);
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام دریافت مخاطب تغییر کرده است.');
    }
    if (rows.isEmpty) return null;
    return rows.first['user_id']?.toString();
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

  bool _validClientMessageId(String value) => RegExp(
    r'^(?:[0-9]{10,20}_[0-9]{1,10}|[0-9]{20,32})$',
  ).hasMatch(value);

  Future<Map<String, dynamic>?> _findCanonicalImageMessage({
    required String conversationId,
    required String senderId,
    required String messageKey,
    String? expectedMediaPath,
  }) async {
    final row = await _client
        .from('messages')
        .select(
          'id, conversation_id, sender_id, body, media_path, message_type, '
          'created_at, client_message_id',
        )
        .eq('sender_id', senderId)
        .eq('client_message_id', messageKey)
        .maybeSingle();
    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری هنگام بازیابی تصویر تغییر کرده است.');
    }
    if (row == null) return null;
    if (row['conversation_id'] != conversationId ||
        row['message_type'] != 'image' ||
        (expectedMediaPath != null && row['media_path'] != expectedMediaPath)) {
      throw const FormatException(
        'شناسه تصویر قبلاً برای محتوای دیگری استفاده شده است.',
      );
    }
    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> _sendImageMessageDirect({
    required String conversationId,
    required String mediaPath,
    required String senderId,
    required String messageKey,
  }) async {
    final parts = mediaPath.split('/');
    if (parts.length != 3 ||
        parts[0] != conversationId ||
        parts[1] != senderId ||
        !RegExp(r'^[0-9]+[.](jpg|png|webp)$').hasMatch(parts[2])) {
      throw const FormatException('مسیر تصویر ارسالی معتبر نیست.');
    }

    final existing = await _findCanonicalImageMessage(
      conversationId: conversationId,
      senderId: senderId,
      messageKey: messageKey,
      expectedMediaPath: mediaPath,
    );
    if (existing != null) return existing;

    try {
      final row = await _client.from('messages').insert({
        'conversation_id': conversationId,
        'sender_id': senderId,
        'body': '',
        'message_type': 'image',
        'media_path': mediaPath,
        'client_message_id': messageKey,
      }).select(
        'id, conversation_id, sender_id, body, media_path, message_type, '
        'created_at, client_message_id',
      ).single();
      if (_client.auth.currentUser?.id != senderId) {
        throw StateError('حساب کاربری پس از ارسال تصویر تغییر کرده است.');
      }
      return Map<String, dynamic>.from(row);
    } on PostgrestException {
      final canonical = await _findCanonicalImageMessage(
        conversationId: conversationId,
        senderId: senderId,
        messageKey: messageKey,
        expectedMediaPath: mediaPath,
      );
      if (canonical == null) rethrow;
      return canonical;
    }
  }

  Future<Map<String, dynamic>> sendImageMessage({
    required String conversationId,
    required String mediaPath,
    required String expectedSenderId,
    String? clientMessageId,
  }) async {
    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال تصویر تغییر کرده است.');
    }
    final messageKey = clientMessageId ?? createClientMessageId();
    if (!_validClientMessageId(messageKey)) {
      throw const FormatException('شناسه پیام تصویری معتبر نیست.');
    }
    return _sendImageMessageDirect(
      conversationId: conversationId,
      mediaPath: mediaPath,
      senderId: senderId,
      messageKey: messageKey,
    );
  }

  Map<String, dynamic> _queuedImageResult({
    required String conversationId,
    required String senderId,
    required String operationId,
  }) => {
    'id': 'pending:$operationId',
    'conversation_id': conversationId,
    'sender_id': senderId,
    'body': '',
    'media_path': null,
    'message_type': 'image',
    'client_message_id': operationId,
    'delivery_state': 'queued',
  };

  Future<Map<String, dynamic>> _deliverQueuedImage({
    required String ownerId,
    required String conversationId,
    required String operationId,
  }) async {
    final existing = await _findCanonicalImageMessage(
      conversationId: conversationId,
      senderId: ownerId,
      messageKey: operationId,
    );
    if (existing != null) {
      await DurableMediaOutbox.instance.complete(
        ownerId: ownerId,
        operationId: operationId,
      );
      return existing;
    }

    final item = await DurableMediaOutbox.instance.getImage(
      ownerId: ownerId,
      operationId: operationId,
    );
    if (item == null) throw StateError('تصویر صف‌شده پیدا نشد.');
    var mediaPath = item['media_path']?.toString();
    if (mediaPath == null || mediaPath.isEmpty) {
      final bytes = await DurableMediaOutbox.instance.decryptImage(
        ownerId: ownerId,
        operationId: operationId,
      );
      mediaPath = await SupabaseMediaService.instance.uploadChatImage(
        conversationId: conversationId,
        bytes: bytes,
        mimeType: item['mime_type']?.toString() ?? '',
        expectedOwnerId: ownerId,
        clientMessageId: operationId,
      );
      if (_client.auth.currentUser?.id != ownerId) {
        throw StateError('حساب کاربری هنگام بارگذاری تصویر تغییر کرده است.');
      }
      await DurableMediaOutbox.instance.markUploaded(
        ownerId: ownerId,
        operationId: operationId,
        mediaPath: mediaPath,
      );
    }

    return _sendImageMessageDirect(
      conversationId: conversationId,
      mediaPath: mediaPath,
      senderId: ownerId,
      messageKey: operationId,
    );
  }

  Future<Map<String, dynamic>> sendImageMessageQueued({
    required String conversationId,
    required Uint8List bytes,
    required String mimeType,
    required String expectedSenderId,
    String? clientMessageId,
  }) async {
    final senderId = _currentUserId;
    if (senderId != expectedSenderId) {
      throw StateError('حساب کاربری هنگام ارسال تصویر تغییر کرده است.');
    }
    final operationId = clientMessageId ?? createMediaClientMessageId();
    if (!RegExp(r'^[0-9]{20,32}$').hasMatch(operationId)) {
      throw const FormatException('شناسه عملیات تصویر معتبر نیست.');
    }
    await DurableMediaOutbox.instance.enqueueImage(
      ownerId: senderId,
      conversationId: conversationId,
      operationId: operationId,
      bytes: bytes,
      mimeType: mimeType,
    );
    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری هنگام ثبت تصویر در صف تغییر کرده است.');
    }

    final flightKey = 'image:$operationId';
    if (!_inFlightOutboxIds.add(flightKey)) {
      return _queuedImageResult(
        conversationId: conversationId,
        senderId: senderId,
        operationId: operationId,
      );
    }
    try {
      final result = await _deliverQueuedImage(
        ownerId: senderId,
        conversationId: conversationId,
        operationId: operationId,
      );
      await DurableMediaOutbox.instance.complete(
        ownerId: senderId,
        operationId: operationId,
      );
      return result;
    } catch (error, stackTrace) {
      if (_client.auth.currentUser?.id != senderId) {
        // Keep the encrypted item queued for its original account.
        return _queuedImageResult(
          conversationId: conversationId,
          senderId: senderId,
          operationId: operationId,
        );
      }
      if (_isTransientTransportError(error)) {
        final item = await DurableMediaOutbox.instance.getImage(
          ownerId: senderId,
          operationId: operationId,
        );
        final attempts = (item?['attempt_count'] as num?)?.toInt() ?? 0;
        await DurableMediaOutbox.instance.markRetry(
          ownerId: senderId,
          operationId: operationId,
          attemptCount: attempts + 1,
          errorClass: error.runtimeType.toString(),
        );
        return _queuedImageResult(
          conversationId: conversationId,
          senderId: senderId,
          operationId: operationId,
        );
      }
      await DurableMediaOutbox.instance.markFailed(
        ownerId: senderId,
        operationId: operationId,
        errorClass: error.runtimeType.toString(),
      );
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      _inFlightOutboxIds.remove(flightKey);
    }
  }

  final Set<String> _inFlightOutboxIds = <String>{};

  bool _isTransientTransportError(Object error) {
    if (error is SocketException ||
        error is TimeoutException ||
        error is http.ClientException) {
      return true;
    }
    final message = error.toString().toLowerCase();
    return message.contains('socketexception') ||
        message.contains('connection reset') ||
        message.contains('network is unreachable') ||
        message.contains('failed host lookup') ||
        message.contains('timed out');
  }

  Future<Map<String, dynamic>> _sendTextMessageDirect({
    required String conversationId,
    required String body,
    required String senderId,
    required String messageKey,
  }) async {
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

    try {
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
    } on PostgrestException {
      // A concurrent replay may have won the unique
      // (sender_id, client_message_id) index. Resolve to its canonical row.
      final canonical = await _client
          .from('messages')
          .select(
            'id, conversation_id, sender_id, body, message_type, '
            'created_at, client_message_id',
          )
          .eq('sender_id', senderId)
          .eq('client_message_id', messageKey)
          .maybeSingle();
      if (_client.auth.currentUser?.id != senderId) {
        throw StateError('حساب کاربری هنگام بازیابی پیام تغییر کرده است.');
      }
      if (canonical == null ||
          canonical['conversation_id'] != conversationId ||
          canonical['body'] != body ||
          canonical['message_type'] != 'text') {
        rethrow;
      }
      return Map<String, dynamic>.from(canonical);
    }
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

    // Persist encrypted, account-scoped operation before any network request.
    await DurableMessageOutbox.instance.enqueueText(
      ownerId: senderId,
      conversationId: conversationId,
      operationId: messageKey,
      body: body,
    );
    if (_client.auth.currentUser?.id != senderId) {
      throw StateError('حساب کاربری هنگام ثبت پیام در صف تغییر کرده است.');
    }
    if (!_inFlightOutboxIds.add(messageKey)) {
      return {
        'id': 'pending:$messageKey',
        'conversation_id': conversationId,
        'sender_id': senderId,
        'body': body,
        'message_type': 'text',
        'client_message_id': messageKey,
        'delivery_state': 'queued',
      };
    }

    try {
      final result = await _sendTextMessageDirect(
        conversationId: conversationId,
        body: body,
        senderId: senderId,
        messageKey: messageKey,
      );
      await DurableMessageOutbox.instance.complete(
        ownerId: senderId,
        operationId: messageKey,
      );
      return result;
    } catch (error, stackTrace) {
      if (_isTransientTransportError(error)) {
        final attempts = await DurableMessageOutbox.instance.attemptCount(
          ownerId: senderId,
          operationId: messageKey,
        );
        await DurableMessageOutbox.instance.markRetry(
          ownerId: senderId,
          operationId: messageKey,
          attemptCount: attempts + 1,
          errorClass: error.runtimeType.toString(),
        );
        return {
          'id': 'pending:$messageKey',
          'conversation_id': conversationId,
          'sender_id': senderId,
          'body': body,
          'message_type': 'text',
          'client_message_id': messageKey,
          'delivery_state': 'queued',
        };
      }
      await DurableMessageOutbox.instance.markFailed(
        ownerId: senderId,
        operationId: messageKey,
        errorClass: error.runtimeType.toString(),
      );
      Error.throwWithStackTrace(error, stackTrace);
    } finally {
      _inFlightOutboxIds.remove(messageKey);
    }
  }

  /// Replays only this account's due operations. The server's unique
  /// (sender_id, client_message_id) index makes ambiguous retries idempotent.
  Future<void> flushPendingTextMessages({
    required String expectedOwnerId,
    int limit = 20,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام اجرای صف آفلاین تغییر کرده است.');
    }
    final due = await DurableMessageOutbox.instance.dueText(
      ownerId: ownerId,
      limit: limit,
    );
    for (final item in due) {
      if (_client.auth.currentUser?.id != ownerId) return;
      final operationId = item['operation_id']?.toString() ?? '';
      final conversationId = item['conversation_id']?.toString() ?? '';
      final body = item['body']?.toString() ?? '';
      if (operationId.isEmpty || conversationId.isEmpty || body.isEmpty) {
        await DurableMessageOutbox.instance.markFailed(
          ownerId: ownerId,
          operationId: operationId,
          errorClass: 'InvalidOutboxRecord',
        );
        continue;
      }
      if (!_inFlightOutboxIds.add(operationId)) continue;
      try {
        await _sendTextMessageDirect(
          conversationId: conversationId,
          body: body,
          senderId: ownerId,
          messageKey: operationId,
        );
        await DurableMessageOutbox.instance.complete(
          ownerId: ownerId,
          operationId: operationId,
        );
      } catch (error) {
        if (_client.auth.currentUser?.id != ownerId) continue;
        if (_isTransientTransportError(error)) {
          final attempts = await DurableMessageOutbox.instance.attemptCount(
            ownerId: ownerId,
            operationId: operationId,
          );
          await DurableMessageOutbox.instance.markRetry(
            ownerId: ownerId,
            operationId: operationId,
            attemptCount: attempts + 1,
            errorClass: error.runtimeType.toString(),
          );
        } else {
          await DurableMessageOutbox.instance.markFailed(
            ownerId: ownerId,
            operationId: operationId,
            errorClass: error.runtimeType.toString(),
          );
        }
      } finally {
        _inFlightOutboxIds.remove(operationId);
      }
    }
  }

  /// Replays encrypted image attachments after the app resumes or reconnects.
  Future<void> flushPendingMediaMessages({
    required String expectedOwnerId,
    int limit = 10,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام اجرای صف رسانه تغییر کرده است.');
    }
    final due = await DurableMediaOutbox.instance.dueImages(
      ownerId: ownerId,
      limit: limit,
    );
    for (final item in due) {
      if (_client.auth.currentUser?.id != ownerId) return;
      final operationId = item['operation_id']?.toString() ?? '';
      final conversationId = item['conversation_id']?.toString() ?? '';
      if (operationId.isEmpty || conversationId.isEmpty) {
        await DurableMediaOutbox.instance.markFailed(
          ownerId: ownerId,
          operationId: operationId,
          errorClass: 'InvalidMediaOutboxRecord',
        );
        continue;
      }
      final flightKey = 'image:$operationId';
      if (!_inFlightOutboxIds.add(flightKey)) continue;
      try {
        await _deliverQueuedImage(
          ownerId: ownerId,
          conversationId: conversationId,
          operationId: operationId,
        );
        await DurableMediaOutbox.instance.complete(
          ownerId: ownerId,
          operationId: operationId,
        );
      } catch (error) {
        if (_client.auth.currentUser?.id != ownerId) continue;
        if (_isTransientTransportError(error)) {
          final current = await DurableMediaOutbox.instance.getImage(
            ownerId: ownerId,
            operationId: operationId,
          );
          final attempts = (current?['attempt_count'] as num?)?.toInt() ?? 0;
          await DurableMediaOutbox.instance.markRetry(
            ownerId: ownerId,
            operationId: operationId,
            attemptCount: attempts + 1,
            errorClass: error.runtimeType.toString(),
          );
        } else {
          await DurableMediaOutbox.instance.markFailed(
            ownerId: ownerId,
            operationId: operationId,
            errorClass: error.runtimeType.toString(),
          );
        }
      } finally {
        _inFlightOutboxIds.remove(flightKey);
      }
    }
  }

  Future<List<Map<String, dynamic>>> queuedOutboxRows({
    required String expectedOwnerId,
  }) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام بازیابی پیام‌های در صف تغییر کرده است.');
    }
    final textItems = await DurableMessageOutbox.instance.queuedItems(ownerId);
    final imageItems = await DurableMediaOutbox.instance.queuedItems(ownerId);
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام بازیابی پیام‌های در صف تغییر کرده است.');
    }
    final rows = <Map<String, dynamic>>[];
    for (final item in textItems) {
      final operationId = item['operation_id']?.toString() ?? '';
      if (operationId.isEmpty) continue;
      rows.add({
        'id': 'pending:$operationId',
        'conversation_id': item['conversation_id'],
        'sender_id': ownerId,
        'body': item['body'] ?? '',
        'media_path': null,
        'message_type': 'text',
        'client_message_id': operationId,
        'created_at': item['created_at'] ?? DateTime.now().toUtc().toIso8601String(),
        'delivery_state': 'queued',
      });
    }
    for (final item in imageItems) {
      final operationId = item['operation_id']?.toString() ?? '';
      if (operationId.isEmpty) continue;
      rows.add({
        'id': 'pending:$operationId',
        'conversation_id': item['conversation_id'],
        'sender_id': ownerId,
        'body': '',
        'media_path': null,
        'message_type': 'image',
        'client_message_id': operationId,
        'created_at': item['created_at'] ?? DateTime.now().toUtc().toIso8601String(),
        'delivery_state': 'queued',
      });
    }
    return rows;
  }

  Future<int> pendingMediaMessageCount(String expectedOwnerId) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام شمارش صف رسانه تغییر کرده است.');
    }
    return DurableMediaOutbox.instance.pendingCount(ownerId);
  }

  Future<int> pendingTextMessageCount(String expectedOwnerId) async {
    final ownerId = _currentUserId;
    if (ownerId != expectedOwnerId) {
      throw StateError('حساب کاربری هنگام شمارش صف تغییر کرده است.');
    }
    return DurableMessageOutbox.instance.pendingCount(ownerId);
  }
}
