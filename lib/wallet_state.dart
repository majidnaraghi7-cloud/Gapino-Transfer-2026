import 'package:flutter/foundation.dart';
import 'api_service.dart';

/// Shared presentation state backed exclusively by the authenticated server wallet.
class WalletState {
  WalletState._();

  static final ValueNotifier<int> balance = ValueNotifier<int>(0);

  static Future<void> refresh() async {
    if (!ApiService.instance.isLoggedIn || !ApiService.instance.configured) {
      balance.value = 0;
      return;
    }
    try {
      final result = await ApiService.instance.wallet();
      final wallet = Map<String, dynamic>.from(result['wallet'] as Map? ?? {});
      balance.value = int.tryParse(wallet['total_balance']?.toString() ?? '') ?? 0;
    } catch (_) {
      // Keep the last server-confirmed value; never fabricate a local balance.
    }
  }
}
