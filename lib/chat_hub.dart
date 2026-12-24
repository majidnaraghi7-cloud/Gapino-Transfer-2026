import 'dart:async';

import 'package:flutter/material.dart';

import 'api_service.dart';

const _chatGold = Color(0xFFFFD27A);
const _chatPanel = Color(0xFF24171D);
const _chatSurface = Color(0xFF332229);

class ChatHubPage extends StatefulWidget {
  const ChatHubPage({super.key});

  @override
  State<ChatHubPage> createState() => _ChatHubPageState();
}

class _ChatHubPageState extends State<ChatHubPage> {
  final ApiService _api = ApiService.instance;
  bool _loading = true;
  bool _busy = false;
  bool _outboxSyncIssue = false;
  bool _retryingOutbox = false;
  bool _partialLoadIssue = false;
  String? _error;
  List<Map<String, dynamic>> _rooms = [];
  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _groups = [];
  List<Map<String, dynamic>> _chatRequests = [];
  int _freeRequestsRemaining = 6;
  int _chatRequestCoinCost = 0;
  int _section = 0;
  int _loadVersion = 0;
  final TextEditingController _conversationSearch = TextEditingController();
  final TextEditingController _groupSearch = TextEditingController();
  final TextEditingController _roomSearch = TextEditingController();
  final TextEditingController _loginPhone = TextEditingController();
  final TextEditingController _loginCode = TextEditingController();
  bool _otpRequested = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _clearChatForSession({String? message}) {
    setState(() {
      _rooms = [];
      _conversations = [];
      _groups = [];
      _chatRequests = [];
      _outboxSyncIssue = false;
      _loading = false;
      _error = message;
    });
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    setState(() {
      _loading = true;
      _error = null;
      _partialLoadIssue = false;
    });
    String? ownerId;
    try {
      await _api.restore();
      if (!mounted || version != _loadVersion) return;
      if (!_api.isLoggedIn) {
        _clearChatForSession();
        return;
      }
      ownerId = _api.currentUser?['id']?.toString();
      if (ownerId == null || ownerId.isEmpty) {
        setState(() { _loading = false; _error = 'حساب کاربری معتبر نیست؛ دوباره وارد شوید.'; });
        return;
      }

      // Independent sections load concurrently. A failure in one endpoint
      // must not hide conversations, rooms, or groups returned by the others.
      final results = await Future.wait<Object?>([
        _api.rooms().then<Object?>((value) => value).catchError((_) => null),
        _api.conversations().then<Object?>((value) => value).catchError((_) => null),
        _api.groups().then<Object?>((value) => value).catchError((_) => null),
        _api.chatRequests().then<Object?>((value) => value).catchError((_) => null),
      ]);
      if (!mounted || version != _loadVersion) return;
      if (ownerId != _api.currentUser?['id']?.toString()) {
        _clearChatForSession(message: 'حساب کاربری تغییر کرده است؛ گفتگوها را دوباره بارگذاری کنید.');
        return;
      }
      if (results.every((value) => value == null)) {
        throw Exception('اطلاعات پیام‌رسان دریافت نشد؛ اتصال را بررسی و دوباره تلاش کن.');
      }
      final requestData = results[3] as Map<String, dynamic>?;
      setState(() {
        _rooms = (results[0] as List<Map<String, dynamic>>?) ?? [];
        _conversations = (results[1] as List<Map<String, dynamic>>?) ?? [];
        _groups = (results[2] as List<Map<String, dynamic>>?) ?? [];
        _chatRequests = List<Map<String, dynamic>>.from(requestData?['requests'] ?? []);
        _freeRequestsRemaining = int.tryParse(requestData?['free_requests_remaining']?.toString() ?? '6') ?? 6;
        _chatRequestCoinCost = int.tryParse(requestData?['coin_cost']?.toString() ?? '0') ?? 0;
        _partialLoadIssue = results.any((value) => value == null);
        _outboxSyncIssue = _api.hasPendingOutboxSyncIssue;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      if (ownerId != null &&
          (ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn)) {
        _clearChatForSession(message: 'حساب کاربری تغییر کرده است؛ گفتگوها را دوباره بارگذاری کنید.');
        return;
      }
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _outboxSyncIssue = _api.hasPendingOutboxSyncIssue;
        _loading = false;
      });
    }
  }

  Future<void> _retryOutboxSync() async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (_retryingOutbox || ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    setState(() => _retryingOutbox = true);
    try {
      await _api.flushOutbox();
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      final hasIssue = _api.hasPendingOutboxSyncIssue;
      setState(() => _outboxSyncIssue = hasIssue);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(hasIssue
            ? 'همگام‌سازی هنوز کامل نشده است؛ پیام‌های در صف حفظ شده‌اند.'
            : 'تلاش برای همگام‌سازی پیام‌ها انجام شد.'),
      ));
    } finally {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) {
        setState(() => _retryingOutbox = false);
      }
    }
  }

  Future<void> _requestLoginCode() async {
    final phone = _loginPhone.text.trim();
    if (phone.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await _api.requestOtp(phone);
      if (!mounted) return;
      setState(() {
        _otpRequested = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('در صورت معتبر بودن شماره، کد ورود برای شما ارسال می‌شود.')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyLoginCode() async {
    final phone = _loginPhone.text.trim();
    final code = _loginCode.text.trim();
    if (phone.isEmpty || code.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await _api.verifyOtp(phone, code);
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _loginPrompt() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_person_rounded, color: _chatGold, size: 52),
            const SizedBox(height: 14),
            const Text('ورود امن به گفتگوها',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            const Text('برای شروع گفتگو، شماره موبایلت را وارد کن تا کد یک‌بارمصرف دریافت کنی.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, height: 1.8)),
            const SizedBox(height: 18),
            TextField(
              controller: _loginPhone,
              keyboardType: TextInputType.phone,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'شماره موبایل', hintText: '09xxxxxxxxx'),
            ),
            if (_otpRequested) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _loginCode,
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'کد یک‌بارمصرف'),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : (_otpRequested ? _verifyLoginCode : _requestLoginCode),
                child: Text(_busy ? 'لطفاً صبر کن...' : (_otpRequested ? 'تأیید و ورود' : 'دریافت کد ورود')),
              ),
            ),
            if (_otpRequested)
              TextButton(
                onPressed: _busy ? null : () => setState(() {
                  _otpRequested = false;
                  _loginCode.clear();
                }),
                child: const Text('تغییر شماره موبایل'),
              ),
          ],
        ),
      ),
    ),
  );

  Future<void> _startPrivateChat() async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn || _busy) return;
    final phone = TextEditingController();
    final selectedPhone = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _chatPanel,
        title: const Text('گفتگوی خصوصی جدید'),
        content: TextField(
          controller: phone,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: 'شماره موبایل کاربر',
            hintText: '09xxxxxxxxx',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, phone.text.trim()),
            child: const Text('ادامه'),
          ),
        ],
      ),
    );
    phone.dispose();
    if (selectedPhone == null || selectedPhone.isEmpty || !mounted ||
        ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;

    setState(() => _busy = true);
    try {
      final user = await _api.findUserByPhone(selectedPhone);
      if (!mounted || ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;
      final id = user['id']?.toString();
      if (id == null || id.isEmpty) throw Exception('شناسه کاربر معتبر نیست.');
      final result = await _api.createChatRequest(id);
      if (!mounted || ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;
      await _load();
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      final conversationId = result['conversation_id']?.toString();
      if (conversationId != null && conversationId.isNotEmpty) {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => ChatThreadPage(
          destinationId: conversationId,
          title: (user['display_name'] ?? 'گفتگوی خصوصی').toString(),
          isRoom: false,
        )));
        await _load();
      } else {
        final charged = int.tryParse(result['coins_charged']?.toString() ?? '0') ?? 0;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          result['duplicate'] == true ? 'درخواست قبلی شما هنوز در انتظار پاسخ است.' :
          charged > 0 ? 'درخواست ارسال شد؛ $charged سکه مصرف شد.' : 'درخواست گفتگو ارسال شد؛ پس از پذیرش، چت فعال می‌شود.'
        )));
      }
    } catch (e) {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _createGroup() async {
    final title = TextEditingController();
    final description = TextEditingController();
    final values = await showDialog<List<String>>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: _chatPanel,
        title: const Text('ساخت گروه جدید'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: title, maxLength: 100, decoration: const InputDecoration(labelText: 'نام گروه')),
            const SizedBox(height: 8),
            TextField(controller: description, maxLength: 500, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات گروه')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(context, [title.text.trim(), description.text.trim()]), child: const Text('ایجاد گروه')),
        ],
      ),
    );
    title.dispose();
    description.dispose();
    if (values == null || values[0].isEmpty || !mounted) return;
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    setState(() => _busy = true);
    try {
      final id = await _api.createGroup(values[0], values[1]);
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      await _load();
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      setState(() => _section = 2);
      await Navigator.push(context, MaterialPageRoute(
        builder: (_) => ChatThreadPage(destinationId: id, title: values[0], isRoom: true, canManageGroup: true, isGroup: true, currentUserRole: 'owner'),
      ));
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) await _load();
    } catch (e) {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showGroupInvitations() async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    try {
      final invitations = await _api.groupInvitations();
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      if (invitations.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('دعوت در انتظار پاسخی وجود ندارد.')));
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _chatPanel,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (sheetContext) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .62,
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('دعوت‌های گروهی', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                ),
                Expanded(
                  child: ListView.separated(
                    itemCount: invitations.length,
                    separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                    itemBuilder: (context, index) {
                      final invitation = invitations[index];
                      final invitationId = invitation['id'].toString();
                      return ListTile(
                        title: Text((invitation['group_title'] ?? 'گروه گپینو').toString()),
                        subtitle: Text('دعوت از طرف ${(invitation['inviter_name'] ?? 'کاربر گپینو').toString()}'),
                        trailing: Wrap(
                          spacing: 4,
                          children: [
                            IconButton(
                              tooltip: 'رد دعوت',
                              onPressed: () async {
                                if (ownerId != _api.currentUser?['id']?.toString()) return;
                                try {
                                  await _api.respondGroupInvitation(invitationId, accept: false);
                                  if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
                                  Navigator.pop(sheetContext);
                                  await _load();
                                } catch (e) {
                                  if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
                                }
                              },
                              icon: const Icon(Icons.close_rounded, color: Colors.white54),
                            ),
                            IconButton(
                              tooltip: 'پذیرش دعوت',
                              onPressed: () async {
                                if (ownerId != _api.currentUser?['id']?.toString()) return;
                                try {
                                  await _api.respondGroupInvitation(invitationId, accept: true);
                                  if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
                                  Navigator.pop(sheetContext);
                                  await _load();
                                  if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('با موفقیت به گروه پیوستی.')));
                                } catch (e) {
                                  if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
                                }
                              },
                              icon: const Icon(Icons.check_circle_rounded, color: _chatGold),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Widget _groupList() {
    final query = _groupSearch.text.trim().toLowerCase();
    final filteredGroups = _groups.where((group) {
      final title = (group['title'] ?? '').toString().toLowerCase();
      final description = (group['description'] ?? '').toString().toLowerCase();
      return query.isEmpty || title.contains(query) || description.contains(query);
    }).toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : _createGroup,
                icon: const Icon(Icons.group_add_rounded),
                label: const Text('ساخت گروه'),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _busy ? null : _showGroupInvitations,
                icon: const Icon(Icons.mail_outline_rounded),
                label: const Text('دعوت‌ها'),
              ),
            ],
          ),
        ),
        if (_groups.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _groupSearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'جستجو در گروه‌ها',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _groupSearch.text.isEmpty ? null : IconButton(
                  tooltip: 'پاک کردن جستجو',
                  onPressed: () { _groupSearch.clear(); setState(() {}); },
                  icon: const Icon(Icons.close_rounded),
                ),
                filled: true,
                fillColor: _chatSurface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ),
        Expanded(
          child: _groups.isEmpty
              ? _empty(icon: Icons.groups_2_outlined, title: 'هنوز عضو گروهی نیستی', body: 'می‌توانی اولین گروه خودت را بسازی و بعداً اعضا را دعوت کنی.')
              : filteredGroups.isEmpty
                  ? _empty(icon: Icons.search_off_rounded, title: 'گروهی پیدا نشد', body: 'عبارت جستجو را تغییر بده یا پاک کن.')
                  : ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  itemCount: filteredGroups.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                  itemBuilder: (context, index) {
                    final group = filteredGroups[index];
                    final title = (group['title'] ?? 'گروه گپینو').toString();
                    return ListTile(
                      leading: const CircleAvatar(backgroundColor: Color(0xFF263B49), child: Icon(Icons.groups_rounded, color: Color(0xFF79D7E8))),
                      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${group['member_count'] ?? 1} عضو • ${group['role'] == 'owner' ? 'سازنده گروه' : 'عضو گروه'}'),
                          if (group['role'] == 'owner')
                            Text(
                              group['benefit_status'] == 'eligible'
                                  ? 'شرایط مزیت Gold برقرار است • ${group['active_member_count'] ?? 0}/100 عضو فعال'
                                  : group['benefit_status'] == 'grace'
                                      ? 'مهلت ۱۴روزه حفظ شرایط • ${group['active_member_count'] ?? 0}/100 عضو فعال'
                                      : 'برای احراز مزیت: ${group['active_member_count'] ?? 0}/100 عضو فعال و اشتراک Gold',
                              style: TextStyle(
                                color: group['benefit_status'] == 'free' ? const Color(0xFF2E9D72) : _chatGold,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      trailing: const Icon(Icons.chevron_left_rounded, color: _chatGold),
                      onTap: () => Navigator.push(context, MaterialPageRoute(
                        builder: (_) => ChatThreadPage(destinationId: group['id'].toString(), title: title, isRoom: true, canManageGroup: ['owner', 'admin'].contains(group['role']), isGroup: true, currentUserRole: (group['role'] ?? 'member').toString()), 
                      )).then((_) => _load()),
                    );
                  },
                ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _loginPhone.dispose();
    _loginCode.dispose();
    _conversationSearch.dispose();
    _groupSearch.dispose();
    _roomSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_api.configured) {
      return _notice(
        icon: Icons.cloud_off_rounded,
        title: 'اتصال پیام‌رسان آماده نیست',
        body: 'برای فعال‌شدن گفتگوها، نشانی امن سرور گپینو باید تنظیم شود.',
      );
    }
    if (!_api.isLoggedIn && !_loading) return _loginPrompt();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ارتباط در گپینو',
                        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                    SizedBox(height: 4),
                    Text('گفتگوی خصوصی، عمومی و گروهی',
                        style: TextStyle(color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ),
              IconButton.filledTonal(
                onPressed: _busy ? null : _startPrivateChat,
                icon: const Icon(Icons.edit_outlined),
                tooltip: 'گفتگوی جدید',
              ),
            ],
          ),
        ),
        if (_partialLoadIssue)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orangeAccent.withValues(alpha: .22)),
            ),
            child: Row(children: [
              const Icon(Icons.info_outline_rounded, color: Colors.orangeAccent, size: 18),
              const SizedBox(width: 8),
              const Expanded(child: Text('بخشی از اطلاعات گفتگو دریافت نشد؛ قسمت‌های در دسترس همچنان فعال‌اند.', style: TextStyle(color: Colors.orangeAccent, fontSize: 11))),
              IconButton(
                tooltip: 'تلاش دوباره',
                visualDensity: VisualDensity.compact,
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.orangeAccent, size: 19),
              ),
            ]),
          ),
        if (_outboxSyncIssue)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF5A3B20).withOpacity(0.35),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _chatGold.withOpacity(0.45)),
            ),
            child: Row(
              children: [
                const Icon(Icons.sync_problem_rounded, color: _chatGold, size: 18),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'همگام‌سازی بعضی پیام‌های در انتظار کامل نشد؛ اتصال را بررسی و دوباره تلاش کن.',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ),
                IconButton(
                  tooltip: 'تلاش دوباره برای ارسال پیام‌های در صف',
                  visualDensity: VisualDensity.compact,
                  onPressed: _retryingOutbox ? null : _retryOutboxSync,
                  icon: _retryingOutbox
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: _chatGold))
                      : const Icon(Icons.refresh_rounded, color: _chatGold, size: 19),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('خصوصی'), icon: Icon(Icons.person_outline_rounded)),
              ButtonSegment(value: 1, label: Text('عمومی'), icon: Icon(Icons.forum_outlined)),
              ButtonSegment(value: 2, label: Text('گروه‌ها'), icon: Icon(Icons.groups_outlined)),
            ],
            selected: {_section},
            onSelectionChanged: (v) => setState(() => _section = v.first),
            showSelectedIcon: false,
          ),
        ),
        const SizedBox(height: 8),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _errorState()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: _section == 0 ? _privateList() : (_section == 1 ? _roomList() : _groupList()),
                    ),
        ),
      ],
    );
  }

  Future<void> _respondToChatRequest(Map<String,dynamic> request, String decision) async {
    if (_busy) return;
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    setState(()=>_busy=true);
    try {
      final result=await _api.respondChatRequest(request['id'].toString(),decision);
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      await _load();
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      final conversationId=result['conversation_id']?.toString();
      if(decision=='accepted' && conversationId!=null) {
        final title=(request['peer_name']??'گفتگوی خصوصی').toString();
        await Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatThreadPage(
          destinationId:conversationId,title:title,isRoom:false,
        )));
        if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
        await _load();
      }
    } catch(e) {
      if(mounted && ownerId == _api.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));
      }
    } finally { if(mounted) setState(()=>_busy=false); }
  }

  Future<void> _cancelChatRequest(Map<String,dynamic> request) async {
    if (_busy) return;
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    final charged=int.tryParse(request['coins_charged']?.toString()??'0')??0;
    final confirmed=await showDialog<bool>(
      context:context,
      builder:(context)=>AlertDialog(
        title:const Text('لغو درخواست گفتگو'),
        content:Text(charged>0
          ? 'درخواست لغو می‌شود؛ $charged سکه مصرف‌شده به‌صورت خودکار بازگردانده نمی‌شود. ادامه می‌دهی؟'
          : 'درخواست در انتظار پاسخ لغو شود؟'),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('انصراف')),
          FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('لغو درخواست')),
        ],
      ),
    );
    if(confirmed!=true || !mounted ||
        ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;
    setState(()=>_busy=true);
    try {
      await _api.cancelChatRequest(request['id'].toString());
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      await _load();
      if(mounted && ownerId == _api.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content:Text('درخواست گفتگو لغو شد.')),
        );
      }
    } catch(e) {
      if(mounted && ownerId == _api.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))),
        );
      }
    } finally { if(mounted) setState(()=>_busy=false); }
  }

  Widget _requestCard(Map<String,dynamic> request) {
    final received=request['direction']=='received';
    final status=request['status'].toString();
    final title=(request['peer_name']??'کاربر گپینو').toString();
    final pending=status=='pending';
    return Card(
      color:_chatPanel, margin:const EdgeInsets.symmetric(horizontal:14,vertical:5),
      child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[
          CircleAvatar(backgroundColor:const Color(0xFF37304F),foregroundColor:_chatGold,child:Text(title.isNotEmpty?title.characters.first:'گ')),
          const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(title,style:const TextStyle(fontWeight:FontWeight.bold)),
            Text(received?'درخواست گفتگوی دریافتی':'درخواست ارسال‌شده',style:const TextStyle(color:Colors.white54,fontSize:11)),
          ])),
          Text(status=='pending'?'در انتظار':status=='accepted'?'پذیرفته‌شده':status=='declined'?'ردشده':'لغوشده',
            style:const TextStyle(color:_chatGold,fontSize:11)),
        ]),
        if(received && pending) Align(alignment:Alignment.centerLeft,child:Wrap(spacing:8,children:[
          TextButton(onPressed:_busy?null:()=>_respondToChatRequest(request,'declined'),child:const Text('رد درخواست')),
          FilledButton(onPressed:_busy?null:()=>_respondToChatRequest(request,'accepted'),child:const Text('پذیرش و شروع گفتگو')),
        ])),
        if(!received && pending) Padding(padding:const EdgeInsets.only(top:8),child:Wrap(
          alignment:WrapAlignment.end,
          crossAxisAlignment:WrapCrossAlignment.center,
          spacing:8,
          children:[
            const Text('با پذیرش مخاطب، گفتگوی خصوصی فعال می‌شود.',style:TextStyle(color:Colors.white54,fontSize:11)),
            TextButton(
              onPressed:_busy?null:()=>_cancelChatRequest(request),
              child:const Text('لغو درخواست'),
            ),
          ],
        )),
        if(status=='accepted' && request['conversation_id']!=null) Align(alignment:Alignment.centerLeft,child:TextButton(
          onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>ChatThreadPage(
            destinationId:request['conversation_id'].toString(),title:title,isRoom:false,
          ))).then((_)=>_load()),
          child:const Text('بازکردن گفتگو'),
        )),
      ])),
    );
  }

  Widget _privateList() {
    final requests=_chatRequests;
    final pendingReceived=requests.where((r)=>r['direction']=='received'&&r['status']=='pending').toList();
    final otherRequests=requests.where((r)=>!(r['direction']=='received'&&r['status']=='pending')).toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      children: [
        Card(color:_chatPanel,margin:const EdgeInsets.symmetric(horizontal:6,vertical:5),child:Padding(
          padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('درخواست‌های گفتگوی خصوصی',style:TextStyle(color:_chatGold,fontWeight:FontWeight.bold)),
            const SizedBox(height:5),
            Text('درخواست رایگان باقی‌مانده امروز: $_freeRequestsRemaining از ۶',style:const TextStyle(color:Colors.white70,fontSize:12)),
            if(_freeRequestsRemaining==0) Text(_chatRequestCoinCost>0?'هزینه هر درخواست اضافه: $_chatRequestCoinCost سکه':'هزینه درخواست اضافه هنوز توسط مدیر تنظیم نشده است.',
              style:const TextStyle(color:Colors.orangeAccent,fontSize:11)),
          ]),
        )),
        if (_conversations.isEmpty && requests.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 30, 18, 22),
            child: Column(
              children: [
                const Icon(Icons.forum_outlined, size: 38, color: _chatGold),
                const SizedBox(height: 10),
                const Text(
                  'هنوز گفتگوی خصوصی یا درخواست دریافتی نداری.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, height: 1.6),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _startPrivateChat,
                  icon: const Icon(Icons.add_comment_outlined, size: 18),
                  label: const Text('شروع گفتگوی جدید'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _chatGold,
                    foregroundColor: Colors.black,
                  ),
                ),
              ],
            ),
          ),
        ...pendingReceived.map(_requestCard),
        if(otherRequests.isNotEmpty) Padding(padding:const EdgeInsets.fromLTRB(12,12,12,4),child:Text('سوابق درخواست‌ها',style:TextStyle(color:_chatGold,fontWeight:FontWeight.bold))),
        ...otherRequests.map(_requestCard),
        if (_conversations.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 14, 12, 8),
            child: Text('گفتگوهای فعال', style: TextStyle(color: _chatGold, fontWeight: FontWeight.bold)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TextField(
              controller: _conversationSearch,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'جستجو در نام یا آخرین پیام',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _conversationSearch.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'پاک کردن جستجو',
                        onPressed: () {
                          _conversationSearch.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                fillColor: _chatSurface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          ..._conversations.where((item) {
            final query = _conversationSearch.text.trim().toLowerCase();
            if (query.isEmpty) return true;
            final name = (item['display_name'] ?? '').toString().toLowerCase();
            final preview = (item['last_message'] ?? '').toString().toLowerCase();
            return name.contains(query) || preview.contains(query);
          }).map((item) {
            final title = (item['display_name'] ?? 'کاربر گپینو').toString();
            return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          leading: CircleAvatar(
            backgroundColor: const Color(0xFF4A252D),
            foregroundColor: _chatGold,
            child: Text(title.isNotEmpty ? title.characters.first : 'گ'),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
            (item['last_message'] ?? 'شروع گفتگو').toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_left_rounded, color: _chatGold),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatThreadPage(
                destinationId: item['conversation_id'].toString(),
                title: title,
                isRoom: false,
              ),
            ),
          ).then((_) => _load()),
        );
            );
          }),
          if (_conversations.every((item) {
            final query = _conversationSearch.text.trim().toLowerCase();
            final name = (item['display_name'] ?? '').toString().toLowerCase();
            final preview = (item['last_message'] ?? '').toString().toLowerCase();
            return query.isNotEmpty && (name.contains(query) || preview.contains(query));
          }) && _conversationSearch.text.trim().isNotEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'گفتگویی با این عبارت پیدا نشد.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70),
              ),
            ),
        ],
      ],
    );
  }

  Widget _roomList() {
    final query = _roomSearch.text.trim().toLowerCase();
    final filteredRooms = _rooms.where((room) {
      final title = (room['title'] ?? '').toString().toLowerCase();
      final description = (room['description'] ?? '').toString().toLowerCase();
      return query.isEmpty || title.contains(query) || description.contains(query);
    }).toList();
    if (_rooms.isEmpty) {
      return _empty(
        icon: Icons.public_off_rounded,
        title: 'اتاق عمومی فعالی نیست',
        body: 'برای دیدن اتاق‌های گفتگو، صفحه را دوباره بارگذاری کن.',
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
          child: TextField(
            controller: _roomSearch,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'جستجو در اتاق‌های عمومی',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _roomSearch.text.isEmpty ? null : IconButton(
                tooltip: 'پاک کردن جستجو',
                onPressed: () { _roomSearch.clear(); setState(() {}); },
                icon: const Icon(Icons.close_rounded),
              ),
              filled: true,
              fillColor: _chatSurface,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: filteredRooms.isEmpty
              ? _empty(icon: Icons.search_off_rounded, title: 'اتاقی پیدا نشد', body: 'عبارت جستجو را تغییر بده یا پاک کن.')
              : ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
      itemCount: filteredRooms.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
      itemBuilder: (context, index) {
        final room = filteredRooms[index];
        final title = room['title'].toString();
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          leading: const CircleAvatar(
            backgroundColor: Color(0xFF263B49),
            child: Icon(Icons.forum_rounded, color: Color(0xFF79D7E8)),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text(
            (room['description'] ?? 'اتاق گفتگوی عمومی').toString(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: const Icon(Icons.chevron_left_rounded, color: _chatGold),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ChatThreadPage(
                destinationId: room['id'].toString(),
                title: title,
                isRoom: true,
              ),
            ),
          ).then((_) => _load()),
        );
      },
    ),
        ),
      ],
    );
  }

  Widget _errorState() => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(28),
        children: [
          const Icon(Icons.cloud_off_rounded, size: 44, color: Colors.orangeAccent),
          const SizedBox(height: 12),
          Text(_error!, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Center(child: OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('تلاش دوباره'))),
        ],
      );

  Widget _notice({required IconData icon, required String title, required String body}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: _chatGold),
              const SizedBox(height: 14),
              Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(body, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.8)),
            ],
          ),
        ),
      );

  Widget _empty({required IconData icon, required String title, required String body}) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 65),
        children: [
          Icon(icon, size: 42, color: _chatGold),
          const SizedBox(height: 14),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
          const SizedBox(height: 7),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.8)),
        ],
      );
}

class ChatThreadPage extends StatefulWidget {
  const ChatThreadPage({
    super.key,
    required this.destinationId,
    required this.title,
    required this.isRoom,
    this.canManageGroup = false,
    this.isGroup = false,
    this.currentUserRole = 'member',
  });

  final String destinationId;
  final String title;
  final bool isRoom;
  final bool canManageGroup;
  final bool isGroup;
  final String currentUserRole;

  @override
  State<ChatThreadPage> createState() => _ChatThreadPageState();
}

class _ChatThreadPageState extends State<ChatThreadPage> {
  final ApiService _api = ApiService.instance;
  final TextEditingController _message = TextEditingController();
  final ScrollController _scroll = ScrollController();
  Timer? _poll;
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _sending = false;
  bool _refreshing = false;
  String? _itemsOwnerId;
  String? _error;
  Map<String, dynamic>? _replyingTo;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) => _refresh(silent: true));
  }

  Future<void> _refresh({bool silent = false}) async {
    if (_refreshing) return;
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) {
      if (!mounted) return;
      setState(() {
        _items = [];
        _itemsOwnerId = null;
        _loading = false;
        _error = 'برای مشاهده گفتگوها ابتدا وارد حساب کاربری شوید.';
      });
      return;
    }
    if (_itemsOwnerId != ownerId) {
      setState(() {
        _items = [];
        _itemsOwnerId = ownerId;
        _loading = true;
        _error = null;
      });
    }
    _refreshing = true;
    try {
      final items = widget.isRoom
          ? await _api.messages(widget.destinationId)
          : await _api.conversationMessages(widget.destinationId);
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      setState(() {
        _items = items;
        _itemsOwnerId = ownerId;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      setState(() {
        _loading = false;
        if (!silent) _error = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      _refreshing = false;
      // If the session changed during the request, immediately fetch for the
      // newly active account instead of waiting for the next polling tick.
      final activeOwnerId = _api.currentUser?['id']?.toString();
      if (mounted && activeOwnerId != ownerId) {
        scheduleMicrotask(() => _refresh(silent: true));
      }
    }
  }

  Future<void> _send() async {
    final value = _message.text.trim();
    final ownerId = _api.currentUser?['id']?.toString();
    if (value.isEmpty || _sending || ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    setState(() => _sending = true);
    _message.clear();
    try {
      if (widget.isRoom) {
        await _api.sendRoomMessage(widget.destinationId, value, replyTo: _replyingTo?['id']?.toString());
      } else {
        await _api.sendPrivateMessage(widget.destinationId, value, replyTo: _replyingTo?['id']?.toString());
      }
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      setState(() => _replyingTo = null);
      await _refresh();
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      if (_scroll.hasClients) {
        await _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      if (!mounted || ownerId != _api.currentUser?['id']?.toString()) return;
      // Restore the failed send only if the user has not started composing
      // a newer message while the request was in flight.
      if (_message.text.trim().isEmpty) {
        _message.text = value;
        _message.selection = TextSelection.collapsed(offset: _message.text.length);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _showMessageActions(Map<String, dynamic> item, bool mine) async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !_api.isLoggedIn) return;
    final messageId = item['id']?.toString() ?? '';
    final senderId = item['sender_id']?.toString() ?? '';
    if (messageId.isEmpty || item['status'] == 'pending') return;
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: _chatPanel,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if ((item['body'] ?? '').toString().isNotEmpty)
              ListTile(leading: const Icon(Icons.reply_rounded), title: const Text('پاسخ به پیام'), onTap: () => Navigator.pop(sheetContext, 'reply')),
            if (mine && item['deleted_at'] == null) ...[
              ListTile(leading: const Icon(Icons.edit_rounded), title: const Text('ویرایش پیام'), onTap: () => Navigator.pop(sheetContext, 'edit')),
              ListTile(leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent), title: const Text('حذف پیام'), onTap: () => Navigator.pop(sheetContext, 'delete')),
            ],
            if (!mine) ...[
              ListTile(leading: const Icon(Icons.flag_outlined), title: const Text('گزارش پیام'), onTap: () => Navigator.pop(sheetContext, 'report')),
              if (!widget.isRoom)
                ListTile(leading: const Icon(Icons.block_rounded, color: Colors.redAccent), title: const Text('مسدودسازی کاربر'), onTap: () => Navigator.pop(sheetContext, 'block')),
            ],
          ],
        ),
      ),
    );
    if (action == null || !mounted || ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;
    try {
      if (action == 'reply') {
        setState(() => _replyingTo = item);
        return;
      }
      if (action == 'edit') {
        final controller = TextEditingController(text: (item['body'] ?? '').toString());
        final updated = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _chatPanel,
            title: const Text('ویرایش پیام'),
            content: TextField(controller: controller, autofocus: true, maxLines: 5, maxLength: 5000),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, controller.text.trim()), child: const Text('ذخیره')),
            ],
          ),
        );
        controller.dispose();
        if (updated == null || updated.isEmpty || !mounted || ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;
        await _api.editMessage(messageId, updated);
        await _refresh();
      } else if (action == 'delete') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _chatPanel,
            title: const Text('حذف پیام'),
            content: const Text('این پیام برای همه به‌صورت «پیام حذف شده است» نمایش داده می‌شود. ادامه می‌دهی؟'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('حذف')),
            ],
          ),
        );
        if (confirmed == true && mounted && ownerId == _api.currentUser?['id']?.toString() && _api.isLoggedIn) { await _api.deleteMessage(messageId); if (ownerId == _api.currentUser?['id']?.toString()) await _refresh(); }
      } else if (action == 'report') {
        final reasonController = TextEditingController();
        final reason = await showDialog<String>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _chatPanel,
            title: const Text('گزارش پیام'),
            content: TextField(controller: reasonController, autofocus: true, maxLines: 3, maxLength: 500, decoration: const InputDecoration(hintText: 'علت گزارش را بنویسید')),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, reasonController.text.trim()), child: const Text('ارسال گزارش')),
            ],
          ),
        );
        reasonController.dispose();
        if (reason == null || reason.isEmpty || !mounted || ownerId != _api.currentUser?['id']?.toString() || !_api.isLoggedIn) return;
        await _api.reportMessage(messageId: messageId, reason: reason);
        if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('گزارش برای بررسی ارسال شد.')));
      } else if (action == 'block' && senderId.isNotEmpty) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            backgroundColor: _chatPanel,
            title: const Text('مسدودسازی کاربر'),
            content: const Text('این کاربر دیگر نمی‌تواند با شما گفتگوی خصوصی داشته باشد. ادامه می‌دهی؟'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('مسدود کن')),
            ],
          ),
        );
        if (confirmed == true && mounted && ownerId == _api.currentUser?['id']?.toString() && _api.isLoggedIn) {
          await _api.blockUser(senderId);
          if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('کاربر مسدود شد.')));
        }
      }
    } catch (e) {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _showGroupMembers() async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (!_api.isLoggedIn || ownerId == null || ownerId.isEmpty) return;
    try {
      final members = await _api.groupMembers(widget.destinationId);
      if (!mounted || !_api.isLoggedIn || ownerId != _api.currentUser?['id']?.toString()) return;
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: _chatPanel,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * .58,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(8)))),
                  const SizedBox(height: 18),
                  Row(children: [
                    const Icon(Icons.groups_rounded, color: _chatGold, size: 25),
                    const SizedBox(width: 9),
                    Expanded(child: Text('اعضای ${widget.title}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900))),
                    Text('${members.length} نفر', style: const TextStyle(color: _chatGold, fontWeight: FontWeight.w800)),
                  ]),
                  const SizedBox(height: 12),
                  const Divider(color: Colors.white12),
                  Expanded(
                    child: members.isEmpty
                        ? const Center(child: Text('عضوی برای نمایش وجود ندارد.'))
                        : ListView.separated(
                            itemCount: members.length,
                            separatorBuilder: (_, __) => const Divider(color: Colors.white10, height: 1),
                            itemBuilder: (context, index) {
                              final member = members[index];
                              final name = (member['display_name'] ?? 'کاربر گپینو').toString();
                              final role = member['role']?.toString() ?? 'member';
                              final roleLabel = role == 'owner' ? 'سازنده گروه' : (role == 'admin' ? 'مدیر' : 'عضو');
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: const Color(0xFF37304F),
                                  foregroundColor: _chatGold,
                                  child: Text(name.isNotEmpty ? name.characters.first : 'گ'),
                                ),
                                title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                subtitle: Text(roleLabel, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (role == 'owner')
                                      const Icon(Icons.workspace_premium_rounded, color: _chatGold),
                                    if ((widget.currentUserRole == 'owner' && role != 'owner') ||
                                        (widget.currentUserRole == 'admin' && role == 'member'))
                                      PopupMenuButton<String>(
                                        tooltip: 'مدیریت عضو',
                                        onSelected: (action) => _handleMemberAction(
                                          action: action, member: member, sheetContext: context),
                                        itemBuilder: (_) => [
                                          if (widget.currentUserRole == 'owner' && role == 'member')
                                            const PopupMenuItem(value: 'make_admin', child: Text('ارتقا به مدیر')),
                                          if (widget.currentUserRole == 'owner' && role == 'admin')
                                            const PopupMenuItem(value: 'make_member', child: Text('لغو مدیریت')),
                                          if (widget.currentUserRole == 'owner')
                                            const PopupMenuItem(value: 'transfer', child: Text('انتقال مالکیت')),
                                          const PopupMenuItem(value: 'remove', child: Text('حذف از گروه')),
                                        ],
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))));
    }
  }

  Future<void> _handleMemberAction({
    required String action,
    required Map<String, dynamic> member,
    required BuildContext sheetContext,
  }) async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (!_api.isLoggedIn || ownerId == null || ownerId.isEmpty) return;
    final userId = member['user_id']?.toString() ?? '';
    if (userId.isEmpty) return;
    final name = (member['display_name'] ?? 'این عضو').toString();
    final labels = {
      'make_admin': 'این عضو به مدیر گروه ارتقا یابد؟',
      'make_member': 'دسترسی مدیریتی این عضو لغو شود؟',
      'transfer': 'مالکیت گروه به «$name» منتقل شود؟ شما پس از انتقال مدیر خواهید بود.',
      'remove': '«$name» از گروه حذف شود؟',
    };
    final confirmed = await showDialog<bool>(
      context: this.context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _chatPanel,
        title: const Text('تأیید عملیات'),
        content: Text(labels[action] ?? 'ادامه می‌دهی؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('تأیید')),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_api.isLoggedIn ||
        ownerId != _api.currentUser?['id']?.toString()) return;
    Navigator.pop(sheetContext);
    try {
      switch (action) {
        case 'make_admin':
          await _api.setGroupMemberRole(widget.destinationId, userId, 'admin');
          break;
        case 'make_member':
          await _api.setGroupMemberRole(widget.destinationId, userId, 'member');
          break;
        case 'transfer':
          await _api.transferGroupOwnership(widget.destinationId, userId);
          break;
        case 'remove':
          await _api.removeGroupMember(widget.destinationId, userId);
          break;
      }
      if (!mounted || !_api.isLoggedIn || ownerId != _api.currentUser?['id']?.toString()) return;
      if (action == 'transfer') {
        Navigator.pop(this.context);
        return;
      }
      ScaffoldMessenger.of(this.context).showSnackBar(const SnackBar(content: Text('تغییرات گروه ثبت شد.')));
      await _showGroupMembers();
    } catch (e) {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(this.context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _leaveGroup() async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (!_api.isLoggedIn || ownerId == null || ownerId.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _chatPanel,
        title: const Text('خروج از گروه'),
        content: const Text('از این گروه خارج می‌شوی؟ برای بازگشت باید دوباره دعوت شوی.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('خروج')),
        ],
      ),
    );
    if (confirmed != true || !mounted || !_api.isLoggedIn ||
        ownerId != _api.currentUser?['id']?.toString()) return;
    try {
      await _api.leaveGroup(widget.destinationId);
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) Navigator.pop(context);
    } catch (e) {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _inviteGroupMember() async {
    final ownerId = _api.currentUser?['id']?.toString();
    if (!_api.isLoggedIn || ownerId == null || ownerId.isEmpty) return;
    final phone = TextEditingController();
    final selectedPhone = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _chatPanel,
        title: const Text('دعوت عضو به گروه'),
        content: TextField(
          controller: phone,
          autofocus: true,
          keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(labelText: 'شماره موبایل کاربر گپینو', hintText: '09xxxxxxxxx'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, phone.text.trim()), child: const Text('یافتن کاربر')),
        ],
      ),
    );
    phone.dispose();
    if (selectedPhone == null || selectedPhone.isEmpty || !mounted ||
        !_api.isLoggedIn || ownerId != _api.currentUser?['id']?.toString()) return;
    setState(() => _sending = true);
    try {
      final user = await _api.findUserByPhone(selectedPhone);
      if (!mounted || !_api.isLoggedIn || ownerId != _api.currentUser?['id']?.toString()) return;
      final userId = user['id']?.toString();
      if (userId == null || userId.isEmpty) throw Exception('شناسه کاربر معتبر نیست.');
      final displayName = (user['display_name'] ?? 'کاربر گپینو').toString();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: _chatPanel,
          title: const Text('تأیید دعوت'),
          content: Text('کاربر «$displayName» به گروه «${widget.title}» اضافه شود؟'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('افزودن عضو')),
          ],
        ),
      );
      if (confirmed != true || !mounted || !_api.isLoggedIn ||
          ownerId != _api.currentUser?['id']?.toString()) return;
      await _api.addGroupMember(widget.destinationId, userId);
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('دعوت برای کاربر ارسال شد؛ عضویت پس از پذیرش او انجام می‌شود.')));
    } catch (e) {
      if (mounted && ownerId == _api.currentUser?['id']?.toString()) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }


  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFF0D111B),
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
              Text(widget.isRoom ? 'اتاق عمومی' : 'گفتگوی خصوصی',
                  style: const TextStyle(fontSize: 10, color: Colors.white54)),
            ],
          ),
          actions: [
            if (widget.isGroup)
              IconButton(onPressed: _showGroupMembers, icon: const Icon(Icons.groups_2_rounded), tooltip: 'اعضای گروه'),
            if (widget.isGroup && widget.currentUserRole != 'owner')
              IconButton(onPressed: _sending ? null : _leaveGroup, icon: const Icon(Icons.logout_rounded), tooltip: 'خروج از گروه'),
            if (widget.isRoom && widget.canManageGroup)
              IconButton(onPressed: _sending ? null : _inviteGroupMember, icon: const Icon(Icons.person_add_alt_1_rounded), tooltip: 'دعوت عضو'),
            IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded), tooltip: 'به‌روزرسانی'),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(28),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.cloud_off_rounded, color: _chatGold, size: 34),
                                  const SizedBox(height: 12),
                                  Text(_error!, textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.white70, height: 1.6)),
                                  const SizedBox(height: 14),
                                  FilledButton.icon(
                                    onPressed: _refreshing ? null : _refresh,
                                    icon: const Icon(Icons.refresh_rounded, size: 18),
                                    label: const Text('تلاش دوباره'),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: _chatGold,
                                      foregroundColor: Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : _items.isEmpty
                            ? const Center(child: Text('اولین پیام این گفتگو را بفرست.', style: TextStyle(color: Colors.white54)))
                            : ListView.builder(
                                controller: _scroll,
                                reverse: true,
                                padding: const EdgeInsets.all(14),
                                itemCount: _items.length,
                                itemBuilder: (context, index) {
                                  final item = _items[index];
                                  final mine = item['sender_id']?.toString() == _api.currentUser?['id']?.toString();
                                  return Align(
                                    alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
                                    child: GestureDetector(
                                      onLongPress: () => _showMessageActions(item, mine),
                                      child: Container(
                                      constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
                                      margin: const EdgeInsets.symmetric(vertical: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topRight,
                                          end: Alignment.bottomLeft,
                                          colors: mine
                                              ? const [Color(0xFF49385F), Color(0xFF30253F)]
                                              : const [Color(0xFF3A2931), Color(0xFF2A2026)],
                                        ),
                                        borderRadius: BorderRadius.only(
                                          topLeft: const Radius.circular(18),
                                          topRight: const Radius.circular(18),
                                          bottomLeft: Radius.circular(mine ? 5 : 18),
                                          bottomRight: Radius.circular(mine ? 18 : 5),
                                        ),
                                        border: Border.all(
                                          color: mine
                                              ? _chatGold.withValues(alpha: .28)
                                              : Colors.white.withValues(alpha: .08),
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: (mine ? _chatGold : Colors.black)
                                                .withValues(alpha: mine ? .07 : .16),
                                            blurRadius: 13,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (item['reply_to'] != null)
                                            Text('در پاسخ به پیام قبلی', style: TextStyle(fontSize: 10, color: _chatGold.withValues(alpha: .9))),
                                          Text((item['body'] ?? '').toString(), style: const TextStyle(height: 1.65)),
                                          if (item['edited_at'] != null && item['deleted_at'] == null)
                                            const Text('ویرایش‌شده', style: TextStyle(fontSize: 9, color: Colors.white38)),
                                          const SizedBox(height: 3),
                                          Builder(builder: (context) {
                                            final readCount = int.tryParse(item['read_count']?.toString() ?? '0') ?? 0;
                                            final statusLabel = item['status'] == 'pending'
                                                ? 'در صف ارسال'
                                                : (mine && !widget.isRoom && item['is_read_by_peer'] == true
                                                    ? 'خوانده شد'
                                                    : (mine && widget.isRoom && readCount > 0
                                                        ? 'خوانده شد توسط $readCount نفر'
                                                        : (mine ? 'ارسال شد • ${_timeLabel(item['created_at'])}' : _timeLabel(item['created_at']))));
                                            return Text(statusLabel,
                                              style: TextStyle(fontSize: 9,
                                                color: mine && (item['is_read_by_peer'] == true || readCount > 0)
                                                    ? _chatGold : Colors.white38));
                                          }),
                                        ],
                                      ),
                                      ),
                                    ),
                                  );
                                },
                              ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                decoration: const BoxDecoration(color: _chatPanel, border: Border(top: BorderSide(color: Colors.white10))),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_replyingTo != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            const Icon(Icons.reply_rounded, color: _chatGold, size: 18),
                            const SizedBox(width: 8),
                            Expanded(child: Text('پاسخ به پیام انتخاب‌شده', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 11))),
                            IconButton(onPressed: () => setState(() => _replyingTo = null), icon: const Icon(Icons.close_rounded, size: 18)),
                          ],
                        ),
                      ),
                    Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _message,
                        onChanged: (_) => setState(() {}),
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(
                          hintText: 'پیامت را بنویس...',
                          counterText: _message.text.isEmpty ? '' : '${_message.text.length} نویسه',
                          filled: true,
                          fillColor: _chatSurface,
                          border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(22)), borderSide: BorderSide.none),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending || _message.text.trim().isEmpty ? null : _send,
                      icon: _sending
                          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_rounded),
                      color: Colors.black,
                      style: IconButton.styleFrom(backgroundColor: _chatGold),
                    ),
                  ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  @override
  void dispose() {
    _poll?.cancel();
    _message.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _timeLabel(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return '';
    final local = parsed.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }
}