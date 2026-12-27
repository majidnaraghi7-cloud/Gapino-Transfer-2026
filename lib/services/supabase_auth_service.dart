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

  Future<void> requestPhoneOtp(String phone) async {
    final normalized = phone.trim().replaceAll(' ', '');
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
