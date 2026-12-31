import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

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
    if (_client.auth.currentUser == null) {
      throw const AuthException('برای خرید سکه ابتدا وارد حساب آنلاین شوید.');
    }

    final response = await _client.functions.invoke('zibal-checkout', body: {
      'orderType': 'coin_package',
      'coinPackageId': packageId,
      'idempotencyKey': _uuidV4(),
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

  static String _uuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
