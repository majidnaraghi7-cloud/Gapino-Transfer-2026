import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Migrates Supabase's legacy SharedPreferences session to encrypted
/// platform storage. The plaintext copy is removed only after exact read-back
/// verification succeeds; on failure startup fails closed and the legacy
/// value is preserved for a safe retry.
class SecureSessionLocalStorage extends LocalStorage {
  SecureSessionLocalStorage({required this.persistSessionKey})
      : _legacy = SharedPreferencesLocalStorage(
          persistSessionKey: persistSessionKey,
        );

  final String persistSessionKey;
  final SharedPreferencesLocalStorage _legacy;
  final FlutterSecureStorage _secure = FlutterSecureStorage();
  bool _initialized = false;

  void _validateSession(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic> ||
        decoded['access_token'] is! String ||
        decoded['refresh_token'] is! String ||
        decoded['user'] is! Map) {
      throw const FormatException(
        'ذخیره نشست احراز هویت ساختار معتبر ندارد.',
      );
    }
  }

  Future<void> _requireInitialized() async {
    if (!_initialized) {
      throw StateError('ذخیره امن نشست هنوز راه‌اندازی نشده است.');
    }
  }

  @override
  Future<void> initialize() async {
    await _legacy.initialize();
    final secureValue = await _secure.read(key: persistSessionKey);
    if (secureValue != null) _validateSession(secureValue);

    final legacyValue = await _legacy.accessToken();
    if (secureValue == null && legacyValue != null) {
      _validateSession(legacyValue);
      await _secure.write(key: persistSessionKey, value: legacyValue);
      final verified = await _secure.read(key: persistSessionKey);
      if (verified != legacyValue) {
        throw StateError(
          'انتقال نشست به حافظه امن تأیید نشد؛ داده قدیمی حفظ شد.',
        );
      }
    } else if (secureValue != null && legacyValue != null) {
      // The secure copy is authoritative only after it passes validation.
      await _secure.delete(key: persistSessionKey);
      await _secure.write(key: persistSessionKey, value: secureValue);
      final verified = await _secure.read(key: persistSessionKey);
      if (verified != secureValue) {
        throw StateError('اعتبارسنجی مجدد نشست امن ناموفق بود.');
      }
    }

    final finalSecureValue = await _secure.read(key: persistSessionKey);
    if (finalSecureValue != null) {
      _validateSession(finalSecureValue);
      if (legacyValue != null) {
        await _legacy.removePersistedSession();
      }
    }
    _initialized = true;
  }

  @override
  Future<String?> accessToken() async {
    await _requireInitialized();
    return _secure.read(key: persistSessionKey);
  }

  @override
  Future<bool> hasAccessToken() async {
    await _requireInitialized();
    return _secure.containsKey(key: persistSessionKey);
  }

  @override
  Future<void> persistSession(String persistSessionString) async {
    await _requireInitialized();
    _validateSession(persistSessionString);
    await _secure.write(
      key: persistSessionKey,
      value: persistSessionString,
    );
    final verified = await _secure.read(key: persistSessionKey);
    if (verified != persistSessionString) {
      throw StateError('ذخیره نشست جدید در حافظه امن تأیید نشد.');
    }
    await _legacy.removePersistedSession();
  }

  @override
  Future<void> removePersistedSession() async {
    await _requireInitialized();
    await _secure.delete(key: persistSessionKey);
    await _legacy.removePersistedSession();
  }
}
