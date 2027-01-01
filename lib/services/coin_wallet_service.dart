import 'package:supabase_flutter/supabase_flutter.dart';

import 'checkout_idempotency_store.dart';
import 'gapino_backend.dart';

/// Client access to the server-authoritative Gapino coin wallet.
///
/// Practice/game coins stored locally are intentionally not read or modified
/// here. Purchases are fulfilled only by the verified server payment callback.
class CoinWalletService {
  CoinWalletService._();

  static final instance = CoinWalletService._();

  SupabaseClient get _client => GapinoBackend.client;

  Future<List<Map<String, dynamic>>> packages() async {
    final rows = await _client
        .from('coin_packages')
        .select('id,package_key,coin_amount,price_irr,currency_code')
        .eq('is_active', true)
        .eq('currency_code', 'IRR')
        .order('coin_amount');
    return List<Map<String, dynamic>>.from(rows);
  }

  Future<Map<String, dynamic>?> myWallet() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('برای مشاهده کیف پول ابتدا وارد حساب آنلاین شوید.');
    }
    return _client
        .from('wallet_accounts')
        .select('balance,purchased_balance,bonus_balance,updated_at')
        .eq('user_id', user.id)
        .maybeSingle();
  }

  Future<Map<String, dynamic>> createCoinCheckout(String packageId) async {
    if (!RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      caseSensitive: false,
    ).hasMatch(packageId)) {
      throw const FormatException('بسته سکه معتبر نیست.');
    }
    final user = _client.auth.currentUser;
    if (user == null) {
      throw const AuthException('برای خرید سکه ابتدا وارد حساب آنلاین شوید.');
    }
    final idempotencyKey = await CheckoutIdempotencyStore.keyFor(
      client: _client,
      userId: user.id,
      orderType: 'coin_package',
      productKey: packageId,
      productColumn: 'coin_package_id',
    );

    final response = await _client.functions.invoke('zibal-checkout', body: {
      'orderType': 'coin_package',
      'coinPackageId': packageId,
      'idempotencyKey': idempotencyKey,
      'provider': 'zibal',
    });
    if (response.data is! Map) {
      throw const FormatException('پاسخ درگاه پرداخت معتبر نیست.');
    }
    final result = Map<String, dynamic>.from(response.data as Map);
    if (result['redirect_url'] is! String || result['order_id'] is! String) {
      throw const FormatException('نشانی پرداخت از سرور دریافت نشد.');
    }
    return result;
  }
}
