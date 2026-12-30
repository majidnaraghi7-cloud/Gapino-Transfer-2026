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
  final searchController = TextEditingController();
  List<Map<String, dynamic>> groups = [];
  List<Map<String, dynamic>> people = [];
  String? conversationId;
  String? selectedGroup;
  Stream<List<Map<String, dynamic>>>? messagesStream;
  bool loading = false;
  bool sending = false;
  bool searchingPeople = false;
  String? error;
  String? peopleError;
  Timer? _searchDebounce;
  int _searchGeneration = 0;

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

  void _searchPeople(String value) {
    _searchDebounce?.cancel();
    final generation = ++_searchGeneration;
    final query = value.trim().toLowerCase();
    if (query.length < 3 || !RegExp(r'^[a-z0-9_]{3,24}$').hasMatch(query)) {
      setState(() { people = []; peopleError = null; searchingPeople = false; });
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      if (!mounted || generation != _searchGeneration) return;
      setState(() { searchingPeople = true; peopleError = null; });
      try {
        final found = await ChatService.instance.searchProfiles(query);
        if (mounted && generation == _searchGeneration) {
          setState(() => people = found);
        }
      } catch (e) {
        if (mounted && generation == _searchGeneration) {
          setState(() => peopleError = e.toString());
        }
      } finally {
        if (mounted && generation == _searchGeneration) {
          setState(() => searchingPeople = false);
        }
      }
    });
  }
  Future<void> _openPrivate(Map<String, dynamic> person) async {
    setState(() { loading = true; error = null; });
    try {
      final id = await ChatService.instance.openDirectChat(person['id'].toString());
      await ChatService.instance.markConversationRead(id);
      final stream = ChatService.instance.watchMessages(id);
      if (mounted) setState(() {
        messagesStream = stream;
        conversationId = id;
        selectedGroup = person['display_name']?.toString() ?? person['username']?.toString() ?? 'گفت‌وگوی خصوصی';
      });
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
    _searchDebounce?.cancel();
    composer.dispose();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    if (GapinoBackend.currentUser == null) {
      return _panel(Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.lock_outline, color: accent, size: 42),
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
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('گفت‌وگوها', style: TextStyle(color: accent, fontSize: 24, fontWeight: FontWeight.w900)),
            SizedBox(height: 5),
            Text('گروه عمومی انتخاب کن یا نام کاربری فرد را برای گفت‌وگوی خصوصی جست‌وجو کن.', style: TextStyle(color: Colors.white70)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: TextField(
            controller: searchController,
            onChanged: _searchPeople,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.person_search, color: accent),
              hintText: 'جست‌وجوی نام کاربری',
              helperText: 'حداقل ۳ حرف انگلیسی، عدد یا زیرخط',
              suffixIcon: searchController.text.isEmpty ? null : IconButton(
                onPressed: () {
                  searchController.clear();
                  _searchPeople('');
                  setState(() {});
                },
                icon: const Icon(Icons.close),
              ),
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        if (searchingPeople) const LinearProgressIndicator(),
        if (peopleError != null) _panel(Text(peopleError!, style: const TextStyle(color: Color(0xFFFF8A80)))),
        if (people.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 12, 18, 4),
            child: Text('کاربران قابل‌کشف', style: TextStyle(color: Color(0xFFD6AD55), fontWeight: FontWeight.bold)),
          ),
          ...people.map((person) => _panel(ListTile(
            contentPadding: EdgeInsets.zero,
            leading: CircleAvatar(backgroundColor: const Color(0xFF5A1B2A), child: Icon(Icons.person, color: accent)),
            title: Text((person['display_name'] ?? 'کاربر گپینو').toString()),
            subtitle: Text('@${person['username'] ?? ''}', textDirection: TextDirection.ltr),
            trailing: Icon(Icons.chat_bubble_outline, color: accent),
            onTap: loading ? null : () => _openPrivate(person),
          ))),
        ],
        if (searchController.text.trim().length >= 3 && !searchingPeople && people.isEmpty && peopleError == null)
          _panel(const Text('کاربر قابل‌دسترسی با این نام کاربری پیدا نشد.')),
        if (loading) const LinearProgressIndicator(),
        if (error != null) _panel(Text(error!, style: const TextStyle(color: Color(0xFFFF8A80)))),
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 14, 18, 4),
          child: Align(alignment: Alignment.centerRight, child: Text('گروه‌های عمومی', style: TextStyle(color: Color(0xFFD6AD55), fontWeight: FontWeight.bold))),
        ),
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
                      leading: CircleAvatar(backgroundColor: const Color(0xFF5A1B2A), child: Icon(Icons.groups, color: accent)),
                      title: Text((group['name'] ?? 'گروه عمومی').toString()),
                      subtitle: Text((group['description'] ?? 'برای ورود و گفت‌وگو لمس کن').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: Icon(Icons.chevron_left, color: accent),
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
          IconButton(onPressed: () => setState(() {
            conversationId = null;
            selectedGroup = null;
            messagesStream = null;
            error = null;
          }), icon: Icon(Icons.arrow_forward, color: accent)),
          Expanded(child: Text(selectedGroup ?? 'گفت‌وگو', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 17))),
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
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.sizeOf(context).width * 0.78,
                  ),
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                  decoration: BoxDecoration(
                    gradient: mine
                        ? LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Color.lerp(const Color(0xFF2A2022), accent, 0.30)!,
                              const Color(0xFF21191C),
                            ],
                          )
                        : null,
                    color: mine ? null : const Color(0xFF24262A),
                    border: Border.all(
                      color: mine
                          ? accent.withValues(alpha: 0.34)
                          : Colors.white.withValues(alpha: 0.055),
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(18),
                      topRight: const Radius.circular(18),
                      bottomLeft: Radius.circular(mine ? 5 : 18),
                      bottomRight: Radius.circular(mine ? 18 : 5),
                    ),
                  ),
                  child: Text(
                    (row['body'] ?? '').toString(),
                    style: const TextStyle(height: 1.45, fontSize: 14),
                  ),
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
          Expanded(
            child: TextField(
              controller: composer,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.newline,
              decoration: InputDecoration(
                hintText: 'پیام خود را بنویس…',
                filled: true,
                fillColor: const Color(0xFF1B1719),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.25)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.25)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide(color: accent.withValues(alpha: 0.75), width: 1.3),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: sending ? null : _send, icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send)),
        ]),
      )),
    ]);
  }

  Widget _panel(Widget child) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFF21171A), borderRadius: BorderRadius.circular(16), border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.34))),
    child: child,
  );
}
