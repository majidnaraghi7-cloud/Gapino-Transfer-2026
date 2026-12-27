import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Private uploads use owner-scoped paths. Storage RLS remains authoritative.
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

  bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  String _validatedImageExtension(Uint8List bytes, String mimeType) {
    final mime = mimeType.trim().toLowerCase();
    final valid = switch (mime) {
      'image/jpeg' => bytes.length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF,
      'image/png' => bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 &&
          bytes[2] == 0x4E && bytes[3] == 0x47 && bytes[4] == 0x0D &&
          bytes[5] == 0x0A && bytes[6] == 0x1A && bytes[7] == 0x0A,
      'image/webp' => bytes.length >= 12 && bytes[0] == 0x52 && bytes[1] == 0x49 &&
          bytes[2] == 0x46 && bytes[3] == 0x46 && bytes[8] == 0x57 &&
          bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50,
      _ => false,
    };
    if (!valid) throw const FormatException('محتوای فایل با قالب تصویر اعلام‌شده مطابقت ندارد.');
    return switch (mime) {
      'image/jpeg' => 'jpg',
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => throw const FormatException('قالب تصویر پشتیبانی نمی‌شود.'),
    };
  }

  void _validateMp4(Uint8List bytes) {
    if (bytes.length < 12 || bytes[4] != 0x66 || bytes[5] != 0x74 ||
        bytes[6] != 0x79 || bytes[7] != 0x70) {
      throw const FormatException('فایل ویدئویی باید MP4 معتبر باشد.');
    }
  }

  Future<String> uploadAvatar({
    required Uint8List bytes, required String mimeType, required String expectedOwnerId,
  }) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری پیش از بارگذاری تصویر نمایه تغییر کرده است.');
    final copy = Uint8List.fromList(bytes);
    if (copy.isEmpty || copy.length > 5 * 1024 * 1024) {
      throw const FormatException('حجم تصویر نمایه باید حداکثر ۵ مگابایت باشد.');
    }
    final mime = mimeType.trim().toLowerCase();
    final ext = _validatedImageExtension(copy, mime);
    final path = '$ownerId/avatar_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('avatars').uploadBinary(
      path, copy, fileOptions: FileOptions(contentType: mime, upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> createAvatarImageUrl(String path, {int expiresInSeconds = 300}) async {
    final ownerId = _userId;
    final value = path.trim();
    if (!RegExp(r'^[0-9a-fA-F-]{36}/avatar_[0-9]+[.](jpg|png|webp)$').hasMatch(value) ||
        value.split('/').first != ownerId) {
      throw const FormatException('مسیر تصویر نمایه معتبر نیست.');
    }
    final url = await _client.storage.from('avatars').createSignedUrl(
      value, expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }

  Future<String> uploadPostImage({
    required Uint8List bytes, required String mimeType, required String expectedOwnerId,
  }) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری تغییر کرده است.');
    final copy = Uint8List.fromList(bytes);
    if (copy.isEmpty || copy.length > 15 * 1024 * 1024) {
      throw const FormatException('حجم تصویر نوشته حداکثر ۱۵ مگابایت است.');
    }
    final mime = mimeType.trim().toLowerCase();
    final ext = _validatedImageExtension(copy, mime);
    final path = '$ownerId/post_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('post-media').uploadBinary(
      path, copy, fileOptions: FileOptions(contentType: mime, upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> uploadStoryImage({
    required Uint8List bytes, required String mimeType, required String expectedOwnerId,
  }) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری تغییر کرده است.');
    final copy = Uint8List.fromList(bytes);
    if (copy.isEmpty || copy.length > 15 * 1024 * 1024) {
      throw const FormatException('حجم تصویر استوری حداکثر ۱۵ مگابایت است.');
    }
    final mime = mimeType.trim().toLowerCase();
    final ext = _validatedImageExtension(copy, mime);
    final path = '$ownerId/story_${DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('story-media').uploadBinary(
      path, copy, fileOptions: FileOptions(contentType: mime, upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> uploadPostVideo({required Uint8List bytes, required String expectedOwnerId}) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری تغییر کرده است.');
    final copy = Uint8List.fromList(bytes);
    if (copy.isEmpty || copy.length > 15 * 1024 * 1024) {
      throw const FormatException('حجم ویدئوی نوشته حداکثر ۱۵ مگابایت است.');
    }
    _validateMp4(copy);
    final path = '$ownerId/post_video_${DateTime.now().microsecondsSinceEpoch}.mp4';
    await _client.storage.from('post-media').uploadBinary(
      path, copy, fileOptions: const FileOptions(contentType: 'video/mp4', upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> uploadStoryVideo({required Uint8List bytes, required String expectedOwnerId}) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری تغییر کرده است.');
    final copy = Uint8List.fromList(bytes);
    if (copy.isEmpty || copy.length > 15 * 1024 * 1024) {
      throw const FormatException('حجم ویدئوی استوری حداکثر ۱۵ مگابایت است.');
    }
    _validateMp4(copy);
    final path = '$ownerId/story_video_${DateTime.now().microsecondsSinceEpoch}.mp4';
    await _client.storage.from('story-media').uploadBinary(
      path, copy, fileOptions: const FileOptions(contentType: 'video/mp4', upsert: false),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> createPostImageUrl(String path, {int expiresInSeconds = 300}) async {
    final ownerId = _userId;
    final value = path.trim();
    if (!RegExp(r'^[0-9a-fA-F-]{36}/post_(video_)?[0-9]+[.](jpg|png|webp|mp4)$').hasMatch(value)) {
      throw const FormatException('مسیر رسانه نوشته معتبر نیست.');
    }
    final url = await _client.storage.from('post-media').createSignedUrl(
      value, expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }

  Future<String> createStoryImageUrl(String path, {int expiresInSeconds = 300}) async {
    final ownerId = _userId;
    final value = path.trim();
    if (!RegExp(r'^[0-9a-fA-F-]{36}/story_(video_)?[0-9]+[.](jpg|png|webp|mp4)$').hasMatch(value)) {
      throw const FormatException('مسیر رسانه استوری معتبر نیست.');
    }
    final url = await _client.storage.from('story-media').createSignedUrl(
      value, expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }

  Future<String> uploadChatImage({
    required String conversationId,
    required Uint8List bytes,
    required String mimeType,
    required String expectedOwnerId,
    String? clientMessageId,
  }) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری پیش از بارگذاری تصویر گفتگو تغییر کرده است.');
    final copy = Uint8List.fromList(bytes);
    final conversation = conversationId.trim();
    if (!_isUuid(conversation)) throw const FormatException('شناسه گفتگو معتبر نیست.');
    if (copy.isEmpty || copy.length > 20 * 1024 * 1024) {
      throw const FormatException('حجم پیوست باید حداکثر ۲۰ مگابایت باشد.');
    }
    final mime = mimeType.trim().toLowerCase();
    final ext = _validatedImageExtension(copy, mime);
    final messageKey = clientMessageId?.trim();
    if (messageKey != null && !RegExp(r'^[0-9]{20,32}$').hasMatch(messageKey)) {
      throw const FormatException('شناسه عملیات تصویر معتبر نیست.');
    }
    final path = '$conversation/$ownerId/${messageKey ?? DateTime.now().microsecondsSinceEpoch}.$ext';
    await _client.storage.from('chat-attachments').uploadBinary(
      path, copy, fileOptions: FileOptions(contentType: mime, upsert: messageKey != null),
    );
    _requireSameAccount(ownerId);
    return path;
  }

  Future<String> createChatImageUrl(
    String path, {required String conversationId, int expiresInSeconds = 300}
  ) async {
    final ownerId = _userId;
    final segments = path.trim().split('/');
    if (segments.length != 3 || !_isUuid(segments[0]) || !_isUuid(segments[1]) ||
        segments[0] != conversationId ||
        !RegExp(r'^[0-9]+[.](jpg|png|webp)$').hasMatch(segments[2])) {
      throw const FormatException('مسیر تصویر گفتگو معتبر نیست.');
    }
    final url = await _client.storage.from('chat-attachments').createSignedUrl(
      path.trim(), expiresInSeconds.clamp(60, 3600).toInt(),
    );
    _requireSameAccount(ownerId);
    return url;
  }

  Future<void> deleteOwnedAvatar(String path, {required String expectedOwnerId}) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری برای حذف تصویر تغییر کرده است.');
    final value = path.trim();
    if (!RegExp(r'^[0-9a-fA-F-]{36}/avatar_[0-9]+[.](jpg|png|webp)$').hasMatch(value) ||
        value.split('/').first != ownerId) {
      throw const FormatException('مسیر تصویر نمایه برای حذف معتبر نیست.');
    }
    await _client.storage.from('avatars').remove([value]);
    _requireSameAccount(ownerId);
  }

  Future<void> deleteOwnedChatImage(
    String path, {required String conversationId, required String expectedOwnerId}
  ) async {
    final ownerId = _userId;
    if (ownerId != expectedOwnerId) throw StateError('حساب کاربری برای پاک‌سازی تصویر تغییر کرده است.');
    final segments = path.trim().split('/');
    if (segments.length != 3 || segments[0] != conversationId || segments[1] != ownerId ||
        !RegExp(r'^[0-9]+[.](jpg|png|webp)$').hasMatch(segments[2])) {
      throw const FormatException('مسیر تصویر گفتگو برای پاک‌سازی معتبر نیست.');
    }
    await _client.storage.from('chat-attachments').remove([path.trim()]);
    _requireSameAccount(ownerId);
  }
}
