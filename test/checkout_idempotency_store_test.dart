import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' show Response;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:gapino/services/checkout_idempotency_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('CheckoutIdempotencyStore', () {
    test('persists a UUID key scoped to user, order type and product', () async {
      final client = SupabaseClient('http://127.0.0.1:54321', 'test-key');

      final key = await CheckoutIdempotencyStore.keyFor(
        client: client,
        userId: 'user-a',
        orderType: 'coin_package',
        productKey: 'package-a',
        productColumn: 'coin_package_id',
      );

      final preferences = await SharedPreferences.getInstance();
      expect(
        key,
        matches(
          RegExp(
            r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
            caseSensitive: false,
          ),
        ),
      );
      expect(
        preferences.getString(
          'gapino.checkout.idempotency.v1.user-a.coin_package.package-a',
        ),
        key,
      );
    });

    test('uses separate keys for different users and products', () async {
      final client = SupabaseClient('http://127.0.0.1:54321', 'test-key');

      final firstUser = await CheckoutIdempotencyStore.keyFor(
        client: client,
        userId: 'user-a',
        orderType: 'coin_package',
        productKey: 'package-a',
        productColumn: 'coin_package_id',
      );
      final secondUser = await CheckoutIdempotencyStore.keyFor(
        client: client,
        userId: 'user-b',
        orderType: 'coin_package',
        productKey: 'package-a',
        productColumn: 'coin_package_id',
      );
      final secondProduct = await CheckoutIdempotencyStore.keyFor(
        client: client,
        userId: 'user-a',
        orderType: 'coin_package',
        productKey: 'package-b',
        productColumn: 'coin_package_id',
      );

      expect({firstUser, secondUser, secondProduct}.length, 3);
    });

    test('replaces a malformed stored key before use', () async {
      SharedPreferences.setMockInitialValues({
        'gapino.checkout.idempotency.v1.user-a.coin_package.package-a': 'not-a-uuid',
      });
      final client = SupabaseClient('http://127.0.0.1:54321', 'test-key');

      final key = await CheckoutIdempotencyStore.keyFor(
        client: client,
        userId: 'user-a',
        orderType: 'coin_package',
        productKey: 'package-a',
        productColumn: 'coin_package_id',
      );

      final preferences = await SharedPreferences.getInstance();
      expect(key, isNot('not-a-uuid'));
      expect(
        preferences.getString(
          'gapino.checkout.idempotency.v1.user-a.coin_package.package-a',
        ),
        key,
      );
    });
    test('serializes simultaneous key requests for the same checkout', () async {
      final client = SupabaseClient(
        'http://127.0.0.1:54321',
        'test-key',
        httpClient: MockClient((_) async => Response('[]', 200,
            headers: {'content-type': 'application/json'})),
      );
      final keys = await Future.wait(List.generate(
        8,
        (_) => CheckoutIdempotencyStore.keyFor(
          client: client,
          userId: 'user-race',
          orderType: 'coin_package',
          productKey: 'package-race',
          productColumn: 'coin_package_id',
        ),
      ));

      expect(keys.toSet(), hasLength(1));
      final preferences = await SharedPreferences.getInstance();
      expect(
        preferences.getString(
          'gapino.checkout.idempotency.v1.user-race.coin_package.package-race',
        ),
        keys.first,
      );
    });

  });
}
