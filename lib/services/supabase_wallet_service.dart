import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_bootstrap.dart';

/// Server-authoritative Gold wallet. Local game scores are never treated as
/// purchasable currency.
class SupabaseWalletService {
  SupabaseWalletService._();
  static final SupabaseWalletService instance = SupabaseWalletService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw StateError('برای مشاهده کیف پول وارد حساب شوید.');
    return id;
  }

  void _requireSameAccount(String expectedUserId) {
    if (_client.auth.currentUser?.id != expectedUserId) {
      throw StateError('حساب کاربری هنگام انجام عملیات تغییر کرده است.');
    }
  }

  String _requestId() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }

  /// Creates a UUID suitable for reuse as an idempotency key across retries.
  String createRequestId() => _requestId();

  Future<int> balance() async {
    final ownerId = _userId;
    final row = await _client
        .from('wallet_accounts')
        .select('balance')
        .eq('user_id', ownerId)
        .maybeSingle();
    _requireSameAccount(ownerId);
    return (row?['balance'] as num?)?.toInt() ?? 0;
  }

  Future<List<Map<String, dynamic>>> transactions({int limit = 30}) async {
    final ownerId = _userId;
    final rows = await _client
        .from('gold_transactions')
        .select('id, amount, balance_after, transaction_type, description, created_at')
        .eq('user_id', ownerId)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<List<Map<String, dynamic>>> activeStoreItems() async {
    final ownerId = _userId;
    final rows = await _client
        .from('store_items')
        .select('id, sku, title, description, category, price_gold, metadata')
        .eq('is_active', true)
        .order('created_at', ascending: false);
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Confirms canonical inventory ownership from the server after a purchase.
  Future<bool> ownsStoreItem(
    String itemId, {
    required String expectedUserId,
  }) async {
    final ownerId = _userId;
    if (ownerId != expectedUserId) {
      throw StateError('حساب کاربری هنگام بررسی مالکیت کالا تغییر کرده است.');
    }
    final row = await _client
        .from('user_items')
        .select('item_id')
        .eq('user_id', ownerId)
        .eq('item_id', itemId)
        .maybeSingle();
    _requireSameAccount(ownerId);
    return row != null;
  }

  Future<List<Map<String, dynamic>>> activeCoinPackages() async {
    final ownerId = _userId;
    final rows = await _client
        .from('coin_packages')
        .select('id, package_key, coin_amount, price_irr, currency_code, metadata')
        .eq('is_active', true)
        .order('coin_amount');
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Active Gold catalog is read-only and always comes from the server.
  Future<List<Map<String, dynamic>>> activeGoldPlans() async {
    final ownerId = _userId;
    final rows = await _client
        .from('gold_plans')
        .select('plan_key, duration_days, price_minor_units, currency_code, is_active, features, is_lifetime')
        .eq('is_active', true)
        .order('price_minor_units');
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  /// Combines the latest subscription display row with the server entitlement
  /// check. The RPC, not the device clock or cached client flag, is authoritative.
  Future<Map<String, dynamic>?> goldSubscriptionOverview() async {
    final ownerId = _userId;
    final row = await myGoldSubscription();
    _requireSameAccount(ownerId);
    final active = await _client.rpc('has_active_gold_subscription');
    _requireSameAccount(ownerId);
    if (row == null) return null;
    return <String, dynamic>{...row, 'has_active': active == true};
  }

  Future<Map<String, dynamic>?> myGoldSubscription() async {
    final ownerId = _userId;
    final row = await _client
        .from('gold_subscriptions')
        .select('id, plan_key, status, starts_at, ends_at, is_lifetime, grant_source')
        .eq('user_id', ownerId)
        .order('created_at', ascending: false)
        .limit(1)
        .maybeSingle();
    _requireSameAccount(ownerId);
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  String _resolveRequestId(String? requestId) {
    final value = requestId?.trim();
    if (value == null || value.isEmpty) return _requestId();
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}$',
    ).hasMatch(value)) {
      throw const FormatException('شناسه یکتای عملیات معتبر نیست.');
    }
    return value;
  }

  Future<Map<String, dynamic>> createCheckoutOrder({
    required String orderType,
    String? planKey,
    String? coinPackageId,
    String? recipientId,
    String? discountCode,
    String? idempotencyKey,
  }) async {
    final ownerId = _userId;
    if (!{'gold_subscription', 'coin_package'}.contains(orderType)) {
      throw const FormatException('نوع سفارش معتبر نیست.');
    }
    final requestId = _resolveRequestId(idempotencyKey);
    final response = await _client.functions.invoke(
      'create-checkout-order',
      body: {
        'orderType': orderType,
        'planKey': planKey,
        'coinPackageId': coinPackageId,
        'recipientId': recipientId,
        'discountCode': discountCode,
        'idempotencyKey': requestId,
      },
    );
    _requireSameAccount(ownerId);
    if (response.status < 200 || response.status >= 300 || response.data is! Map) {
      throw StateError('ایجاد سفارش پرداخت از سرور تأیید نشد.');
    }
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<Map<String, dynamic>>> myOrders({int limit = 50}) async {
    final ownerId = _userId;
    final rows = await _client
        .from('store_orders')
        .select(
          'id, order_type, plan_key, coin_package_id, amount_irr, '
          'currency_code, status, created_at, paid_at, payment_provider, provider_reference',
        )
        .eq('purchaser_id', ownerId)
        .order('created_at', ascending: false)
        .limit(limit.clamp(1, 100).toInt());
    _requireSameAccount(ownerId);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<Map<String, dynamic>> requestOrderRefund({
    required String orderId,
    required String reason,
  }) async {
    final ownerId = _userId;
    final result = await _client.rpc(
      'request_order_refund',
      params: {'p_order_id': orderId, 'p_reason': reason.trim()},
    );
    _requireSameAccount(ownerId);
    if (result is! Map) {
      throw StateError('پاسخ سرور برای درخواست بازپرداخت معتبر نیست.');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> myRefundRequests() async {
    final ownerId = _userId;
    final result = await _client.rpc('get_my_refund_requests');
    _requireSameAccount(ownerId);
    if (result is! List) {
      throw StateError('فهرست درخواست‌های بازپرداخت معتبر نیست.');
    }
    return result
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<Map<String, dynamic>> purchaseStoreItem(
    String itemId, {
    String? requestId,
  }) async {
    final ownerId = _userId;
    final id = itemId.trim();
    if (id.isEmpty) {
      throw const FormatException('شناسه محصول معتبر نیست.');
    }
    final result = await _client.rpc('purchase_store_item', params: {
      'p_item_id': id,
      'p_request_id': _resolveRequestId(requestId),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> claimReward(
    String rewardKey, {
    String? requestId,
  }) async {
    final ownerId = _userId;
    final key = rewardKey.trim();
    if (key.isEmpty || key.length > 100) {
      throw const FormatException('شناسه جایزه معتبر نیست.');
    }
    final result = await _client.rpc('claim_reward', params: {
      'p_reward_key': key,
      'p_request_id': _resolveRequestId(requestId),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> transferCoins({
    required String recipientId,
    required int amount,
    String? requestId,
  }) async {
    final ownerId = _userId;
    final targetId = recipientId.trim();
    if (amount <= 0) {
      throw const FormatException('مقدار انتقال باید مثبت باشد.');
    }
    if (targetId.isEmpty || targetId == ownerId) {
      throw const FormatException('شناسه مقصد انتقال معتبر نیست.');
    }
    final result = await _client.rpc('transfer_wallet_coins', params: {
      'p_recipient_id': targetId,
      'p_amount': amount,
      'p_request_id': _resolveRequestId(requestId),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }
}
