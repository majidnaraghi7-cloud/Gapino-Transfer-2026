import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Validates the durable shape of an offline message before any network send.
/// Invalid entries remain in the local queue for recovery; they are never
/// guessed into a different destination type.
bool isValidOutboxEntry(Map<String, dynamic> item) {
  final ownerId = item['owner_user_id'];
  final kind = item['kind'];
  final destinationId = item['destination_id'];
  final body = item['body'];
  final clientMessageId = item['client_message_id'];
  return ownerId is String && ownerId.isNotEmpty &&
      (kind == 'room' || kind == 'conversation') &&
      destinationId is String && destinationId.isNotEmpty &&
      body is String && body.trim().isNotEmpty &&
      clientMessageId is String && clientMessageId.isNotEmpty;
}

/// Validates a stable game reward claim before it is sent to the API.
bool isValidGameRewardClaim({
  required String game,
  required String resultId,
  required bool completed,
  required int score,
}) {
  final validUuid = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89aAbB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}
bool canIssueAuthenticatedRequest({required bool requiresAuth, required bool isLoggedIn}) =>
    !requiresAuth || isLoggedIn;

/// Rejects empty or incomplete abuse reports before they reach the API.
bool isValidReportSubmission({
  String? targetUserId,
  String? messageId,
  required String reason,
}) {
  final hasTarget = targetUserId?.trim().isNotEmpty == true ||
      messageId?.trim().isNotEmpty == true;
  return hasTarget &&
      (targetUserId == null || targetUserId.trim().isNotEmpty) &&
      (messageId == null || messageId.trim().isNotEmpty) &&
      reason.trim().isNotEmpty;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  String? _token;
  Map<String, dynamic>? currentUser;
  bool _flushingOutbox = false;
  bool _outboxSyncFailed = false;
  bool _outboxStorageCorrupt = false;
  bool get hasPendingOutboxSyncIssue => _outboxSyncFailed || _outboxStorageCorrupt;
  Future<void> _outboxLock = Future<void>.value();
  bool get configured {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme == 'https') return true;
    // Permit cleartext only for local development; never send a bearer token
    // to a remote HTTP endpoint.
    return uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1');
  }
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  Future<void> restore() async {
    // Never retain an in-memory account when the persisted profile is absent.
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('gapino_token');
    final raw = prefs.getString('gapino_user');
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic> &&
            decoded['id'] != null &&
            decoded['id'].toString().isNotEmpty) {
          currentUser = decoded;
        } else {
          throw const FormatException('Invalid cached user profile');
        }
      } catch (_) {
        // A corrupt local profile must not crash app startup or leave a
        // token active without a known account identity.
        _token = null;
        currentUser = null;
        await prefs.remove('gapino_token');
        await prefs.remove('gapino_user');
      }
    } else if (_token != null) {
      _token = null;
      await prefs.remove('gapino_token');
    }
    if (isLoggedIn && currentUser != null) unawaited(flushOutbox());
  }

  Future<Map<String, dynamic>> _request(String method, String path, {Map<String, dynamic>? data, bool auth = false, Map<String, String>? extraHeaders}) async {
    if (!canIssueAuthenticatedRequest(requiresAuth: auth, isLoggedIn: isLoggedIn)) {
      throw StateError('برای این عملیات ابتدا وارد حساب کاربری شوید.');
    }
    if (!configured) throw Exception('نشانی سرور هنوز تنظیم نشده است.');
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json', 'Accept': 'application/json'};
    if (auth && isLoggedIn) headers['Authorization'] = 'Bearer $_token';
    if (extraHeaders != null) headers.addAll(extraHeaders);
    late http.Response response;
    if (method == 'GET') {
      response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 8));
    } else {
      response = await http.post(uri, headers: headers, body: jsonEncode(data ?? {})).timeout(const Duration(seconds: 8));
    }
    if (auth && response.statusCode == 401) {
      // A rejected bearer token is no longer a usable local session. Clear
      // memory first so no later request can reuse it, then clean the cache.
      _token = null;
      currentUser = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('gapino_token');
        await prefs.remove('gapino_user');
      } catch (_) {
        // Keep the in-memory session invalid even if disk cleanup is unavailable.
      }
      throw Exception('نشست شما معتبر نیست یا منقضی شده است؛ دوباره وارد شوید.');
    }
    Map<String, dynamic> body;
    try { body = Map<String, dynamic>.from(jsonDecode(response.body)); }
    catch (_) { throw Exception('پاسخ سرور قابل خواندن نیست (${response.statusCode}).'); }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(body['error']?.toString() ?? 'خطای سرور (${response.statusCode})');
    }
    return body;
  }

  Future<void> requestOtp(String phone) async {
    await _request('POST', '/v1/auth/request-otp', data: {'phone': phone});
  }

  Future<void> verifyOtp(String phone, String code) async {
    final result = await _request('POST', '/v1/auth/verify-otp', data: {'phone': phone, 'code': code});
    _token = result['token']?.toString();
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    try {
      final tokenSaved = await prefs.setString('gapino_token', _token!);
      final userSaved = await prefs.setString('gapino_user', jsonEncode(currentUser));
      if (!tokenSaved || !userSaved) {
        throw StateError('ذخیره امن نشست کاربری روی دستگاه انجام نشد.');
      }
    } catch (_) {
      _token = null;
      currentUser = null;
      await prefs.remove('gapino_token');
      await prefs.remove('gapino_user');
      rethrow;
    }
    await flushOutbox();
  }

  Future<void> logout() async {
    // Clear the in-memory session immediately, even if disk cleanup fails.
    _token = null;
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    final tokenRemoved = await prefs.remove('gapino_token');
    final userRemoved = await prefs.remove('gapino_user');
    if (!tokenRemoved || !userRemoved) {
      throw StateError('پاک‌سازی کامل نشست ذخیره‌شده انجام نشد؛ برنامه را دوباره بازبینی کنید.');
    }
  }

  Future<List<Map<String, dynamic>>> rooms() async {
    final result = await _request('GET', '/v1/rooms', auth: true);
    return (result['rooms'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> groups() async {
    final result = await _request('GET', '/v1/groups', auth: true);
    return (result['groups'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<String> createGroup(String title, String description) async {
    final result = await _request('POST', '/v1/groups', auth: true,
        data: {'title': title, 'description': description});
    return Map<String, dynamic>.from(result['group'] as Map)['id'].toString();
  }

  Future<void> addGroupMember(String groupId, String userId) async {
    await _request('POST', '/v1/groups/$groupId/invitations',
        auth: true, data: {'user_id': userId});
  }

  Future<List<Map<String, dynamic>>> groupInvitations() async {
    final result = await _request('GET', '/v1/group-invitations', auth: true);
    return (result['invitations'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> respondGroupInvitation(String invitationId, {required bool accept}) async {
    await _request('POST', '/v1/group-invitations/$invitationId/respond',
        auth: true, data: {'accept': accept});
  }

  Future<List<Map<String, dynamic>>> groupMembers(String groupId) async {
    final result = await _request('GET', '/v1/groups/$groupId/members', auth: true);
    return (result['members'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> setGroupMemberRole(String groupId, String userId, String role) async {
    if (role != 'admin' && role != 'member') {
      throw ArgumentError.value(role, 'role', 'Only admin or member roles can be assigned.');
    }
    await _request('POST', '/v1/groups/$groupId/members/$userId/role',
        auth: true, data: {'role': role});
  }

  Future<void> removeGroupMember(String groupId, String userId) async {
    await _request('POST', '/v1/groups/$groupId/members/$userId/remove', auth: true);
  }

  Future<void> leaveGroup(String groupId) async {
    await _request('POST', '/v1/groups/$groupId/leave', auth: true);
  }

  Future<void> transferGroupOwnership(String groupId, String newOwnerUserId) async {
    await _request('POST', '/v1/groups/$groupId/transfer-owner',
        auth: true, data: {'user_id': newOwnerUserId});
  }

  Future<void> blockUser(String userId) async {
    await _request('POST', '/v1/users/$userId/block', auth: true);
  }

  Future<void> unblockUser(String userId) async {
    await _request('POST', '/v1/users/$userId/unblock', auth: true);
  }

  Future<void> reportUser({required String userId, String? messageId, required String reason}) async {
    if (!isValidReportSubmission(targetUserId: userId, messageId: messageId, reason: reason)) {
      throw ArgumentError('شناسه کاربر و دلیل گزارش باید معتبر و غیرخالی باشند.');
    }
    await _request('POST', '/v1/reports', auth: true, data: {
      'target_user_id': userId,
      if (messageId != null) 'message_id': messageId,
      'reason': reason,
    });
  }

  Future<void> reportMessage({required String messageId, required String reason}) async {
    if (!isValidReportSubmission(messageId: messageId, reason: reason)) {
      throw ArgumentError('شناسه پیام و دلیل گزارش باید معتبر و غیرخالی باشند.');
    }
    await _request('POST', '/v1/reports', auth: true, data: {
      'message_id': messageId,
      'reason': reason,
    });
  }

  Future<Map<String, dynamic>> editMessage(String messageId, String text) async {
    final result = await _request('POST', '/v1/messages/$messageId/edit',
        auth: true, data: {'body': text});
    return Map<String, dynamic>.from(result['message'] as Map);
  }

  Future<void> deleteMessage(String messageId) async {
    await _request('POST', '/v1/messages/$messageId/delete', auth: true);
  }

  String _cacheKey(String kind, String id, String ownerId) =>
      'gapino_cache_${ownerId}_${kind}_$id';
  Future<List<Map<String, dynamic>>> _cachedMessages(
    String kind,
    String id, {
    required String ownerId,
  }) async {
    if (ownerId.isEmpty || currentUser?['id']?.toString() != ownerId) return [];
    final prefs = await SharedPreferences.getInstance();
    // Account identity may change while preferences are being opened.
    if (currentUser?['id']?.toString() != ownerId) return [];
    final raw = prefs.getString(_cacheKey(kind, id, ownerId));
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) throw const FormatException('Outbox is not a list');
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      // Preserve the original bytes. Treating damaged storage as an empty
      // queue could overwrite messages that are still recoverable.
      _outboxStorageCorrupt = true;
      return [];
    }
  }
  Future<void> _saveMessages(String kind, String id, String ownerId, List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(kind, id, ownerId), jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>> _withPending(
    String kind,
    String id,
    List<Map<String, dynamic>> serverItems, {
    required String ownerId,
  }) async {
    if (currentUser?['id']?.toString() != ownerId) return [];
    final prefs = await SharedPreferences.getInstance();
    // Never combine one account's cached server messages with another
    // account's pending outbox after an account switch during this await.
    if (currentUser?['id']?.toString() != ownerId) return [];
    final queue = _readQueue(prefs);
    final pending = queue.where((m) =>
      m['owner_user_id']?.toString() == ownerId &&
      m['kind'] == kind &&
      m['destination_id'].toString() == id
    ).map((m) => <String, dynamic>{
      'id': m['client_message_id'], 'client_message_id': m['client_message_id'],
      'body': m['body'], 'created_at': m['created_at'], 'status': 'pending',
      'sender_id': ownerId,
    }).toList();
    final merged = <String, Map<String, dynamic>>{};
    for (final m in [...serverItems, ...pending]) {
      final key = (m['id'] ?? m['client_message_id'] ?? '${m['created_at']}_${m['body']}').toString();
      merged[key] = m;
    }
    final result = merged.values.toList()..sort((a,b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970)).compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970))); 
    return result;
  }

  Future<void> _refreshRemoteMessages(String kind, String id) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !isLoggedIn) return;
    final path = kind == 'room' ? '/v1/rooms/$id/messages' : '/v1/conversations/$id/messages';
    try {
      final result = await _request('GET', path, auth: true);
      final server = (result['messages'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      // The response belongs to the account that initiated the request, even
      // if the user signs out or switches accounts before it completes.
      await _saveMessages(kind, id, ownerId, server);
      unawaited(flushOutbox());
    } catch (_) { unawaited(flushOutbox()); }
  }

  Future<List<Map<String, dynamic>>> messages(String roomId) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty) return [];
    final cached = await _cachedMessages('room', roomId, ownerId: ownerId);
    if (currentUser?['id']?.toString() != ownerId) return [];
    unawaited(_refreshRemoteMessages('room', roomId));
    return _withPending('room', roomId, cached, ownerId: ownerId);
  }

  Future<void> sendRoomMessage(String roomId, String text, {String? replyTo}) async {
    await _enqueue('room', roomId, text, replyTo: replyTo);
    unawaited(flushOutbox());
  }

  Future<Map<String, dynamic>> findUserByPhone(String phone) async {
    final normalized = phone.replaceAll(' ', '').replaceFirst(RegExp(r'^0'), '+98');
    final result = await _request('GET', '/v1/users/lookup?phone=${Uri.encodeQueryComponent(normalized)}', auth: true);
    return Map<String, dynamic>.from(result['user'] as Map);
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final result = await _request('GET', '/v1/conversations', auth: true);
    return (result['conversations'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> createChatRequest(String userId) =>
      _request('POST', '/v1/chat-requests', auth: true, data: {'user_id': userId});

  Future<Map<String, dynamic>> chatRequests() =>
      _request('GET', '/v1/chat-requests', auth: true);

  Future<Map<String, dynamic>> respondChatRequest(String requestId, String decision) =>
      _request('POST', '/v1/chat-requests/$requestId/respond', auth: true, data: {'decision': decision});

  Future<Map<String, dynamic>> cancelChatRequest(String requestId) =>
      _request('POST', '/v1/chat-requests/$requestId/cancel', auth: true);

  Future<String> createConversation(String userId) async {
    final result = await _request('POST', '/v1/conversations', auth: true, data: {'user_id': userId});
    return result['conversation_id'].toString();
  }

  Future<List<Map<String, dynamic>>> conversationMessages(String conversationId) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty) return [];
    final cached = await _cachedMessages(
      'conversation',
      conversationId,
      ownerId: ownerId,
    );
    if (currentUser?['id']?.toString() != ownerId) return [];
    unawaited(_refreshRemoteMessages('conversation', conversationId));
    return _withPending(
      'conversation',
      conversationId,
      cached,
      ownerId: ownerId,
    );
  }

  Future<void> sendPrivateMessage(String conversationId, String text, {String? replyTo}) async {
    await _enqueue('conversation', conversationId, text, replyTo: replyTo);
    unawaited(flushOutbox());
  }

  // Serialize local queue mutations so an enqueue cannot race with a flush commit.
  Future<T> _withOutboxLock<T>(Future<T> Function() action) async {
    final previous = _outboxLock;
    final release = Completer<void>();
    _outboxLock = release.future;
    await previous;
    try {
      return await action();
    } finally {
      release.complete();
    }
  }

  List<Map<String, dynamic>> _readQueue(SharedPreferences prefs) {
    final raw = prefs.getString('gapino_outbox');
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const FormatException('Offline message queue is not a list');
      }
      return decoded.map((entry) {
        if (entry is! Map) {
          throw const FormatException('Offline queue entry is not an object');
        }
        return Map<String, dynamic>.from(entry);
      }).toList();
    } catch (_) {
      // Never interpret an unreadable queue as empty: the next enqueue or
      // flush could otherwise overwrite messages that may still be recoverable.
      _outboxStorageCorrupt = true;
      _outboxSyncFailed = true;
      return [];
    }
  }

  Future<void> _enqueue(String kind, String destinationId, String text, {String? replyTo}) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !isLoggedIn) {
      throw StateError('برای ذخیره پیام، ورود معتبر لازم است.');
    }
    await _withOutboxLock(() async {
      final prefs = await SharedPreferences.getInstance();
      final queue = _readQueue(prefs);
      if (_outboxStorageCorrupt) {
        throw StateError('صف پیام‌های آفلاین آسیب دیده است؛ برای جلوگیری از حذف پیام‌ها، ذخیره جدید متوقف شد.');
      }
      final id = '${DateTime.now().microsecondsSinceEpoch}_${queue.length}';
      queue.add({'owner_user_id': ownerId, 'kind': kind,
        'destination_id': destinationId, 'body': text,
        'client_message_id': id, 'created_at': DateTime.now().toUtc().toIso8601String(),
        if (replyTo != null) 'reply_to': replyTo});
      final persisted = await prefs.setString('gapino_outbox', jsonEncode(queue));
      if (!persisted) {
        throw StateError('ذخیره پیام در صف آفلاین انجام نشد؛ دوباره تلاش کنید.');
      }
    });
  }

  Future<void> flushOutbox() async {
    final ownerId = currentUser?['id']?.toString();
    if (_flushingOutbox || !isLoggedIn || ownerId == null ||
        ownerId.isEmpty || !configured) return;
    _flushingOutbox = true;
    try {
      _outboxSyncFailed = false;
      final snapshot = await _withOutboxLock(() async {
        final prefs = await SharedPreferences.getInstance();
        return _readQueue(prefs);
      });
      if (_outboxStorageCorrupt) {
        _outboxSyncFailed = true;
        return;
      }
      final deliveredIds = <String>{};
      var pauseCurrentAccount = false;
      for (final item in snapshot) {
        if (currentUser?['id']?.toString() != ownerId || !isLoggedIn) {
          pauseCurrentAccount = true;
        }
        // Never send another account's queued messages with the active token.
        // Legacy entries without an owner are quarantined rather than guessed.
        if (item['owner_user_id']?.toString() != ownerId) {
          continue;
        }
        if (!isValidOutboxEntry(item)) {
          // Keep malformed entries durable and stop this account's flush;
          // guessing a missing kind or destination could misroute a message.
          pauseCurrentAccount = true;
          _outboxSyncFailed = true;
          continue;
        }
        if (pauseCurrentAccount) {
          continue;
        }
        try {
          final kind = item['kind'];
          final destination = item['destination_id'].toString();
          final payload = <String, dynamic>{
            'body': item['body'],
            'client_message_id': item['client_message_id'],
            if (item['reply_to'] != null) 'reply_to': item['reply_to'],
          };
          payload[kind == 'room' ? 'room_id' : 'conversation_id'] = destination;
          await _request('POST', '/v1/messages', auth: true, data: payload);
          final deliveredId = item['client_message_id']?.toString();
          if (deliveredId != null && deliveredId.isNotEmpty) deliveredIds.add(deliveredId);
        } catch (_) {
          pauseCurrentAccount = true;
        }
      }
      // Re-read under the same lock and remove only acknowledged IDs.
      // Messages enqueued while the network requests were running stay queued.
      await _withOutboxLock(() async {
        final prefs = await SharedPreferences.getInstance();
        final latest = _readQueue(prefs);
        if (_outboxStorageCorrupt) {
          _outboxSyncFailed = true;
          return;
        }
        final remaining = latest.where((item) {
          final id = item['client_message_id']?.toString();
          return id == null || !deliveredIds.contains(id);
        }).toList();
        final queueSaved =
            await prefs.setString('gapino_outbox', jsonEncode(remaining));
        if (!queueSaved) {
          // The server already acknowledged these IDs. If local cleanup fails,
          // leave the previous durable queue intact; the backend's idempotency
          // contract makes a later retry safe instead of risking message loss.
          _outboxSyncFailed = true;
          return;
        }
      });
      if (pauseCurrentAccount) _outboxSyncFailed = true;
    } catch (_) {
      // flushOutbox is intentionally invoked without awaiting it by UI refresh
      // paths; expose the failure state instead of leaking an unhandled future.
      _outboxSyncFailed = true;
    } finally {
      _flushingOutbox = false;
      // A flush requested after an account switch may have returned early
      // because this account's flush was still active. Start a fresh pass for
      // the newly active account once the previous pass releases the lock.
      final nextOwnerId = currentUser?['id']?.toString();
      if (isLoggedIn &&
          nextOwnerId != null &&
          nextOwnerId.isNotEmpty &&
          nextOwnerId != ownerId) {
        scheduleMicrotask(() => unawaited(flushOutbox()));
      }
    }
  }


  Future<List<Map<String, dynamic>>> advertisements() async {
    final result = await _request('GET', '/v1/ads', auth: true);
    return (result['ads'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> submitAdvertisement({
    required String title, required String description,
    required String imageUrl, required int durationHours,
    String? idempotencyKey,
  }) => _request('POST', '/v1/ads', auth: true, data: {
    'title': title, 'description': description,
    'image_url': imageUrl, 'duration_hours': durationHours,
    if (idempotencyKey != null && idempotencyKey.isNotEmpty)
      'idempotency_key': idempotencyKey,
  });

  Future<List<Map<String, dynamic>>> services() async {
    final result = await _request('GET', '/v1/services', auth: true);
    return (result['services'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> submitService({
    required String title, required String category,
    required String description, required String contact,
    String priceLabel = '',
  }) => _request('POST', '/v1/services', auth: true, data: {
    'title': title, 'category': category, 'description': description,
    'contact': contact, 'price_label': priceLabel,
  });

  Future<List<Map<String, dynamic>>> goldPlans() async {
    final result = await _request('GET', '/v1/revenue/plans', auth: true);
    return (result['plans'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> revenueCheckout(String itemType, {String? itemId, String? planCode}) =>
      _request('POST', '/v1/revenue/checkout', auth: true, data: {
        'item_type': itemType, if (itemId != null) 'item_id': itemId,
        if (planCode != null) 'plan_code': planCode,
      });

  /// Submits a stable game-result claim. The backend currently rejects
  /// claims until it can verify gameplay evidence independently.
  Future<Map<String, dynamic>> submitGameReward({
    required String game,
    required String resultId,
    required bool completed,
    required int score,
  }) {
    if (!isValidGameRewardClaim(
      game: game,
      resultId: resultId,
      completed: completed,
      score: score,
    )) {
      throw ArgumentError('Invalid game reward claim.');
    }
    return _request(
      'POST',
      '/v1/game-rewards',
      auth: true,
      extraHeaders: {'Idempotency-Key': resultId},
      data: {
        'game': game,
        'result_id': resultId,
        'completed': completed,
        'score': score,
      },
    );
  }

  Future<List<Map<String, dynamic>>> walletTransactions() async {
    final result = await _request('GET', '/v1/wallet/transactions', auth: true);
    return (result['transactions'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> adminModeration() =>
      _request('GET', '/v1/admin/moderation', auth: true);

  Future<Map<String, dynamic>> adminUsers() =>
      _request('GET', '/v1/admin/users', auth: true);

  Future<Map<String, dynamic>> adminAudit() =>
      _request('GET', '/v1/admin/moderation/audit', auth: true);

  Future<Map<String, dynamic>> adminDecideReport(
    String reportId, String status, {bool blockTarget = false}
  ) => _request('POST', '/v1/admin/moderation/reports/$reportId/decision',
      auth: true, data: {'status': status, 'block_target': blockTarget});

  Future<Map<String, dynamic>> adminSetUserStatus(String userId, String status) =>
      _request('POST', '/v1/admin/users/$userId/status',
          auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminRevenue() =>
      _request('GET', '/v1/admin/revenue', auth: true);

  Future<Map<String, dynamic>> adminSetRevenueStatus(
    String kind, String id, String status,
  ) => _request('POST', '/v1/admin/revenue/$kind/$id/status',
      auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminSaveRevenuePrices({
    required Map<String, int> adPrices,
    required List<Map<String, dynamic>> goldPlans,
    List<Map<String, dynamic>>? coinPackages,
    int? chatRequestCoinCost,
  }) => _request('POST', '/v1/admin/revenue/prices', auth: true, data: {
    'ad_prices': adPrices, 'gold_plans': goldPlans,
    if (coinPackages != null) 'coin_packages': coinPackages,
    if (chatRequestCoinCost != null) 'chat_request_coin_cost': chatRequestCoinCost,
  });

  Future<Map<String, dynamic>> updateMyProfile({
    required String displayName,
    required String bio,
    required String avatarUrl,
  }) async {
    final result = await _request('POST', '/v1/me/profile', auth: true, data: {
      'display_name': displayName,
      'bio': bio,
      'avatar_url': avatarUrl,
    });
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('پروفایل در سرور به‌روزرسانی شد، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }

  Future<Map<String, dynamic>> me() async {
    final result = await _request('GET', '/v1/me', auth: true);
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('دریافت پروفایل موفق بود، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }
}
).hasMatch(resultId) ||
        score < 0 || score > 100000) {
      throw ArgumentError('Invalid game reward claim.');
    }
    return _request('POST', '/v1/game-rewards', auth: true,
        extraHeaders: {'Idempotency-Key': resultId},
        data: {
          'game': game,
          'result_id': resultId,
          'completed': completed,
          'score': score,
        });
  }

  Future<Map<String, dynamic>> wallet() =>
      _request('GET', '/v1/wallet', auth: true);

  Future<List<Map<String, dynamic>>> walletTransactions() async {
    final result = await _request('GET', '/v1/wallet/transactions', auth: true);
    return (result['transactions'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> adminModeration() =>
      _request('GET', '/v1/admin/moderation', auth: true);

  Future<Map<String, dynamic>> adminUsers() =>
      _request('GET', '/v1/admin/users', auth: true);

  Future<Map<String, dynamic>> adminAudit() =>
      _request('GET', '/v1/admin/moderation/audit', auth: true);

  Future<Map<String, dynamic>> adminDecideReport(
    String reportId, String status, {bool blockTarget = false}
  ) => _request('POST', '/v1/admin/moderation/reports/$reportId/decision',
      auth: true, data: {'status': status, 'block_target': blockTarget});

  Future<Map<String, dynamic>> adminSetUserStatus(String userId, String status) =>
      _request('POST', '/v1/admin/users/$userId/status',
          auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminRevenue() =>
      _request('GET', '/v1/admin/revenue', auth: true);

  Future<Map<String, dynamic>> adminSetRevenueStatus(
    String kind, String id, String status,
  ) => _request('POST', '/v1/admin/revenue/$kind/$id/status',
      auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminSaveRevenuePrices({
    required Map<String, int> adPrices,
    required List<Map<String, dynamic>> goldPlans,
    List<Map<String, dynamic>>? coinPackages,
    int? chatRequestCoinCost,
  }) => _request('POST', '/v1/admin/revenue/prices', auth: true, data: {
    'ad_prices': adPrices, 'gold_plans': goldPlans,
    if (coinPackages != null) 'coin_packages': coinPackages,
    if (chatRequestCoinCost != null) 'chat_request_coin_cost': chatRequestCoinCost,
  });

  Future<Map<String, dynamic>> updateMyProfile({
    required String displayName,
    required String bio,
    required String avatarUrl,
  }) async {
    final result = await _request('POST', '/v1/me/profile', auth: true, data: {
      'display_name': displayName,
      'bio': bio,
      'avatar_url': avatarUrl,
    });
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('پروفایل در سرور به‌روزرسانی شد، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }

  Future<Map<String, dynamic>> me() async {
    final result = await _request('GET', '/v1/me', auth: true);
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('دریافت پروفایل موفق بود، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }
}
,
  ).hasMatch(resultId);
  return (game == 'speed_race' || game == 'mystery_case') &&
      validUuid &&
      score >= 0 &&
      score <= 100000 &&
      (game != 'mystery_case' || completed);
}

/// Prevents protected endpoints from being called with an absent session.
bool canIssueAuthenticatedRequest({required bool requiresAuth, required bool isLoggedIn}) =>
    !requiresAuth || isLoggedIn;

/// Rejects empty or incomplete abuse reports before they reach the API.
bool isValidReportSubmission({
  String? targetUserId,
  String? messageId,
  required String reason,
}) {
  final hasTarget = targetUserId?.trim().isNotEmpty == true ||
      messageId?.trim().isNotEmpty == true;
  return hasTarget &&
      (targetUserId == null || targetUserId.trim().isNotEmpty) &&
      (messageId == null || messageId.trim().isNotEmpty) &&
      reason.trim().isNotEmpty;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  String? _token;
  Map<String, dynamic>? currentUser;
  bool _flushingOutbox = false;
  bool _outboxSyncFailed = false;
  bool _outboxStorageCorrupt = false;
  bool get hasPendingOutboxSyncIssue => _outboxSyncFailed || _outboxStorageCorrupt;
  Future<void> _outboxLock = Future<void>.value();
  bool get configured {
    final uri = Uri.tryParse(baseUrl);
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.scheme == 'https') return true;
    // Permit cleartext only for local development; never send a bearer token
    // to a remote HTTP endpoint.
    return uri.scheme == 'http' &&
        (uri.host == 'localhost' || uri.host == '127.0.0.1');
  }
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  Future<void> restore() async {
    // Never retain an in-memory account when the persisted profile is absent.
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('gapino_token');
    final raw = prefs.getString('gapino_user');
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic> &&
            decoded['id'] != null &&
            decoded['id'].toString().isNotEmpty) {
          currentUser = decoded;
        } else {
          throw const FormatException('Invalid cached user profile');
        }
      } catch (_) {
        // A corrupt local profile must not crash app startup or leave a
        // token active without a known account identity.
        _token = null;
        currentUser = null;
        await prefs.remove('gapino_token');
        await prefs.remove('gapino_user');
      }
    } else if (_token != null) {
      _token = null;
      await prefs.remove('gapino_token');
    }
    if (isLoggedIn && currentUser != null) unawaited(flushOutbox());
  }

  Future<Map<String, dynamic>> _request(String method, String path, {Map<String, dynamic>? data, bool auth = false, Map<String, String>? extraHeaders}) async {
    if (!canIssueAuthenticatedRequest(requiresAuth: auth, isLoggedIn: isLoggedIn)) {
      throw StateError('برای این عملیات ابتدا وارد حساب کاربری شوید.');
    }
    if (!configured) throw Exception('نشانی سرور هنوز تنظیم نشده است.');
    final uri = Uri.parse('$baseUrl$path');
    final headers = <String, String>{'Content-Type': 'application/json', 'Accept': 'application/json'};
    if (auth && isLoggedIn) headers['Authorization'] = 'Bearer $_token';
    if (extraHeaders != null) headers.addAll(extraHeaders);
    late http.Response response;
    if (method == 'GET') {
      response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 8));
    } else {
      response = await http.post(uri, headers: headers, body: jsonEncode(data ?? {})).timeout(const Duration(seconds: 8));
    }
    if (auth && response.statusCode == 401) {
      // A rejected bearer token is no longer a usable local session. Clear
      // memory first so no later request can reuse it, then clean the cache.
      _token = null;
      currentUser = null;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('gapino_token');
        await prefs.remove('gapino_user');
      } catch (_) {
        // Keep the in-memory session invalid even if disk cleanup is unavailable.
      }
      throw Exception('نشست شما معتبر نیست یا منقضی شده است؛ دوباره وارد شوید.');
    }
    Map<String, dynamic> body;
    try { body = Map<String, dynamic>.from(jsonDecode(response.body)); }
    catch (_) { throw Exception('پاسخ سرور قابل خواندن نیست (${response.statusCode}).'); }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(body['error']?.toString() ?? 'خطای سرور (${response.statusCode})');
    }
    return body;
  }

  Future<void> requestOtp(String phone) async {
    await _request('POST', '/v1/auth/request-otp', data: {'phone': phone});
  }

  Future<void> verifyOtp(String phone, String code) async {
    final result = await _request('POST', '/v1/auth/verify-otp', data: {'phone': phone, 'code': code});
    _token = result['token']?.toString();
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    try {
      final tokenSaved = await prefs.setString('gapino_token', _token!);
      final userSaved = await prefs.setString('gapino_user', jsonEncode(currentUser));
      if (!tokenSaved || !userSaved) {
        throw StateError('ذخیره امن نشست کاربری روی دستگاه انجام نشد.');
      }
    } catch (_) {
      _token = null;
      currentUser = null;
      await prefs.remove('gapino_token');
      await prefs.remove('gapino_user');
      rethrow;
    }
    await flushOutbox();
  }

  Future<void> logout() async {
    // Clear the in-memory session immediately, even if disk cleanup fails.
    _token = null;
    currentUser = null;
    final prefs = await SharedPreferences.getInstance();
    final tokenRemoved = await prefs.remove('gapino_token');
    final userRemoved = await prefs.remove('gapino_user');
    if (!tokenRemoved || !userRemoved) {
      throw StateError('پاک‌سازی کامل نشست ذخیره‌شده انجام نشد؛ برنامه را دوباره بازبینی کنید.');
    }
  }

  Future<List<Map<String, dynamic>>> rooms() async {
    final result = await _request('GET', '/v1/rooms', auth: true);
    return (result['rooms'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<List<Map<String, dynamic>>> groups() async {
    final result = await _request('GET', '/v1/groups', auth: true);
    return (result['groups'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<String> createGroup(String title, String description) async {
    final result = await _request('POST', '/v1/groups', auth: true,
        data: {'title': title, 'description': description});
    return Map<String, dynamic>.from(result['group'] as Map)['id'].toString();
  }

  Future<void> addGroupMember(String groupId, String userId) async {
    await _request('POST', '/v1/groups/$groupId/invitations',
        auth: true, data: {'user_id': userId});
  }

  Future<List<Map<String, dynamic>>> groupInvitations() async {
    final result = await _request('GET', '/v1/group-invitations', auth: true);
    return (result['invitations'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> respondGroupInvitation(String invitationId, {required bool accept}) async {
    await _request('POST', '/v1/group-invitations/$invitationId/respond',
        auth: true, data: {'accept': accept});
  }

  Future<List<Map<String, dynamic>>> groupMembers(String groupId) async {
    final result = await _request('GET', '/v1/groups/$groupId/members', auth: true);
    return (result['members'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> setGroupMemberRole(String groupId, String userId, String role) async {
    if (role != 'admin' && role != 'member') {
      throw ArgumentError.value(role, 'role', 'Only admin or member roles can be assigned.');
    }
    await _request('POST', '/v1/groups/$groupId/members/$userId/role',
        auth: true, data: {'role': role});
  }

  Future<void> removeGroupMember(String groupId, String userId) async {
    await _request('POST', '/v1/groups/$groupId/members/$userId/remove', auth: true);
  }

  Future<void> leaveGroup(String groupId) async {
    await _request('POST', '/v1/groups/$groupId/leave', auth: true);
  }

  Future<void> transferGroupOwnership(String groupId, String newOwnerUserId) async {
    await _request('POST', '/v1/groups/$groupId/transfer-owner',
        auth: true, data: {'user_id': newOwnerUserId});
  }

  Future<void> blockUser(String userId) async {
    await _request('POST', '/v1/users/$userId/block', auth: true);
  }

  Future<void> unblockUser(String userId) async {
    await _request('POST', '/v1/users/$userId/unblock', auth: true);
  }

  Future<void> reportUser({required String userId, String? messageId, required String reason}) async {
    if (!isValidReportSubmission(targetUserId: userId, messageId: messageId, reason: reason)) {
      throw ArgumentError('شناسه کاربر و دلیل گزارش باید معتبر و غیرخالی باشند.');
    }
    await _request('POST', '/v1/reports', auth: true, data: {
      'target_user_id': userId,
      if (messageId != null) 'message_id': messageId,
      'reason': reason,
    });
  }

  Future<void> reportMessage({required String messageId, required String reason}) async {
    if (!isValidReportSubmission(messageId: messageId, reason: reason)) {
      throw ArgumentError('شناسه پیام و دلیل گزارش باید معتبر و غیرخالی باشند.');
    }
    await _request('POST', '/v1/reports', auth: true, data: {
      'message_id': messageId,
      'reason': reason,
    });
  }

  Future<Map<String, dynamic>> editMessage(String messageId, String text) async {
    final result = await _request('POST', '/v1/messages/$messageId/edit',
        auth: true, data: {'body': text});
    return Map<String, dynamic>.from(result['message'] as Map);
  }

  Future<void> deleteMessage(String messageId) async {
    await _request('POST', '/v1/messages/$messageId/delete', auth: true);
  }

  String _cacheKey(String kind, String id, String ownerId) =>
      'gapino_cache_${ownerId}_${kind}_$id';
  Future<List<Map<String, dynamic>>> _cachedMessages(
    String kind,
    String id, {
    required String ownerId,
  }) async {
    if (ownerId.isEmpty || currentUser?['id']?.toString() != ownerId) return [];
    final prefs = await SharedPreferences.getInstance();
    // Account identity may change while preferences are being opened.
    if (currentUser?['id']?.toString() != ownerId) return [];
    final raw = prefs.getString(_cacheKey(kind, id, ownerId));
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) throw const FormatException('Outbox is not a list');
      return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      // Preserve the original bytes. Treating damaged storage as an empty
      // queue could overwrite messages that are still recoverable.
      _outboxStorageCorrupt = true;
      return [];
    }
  }
  Future<void> _saveMessages(String kind, String id, String ownerId, List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_cacheKey(kind, id, ownerId), jsonEncode(items));
  }

  Future<List<Map<String, dynamic>>> _withPending(
    String kind,
    String id,
    List<Map<String, dynamic>> serverItems, {
    required String ownerId,
  }) async {
    if (currentUser?['id']?.toString() != ownerId) return [];
    final prefs = await SharedPreferences.getInstance();
    // Never combine one account's cached server messages with another
    // account's pending outbox after an account switch during this await.
    if (currentUser?['id']?.toString() != ownerId) return [];
    final queue = _readQueue(prefs);
    final pending = queue.where((m) =>
      m['owner_user_id']?.toString() == ownerId &&
      m['kind'] == kind &&
      m['destination_id'].toString() == id
    ).map((m) => <String, dynamic>{
      'id': m['client_message_id'], 'client_message_id': m['client_message_id'],
      'body': m['body'], 'created_at': m['created_at'], 'status': 'pending',
      'sender_id': ownerId,
    }).toList();
    final merged = <String, Map<String, dynamic>>{};
    for (final m in [...serverItems, ...pending]) {
      final key = (m['id'] ?? m['client_message_id'] ?? '${m['created_at']}_${m['body']}').toString();
      merged[key] = m;
    }
    final result = merged.values.toList()..sort((a,b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970)).compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970))); 
    return result;
  }

  Future<void> _refreshRemoteMessages(String kind, String id) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !isLoggedIn) return;
    final path = kind == 'room' ? '/v1/rooms/$id/messages' : '/v1/conversations/$id/messages';
    try {
      final result = await _request('GET', path, auth: true);
      final server = (result['messages'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      // The response belongs to the account that initiated the request, even
      // if the user signs out or switches accounts before it completes.
      await _saveMessages(kind, id, ownerId, server);
      unawaited(flushOutbox());
    } catch (_) { unawaited(flushOutbox()); }
  }

  Future<List<Map<String, dynamic>>> messages(String roomId) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty) return [];
    final cached = await _cachedMessages('room', roomId, ownerId: ownerId);
    if (currentUser?['id']?.toString() != ownerId) return [];
    unawaited(_refreshRemoteMessages('room', roomId));
    return _withPending('room', roomId, cached, ownerId: ownerId);
  }

  Future<void> sendRoomMessage(String roomId, String text, {String? replyTo}) async {
    await _enqueue('room', roomId, text, replyTo: replyTo);
    unawaited(flushOutbox());
  }

  Future<Map<String, dynamic>> findUserByPhone(String phone) async {
    final normalized = phone.replaceAll(' ', '').replaceFirst(RegExp(r'^0'), '+98');
    final result = await _request('GET', '/v1/users/lookup?phone=${Uri.encodeQueryComponent(normalized)}', auth: true);
    return Map<String, dynamic>.from(result['user'] as Map);
  }

  Future<List<Map<String, dynamic>>> conversations() async {
    final result = await _request('GET', '/v1/conversations', auth: true);
    return (result['conversations'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<Map<String, dynamic>> createChatRequest(String userId) =>
      _request('POST', '/v1/chat-requests', auth: true, data: {'user_id': userId});

  Future<Map<String, dynamic>> chatRequests() =>
      _request('GET', '/v1/chat-requests', auth: true);

  Future<Map<String, dynamic>> respondChatRequest(String requestId, String decision) =>
      _request('POST', '/v1/chat-requests/$requestId/respond', auth: true, data: {'decision': decision});

  Future<Map<String, dynamic>> cancelChatRequest(String requestId) =>
      _request('POST', '/v1/chat-requests/$requestId/cancel', auth: true);

  Future<String> createConversation(String userId) async {
    final result = await _request('POST', '/v1/conversations', auth: true, data: {'user_id': userId});
    return result['conversation_id'].toString();
  }

  Future<List<Map<String, dynamic>>> conversationMessages(String conversationId) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty) return [];
    final cached = await _cachedMessages(
      'conversation',
      conversationId,
      ownerId: ownerId,
    );
    if (currentUser?['id']?.toString() != ownerId) return [];
    unawaited(_refreshRemoteMessages('conversation', conversationId));
    return _withPending(
      'conversation',
      conversationId,
      cached,
      ownerId: ownerId,
    );
  }

  Future<void> sendPrivateMessage(String conversationId, String text, {String? replyTo}) async {
    await _enqueue('conversation', conversationId, text, replyTo: replyTo);
    unawaited(flushOutbox());
  }

  // Serialize local queue mutations so an enqueue cannot race with a flush commit.
  Future<T> _withOutboxLock<T>(Future<T> Function() action) async {
    final previous = _outboxLock;
    final release = Completer<void>();
    _outboxLock = release.future;
    await previous;
    try {
      return await action();
    } finally {
      release.complete();
    }
  }

  List<Map<String, dynamic>> _readQueue(SharedPreferences prefs) {
    final raw = prefs.getString('gapino_outbox');
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        throw const FormatException('Offline message queue is not a list');
      }
      return decoded.map((entry) {
        if (entry is! Map) {
          throw const FormatException('Offline queue entry is not an object');
        }
        return Map<String, dynamic>.from(entry);
      }).toList();
    } catch (_) {
      // Never interpret an unreadable queue as empty: the next enqueue or
      // flush could otherwise overwrite messages that may still be recoverable.
      _outboxStorageCorrupt = true;
      _outboxSyncFailed = true;
      return [];
    }
  }

  Future<void> _enqueue(String kind, String destinationId, String text, {String? replyTo}) async {
    final ownerId = currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !isLoggedIn) {
      throw StateError('برای ذخیره پیام، ورود معتبر لازم است.');
    }
    await _withOutboxLock(() async {
      final prefs = await SharedPreferences.getInstance();
      final queue = _readQueue(prefs);
      if (_outboxStorageCorrupt) {
        throw StateError('صف پیام‌های آفلاین آسیب دیده است؛ برای جلوگیری از حذف پیام‌ها، ذخیره جدید متوقف شد.');
      }
      final id = '${DateTime.now().microsecondsSinceEpoch}_${queue.length}';
      queue.add({'owner_user_id': ownerId, 'kind': kind,
        'destination_id': destinationId, 'body': text,
        'client_message_id': id, 'created_at': DateTime.now().toUtc().toIso8601String(),
        if (replyTo != null) 'reply_to': replyTo});
      final persisted = await prefs.setString('gapino_outbox', jsonEncode(queue));
      if (!persisted) {
        throw StateError('ذخیره پیام در صف آفلاین انجام نشد؛ دوباره تلاش کنید.');
      }
    });
  }

  Future<void> flushOutbox() async {
    final ownerId = currentUser?['id']?.toString();
    if (_flushingOutbox || !isLoggedIn || ownerId == null ||
        ownerId.isEmpty || !configured) return;
    _flushingOutbox = true;
    try {
      _outboxSyncFailed = false;
      final snapshot = await _withOutboxLock(() async {
        final prefs = await SharedPreferences.getInstance();
        return _readQueue(prefs);
      });
      if (_outboxStorageCorrupt) {
        _outboxSyncFailed = true;
        return;
      }
      final deliveredIds = <String>{};
      var pauseCurrentAccount = false;
      for (final item in snapshot) {
        if (currentUser?['id']?.toString() != ownerId || !isLoggedIn) {
          pauseCurrentAccount = true;
        }
        // Never send another account's queued messages with the active token.
        // Legacy entries without an owner are quarantined rather than guessed.
        if (item['owner_user_id']?.toString() != ownerId) {
          continue;
        }
        if (!isValidOutboxEntry(item)) {
          // Keep malformed entries durable and stop this account's flush;
          // guessing a missing kind or destination could misroute a message.
          pauseCurrentAccount = true;
          _outboxSyncFailed = true;
          continue;
        }
        if (pauseCurrentAccount) {
          continue;
        }
        try {
          final kind = item['kind'];
          final destination = item['destination_id'].toString();
          final payload = <String, dynamic>{
            'body': item['body'],
            'client_message_id': item['client_message_id'],
            if (item['reply_to'] != null) 'reply_to': item['reply_to'],
          };
          payload[kind == 'room' ? 'room_id' : 'conversation_id'] = destination;
          await _request('POST', '/v1/messages', auth: true, data: payload);
          final deliveredId = item['client_message_id']?.toString();
          if (deliveredId != null && deliveredId.isNotEmpty) deliveredIds.add(deliveredId);
        } catch (_) {
          pauseCurrentAccount = true;
        }
      }
      // Re-read under the same lock and remove only acknowledged IDs.
      // Messages enqueued while the network requests were running stay queued.
      await _withOutboxLock(() async {
        final prefs = await SharedPreferences.getInstance();
        final latest = _readQueue(prefs);
        if (_outboxStorageCorrupt) {
          _outboxSyncFailed = true;
          return;
        }
        final remaining = latest.where((item) {
          final id = item['client_message_id']?.toString();
          return id == null || !deliveredIds.contains(id);
        }).toList();
        final queueSaved =
            await prefs.setString('gapino_outbox', jsonEncode(remaining));
        if (!queueSaved) {
          // The server already acknowledged these IDs. If local cleanup fails,
          // leave the previous durable queue intact; the backend's idempotency
          // contract makes a later retry safe instead of risking message loss.
          _outboxSyncFailed = true;
          return;
        }
      });
      if (pauseCurrentAccount) _outboxSyncFailed = true;
    } catch (_) {
      // flushOutbox is intentionally invoked without awaiting it by UI refresh
      // paths; expose the failure state instead of leaking an unhandled future.
      _outboxSyncFailed = true;
    } finally {
      _flushingOutbox = false;
      // A flush requested after an account switch may have returned early
      // because this account's flush was still active. Start a fresh pass for
      // the newly active account once the previous pass releases the lock.
      final nextOwnerId = currentUser?['id']?.toString();
      if (isLoggedIn &&
          nextOwnerId != null &&
          nextOwnerId.isNotEmpty &&
          nextOwnerId != ownerId) {
        scheduleMicrotask(() => unawaited(flushOutbox()));
      }
    }
  }


  Future<List<Map<String, dynamic>>> advertisements() async {
    final result = await _request('GET', '/v1/ads', auth: true);
    return (result['ads'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> submitAdvertisement({
    required String title, required String description,
    required String imageUrl, required int durationHours,
    String? idempotencyKey,
  }) => _request('POST', '/v1/ads', auth: true, data: {
    'title': title, 'description': description,
    'image_url': imageUrl, 'duration_hours': durationHours,
    if (idempotencyKey != null && idempotencyKey.isNotEmpty)
      'idempotency_key': idempotencyKey,
  });

  Future<List<Map<String, dynamic>>> services() async {
    final result = await _request('GET', '/v1/services', auth: true);
    return (result['services'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> submitService({
    required String title, required String category,
    required String description, required String contact,
    String priceLabel = '',
  }) => _request('POST', '/v1/services', auth: true, data: {
    'title': title, 'category': category, 'description': description,
    'contact': contact, 'price_label': priceLabel,
  });

  Future<List<Map<String, dynamic>>> goldPlans() async {
    final result = await _request('GET', '/v1/revenue/plans', auth: true);
    return (result['plans'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> revenueCheckout(String itemType, {String? itemId, String? planCode}) =>
      _request('POST', '/v1/revenue/checkout', auth: true, data: {
        'item_type': itemType, if (itemId != null) 'item_id': itemId,
        if (planCode != null) 'plan_code': planCode,
      });

  /// Submits a stable game-result claim. The backend currently rejects
  /// claims until it can verify gameplay evidence independently.
  Future<Map<String, dynamic>> submitGameReward({
    required String game,
    required String resultId,
    required bool completed,
    required int score,
  }) {
    if (!isValidGameRewardClaim(
      game: game,
      resultId: resultId,
      completed: completed,
      score: score,
    )) {
      throw ArgumentError('Invalid game reward claim.');
    }
    return _request(
      'POST',
      '/v1/game-rewards',
      auth: true,
      extraHeaders: {'Idempotency-Key': resultId},
      data: {
        'game': game,
        'result_id': resultId,
        'completed': completed,
        'score': score,
      },
    );
  }

  Future<List<Map<String, dynamic>>> walletTransactions() async {
    final result = await _request('GET', '/v1/wallet/transactions', auth: true);
    return (result['transactions'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> adminModeration() =>
      _request('GET', '/v1/admin/moderation', auth: true);

  Future<Map<String, dynamic>> adminUsers() =>
      _request('GET', '/v1/admin/users', auth: true);

  Future<Map<String, dynamic>> adminAudit() =>
      _request('GET', '/v1/admin/moderation/audit', auth: true);

  Future<Map<String, dynamic>> adminDecideReport(
    String reportId, String status, {bool blockTarget = false}
  ) => _request('POST', '/v1/admin/moderation/reports/$reportId/decision',
      auth: true, data: {'status': status, 'block_target': blockTarget});

  Future<Map<String, dynamic>> adminSetUserStatus(String userId, String status) =>
      _request('POST', '/v1/admin/users/$userId/status',
          auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminRevenue() =>
      _request('GET', '/v1/admin/revenue', auth: true);

  Future<Map<String, dynamic>> adminSetRevenueStatus(
    String kind, String id, String status,
  ) => _request('POST', '/v1/admin/revenue/$kind/$id/status',
      auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminSaveRevenuePrices({
    required Map<String, int> adPrices,
    required List<Map<String, dynamic>> goldPlans,
    List<Map<String, dynamic>>? coinPackages,
    int? chatRequestCoinCost,
  }) => _request('POST', '/v1/admin/revenue/prices', auth: true, data: {
    'ad_prices': adPrices, 'gold_plans': goldPlans,
    if (coinPackages != null) 'coin_packages': coinPackages,
    if (chatRequestCoinCost != null) 'chat_request_coin_cost': chatRequestCoinCost,
  });

  Future<Map<String, dynamic>> updateMyProfile({
    required String displayName,
    required String bio,
    required String avatarUrl,
  }) async {
    final result = await _request('POST', '/v1/me/profile', auth: true, data: {
      'display_name': displayName,
      'bio': bio,
      'avatar_url': avatarUrl,
    });
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('پروفایل در سرور به‌روزرسانی شد، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }

  Future<Map<String, dynamic>> me() async {
    final result = await _request('GET', '/v1/me', auth: true);
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('دریافت پروفایل موفق بود، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }
}
).hasMatch(resultId) ||
        score < 0 || score > 100000) {
      throw ArgumentError('Invalid game reward claim.');
    }
    return _request('POST', '/v1/game-rewards', auth: true,
        extraHeaders: {'Idempotency-Key': resultId},
        data: {
          'game': game,
          'result_id': resultId,
          'completed': completed,
          'score': score,
        });
  }

  Future<Map<String, dynamic>> wallet() =>
      _request('GET', '/v1/wallet', auth: true);

  Future<List<Map<String, dynamic>>> walletTransactions() async {
    final result = await _request('GET', '/v1/wallet/transactions', auth: true);
    return (result['transactions'] as List? ?? [])
        .map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> adminModeration() =>
      _request('GET', '/v1/admin/moderation', auth: true);

  Future<Map<String, dynamic>> adminUsers() =>
      _request('GET', '/v1/admin/users', auth: true);

  Future<Map<String, dynamic>> adminAudit() =>
      _request('GET', '/v1/admin/moderation/audit', auth: true);

  Future<Map<String, dynamic>> adminDecideReport(
    String reportId, String status, {bool blockTarget = false}
  ) => _request('POST', '/v1/admin/moderation/reports/$reportId/decision',
      auth: true, data: {'status': status, 'block_target': blockTarget});

  Future<Map<String, dynamic>> adminSetUserStatus(String userId, String status) =>
      _request('POST', '/v1/admin/users/$userId/status',
          auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminRevenue() =>
      _request('GET', '/v1/admin/revenue', auth: true);

  Future<Map<String, dynamic>> adminSetRevenueStatus(
    String kind, String id, String status,
  ) => _request('POST', '/v1/admin/revenue/$kind/$id/status',
      auth: true, data: {'status': status});

  Future<Map<String, dynamic>> adminSaveRevenuePrices({
    required Map<String, int> adPrices,
    required List<Map<String, dynamic>> goldPlans,
    List<Map<String, dynamic>>? coinPackages,
    int? chatRequestCoinCost,
  }) => _request('POST', '/v1/admin/revenue/prices', auth: true, data: {
    'ad_prices': adPrices, 'gold_plans': goldPlans,
    if (coinPackages != null) 'coin_packages': coinPackages,
    if (chatRequestCoinCost != null) 'chat_request_coin_cost': chatRequestCoinCost,
  });

  Future<Map<String, dynamic>> updateMyProfile({
    required String displayName,
    required String bio,
    required String avatarUrl,
  }) async {
    final result = await _request('POST', '/v1/me/profile', auth: true, data: {
      'display_name': displayName,
      'bio': bio,
      'avatar_url': avatarUrl,
    });
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('پروفایل در سرور به‌روزرسانی شد، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }

  Future<Map<String, dynamic>> me() async {
    final result = await _request('GET', '/v1/me', auth: true);
    currentUser = Map<String, dynamic>.from(result['user'] as Map);
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString('gapino_user', jsonEncode(currentUser));
    if (!saved) {
      throw StateError('دریافت پروفایل موفق بود، اما ذخیره نسخه محلی آن انجام نشد.');
    }
    return currentUser!;
  }
}
