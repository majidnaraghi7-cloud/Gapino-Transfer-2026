import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'gapino_backend.dart';

class AdvertisementService {
  AdvertisementService._();
  static final instance = AdvertisementService._();
  SupabaseClient get _client => GapinoBackend.client;
  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('برای ثبت آگهی ابتدا وارد شوید.');
    return id;
  }

  Future<List<Map<String, dynamic>>> activePackages() async {
    final rows = await _client.from('advertisement_packages')
        .select('id,package_key,title,description,duration_days,duration_hours,price_irr,placement,display_priority')
        .eq('is_active', true).order('display_priority');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> myAdvertisements() async {
    final rows = await _client.from('business_advertisements').select()
        .eq('owner_id', _userId).order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  /// Returns only approved ads whose campaign is currently paid and active.
  Future<List<Map<String, dynamic>>> activeAdvertisements() async {
    if (_client.auth.currentUser == null) return const [];
    final now = DateTime.now().toUtc().toIso8601String();
    final campaignRows = await _client.from('advertisement_campaigns')
        .select('advertisement_id')
        .eq('status', 'active')
        .lte('starts_at', now)
        .gt('ends_at', now);
    final ids = campaignRows
        .map((row) => row['advertisement_id']?.toString())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (ids.isEmpty) return const [];

    final rows = await _client.from('business_advertisements')
        .select('id,title,description,category,image_url,destination_url,contact_details,starts_at,ends_at')
        .inFilter('id', ids)
        .eq('status', 'approved')
        .order('created_at', ascending: false);

    final current = DateTime.now().toUtc();
    return List<Map<String, dynamic>>.from(rows).where((ad) {
      final starts = DateTime.tryParse(ad['starts_at']?.toString() ?? '');
      final ends = DateTime.tryParse(ad['ends_at']?.toString() ?? '');
      return (starts == null || !starts.isAfter(current)) &&
          (ends == null || ends.isAfter(current));
    }).toList();
  }

  Future<List<Map<String, dynamic>>> myCampaigns() async {
    final rows = await _client.from('advertisement_campaigns')
        .select('id,advertisement_id,status,payment_order_id,price_snapshot_irr,duration_hours_snapshot,starts_at,ends_at')
        .eq('owner_id', _userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  /// Starts or resumes the server-authoritative Zibal checkout for an approved ad.
  /// The same idempotency key is kept across retries and app restarts.
  Future<Map<String, dynamic>> createCampaignCheckout(String campaignId) async {
    final userId = _userId;
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(campaignId)) {
      throw const FormatException('شناسه کمپین تبلیغاتی معتبر نیست.');
    }

    final preferences = await SharedPreferences.getInstance();
    final storageKey = 'gapino.ad_checkout.v1.$userId.$campaignId';
    var idempotencyKey = preferences.getString(storageKey);
    if (idempotencyKey == null ||
        !RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
          caseSensitive: false,
        ).hasMatch(idempotencyKey)) {
      final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
      bytes[6] = (bytes[6] & 0x0f) | 0x40;
      bytes[8] = (bytes[8] & 0x3f) | 0x80;
      final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      idempotencyKey = hex.substring(0, 8) + '-' +
          hex.substring(8, 12) + '-' + hex.substring(12, 16) + '-' +
          hex.substring(16, 20) + '-' + hex.substring(20);
      final saved = await preferences.setString(storageKey, idempotencyKey);
      if (!saved) throw StateError('ذخیره شناسه امن پرداخت تبلیغ ممکن نشد.');
    }

    final response = await _client.functions.invoke('zibal-checkout', body: {
      'orderType': 'advertisement_campaign',
      'advertisementCampaignId': campaignId,
      'idempotencyKey': idempotencyKey,
    });
    if (response.data is! Map) {
      throw const FormatException('پاسخ درگاه پرداخت تبلیغ معتبر نیست.');
    }
    final result = Map<String, dynamic>.from(response.data as Map);
    final redirect = Uri.tryParse(result['redirect_url']?.toString() ?? '');
    if (result['order_id'] is! String ||
        redirect == null ||
        redirect.scheme != 'https' ||
        redirect.host != 'gateway.zibal.ir') {
      throw const FormatException('نشانی امن پرداخت تبلیغ از سرور دریافت نشد.');
    }
    return result;
  }

  /// Uploads a private ad creative. The dedicated bucket and policies are introduced by PR #31.
  Future<String> uploadAdvertisementImage({
    required List<int> bytes,
    required String extension,
    required String contentType,
  }) async {
    final userId = _userId;
    final rawExtension = extension.toLowerCase().replaceFirst('.', '');
    final ext = rawExtension == 'jpeg' ? 'jpg' : rawExtension;
    const allowed = {
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
    };
    if (!allowed.containsKey(ext) || allowed[ext] != contentType.toLowerCase()) {
      throw const FormatException('فرمت تصویر آگهی پشتیبانی نمی‌شود.');
    }
    if (bytes.isEmpty || bytes.length > 10 * 1024 * 1024) {
      throw const FormatException('حجم تصویر آگهی باید حداکثر ۱۰ مگابایت باشد.');
    }
    final path = userId + '/ad_' +
        DateTime.now().microsecondsSinceEpoch.toString() + '.' + ext;
    await _client.storage.from('advertisement-media').uploadBinary(
      path,
      Uint8List.fromList(bytes),
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return path;
  }

  Future<void> deleteUploadedAdvertisementImage(String path) async {
    final userId = _userId;
    final ownedPrefix = userId + '/ad_';
    final validExtension = path.endsWith('.jpg') ||
        path.endsWith('.png') || path.endsWith('.webp');
    final filename = path.startsWith(ownedPrefix)
        ? path.substring(ownedPrefix.length)
        : '';
    final digits = filename.split('.').first;
    final validName = digits.isNotEmpty &&
        digits.codeUnits.every((unit) => unit >= 48 && unit <= 57);
    if (!path.startsWith(ownedPrefix) || path.contains('..') ||
        !validExtension || !validName) {
      throw const FormatException('مسیر تصویر آگهی معتبر نیست.');
    }
    await _client.storage.from('advertisement-media').remove([path]);
  }

  Future<String> submitAdvertisement({
    required String title,
    required String description,
    required String category,
    String? imageUrl,
    String? destinationUrl,
    String? contactDetails,
  }) async {
    final imageReference = imageUrl?.trim() ?? '';
    final ownedImagePattern = RegExp(
      '^' + RegExp.escape(_userId) + r'/ad_[0-9]+\\.(jpg|png|webp)
      'owner_id': _userId,
      'title': title.trim(),
      'description': description.trim(),
      'category': category.trim(),
      'image_url': imageReference,
      'destination_url': destinationUrl,
      'contact_details': contactDetails,
      'status': 'draft',
    }).select('id').single();
    return row['id'].toString();
  }

  Future<void> submitForReview(String advertisementId) async {
    final updated = await _client.from('business_advertisements').update({
      'status': 'pending_review',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', advertisementId).eq('owner_id', _userId).eq('status', 'draft')
      .select('id,status').maybeSingle();
    if (updated == null || updated['status'] != 'pending_review') {
      throw const PostgrestException(message: 'آگهی به صف بررسی مدیر منتقل نشد.');
    }
  }

  Future<String> createCampaign({
    required String advertisementId,
    required Map<String, dynamic> package,
  }) async {
    final packageId = package['id']?.toString();
    if (packageId == null || packageId.isEmpty || package['is_active'] == false) {
      throw const FormatException('بسته تبلیغاتی معتبر یا فعال نیست.');
    }
    final row = await _client.from('advertisement_campaigns').insert({
      'advertisement_id': advertisementId,
      'package_id': packageId,
      'owner_id': _userId,
      'status': 'draft',
      'price_snapshot_irr': (package['price_irr'] as num).toInt(),
      'duration_days_snapshot': (package['duration_days'] as num).toInt(),
      'duration_hours_snapshot': (package['duration_hours'] as num).toInt(),
      'placement_snapshot': package['placement'],
    }).select('id').single();
    return row['id'].toString();
  }

  /// Resolves a private ad object key to a short-lived signed URL for display.
  /// Existing HTTPS image URLs remain supported for older advertisements.
  Future<String> resolveAdvertisementImageUrl(String imageReference) async {
    final value = imageReference.trim();
    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme) {
      if (uri.scheme != 'https') {
        throw const FormatException('نشانی تصویر آگهی امن نیست.');
      }
      return value;
    }

    // Storage RLS is authoritative: owners and moderators can sign only
    // objects they are allowed to read. Validate the object-key shape locally.
    if (!RegExp(
      r'^[0-9a-fA-F-]{36}/ad_[0-9]+\.(jpg|png|webp)$',
    ).hasMatch(value)) {
      throw const FormatException('مسیر تصویر آگهی معتبر نیست.');
    }
    return _client.storage.from('advertisement-media').createSignedUrl(value, 600);
  }

}
,
      caseSensitive: false,
    );
    if (title.trim().length < 3 ||
        category.trim().isEmpty ||
        !ownedImagePattern.hasMatch(imageReference)) {
      throw const FormatException(
        'عنوان، دسته‌بندی و تصویر معتبرِ بارگذاری‌شده برای آگهی الزامی است.',
      );
    }
    final row = await _client.from('business_advertisements').insert({
      'owner_id': _userId,
      'title': title.trim(),
      'description': description.trim(),
      'category': category.trim(),
      'image_url': imageUrl,
      'destination_url': destinationUrl,
      'contact_details': contactDetails,
      'status': 'draft',
    }).select('id').single();
    return row['id'].toString();
  }

  Future<void> submitForReview(String advertisementId) async {
    final updated = await _client.from('business_advertisements').update({
      'status': 'pending_review',
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', advertisementId).eq('owner_id', _userId).eq('status', 'draft')
      .select('id,status').maybeSingle();
    if (updated == null || updated['status'] != 'pending_review') {
      throw const PostgrestException(message: 'آگهی به صف بررسی مدیر منتقل نشد.');
    }
  }

  Future<String> createCampaign({
    required String advertisementId,
    required Map<String, dynamic> package,
  }) async {
    final packageId = package['id']?.toString();
    if (packageId == null || packageId.isEmpty || package['is_active'] == false) {
      throw const FormatException('بسته تبلیغاتی معتبر یا فعال نیست.');
    }
    final row = await _client.from('advertisement_campaigns').insert({
      'advertisement_id': advertisementId,
      'package_id': packageId,
      'owner_id': _userId,
      'status': 'draft',
      'price_snapshot_irr': (package['price_irr'] as num).toInt(),
      'duration_days_snapshot': (package['duration_days'] as num).toInt(),
      'duration_hours_snapshot': (package['duration_hours'] as num).toInt(),
      'placement_snapshot': package['placement'],
    }).select('id').single();
    return row['id'].toString();
  }

  /// Resolves a private ad object key to a short-lived signed URL for display.
  /// Existing HTTPS image URLs remain supported for older advertisements.
  Future<String> resolveAdvertisementImageUrl(String imageReference) async {
    final value = imageReference.trim();
    final uri = Uri.tryParse(value);
    if (uri != null && uri.hasScheme) {
      if (uri.scheme != 'https') {
        throw const FormatException('نشانی تصویر آگهی امن نیست.');
      }
      return value;
    }

    // Storage RLS is authoritative: owners and moderators can sign only
    // objects they are allowed to read. Validate the object-key shape locally.
    if (!RegExp(
      r'^[0-9a-fA-F-]{36}/ad_[0-9]+\.(jpg|png|webp)$',
    ).hasMatch(value)) {
      throw const FormatException('مسیر تصویر آگهی معتبر نیست.');
    }
    return _client.storage.from('advertisement-media').createSignedUrl(value, 600);
  }

}
