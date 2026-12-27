import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_account_service.dart';
import 'supabase_bootstrap.dart';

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
    value = value.replaceAll(RegExp(r'[\s()\-]'), '');

    if (value.startsWith('00')) {
      value = '+' + value.substring(2);
    } else if (value.startsWith('+')) {
      // Already in international format.
    } else if (value.startsWith('0')) {
      // Iranian national format, e.g. 0912... -> +98912...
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

  Future<void> requestPhoneOtp(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    await _client.auth.signInWithOtp(phone: normalized);
  }

  Future<void> requestEmailOtp(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.signInWithOtp(email: normalized);
  }

  Future<User> verifyEmailOtp({
    required String email,
    required String token,
  }) async {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    final code = token.trim().replaceAllMapped(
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

    final response = await _client.auth.verifyOTP(
      type: OtpType.email,
      token: code,
      email: normalized,
    );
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

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    final code = token.trim().replaceAllMapped(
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
      await SupabaseAccountService.instance.ensureProfile(
        expectedUserId: user.id,
      );
      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('حساب کاربری پس از تأیید تغییر کرده است.');
      }
    } catch (error, stackTrace) {
      // Never sign out a different account that may have signed in while
      // profile provisioning was awaiting the network. A cleanup failure
      // must not replace the original provisioning/authentication failure.
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Preserve the original failure; session cleanup can be retried.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    return user;
  }

  Future<void> resendPhoneOtp(String phone) async {
    final normalized = normalizePhoneNumber(phone);
    await _client.auth.resend(
      type: OtpType.sms,
      phone: normalized,
    );
  }

  Future<void> resendEmailOtp(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\\s]+@[^@\\s]+\\.[^@\\s]+
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    final code = token.trim().replaceAllMapped(
      RegExp(r'[۰-۹٠-٩]'),
      (match) {
        final digit = match.group(0)!.codeUnitAt(0);
        return (digit >= 0x06F0 && digit <= 0x06F9
            ? digit - 0x06F0
            : digit - 0x0660).toString();
      },
    );
    if (!RegExp(r'^[0-9]{6}
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.signInWithOtp(email: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    final code = token.trim().replaceAllMapped(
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
      await SupabaseAccountService.instance.ensureProfile(
        expectedUserId: user.id,
      );
      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('حساب کاربری پس از تأیید تغییر کرده است.');
      }
    } catch (error, stackTrace) {
      // Never sign out a different account that may have signed in while
      // profile provisioning was awaiting the network. A cleanup failure
      // must not replace the original provisioning/authentication failure.
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Preserve the original failure; session cleanup can be retried.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(code)) {
      throw const FormatException('کد تأیید باید شش رقم باشد.');
    }

    final response = await _client.auth.verifyOTP(
      type: OtpType.email,
      token: code,
      email: normalized,
    );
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

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.signInWithOtp(email: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    final code = token.trim().replaceAllMapped(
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
      await SupabaseAccountService.instance.ensureProfile(
        expectedUserId: user.id,
      );
      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('حساب کاربری پس از تأیید تغییر کرده است.');
      }
    } catch (error, stackTrace) {
      // Never sign out a different account that may have signed in while
      // profile provisioning was awaiting the network. A cleanup failure
      // must not replace the original provisioning/authentication failure.
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Preserve the original failure; session cleanup can be retried.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.resend(
      type: OtpType.email,
      email: normalized,
    );
  }

  /// Revokes the current refresh-token session family through Supabase Auth.
  /// Existing access JWTs may remain valid until their expiry.
  Future<void> signOutEverywhere() =>
      _client.auth.signOut(scope: SignOutScope.global);

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    final code = token.trim().replaceAllMapped(
      RegExp(r'[۰-۹٠-٩]'),
      (match) {
        final digit = match.group(0)!.codeUnitAt(0);
        return (digit >= 0x06F0 && digit <= 0x06F9
            ? digit - 0x06F0
            : digit - 0x0660).toString();
      },
    );
    if (!RegExp(r'^[0-9]{6}
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.signInWithOtp(email: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    final code = token.trim().replaceAllMapped(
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
      await SupabaseAccountService.instance.ensureProfile(
        expectedUserId: user.id,
      );
      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('حساب کاربری پس از تأیید تغییر کرده است.');
      }
    } catch (error, stackTrace) {
      // Never sign out a different account that may have signed in while
      // profile provisioning was awaiting the network. A cleanup failure
      // must not replace the original provisioning/authentication failure.
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Preserve the original failure; session cleanup can be retried.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(code)) {
      throw const FormatException('کد تأیید باید شش رقم باشد.');
    }

    final response = await _client.auth.verifyOTP(
      type: OtpType.email,
      token: code,
      email: normalized,
    );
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

  Future<void> signOut() => _client.auth.signOut();
}
).hasMatch(normalized)) {
      throw const FormatException('نشانی ایمیل معتبر نیست.');
    }
    await _client.auth.signInWithOtp(email: normalized);
  }

  Future<User> verifyPhoneOtp({
    required String phone,
    required String token,
  }) async {
    final normalized = normalizePhoneNumber(phone);
    final code = token.trim().replaceAllMapped(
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
      await SupabaseAccountService.instance.ensureProfile(
        expectedUserId: user.id,
      );
      if (_client.auth.currentUser?.id != user.id) {
        throw StateError('حساب کاربری پس از تأیید تغییر کرده است.');
      }
    } catch (error, stackTrace) {
      // Never sign out a different account that may have signed in while
      // profile provisioning was awaiting the network. A cleanup failure
      // must not replace the original provisioning/authentication failure.
      if (_client.auth.currentUser?.id == user.id) {
        try {
          await _client.auth.signOut();
        } catch (_) {
          // Preserve the original failure; session cleanup can be retried.
        }
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
    return user;
  }

  Future<void> signOut() => _client.auth.signOut();
}
