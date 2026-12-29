import 'package:flutter/material.dart';

import '../services/supabase_feed_service.dart';

class PrivateFollowRequestPage extends StatefulWidget {
  const PrivateFollowRequestPage({super.key});

  @override
  State<PrivateFollowRequestPage> createState() => _PrivateFollowRequestPageState();
}

class _PrivateFollowRequestPageState extends State<PrivateFollowRequestPage> {
  final _username = TextEditingController();
  bool _sending = false;
  String? _result;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _sending = true;
      _result = null;
    });
    try {
      final status = await SupabaseFeedService.instance
          .requestPrivateFollowByUsername(_username.text);
      if (!mounted) return;
      setState(() => _result = status == 'accepted'
          ? 'این حساب از قبل شما را پذیرفته است.'
          : 'درخواست دنبال‌کردن برای صاحب حساب ارسال شد.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _result =
          error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('درخواست دنبال‌کردن حساب خصوصی',
          style: TextStyle(color: accent, fontSize: 20, fontWeight: FontWeight.w900)),
        const SizedBox(height: 8),
        const Text(
          'نام کاربری دقیق حساب را وارد کنید. اطلاعات حساب خصوصی نمایش داده نمی‌شود؛ فقط درخواست برای صاحب حساب ارسال خواهد شد.',
          style: TextStyle(height: 1.8, color: Colors.white70),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _username,
          textDirection: TextDirection.ltr,
          textInputAction: TextInputAction.send,
          autocorrect: false,
          enableSuggestions: false,
          maxLength: 24,
          decoration: const InputDecoration(
            labelText: 'نام کاربری',
            hintText: 'username',
            prefixText: '@',
          ),
          onSubmitted: (_) => _send(),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _sending ? null : _send,
          icon: _sending
              ? const SizedBox(width: 18, height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.person_add_alt_1),
          label: const Text('ارسال درخواست'),
        ),
        if (_result != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(_result!, style: const TextStyle(height: 1.7)),
            ),
          ),
        ],
      ],
    );
  }
}
