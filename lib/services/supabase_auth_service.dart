import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_account_service.dart';
import 'supabase_bootstrap.dart';
import 'push_notifications_service.dart';

/// Supabase Auth entry points. OTP delivery requires a configured provider.
class SupabaseAuthService {
  SupabaseAuthService._();

  static final SupabaseAuthService instance = SupabaseAuthService._();

  SupabaseClient get _client => SupabaseBootstrap.client;

  User? get currentUser => _client.auth.currentUser;

  Session? get currentSession => _client.auth.currentSession;

  Stream<AuthState> get onAuthStateChange => _client.auth.onAuthStateChange;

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
    value = value.replaceAll(RegExp(r'[\s()\-]'), '');

    if (value.startsWith('00')) {
      value = '+' + value.substring(2);
    } else if (value.startsWith('+')) {
      // Already in international format.
    } else if (value.startsWith('0')) {
      value = '+98' + value.substring(1);
    } else if (value.startsWith('98')) {
      value = '+' + value;
    } else {
      throw const FormatException('شماره را با ۰۹ یا کد کشور وارد کنید.');
    }

    if (!RegExp(r'^[+][1-9][0-9]{7,14}$').hasMatch(value)) {
      throw const FormatException('شماره تلفن معتبر نیست.');
    }
    return value;
  }

  String _normalizeOtpCode(String input) {
    final code = input.trim().replaceAllMapped(
      RegExp(r'[۰-۹٠-٩]'),
      (match) {
        final digit = match.group(0)!.codeUnitAt(0);
        return (digit >= 0x06F0 && digit <= 0x06F9
            ? digit - 0x06F0
            : digit - 0x0660).toString();
      },
    );
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      throw const FormatException('کد تأیید باید شش رقم باشد.');
    }
    return code;
  }

  bool _isValidEmail(String input) {
    final email = input.trim().toLowerCase();
    final at = email.indexOf('@');
    final dot = email.lastIndexOf('.');
    return at > 0 &&
        at == email.lastIndexOf('@') &&
        dot > at + 1 &&
        dot < email.length - 1 &&
        !email.contains(' ');
  }

  Future<User> _completeSignIn(AuthResponse response) async {
    final user = response.user;
    if (user == null) {
      throw AuthException('احراز هویت کامل نشد؛ دوباره تلاش کنید.');
    }
    try {
      await SupabaseAccountService.instance.ensureProfile(
        expectedUserId: user.id,
      );
      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('حساب کاربری پس از تأیید تغییر کرده است.');
      }
    } catch (error, stackTrace) {
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Preserve the original provisioning/authentication failure.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    return user;
  }

  Future<void> requestPhoneOtp(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    await _client.auth.signInWithOtp(phone: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    final code = _normalizeOtpCode(token);
    final response = await _client.auth.verifyOTP(
      type: OtpType.sms,
      token: code,
      phone: normalized,
    );
    return _completeSignIn(response);
  }

  Future<void> requestEmailOtp(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!_isValidEmail(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.signInWithOtp(email: normalized);
  }

  Future<User> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (!_isValidEmail(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    final code = _normalizeOtpCode(token);
    final response = await _client.auth.verifyOTP(
      type: OtpType.email,
      token: code,
      email: normalized,
    );
    return _completeSignIn(response);
  }

  Future<void> resendPhoneOtp(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    await _client.auth.resend(type: OtpType.sms, phone: normalized);
  }

  Future<void> resendEmailOtp(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!_isValidEmail(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.resend(type: OtpType.email, email: normalized);
  }

  Future<void> requestEmailChange(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!_isValidEmail(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw AuthException('ابتدا وارد حساب شوید.');
    await _client.auth.updateUser(UserAttributes(email: normalized));
    if (_client.auth.currentUser?.id != userId) {
      throw StateError('حساب کاربری هنگام تغییر ایمیل تغییر کرده است.');
    }
  }

  Future<void> requestPhoneChange(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw AuthException('ابتدا وارد حساب شوید.');
    await _client.auth.updateUser(UserAttributes(phone: normalized));
    if (_client.auth.currentUser?.id != userId) {
      throw StateError('حساب کاربری هنگام تغییر شماره تغییر کرده است.');
    }
  }

  /// Revokes refresh-token sessions. Existing access JWTs may remain valid
  /// until their configured expiry.
  Future<void> signOutEverywhere() async {
    await PushNotificationsService.instance.unregisterCurrentDevice();
    await _client.auth.signOut(scope: SignOutScope.global);
  }

  Future<void> signOut() async {
    await PushNotificationsService.instance.unregisterCurrentDevice();
    await _client.auth.signOut();
  }
}
