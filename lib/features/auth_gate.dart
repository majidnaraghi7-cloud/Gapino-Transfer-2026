import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../api_service.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child});

  final Widget child;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? _subscription;
  bool _loading = true;
  bool _signedIn = false;

  @override
  void initState() {
    super.initState();
    _subscription = Supabase.instance.client.auth.onAuthStateChange.listen(
      (_) => unawaited(_refreshSession()),
    );
    _refreshSession();
  }

  Future<void> _refreshSession() async {
    final hasSession =
        Supabase.instance.client.auth.currentSession != null;
    if (hasSession) {
      try {
        await ApiService.instance.restore();
      } catch (_) {
        // The auth session remains valid; profile loading can be retried in-app.
      }
    }
    if (!mounted) return;
    setState(() {
      _signedIn = Supabase.instance.client.auth.currentSession != null;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_signedIn) return widget.child;
    return const GapinoPhoneAuthPage();
  }
}

class GapinoPhoneAuthPage extends StatefulWidget {
  const GapinoPhoneAuthPage({super.key});

  @override
  State<GapinoPhoneAuthPage> createState() => _GapinoPhoneAuthPageState();
}

class _GapinoPhoneAuthPageState extends State<GapinoPhoneAuthPage> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;
  String? _error;

  Future<void> _sendCode() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.instance.requestOtp(_phoneController.text);
      if (!mounted) return;
      setState(() => _codeSent = true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyCode() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ApiService.instance.verifyOtp(
        _phoneController.text,
        _codeController.text,
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.all(24),
              children: [
                const Icon(Icons.diamond, size: 58, color: Color(0xFFD6AD55)),
                const SizedBox(height: 16),
                Text(
                  'ورود به گپینو',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'برای دسترسی به پیام‌ها، مخاطبین و امکانات اجتماعی، شمارهٔ تلفن خود را تأیید کنید.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _phoneController,
                  enabled: !_codeSent && !_busy,
                  keyboardType: TextInputType.phone,
                  textDirection: TextDirection.ltr,
                  decoration: const InputDecoration(
                    labelText: 'شماره تلفن',
                    hintText: '09123456789',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (_codeSent) ...[
                  const SizedBox(height: 14),
                  TextField(
                    controller: _codeController,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    maxLength: 6,
                    decoration: const InputDecoration(
                      labelText: 'کد تأیید شش‌رقمی',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: _busy
                      ? null
                      : (_codeSent ? _verifyCode : _sendCode),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_codeSent ? 'تأیید و ورود' : 'ارسال کد ورود'),
                ),
                if (_codeSent)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _codeSent = false;
                              _codeController.clear();
                              _error = null;
                            }),
                    child: const Text('اصلاح شماره تلفن'),
                  ),
                const SizedBox(height: 12),
                Text(
                  'کد ورود فقط از مسیر تأییدشدهٔ پیامکی ارسال می‌شود. اگر سرویس پیامک پروژه تنظیم نشده باشد، ورود تا زمان تنظیم آن فعال نخواهد شد.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
