import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_bootstrap.dart';

/// Server-priced Zarinpal checkout. Entitlements are granted only by the
/// verified server callback, never by the client redirect.
class ZarinpalCheckoutService {
  ZarinpalCheckoutService._();
  static final ZarinpalCheckoutService instance = ZarinpalCheckoutService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  Future<ZarinpalCheckoutSession> startGoldCheckout({
    required String planKey,
    required String idempotencyKey,
  }) => _startCheckout(
    orderType: 'gold_subscription',
    planKey: planKey,
    idempotencyKey: idempotencyKey,
  );

  Future<ZarinpalCheckoutSession> startCoinPackageCheckout({
    required String coinPackageId,
    required String idempotencyKey,
  }) => _startCheckout(
    orderType: 'coin_package',
    coinPackageId: coinPackageId,
    idempotencyKey: idempotencyKey,
  );

  Future<ZarinpalCheckoutSession> _startCheckout({
    required String orderType,
    required String idempotencyKey,
    String? planKey,
    String? coinPackageId,
  }) async {
    final ownerId = _client.auth.currentUser?.id;
    if (ownerId == null) throw StateError('برای خرید ابتدا وارد حساب شوید.');
    if ((orderType == 'gold_subscription' && (planKey == null || coinPackageId != null)) ||
        (orderType == 'coin_package' && (coinPackageId == null || planKey != null)) ||
        !{'gold_subscription', 'coin_package'}.contains(orderType)) {
      throw const FormatException('انتخاب محصول برای پرداخت معتبر نیست.');
    }

    final response = await _client.functions.invoke(
      'zarinpal-checkout',
      body: {
        'provider': 'zarinpal',
        'orderType': orderType,
        if (planKey != null) 'planKey': planKey,
        if (coinPackageId != null) 'coinPackageId': coinPackageId,
        'idempotencyKey': idempotencyKey,
      },
    );
    if (_client.auth.currentUser?.id != ownerId) {
      throw StateError('حساب کاربری هنگام شروع پرداخت تغییر کرده است.');
    }
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw StateError('ایجاد درخواست پرداخت از سرور ناموفق بود.');
    }

    final data = Map<String, dynamic>.from(response.data as Map);
    final rawUrl = data['redirect_url'];
    final orderId = data['order_id'];
    final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    final validHost = uri != null &&
        (uri.host == 'www.zarinpal.com' || uri.host == 'sandbox.zarinpal.com');
    if (data['provider'] != 'zarinpal' ||
        data['payment_state'] != 'pending' ||
        orderId is! String ||
        uri == null || uri.scheme != 'https' || !validHost) {
      throw StateError('پاسخ درگاه پرداخت معتبر نیست.');
    }
    return ZarinpalCheckoutSession(orderId: orderId as String, redirectUrl: uri);
  }

  /// Reads only the signed-in purchaser's order status under the existing RLS.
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
}

class ZarinpalCheckoutSession {
  const ZarinpalCheckoutSession({required this.orderId, required this.redirectUrl});
  final String orderId;
  final Uri redirectUrl;
}
