import 'package:supabase_flutter/supabase_flutter.dart';
import 'gapino_backend.dart';

class AuthService {
  AuthService._();
  static final instance = AuthService._();
  SupabaseClient get _client => GapinoBackend.client;

  static String normalizeIranianPhone(String input) {
    var value = input.trim().replaceAll(RegExp(r'[\s()-]'), '');
    const persian = '۰۱۲۳۴۵۶۷۸۹';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      value = value.replaceAll(persian[i], '$i').replaceAll(arabic[i], '$i');
    }
    if (value.startsWith('0098')) value = '+' + value.substring(2);
    if (value.startsWith('09') && value.length == 11) {
      value = '+98' + value.substring(1);
    } else if (value.startsWith('9') && value.length == 10) {
      value = '+98' + value;
    } else if (value.startsWith('98') && value.length == 12) {
      value = '+' + value;
    }
    if (!RegExp(r'^\+989\d{9}$').hasMatch(value)) {
      throw const FormatException('شماره موبایل ایران معتبر نیست.');
    }
    return value;
  }

  Future<void> sendOtp(String phone) async =>
      _client.auth.signInWithOtp(phone: normalizeIranianPhone(phone));

  Future<User> verifyOtp({required String phone, required String code}) async {
    final response = await _client.auth.verifyOTP(
      phone: normalizeIranianPhone(phone), token: code.trim(), type: OtpType.sms,
    );
    final user = response.user;
    if (user == null) throw const AuthException('تأیید شماره کامل نشد.');
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
  Stream<AuthState> get authChanges => _client.auth.onAuthStateChange;

  Future<Map<String, dynamic>?> loadMyProfile() async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب شوید.');
    return _client.from('profiles').select().eq('id', user.id).maybeSingle();
  }

  Future<Map<String, dynamic>> updateMyProfile({required String displayName, String? username, String? bio}) async {
    final user = _client.auth.currentUser;
    if (user == null) throw const AuthException('ابتدا وارد حساب شوید.');
    final patch = <String, dynamic>{
      'display_name': displayName.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    };
    if (username != null) patch['username'] = username.trim().isEmpty ? null : username.trim();
    if (bio != null) patch['bio'] = bio.trim();
    return _client.from('profiles').update(patch).eq('id', user.id).select().single();
  }
}
