import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'gapino_backend.dart';

class ChatService {
  ChatService._();
  static final instance = ChatService._();
  SupabaseClient get _client => GapinoBackend.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('برای گفتگو ابتدا وارد شوید.');
    return id;
  }

  Future<List<Map<String, dynamic>>> publicGroups() async {
    final rows = await _client.from('groups')
        .select('id,name,description,avatar_path,visibility,created_at')
        .eq('visibility', 'public').order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> joinPublicGroup(String groupId) async {
    final existing = await _client.from('group_members').select('group_id')
        .eq('group_id', groupId).eq('user_id', _userId).maybeSingle();
    if (existing != null) return;
    await _client.from('group_members').insert({
      'group_id': groupId, 'user_id': _userId, 'role': 'member', 'status': 'active',
    });
  }

  Future<String> openGroupChat(String groupId) async {
    await joinPublicGroup(groupId);
    final result = await _client.rpc('get_or_create_group_conversation', params: {'p_group_id': groupId});
    return result.toString();
  }

  Future<List<Map<String, dynamic>>> searchProfiles(String query) async {
    final normalized = query.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(normalized)) return [];
    final rows = await _client.rpc('search_profiles', params: {'p_query': normalized});
    return List<Map<String, dynamic>>.from(rows as List)
        .where((profile) => profile['visibility'] == 'public')
        .toList();
  }

  static String createIdempotencyKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<String> _privateRequestIdempotencyKey(String peerId) async {
    final preferences = await SharedPreferences.getInstance();
    final storageKey = 'gapino.private_chat_request.v1.$_userId.$peerId';
    final existing = preferences.getString(storageKey);
    if (existing != null &&
        RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$', caseSensitive: false).hasMatch(existing)) {
      return existing;
    }
    if (existing != null) await preferences.remove(storageKey);
    final generated = createIdempotencyKey();
    final saved = await preferences.setString(storageKey, generated);
    if (!saved) throw StateError('ذخیره شناسه درخواست گفتگو روی دستگاه ممکن نشد.');
    return generated;
  }

  Future<void> _clearPrivateRequestIdempotencyKey(String peerId) async {
    final preferences = await SharedPreferences.getInstance();
    final storageKey = 'gapino.private_chat_request.v1.$_userId.$peerId';
    await preferences.remove(storageKey);
  }

  Future<Map<String, dynamic>> sendPrivateChatRequest({
    required String peerId,
    String? introMessage,
    bool allowCharge = false,
  }) async {
    if (peerId == _userId) {
      throw const FormatException('نمی‌توانی برای حساب خودت درخواست گفتگو بفرستی.');
    }
    final idempotencyKey = await _privateRequestIdempotencyKey(peerId);
    final result = await _client.rpc('send_private_chat_request', params: {
      'p_peer_id': peerId,
      'p_idempotency_key': idempotencyKey,
      'p_intro_message': introMessage,
      'p_allow_charge': allowCharge,
    });
    if (result is! Map) {
      throw const FormatException('پاسخ سرور برای درخواست گفتگو معتبر نیست.');
    }
    final response = Map<String, dynamic>.from(result);
    if (response['status'] != 'charge_required') {
      await _clearPrivateRequestIdempotencyKey(peerId);
    }
    return response;
  }

  Future<List<Map<String, dynamic>>> incomingPrivateChatRequests() async {
    final rows = await _client
        .from('private_chat_requests')
        .select('id,requester_id,intro_message,charged_coins,created_at,requester:profiles!private_chat_requests_requester_id_fkey(display_name,username,avatar_path)')
        .eq('recipient_id', _userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> acceptPrivateChatRequest(String requestId) async {
    final result = await _client.rpc('accept_private_chat_request', params: {
      'p_request_id': requestId,
    });
    if (result is! Map) {
      throw const FormatException('پاسخ پذیرش درخواست معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> declinePrivateChatRequest(String requestId) async {
    final result = await _client.rpc('decline_private_chat_request', params: {
      'p_request_id': requestId,
    });
    if (result is! Map) {
      throw const FormatException('پاسخ رد درخواست معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> messages(String conversationId, {int limit = 50}) async {
    final rows = await _client.from('messages')
        .select('id,conversation_id,sender_id,body,message_type,media_path,reply_to_id,created_at,edited_at,deleted_at,client_message_id')
        .eq('conversation_id', conversationId).isFilter('deleted_at', null)
        .order('created_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String conversationId) =>
      _client.from('messages').stream(primaryKey: ['id']).eq('conversation_id', conversationId).order('created_at');

  Future<Map<String, dynamic>> sendMessage({
    required String conversationId,
    required String body,
    String? replyToId,
    String? clientMessageId,
  }) async {
    final text = body.trim();
    if (text.isEmpty || text.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }
    final payload = <String, dynamic>{
      'conversation_id': conversationId,
      'sender_id': _userId,
      'body': text,
      'message_type': 'text',
      'client_message_id': clientMessageId ?? 'gapino-' + DateTime.now().microsecondsSinceEpoch.toString(),
    };
    if (replyToId != null) payload['reply_to_id'] = replyToId;
    return _client.from('messages').insert(payload).select().single();
  }

  Future<void> markConversationRead(String conversationId) async {
    await _client.from('conversation_members')
        .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('conversation_id', conversationId).eq('user_id', _userId);
  }
}
, caseSensitive: false).hasMatch(existing)) {
      return existing;
    }
    if (existing != null) await preferences.remove(storageKey);
    final generated = createIdempotencyKey();
    final saved = await preferences.setString(storageKey, generated);
    if (!saved) throw StateError('ذخیره شناسه درخواست گفتگو روی دستگاه ممکن نشد.');
    return generated;
  }

  Future<void> _clearPrivateRequestIdempotencyKey(String peerId) async {
    final preferences = await SharedPreferences.getInstance();
    final storageKey = 'gapino.private_chat_request.v1.$_userId.$peerId';
    final removed = await preferences.remove(storageKey);
    if (!removed && preferences.containsKey(storageKey)) {
      throw StateError('پاک‌سازی شناسه درخواست گفتگوی تعیین‌تکلیف‌شده ممکن نشد.');
    }
  }

  Future<Map<String, dynamic>> sendPrivateChatRequest({
    required String peerId,
    String? introMessage,
    bool allowCharge = false,
  }) async {
    if (peerId == _userId) {
      throw const FormatException('نمی‌توانی برای حساب خودت درخواست گفتگو بفرستی.');
    }
    final idempotencyKey = await _privateRequestIdempotencyKey(peerId);
    final result = await _client.rpc('send_private_chat_request', params: {
      'p_peer_id': peerId,
      'p_idempotency_key': idempotencyKey,
      'p_intro_message': introMessage,
      'p_allow_charge': allowCharge,
    });
    if (result is! Map) {
      throw const FormatException('پاسخ سرور برای درخواست گفتگو معتبر نیست.');
    }
    final response = Map<String, dynamic>.from(result);
    // Keep the key when payment confirmation is still required, and whenever
    // the RPC throws (e.g. a lost connection). This lets a retry recover the
    // exact same request even if the recipient already responded.
    if (response['status'] != 'charge_required') {
      await _clearPrivateRequestIdempotencyKey(peerId);
    }
    return response;
  }

  Future<List<Map<String, dynamic>>> incomingPrivateChatRequests() async {
    final rows = await _client
        .from('private_chat_requests')
        .select('id,requester_id,intro_message,charged_coins,created_at,requester:profiles!private_chat_requests_requester_id_fkey(display_name,username,avatar_path)')
        .eq('recipient_id', _userId)
        .eq('status', 'pending')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>> acceptPrivateChatRequest(String requestId) async {
    final result = await _client.rpc('accept_private_chat_request', params: {
      'p_request_id': requestId,
    });
    if (result is! Map) {
      throw const FormatException('پاسخ پذیرش درخواست معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> declinePrivateChatRequest(String requestId) async {
    final result = await _client.rpc('decline_private_chat_request', params: {
      'p_request_id': requestId,
    });
    if (result is! Map) {
      throw const FormatException('پاسخ رد درخواست معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> messages(String conversationId, {int limit = 50}) async {
    final rows = await _client.from('messages')
        .select('id,conversation_id,sender_id,body,message_type,media_path,reply_to_id,created_at,edited_at,deleted_at,client_message_id')
        .eq('conversation_id', conversationId).isFilter('deleted_at', null)
        .order('created_at', ascending: false).limit(limit);
    return List<Map<String, dynamic>>.from(rows);
  }

  Stream<List<Map<String, dynamic>>> watchMessages(String conversationId) =>
      _client.from('messages').stream(primaryKey: ['id']).eq('conversation_id', conversationId).order('created_at');

  Future<Map<String, dynamic>> sendMessage({
    required String conversationId,
    required String body,
    String? replyToId,
    String? clientMessageId,
  }) async {
    final text = body.trim();
    if (text.isEmpty || text.length > 5000) {
      throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }
    final payload = <String, dynamic>{
      'conversation_id': conversationId,
      'sender_id': _userId,
      'body': text,
      'message_type': 'text',
      'client_message_id': clientMessageId ?? 'gapino-' + DateTime.now().microsecondsSinceEpoch.toString(),
    };
    if (replyToId != null) payload['reply_to_id'] = replyToId;
    return _client.from('messages').insert(payload).select().single();
  }

  Future<void> markConversationRead(String conversationId) async {
    await _client.from('conversation_members')
        .update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('conversation_id', conversationId).eq('user_id', _userId);
  }
}
