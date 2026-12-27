import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Private media uploads use user-owned paths and the bucket's RLS policies.
class SupabaseMediaService {
  SupabaseMediaService._();
  static final SupabaseMediaService instance = SupabaseMediaService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('برای بارگذاری فایل وارد حساب شوید.');
    return id;
  }

  void _requireSameAccount(String expectedUserId) {
    if (_client.auth.currentUser?.id != expectedUserId) {
      throw StateError('حساب کاربری هنگام انجام عملیات تغییر کرده است.');
    }
  }

  String _extensionFor(String mimeType) {
    switch (mimeType.toLowerCase()) {
      case 'image/jpeg': return 'jpg';
      case 'image/png': return 'png';
      case 'image/webp': return 'webp';
      default: throw const FormatException('قالب تصویر پشتیبانی نمی‌شود.');
    }
  }

  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final ownerId = _userId;
    if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
      throw const FormatException('حجم تصویر نمایه باید حداکثر ۵ مگابایت باشد.');
    }
    final ext = _extensionFor(mimeType);
    final path = '$ownerId/avatar_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('avatars').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> uploadChatImage({
    required String conversationId,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final ownerId = _userId;
    if (conversationId.trim().isEmpty) {
      throw const FormatException('شناسه گفتگو معتبر نیست.');
    }
    if (bytes.isEmpty || bytes.length > 20 * 1024 * 1024) {
      throw const FormatException('حجم پیوست باید حداکثر ۲۰ مگابایت باشد.');
    }
    final ext = _extensionFor(mimeType);
    final path = '$conversationId/$ownerId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('chat-attachments').uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: mimeType, upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> createChatImageUrl(
    String path, {
    int expiresInSeconds = 300,
  }) async {
    final ownerId = _userId;
    if (path.trim().isEmpty) {
      throw const FormatException('مسیر پیوست معتبر نیست.');
    }
    final url = await _client.storage.from('chat-attachments').createSignedUrl(
      path,
      expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }
}
