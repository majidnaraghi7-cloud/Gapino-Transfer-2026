import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();
  static const String baseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: '');
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage();
  static const String _secureTokenKey = 'gapino_auth_token';
  String? _token;
  Map<String, dynamic>? currentUser;
  bool _sessionValidated = false;
  Future<bool>? _sessionValidation;
  bool _flushingOutbox = false;
  Future<void> _outboxWriteLock = Future<void>.value();
  bool get configured {
    final uri = Uri.tryParse(baseUrl);
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty;
  }
  bool get isLoggedIn => _token != null && _token!.isNotEmpty;

  Future<String?> _readAndMigrateToken(SharedPreferences prefs) async {
    final secureToken = (await _secureStorage.read(key: _secureTokenKey))?.trim();
    if (secureToken != null && secureToken.isNotEmpty) {
      // Remove the old plaintext copy only after secure storage has returned a value.
      if (prefs.containsKey('gapino_token')) {
        final removed = await prefs.remove('gapino_token');
        if (!removed && prefs.containsKey('gapino_token')) {
          throw Exception('حذف نسخهٔ قدیمی نشست از حافظهٔ ناامن انجام نشد.');
        }
      }
      return secureToken;
    }
    final legacyToken = prefs.getString('gapino_token')?.trim();
    if (legacyToken == null || legacyToken.isEmpty) return null;
    await _secureStorage.write(key: _secureTokenKey, value: legacyToken);
    final migratedToken = (await _secureStorage.read(key: _secureTokenKey))?.trim();
    if (migratedToken != legacyToken) {
      throw Exception('مهاجرت نشست به فضای ذخیره‌سازی امن تأیید نشد.');
    }
    // Preserve the legacy value until the encrypted copy is read back successfully.
    if (prefs.containsKey('gapino_token')) {
      final removed = await prefs.remove('gapino_token');
      if (!removed && prefs.containsKey('gapino_token')) {
        throw Exception('حذف نسخهٔ قدیمی نشست از حافظهٔ ناامن انجام نشد.');
      }
    }
    return migratedToken;
  }

  Future<void> _clearPersistedSession(SharedPreferences prefs) async {
    await _secureStorage.delete(key: _secureTokenKey);
    await prefs.remove('gapino_token');
    await prefs.remove('gapino_user');
  }

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('gapino_user');
    Map<String, dynamic>? user;
    try {
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) user = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      user = null;
    }
    if (user == null || user['id'] == null || user['id'].toString().trim().isEmpty) {
      // A malformed local profile must never keep a restorable credential alive.
      try {
        await _clearPersistedSession(prefs);
      } catch (_) {
        // Secure-storage failures must not prevent removal of the local identity
        // snapshot or legacy plaintext token. No session is restored in this path.
        await prefs.remove('gapino_token');
        await prefs.remove('gapino_user');
      }
      _token = null;
      currentUser = null;
      _sessionValidated = false;
      return;
    }
    String? token;
    try {
      token = await _readAndMigrateToken(prefs);
    } catch (_) {
      // Fail closed: retain the local profile/cache, but never authenticate with
      // the plaintext legacy token when secure storage is unavailable.
      _token = null;
      currentUser = user;
      _sessionValidated = false;
      return;
    }
    if (token == null || token.isEmpty) {
      await prefs.remove('gapino_user');
      _token = null;
      currentUser = null;
      _sessionValidated = false;
      return;
    }
    _token = token;
    currentUser = user;
    _sessionValidated = false;
    // A locally stored token is not proof that the server session is still valid.
    // Keep offline data available, but do not transmit queued messages until the
    // server confirms this exact account and token.
    await _validateRestoredSession(token: token, ownerId: user['id'].toString());
  }

  Future<bool> _validateRestoredSession({required String token, required String ownerId}) async {
    if (_token != token || _activeOwnerId != ownerId) return false;
    if (_sessionValidated) return true;
    if (!configured) return false;
    final inFlight = _sessionValidation;
    if (inFlight != null) return inFlight;
    final validation = () async {
      try {
        final result = await _request('GET', '/v1/me', auth: true, authToken: token);
        if (_token != token || _activeOwnerId != ownerId) return false;
        final remoteUser = result['user'];
        if (remoteUser is! Map || remoteUser['id']?.toString() != ownerId) {
          _sessionValidated = false;
          return false;
        }
        currentUser = Map<String, dynamic>.from(remoteUser);
        _sessionValidated = true;
        return true;
      } catch (_) {
        // Network/server failures preserve the local session for offline use.
        // A 401 is handled by _request and clears only the matching stale session.
        return false;
      }
    }();
    _sessionValidation = validation;
    try {
      return await validation;
    } finally {
      if (identical(_sessionValidation, validation)) _sessionValidation = null;
    }
  }

  Future<Map<String, dynamic>> _request(String method, String path, {Map<String, dynamic>? data, bool auth = false, String? authToken}) async {
    if (!configured) {
      throw Exception('نشانی امن سرور با HTTPS هنوز تنظیم نشده است.');
    }
    final uri = Uri.parse(baseUrl).resolve(path);
    if (uri.scheme != 'https' || uri.host.isEmpty) {
      throw Exception('ارتباط ناامن با سرور مجاز نیست.');
    }
    final headers = <String, String>{'Content-Type': 'application/json', 'Accept': 'application/json'};
    final requestToken = auth ? (authToken ?? _token) : null;
    if (auth) {
      if (requestToken == null || requestToken.isEmpty) throw Exception('برای این درخواست ابتدا وارد حساب شوید.');
      headers['Authorization'] = 'Bearer $requestToken';
    }
    late http.Response response;
    if (method == 'GET') {
      response = await http.get(uri, headers: headers).timeout(const Duration(seconds: 8));
    } else {
      response = await http.post(uri, headers: headers, body: jsonEncode(data ?? {})).timeout(const Duration(seconds: 8));
    }
    Map<String, dynamic> body;
    try { body = Map<String, dynamic>.from(jsonDecode(response.body)); }
    catch (_) { throw Exception('پاسخ سرور قابل خواندن نیست (${response.statusCode}).'); }
    if (response.statusCode == 401 && auth) {
      // A stale request from a previous account must not clear a newer session.
      if (requestToken != null && _token == requestToken) await logout();
      throw Exception('نشست این درخواست معتبر نیست؛ در صورت نیاز دوباره وارد شوید.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(body['error']?.toString() ?? 'خطای سرور (${response.statusCode})');
    }
    return body;
  }

  Future<String?> requestOtp(String phone) async {
    await _request('POST', '/v1/auth/request-otp', data: {'phone': phone});
    // Verification codes must be delivered through the configured trusted channel,
    // never returned to or displayed by the client application.
    return null;
  }

  Future<void> verifyOtp(String phone, String code) async {
    final result = await _request('POST', '/v1/auth/verify-otp', data: {'phone': phone, 'code': code});
    final token = result['token']?.toString().trim() ?? '';
    final userData = result['user'];
    if (token.isEmpty || userData is! Map) {
      throw Exception('پاسخ احراز هویت کامل نیست؛ ورود انجام نشد.');
    }
    final user = Map<String, dynamic>.from(userData);
    final userId = user['id']?.toString().trim() ?? '';
    if (userId.isEmpty) {
      throw Exception('شناسهٔ حساب در پاسخ سرور معتبر نیست؛ ورود انجام نشد.');
    }
    final prefs = await SharedPreferences.getInstance();
    try {
      await _secureStorage.write(key: _secureTokenKey, value: token);
      final storedToken = (await _secureStorage.read(key: _secureTokenKey))?.trim();
      if (storedToken != token) {
        throw Exception('تأیید ذخیره‌سازی امن نشست ناموفق بود.');
      }
      final userSaved = await prefs.setString('gapino_user', jsonEncode(user));
      if (!userSaved) {
        throw Exception('ذخیرهٔ اطلاعات حساب انجام نشد.');
      }
      // Remove any legacy plaintext token only after the secure token and user
      // snapshot have both been persisted successfully.
      if (prefs.containsKey('gapino_token')) {
        final legacyRemoved = await prefs.remove('gapino_token');
        if (!legacyRemoved && prefs.containsKey('gapino_token')) {
          throw Exception('حذف نشست قدیمی از حافظهٔ ناامن انجام نشد.');
        }
      }
    } catch (_) {
      await _secureStorage.delete(key: _secureTokenKey);
      await prefs.remove('gapino_user');
      throw Exception('ذخیرهٔ امن نشست انجام نشد؛ دوباره تلاش کنید.');
    }
    _token = token;
    currentUser = user;
    _sessionValidated = true;
    await flushOutbox();
  }

  Future<void> logout() async {
    _token = null; currentUser = null; _sessionValidated = false;
    final prefs = await SharedPreferences.getInstance();
    await _clearPersistedSession(prefs);
  }

  Future<List<Map<String, dynamic>>> rooms() async {
    final result = await _request('GET', '/v1/rooms', auth: true);
    return (result['rooms'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
  }

  String? get _activeOwnerId => currentUser?['id']?.toString();
  String _cacheKey(String kind, String id, String? ownerId) => 'gapino_cache_${ownerId ?? 'anonymous'}_${kind}_$id';
  Future<List<Map<String, dynamic>>> _cachedMessages(String kind, String id) async {
    final ownerId = _activeOwnerId;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey(kind, id, ownerId));
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e)).toList(); }
    catch (_) { return []; }
  }
  Future<void> _saveMessages(String kind, String id, List<Map<String, dynamic>> items, {String? ownerId}) async {
    final cacheOwner = ownerId ?? _activeOwnerId;
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(_cacheKey(kind, id, cacheOwner), jsonEncode(items));
    if (!saved) throw Exception('ذخیرهٔ پیام‌های گفتگو در حافظهٔ محلی انجام نشد.');
  }

  Future<List<Map<String, dynamic>>> _withPending(String kind, String id, List<Map<String, dynamic>> serverItems) async {
    final prefs = await SharedPreferences.getInstance();
    final queue = _readQueue(prefs);
    final ownerId = _activeOwnerId;
    final pending = queue.where((m) => ownerId != null && m['owner_id']?.toString() == ownerId && m['kind'] == kind && m['destination_id'].toString() == id).map((m) => <String, dynamic>{
      'id': m['client_message_id'], 'client_message_id': m['client_message_id'],
      'body': m['body'], 'created_at': m['created_at'], 'status': 'pending',
      'sender_id': currentUser?['id'],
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
    final path = kind == 'room' ? '/v1/rooms/$id/messages' : '/v1/conversations/$id/messages';
    final ownerId = _activeOwnerId;
    final requestToken = _token;
    if (ownerId == null || requestToken == null || requestToken.isEmpty) return;
    try {
      final result = await _request('GET', path, auth: true, authToken: requestToken);
      if (_activeOwnerId != ownerId || _token != requestToken) return;
      final server = (result['messages'] as List? ?? []).map((e) => Map<String, dynamic>.from(e)).toList();
      await _saveMessages(kind, id, server, ownerId: ownerId);
      if (_activeOwnerId == ownerId && _token == requestToken) unawaited(flushOutbox());
    } catch (_) {
      if (_activeOwnerId == ownerId && _token == requestToken) unawaited(flushOutbox());
    }
  }

  Future<List<Map<String, dynamic>>> messages(String roomId) async {
    final cached = await _cachedMessages('room', roomId);
    unawaited(_refreshRemoteMessages('room', roomId));
    return _withPending('room', roomId, cached);
  }

  Future<void> sendRoomMessage(String roomId, String text) async {
    await _enqueue('room', roomId, text);
    unawaited(flushOutbox());
  }

  Future<Map<String, dynamic>> findUserByPhone(String phone) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای جست‌وجوی کاربر، نشست معتبر حساب لازم است.');
    }
    final normalized = phone.replaceAll(RegExp(r'\s+'), '').replaceFirst(RegExp(r'^0'), '+98');
    if (!RegExp(r'^\+?[0-9]{10,15}$').hasMatch(normalized)) {
      throw Exception('شمارهٔ واردشده معتبر نیست.');
    }
    final result = await _request(
      'GET',
      '/v1/users/lookup?phone=' + Uri.encodeQueryComponent(normalized),
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام جست‌وجوی کاربر تغییر کرده است.');
    }
    final rawUser = result['user'];
    if (rawUser is! Map) throw Exception('پروفایل دریافتی معتبر نیست.');
    final user = Map<String, dynamic>.from(rawUser);
    final userId = user['id']?.toString().trim() ?? '';
    if (userId.isEmpty || userId == requestOwner) {
      throw Exception('کاربر دیگری با شناسهٔ معتبر پیدا نشد.');
    }
    return user;
  }

  Future<String> createConversation(String userId) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    final targetId = userId.trim();
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای شروع گفت‌وگو، نشست معتبر حساب لازم است.');
    }
    if (targetId.isEmpty || targetId == requestOwner) {
      throw Exception('شناسهٔ کاربر مقصد معتبر نیست.');
    }
    final result = await _request(
      'POST',
      '/v1/conversations',
      auth: true,
      authToken: requestToken,
      data: {'user_id': targetId},
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ایجاد گفت‌وگو تغییر کرده است.');
    }
    final conversationId = result['conversation_id']?.toString().trim() ?? '';
    if (conversationId.isEmpty) throw Exception('شناسهٔ گفت‌وگو از سرور دریافت نشد.');
    return conversationId;
  }

  Future<Map<String, dynamic>> fetchConversationMessagesPage(
    String conversationId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    final id = conversationId.trim();
    final cursorTime = beforeCreatedAt?.trim() ?? '';
    final cursorId = beforeId?.trim() ?? '';
    if (requestToken == null || requestOwner == null || !_sessionValidated || id.isEmpty) {
      throw Exception('برای دریافت صفحهٔ پیام‌ها، نشست معتبر و شناسهٔ گفت‌وگو لازم است.');
    }
    if ((cursorTime.isEmpty) != (cursorId.isEmpty) || limit < 1 || limit > 100) {
      throw Exception('نشانگر ادامه یا اندازهٔ صفحه معتبر نیست.');
    }
    final query = <String, String>{'limit': limit.toString()};
    if (cursorTime.isNotEmpty) {
      query['before_created_at'] = cursorTime;
      query['before_id'] = cursorId;
    }
    final queryString = Uri(queryParameters: query).query;
    final result = await _request(
      'GET',
      '/v1/conversations/$id/messages?$queryString',
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت صفحهٔ پیام‌ها تغییر کرده است.');
    }
    final rawMessages = result['messages'];
    if (rawMessages is! List) throw Exception('فهرست پیام‌های سرور معتبر نیست.');
    final page = rawMessages
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    final cached = await _cachedMessages('conversation', id);
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [...cached, ...page]) {
      final messageId = message['id']?.toString().trim() ?? '';
      if (messageId.isNotEmpty) merged[messageId] = message;
    }
    final combined = merged.values.toList()
      ..sort((a, b) {
        final aTime = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
        final bTime = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
        final byTime = bTime.compareTo(aTime);
        if (byTime != 0) return byTime;
        return (b['id']?.toString() ?? '').compareTo(a['id']?.toString() ?? '');
      });
    await _saveMessages('conversation', id, combined, ownerId: requestOwner);
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ذخیرهٔ صفحهٔ پیام‌ها تغییر کرده است.');
    }
    final cursor = result['next_cursor'];
    return {
      'messages': page,
      'has_more': result['has_more'] == true,
      'next_cursor': cursor is Map ? Map<String, dynamic>.from(cursor) : null,
    };
  }

  Future<Map<String, dynamic>> fetchRoomMessagesPage(
    String roomId, {
    String? beforeCreatedAt,
    String? beforeId,
    int limit = 50,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    final id = roomId.trim();
    final cursorTime = beforeCreatedAt?.trim() ?? '';
    final cursorId = beforeId?.trim() ?? '';
    if (requestToken == null || requestOwner == null || !_sessionValidated || id.isEmpty) {
      throw Exception('برای دریافت پیام‌های اتاق، نشست معتبر و شناسهٔ اتاق لازم است.');
    }
    if ((cursorTime.isEmpty) != (cursorId.isEmpty) || limit < 1 || limit > 100) {
      throw Exception('نشانگر ادامه یا اندازهٔ صفحه معتبر نیست.');
    }
    final query = <String, String>{'limit': limit.toString()};
    if (cursorTime.isNotEmpty) {
      query['before_created_at'] = cursorTime;
      query['before_id'] = cursorId;
    }
    final result = await _request(
      'GET',
      '/v1/rooms/$id/messages?${Uri(queryParameters: query).query}',
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت پیام‌های اتاق تغییر کرده است.');
    }
    final rawMessages = result['messages'];
    if (rawMessages is! List) throw Exception('فهرست پیام‌های اتاق معتبر نیست.');
    final page = rawMessages
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    final cached = await _cachedMessages('room', id);
    final merged = <String, Map<String, dynamic>>{};
    for (final message in [...cached, ...page]) {
      final messageId = message['id']?.toString().trim() ?? '';
      if (messageId.isNotEmpty) merged[messageId] = message;
    }
    final combined = merged.values.toList()
      ..sort((a, b) {
        final aTime = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime(1970);
        final bTime = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime(1970);
        final byTime = bTime.compareTo(aTime);
        if (byTime != 0) return byTime;
        return (b['id']?.toString() ?? '').compareTo(a['id']?.toString() ?? '');
      });
    await _saveMessages('room', id, combined, ownerId: requestOwner);
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ذخیرهٔ پیام‌های اتاق تغییر کرده است.');
    }
    final cursor = result['next_cursor'];
    return {
      'messages': page,
      'has_more': result['has_more'] == true,
      'next_cursor': cursor is Map ? Map<String, dynamic>.from(cursor) : null,
    };
  }

  Future<List<Map<String, dynamic>>> fetchConversationMessages(String conversationId) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    final id = conversationId.trim();
    if (requestToken == null || requestOwner == null || !_sessionValidated || id.isEmpty) {
      throw Exception('برای دریافت پیام‌ها، نشست معتبر و شناسهٔ گفت‌وگو لازم است.');
    }
    final result = await _request(
      'GET',
      '/v1/conversations/$id/messages',
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت پیام‌ها تغییر کرده است.');
    }
    final rawMessages = result['messages'];
    if (rawMessages is! List) throw Exception('فهرست پیام‌های سرور معتبر نیست.');
    final items = rawMessages
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    await _saveMessages('conversation', id, items, ownerId: requestOwner);
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ذخیرهٔ پیام‌ها تغییر کرده است.');
    }
    return items;
  }

  Future<List<Map<String, dynamic>>> conversationMessages(String conversationId) async {
    final cached = await _cachedMessages('conversation', conversationId);
    unawaited(_refreshRemoteMessages('conversation', conversationId));
    return _withPending('conversation', conversationId, cached);
  }

  Future<void> sendPrivateMessage(String conversationId, String text) async {
    await _enqueue('conversation', conversationId, text);
    unawaited(flushOutbox());
  }

  List<Map<String, dynamic>> _readQueue(SharedPreferences prefs) {
    final raw = prefs.getString('gapino_outbox');
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e)).toList(); }
    catch (_) { return []; }
  }

  Future<void> _withOutboxWriteLock(Future<void> Function(SharedPreferences prefs) action) {
    final previous = _outboxWriteLock;
    final release = Completer<void>();
    _outboxWriteLock = release.future;
    return () async {
      await previous;
      try {
        final prefs = await SharedPreferences.getInstance();
        await action(prefs);
      } finally {
        release.complete();
      }
    }();
  }

  Future<void> _enqueue(String kind, String destinationId, String text) async {
    final ownerId = currentUser?['id']?.toString();
    if (!isLoggedIn || ownerId == null || ownerId.isEmpty) {
      throw Exception('برای ذخیرهٔ پیام در صف ارسال، ابتدا وارد حساب شوید.');
    }
    await _withOutboxWriteLock((prefs) async {
      final queue = _readQueue(prefs);
      final id = '${DateTime.now().microsecondsSinceEpoch}_${queue.length}';
      queue.add({'kind': kind, 'destination_id': destinationId, 'body': text,
        'client_message_id': id, 'owner_id': ownerId,
        'created_at': DateTime.now().toUtc().toIso8601String()});
      final saved = await prefs.setString('gapino_outbox', jsonEncode(queue));
      if (!saved) throw Exception('ذخیرهٔ پیام در صف ارسال آفلاین انجام نشد.');
    });
  }

  Future<void> flushOutbox() async {
    if (_flushingOutbox || !isLoggedIn || !configured) return;
    final flushOwner = _activeOwnerId;
    final flushToken = _token;
    if (flushOwner == null || flushToken == null || flushToken.isEmpty) return;
    if (!_sessionValidated) {
      final valid = await _validateRestoredSession(token: flushToken, ownerId: flushOwner);
      if (!valid || _activeOwnerId != flushOwner || _token != flushToken) return;
    }
    _flushingOutbox = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final queue = _readQueue(prefs);
      final remaining = <Map<String, dynamic>>[];
      final activeOwner = currentUser?['id']?.toString();
      for (var i = 0; i < queue.length; i++) {
        final item = queue[i];
        // Never send another account's queued messages after an account switch.
        // Legacy entries without owner_id are retained locally and are not auto-sent.
        if (activeOwner == null || activeOwner != flushOwner || _token != flushToken || item['owner_id']?.toString() != flushOwner) {
          remaining.add(item);
          continue;
        }
        try {
          final kind = item['kind'];
          if (kind != 'room' && kind != 'conversation') {
            remaining.add(item);
            continue;
          }
          final destination = item['destination_id']?.toString() ?? '';
          final messageBody = item['body']?.toString() ?? '';
          final clientId = item['client_message_id']?.toString() ?? '';
          if (destination.isEmpty || messageBody.isEmpty || clientId.isEmpty) {
            remaining.add(item);
            continue;
          }
          final payload = <String, dynamic>{'body': messageBody, 'client_message_id': clientId};
          payload[kind == 'room' ? 'room_id' : 'conversation_id'] = destination;
          if (_activeOwnerId != flushOwner || _token != flushToken) {
            remaining.addAll(queue.skip(i));
            break;
          }
          await _request('POST', '/v1/messages', auth: true, authToken: flushToken, data: payload);
          if (_activeOwnerId != flushOwner || _token != flushToken) {
            remaining.addAll(queue.skip(i + 1));
            break;
          }
        } catch (_) {
          remaining.addAll(queue.skip(i));
          break;
        }
      }
      // Merge and persist under the same lock used by enqueue to avoid lost updates.
      final originalIds = queue.map((item) => item['client_message_id']?.toString()).whereType<String>().toSet();
      await _withOutboxWriteLock((latestPrefs) async {
        final latestQueue = _readQueue(latestPrefs);
        final merged = <Map<String, dynamic>>[
          ...remaining,
          ...latestQueue.where((item) {
            final id = item['client_message_id']?.toString();
            return id == null || !originalIds.contains(id);
          }),
        ];
        final saved = await latestPrefs.setString('gapino_outbox', jsonEncode(merged));
        if (!saved) throw Exception('به‌روزرسانی صف پیام‌های آفلاین انجام نشد.');
      });
    } finally { _flushingOutbox = false; }
  }

  Future<Map<String, dynamic>> updateModerationReportStatus({
    required String reportId,
    required String status,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای رسیدگی، نشست معتبر مدیر لازم است.');
    }
    if (currentUser?['is_admin'] != true) {
      throw Exception('این عملیات فقط برای مدیران مجاز است.');
    }
    if (!const {'reviewing', 'resolved', 'dismissed'}.contains(status)) {
      throw Exception('وضعیت انتخاب‌شده معتبر نیست.');
    }
    final result = await _request(
      'PATCH',
      '/v1/admin/reports/status',
      auth: true,
      authToken: requestToken,
      data: {'report_id': reportId, 'status': status},
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ثبت نتیجهٔ رسیدگی تغییر کرده است.');
    }
    final report = result['report'];
    if (report is! Map) {
      throw Exception('پاسخ سرور برای تغییر وضعیت گزارش معتبر نیست.');
    }
    return Map<String, dynamic>.from(report);
  }

  Future<List<Map<String, dynamic>>> fetchModerationReports({
    String status = 'open',
    int limit = 50,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای مشاهدهٔ گزارش‌ها، نشست معتبر مدیر لازم است.');
    }
    if (currentUser?['is_admin'] != true) {
      throw Exception('این بخش فقط برای مدیران مجاز است.');
    }
    const allowedStatuses = {'open', 'reviewing', 'resolved', 'dismissed', 'all'};
    if (!allowedStatuses.contains(status)) {
      throw Exception('وضعیت انتخاب‌شده برای گزارش معتبر نیست.');
    }
    final safeLimit = limit.clamp(1, 100);
    final result = await _request(
      'GET',
      '/v1/admin/reports?status=${Uri.encodeQueryComponent(status)}&limit=$safeLimit',
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت گزارش‌ها تغییر کرده است.');
    }
    final rawReports = result['reports'];
    if (rawReports is! List) {
      throw Exception('فهرست گزارش‌های دریافتی معتبر نیست.');
    }
    return rawReports
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> submitReport({
    String? targetUserId,
    String? messageId,
    required String reason,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    final normalizedTarget = targetUserId?.trim() ?? '';
    final normalizedMessage = messageId?.trim() ?? '';
    final normalizedReason = reason.trim();
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای ثبت گزارش آنلاین، ابتدا نشست معتبر حساب لازم است.');
    }
    if ((normalizedTarget.isEmpty) == (normalizedMessage.isEmpty)) {
      throw Exception('برای گزارش باید دقیقاً یک هدف انتخاب شود.');
    }
    if (normalizedReason.length < 5 || normalizedReason.length > 500) {
      throw Exception('توضیح گزارش باید بین ۵ تا ۵۰۰ نویسه باشد.');
    }
    final result = await _request(
      'POST',
      '/v1/reports',
      auth: true,
      authToken: requestToken,
      data: {
        if (normalizedTarget.isNotEmpty) 'target_user_id': normalizedTarget,
        if (normalizedMessage.isNotEmpty) 'message_id': normalizedMessage,
        'reason': normalizedReason,
      },
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ثبت گزارش تغییر کرده است.');
    }
    final report = result['report'];
    if (report is! Map || report['id'] == null) {
      throw Exception('پاسخ ثبت گزارش کامل نیست.');
    }
    return Map<String, dynamic>.from(report);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String displayName,
    required String bio,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای ویرایش پروفایل آنلاین، ابتدا نشست معتبر حساب لازم است.');
    }
    final result = await _request(
      'POST',
      '/v1/me/profile',
      auth: true,
      authToken: requestToken,
      data: {'display_name': displayName.trim(), 'bio': bio.trim()},
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ذخیرهٔ پروفایل تغییر کرده است.');
    }
    final remoteUser = Map<String, dynamic>.from(result['user'] as Map);
    if (remoteUser['id']?.toString() != requestOwner) {
      throw Exception('پروفایل دریافتی متعلق به حساب فعال نیست.');
    }
    currentUser = remoteUser;
    return remoteUser;
  }

  Future<Map<String, dynamic>> me() async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null) throw Exception('برای دریافت اطلاعات حساب ابتدا وارد شوید.');
    final result = await _request('GET', '/v1/me', auth: true, authToken: requestToken);
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت اطلاعات حساب تغییر کرده است.');
    }
    final remoteUser = Map<String, dynamic>.from(result['user'] as Map);
    if (remoteUser['id']?.toString() != requestOwner) {
      throw Exception('شناسهٔ حساب دریافتی با نشست فعال مطابقت ندارد.');
    }
    currentUser = remoteUser;
    _sessionValidated = true;
    return currentUser!;
  }
}
).hasMatch(normalized)) {
      throw Exception('شمارهٔ واردشده معتبر نیست.');
    }
    final result = await _request(
      'GET',
      '/v1/users/lookup?phone=${Uri.encodeQueryComponent(normalized)}',
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام جست‌وجوی کاربر تغییر کرده است.');
    }
    final rawUser = result['user'];
    if (rawUser is! Map) throw Exception('پروفایل دریافتی معتبر نیست.');
    final user = Map<String, dynamic>.from(rawUser);
    final userId = user['id']?.toString().trim() ?? '';
    if (userId.isEmpty || userId == requestOwner) {
      throw Exception('کاربر دیگری با شناسهٔ معتبر پیدا نشد.');
    }
    return user;
  }

  Future<String> createConversation(String userId) async {
    final result = await _request('POST', '/v1/conversations', auth: true, data: {'user_id': userId});
    return result['conversation_id'].toString();
  }

  Future<List<Map<String, dynamic>>> conversationMessages(String conversationId) async {
    final cached = await _cachedMessages('conversation', conversationId);
    unawaited(_refreshRemoteMessages('conversation', conversationId));
    return _withPending('conversation', conversationId, cached);
  }

  Future<void> sendPrivateMessage(String conversationId, String text) async {
    await _enqueue('conversation', conversationId, text);
    unawaited(flushOutbox());
  }

  List<Map<String, dynamic>> _readQueue(SharedPreferences prefs) {
    final raw = prefs.getString('gapino_outbox');
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).map((e) => Map<String, dynamic>.from(e)).toList(); }
    catch (_) { return []; }
  }

  Future<void> _withOutboxWriteLock(Future<void> Function(SharedPreferences prefs) action) {
    final previous = _outboxWriteLock;
    final release = Completer<void>();
    _outboxWriteLock = release.future;
    return () async {
      await previous;
      try {
        final prefs = await SharedPreferences.getInstance();
        await action(prefs);
      } finally {
        release.complete();
      }
    }();
  }

  Future<void> _enqueue(String kind, String destinationId, String text) async {
    final ownerId = currentUser?['id']?.toString();
    if (!isLoggedIn || ownerId == null || ownerId.isEmpty) {
      throw Exception('برای ذخیرهٔ پیام در صف ارسال، ابتدا وارد حساب شوید.');
    }
    await _withOutboxWriteLock((prefs) async {
      final queue = _readQueue(prefs);
      final id = '${DateTime.now().microsecondsSinceEpoch}_${queue.length}';
      queue.add({'kind': kind, 'destination_id': destinationId, 'body': text,
        'client_message_id': id, 'owner_id': ownerId,
        'created_at': DateTime.now().toUtc().toIso8601String()});
      final saved = await prefs.setString('gapino_outbox', jsonEncode(queue));
      if (!saved) throw Exception('ذخیرهٔ پیام در صف ارسال آفلاین انجام نشد.');
    });
  }

  Future<void> flushOutbox() async {
    if (_flushingOutbox || !isLoggedIn || !configured) return;
    final flushOwner = _activeOwnerId;
    final flushToken = _token;
    if (flushOwner == null || flushToken == null || flushToken.isEmpty) return;
    if (!_sessionValidated) {
      final valid = await _validateRestoredSession(token: flushToken, ownerId: flushOwner);
      if (!valid || _activeOwnerId != flushOwner || _token != flushToken) return;
    }
    _flushingOutbox = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final queue = _readQueue(prefs);
      final remaining = <Map<String, dynamic>>[];
      final activeOwner = currentUser?['id']?.toString();
      for (var i = 0; i < queue.length; i++) {
        final item = queue[i];
        // Never send another account's queued messages after an account switch.
        // Legacy entries without owner_id are retained locally and are not auto-sent.
        if (activeOwner == null || activeOwner != flushOwner || _token != flushToken || item['owner_id']?.toString() != flushOwner) {
          remaining.add(item);
          continue;
        }
        try {
          final kind = item['kind'];
          if (kind != 'room' && kind != 'conversation') {
            remaining.add(item);
            continue;
          }
          final destination = item['destination_id']?.toString() ?? '';
          final messageBody = item['body']?.toString() ?? '';
          final clientId = item['client_message_id']?.toString() ?? '';
          if (destination.isEmpty || messageBody.isEmpty || clientId.isEmpty) {
            remaining.add(item);
            continue;
          }
          final payload = <String, dynamic>{'body': messageBody, 'client_message_id': clientId};
          payload[kind == 'room' ? 'room_id' : 'conversation_id'] = destination;
          if (_activeOwnerId != flushOwner || _token != flushToken) {
            remaining.addAll(queue.skip(i));
            break;
          }
          await _request('POST', '/v1/messages', auth: true, authToken: flushToken, data: payload);
          if (_activeOwnerId != flushOwner || _token != flushToken) {
            remaining.addAll(queue.skip(i + 1));
            break;
          }
        } catch (_) {
          remaining.addAll(queue.skip(i));
          break;
        }
      }
      // Merge and persist under the same lock used by enqueue to avoid lost updates.
      final originalIds = queue.map((item) => item['client_message_id']?.toString()).whereType<String>().toSet();
      await _withOutboxWriteLock((latestPrefs) async {
        final latestQueue = _readQueue(latestPrefs);
        final merged = <Map<String, dynamic>>[
          ...remaining,
          ...latestQueue.where((item) {
            final id = item['client_message_id']?.toString();
            return id == null || !originalIds.contains(id);
          }),
        ];
        final saved = await latestPrefs.setString('gapino_outbox', jsonEncode(merged));
        if (!saved) throw Exception('به‌روزرسانی صف پیام‌های آفلاین انجام نشد.');
      });
    } finally { _flushingOutbox = false; }
  }

  Future<Map<String, dynamic>> updateModerationReportStatus({
    required String reportId,
    required String status,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای رسیدگی، نشست معتبر مدیر لازم است.');
    }
    if (currentUser?['is_admin'] != true) {
      throw Exception('این عملیات فقط برای مدیران مجاز است.');
    }
    if (!const {'reviewing', 'resolved', 'dismissed'}.contains(status)) {
      throw Exception('وضعیت انتخاب‌شده معتبر نیست.');
    }
    final result = await _request(
      'PATCH',
      '/v1/admin/reports/status',
      auth: true,
      authToken: requestToken,
      data: {'report_id': reportId, 'status': status},
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ثبت نتیجهٔ رسیدگی تغییر کرده است.');
    }
    final report = result['report'];
    if (report is! Map) {
      throw Exception('پاسخ سرور برای تغییر وضعیت گزارش معتبر نیست.');
    }
    return Map<String, dynamic>.from(report);
  }

  Future<List<Map<String, dynamic>>> fetchModerationReports({
    String status = 'open',
    int limit = 50,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای مشاهدهٔ گزارش‌ها، نشست معتبر مدیر لازم است.');
    }
    if (currentUser?['is_admin'] != true) {
      throw Exception('این بخش فقط برای مدیران مجاز است.');
    }
    const allowedStatuses = {'open', 'reviewing', 'resolved', 'dismissed', 'all'};
    if (!allowedStatuses.contains(status)) {
      throw Exception('وضعیت انتخاب‌شده برای گزارش معتبر نیست.');
    }
    final safeLimit = limit.clamp(1, 100);
    final result = await _request(
      'GET',
      '/v1/admin/reports?status=${Uri.encodeQueryComponent(status)}&limit=$safeLimit',
      auth: true,
      authToken: requestToken,
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت گزارش‌ها تغییر کرده است.');
    }
    final rawReports = result['reports'];
    if (rawReports is! List) {
      throw Exception('فهرست گزارش‌های دریافتی معتبر نیست.');
    }
    return rawReports
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<Map<String, dynamic>> submitReport({
    String? targetUserId,
    String? messageId,
    required String reason,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    final normalizedTarget = targetUserId?.trim() ?? '';
    final normalizedMessage = messageId?.trim() ?? '';
    final normalizedReason = reason.trim();
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای ثبت گزارش آنلاین، ابتدا نشست معتبر حساب لازم است.');
    }
    if ((normalizedTarget.isEmpty) == (normalizedMessage.isEmpty)) {
      throw Exception('برای گزارش باید دقیقاً یک هدف انتخاب شود.');
    }
    if (normalizedReason.length < 5 || normalizedReason.length > 500) {
      throw Exception('توضیح گزارش باید بین ۵ تا ۵۰۰ نویسه باشد.');
    }
    final result = await _request(
      'POST',
      '/v1/reports',
      auth: true,
      authToken: requestToken,
      data: {
        if (normalizedTarget.isNotEmpty) 'target_user_id': normalizedTarget,
        if (normalizedMessage.isNotEmpty) 'message_id': normalizedMessage,
        'reason': normalizedReason,
      },
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ثبت گزارش تغییر کرده است.');
    }
    final report = result['report'];
    if (report is! Map || report['id'] == null) {
      throw Exception('پاسخ ثبت گزارش کامل نیست.');
    }
    return Map<String, dynamic>.from(report);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String displayName,
    required String bio,
  }) async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null || !_sessionValidated) {
      throw Exception('برای ویرایش پروفایل آنلاین، ابتدا نشست معتبر حساب لازم است.');
    }
    final result = await _request(
      'POST',
      '/v1/me/profile',
      auth: true,
      authToken: requestToken,
      data: {'display_name': displayName.trim(), 'bio': bio.trim()},
    );
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام ذخیرهٔ پروفایل تغییر کرده است.');
    }
    final remoteUser = Map<String, dynamic>.from(result['user'] as Map);
    if (remoteUser['id']?.toString() != requestOwner) {
      throw Exception('پروفایل دریافتی متعلق به حساب فعال نیست.');
    }
    currentUser = remoteUser;
    return remoteUser;
  }

  Future<Map<String, dynamic>> me() async {
    final requestToken = _token;
    final requestOwner = _activeOwnerId;
    if (requestToken == null || requestOwner == null) throw Exception('برای دریافت اطلاعات حساب ابتدا وارد شوید.');
    final result = await _request('GET', '/v1/me', auth: true, authToken: requestToken);
    if (_token != requestToken || _activeOwnerId != requestOwner) {
      throw Exception('نشست هنگام دریافت اطلاعات حساب تغییر کرده است.');
    }
    final remoteUser = Map<String, dynamic>.from(result['user'] as Map);
    if (remoteUser['id']?.toString() != requestOwner) {
      throw Exception('شناسهٔ حساب دریافتی با نشست فعال مطابقت ندارد.');
    }
    currentUser = remoteUser;
    _sessionValidated = true;
    return currentUser!;
  }
}
