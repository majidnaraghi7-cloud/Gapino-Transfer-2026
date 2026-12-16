import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'api_service.dart';

Future<void> main() async { WidgetsFlutterBinding.ensureInitialized(); await ApiService.instance.restore(); runApp(const GapinoApp()); }

const navy = Color(0xFF111827);
const navy2 = Color(0xFF263449);
const gold = Color(0xFFD6B46A);
const cream = Color(0xFFF7F5F0);
const muted = Color(0xFF77808D);

class GapinoApp extends StatelessWidget {
  const GapinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'گپینو',
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: cream,
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          primary: navy,
          secondary: gold,
          surface: Colors.white,
        ),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: cream,
          foregroundColor: navy,
          elevation: 0,
          centerTitle: false,
        ),
      ),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: GapinoShell(),
      ),
    );
  }
}

class GapinoShell extends StatefulWidget {
  const GapinoShell({super.key});

  @override
  State<GapinoShell> createState() => _GapinoShellState();
}

class _GapinoShellState extends State<GapinoShell> {
  int selected = 0;
  final pages = const [HomePage(), ChatsPage(), MarketPage(), ProfilePage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(child: IndexedStack(index: selected, children: pages)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (value) => setState(() => selected = value),
        backgroundColor: Colors.white,
        indicatorColor: gold.withOpacity(.22),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'گفتگو'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'بازار'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حساب من'),
        ],
      ),
    );
  }
}

class BrandHeader extends StatelessWidget {
  final String subtitle;
  const BrandHeader({super.key, this.subtitle = 'گفتگو، ارتباط، فرصت'});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 44, height: 44,
          decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(14)),
          child: const Icon(Icons.forum_rounded, color: gold, size: 25),
        ),
        const SizedBox(width: 11),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('گپینو', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: navy, height: 1.1)),
          Text(subtitle, style: const TextStyle(fontSize: 11, color: muted)),
          const SizedBox(height: 2),
          const Text('M. Naraghizadeh', style: TextStyle(fontSize: 9, letterSpacing: .45, color: gold, fontWeight: FontWeight.w700)),
        ]),
        const Spacer(),
        Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: gold, width: 1.6),
          ),
          child: ClipOval(
            child: Image.asset('assets/founder_avatar.jpg', fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 5),
        IconButton(
          onPressed: () => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اعلان‌ها در نسخه بعدی فعال می‌شوند.'))),
          icon: const Icon(Icons.notifications_none_rounded, color: navy),
        ),
      ],
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
      children: [
        const BrandHeader(),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [navy, navy2], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('به دنیای گپینو خوش آمدی', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('اینجا گفتگوها به ارتباط و ارتباط‌ها به فرصت تبدیل می‌شوند.', style: TextStyle(color: Color(0xFFD9DEE6), height: 1.7)),
            const SizedBox(height: 17),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: navy),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatsPage())),
              icon: const Icon(Icons.add_comment_outlined),
              label: const Text('شروع یک گفتگو'),
            ),
          ]),
        ),
        const SizedBox(height: 23),
        const SectionTitle(title: 'دسترسی سریع', action: 'مشاهده همه'),
        const SizedBox(height: 12),
        Row(children: const [
          QuickTile(icon: Icons.forum_outlined, title: 'اتاق‌های گفتگو'),
          SizedBox(width: 10),
          QuickTile(icon: Icons.storefront_outlined, title: 'خدمات و مهارت‌ها'),
          SizedBox(width: 10),
          QuickTile(icon: Icons.quiz_outlined, title: 'چالش روز'),
        ]),
        const SizedBox(height: 24),
        const SectionTitle(title: 'گفتگوهای داغ'),
        const SizedBox(height: 10),
        const DiscussionCard(title: 'به نظرت مهم‌ترین مهارت برای موفقیت چیه؟', category: 'زندگی و تجربه', replies: '۲۸ پاسخ', avatar: 'م'),
        const DiscussionCard(title: 'اگر روزی فقط یک ساعت وقت آزاد داشته باشی...', category: 'گپ روزانه', replies: '۱۶ پاسخ', avatar: 'ن'),
        const SizedBox(height: 18),
        const SectionTitle(title: 'فرصت‌های تازه'),
        const SizedBox(height: 10),
        const ServiceCard(title: 'تدریس زبان انگلیسی', provider: 'آموزش آنلاین', price: 'توافقی', icon: Icons.menu_book_rounded),
        const ServiceCard(title: 'طراحی پوستر و پست', provider: 'خدمات طراحی', price: 'از ۲۵۰ هزار تومان', icon: Icons.design_services_outlined),
      ],
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final String? action;
  const SectionTitle({super.key, required this.title, this.action});
  @override
  Widget build(BuildContext context) => Row(children: [
    Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: navy)),
    const Spacer(),
    if (action != null) Text(action!, style: const TextStyle(color: muted, fontSize: 11)),
  ]);
}

class QuickTile extends StatelessWidget {
  final IconData icon;
  final String title;
  const QuickTile({super.key, required this.icon, required this.title});
  @override
  Widget build(BuildContext context) => Expanded(child: Container(
    padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE9E1))),
    child: Column(children: [
      Icon(icon, color: gold, size: 25),
      const SizedBox(height: 8),
      Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: navy)),
    ]),
  ));
}

class DiscussionCard extends StatelessWidget {
  final String title, category, replies, avatar;
  const DiscussionCard({super.key, required this.title, required this.category, required this.replies, required this.avatar});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE9E1))),
    child: Row(children: [
      CircleAvatar(backgroundColor: navy, child: Text(avatar, style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
      const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(category, style: const TextStyle(color: muted, fontSize: 10)),
        const SizedBox(height: 5),
        Text(title, style: const TextStyle(color: navy, fontWeight: FontWeight.w700, fontSize: 13)),
        const SizedBox(height: 6),
        Text(replies, style: const TextStyle(color: muted, fontSize: 10)),
      ])),
      const Icon(Icons.chevron_left, color: muted),
    ]),
  );
}

class ServiceCard extends StatelessWidget {
  final String title, provider, price;
  final IconData icon;
  const ServiceCard({super.key, required this.title, required this.provider, required this.price, required this.icon});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFECE9E1))),
    child: Row(children: [
      Container(width: 45, height: 45, decoration: BoxDecoration(color: gold.withOpacity(.17), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: navy)),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
        const SizedBox(height: 4),
        Text(provider, style: const TextStyle(color: muted, fontSize: 11)),
      ])),
      Text(price, style: const TextStyle(fontSize: 11, color: navy, fontWeight: FontWeight.bold)),
    ]),
  );
}

class ChatsPage extends StatefulWidget {
  const ChatsPage({super.key});
  @override
  State<ChatsPage> createState() => _ChatsPageState();
}

class _ChatsPageState extends State<ChatsPage> {
  late Future<List<Map<String, dynamic>>> _rooms;
  @override
  void initState() { super.initState(); _load(); }
  void _load() { _rooms = ApiService.instance.rooms(); }

  Future<void> _startPrivateChat(BuildContext context) async {
    final controller = TextEditingController();
    final phone = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('شروع گفتگوی خصوصی'),
      content: TextField(controller: controller, keyboardType: TextInputType.phone, maxLength: 11, decoration: const InputDecoration(labelText: 'شماره موبایل عضو گپینو', hintText: '09123456789')),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')), FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('جستجو'))],
    ));
    controller.dispose();
    if (phone == null || phone.isEmpty || !context.mounted) return;
    try {
      final target = await ApiService.instance.findUserByPhone(phone);
      if (!context.mounted) return;
      final conversationId = await ApiService.instance.createConversation(target['id'].toString());
      if (!context.mounted) return;
      Navigator.push(context, MaterialPageRoute(builder: (_) => PrivateChatPage(conversationId: conversationId, title: target['display_name']?.toString().isNotEmpty == true ? target['display_name'].toString() : 'عضو گپینو')));
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('کاربر پیدا نشد یا شروع گفتگو ممکن نیست: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!ApiService.instance.isLoggedIn) {
      return ListView(padding: const EdgeInsets.all(18), children: [
        const BrandHeader(subtitle: 'اتاق‌های گفتگو'), const SizedBox(height: 24),
        const Icon(Icons.lock_outline, size: 48, color: navy), const SizedBox(height: 12),
        const Center(child: Text('برای ورود به گفتگوها ابتدا وارد حساب شو.', style: TextStyle(color: navy))),
        const SizedBox(height: 14),
        FilledButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PhoneLoginPage())).then((_) { if (mounted) setState(_load); }), child: const Text('ورود / ثبت‌نام')),
      ]);
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _rooms,
      builder: (context, snapshot) => ListView(padding: const EdgeInsets.all(18), children: [
        Row(children: [const Expanded(child: BrandHeader(subtitle: 'اتاق‌های گفتگوی واقعی')), IconButton(onPressed: () => setState(_load), icon: const Icon(Icons.refresh))]),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: navy), onPressed: () => _startPrivateChat(context), icon: const Icon(Icons.person_search), label: const Text('شروع گفتگوی خصوصی'))),
        const SizedBox(height: 18),
        if (snapshot.connectionState == ConnectionState.waiting) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
        else if (snapshot.hasError) Text('اتصال به سرور برقرار نشد: ${snapshot.error}', style: const TextStyle(color: Colors.red))
        else if ((snapshot.data ?? []).isEmpty) const Text('هنوز اتاقی ساخته نشده است. پس از راه‌اندازی پایگاه داده، اتاق‌ها اینجا نمایش داده می‌شوند.', style: TextStyle(color: muted, height: 1.8))
        else for (final room in snapshot.data!) Card(
          color: Colors.white, elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17), side: const BorderSide(color: Color(0xFFECE9E1))),
          child: ListTile(
            leading: CircleAvatar(backgroundColor: gold.withOpacity(.2), child: const Icon(Icons.groups_rounded, color: navy)),
            title: Text(room['title']?.toString() ?? 'اتاق گفتگو', style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
            subtitle: Text(room['description']?.toString() ?? 'گفتگوی عمومی', style: const TextStyle(fontSize: 11, color: muted)),
            trailing: const Icon(Icons.chevron_left, color: muted),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomChatPage(roomId: room['id'].toString(), roomName: room['title']?.toString() ?? 'اتاق', description: room['description']?.toString() ?? '', memberCount: 'گفتگوی عمومی'))),
          ),
        ),
      ]),
    );
  }
}

class RoomChatPage extends StatefulWidget {
  final String roomId;
  final String roomName;
  final String description;
  final String memberCount;
  const RoomChatPage({super.key, required this.roomId, required this.roomName, required this.description, required this.memberCount});
  @override
  State<RoomChatPage> createState() => _RoomChatPageState();
}

class _RoomChatPageState extends State<RoomChatPage> {
  final messageController = TextEditingController();
  final scrollController = ScrollController();
  List<Map<String, dynamic>> messages = [];
  Timer? refreshTimer;
  bool sending = false;
  String? error;
  String? myId;

  @override
  void initState() { super.initState(); _refresh(); _loadMe(); refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) => _refresh()); }
  Future<void> _loadMe() async { myId = ApiService.instance.currentUser?['id']?.toString(); try { final user = await ApiService.instance.me(); myId = user['id']?.toString(); } catch (_) {} }
  Future<void> _refresh() async {
    try { final latest = await ApiService.instance.messages(widget.roomId); if (mounted) setState(() { messages = latest.reversed.toList(); error = null; }); }
    catch (e) { if (mounted) setState(() => error = e.toString()); }
  }
  Future<void> sendMessage() async {
    final text = messageController.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    try { await ApiService.instance.sendRoomMessage(widget.roomId, text); messageController.clear(); await _refresh(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال ناموفق بود: $e'))); }
    finally { if (mounted) setState(() => sending = false); }
  }
  @override
  void dispose() { refreshTimer?.cancel(); messageController.dispose(); scrollController.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: cream,
    appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(widget.roomName, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)), Text('گفتگوی عمومی • بروزرسانی خودکار', style: const TextStyle(fontSize: 10, color: muted))]), actions: [IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh))]),
    body: Column(children: [
      if (error != null) Container(width: double.infinity, padding: const EdgeInsets.all(8), color: Colors.orange.shade50, child: Text('ارتباط با سرور: $error', style: const TextStyle(fontSize: 10))),
      Expanded(child: messages.isEmpty ? const Center(child: Text('هنوز پیامی در این اتاق نیست. اولین پیام را بفرست!', style: TextStyle(color: muted))) : ListView.builder(controller: scrollController, padding: const EdgeInsets.all(14), itemCount: messages.length, itemBuilder: (context, index) {
        final m = messages[index]; final mine = m['sender_id']?.toString() == myId;
        final stamp = DateTime.tryParse(m['created_at']?.toString() ?? '')?.toLocal();
        return Align(alignment: mine ? Alignment.centerLeft : Alignment.centerRight, child: Container(constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78), margin: const EdgeInsets.only(bottom: 9), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: mine ? navy : Colors.white, borderRadius: BorderRadius.circular(15), border: mine ? null : Border.all(color: const Color(0xFFECE9E1))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (!mine) Text('عضو گپینو', style: const TextStyle(color: gold, fontSize: 10, fontWeight: FontWeight.bold)), Text(m['body']?.toString() ?? 'پیوست', style: TextStyle(color: mine ? Colors.white : navy, fontSize: 13, height: 1.6)), if (m['status'] == 'pending') const Text('در انتظار ارسال', style: TextStyle(color: gold, fontSize: 9)), if (stamp != null) Text('${stamp.hour.toString().padLeft(2,'0')}:${stamp.minute.toString().padLeft(2,'0')}', style: TextStyle(color: mine ? Colors.white70 : muted, fontSize: 9))])));
      })),
      SafeArea(top: false, child: Container(padding: const EdgeInsets.all(9), color: Colors.white, child: Row(children: [Expanded(child: TextField(controller: messageController, minLines: 1, maxLines: 4, textInputAction: TextInputAction.send, onSubmitted: (_) => sendMessage(), decoration: InputDecoration(hintText: 'پیامت را بنویس...', filled: true, fillColor: cream, border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none)))), const SizedBox(width: 8), IconButton.filled(onPressed: sending ? null : sendMessage, style: IconButton.styleFrom(backgroundColor: navy, foregroundColor: gold), icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send_rounded))]))),
    ]),
  );
}

class PrivateChatPage extends StatefulWidget {
  final String conversationId;
  final String title;
  const PrivateChatPage({super.key, required this.conversationId, required this.title});
  @override
  State<PrivateChatPage> createState() => _PrivateChatPageState();
}

class _PrivateChatPageState extends State<PrivateChatPage> {
  final controller = TextEditingController();
  List<Map<String, dynamic>> messages = [];
  Timer? timer;
  bool sending = false;
  String? myId;
  @override
  void initState() { super.initState(); _load(); timer = Timer.periodic(const Duration(seconds: 5), (_) => _load()); }
  Future<void> _load() async {
    try {
      myId = ApiService.instance.currentUser?['id']?.toString();
      try { final user = await ApiService.instance.me(); myId = user['id']?.toString(); } catch (_) {}
      final latest = await ApiService.instance.conversationMessages(widget.conversationId);
      if (mounted) setState(() { messages = latest.reversed.toList(); });
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('دریافت پیام‌ها ناموفق بود: $e'))); }
  }
  Future<void> _send() async {
    final text = controller.text.trim();
    if (text.isEmpty || sending) return;
    setState(() => sending = true);
    try { await ApiService.instance.sendPrivateMessage(widget.conversationId, text); controller.clear(); await _load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ارسال ناموفق بود: $e'))); }
    finally { if (mounted) setState(() => sending = false); }
  }
  @override
  void dispose() { timer?.cancel(); controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: Column(children: [
      Expanded(child: messages.isEmpty ? const Center(child: Text('هنوز پیامی ارسال نشده است.')) : ListView.builder(padding: const EdgeInsets.all(14), itemCount: messages.length, itemBuilder: (context, index) {
        final m = messages[index]; final mine = m['sender_id']?.toString() == myId;
        return Align(alignment: mine ? Alignment.centerLeft : Alignment.centerRight, child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(12), constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78), decoration: BoxDecoration(color: mine ? navy : Colors.white, borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(m['body']?.toString() ?? '', style: TextStyle(color: mine ? Colors.white : navy, height: 1.6)), if (m['status'] == 'pending') const Text('در انتظار ارسال', style: TextStyle(color: gold, fontSize: 9))])));
      })),
      SafeArea(top: false, child: Container(color: Colors.white, padding: const EdgeInsets.all(9), child: Row(children: [Expanded(child: TextField(controller: controller, minLines: 1, maxLines: 4, decoration: InputDecoration(hintText: 'پیام خصوصی...', filled: true, fillColor: cream, border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide.none)), onSubmitted: (_) => _send())), const SizedBox(width: 8), IconButton.filled(onPressed: sending ? null : _send, icon: const Icon(Icons.send), style: IconButton.styleFrom(backgroundColor: navy, foregroundColor: gold))]))),
    ]),
  );
}

class MarketPage extends StatefulWidget {
  const MarketPage({super.key});
  @override
  State<MarketPage> createState() => _MarketPageState();
}

class _MarketPageState extends State<MarketPage> {
  String query = '';
  final items = const [
    ('تدریس زبان انگلیسی', 'آموزش', 'توافقی', Icons.menu_book_rounded),
    ('طراحی پوستر و بنر', 'طراحی', 'از ۲۵۰ هزار تومان', Icons.design_services_outlined),
    ('تایپ و صفحه‌آرایی', 'خدمات اداری', 'توافقی', Icons.edit_document),
    ('تدریس ریاضی', 'آموزش', 'توافقی', Icons.calculate_outlined),
    ('تعمیرات کامپیوتر', 'فناوری', 'پس از بررسی', Icons.computer_outlined),
  ];
  @override
  Widget build(BuildContext context) {
    final filtered = items.where((e) => e.$1.contains(query) || e.$2.contains(query)).toList();
    return ListView(padding: const EdgeInsets.all(18), children: [
      const BrandHeader(subtitle: 'بازار خدمات و مهارت‌ها'),
      const SizedBox(height: 18),
      TextField(
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
          hintText: 'جستجوی خدمات...',
          prefixIcon: const Icon(Icons.search),
          filled: true, fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: BorderSide.none),
        ),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: navy, padding: const EdgeInsets.symmetric(vertical: 14)),
          onPressed: () => showDialog(context: context, builder: (context) => AlertDialog(
            title: const Text('ثبت خدمت جدید'),
            content: const Text('ثبت آگهی در نسخه نمایشی غیرفعال است. در نسخه متصل به سرور، فرم ثبت خدمت و انتشار آگهی فعال می‌شود.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('متوجه شدم'))],
          )),
          icon: const Icon(Icons.add),
          label: const Text('ثبت خدمت یا مهارت'),
        ),
      ),
      const SizedBox(height: 20),
      const SectionTitle(title: 'خدمات پیشنهادی'),
      const SizedBox(height: 10),
      for (final item in filtered)
        ServiceCard(title: item.$1, provider: item.$2, price: item.$3, icon: item.$4),
      if (filtered.isEmpty) const Padding(padding: EdgeInsets.all(25), child: Center(child: Text('موردی پیدا نشد.'))),
    ]);
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(18), children: [
    const BrandHeader(subtitle: 'حساب کاربری'),
    const SizedBox(height: 25),
    Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(22)),
      child: const Column(children: [
        CircleAvatar(radius: 34, backgroundColor: gold, child: Icon(Icons.person, color: navy, size: 35)),
        SizedBox(height: 10),
        Text('کاربر گپینو', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
        SizedBox(height: 4),
        Text('برای تکمیل پروفایل وارد حساب شو', style: TextStyle(color: Color(0xFFD9DEE6), fontSize: 11)),
      ]),
    ),
    const SizedBox(height: 18),
    Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFECE9E1)),
      ),
      child: ListTile(
        leading: const Icon(Icons.phone_android_rounded, color: navy),
        title: const Text(
          'ورود / ثبت‌نام با شماره موبایل',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        subtitle: const Text(
          'ورود با کد تأیید پیامکی از طریق سرور گپینو',
          style: TextStyle(fontSize: 10, color: muted),
        ),
        trailing: const Icon(Icons.chevron_left, color: muted),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PhoneLoginPage()),
        ),
      ),
    ),
    const SizedBox(height: 8),
    for (final row in [
      (Icons.person_outline, 'ویرایش پروفایل'),
      (Icons.campaign_outlined, 'آگهی‌های من'),
      (Icons.bookmark_border, 'ذخیره‌شده‌ها'),
      (Icons.workspace_premium_outlined, 'اشتراک ویژه'),
      (Icons.support_agent_outlined, 'پشتیبانی'),
      (Icons.info_outline, 'درباره گپینو'),
      (Icons.settings_outlined, 'تنظیمات'),
    ])
      Card(
        color: Colors.white, elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFECE9E1))),
        child: ListTile(
          leading: Icon(row.$1, color: navy),
          title: Text(row.$2, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          trailing: const Icon(Icons.chevron_left, color: muted),
          onTap: () {
            if (row.$2 == 'درباره گپینو') {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const AboutFounderPage()));
            } else {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${row.$2} در نسخه بعدی فعال می‌شود.')));
            }
          },
        ),
      ),
  ]);
}



class AboutFounderPage extends StatelessWidget {
  const AboutFounderPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('درباره سازنده')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [navy, Color(0xFF8F1D2C)], begin: Alignment.topRight, end: Alignment.bottomLeft),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(children: [
            CircleAvatar(
              radius: 43,
              backgroundColor: gold,
              child: ClipOval(child: Image.asset('assets/founder_avatar.jpg', width: 82, height: 82, fit: BoxFit.cover)),
            ),
            const SizedBox(height: 13),
            const Text('Majid Naraghi-Zadeh', textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 19)),
            const SizedBox(height: 5),
            const Text('Founder of Gapino', style: TextStyle(color: gold, fontWeight: FontWeight.w700)),
          ]),
        ),
        const SizedBox(height: 20),
        const Text('درباره من', style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 9),
        const Text(
          'تحصیل‌کرده و پژوهشگر رشته روان‌شناسی و دارای چندین مقاله در زمینه روان‌شناسی؛ '
          'کارشناس توان‌بخشی سازمان بهزیستی؛ دانشجو و مدرس زبان انگلیسی؛ ایده‌پرداز و علاقه‌مند به فناوری هوش مصنوعی (AI)؛ '
          'بنیان‌گذار و طراح گپینو.',
          style: TextStyle(color: navy2, height: 1.9, fontSize: 13),
        ),
        const SizedBox(height: 20),
        const Text('داستان گپینو', style: TextStyle(color: navy, fontSize: 18, fontWeight: FontWeight.w900)),
        const SizedBox(height: 9),
        const Text(
          'گپینو با هدف ایجاد فضایی برای گفت‌وگوی سازنده، ارتباط میان افراد و معرفی مهارت‌ها و خدمات شکل گرفته است. '
          'چشم‌انداز آن، فراهم‌کردن محیطی ساده و قابل‌اعتماد است که گفتگو را به ارتباط و ارتباط را به فرصت تبدیل کند.',
          style: TextStyle(color: navy2, height: 1.9, fontSize: 13),
        ),
        const SizedBox(height: 22),
        Card(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: const BorderSide(color: Color(0xFFECE9E1))),
          child: ListTile(
            leading: const Icon(Icons.email_outlined, color: navy, size: 28),
            title: const Text('ارتباط از طریق ایمیل', style: TextStyle(fontWeight: FontWeight.w800, color: navy)),
            subtitle: const Text('Majidnaraghi1399@gmail.com', textDirection: TextDirection.ltr, style: TextStyle(color: navy2)),
            trailing: IconButton(tooltip: 'کپی ایمیل', icon: const Icon(Icons.copy, color: gold), onPressed: () { Clipboard.setData(const ClipboardData(text: 'Majidnaraghi1399@gmail.com')); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('نشانی ایمیل کپی شد.'))); }),
          ),
        ),
        const SizedBox(height: 8),
        const Text('Founder and Designer of Gapino', textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 11)),
      ],
    ),
  );
}

class PhoneLoginPage extends StatefulWidget {
  const PhoneLoginPage({super.key});
  @override
  State<PhoneLoginPage> createState() => _PhoneLoginPageState();
}

class _PhoneLoginPageState extends State<PhoneLoginPage> {
  final phoneController = TextEditingController();
  final codeController = TextEditingController();
  String? errorText;
  String? debugCode;
  bool codeSent = false;
  bool busy = false;
  @override
  void dispose() { phoneController.dispose(); codeController.dispose(); super.dispose(); }

  Future<void> requestCode() async {
    final phone = phoneController.text.trim().replaceAll(' ', '');
    if (!RegExp(r'^09\d{9}$').hasMatch(phone)) { setState(() => errorText = 'شماره موبایل باید با 09 شروع شود و ۱۱ رقم باشد.'); return; }
    if (!ApiService.instance.configured) { setState(() => errorText = 'نشانی سرور هنوز در نسخه نصب‌شده تنظیم نشده است.'); return; }
    setState(() { busy = true; errorText = null; });
    try { debugCode = await ApiService.instance.requestOtp('+98${phone.substring(1)}'); setState(() => codeSent = true); if (debugCode != null && mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('کد آزمایشی سرور: $debugCode'))); }
    catch (e) { setState(() => errorText = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> verifyCode() async {
    final phone = phoneController.text.trim().replaceAll(' ', '');
    final code = codeController.text.trim();
    if (code.length != 6) { setState(() => errorText = 'کد شش‌رقمی را وارد کن.'); return; }
    setState(() { busy = true; errorText = null; });
    try { await ApiService.instance.verifyOtp('+98${phone.substring(1)}', code); if (mounted) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ورود با موفقیت انجام شد.'))); Navigator.pop(context); } }
    catch (e) { setState(() => errorText = e.toString()); }
    finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('ورود و ثبت‌نام')),
    body: ListView(padding: const EdgeInsets.all(22), children: [
      const SizedBox(height: 24), Container(width: 72, height: 72, alignment: Alignment.center, decoration: BoxDecoration(color: navy, borderRadius: BorderRadius.circular(22)), child: const Icon(Icons.phone_android_rounded, color: gold, size: 36)),
      const SizedBox(height: 24), const Text('به گپینو خوش آمدی', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: navy)),
      const SizedBox(height: 9), const Text('برای ساخت حساب یا ورود، شماره موبایل خود را وارد کن.', style: TextStyle(color: muted, height: 1.8)),
      const SizedBox(height: 28), TextField(controller: phoneController, enabled: !codeSent, keyboardType: TextInputType.phone, maxLength: 11, textDirection: TextDirection.ltr, decoration: InputDecoration(counterText: '', labelText: 'شماره موبایل', hintText: '09123456789', prefixIcon: const Icon(Icons.phone_outlined), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)))),
      if (codeSent) ...[const SizedBox(height: 12), TextField(controller: codeController, keyboardType: TextInputType.number, maxLength: 6, textDirection: TextDirection.ltr, decoration: InputDecoration(counterText: '', labelText: 'کد تأیید پیامکی', prefixIcon: const Icon(Icons.password), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(15))))],
      if (errorText != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(errorText!, style: const TextStyle(color: Colors.red, fontSize: 12))),
      const SizedBox(height: 16), SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 15)), onPressed: busy ? null : (codeSent ? verifyCode : requestCode), child: busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(codeSent ? 'تأیید و ورود' : 'دریافت کد'))),
      if (codeSent) TextButton(onPressed: busy ? null : () => setState(() { codeSent = false; codeController.clear(); }), child: const Text('تغییر شماره موبایل')),
      const SizedBox(height: 18), const Text('برای ارسال پیامک واقعی، سرور باید به سرویس پیامکی متصل و پیکربندی شده باشد.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: muted, height: 1.8)),
    ]),
  );
}
