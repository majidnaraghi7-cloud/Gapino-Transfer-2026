import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

/// Encrypted, account-isolated durable queue for image attachments.
/// File bytes use AES-256-GCM; the account key and queue metadata are stored
/// in platform secure storage. No access tokens or signed URLs are persisted.
class DurableMediaOutbox {
  DurableMediaOutbox._();

  static final DurableMediaOutbox instance = DurableMediaOutbox._();
  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const int _schemaVersion = 1;
  static const int _maxImageBytes = 20 * 1024 * 1024;
  static final AesGcm _cipher = AesGcm.with256bits();
  Future<void> _writeChain = Future<void>.value();

  String _metadataKey(String ownerId) => 'gapino_media_outbox_v1_$ownerId';
  String _encryptionKeyName(String ownerId) => 'gapino_media_key_v1_$ownerId';

  bool _validOwner(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  bool _validOperationId(String value) =>
      RegExp(r'^[0-9]{20,32}$').hasMatch(value);

  Future<String> _digest(List<int> bytes) async {
    final digest = await Sha256().hash(bytes);
    return digest.bytes
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
  }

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

  Future<SecretKey> _loadOrCreateKey(String ownerId) async {
    final keyName = _encryptionKeyName(ownerId);
    final stored = await _storage.read(key: keyName);
    if (stored != null) {
      final bytes = base64Decode(stored);
      if (bytes.length != 32) {
        throw const FormatException('کلید رمزگذاری صف رسانه معتبر نیست.');
      }
      return SecretKey(bytes);
    }

    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    await _storage.write(key: keyName, value: base64Encode(bytes));
    final verified = await _storage.read(key: keyName);
    if (verified == null || base64Decode(verified).length != 32) {
      throw StateError('ذخیره امن کلید صف رسانه تأیید نشد.');
    }
    return SecretKey(bytes);
  }

  Future<Directory> _accountDirectory(String ownerId) async {
    if (!_validOwner(ownerId)) {
      throw const FormatException('شناسه حساب برای صف رسانه معتبر نیست.');
    }
    final root = await getApplicationSupportDirectory();
    final directory = Directory(
      root.path +
      Platform.pathSeparator +
      'gapino_media_outbox' +
      Platform.pathSeparator +
      ownerId,
    );
    await directory.create(recursive: true);
    return directory;
  }

  Future<List<Map<String, dynamic>>> _read(String ownerId) async {
    final raw = await _storage.read(key: _metadataKey(ownerId));
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['schema_version'] != _schemaVersion ||
        decoded['owner_id'] != ownerId ||
        decoded['items'] is! List) {
      throw const FormatException('ساختار صف امن رسانه معتبر نیست.');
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
      key: _metadataKey(ownerId),
      value: jsonEncode({
        'schema_version': _schemaVersion,
        'owner_id': ownerId,
        'items': items,
      }),
    );
  }

  Future<void> enqueueImage({
    required String ownerId,
    required String conversationId,
    required String operationId,
    required Uint8List bytes,
    required String mimeType,
  }) => _serialized(() async {
    if (!_validOwner(ownerId) || !_validOperationId(operationId)) {
      throw const FormatException('شناسه حساب یا عملیات رسانه معتبر نیست.');
    }
    if (!_validOwner(conversationId)) {
      throw const FormatException('شناسه گفتگوی رسانه معتبر نیست.');
    }
    final normalizedMime = mimeType.trim().toLowerCase();
    if (!{'image/jpeg', 'image/png', 'image/webp'}.contains(normalizedMime)) {
      throw const FormatException('قالب تصویر برای صف آفلاین پشتیبانی نمی‌شود.');
    }
    if (bytes.isEmpty || bytes.length > _maxImageBytes) {
      throw const FormatException('حجم تصویر باید حداکثر ۲۰ مگابایت باشد.');
    }

    final digest = await _digest(bytes);
    final items = await _read(ownerId);
    final existingIndex = items.indexWhere(
      (item) => item['operation_id'] == operationId,
    );
    if (existingIndex >= 0) {
      final existing = items[existingIndex];
      if (existing['conversation_id'] != conversationId ||
          existing['mime_type'] != normalizedMime ||
          existing['sha256'] != digest) {
        throw const FormatException(
          'شناسه عملیات قبلاً به تصویر دیگری اختصاص یافته است.',
        );
      }
      return;
    }

    final key = await _loadOrCreateKey(ownerId);
    final random = Random.secure();
    final nonce = List<int>.generate(12, (_) => random.nextInt(256));
    final box = await _cipher.encrypt(bytes, secretKey: key, nonce: nonce);
    final directory = await _accountDirectory(ownerId);
    final file = File(
      directory.path + Platform.pathSeparator + operationId + '.gcm',
    );
    final packed = Uint8List.fromList([
      ...box.nonce,
      ...box.mac.bytes,
      ...box.cipherText,
    ]);
    await file.writeAsBytes(packed, flush: true);

    try {
      items.add({
        'operation_id': operationId,
        'conversation_id': conversationId,
        'kind': 'image',
        'mime_type': normalizedMime,
        'sha256': digest,
        'encrypted_file': file.path,
        'media_path': null,
        'state': 'queued',
        'attempt_count': 0,
        'next_attempt_at': DateTime.now().toUtc().toIso8601String(),
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'last_error_class': null,
      });
      await _write(ownerId, items);
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  });

  Future<List<Map<String, dynamic>>> dueImages({
    required String ownerId,
    int limit = 10,
  }) async {
    final items = await _read(ownerId);
    final now = DateTime.now().toUtc();
    return items.where((item) {
      if (item['kind'] != 'image' || item['state'] != 'queued') return false;
      final due = DateTime.tryParse(item['next_attempt_at']?.toString() ?? '');
      return due == null || !due.isAfter(now);
    }).take(limit.clamp(1, 20).toInt()).toList();
  }

  Future<List<Map<String, dynamic>>> queuedItems(String ownerId) async {
    final items = await _read(ownerId);
    return items
        .where((item) => item['kind'] == 'image' && item['state'] == 'queued')
        .toList();
  }

  Future<Map<String, dynamic>?> getImage({
    required String ownerId,
    required String operationId,
  }) async {
    final items = await _read(ownerId);
    for (final item in items) {
      if (item['kind'] == 'image' && item['operation_id'] == operationId) {
        return item;
      }
    }
    return null;
  }

  Future<Uint8List> decryptImage({
    required String ownerId,
    required String operationId,
  }) async {
    final item = await getImage(ownerId: ownerId, operationId: operationId);
    if (item == null) throw StateError('تصویر صف‌شده پیدا نشد.');
    final filePath = item['encrypted_file']?.toString() ?? '';
    if (filePath.isEmpty) throw StateError('مسیر فایل رمزگذاری‌شده معتبر نیست.');
    final file = File(filePath);
    if (!await file.exists()) throw StateError('فایل رمزگذاری‌شده صف پیدا نشد.');
    final packed = await file.readAsBytes();
    if (packed.length < 28) {
      throw const FormatException('فایل رمزگذاری‌شده ناقص است.');
    }
    final nonce = packed.sublist(0, 12);
    final mac = Mac(packed.sublist(12, 28));
    final cipherText = packed.sublist(28);
    final key = await _loadOrCreateKey(ownerId);
    final plain = await _cipher.decrypt(
      SecretBox(cipherText, nonce: nonce, mac: mac),
      secretKey: key,
    );
    final digest = await _digest(plain);
    if (digest != item['sha256']) {
      throw const FormatException('اعتبارسنجی تصویر رمزگشایی‌شده ناموفق بود.');
    }
    return Uint8List.fromList(plain);
  }

  Future<void> markUploaded({
    required String ownerId,
    required String operationId,
    required String mediaPath,
  }) => _serialized(() async {
    final items = await _read(ownerId);
    final index = items.indexWhere((item) => item['operation_id'] == operationId);
    if (index < 0) return;
    items[index]['media_path'] = mediaPath;
    await _write(ownerId, items);
  });

  Future<void> markRetry({
    required String ownerId,
    required String operationId,
    required int attemptCount,
    required String errorClass,
  }) => _serialized(() async {
    final items = await _read(ownerId);
    final index = items.indexWhere((item) => item['operation_id'] == operationId);
    if (index < 0) return;
    final bounded = attemptCount.clamp(1, 12).toInt();
    final seconds = (2 * (1 << (bounded - 1))).clamp(2, 3600).toInt();
    items[index]
      ..['state'] = 'queued'
      ..['attempt_count'] = bounded
      ..['next_attempt_at'] = DateTime.now().toUtc()
          .add(Duration(seconds: seconds)).toIso8601String()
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
    final index = items.indexWhere((item) => item['operation_id'] == operationId);
    if (index < 0) return;
    final path = items[index]['encrypted_file']?.toString() ?? '';
    items.removeAt(index);
    await _write(ownerId, items);
    if (path.isNotEmpty) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
  });

  Future<int> pendingCount(String ownerId) async =>
      (await _read(ownerId))
          .where((item) => item['kind'] == 'image' && item['state'] == 'queued')
          .length;
}
