import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/gapino_backend.dart';

class OnlineAccountPage extends StatefulWidget {
  const OnlineAccountPage({super.key});

  @override
  State<OnlineAccountPage> createState() => _OnlineAccountPageState();
}

class _OnlineAccountPageState extends State<OnlineAccountPage> {
  final phoneController = TextEditingController();
  final codeController = TextEditingController();
  final nameController = TextEditingController();
  bool codeSent = false;
  bool busy = false;
  String? error;
  String? info;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    if (!GapinoBackend.isInitialized || GapinoBackend.currentUser == null) return;
    try {
      final profile = await AuthService.instance.loadMyProfile();
      if (!mounted || profile == null) return;
      nameController.text = (profile['display_name'] ?? '').toString();
      setState(() {});
    } catch (e) {
      if (mounted) setState(() => error = _friendly(e));
    }
  }

  String _friendly(Object e) {
    final message = e.toString();
    if (message.contains('Unsupported phone provider') ||
        message.contains('SMS provider') ||
        message.contains('Phone signups are disabled')) {
      return 'ورود پیامکی هنوز در تنظیمات سرویس فعال نشده است. مدیر سامانه باید ارائه‌دهنده پیامک را تنظیم کند.';
    }
    return message.replaceFirst('Exception: ', '');
  }

  Future<void> _sendCode() async {
    setState(() { busy = true; error = null; info = null; });
    try {
      await AuthService.instance.sendOtp(phoneController.text);
      if (!mounted) return;
      setState(() { codeSent = true; info = 'کد تأیید درخواست شد. پیامک را بررسی کن.'; });
    } catch (e) {
      if (mounted) setState(() => error = _friendly(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verifyCode() async {
    setState(() { busy = true; error = null; info = null; });
    try {
      await AuthService.instance.verifyOtp(
        phone: phoneController.text,
        code: codeController.text,
      );
      await _loadProfile();
      if (!mounted) return;
      setState(() { codeSent = false; codeController.clear(); info = 'ورود با موفقیت انجام شد.'; });
    } catch (e) {
      if (mounted) setState(() => error = _friendly(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _saveProfile() async {
    setState(() { busy = true; error = null; info = null; });
    try {
      await AuthService.instance.updateMyProfile(displayName: nameController.text);
      if (mounted) setState(() => info = 'پروفایل ذخیره شد.');
    } catch (e) {
      if (mounted) setState(() => error = _friendly(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _signOut() async {
    setState(() { busy = true; error = null; info = null; });
    try {
      await AuthService.instance.signOut();
      if (mounted) setState(() { codeSent = false; codeController.clear(); nameController.clear(); info = 'از حساب خارج شدی.'; });
    } catch (e) {
      if (mounted) setState(() => error = _friendly(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    phoneController.dispose();
    codeController.dispose();
    nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = GapinoBackend.currentUser;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 22, 18, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('حساب آنلاین گپینو', style: TextStyle(color: Color(0xFFD6AD55), fontSize: 25, fontWeight: FontWeight.w900)),
              SizedBox(height: 6),
              Text('ورود امن با شماره موبایل و کد یک‌بارمصرف', style: TextStyle(color: Colors.white70)),
            ]),
          ),
          if (!GapinoBackend.isInitialized)
            _panel(const Text('اتصال آنلاین آماده نیست. لطفاً اتصال اینترنت و تنظیمات سرویس را بررسی کن.', style: TextStyle(height: 1.7))),
          if (user == null && GapinoBackend.isInitialized)
            _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'شماره موبایل ایران', hintText: '09123456789', prefixIcon: Icon(Icons.phone_android)),
              ),
              if (codeSent) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: codeController,
                  keyboardType: TextInputType.number,
                  maxLength: 8,
                  decoration: const InputDecoration(labelText: 'کد پیامک‌شده', prefixIcon: Icon(Icons.lock_outline)),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: busy ? null : (codeSent ? _verifyCode : _sendCode),
                child: Text(busy ? 'لطفاً صبر کن…' : (codeSent ? 'تأیید و ورود' : 'دریافت کد ورود')),
              ),
              if (codeSent)
                TextButton(onPressed: busy ? null : () => setState(() { codeSent = false; codeController.clear(); }), child: const Text('اصلاح شماره موبایل')),
            ])),
          if (user != null)
            _panel(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Icon(Icons.verified_user, color: Color(0xFFD6AD55), size: 42),
              const SizedBox(height: 8),
              const Text('حساب شما متصل است', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
              Text(user.phone ?? 'شماره ثبت‌شده', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 14),
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'نام نمایشی')),
              const SizedBox(height: 10),
              FilledButton(onPressed: busy ? null : _saveProfile, child: const Text('ذخیره پروفایل')),
              TextButton(onPressed: busy ? null : _signOut, child: const Text('خروج از حساب')),
            ])),
          if (error != null) _panel(Text(error!, style: const TextStyle(color: Color(0xFFFF8A80), height: 1.6))),
          if (info != null) _panel(Text(info!, style: const TextStyle(color: Color(0xFFD6AD55), height: 1.6))),
          _panel(const Text('نکته: فعال‌بودن ورود پیامکی به تنظیمات Phone Auth و سرویس ارسال پیامک در Supabase وابسته است. این صفحه تنظیمات سرور یا اطلاعات محرمانه را تغییر نمی‌دهد.', style: TextStyle(color: Colors.white60, height: 1.7, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _panel(Widget child) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFF21171A),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0x66D6AD55)),
    ),
    child: child,
  );
}
