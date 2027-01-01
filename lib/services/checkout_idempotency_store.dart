import 'dart:async';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Keeps one durable idempotency key per signed-in user and checkout product.
///
/// A key survives network failures and app restarts. It is rotated only after
/// the server confirms that its order reached a terminal state. If the status
/// lookup fails, the existing key is retained so a retry cannot create a
/// second order merely because the phone is offline.
class CheckoutIdempotencyStore {
  CheckoutIdempotencyStore._();

  static const _prefix = 'gapino.checkout.idempotency.v1';
  static const _terminalStates = {'paid', 'failed', 'cancelled', 'refunded'};

  // Serialize key lookup/rotation per checkout identity. Without this queue,
  // two taps can both observe an empty preference and persist different UUIDs.
  static final Map<String, Future<void>> _pending = {};

  static Future<T> _serialized<T>(
    String key,
    Future<T> Function() action,
  ) async {
    final previous = _pending[key] ?? Future<void>.value();
    final release = Completer<void>();
    final current = release.future;
    _pending[key] = current;
    await previous;
    try {
      return await action();
    } finally {
      release.complete();
      if (identical(_pending[key], current)) {
        _pending.remove(key);
      }
    }
  }

  static Future<String> keyFor({
    required SupabaseClient client,
    required String userId,
    required String orderType,
    required String productKey,
    required String productColumn,
  }) async {
    final storageKey = '$_prefix.$userId.$orderType.$productKey';
    return _serialized(storageKey, () async {
      final preferences = await SharedPreferences.getInstance();
      var existing = preferences.getString(storageKey);

      if (existing != null && _isUuid(existing)) {
        try {
          final order = await client
              .from('store_orders')
              .select('id,status')
              .eq('purchaser_id', userId)
              .eq('idempotency_key', existing)
              .eq('order_type', orderType)
              .eq(productColumn, productKey)
              .maybeSingle();

          final status = order?['status']?.toString();
          if (status != null && _terminalStates.contains(status)) {
            await preferences.remove(storageKey);
            existing = null;
          }
        } catch (_) {
          // Keep the old key on lookup/network/RLS errors. Reusing it is safer
          // than generating a fresh key when the order's state is unknown.
        }
      } else if (existing != null) {
        await preferences.remove(storageKey);
        existing = null;
      }

      if (existing != null) return existing;

      final generated = _uuidV4();
      final saved = await preferences.setString(storageKey, generated);
      if (!saved) {
        throw StateError('ذخیره امن شناسه تلاش پرداخت روی دستگاه ممکن نشد.');
      }
      return generated;
    });
  }

  static bool _isUuid(String value) => RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        caseSensitive: false,
      ).hasMatch(value);

  static String _uuidV4() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
