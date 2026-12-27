import 'package:supabase_flutter/supabase_flutter.dart';
import 'supabase_bootstrap.dart';
import 'supabase_account_service.dart';

/// Supabase Auth entry points. OTP delivery requires a configured SMS provider
/// in the Supabase project; no OTP is generated or exposed by the client.
class SupabaseAuthService {
  SupabaseAuthService._();

  static final SupabaseAuthService instance = SupabaseAuthService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  User? get currentUser => _client.auth.currentUser;

  Session? get currentSession => _client.auth.currentSession;

  Stream<AuthState> get onAuthStateChange =>
      _client.auth.onAuthStateChange;

  static String normalizePhoneNumber(String input) {
    var value = input.trim().replaceAllMapped(
      RegExp(r'[۰-۹٠-٩]'),
      (match) {
        final code = match.group(0)!.codeUnitAt(0);
        final digit = code >= 0x06F0 && code <= 0x06F9
            ? code - 0x06F0
            : code - 0x0660;
        return digit.toString();
      },
    );
    value = value.replaceAll(RegExp(r'[\\s()\\-]'), '');

    if (value.startsWith('00')) {
      value = '+${value.substring(2)}';
    } else if (value.startsWith('+')) {
      // Already in international format.
    } else if (value.startsWith('0')) {
      // Iranian national format, e.g. 0912... -> +98912...
      value = '+98${value.substring(1)}';
    } else if (value.startsWith('98')) {
      value = '+$value';
    } else {
      throw const FormatException('شماره را با ۰۹ یا کد کشور وارد کنید.');
    }

    if (!RegExp(r'^\\+[1-9][0-9]{7,14}
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalized)) {
      throw const FormatException(
        'شماره تلفن باید با کد کشور و قالب بین‌المللی وارد شود.',
      );
    }

    await _client.auth.signInWithOtp(phone: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = phone.trim().replaceAll(' ', '');
    final code = token.trim();
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalized)) {
      throw const FormatException('شماره تلفن معتبر نیست.');
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw const FormatException('کد تأیید باید شش رقم باشد.');
    }

    final response = await _client.auth.verifyOTP(
      type: OtpType.sms,
      token: code,
      phone: normalized,
    );
    final user = response.user;
    if (user == null) {
      throw AuthException('احراز هویت کامل نشد؛ دوباره تلاش کنید.');
    }
    try {
      await SupabaseAccountService.instance.ensureProfile();
    } catch (_) {
      await _client.auth.signOut();
      rethrow;
    }
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(value)) {
      throw const FormatException('شماره تلفن معتبر نیست.');
    }
    return value;
  }

  Future<void> requestPhoneOtp(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalized)) {
      throw const FormatException(
        'شماره تلفن باید با کد کشور و قالب بین‌المللی وارد شود.',
      );
    }

    await _client.auth.signInWithOtp(phone: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = phone.trim().replaceAll(' ', '');
    final code = token.trim();
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(normalized)) {
      throw const FormatException('شماره تلفن معتبر نیست.');
    }
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw const FormatException('کد تأیید باید شش رقم باشد.');
    }

    final response = await _client.auth.verifyOTP(
      type: OtpType.sms,
      token: code,
      phone: normalized,
    );
    final user = response.user;
    if (user == null) {
      throw AuthException('احراز هویت کامل نشد؛ دوباره تلاش کنید.');
    }
    try {
      await SupabaseAccountService.instance.ensureProfile();
    } catch (_) {
      await _client.auth.signOut();
      rethrow;
    }
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
}
