import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';
import 'supabase_media_service.dart';

/// Profile, notification and user-report access under the project's RLS rules.
class SupabaseAccountService {
  SupabaseAccountService._();
  static final SupabaseAccountService instance = SupabaseAccountService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('ابتدا وارد حساب شوید.');
    return id;
  }

  void _requireSameAccount(String expectedUserId) {
    if (_client.auth.currentUser?.id != expectedUserId) {
      throw StateError('حساب کاربری هنگام انجام عملیات تغییر کرده است.');
    }
  }

  Future<void> ensureProfile({required String expectedUserId}) async {
    final ownerId = _userId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام آماده‌سازی پروفایل تغییر کرده است.');
    }
    await _client.from('profiles').upsert(
      {'id': ownerId},
      onConflict: 'id',
      ignoreDuplicates: true,
    );
    _requireSameAccount(ownerId);
  }

  Future<Map<String, dynamic>> myProfile() async {
    final ownerId = _userId;
    final row = await _client
        .from('profiles')
        .select('id, username, display_name, bio, avatar_path, visibility, discoverable_by_username')
        .eq('id', ownerId)
        .single();
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(row);
  }

  Future<void> updateMyProfile({
    required String displayName,
    required String bio,
    String? username,
    bool? discoverableByUsername,
    String? visibility,
  }) async {
    final ownerId = _userId;
    final name = displayName.trim();
    final about = bio.trim();
    final handle = username?.trim().replaceFirst(RegExp(r'^@'), '').toLowerCase();

    if (visibility != null && !{'public', 'private'}.contains(visibility)) {
      throw const FormatException('سطح نمایش پروفایل معتبر نیست.');
    }
    if (name.isEmpty || name.length > 80 || about.length > 500) {
      throw const FormatException('نام نمایشی یا توضیحات پروفایل معتبر نیست.');
    }
    if (handle != null && handle.isNotEmpty &&
        !RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(handle)) {
      throw const FormatException('نام کاربری باید ۳ تا ۲۴ حرف انگلیسی، عدد یا زیرخط باشد.');
    }
    if (discoverableByUsername == true &&
        (handle == null || handle.isEmpty)) {
      throw const FormatException('برای قابل جستجو شدن، ابتدا نام کاربری تعیین کنید.');
    }
    if (discoverableByUsername == true && visibility == 'private') {
      throw const FormatException('برای جستجوی عمومی، نمایش پروفایل باید عمومی باشد.');
    }

    final patch = <String, dynamic>{
      'display_name': name,
      'bio': about,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (handle != null && handle.isNotEmpty) patch['username'] = handle;
    if (discoverableByUsername != null) {
      patch['discoverable_by_username'] = discoverableByUsername;
    }
    if (visibility != null) patch['visibility'] = visibility;

    await _client
        .from('profiles')
        .update(patch)
        .eq('id', ownerId)
        .select('id')
        .single();
    _requireSameAccount(ownerId);
  }

  Future<String> updateAvatar({
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final ownerId = _userId;
    final previous = await _client
        .from('profiles')
        .select('avatar_path')
        .eq('id', ownerId)
        .single();
    _requireSameAccount(ownerId);
    final oldPath = previous['avatar_path']?.toString();

    final newPath = await SupabaseMediaService.instance.uploadAvatar(
      bytes: bytes,
      mimeType: mimeType,
      expectedOwnerId: ownerId,
    );
    _requireSameAccount(ownerId);
    try {
      await _client
          .from('profiles')
          .update({
            'avatar_path': newPath,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', ownerId)
          .select('id')
          .single();
      _requireSameAccount(ownerId);
    } catch (error, stackTrace) {
      // The profile update may have committed even if its response was lost.
      // Never delete the uploaded object based only on an ambiguous client
      // exception: it may already be referenced by profiles.avatar_path.
      // Keep it for reference-aware server reconciliation and cleanup.
      Error.throwWithStackTrace(error, stackTrace);
    }

    if (oldPath != null && oldPath.isNotEmpty && oldPath != newPath &&
        _client.auth.currentUser?.id == ownerId) {
      try {
        await SupabaseMediaService.instance.deleteOwnedAvatar(
          oldPath, expectedOwnerId: ownerId,
        );
      } catch (_) {
        // Profile update already succeeded. Do not report it as failed;
        // the orphan is covered by the server-side cleanup release gate.
      }
    }
    _requireSameAccount(ownerId);
    return newPath;
  }

  bool _isUuid(String value) => RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
  ).hasMatch(value);

  Future<void> blockUser(String targetUserId) async {
    final ownerId = _userId;
    final targetId = targetUserId.trim();
    if (!_isUuid(targetId) || targetId == ownerId) {
      throw const FormatException('شناسه کاربر برای مسدودسازی معتبر نیست.');
    }
    await _client.from('blocks').insert({
      'blocker_id': ownerId,
      'blocked_id': targetId,
    });
    _requireSameAccount(ownerId);
  }

  Future<void> unblockUser(String targetUserId) async {
    final ownerId = _userId;
    final targetId = targetUserId.trim();
    if (!_isUuid(targetId) || targetId == ownerId) {
      throw const FormatException('شناسه کاربر برای رفع مسدودی معتبر نیست.');
    }
    await _client
        .from('blocks')
        .delete()
        .eq('blocker_id', ownerId)
        .eq('blocked_id', targetId);
    _requireSameAccount(ownerId);
  }

  Future<List<String>> blockedUserIds() async {
    final ownerId = _userId;
    final rows = await _client
        .from('blocks')
        .select('blocked_id')
        .eq('blocker_id', ownerId);
    _requireSameAccount(ownerId);
    return rows.map((row) => row['blocked_id'].toString()).toList();
  }

  Future<void> submitReport({
    required String targetType,
    String? targetId,
    String? targetUserId,
    required String reason,
    String details = '',
  }) async {
    final ownerId = _userId;
    const allowed = {'user', 'post', 'story', 'message', 'group', 'channel'};
    final type = targetType.trim();
    final why = reason.trim();
    final detailText = details.trim();
    final userTarget = targetUserId?.trim();
    final objectTarget = targetId?.trim();
    if (!allowed.contains(type) ||
        why.length < 3 || why.length > 80 ||
        detailText.length > 1000 ||
        (type == 'user'
            ? userTarget == null || !_isUuid(userTarget)
            : objectTarget == null || !_isUuid(objectTarget))) {
      throw const FormatException('اطلاعات گزارش تخلف معتبر نیست.');
    }
    await _client.from('reports').insert({
      'reporter_id': ownerId,
      'target_type': type,
      'target_id': type == 'user' ? null : objectTarget,
      'target_user_id': type == 'user' ? userTarget : null,
      'reason': why,
      'details': detailText,
    });
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listModerationRefundRequests({
    int limit = 50,
  }) async {
    final ownerId = _userId;
    final result = await _client.rpc(
      'list_order_refund_requests',
      params: {'p_limit': limit.clamp(1, 100).toInt()},
    );
    _requireSameAccount(ownerId);
    if (result is! List) {
      throw StateError('فهرست درخواست‌های بازپرداخت مدیران معتبر نیست.');
    }
    return result
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<Map<String, dynamic>> reviewRefundRequest({
    required String requestId,
    required String status,
  }) async {
    final ownerId = _userId;
    if (!_isUuid(requestId) || !{'approved', 'rejected'}.contains(status)) {
      throw const FormatException('درخواست رسیدگی به بازپرداخت معتبر نیست.');
    }
    final result = await _client.rpc(
      'review_order_refund',
      params: {'p_request_id': requestId, 'p_status': status},
    );
    _requireSameAccount(ownerId);
    if (result is! Map) {
      throw StateError('پاسخ سرور برای رسیدگی به بازپرداخت معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> listModerationReports({
    int limit = 50,
  }) async {
    final ownerId = _userId;
    final result = await _client.rpc(
      'list_gapino_reports',
      params: {'p_limit': limit.clamp(1, 100).toInt()},
    );
    _requireSameAccount(ownerId);
    if (result is! List) {
      throw StateError('پاسخ سرور برای فهرست گزارش‌ها معتبر نیست.');
    }
    return result
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<Map<String, dynamic>> reviewReport({
    required String reportId,
    required String status,
  }) async {
    final ownerId = _userId;
    if (!_isUuid(reportId) ||
        !{'reviewing', 'resolved', 'rejected'}.contains(status)) {
      throw const FormatException('درخواست رسیدگی به گزارش معتبر نیست.');
    }
    final result = await _client.rpc(
      'review_gapino_report',
      params: {'p_report_id': reportId, 'p_status': status},
    );
    _requireSameAccount(ownerId);
    if (result is! Map) {
      throw StateError('پاسخ سرور برای ثبت نتیجه رسیدگی معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> createSupportRequest({
    required String category,
    required String subject,
    required String body,
  }) async {
    final ownerId = _userId;
    final result = await _client.rpc(
      'create_support_request',
      params: {
        'p_category': category,
        'p_subject': subject.trim(),
        'p_body': body.trim(),
      },
    );
    _requireSameAccount(ownerId);
    if (result is! Map) {
      throw StateError('پاسخ سرور برای ثبت درخواست پشتیبانی معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> listMySupportRequests() async {
    final ownerId = _userId;
    final result = await _client.rpc('list_my_support_requests');
    _requireSameAccount(ownerId);
    if (result is! List) {
      throw StateError('فهرست درخواست‌های پشتیبانی معتبر نیست.');
    }
    return result.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> getSupportThread(String requestId) async {
    final ownerId = _userId;
    if (!_isUuid(requestId)) {
      throw const FormatException('شناسه درخواست پشتیبانی معتبر نیست.');
    }
    final result = await _client.rpc(
      'get_support_thread',
      params: {'p_request_id': requestId},
    );
    _requireSameAccount(ownerId);
    if (result is! List) {
      throw StateError('گفتگوی پشتیبانی معتبر نیست.');
    }
    return result.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> replySupportRequest({
    required String requestId,
    required String body,
  }) async {
    final ownerId = _userId;
    if (!_isUuid(requestId) || body.trim().isEmpty || body.trim().length > 3000) {
      throw const FormatException('متن پاسخ پشتیبانی معتبر نیست.');
    }
    await _client.rpc(
      'reply_support_request',
      params: {
        'p_request_id': requestId,
        'p_body': body.trim(),
        'p_is_internal': false,
      },
    );
    _requireSameAccount(ownerId);
  }

  Future<List<Map<String, dynamic>>> listSupportRequests({
    int limit = 50,
  }) async {
    final ownerId = _userId;
    final result = await _client.rpc(
      'list_support_requests',
      params: {'p_limit': limit.clamp(1, 100).toInt()},
    );
    _requireSameAccount(ownerId);
    if (result is! List) {
      throw StateError('فهرست مدیران پشتیبانی معتبر نیست.');
    }
    return result.whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> updateSupportRequestStatus({
    required String requestId,
    required String status,
  }) async {
    final ownerId = _userId;
    if (!_isUuid(requestId) ||
        !{'in_progress', 'resolved', 'closed'}.contains(status)) {
      throw const FormatException('وضعیت درخواست پشتیبانی معتبر نیست.');
    }
    await _client.rpc(
      'update_support_request_status',
      params: {'p_request_id': requestId, 'p_status': status},
    );
    _requireSameAccount(ownerId);
  }

  Future<Map<String, dynamic>> requestAccountDeletion() async {
    final ownerId = _userId;
    final result = await _client.rpc('request_account_deletion');
    _requireSameAccount(ownerId);
    if (result is! Map) {
      throw StateError('پاسخ سرور برای درخواست حذف حساب معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>?> myAccountDeletionRequest() async {
    final ownerId = _userId;
    final result = await _client.rpc('get_my_account_deletion_request');
    _requireSameAccount(ownerId);
    if (result == null) return null;
    if (result is! Map) {
      throw StateError('وضعیت درخواست حذف حساب معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<Map<String, dynamic>> cancelAccountDeletion(String requestId) async {
    final ownerId = _userId;
    if (!_isUuid(requestId)) {
      throw const FormatException('شناسه درخواست حذف حساب معتبر نیست.');
    }
    final result = await _client.rpc(
      'cancel_account_deletion',
      params: {'p_request_id': requestId},
    );
    _requireSameAccount(ownerId);
    if (result is! Map) {
      throw StateError('پاسخ سرور برای لغو درخواست معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  /// Live notification feed scoped to the currently authenticated account.
  /// RLS remains the security boundary; this guard rejects stale account streams.
  Stream<List<Map<String, dynamic>>> watchNotifications({int limit = 50}) {
    final ownerId = _userId;
    return _client
        .from('notifications')
        .stream(primaryKey: ['id'])
        .eq('user_id', ownerId)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt())
        .map((rows) {
          _requireSameAccount(ownerId);
          return rows.map((row) => Map<String, dynamic>.from(row)).toList();
        });
  }
  Future<List<Map<String, dynamic>>> notifications({int limit = 50}) async {
    final ownerId = _userId;
    final rows = await _client
        .from('notifications')
        .select('id, actor_id, kind, title, body, target_type, target_id, read_at, created_at')
        .eq('user_id', ownerId)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> markNotificationRead(String notificationId) async {
    final ownerId = _userId;
    await _client
        .from('notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', notificationId)
        .eq('user_id', ownerId)
        .select('id')
        .single();
    _requireSameAccount(ownerId);
  }
}
