import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class GapinoSecureAuthStorage extends LocalStorage {
  static const String _storageKey = 'gapino_supabase_auth_session';
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> accessToken() => _storage.read(key: _storageKey);

  @override
  Future<bool> hasAccessToken() => _storage.containsKey(key: _storageKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _storage.write(key: _storageKey, value: persistSessionString);

  @override
  Future<void> removePersistedSession() =>
      _storage.delete(key: _storageKey);
}
