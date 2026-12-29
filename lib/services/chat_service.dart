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
    final rows = await _client.from('groups').select('id,name,description,avatar_path,visibility,created_at')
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
    if (!RegExp(r'^[a-z0-9_]{3,24}
    final result = await _client.rpc('get_or_create_direct_conversation', params: {'p_peer_id': peerId});
    return result.toString();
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

  Future<Map<String, dynamic>> sendMessage({required String conversationId, required String body, String? replyToId, String? clientMessageId}) async {
    final text = body.trim();
    if (text.isEmpty || text.length > 5000) throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    final payload = <String, dynamic>{
      'conversation_id': conversationId, 'sender_id': _userId, 'body': text,
      'message_type': 'text', 'client_message_id': clientMessageId ?? 'gapino-' + DateTime.now().microsecondsSinceEpoch.toString(),
    };
    if (replyToId != null) payload['reply_to_id'] = replyToId;
    return _client.from('messages').insert(payload).select().single();
  }

  Future<void> markConversationRead(String conversationId) async {
    await _client.from('conversation_members').update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('conversation_id', conversationId).eq('user_id', _userId);
  }
}
).hasMatch(normalized)) {
      return [];
    }
    final rows = await _client.rpc('search_profiles', params: {'p_query': normalized});
    return List<Map<String, dynamic>>.from(rows as List)
        .where((profile) => profile['visibility'] == 'public')
        .toList();
  }

  Future<String> openDirectChat(String peerId) async {
    final result = await _client.rpc('get_or_create_direct_conversation', params: {'p_peer_id': peerId});
    return result.toString();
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

  Future<Map<String, dynamic>> sendMessage({required String conversationId, required String body, String? replyToId, String? clientMessageId}) async {
    final text = body.trim();
    if (text.isEmpty || text.length > 5000) throw const FormatException('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    final payload = <String, dynamic>{
      'conversation_id': conversationId, 'sender_id': _userId, 'body': text,
      'message_type': 'text', 'client_message_id': clientMessageId ?? 'gapino-' + DateTime.now().microsecondsSinceEpoch.toString(),
    };
    if (replyToId != null) payload['reply_to_id'] = replyToId;
    return _client.from('messages').insert(payload).select().single();
  }

  Future<void> markConversationRead(String conversationId) async {
    await _client.from('conversation_members').update({'last_read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('conversation_id', conversationId).eq('user_id', _userId);
  }
}
