import 'package:supabase_flutter/supabase_flutter.dart';
import 'checkout_idempotency_store.dart';
import 'gapino_backend.dart';

class GoldService {
  GoldService._();
  static final instance = GoldService._();
  SupabaseClient get _client => GapinoBackend.client;

  Future<List<Map<String, dynamic>>> plans() async {
    final rows = await _client.from('gold_plans').select('plan_key,duration_days,price_minor_units,currency_code,is_active,is_lifetime,features').eq('is_active', true);
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>?> mySubscription() async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('برای مشاهده گلد ابتدا وارد شوید.');
    return _client.from('gold_subscriptions').select().eq('user_id', user.id)
        .order('created_at', ascending: false).limit(1).maybeSingle();
  }

  Future<Map<String, dynamic>> createGoldCheckout(String planKey) async {
    if (!const {'gold_monthly', 'gold_yearly', 'gold_lifetime'}.contains(planKey)) {
      throw const FormatException('طرح گلد معتبر نیست.');
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('برای خرید گلد ابتدا وارد حساب آنلاین شوید.');
    }
    final idempotencyKey = await CheckoutIdempotencyStore.keyFor(
      client: _client,
      userId: user.id,
      orderType: 'gold_subscription',
      productKey: planKey,
      productColumn: 'plan_key',
    );
    final response = await _client.functions.invoke('zibal-checkout', body: {
      'orderType': 'gold_subscription', 'planKey': planKey,
      'idempotencyKey': idempotencyKey, 'provider': 'zibal',
    });
    if (response.data is! Map) throw const FormatException('پاسخ درگاه پرداخت معتبر نیست.');
    final result = Map<String, dynamic>.from(response.data as Map);
    if (result['redirect_url'] is! String || result['order_id'] is! String) {
      throw const FormatException('نشانی پرداخت از سرور دریافت نشد.');
    }
    return result;
  }
}
