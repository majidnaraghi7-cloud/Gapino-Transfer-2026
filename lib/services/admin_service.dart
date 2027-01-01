import 'package:supabase_flutter/supabase_flutter.dart';
import 'gapino_backend.dart';

/// Admin actions are delegated to server-side authorization checks.
class AdminService {
  AdminService._();
  static final instance = AdminService._();
  SupabaseClient get _client => GapinoBackend.client;

  Future<Map<String, dynamic>> dashboard() async {
    final data = await _client.rpc('admin_store_dashboard');
    if (data is! Map) throw const FormatException('پاسخ پنل مدیریت معتبر نیست.');
    return Map<String, dynamic>.from(data);
  }


  Future<List<Map<String, dynamic>>> pendingAdvertisements() async {
    final rows = await _client.from('business_advertisements')
        .select('id,title,description,category,image_url,contact_details,created_at,status,moderation_note')
        .eq('status', 'pending_review').order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> reviewAdvertisement({required String advertisementId, required String decision, String? note}) async {
    if (!const {'approve', 'reject'}.contains(decision)) throw const FormatException('تصمیم بررسی آگهی معتبر نیست.');
    await _client.rpc('review_business_advertisement', params: {
      'p_advertisement_id': advertisementId, 'p_decision': decision, 'p_moderation_note': note,
    });
  }

  Future<void> upsertAdvertisementPackage({String? packageId, required String packageKey, required String title, required String description, required int durationHours, required int priceIrr, required String placement, required bool active, int priority = 100}) async {
    if (durationHours <= 0 || priceIrr < 0) throw const FormatException('مدت یا قیمت بسته معتبر نیست.');
    await _client.rpc('manage_advertisement_package', params: {
      'p_package_id': packageId, 'p_package_key': packageKey, 'p_title': title,
      'p_description': description, 'p_duration_hours': durationHours, 'p_price_irr': priceIrr,
      'p_placement': placement, 'p_is_active': active, 'p_display_priority': priority,
    });
  }

  Future<bool> isOwner() async {
    final result = await _client.rpc('is_gapino_owner');
    return result == true;
  }

  Future<List<Map<String, dynamic>>> advertisementPackages() async {
    final rows = await _client.from('advertisement_packages')
        .select('id,package_key,title,duration_hours,price_irr,is_active')
        .order('display_priority');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> scheduledPriceChanges() async {
    final result = await _client.rpc('admin_list_scheduled_product_price_changes');
    if (result is! List) {
      throw const FormatException('فهرست تغییرات زمان‌بندی‌شده قیمت معتبر نیست.');
    }
    return List<Map<String, dynamic>>.from(result);
  }

  Future<void> scheduleAdvertisementPriceChange({
    required String packageKey,
    required int priceIrr,
    required DateTime effectiveAt,
    String? reason,
  }) async {
    if (packageKey.trim().isEmpty || priceIrr <= 0 ||
        !effectiveAt.isAfter(DateTime.now())) {
      throw const FormatException('بسته، قیمت یا زمان اجرای تغییر معتبر نیست.');
    }
    await _client.rpc('admin_schedule_product_price_change', params: {
      'p_product_type': 'advertisement_package',
      'p_product_key': packageKey.trim(),
      'p_new_price_irr': priceIrr,
      'p_effective_at': effectiveAt.toUtc().toIso8601String(),
      'p_change_reason': reason,
    });
  }

  Future<void> cancelScheduledPriceChange(String scheduleId) async {
    await _client.rpc('admin_cancel_scheduled_product_price_change', params: {
      'p_schedule_id': scheduleId,
    });
  }

}
