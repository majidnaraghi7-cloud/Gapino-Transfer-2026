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

    test('normalizes Arabic-Indic digits', () {
      expect(AuthService.normalizeIranianPhone('٠٩١٢٣٤٥٦٧٨٩'), '+989123456789');
    });

    test('normalizes country code without plus', () {
      expect(AuthService.normalizeIranianPhone('989123456789'), '+989123456789');
    });

    test('trims common separators', () {
      expect(AuthService.normalizeIranianPhone('(0912) 345-6789'), '+989123456789');
    });

    test('normalizes the 0098 international prefix', () {
      expect(AuthService.normalizeIranianPhone('00989123456789'), '+989123456789');
    });

    test('preserves an E.164 Iranian number', () {
      expect(AuthService.normalizeIranianPhone('+989123456789'), '+989123456789');
    });

    test('rejects an invalid number', () {
      expect(() => AuthService.normalizeIranianPhone('12345'), throwsFormatException);
      expect(() => AuthService.normalizeIranianPhone('02112345678'), throwsFormatException);
    });
  });
}
