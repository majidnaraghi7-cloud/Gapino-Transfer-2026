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
