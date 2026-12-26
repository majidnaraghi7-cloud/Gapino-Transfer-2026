import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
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
  final ScrollController _messagesScrollController = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  Map<String, dynamic>? _nextCursor;
  bool _hasMoreMessages = false;
  bool _loadingOlderMessages = false;
  bool _loading = true;
  bool _sending = false;
  bool _reporting = false;
  bool _offlineFallback = false;
  String? _loadError;
  RealtimeChannel? _realtimeChannel;
  String? _realtimeConversationId;

  @override
  void initState() {
    super.initState();
    _loadMessages();
  }

  Future<void> _subscribeToConversation(String conversationId) async {
    if (conversationId.isEmpty || _realtimeConversationId == conversationId) return;
    final previous = _realtimeChannel;
    if (previous != null) {
      await Supabase.instance.client.removeChannel(previous);
    }
    _realtimeConversationId = conversationId;
    _realtimeChannel = Supabase.instance.client
        .channel('gapino-messages-' + conversationId)
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (_) {
            if (mounted) unawaited(_loadMessages());
          },
        )
        .subscribe();
  }

  Future<void> _loadMessages() async {
    if (_loading && _messages.isNotEmpty) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final page = await ApiService.instance.fetchConversationMessagesPage(
        widget.conversationId,
        limit: 50,
      );
      final realtimeId = page['conversation_id']?.toString() ?? widget.conversationId;
      await _subscribeToConversation(realtimeId);
      final remote = (page['messages'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      if (!mounted) return;
      setState(() {
        _messages = remote.reversed.toList(growable: true);
        _hasMoreMessages = page['has_more'] == true;
        _nextCursor = page['next_cursor'] is Map
            ? Map<String, dynamic>.from(page['next_cursor'] as Map)
            : null;
        _offlineFallback = false;
        _loading = false;
      });
    } catch (error) {
      try {
        final cached = await ApiService.instance.conversationMessages(widget.conversationId);
        if (!mounted) return;
        setState(() {
          _messages = cached.reversed.toList(growable: true);
          _hasMoreMessages = false;
          _nextCursor = null;
          _offlineFallback = true;
          _loading = false;
          _loadError = error.toString().replaceFirst('Exception: ', '');
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _hasMoreMessages = false;
          _nextCursor = null;
          _offlineFallback = true;
          _loadError = error.toString().replaceFirst('Exception: ', '');
        });
      }
    }
  }


  Future<void> _loadOlderMessages() async {
    if (_loadingOlderMessages || !_hasMoreMessages || _offlineFallback) return;
    final cursor = _nextCursor;
    final beforeCreatedAt = cursor?['before_created_at']?.toString() ?? '';
    final beforeId = cursor?['before_id']?.toString() ?? '';
    if (beforeCreatedAt.isEmpty || beforeId.isEmpty) {
      setState(() => _hasMoreMessages = false);
      return;
    }
    final oldMaxExtent = _messagesScrollController.hasClients
        ? _messagesScrollController.position.maxScrollExtent
        : 0.0;
    final oldOffset = _messagesScrollController.hasClients
        ? _messagesScrollController.offset
        : 0.0;
    setState(() => _loadingOlderMessages = true);
    try {
      final page = await ApiService.instance.fetchConversationMessagesPage(
        widget.conversationId,
        beforeCreatedAt: beforeCreatedAt,
        beforeId: beforeId,
        limit: 50,
      );
      final older = (page['messages'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
          .reversed
          .toList();
      if (!mounted) return;
      final knownIds = _messages
          .map((message) => message['id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
      final uniqueOlder = older.where((message) {
        final id = message['id']?.toString() ?? '';
        return id.isNotEmpty && !knownIds.contains(id);
      }).toList();
      setState(() {
        _messages = [...uniqueOlder, ..._messages];
        _hasMoreMessages = page['has_more'] == true;
        _nextCursor = page['next_cursor'] is Map
            ? Map<String, dynamic>.from(page['next_cursor'] as Map)
            : null;
        _loadingOlderMessages = false;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_messagesScrollController.hasClients) return;
        final newMaxExtent = _messagesScrollController.position.maxScrollExtent;
        final target = oldOffset + (newMaxExtent - oldMaxExtent);
        _messagesScrollController.jumpTo(
          target.clamp(0.0, _messagesScrollController.position.maxScrollExtent),
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingOlderMessages = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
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

  Future<void> _pickAndSendImage() async {
    if (_sending) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final extension = picked.name.split('.').last.toLowerCase();
      const mimeTypes = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };
      final contentType = mimeTypes[extension];
      if (contentType == null) throw Exception('فقط تصویر JPG، PNG یا WebP مجاز است.');
      final bytes = await picked.readAsBytes();
      if (bytes.length > 20 * 1024 * 1024) throw Exception('حجم تصویر باید کمتر از ۲۰ مگابایت باشد.');
      setState(() => _sending = true);
      await ApiService.instance.sendPrivateImage(widget.conversationId, bytes, extension: extension, contentType: contentType);
      await _loadMessages();
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.toString().replaceFirst('Exception: ', '')),
      ));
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
    final channel = _realtimeChannel;
    if (channel != null) {
      unawaited(() async {
        await Supabase.instance.client.removeChannel(channel);
      }());
    }
    _messageController.dispose();
    _messagesScrollController.dispose();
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
        if (_hasMoreMessages && !_offlineFallback)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: TextButton.icon(
              onPressed: _loadingOlderMessages ? null : _loadOlderMessages,
              icon: _loadingOlderMessages
                  ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.history),
              label: Text(_loadingOlderMessages ? 'در حال دریافت پیام‌های قدیمی‌تر…' : 'بارگذاری پیام‌های قدیمی‌تر'),
            ),
          ),
        Expanded(
          child: _loading && _messages.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : _messages.isEmpty
                  ? const Center(child: Text('هنوز پیامی در این گفت‌وگو وجود ندارد.'))
                  : ListView.builder(
                      controller: _messagesScrollController,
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
                                      if (message['message_type'] == 'image' &&
                                          (message['media_path']?.toString() ?? '').isNotEmpty)
                                        FutureBuilder<String>(
                                          future: ApiService.instance.signedChatMediaUrl(message['media_path'].toString()),
                                          builder: (context, snapshot) {
                                            if (!snapshot.hasData) {
                                              return const SizedBox(
                                                width: 220,
                                                height: 160,
                                                child: Center(child: CircularProgressIndicator()),
                                              );
                                            }
                                            return ClipRRect(
                                              borderRadius: BorderRadius.circular(10),
                                              child: Image.network(
                                                snapshot.data!,
                                                width: 220,
                                                height: 180,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) => const Text('تصویر در دسترس نیست.'),
                                              ),
                                            );
                                          },
                                        ),
                                      if (body.isNotEmpty && message['message_type'] != 'image')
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
              IconButton(
                onPressed: _sending ? null : _pickAndSendImage,
                tooltip: 'ارسال تصویر',
                icon: const Icon(Icons.image_outlined),
              ),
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
