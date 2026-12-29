import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Account-partitioned encrypted outbox for text messages.
///
/// The storage plugin encrypts values using the platform secure storage
/// facilities. No auth tokens, signed URLs or credentials are stored here.
class DurableMessageOutbox {
  DurableMessageOutbox._();
  static final DurableMessageOutbox instance = DurableMessageOutbox._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const int _schemaVersion = 1;
  Future<void> _writeChain = Future<void>.value();

  String _key(String ownerId) => 'gapino_message_outbox_v1_$ownerId';

  Future<T> _serialized<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeChain = _writeChain.then((_) async {
      try {
        completer.complete(await action());
      } catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  Future<List<Map<String, dynamic>>> _read(String ownerId) async {
    final raw = await _storage.read(key: _key(ownerId));
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['schema_version'] != _schemaVersion ||
        decoded['owner_id'] != ownerId ||
        decoded['items'] is! List) {
      throw const FormatException('ساختار صف امن پیام‌ها معتبر نیست.');
    }
    return (decoded['items'] as List)
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> _write(
    String ownerId,
    List<Map<String, dynamic>> items,
  ) async {
    await _storage.write(
      key: _key(ownerId),
      value: jsonEncode({
        'schema_version': _schemaVersion,
        'owner_id': ownerId,
        'items': items,
      }),
    );
  }

  Future<void> enqueueText({
    required String ownerId,
    required String conversationId,
    required String operationId,
    required String body,
  }) => _serialized(() async {
    final items = await _read(ownerId);
    final existing = items.where((item) => item['operation_id'] == operationId);
    if (existing.isNotEmpty) {
      final item = existing.first;
      if (item['conversation_id'] != conversationId ||
          item['body'] != body ||
          item['kind'] != 'text') {
        throw const FormatException(
          'شناسه عملیات قبلاً به محتوای دیگری اختصاص یافته است.',
        );
      }
      return;
    }
    items.add({
      'operation_id': operationId,
      'conversation_id': conversationId,
      'kind': 'text',
      'body': body,
      'state': 'queued',
      'attempt_count': 0,
      'next_attempt_at': DateTime.now().toUtc().toIso8601String(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'last_error_class': null,
    });
    await _write(ownerId, items);
  });

  Future<List<Map<String, dynamic>>> dueText({
    required String ownerId,
    int limit = 20,
  }) async {
    final items = await _read(ownerId);
    final now = DateTime.now().toUtc();
    return items.where((item) {
      if (item['kind'] != 'text' || item['state'] != 'queued') return false;
      final due = DateTime.tryParse(item['next_attempt_at']?.toString() ?? '');
      return due == null || !due.isAfter(now);
    }).take(limit.clamp(1, 50).toInt()).toList();
  }

  Future<List<Map<String, dynamic>>> queuedItems(String ownerId) async {
    final items = await _read(ownerId);
    return items
        .where((item) => item['kind'] == 'text' && item['state'] == 'queued')
        .toList();
  }

  Future<int> attemptCount({
    required String ownerId,
    required String operationId,
  }) async {
    final items = await _read(ownerId);
    final matches = items.where((item) => item['operation_id'] == operationId);
    if (matches.isEmpty) return 0;
    return (matches.first['attempt_count'] as num?)?.toInt() ?? 0;
  }

  Future<void> markRetry({
    required String ownerId,
    required String operationId,
    required int attemptCount,
    required String errorClass,
  }) => _serialized(() async {
    final items = await _read(ownerId);
    final index = items.indexWhere((item) => item['operation_id'] == operationId);
    if (index < 0) return;
    final boundedAttempts = attemptCount.clamp(1, 12).toInt();
    final baseSeconds = 2 * (1 << (boundedAttempts - 1));
    final delaySeconds = baseSeconds.clamp(2, 3600).toInt();
    items[index]
      ..['state'] = 'queued'
      ..['attempt_count'] = boundedAttempts
      ..['next_attempt_at'] = DateTime.now()
          .toUtc()
          .add(Duration(seconds: delaySeconds))
          .toIso8601String()
      ..['last_error_class'] = errorClass;
    await _write(ownerId, items);
  });

  Future<void> markFailed({
    required String ownerId,
    required String operationId,
    required String errorClass,
  }) => _serialized(() async {
    final items = await _read(ownerId);
    final index = items.indexWhere((item) => item['operation_id'] == operationId);
    if (index < 0) return;
    items[index]
      ..['state'] = 'failed'
      ..['last_error_class'] = errorClass;
    await _write(ownerId, items);
  });

  Future<void> complete({
    required String ownerId,
    required String operationId,
  }) => _serialized(() async {
    final items = await _read(ownerId);
    items.removeWhere((item) => item['operation_id'] == operationId);
    await _write(ownerId, items);
  });

  Future<int> pendingCount(String ownerId) async =>
      (await _read(ownerId)).where((item) => item['state'] == 'queued').length;
}
