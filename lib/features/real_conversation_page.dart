import 'package:flutter/material.dart';
import '../api_service.dart';

class RealConversationPage extends StatefulWidget {
  const RealConversationPage({
    super.key,
    required this.conversationId,
    required this.peerName,
  });

  final String conversationId;
  final String peerName;

  @override
  State<RealConversationPage> createState() => _RealConversationPageState();
}

class _RealConversationPageState extends State<RealConversationPage> {
  final TextEditingController _messageController = TextEditingController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _reporting = false;
  bool _offlineFallback = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _loadMessages() async {
    if (_loading && _messages.isNotEmpty) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final remote = await ApiService.instance.fetchConversationMessages(widget.conversationId);
      if (!mounted) return;
      setState(() {
        _messages = remote.reversed.toList(growable: true);
        _offlineFallback = false;
        _loading = false;
      });
    } catch (error) {
      try {
        final cached = await ApiService.instance.conversationMessages(widget.conversationId);
        if (!mounted) return;
        setState(() {
          _messages = cached.reversed.toList(growable: true);
          _offlineFallback = true;
          _loading = false;
          _loadError = error.toString().replaceFirst('Exception: ', '');
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _offlineFallback = true;
          _loadError = error.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ApiService.instance.sendPrivateMessage(widget.conversationId, text);
      if (!mounted) return;
      _messageController.clear();
      await ApiService.instance.flushOutbox();
      await _loadMessages();
      if (mounted && _offlineFallback) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('پیام در صف ارسال آفلاین نگهداری شد؛ پس از اتصال دوباره ارسال می‌شود.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _reportMessage(Map<String, dynamic> message) async {
    final messageId = message['id']?.toString().trim() ?? '';
    final senderId = message['sender_id']?.toString() ?? '';
    final ownId = ApiService.instance.currentUser?['id']?.toString() ?? '';
    if (messageId.isEmpty || senderId.isEmpty || senderId == ownId || _reporting) return;
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('گزارش پیام واقعی'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'دلیل گزارش این پیام را بنویسید (حداقل ۵ نویسه).',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('ارسال گزارش'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || reason == null) return;
    if (reason.trim().length < 5 || reason.trim().length > 500) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('توضیح گزارش باید بین ۵ تا ۵۰۰ نویسه باشد.'),
      ));
      return;
    }
    setState(() => _reporting = true);
    try {
      await ApiService.instance.submitReport(
        messageId: messageId,
        reason: reason.trim(),
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('گزارش پیام برای بررسی ارسال شد.'),
        ));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      if (mounted) setState(() => _reporting = false);
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ownId = ApiService.instance.currentUser?['id']?.toString() ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.peerName),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی پیام‌ها',
            onPressed: _loading ? null : _loadMessages,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(children: [
        if (_offlineFallback)
          MaterialBanner(
            content: Text(_loadError == null
                ? 'نمایش نسخهٔ ذخیره‌شدهٔ پیام‌ها؛ گزارش فقط برای پیام دارای شناسهٔ معتبر سرور فعال است.'
                : 'اتصال به سرور برقرار نیست؛ پیام‌های ذخیره‌شده نمایش داده می‌شوند.'),
            leading: const Icon(Icons.cloud_off_outlined),
            actions: [
              TextButton(onPressed: _loading ? null : _loadMessages, child: const Text('تلاش دوباره')),
            ],
          ),
        Expanded(
          child: _loading && _messages.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? const Center(child: Text('هنوز پیامی در این گفت‌وگو وجود ندارد.'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(12),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) {
                        final message = _messages[index];
                        final senderId = message['sender_id']?.toString() ?? '';
                        final own = senderId.isNotEmpty && senderId == ownId;
                        final body = message['body']?.toString() ?? '';
                        final serverId = message['id']?.toString().trim() ?? '';
                        final canReport = !own && serverId.isNotEmpty;
                        return Align(
                          alignment: own ? Alignment.centerRight : Alignment.centerLeft,
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(own ? 'شما' : widget.peerName,
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 4),
                                      Text(body),
                                      if (serverId.isEmpty)
                                        const Padding(
                                          padding: EdgeInsets.only(top: 5),
                                          child: Text('در انتظار همگام‌سازی با سرور',
                                            style: TextStyle(fontSize: 9, color: Colors.orangeAccent)),
                                        ),
                                    ],
                                  ),
                                ),
                                if (canReport)
                                  IconButton(
                                    tooltip: 'گزارش این پیام',
                                    onPressed: _reporting ? null : () => _reportMessage(message),
                                    icon: const Icon(Icons.flag_outlined, size: 18),
                                  ),
                              ]),
                            ),
                          ),
                        );
                      },
                    ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _messageController,
                  maxLength: 1000,
                  buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendMessage(),
                  decoration: const InputDecoration(
                    hintText: 'پیام خود را بنویسید',
                    counterText: '',
                  ),
                ),
              ),
              IconButton(
                onPressed: _sending ? null : _sendMessage,
                tooltip: 'ارسال پیام',
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
