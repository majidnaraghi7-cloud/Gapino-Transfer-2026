import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_bootstrap.dart';

/// Server-priced Zarinpal checkout. Entitlements are granted only by the
/// verified server callback, never by the client redirect.
class ZarinpalCheckoutService {
  ZarinpalCheckoutService._();
  static final ZarinpalCheckoutService instance = ZarinpalCheckoutService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  Future<Uri> startGoldCheckout({
    required String planKey,
    required String idempotencyKey,
  }) async {
    final ownerId = _client.auth.currentUser?.id;
    if (ownerId == null) throw StateError('برای خرید اشتراک ابتدا وارد حساب شوید.');

    final response = await _client.functions.invoke(
      'zarinpal-checkout',
      body: {
        'provider': 'zarinpal',
        'orderType': 'gold_subscription',
        'planKey': planKey,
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
    final uri = rawUrl is String ? Uri.tryParse(rawUrl) : null;
    final validHost = uri != null &&
        (uri.host == 'www.zarinpal.com' || uri.host == 'sandbox.zarinpal.com');
    if (data['provider'] != 'zarinpal' ||
        data['payment_state'] != 'pending' ||
        data['order_id'] is! String ||
        uri == null || uri.scheme != 'https' || !validHost) {
      throw StateError('پاسخ درگاه پرداخت معتبر نیست.');
    }
    return uri;
  }
}
