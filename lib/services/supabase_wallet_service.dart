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
    if (!RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[1-8][0-9a-fA-F]{3}-[89abAB][0-9a-fA-F]{3}-[0-9a-fA-F]{12}
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> claimReward(String rewardKey, {String? requestId}) async {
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
    if (amount <= 0) throw const FormatException('مقدار انتقال باید مثبت باشد.');
    if (recipientId == ownerId) {
      throw const FormatException('انتقال به حساب خودتان مجاز نیست.');
    }
    final result = await _client.rpc('transfer_wallet_coins', params: {
      'p_recipient_id': recipientId,
      'p_amount': amount,
      'p_request_id': _requestId(),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }
}
).hasMatch(value)) {
      throw const FormatException('شناسه یکتای عملیات معتبر نیست.');
    }
    return value;
  }

  Future<Map<String, dynamic>> purchaseStoreItem(
    String itemId, {String? requestId}
  ) async {
    final ownerId = _userId;
    final result = await _client.rpc('purchase_store_item', params: {
      'p_item_id': itemId,
      'p_request_id': _resolveRequestId(requestId),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> claimReward(String rewardKey) async {
    final ownerId = _userId;
    final key = rewardKey.trim();
    if (key.isEmpty || key.length > 100) {
      throw const FormatException('شناسه جایزه معتبر نیست.');
    }
    final result = await _client.rpc('claim_reward', params: {
      'p_reward_key': key,
      'p_request_id': _requestId(),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }

  Future<Map<String, dynamic>> transferCoins({
    required String recipientId,
    required int amount,
  }) async {
    final ownerId = _userId;
    if (amount <= 0) throw const FormatException('مقدار انتقال باید مثبت باشد.');
    if (recipientId == ownerId) {
      throw const FormatException('انتقال به حساب خودتان مجاز نیست.');
    }
    final result = await _client.rpc('transfer_wallet_coins', params: {
      'p_recipient_id': recipientId,
      'p_amount': amount,
      'p_request_id': _resolveRequestId(requestId),
    });
    _requireSameAccount(ownerId);
    return Map<String, dynamic>.from(result as Map);
  }
}
