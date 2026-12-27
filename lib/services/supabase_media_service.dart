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

  String _validatedImageExtension(Uint8List bytes, String mimeType) {
    final normalizedMime = mimeType.trim().toLowerCase();
    final matches = switch (normalizedMime) {
      'image/jpeg' =>
        bytes.length >= 3 &&
            bytes[0] == 0xFF &&
            bytes[1] == 0xD8 &&
            bytes[2] == 0xFF,
      'image/png' =>
        bytes.length >= 8 &&
            bytes[0] == 0x89 &&
            bytes[1] == 0x50 &&
            bytes[2] == 0x4E &&
            bytes[3] == 0x47 &&
            bytes[4] == 0x0D &&
            bytes[5] == 0x0A &&
            bytes[6] == 0x1A &&
            bytes[7] == 0x0A,
      'image/webp' =>
        bytes.length >= 12 &&
            bytes[0] == 0x52 &&
            bytes[1] == 0x49 &&
            bytes[2] == 0x46 &&
            bytes[3] == 0x46 &&
            bytes[8] == 0x57 &&
            bytes[9] == 0x45 &&
            bytes[10] == 0x42 &&
            bytes[11] == 0x50,
      _ => false,
    };
    if (!matches) {
      throw const FormatException('محتوای فایل با قالب تصویر اعلام‌شده مطابقت ندارد.');
    }
    return switch (normalizedMime) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw const FormatException('قالب تصویر پشتیبانی نمی‌شود.'),
    };
  }

  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final ownerId = _userId;
    final uploadBytes = Uint8List.fromList(bytes);
    if (uploadBytes.isEmpty || uploadBytes.length > 5 * 1024 * 1024) {
      throw const FormatException('حجم تصویر نمایه باید حداکثر ۵ مگابایت باشد.');
    }
    final normalizedMime = mimeType.trim().toLowerCase();
    final ext = _validatedImageExtension(uploadBytes, normalizedMime);
    final path = '$ownerId/avatar_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('avatars').uploadBinary(
      path,
      uploadBytes,
      fileOptions: FileOptions(contentType: normalizedMime, upsert: false),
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
    final uploadBytes = Uint8List.fromList(bytes);
    final normalizedConversationId = conversationId.trim();
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(normalizedConversationId)) {
      throw const FormatException('شناسه گفتگو معتبر نیست.');
    }
    if (uploadBytes.isEmpty || uploadBytes.length > 20 * 1024 * 1024) {
      throw const FormatException('حجم پیوست باید حداکثر ۲۰ مگابایت باشد.');
    }
    final normalizedMime = mimeType.trim().toLowerCase();
    final ext = _validatedImageExtension(uploadBytes, normalizedMime);
    final path = '$normalizedConversationId/$ownerId/${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('chat-attachments').uploadBinary(
      path,
      uploadBytes,
      fileOptions: FileOptions(contentType: normalizedMime, upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> createChatImageUrl(
    String path, {
    int expiresInSeconds = 300,
  }) async {
    final ownerId = _userId;
    final normalizedPath = path.trim();
    final segments = normalizedPath.split('/');
    final ownedImagePath = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}/[0-9a-fA-F-]{36}/[0-9]+\.(jpg|png|webp)    final url = await _client.storage.from('chat-attachments').createSignedUrl(
      normalizedPath,
      expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }
}
,
    ).hasMatch(normalizedPath);
    if (!ownedImagePath || segments.length != 3 || segments[1] != ownerId) {
      throw const FormatException('مسیر پیوست متعلق به این حساب یا معتبر نیست.');
    }
    final url = await _client.storage.from('chat-attachments').createSignedUrl(
      normalizedPath,
      expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }
}
