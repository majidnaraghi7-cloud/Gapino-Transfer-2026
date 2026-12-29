import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_bootstrap.dart';

class SupabaseAdvertisementService {
  SupabaseAdvertisementService._();
  static final SupabaseAdvertisementService instance = SupabaseAdvertisementService._();

  SupabaseClient get _client => SupabaseBootstrap.client;
  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('برای ادامه ابتدا وارد حساب شوید.');
    return id;
  }

  Future<bool> isOwner() async {
    final value = await _client.rpc('is_gapino_owner');
    return value == true;
  }

  Future<List<Map<String, dynamic>>> myAdvertisements() async {
    final rows = await _client.from('business_advertisements')
        .select()
        .eq('owner_id', _userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> packages() async {
    final rows = await _client.from('advertisement_packages')
        .select()
        .order('display_priority')
        .order('price_irr');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> myCampaigns() async {
    final rows = await _client.from('advertisement_campaigns')
        .select('*, business_advertisements(title), advertisement_packages(title,price_irr,duration_days,duration_hours,placement)')
        .eq('owner_id', _userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<String> createAdvertisement({
    required String title,
    required String description,
    required String category,
    String? imageUrl,
    String? destinationUrl,
    String? contactDetails,
  }) async {
    final row = await _client.from('business_advertisements').insert({
      'owner_id': _userId,
      'title': title.trim(),
      'description': description.trim(),
      'category': category.trim(),
      'image_url': _nullable(imageUrl),
      'destination_url': _nullable(destinationUrl),
      'contact_details': _nullable(contactDetails),
      'status': 'draft',
    }).select('id').single();
    return row['id'].toString();
  }

  Future<void> submitForReview(String advertisementId) async {
    final row = await _client.from('business_advertisements')
        .update({'status': 'pending_review'})
        .eq('id', advertisementId)
        .eq('owner_id', _userId)
        .eq('status', 'draft')
        .select('id')
        .maybeSingle();
    if (row == null) throw StateError('آگهی قابل ارسال برای بررسی نیست.');
  }

  Future<String> createCampaign({
    required String advertisementId,
    required Map<String, dynamic> package,
  }) async {
    final packageId = package['id']?.toString();
    if (packageId == null || packageId.isEmpty) {
      throw StateError('بسته تبلیغاتی معتبر نیست.');
    }
    final existing = await _client.from('advertisement_campaigns')
        .select('id')
        .eq('advertisement_id', advertisementId)
        .eq('package_id', packageId)
        .eq('owner_id', _userId)
        .inFilter('status', ['draft', 'awaiting_payment'])
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    if (existing != null) return existing['id'].toString();

    final row = await _client.from('advertisement_campaigns').insert({
      'advertisement_id': advertisementId,
      'package_id': packageId,
      'owner_id': _userId,
      'status': 'draft',
      'price_snapshot_irr': (package['price_irr'] as num).toInt(),
      'duration_days_snapshot': ((package['duration_hours'] as num).toInt() / 24).ceil(),
      'duration_hours_snapshot': (package['duration_hours'] as num).toInt(),
      'placement_snapshot': package['placement'].toString(),
    }).select('id').single();
    return row['id'].toString();
  }

  Future<AdvertisementCheckoutSession> startCampaignCheckout({
    required String campaignId,
    required String idempotencyKey,
  }) async {
    final ownerId = _userId;
    final response = await _client.functions.invoke(
      'zarinpal-checkout',
      body: {
        'provider': 'zarinpal',
        'orderType': 'advertisement_campaign',
        'advertisementCampaignId': campaignId,
        'idempotencyKey': idempotencyKey,
      },
    );
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام شروع پرداخت تغییر کرده است.');
    }
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw StateError('ایجاد درخواست پرداخت تبلیغ از سرور ناموفق بود.');
    }
    final data = Map<String, dynamic>.from(response.data as Map);
    final rawUrl = data['redirect_url'];
    final rawOrderId = data['order_id'];
    final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    final validHost = uri != null &&
        (uri.host == 'www.zarinpal.com' || uri.host == 'sandbox.zarinpal.com');
    if (data['provider'] != 'zarinpal' ||
        data['payment_state'] != 'pending' ||
        rawOrderId is! String ||
        uri == null || uri.scheme != 'https' || !validHost) {
      throw StateError('پاسخ درگاه پرداخت معتبر نیست.');
    }
    return AdvertisementCheckoutSession(orderId: rawOrderId, redirectUrl: uri);
  }

  Future<String?> orderStatus(String orderId) async {
    final ownerId = _client.auth.currentUser?.id;
    if (ownerId == null) return null;
    final row = await _client.from('store_orders')
        .select('status')
        .eq('id', orderId)
        .maybeSingle();
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام بررسی سفارش تغییر کرده است.');
    }
    return row?['status']?.toString();
  }

  Future<List<Map<String, dynamic>>> activeAdvertisements({String placement = 'feed'}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = await _client.from('advertisement_campaigns')
        .select('id,placement_snapshot,starts_at,ends_at,business_advertisements!inner(id,title,description,image_url,destination_url,category)')
        .eq('status', 'active')
        .eq('placement_snapshot', placement)
        .lte('starts_at', now)
        .gt('ends_at', now)
        .order('starts_at', ascending: false);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> pendingAdvertisements() async {
    final rows = await _client.from('business_advertisements')
        .select()
        .eq('status', 'pending_review')
        .order('created_at');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> reviewAdvertisement({
    required String advertisementId,
    required String decision,
    String? note,
  }) async {
    await _client.rpc('review_business_advertisement', params: {
      'p_advertisement_id': advertisementId,
      'p_decision': decision,
      'p_moderation_note': _nullable(note),
    });
  }

  Future<String> savePackage({
    String? packageId,
    required String packageKey,
    required String title,
    required String description,
    required int durationHours,
    required int priceIrr,
    required String placement,
    required bool active,
  }) async {
    final id = await _client.rpc('manage_advertisement_package', params: {
      'p_package_id': packageId,
      'p_package_key': packageKey.trim(),
      'p_title': title.trim(),
      'p_description': description.trim(),
      'p_duration_hours': durationHours,
      'p_price_irr': priceIrr,
      'p_placement': placement,
      'p_is_active': active,
      'p_display_priority': 100,
    });
    return id.toString();
  }

  Future<void> manageCampaign(String campaignId, String action) async {
    await _client.rpc('manage_advertisement_campaign', params: {
      'p_campaign_id': campaignId,
      'p_action': action,
    });
  }

  Future<Map<String, dynamic>> campaignAnalytics(String campaignId) async {
    final result = await _client.rpc('get_advertisement_campaign_analytics', params: {
      'p_campaign_id': campaignId,
    });
    return Map<String, dynamic>.from(result as Map);
  }

  Future<void> trackEvent(String campaignId, String eventType) async {
    try {
      await _client.rpc('track_advertisement_event', params: {
        'p_campaign_id': campaignId,
        'p_event_type': eventType,
      });
    } catch (_) {
      // Analytics must never interrupt feed rendering or destination navigation.
    }
  }

  String? _nullable(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }
}

class AdvertisementCheckoutSession {
  const AdvertisementCheckoutSession({
    required this.orderId,
    required this.redirectUrl,
  });
  final String orderId;
  final Uri redirectUrl;
}
