import 'dart:math';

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
    if (!RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}required String title, required String description, required String category, String? imageUrl, String? destinationUrl, String? contactDetails}) async {
    if (title.trim().length < 3 || category.trim().isEmpty) throw const FormatException('عنوان و دسته‌بندی آگهی را کامل کنید.');
    final row = await _client.from('business_advertisements').insert({
      'owner_id': _userId, 'title': title.trim(), 'description': description.trim(),
      'category': category.trim(), 'image_url': imageUrl, 'destination_url': destinationUrl,
      'contact_details': contactDetails, 'status': 'draft',
    }).select('id').single();
    final id = row['id'].toString();
    return id;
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

  Future<String> createCampaign({required String advertisementId, required Map<String, dynamic> package}) async {
    final packageId = package['id']?.toString();
    if (packageId == null || packageId.isEmpty || package['is_active'] == false) throw const FormatException('بسته تبلیغاتی معتبر یا فعال نیست.');
    final row = await _client.from('advertisement_campaigns').insert({
      'advertisement_id': advertisementId, 'package_id': packageId, 'owner_id': _userId,
      'status': 'draft', 'price_snapshot_irr': (package['price_irr'] as num).toInt(),
      'duration_days_snapshot': (package['duration_days'] as num).toInt(),
      'duration_hours_snapshot': (package['duration_hours'] as num).toInt(),
      'placement_snapshot': package['placement'],
    }).select('id').single();
    return row['id'].toString();
  }
}
, caseSensitive: false)
        .hasMatch(campaignId)) {
      throw const FormatException('شناسه کمپین تبلیغاتی معتبر نیست.');
    }
    final preferences = await SharedPreferences.getInstance();
    final storageKey = 'gapino.ad_checkout.v1.$userId.$campaignId';
    var idempotencyKey = preferences.getString(storageKey);
    if (idempotencyKey == null ||
        !RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}required String title, required String description, required String category, String? imageUrl, String? destinationUrl, String? contactDetails}) async {
    if (title.trim().length < 3 || category.trim().isEmpty) throw const FormatException('عنوان و دسته‌بندی آگهی را کامل کنید.');
    final row = await _client.from('business_advertisements').insert({
      'owner_id': _userId, 'title': title.trim(), 'description': description.trim(),
      'category': category.trim(), 'image_url': imageUrl, 'destination_url': destinationUrl,
      'contact_details': contactDetails, 'status': 'draft',
    }).select('id').single();
    final id = row['id'].toString();
    return id;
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

  Future<String> createCampaign({required String advertisementId, required Map<String, dynamic> package}) async {
    final packageId = package['id']?.toString();
    if (packageId == null || packageId.isEmpty || package['is_active'] == false) throw const FormatException('بسته تبلیغاتی معتبر یا فعال نیست.');
    final row = await _client.from('advertisement_campaigns').insert({
      'advertisement_id': advertisementId, 'package_id': packageId, 'owner_id': _userId,
      'status': 'draft', 'price_snapshot_irr': (package['price_irr'] as num).toInt(),
      'duration_days_snapshot': (package['duration_days'] as num).toInt(),
      'duration_hours_snapshot': (package['duration_hours'] as num).toInt(),
      'placement_snapshot': package['placement'],
    }).select('id').single();
    return row['id'].toString();
  }
}
, caseSensitive: false)
            .hasMatch(idempotencyKey)) {
      final bytes = List<int>.generate(16, (_) => Random.secure().nextInt(256));
      bytes[6] = (bytes[6] & 0x0f) | 0x40;
      bytes[8] = (bytes[8] & 0x3f) | 0x80;
      final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
      idempotencyKey = '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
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

  Future<String> submitAdvertisement({required String title, required String description, required String category, String? imageUrl, String? destinationUrl, String? contactDetails}) async {
    if (title.trim().length < 3 || category.trim().isEmpty) throw const FormatException('عنوان و دسته‌بندی آگهی را کامل کنید.');
    final row = await _client.from('business_advertisements').insert({
      'owner_id': _userId, 'title': title.trim(), 'description': description.trim(),
      'category': category.trim(), 'image_url': imageUrl, 'destination_url': destinationUrl,
      'contact_details': contactDetails, 'status': 'draft',
    }).select('id').single();
    final id = row['id'].toString();
    return id;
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

  Future<String> createCampaign({required String advertisementId, required Map<String, dynamic> package}) async {
    final packageId = package['id']?.toString();
    if (packageId == null || packageId.isEmpty || package['is_active'] == false) throw const FormatException('بسته تبلیغاتی معتبر یا فعال نیست.');
    final row = await _client.from('advertisement_campaigns').insert({
      'advertisement_id': advertisementId, 'package_id': packageId, 'owner_id': _userId,
      'status': 'draft', 'price_snapshot_irr': (package['price_irr'] as num).toInt(),
      'duration_days_snapshot': (package['duration_days'] as num).toInt(),
      'duration_hours_snapshot': (package['duration_hours'] as num).toInt(),
      'placement_snapshot': package['placement'],
    }).select('id').single();
    return row['id'].toString();
  }
}
