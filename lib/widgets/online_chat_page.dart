import 'dart:async';
import 'package:flutter/material.dart';
import '../services/chat_service.dart';
import '../services/gapino_backend.dart';
import 'online_account_page.dart';

class OnlineChatPage extends StatefulWidget {
  const OnlineChatPage({super.key});

  @override
  State<OnlineChatPage> createState() => _OnlineChatPageState();
}

class _OnlineChatPageState extends State<OnlineChatPage> {
  final composer = TextEditingController();
  List<Map<String, dynamic>> groups = [];
  String? conversationId;
  String? selectedGroup;
  Stream<List<Map<String, dynamic>>>? messagesStream;
  bool loading = false;
  bool sending = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _loadGroups();
  }

  Future<void> _loadGroups() async {
    if (GapinoBackend.currentUser == null) return;
    setState(() { loading = true; error = null; });
    try {
      final result = await ChatService.instance.publicGroups();
      if (mounted) setState(() => groups = result);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _openGroup(Map<String, dynamic> group) async {
    setState(() { loading = true; error = null; });
    try {
      final id = await ChatService.instance.openGroupChat(group['id'].toString());
      await ChatService.instance.markConversationRead(id);
      final stream = ChatService.instance.watchMessages(id);
      if (mounted) setState(() {
        messagesStream = stream;
        conversationId = id;
        selectedGroup = group['name']?.toString() ?? 'گفت‌وگوی گروهی';
      });
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _send() async {
    final text = composer.text.trim();
    if (text.isEmpty || conversationId == null || sending) return;
    setState(() { sending = true; error = null; });
    try {
      await ChatService.instance.sendMessage(conversationId: conversationId!, body: text);
      composer.clear();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  @override
  void dispose() {
    composer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (GapinoBackend.currentUser == null) {
      return _panel(Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.lock_outline, color: Color(0xFFD6AD55), size: 42),
        const SizedBox(height: 10),
        const Text('برای استفاده از گفت‌وگوی آنلاین، ابتدا وارد حساب شو.', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => Navigator.push(context, MaterialPageRoute(
            builder: (_) => const Scaffold(body: SafeArea(child: OnlineAccountPage())),
          )).then((_) => _loadGroups()),
          child: const Text('ورود با شماره موبایل'),
        ),
      ]));
    }

    if (conversationId == null) {
      return Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('گفت‌وگوهای عمومی', style: TextStyle(color: Color(0xFFD6AD55), fontSize: 24, fontWeight: FontWeight.w900)),
            SizedBox(height: 5),
            Text('برای شروع، یکی از گروه‌های عمومی را انتخاب کن.', style: TextStyle(color: Colors.white70)),
          ]),
        ),
        if (loading) const LinearProgressIndicator(),
        if (error != null) _panel(Text(error!, style: const TextStyle(color: Color(0xFFFF8A80)))),
        Expanded(child: RefreshIndicator(
          onRefresh: _loadGroups,
          child: groups.isEmpty
              ? ListView(children: const [SizedBox(height: 80), Center(child: Text('فعلاً گروه عمومی فعالی پیدا نشد.'))])
              : ListView.builder(
                  itemCount: groups.length,
                  itemBuilder: (_, index) {
                    final group = groups[index];
                    return _panel(ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(backgroundColor: Color(0xFF5A1B2A), child: Icon(Icons.groups, color: Color(0xFFD6AD55))),
                      title: Text((group['name'] ?? 'گروه عمومی').toString()),
                      subtitle: Text((group['description'] ?? 'برای ورود و گفت‌وگو لمس کن').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: const Icon(Icons.chevron_left, color: Color(0xFFD6AD55)),
                      onTap: loading ? null : () => _openGroup(group),
                    ));
                  },
                ),
        )),
      ]);
    }

    return Column(children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        color: const Color(0xFF21171A),
        child: Row(children: [
          IconButton(onPressed: () => setState(() { conversationId = null; selectedGroup = null; messagesStream = null; }), icon: const Icon(Icons.arrow_forward, color: Color(0xFFD6AD55))),
          Expanded(child: Text(selectedGroup ?? 'گفت‌وگوی گروهی', style: const TextStyle(color: Color(0xFFD6AD55), fontWeight: FontWeight.bold, fontSize: 17))),
        ]),
      ),
      Expanded(child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: messagesStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) return Center(child: Text('دریافت پیام‌ها با خطا روبه‌رو شد: ${snapshot.error}'));
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final rows = snapshot.data!;
          if (rows.isEmpty) return const Center(child: Text('هنوز پیامی ثبت نشده؛ اولین پیام را بفرست.'));
          return ListView.builder(
            reverse: true,
            padding: const EdgeInsets.all(12),
            itemCount: rows.length,
            itemBuilder: (_, index) {
              final row = rows[rows.length - 1 - index];
              final mine = row['sender_id'] == GapinoBackend.currentUser?.id;
              return Align(
                alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 310),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: mine ? const Color(0xFF51202C) : const Color(0xFF24262A),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text((row['body'] ?? '').toString()),
                ),
              );
            },
          );
        },
      )),
      if (error != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(error!, style: const TextStyle(color: Color(0xFFFF8A80)))),
      SafeArea(top: false, child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
        child: Row(children: [
          Expanded(child: TextField(controller: composer, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'پیام خود را بنویس…', border: OutlineInputBorder()))),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: sending ? null : _send, icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send)),
        ]),
      )),
    ]);
  }

  Widget _panel(Widget child) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF21171A), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x55D6AD55))),
    child: child,
  );
}
