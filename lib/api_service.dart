import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  SupabaseClient get _client => Supabase.instance.client;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  String? _activeOwnerId;
  Map<String, dynamic>? currentUser;
  bool _flushingOutbox = false;
  Future<void> _outboxWriteLock = Future<void>.value();

  bool get configured {
    try {
      final authClient = _client.auth;
      return authClient.currentSession != null || authClient.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  bool get isLoggedIn => _client.auth.currentSession != null;

  Future<void> restore() async {
    if (!isLoggedIn) {
      currentUser = null;
      _activeOwnerId = null;
      return;
    }
    await me();
  }

  Future<String?> requestOtp(String phone) async {
    final normalized = _normalizePhone(phone);
    await _client.auth.signInWithOtp(phone: normalized);
    return null;
  }

  Future<void> verifyOtp(String phone, String code) async {
    final normalized = _normalizePhone(phone);
    final token = code.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(token)) {
      throw Exception('کد تأیید باید شش رقم باشد.');
    }
    await _client.auth.verifyOTP(
      type: OtpType.sms,
      phone: normalized,
      token: token,
    );
    await me();
    await flushOutbox();
  }

  String _normalizePhone(String value) {
    final raw = value.trim().replaceAll(RegExp(r'[\s()-]'), '');
    if (raw.startsWith('+') && RegExp(r'^\+[0-9]{10,15}$').hasMatch(raw)) {
      return raw;
    }
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0') && digits.length == 11) {
      return '+98' + digits.substring(1);
    }
    if (digits.startsWith('98') && digits.length == 12) {
      return '+' + digits;
    }
    if (RegExp(r'^[0-9]{10,15}$').hasMatch(digits)) {
      throw Exception('شماره را همراه با کد کشور وارد کنید؛ برای ایران از 09 شروع کنید.');
    }
    throw Exception('شمارهٔ تلفن معتبر نیست.');
  }

  Future<void> logout() async {
    await _client.auth.signOut();
    currentUser = null;
    _activeOwnerId = null;
  }

  String? get _ownerId => _client.auth.currentUser?.id;

  Future<Map<String, dynamic>> me() async {
    final user = _client.auth.currentUser;
    if (user == null) throw Exception('برای دریافت پروفایل ابتدا وارد حساب شوید.');
    final profile = await _client
        .from('profiles')
        .select('id,username,display_name,bio,avatar_path,visibility,discoverable_by_username,created_at,updated_at')
        .eq('id', user.id)
        .maybeSingle();
    Map<String, dynamic> row;
    if (profile == null) {
      row = await _client.from('profiles').upsert({
        'id': user.id,
        'display_name': 'کاربر گپینو',
      }, onConflict: 'id').select().single();
    } else {
      row = Map<String, dynamic>.from(profile);
    }
    final metadata = user.appMetadata;
    currentUser = {
      ...row,
      'phone': user.phone,
      'avatar_url': row['avatar_path'],
      'is_admin': metadata['role'] == 'admin' || metadata['role'] == 'moderator',
    };
    _activeOwnerId = user.id;
    return currentUser!;
  }

  Future<Map<String, dynamic>> updateProfile({
    required String displayName,
    required String bio,
    String? username,
    String visibility = 'public',
    bool discoverableByUsername = false,
  }) async {
    final userId = _ownerId;
    if (userId == null) {
      throw Exception('برای ویرایش پروفایل ابتدا وارد حساب شوید.');
    }
    final name = displayName.trim();
    final description = bio.trim();
    final handle = username?.trim().replaceFirst(RegExp(r'^@'), '');
    if (name.isEmpty || name.length > 40 || description.length > 160) {
      throw Exception('نام نمایشی باید ۱ تا ۴۰ و معرفی حداکثر ۱۶۰ نویسه باشد.');
    }
    if (handle == null || handle.length < 3 || handle.length > 24 ||
        !RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(handle)) {
      throw Exception('نام کاربری باید ۳ تا ۲۴ نویسه و شامل حروف، عدد یا زیرخط باشد.');
    }
    if (!const {'public', 'private'}.contains(visibility)) {
      throw Exception('سطح حریم خصوصی معتبر نیست.');
    }
    final row = await _client.from('profiles').update({
      'display_name': name,
      'bio': description,
      'username': handle.toLowerCase(),
      'visibility': visibility,
      'discoverable_by_username': discoverableByUsername,
    }).eq('id', userId).select().single();
    final user = _client.auth.currentUser;
    currentUser = {
      ...Map<String, dynamic>.from(row),
      'phone': user?.phone,
      'avatar_url': row['avatar_path'],
      'is_admin': user?.appMetadata['role'] == 'admin' ||
          user?.appMetadata['role'] == 'moderator',
    };
    return currentUser!;
  }
  Future<List<Map<String, dynamic>>> rooms() async {
    final rows = await _client
        .from('groups')
        .select('id,name,description,created_at,visibility')
        .eq('visibility', 'public')
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map((row) {
      final item = Map<String, dynamic>.from(row);
      return {
        ...item,
        'title': item['name'],
        'room_type': 'public_group',
      };
    }).toList(growable: false);
  }

  Future<Map<String, dynamic>> createRoom({
    required String title,
    String description = '',
  }) async {
    final userId = _ownerId;
    if (userId == null) throw Exception('برای ایجاد اتاق ابتدا وارد حساب شوید.');
    final name = title.trim();
    final bio = description.trim();
    if (name.length < 2 || name.length > 80 || bio.length > 1000) {
      throw Exception('عنوان باید ۲ تا ۸۰ و توضیح حداکثر ۱۰۰۰ نویسه باشد.');
    }
    final group = await _client.from('groups').insert({
      'owner_id': userId,
      'name': name,
      'description': bio,
      'visibility': 'public',
    }).select().single();
    final groupId = group['id'].toString();
    await _client.rpc(
      'get_or_create_group_conversation',
      params: {'p_group_id': groupId},
    );
    return {
      ...Map<String, dynamic>.from(group),
      'title': name,
    };
  }

  Future<String> _groupConversationId(String groupId) async {
    final value = await _client.rpc(
      'get_or_create_group_conversation',
      params: {'p_group_id': groupId},
    );
    final id = value?.toString().trim() ?? '';
    if (id.isEmpty) throw Exception('گفت‌وگوی گروه در سرور ایجاد نشد.');
    return id;
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final userId = _ownerId;
    if (userId == null) throw Exception('برای دریافت گفت‌وگوها ابتدا وارد حساب شوید.');
    final memberships = await _client
        .from('conversation_members')
        .select('conversation_id')
        .eq('user_id', userId)
        .limit(300);
    final ids = memberships
        .map((row) => row['conversation_id'].toString())
        .toSet()
        .toList(growable: false);
    if (ids.isEmpty) return const [];
    final conversations = await _client
        .from('conversations')
        .select('id,kind,group_id,created_at')
        .inFilter('id', ids)
        .order('created_at', ascending: false)
        .limit(100);
    final conversationIds = conversations
        .map((row) => row['id'].toString())
        .toList(growable: false);
    final members = await _client
        .from('conversation_members')
        .select('conversation_id,user_id')
        .inFilter('conversation_id', conversationIds);
    final peerByConversation = <String, String>{};
    for (final member in members) {
      final conversationId = member['conversation_id'].toString();
      final memberId = member['user_id'].toString();
      if (memberId != userId) peerByConversation[conversationId] = memberId;
    }
    final peerIds = peerByConversation.values.toSet().toList(growable: false);
    final profiles = peerIds.isEmpty
        ? <dynamic>[]
        : await _client
            .from('profiles')
            .select('id,display_name,avatar_path')
            .inFilter('id', peerIds);
    final profileById = <String, Map<String, dynamic>>{
      for (final profile in profiles)
        profile['id'].toString(): Map<String, dynamic>.from(profile),
    };
    final groupIds = conversations
        .where((row) => row['group_id'] != null)
        .map((row) => row['group_id'].toString())
        .toSet()
        .toList(growable: false);
    final groups = groupIds.isEmpty
        ? <dynamic>[]
        : await _client
            .from('groups')
            .select('id,name,avatar_path')
            .inFilter('id', groupIds);
    final groupById = <String, Map<String, dynamic>>{
      for (final group in groups)
        group['id'].toString(): Map<String, dynamic>.from(group),
    };
    final latestMessages = await _client
        .from('messages')
        .select('conversation_id,body,created_at')
        .inFilter('conversation_id', conversationIds)
        .order('created_at', ascending: false)
        .limit(300);
    final latestByConversation = <String, Map<String, dynamic>>{};
    for (final message in latestMessages) {
      final id = message['conversation_id'].toString();
      latestByConversation.putIfAbsent(id, () => Map<String, dynamic>.from(message));
    }
    return conversations.map((row) {
      final id = row['id'].toString();
      final groupId = row['group_id']?.toString();
      final isGroup = groupId != null;
      final peerId = isGroup ? groupId : peerByConversation[id];
      final profile = peerId == null ? null : profileById[peerId];
      final group = groupId == null ? null : groupById[groupId];
      final latest = latestByConversation[id];
      return <String, dynamic>{
        'id': id,
        'peer_id': peerId ?? id,
        'peer_name': isGroup
            ? (group?['name']?.toString() ?? 'گروه گپینو')
            : (profile?['display_name']?.toString() ?? 'گفت‌وگوی خصوصی'),
        'peer_avatar_url': isGroup ? group?['avatar_path'] : profile?['avatar_path'],
        'last_message': latest?['body'] ?? '',
        'last_message_at': latest?['created_at'] ?? row['created_at'],
        'created_at': row['created_at'],
        'kind': row['kind'],
        'group_id': groupId,
      };
    }).toList(growable: false);
  }

  Future<String> createConversation(String userId) async {
    final peerId = userId.trim();
    if (peerId.isEmpty || peerId == _ownerId) {
      throw Exception('شناسهٔ کاربر مقصد معتبر نیست.');
    }
    final value = await _client.rpc(
      'get_or_create_direct_conversation',
      params: {'p_peer_id': peerId},
    );
    final id = value?.toString().trim() ?? '';
    if (id.isEmpty) throw Exception('گفت‌وگوی خصوصی ایجاد نشد.');
    return id;
  }

  String _cacheKey(String kind, String id, String ownerId) =>
      'gapino_cache_' + ownerId + '_' + kind + '_' + id;

  Future<List<Map<String, dynamic>>> _cachedMessages(String kind, String id) async {
    final ownerId = _ownerId;
    if (ownerId == null) return [];
    final raw = await _secureStorage.read(key: _cacheKey(kind, id, ownerId));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveMessages(
    String kind,
    String id,
    List<Map<String, dynamic>> items, {
    String? ownerId,
  }) async {
    final cacheOwner = ownerId ?? _ownerId;
    if (cacheOwner == null) return;
    final bounded = items.length > 200
        ? items.skip(items.length - 200).toList(growable: false)
        : items;
    await _secureStorage.write(
      key: _cacheKey(kind, id, cacheOwner),
      value: jsonEncode(bounded),
    );
  }

  Future<List<Map<String, dynamic>>> _readQueue() async {
    final raw = await _secureStorage.read(key: 'gapino_outbox');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _withOutboxWriteLock(
    Future<void> Function() action,
  ) {
    final previous = _outboxWriteLock;
    final release = Completer<void>();
    _outboxWriteLock = release.future;
    return () async {
      await previous;
      try {
        await action();
      } finally {
        release.complete();
      }
    }();
  }

  Future<void> _enqueue(String kind, String destinationId, String text) async {
    final ownerId = _ownerId;
    if (ownerId == null) throw Exception('برای ارسال پیام ابتدا وارد حساب شوید.');
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw Exception('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }
    await _withOutboxWriteLock(() async {
      final queue = await _readQueue();
      if (queue.length >= 100) {
        throw Exception('صف آفلاین پر شده است؛ پس از اتصال دوباره پیام‌ها را ارسال کن.');
      }
      final clientId = DateTime.now().microsecondsSinceEpoch.toString() +
          '_' + queue.length.toString();
      queue.add({
        'kind': kind,
        'destination_id': destinationId,
        'body': body,
        'client_message_id': clientId,
        'owner_id': ownerId,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await _secureStorage.write(
        key: 'gapino_outbox',
        value: jsonEncode(queue),
      );
    });
  }

  Future<void> sendRoomMessage(String roomId, String text) async {
    await _enqueue('room', roomId, text);
    unawaited(flushOutbox());
  }

  Future<void> sendPrivateMessage(String conversationId, String text) async {
    await _enqueue('conversation', conversationId, text);
    unawaited(flushOutbox());
  }

  Future<void> flushOutbox() async {
    if (_flushingOutbox || !isLoggedIn) return;
    final flushOwner = _ownerId;
    if (flushOwner == null) return;
    _flushingOutbox = true;
    try {
      final queue = await _readQueue();
      final remaining = <Map<String, dynamic>>[];
      final processedIds = <String>{};
      for (var i = 0; i < queue.length; i++) {
        final item = queue[i];
        if (item['owner_id']?.toString() != flushOwner) {
          remaining.add(item);
          continue;
        }
        final kind = item['kind']?.toString() ?? '';
        final destination = item['destination_id']?.toString() ?? '';
        final body = item['body']?.toString() ?? '';
        final clientId = item['client_message_id']?.toString() ?? '';
        if ((kind != 'room' && kind != 'conversation') ||
            destination.isEmpty || body.isEmpty || clientId.isEmpty) {
          remaining.add(item);
          continue;
        }
        try {
          final conversationId = kind == 'room'
              ? await _groupConversationId(destination)
              : destination;
          await _client.from('messages').upsert({
            'conversation_id': conversationId,
            'sender_id': flushOwner,
            'body': body,
            'message_type': 'text',
            'client_message_id': clientId,
          }, onConflict: 'sender_id,client_message_id', ignoreDuplicates: true);
          processedIds.add(clientId);
        } catch (_) {
          remaining.addAll(queue.skip(i));
          break;
        }
      }
      await _withOutboxWriteLock(() async {
        final latest = await _readQueue();
        final remainingIds = remaining
            .map((item) => item['client_message_id']?.toString())
            .whereType<String>()
            .toSet();
        final merged = <Map<String, dynamic>>[
          ...remaining,
          ...latest.where((item) {
            final id = item['client_message_id']?.toString();
            return id == null ||
                (!processedIds.contains(id) && !remainingIds.contains(id));
          }),
        ];
        await _secureStorage.write(
          key: 'gapino_outbox',
          value: jsonEncode(merged),
        );
      });
    } finally {
      _flushingOutbox = false;
    }
  }

  Future<Map<String, dynamic>> _fetchMessagePage(
    String conversationId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    if (limit < 1 || limit > 100) throw Exception('اندازهٔ صفحه معتبر نیست.');
    var query = _client
        .from('messages')
        .select('id,sender_id,conversation_id,body,message_type,created_at,client_message_id,edited_at,deleted_at')
        .eq('conversation_id', conversationId);
    if (beforeCreatedAt != null && beforeId != null) {
      final safeTime = beforeCreatedAt.replaceAll(',', '');
      final safeId = beforeId.replaceAll(',', '');
      query = query.or(
        'created_at.lt.' + safeTime +
        ',and(created_at.eq.' + safeTime + ',id.lt.' + safeId + ')',
      );
    }
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit + 1);
    final hasMore = rows.length > limit;
    final page = rows.take(limit)
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
    final cursor = page.isEmpty ? null : {
      'before_created_at': page.last['created_at'],
      'before_id': page.last['id'],
    };
    return {
      'conversation_id': conversationId,
      'messages': page,
      'has_more': hasMore,
      'next_cursor': hasMore ? cursor : null,
    };
  }

  Future<Map<String, dynamic>> fetchConversationMessagesPage(
    String conversationId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final id = conversationId.trim();
    if (id.isEmpty) throw Exception('شناسهٔ گفت‌وگو معتبر نیست.');
    final result = await _fetchMessagePage(
      id,
      beforeCreatedAt: beforeCreatedAt,
      beforeId: beforeId,
      limit: limit,
    );
    final cached = await _cachedMessages('conversation', id);
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [
      ...cached,
      ...(result['messages'] as List).cast<Map<String, dynamic>>(),
    ]) {
      final messageId = message['id']?.toString() ??
          message['client_message_id']?.toString() ?? '';
      if (messageId.isNotEmpty) merged[messageId] = message;
    }
    final combined = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(1970)));
    await _saveMessages('conversation', id, combined);
    return result;
  }

  Future<Map<String, dynamic>> fetchRoomMessagesPage(
    String roomId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final groupId = roomId.trim();
    if (groupId.isEmpty) throw Exception('شناسهٔ گروه معتبر نیست.');
    final conversationId = await _groupConversationId(groupId);
    final result = await _fetchMessagePage(
      conversationId,
      beforeCreatedAt: beforeCreatedAt,
      beforeId: beforeId,
      limit: limit,
    );
    final cached = await _cachedMessages('room', groupId);
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [
      ...cached,
      ...(result['messages'] as List).cast<Map<String, dynamic>>(),
    ]) {
      final messageId = message['id']?.toString() ??
          message['client_message_id']?.toString() ?? '';
      if (messageId.isNotEmpty) merged[messageId] = message;
    }
    final combined = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(1970)));
    await _saveMessages('room', groupId, combined);
    return result;
  }

  Future<List<Map<String, dynamic>>> fetchConversationMessages(String id) async {
    final page = await fetchConversationMessagesPage(id, limit: 100);
    return (page['messages'] as List)
        .cast<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<void> _refreshRemoteMessages(String kind, String id) async {
    try {
      if (kind == 'room') {
        await fetchRoomMessagesPage(id, limit: 100);
      } else {
        await fetchConversationMessagesPage(id, limit: 100);
      }
      unawaited(flushOutbox());
    } catch (_) {
      // Keep the last account-scoped cache available while offline.
    }
  }

  Future<List<Map<String, dynamic>>> _withPending(
    String kind,
    String id,
    List<Map<String, dynamic>> serverItems,
  ) async {
    final ownerId = _ownerId;
    final queue = await _readQueue();
    final pending = queue
        .where((item) =>
            ownerId != null &&
            item['owner_id']?.toString() == ownerId &&
            item['kind'] == kind &&
            item['destination_id']?.toString() == id)
        .map((item) => <String, dynamic>{
              'id': item['client_message_id'],
              'client_message_id': item['client_message_id'],
              'body': item['body'],
              'created_at': item['created_at'],
              'status': 'pending',
              'sender_id': ownerId,
            })
        .toList();
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [...serverItems, ...pending]) {
      final key = (message['id'] ??
              message['client_message_id'] ??
              message['created_at'])
          .toString();
      merged[key] = message;
    }
    final result = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(1970)));
    return result;
  }

  Future<List<Map<String, dynamic>>> messages(String groupId) async {
    final cached = await _cachedMessages('room', groupId);
    unawaited(_refreshRemoteMessages('room', groupId));
    return _withPending('room', groupId, cached);
  }

  Future<List<Map<String, dynamic>>> conversationMessages(String conversationId) async {
    final cached = await _cachedMessages('conversation', conversationId);
    unawaited(_refreshRemoteMessages('conversation', conversationId));
    return _withPending('conversation', conversationId, cached);
  }

  Future<List<Map<String, dynamic>>> searchProfiles(String query) async {
    final userId = _ownerId;
    final term = query.trim().replaceFirst(RegExp(r'^@'), '');
    if (userId == null) throw Exception('برای جست‌وجوی اعضا ابتدا وارد حساب شوید.');
    if (term.length < 3 || term.length > 24 ||
        !RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(term)) {
      throw Exception('نام کاربری باید ۳ تا ۲۴ نویسه و شامل حروف، عدد یا زیرخط باشد.');
    }
    final rows = await _client.rpc(
      'search_profiles',
      params: {'p_query': term},
    );
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> findUserByUsername(String value) async {
    final results = await searchProfiles(value);
    if (results.isEmpty) throw Exception('عضوی با این نام کاربری پیدا نشد.');
    if (results.length > 1) throw Exception('چند عضو پیدا شد؛ نام کاربری دقیق‌تری وارد کنید.');
    return results.single;
  }

  Future<Map<String, dynamic>> findUserByPhone(String value) =>
      findUserByUsername(value);

  Future<List<String>> fetchFollowingIds() async {
    final userId = _ownerId;
    if (userId == null) return [];
    final rows = await _client
        .from('follows')
        .select('followed_id')
        .eq('follower_id', userId)
        .eq('status', 'accepted');
    return rows.map((row) => row['followed_id'].toString()).toList();
  }

  Future<List<Map<String, dynamic>>> fetchStories() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('stories')
        .select('id,author_id,body,media_path,visibility,expires_at,created_at')
        .gt('expires_at', now)
        .order('created_at', ascending: false)
        .limit(100);
    final authorIds = rows
        .map((row) => row['author_id'].toString())
        .toSet()
        .toList(growable: false);
    final profiles = authorIds.isEmpty
        ? <dynamic>[]
        : await _client
            .from('profiles')
            .select('id,display_name,avatar_path')
            .inFilter('id', authorIds);
    final profileById = <String, Map<String, dynamic>>{
      for (final profile in profiles)
        profile['id'].toString(): Map<String, dynamic>.from(profile),
    };
    return rows.map((row) {
      final item = Map<String, dynamic>.from(row);
      final profile = profileById[item['author_id'].toString()];
      return {
        ...item,
        'author_name': profile?['display_name'] ?? 'عضو گپینو',
        'author_avatar_path': profile?['avatar_path'],
      };
    }).toList();
  }

  Future<Map<String, String>> fetchFollowStatuses() async {
    final userId = _ownerId;
    if (userId == null) return {};
    final rows = await _client
        .from('follows')
        .select('followed_id,status')
        .eq('follower_id', userId);
    return {
      for (final row in rows)
        row['followed_id'].toString(): row['status'].toString(),
    };
  }

  Future<List<Map<String, dynamic>>> fetchIncomingFollowRequests() async {
    final rows = await _client.rpc('get_follow_requests');
    return (rows as List)
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<void> respondToFollowRequest(
    String followerId, {
    required bool accept,
  }) async {
    final userId = _ownerId;
    if (userId == null) throw Exception('ابتدا وارد حساب شوید.');
    await _client.from('follows').update({
      'status': accept ? 'accepted' : 'rejected',
    }).eq('follower_id', followerId)
      .eq('followed_id', userId)
      .eq('status', 'pending');
  }

  Future<List<Map<String, dynamic>>> fetchFollowingProfiles() async {
    final userId = _ownerId;
    if (userId == null) return [];
    final rows = await _client
        .from('follows')
        .select('followed_id')
        .eq('follower_id', userId)
        .eq('status', 'accepted');
    final ids = rows
        .map((row) => row['followed_id'].toString())
        .toList(growable: false);
    if (ids.isEmpty) return [];
    final profiles = await _client
        .from('profiles')
        .select('id,username,display_name,avatar_path,visibility')
        .inFilter('id', ids);
    return profiles.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> updateStory(
    String storyId,
    String body,
  ) async {
    final text = body.trim();
    if (text.isEmpty || text.length > 1000) {
      throw Exception('متن استوری باید بین ۱ تا ۱۰۰۰ نویسه باشد.');
    }
    final row = await _client.from('stories').update({
      'body': text,
    }).eq('id', storyId).select().single();
    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> createStory(
    String body, {
    String visibility = 'followers',
    Duration lifetime = const Duration(hours: 24),
  }) async {
    final userId = _ownerId;
    final text = body.trim();
    if (userId == null) throw Exception('برای انتشار استوری ابتدا وارد حساب شوید.');
    if (text.isEmpty || text.length > 1000) {
      throw Exception('متن استوری باید بین ۱ تا ۱۰۰۰ نویسه باشد.');
    }
    if (!const {'public', 'followers', 'private'}.contains(visibility)) {
      throw Exception('مخاطبان استوری معتبر نیستند.');
    }
    final safeLifetime = lifetime.inHours.clamp(1, 168).toInt();
    final row = await _client.from('stories').insert({
      'author_id': userId,
      'body': text,
      'visibility': visibility,
      'expires_at': DateTime.now().toUtc()
          .add(Duration(hours: safeLifetime))
          .toIso8601String(),
    }).select().single();
    return Map<String, dynamic>.from(row);
  }

  Future<void> deleteStory(String storyId) async {
    await _client.from('stories').delete().eq('id', storyId);
  }

  Future<void> followUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null || ownId == userId) {
      throw Exception('امکان دنبال‌کردن این حساب وجود ندارد.');
    }
    await _client.from('follows').upsert({
      'follower_id': ownId,
      'followed_id': userId,
    }, onConflict: 'follower_id,followed_id', ignoreDuplicates: true);
  }

  Future<void> unfollowUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null) throw Exception('ابتدا وارد حساب شوید.');
    await _client.from('follows').delete()
        .eq('follower_id', ownId)
        .eq('followed_id', userId);
  }

  Future<List<String>> fetchBlockedIds() async {
    final ownId = _ownerId;
    if (ownId == null) return [];
    final rows = await _client.from('blocks')
        .select('blocked_id')
        .eq('blocker_id', ownId);
    return rows.map((row) => row['blocked_id'].toString()).toList();
  }

  Future<void> blockUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null || ownId == userId) {
      throw Exception('امکان مسدودسازی این حساب وجود ندارد.');
    }
    await _client.from('blocks').upsert({
      'blocker_id': ownId,
      'blocked_id': userId,
    }, onConflict: 'blocker_id,blocked_id', ignoreDuplicates: true);
  }

  Future<void> unblockUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null) throw Exception('ابتدا وارد حساب شوید.');
    await _client.from('blocks').delete()
        .eq('blocker_id', ownId)
        .eq('blocked_id', userId);
  }

  Future<List<Map<String, dynamic>>> fetchNotifications({int limit = 50}) async {
    final rows = await _client.from('notifications')
        .select('id,actor_id,kind,title,body,target_type,target_id,read_at,created_at')
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client.from('notifications').update({
      'read_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', notificationId);
  }

  Future<Map<String, dynamic>> submitReport({
    String? targetUserId,
    String? messageId,
    required String reason,
  }) async {
    final userId = _ownerId;
    final details = reason.trim();
    final target = targetUserId?.trim() ?? '';
    final message = messageId?.trim() ?? '';
    if (userId == null) throw Exception('برای ثبت گزارش ابتدا وارد حساب شوید.');
    if ((target.isEmpty) == (message.isEmpty) ||
        details.length < 5 || details.length > 1000) {
      throw Exception('اطلاعات گزارش معتبر نیست.');
    }
    String type;
    String? targetId;
    String? targetPeer;
    if (target.isNotEmpty) {
      type = 'user';
      targetPeer = target;
    } else {
      type = 'message';
      targetId = message;
      final source = await _client.from('messages')
          .select('sender_id')
          .eq('id', message)
          .single();
      targetPeer = source['sender_id']?.toString();
    }
    final row = await _client.from('reports').insert({
      'reporter_id': userId,
      'target_type': type,
      'target_id': targetId,
      'target_user_id': targetPeer,
      'reason': type + '_report',
      'details': details,
    }).select().single();
    return Map<String, dynamic>.from(row);
  }

  Future<List<Map<String, dynamic>>> fetchModerationReports({
    String status = 'pending',
    int limit = 50,
  }) async {
    await me();
    if (currentUser?['is_admin'] != true) {
      throw Exception('این بخش فقط برای مدیران و ناظران مجاز است.');
    }
    final normalized = status == 'open' ? 'pending' :
        (status == 'dismissed' ? 'rejected' : status);
    var query = _client.from('reports').select();
    if (normalized != 'all') query = query.eq('status', normalized);
    final rows = await query.order('created_at', ascending: true)
        .limit(limit.clamp(1, 100).toInt());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> updateModerationReportStatus({
    required String reportId,
    required String status,
  }) async {
    await me();
    if (currentUser?['is_admin'] != true) {
      throw Exception('این عملیات فقط برای مدیران و ناظران مجاز است.');
    }
    final normalized = status == 'dismissed' ? 'rejected' : status;
    if (!const {'reviewing', 'resolved', 'rejected'}.contains(normalized)) {
      throw Exception('وضعیت انتخاب‌شده معتبر نیست.');
    }
    final row = await _client.from('reports').update({
      'status': normalized,
    }).eq('id', reportId).select().single();
    return Map<String, dynamic>.from(row);
  }
}
).hasMatch(handle)) {
      throw Exception('نام کاربری باید ۳ تا ۲۴ نویسه و شامل حروف، عدد یا زیرخط باشد.');
    }
    if (!const {'public', 'private'}.contains(visibility)) {
      throw Exception('سطح حریم خصوصی معتبر نیست.');
    }
    final row = await _client.from('profiles').update({
      'display_name': name,
      'bio': description,
      'username': handle.toLowerCase(),
      'visibility': visibility,
      'discoverable_by_username': discoverableByUsername,
    }).eq('id', userId).select().single();
    final user = _client.auth.currentUser;
    currentUser = {
      ...Map<String, dynamic>.from(row),
      'phone': user?.phone,
      'avatar_url': row['avatar_path'],
      'is_admin': user?.appMetadata['role'] == 'admin' ||
          user?.appMetadata['role'] == 'moderator',
    };
    return currentUser!;
  }

  Future<List<Map<String, dynamic>>> rooms() async {
    final rows = await _client
        .from('groups')
        .select('id,name,description,created_at,visibility')
        .eq('visibility', 'public')
        .order('created_at', ascending: false)
        .limit(100);
    return rows.map((row) {
      final item = Map<String, dynamic>.from(row);
      return {
        ...item,
        'title': item['name'],
        'room_type': 'public_group',
      };
    }).toList(growable: false);
  }

  Future<Map<String, dynamic>> createRoom({
    required String title,
    String description = '',
  }) async {
    final userId = _ownerId;
    if (userId == null) throw Exception('برای ایجاد اتاق ابتدا وارد حساب شوید.');
    final name = title.trim();
    final bio = description.trim();
    if (name.length < 2 || name.length > 80 || bio.length > 1000) {
      throw Exception('عنوان باید ۲ تا ۸۰ و توضیح حداکثر ۱۰۰۰ نویسه باشد.');
    }
    final group = await _client.from('groups').insert({
      'owner_id': userId,
      'name': name,
      'description': bio,
      'visibility': 'public',
    }).select().single();
    final groupId = group['id'].toString();
    await _client.rpc(
      'get_or_create_group_conversation',
      params: {'p_group_id': groupId},
    );
    return {
      ...Map<String, dynamic>.from(group),
      'title': name,
    };
  }

  Future<String> _groupConversationId(String groupId) async {
    final value = await _client.rpc(
      'get_or_create_group_conversation',
      params: {'p_group_id': groupId},
    );
    final id = value?.toString().trim() ?? '';
    if (id.isEmpty) throw Exception('گفت‌وگوی گروه در سرور ایجاد نشد.');
    return id;
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final userId = _ownerId;
    if (userId == null) throw Exception('برای دریافت گفت‌وگوها ابتدا وارد حساب شوید.');
    final memberships = await _client
        .from('conversation_members')
        .select('conversation_id')
        .eq('user_id', userId)
        .limit(300);
    final ids = memberships
        .map((row) => row['conversation_id'].toString())
        .toSet()
        .toList(growable: false);
    if (ids.isEmpty) return const [];
    final conversations = await _client
        .from('conversations')
        .select('id,kind,group_id,created_at')
        .inFilter('id', ids)
        .order('created_at', ascending: false)
        .limit(100);
    final conversationIds = conversations
        .map((row) => row['id'].toString())
        .toList(growable: false);
    final members = await _client
        .from('conversation_members')
        .select('conversation_id,user_id')
        .inFilter('conversation_id', conversationIds);
    final peerByConversation = <String, String>{};
    for (final member in members) {
      final conversationId = member['conversation_id'].toString();
      final memberId = member['user_id'].toString();
      if (memberId != userId) peerByConversation[conversationId] = memberId;
    }
    final peerIds = peerByConversation.values.toSet().toList(growable: false);
    final profiles = peerIds.isEmpty
        ? <dynamic>[]
        : await _client
            .from('profiles')
            .select('id,display_name,avatar_path')
            .inFilter('id', peerIds);
    final profileById = <String, Map<String, dynamic>>{
      for (final profile in profiles)
        profile['id'].toString(): Map<String, dynamic>.from(profile),
    };
    final groupIds = conversations
        .where((row) => row['group_id'] != null)
        .map((row) => row['group_id'].toString())
        .toSet()
        .toList(growable: false);
    final groups = groupIds.isEmpty
        ? <dynamic>[]
        : await _client
            .from('groups')
            .select('id,name,avatar_path')
            .inFilter('id', groupIds);
    final groupById = <String, Map<String, dynamic>>{
      for (final group in groups)
        group['id'].toString(): Map<String, dynamic>.from(group),
    };
    final latestMessages = await _client
        .from('messages')
        .select('conversation_id,body,created_at')
        .inFilter('conversation_id', conversationIds)
        .order('created_at', ascending: false)
        .limit(300);
    final latestByConversation = <String, Map<String, dynamic>>{};
    for (final message in latestMessages) {
      final id = message['conversation_id'].toString();
      latestByConversation.putIfAbsent(id, () => Map<String, dynamic>.from(message));
    }
    return conversations.map((row) {
      final id = row['id'].toString();
      final groupId = row['group_id']?.toString();
      final isGroup = groupId != null;
      final peerId = isGroup ? groupId : peerByConversation[id];
      final profile = peerId == null ? null : profileById[peerId];
      final group = groupId == null ? null : groupById[groupId];
      final latest = latestByConversation[id];
      return <String, dynamic>{
        'id': id,
        'peer_id': peerId ?? id,
        'peer_name': isGroup
            ? (group?['name']?.toString() ?? 'گروه گپینو')
            : (profile?['display_name']?.toString() ?? 'گفت‌وگوی خصوصی'),
        'peer_avatar_url': isGroup ? group?['avatar_path'] : profile?['avatar_path'],
        'last_message': latest?['body'] ?? '',
        'last_message_at': latest?['created_at'] ?? row['created_at'],
        'created_at': row['created_at'],
        'kind': row['kind'],
        'group_id': groupId,
      };
    }).toList(growable: false);
  }

  Future<String> createConversation(String userId) async {
    final peerId = userId.trim();
    if (peerId.isEmpty || peerId == _ownerId) {
      throw Exception('شناسهٔ کاربر مقصد معتبر نیست.');
    }
    final value = await _client.rpc(
      'get_or_create_direct_conversation',
      params: {'p_peer_id': peerId},
    );
    final id = value?.toString().trim() ?? '';
    if (id.isEmpty) throw Exception('گفت‌وگوی خصوصی ایجاد نشد.');
    return id;
  }

  String _cacheKey(String kind, String id, String ownerId) =>
      'gapino_cache_' + ownerId + '_' + kind + '_' + id;

  Future<List<Map<String, dynamic>>> _cachedMessages(String kind, String id) async {
    final ownerId = _ownerId;
    if (ownerId == null) return [];
    final raw = await _secureStorage.read(key: _cacheKey(kind, id, ownerId));
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveMessages(
    String kind,
    String id,
    List<Map<String, dynamic>> items, {
    String? ownerId,
  }) async {
    final cacheOwner = ownerId ?? _ownerId;
    if (cacheOwner == null) return;
    final bounded = items.length > 200
        ? items.skip(items.length - 200).toList(growable: false)
        : items;
    await _secureStorage.write(
      key: _cacheKey(kind, id, cacheOwner),
      value: jsonEncode(bounded),
    );
  }

  Future<List<Map<String, dynamic>>> _readQueue() async {
    final raw = await _secureStorage.read(key: 'gapino_outbox');
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _withOutboxWriteLock(
    Future<void> Function() action,
  ) {
    final previous = _outboxWriteLock;
    final release = Completer<void>();
    _outboxWriteLock = release.future;
    return () async {
      await previous;
      try {
        await action();
      } finally {
        release.complete();
      }
    }();
  }

  Future<void> _enqueue(String kind, String destinationId, String text) async {
    final ownerId = _ownerId;
    if (ownerId == null) throw Exception('برای ارسال پیام ابتدا وارد حساب شوید.');
    final body = text.trim();
    if (body.isEmpty || body.length > 5000) {
      throw Exception('متن پیام باید بین ۱ تا ۵۰۰۰ نویسه باشد.');
    }
    await _withOutboxWriteLock(() async {
      final queue = await _readQueue();
      if (queue.length >= 100) {
        throw Exception('صف آفلاین پر شده است؛ پس از اتصال دوباره پیام‌ها را ارسال کن.');
      }
      final clientId = DateTime.now().microsecondsSinceEpoch.toString() +
          '_' + queue.length.toString();
      queue.add({
        'kind': kind,
        'destination_id': destinationId,
        'body': body,
        'client_message_id': clientId,
        'owner_id': ownerId,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      });
      await _secureStorage.write(
        key: 'gapino_outbox',
        value: jsonEncode(queue),
      );
    });
  }

  Future<void> sendRoomMessage(String roomId, String text) async {
    await _enqueue('room', roomId, text);
    unawaited(flushOutbox());
  }

  Future<void> sendPrivateMessage(String conversationId, String text) async {
    await _enqueue('conversation', conversationId, text);
    unawaited(flushOutbox());
  }

  Future<void> flushOutbox() async {
    if (_flushingOutbox || !isLoggedIn) return;
    final flushOwner = _ownerId;
    if (flushOwner == null) return;
    _flushingOutbox = true;
    try {
      final queue = await _readQueue();
      final remaining = <Map<String, dynamic>>[];
      final processedIds = <String>{};
      for (var i = 0; i < queue.length; i++) {
        final item = queue[i];
        if (item['owner_id']?.toString() != flushOwner) {
          remaining.add(item);
          continue;
        }
        final kind = item['kind']?.toString() ?? '';
        final destination = item['destination_id']?.toString() ?? '';
        final body = item['body']?.toString() ?? '';
        final clientId = item['client_message_id']?.toString() ?? '';
        if ((kind != 'room' && kind != 'conversation') ||
            destination.isEmpty || body.isEmpty || clientId.isEmpty) {
          remaining.add(item);
          continue;
        }
        try {
          final conversationId = kind == 'room'
              ? await _groupConversationId(destination)
              : destination;
          await _client.from('messages').upsert({
            'conversation_id': conversationId,
            'sender_id': flushOwner,
            'body': body,
            'message_type': 'text',
            'client_message_id': clientId,
          }, onConflict: 'sender_id,client_message_id', ignoreDuplicates: true);
          processedIds.add(clientId);
        } catch (_) {
          remaining.addAll(queue.skip(i));
          break;
        }
      }
      await _withOutboxWriteLock(() async {
        final latest = await _readQueue();
        final remainingIds = remaining
            .map((item) => item['client_message_id']?.toString())
            .whereType<String>()
            .toSet();
        final merged = <Map<String, dynamic>>[
          ...remaining,
          ...latest.where((item) {
            final id = item['client_message_id']?.toString();
            return id == null ||
                (!processedIds.contains(id) && !remainingIds.contains(id));
          }),
        ];
        await _secureStorage.write(
          key: 'gapino_outbox',
          value: jsonEncode(merged),
        );
      });
    } finally {
      _flushingOutbox = false;
    }
  }

  Future<Map<String, dynamic>> _fetchMessagePage(
    String conversationId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    if (limit < 1 || limit > 100) throw Exception('اندازهٔ صفحه معتبر نیست.');
    var query = _client
        .from('messages')
        .select('id,sender_id,conversation_id,body,message_type,created_at,client_message_id,edited_at,deleted_at')
        .eq('conversation_id', conversationId);
    if (beforeCreatedAt != null && beforeId != null) {
      final safeTime = beforeCreatedAt.replaceAll(',', '');
      final safeId = beforeId.replaceAll(',', '');
      query = query.or(
        'created_at.lt.' + safeTime +
        ',and(created_at.eq.' + safeTime + ',id.lt.' + safeId + ')',
      );
    }
    final rows = await query
        .order('created_at', ascending: false)
        .order('id', ascending: false)
        .limit(limit + 1);
    final hasMore = rows.length > limit;
    final page = rows.take(limit)
        .map((row) => Map<String, dynamic>.from(row))
        .toList(growable: false);
    final cursor = page.isEmpty ? null : {
      'before_created_at': page.last['created_at'],
      'before_id': page.last['id'],
    };
    return {
      'conversation_id': conversationId,
      'messages': page,
      'has_more': hasMore,
      'next_cursor': hasMore ? cursor : null,
    };
  }

  Future<Map<String, dynamic>> fetchConversationMessagesPage(
    String conversationId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final id = conversationId.trim();
    if (id.isEmpty) throw Exception('شناسهٔ گفت‌وگو معتبر نیست.');
    final result = await _fetchMessagePage(
      id,
      beforeCreatedAt: beforeCreatedAt,
      beforeId: beforeId,
      limit: limit,
    );
    final cached = await _cachedMessages('conversation', id);
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [
      ...cached,
      ...(result['messages'] as List).cast<Map<String, dynamic>>(),
    ]) {
      final messageId = message['id']?.toString() ??
          message['client_message_id']?.toString() ?? '';
      if (messageId.isNotEmpty) merged[messageId] = message;
    }
    final combined = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(1970)));
    await _saveMessages('conversation', id, combined);
    return result;
  }

  Future<Map<String, dynamic>> fetchRoomMessagesPage(
    String roomId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final groupId = roomId.trim();
    if (groupId.isEmpty) throw Exception('شناسهٔ گروه معتبر نیست.');
    final conversationId = await _groupConversationId(groupId);
    final result = await _fetchMessagePage(
      conversationId,
      beforeCreatedAt: beforeCreatedAt,
      beforeId: beforeId,
      limit: limit,
    );
    final cached = await _cachedMessages('room', groupId);
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [
      ...cached,
      ...(result['messages'] as List).cast<Map<String, dynamic>>(),
    ]) {
      final messageId = message['id']?.toString() ??
          message['client_message_id']?.toString() ?? '';
      if (messageId.isNotEmpty) merged[messageId] = message;
    }
    final combined = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(1970)));
    await _saveMessages('room', groupId, combined);
    return result;
  }

  Future<List<Map<String, dynamic>>> fetchConversationMessages(String id) async {
    final page = await fetchConversationMessagesPage(id, limit: 100);
    return (page['messages'] as List)
        .cast<Map<String, dynamic>>()
        .toList(growable: false);
  }

  Future<void> _refreshRemoteMessages(String kind, String id) async {
    try {
      if (kind == 'room') {
        await fetchRoomMessagesPage(id, limit: 100);
      } else {
        await fetchConversationMessagesPage(id, limit: 100);
      }
      unawaited(flushOutbox());
    } catch (_) {
      // Keep the last account-scoped cache available while offline.
    }
  }

  Future<List<Map<String, dynamic>>> _withPending(
    String kind,
    String id,
    List<Map<String, dynamic>> serverItems,
  ) async {
    final ownerId = _ownerId;
    final queue = await _readQueue();
    final pending = queue
        .where((item) =>
            ownerId != null &&
            item['owner_id']?.toString() == ownerId &&
            item['kind'] == kind &&
            item['destination_id']?.toString() == id)
        .map((item) => <String, dynamic>{
              'id': item['client_message_id'],
              'client_message_id': item['client_message_id'],
              'body': item['body'],
              'created_at': item['created_at'],
              'status': 'pending',
              'sender_id': ownerId,
            })
        .toList();
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [...serverItems, ...pending]) {
      final key = (message['id'] ??
              message['client_message_id'] ??
              message['created_at'])
          .toString();
      merged[key] = message;
    }
    final result = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(a['created_at']?.toString() ?? '') ??
              DateTime(1970))
          .compareTo(DateTime.tryParse(b['created_at']?.toString() ?? '') ??
              DateTime(1970)));
    return result;
  }

  Future<List<Map<String, dynamic>>> messages(String groupId) async {
    final cached = await _cachedMessages('room', groupId);
    unawaited(_refreshRemoteMessages('room', groupId));
    return _withPending('room', groupId, cached);
  }

  Future<List<Map<String, dynamic>>> conversationMessages(String conversationId) async {
    final cached = await _cachedMessages('conversation', conversationId);
    unawaited(_refreshRemoteMessages('conversation', conversationId));
    return _withPending('conversation', conversationId, cached);
  }

  Future<List<Map<String, dynamic>>> searchProfiles(String query) async {
    final userId = _ownerId;
    final term = query.trim().replaceFirst(RegExp(r'^@'), '');
    if (userId == null) throw Exception('برای جست‌وجوی اعضا ابتدا وارد حساب شوید.');
    if (term.length < 3 || term.length > 24 ||
        !RegExp(r'^[a-zA-Z0-9_]+$').hasMatch(term)) {
      throw Exception('نام کاربری باید ۳ تا ۲۴ نویسه و شامل حروف، عدد یا زیرخط باشد.');
    }
    final rows = await _client
        .from('profiles')
        .select('id,username,display_name,avatar_path,visibility')
        .ilike('username', '%' + term + '%')
        .neq('id', userId)
        .limit(20);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> findUserByUsername(String value) async {
    final results = await searchProfiles(value);
    if (results.isEmpty) throw Exception('عضوی با این نام کاربری پیدا نشد.');
    if (results.length > 1) throw Exception('چند عضو پیدا شد؛ نام کاربری دقیق‌تری وارد کنید.');
    return results.single;
  }

  Future<Map<String, dynamic>> findUserByPhone(String value) =>
      findUserByUsername(value);

  Future<List<String>> fetchFollowingIds() async {
    final userId = _ownerId;
    if (userId == null) return [];
    final rows = await _client
        .from('follows')
        .select('followed_id')
        .eq('follower_id', userId)
        .eq('status', 'accepted');
    return rows.map((row) => row['followed_id'].toString()).toList();
  }

  Future<List<Map<String, dynamic>>> fetchStories() async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client
        .from('stories')
        .select('id,author_id,body,media_path,visibility,expires_at,created_at')
        .gt('expires_at', now)
        .order('created_at', ascending: false)
        .limit(100);
    final authorIds = rows
        .map((row) => row['author_id'].toString())
        .toSet()
        .toList(growable: false);
    final profiles = authorIds.isEmpty
        ? <dynamic>[]
        : await _client
            .from('profiles')
            .select('id,display_name,avatar_path')
            .inFilter('id', authorIds);
    final profileById = <String, Map<String, dynamic>>{
      for (final profile in profiles)
        profile['id'].toString(): Map<String, dynamic>.from(profile),
    };
    return rows.map((row) {
      final item = Map<String, dynamic>.from(row);
      final profile = profileById[item['author_id'].toString()];
      return {
        ...item,
        'author_name': profile?['display_name'] ?? 'عضو گپینو',
        'author_avatar_path': profile?['avatar_path'],
      };
    }).toList();
  }

  Future<List<Map<String, dynamic>>> fetchFollowingProfiles() async {
    final userId = _ownerId;
    if (userId == null) return [];
    final rows = await _client
        .from('follows')
        .select('followed_id')
        .eq('follower_id', userId)
        .eq('status', 'accepted');
    final ids = rows
        .map((row) => row['followed_id'].toString())
        .toList(growable: false);
    if (ids.isEmpty) return [];
    final profiles = await _client
        .from('profiles')
        .select('id,username,display_name,avatar_path,visibility')
        .inFilter('id', ids);
    return profiles.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> updateStory(
    String storyId,
    String body,
  ) async {
    final text = body.trim();
    if (text.isEmpty || text.length > 1000) {
      throw Exception('متن استوری باید بین ۱ تا ۱۰۰۰ نویسه باشد.');
    }
    final row = await _client.from('stories').update({
      'body': text,
    }).eq('id', storyId).select().single();
    return Map<String, dynamic>.from(row);
  }

  Future<Map<String, dynamic>> createStory(
    String body, {
    String visibility = 'followers',
    Duration lifetime = const Duration(hours: 24),
  }) async {
    final userId = _ownerId;
    final text = body.trim();
    if (userId == null) throw Exception('برای انتشار استوری ابتدا وارد حساب شوید.');
    if (text.isEmpty || text.length > 1000) {
      throw Exception('متن استوری باید بین ۱ تا ۱۰۰۰ نویسه باشد.');
    }
    if (!const {'public', 'followers', 'private'}.contains(visibility)) {
      throw Exception('مخاطبان استوری معتبر نیستند.');
    }
    final safeLifetime = lifetime.inHours.clamp(1, 168).toInt();
    final row = await _client.from('stories').insert({
      'author_id': userId,
      'body': text,
      'visibility': visibility,
      'expires_at': DateTime.now().toUtc()
          .add(Duration(hours: safeLifetime))
          .toIso8601String(),
    }).select().single();
    return Map<String, dynamic>.from(row);
  }

  Future<void> deleteStory(String storyId) async {
    await _client.from('stories').delete().eq('id', storyId);
  }

  Future<void> followUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null || ownId == userId) {
      throw Exception('امکان دنبال‌کردن این حساب وجود ندارد.');
    }
    await _client.from('follows').upsert({
      'follower_id': ownId,
      'followed_id': userId,
    }, onConflict: 'follower_id,followed_id', ignoreDuplicates: true);
  }

  Future<void> unfollowUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null) throw Exception('ابتدا وارد حساب شوید.');
    await _client.from('follows').delete()
        .eq('follower_id', ownId)
        .eq('followed_id', userId);
  }

  Future<List<String>> fetchBlockedIds() async {
    final ownId = _ownerId;
    if (ownId == null) return [];
    final rows = await _client.from('blocks')
        .select('blocked_id')
        .eq('blocker_id', ownId);
    return rows.map((row) => row['blocked_id'].toString()).toList();
  }

  Future<void> blockUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null || ownId == userId) {
      throw Exception('امکان مسدودسازی این حساب وجود ندارد.');
    }
    await _client.from('blocks').upsert({
      'blocker_id': ownId,
      'blocked_id': userId,
    }, onConflict: 'blocker_id,blocked_id', ignoreDuplicates: true);
  }

  Future<void> unblockUser(String userId) async {
    final ownId = _ownerId;
    if (ownId == null) throw Exception('ابتدا وارد حساب شوید.');
    await _client.from('blocks').delete()
        .eq('blocker_id', ownId)
        .eq('blocked_id', userId);
  }

  Future<List<Map<String, dynamic>>> fetchNotifications({int limit = 50}) async {
    final rows = await _client.from('notifications')
        .select('id,actor_id,kind,title,body,target_type,target_id,read_at,created_at')
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _client.from('notifications').update({
      'read_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', notificationId);
  }

  Future<Map<String, dynamic>> submitReport({
    String? targetUserId,
    String? messageId,
    required String reason,
  }) async {
    final userId = _ownerId;
    final details = reason.trim();
    final target = targetUserId?.trim() ?? '';
    final message = messageId?.trim() ?? '';
    if (userId == null) throw Exception('برای ثبت گزارش ابتدا وارد حساب شوید.');
    if ((target.isEmpty) == (message.isEmpty) ||
        details.length < 5 || details.length > 1000) {
      throw Exception('اطلاعات گزارش معتبر نیست.');
    }
    String type;
    String? targetId;
    String? targetPeer;
    if (target.isNotEmpty) {
      type = 'user';
      targetPeer = target;
    } else {
      type = 'message';
      targetId = message;
      final source = await _client.from('messages')
          .select('sender_id')
          .eq('id', message)
          .single();
      targetPeer = source['sender_id']?.toString();
    }
    final row = await _client.from('reports').insert({
      'reporter_id': userId,
      'target_type': type,
      'target_id': targetId,
      'target_user_id': targetPeer,
      'reason': type + '_report',
      'details': details,
    }).select().single();
    return Map<String, dynamic>.from(row);
  }

  Future<List<Map<String, dynamic>>> fetchModerationReports({
    String status = 'pending',
    int limit = 50,
  }) async {
    await me();
    if (currentUser?['is_admin'] != true) {
      throw Exception('این بخش فقط برای مدیران و ناظران مجاز است.');
    }
    final normalized = status == 'open' ? 'pending' :
        (status == 'dismissed' ? 'rejected' : status);
    var query = _client.from('reports').select();
    if (normalized != 'all') query = query.eq('status', normalized);
    final rows = await query.order('created_at', ascending: true)
        .limit(limit.clamp(1, 100).toInt());
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> updateModerationReportStatus({
    required String reportId,
    required String status,
  }) async {
    await me();
    if (currentUser?['is_admin'] != true) {
      throw Exception('این عملیات فقط برای مدیران و ناظران مجاز است.');
    }
    final normalized = status == 'dismissed' ? 'rejected' : status;
    if (!const {'reviewing', 'resolved', 'rejected'}.contains(normalized)) {
      throw Exception('وضعیت انتخاب‌شده معتبر نیست.');
    }
    final row = await _client.from('reports').update({
      'status': normalized,
    }).eq('id', reportId).select().single();
    return Map<String, dynamic>.from(row);
  }
}
