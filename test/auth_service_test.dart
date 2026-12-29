import 'package:flutter_test/flutter_test.dart';
import 'package:gapino/services/auth_service.dart';

void main() {
  group('AuthService.normalizeIranianPhone', () {
    test('normalizes a domestic mobile number', () {
      expect(AuthService.normalizeIranianPhone('09123456789'), '+989123456789');
    });

    test('normalizes Persian digits', () {
      expect(AuthService.normalizeIranianPhone('۰۹۱۲۳۴۵۶۷۸۹'), '+989123456789');
    });

    test('normalizes the 0098 international prefix', () {
      expect(AuthService.normalizeIranianPhone('00989123456789'), '+989123456789');
    });

    test('preserves an E.164 Iranian number', () {
      expect(AuthService.normalizeIranianPhone('+989123456789'), '+989123456789');
    });

    test('rejects an invalid number', () {
      expect(() => AuthService.normalizeIranianPhone('12345'), throwsFormatException);
    });
  });
}
