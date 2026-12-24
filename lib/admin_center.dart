import 'dart:convert';
import 'package:flutter/material.dart';
import 'api_service.dart';

const _gold = Color(0xFFFFD27A);
const _bg = Color(0xFF100D16);
const _panel = Color(0xFF24171D);

class AdminCenterPage extends StatefulWidget {
  const AdminCenterPage({super.key});
  @override
  State<AdminCenterPage> createState() => _AdminCenterPageState();
}

class _AdminCenterPageState extends State<AdminCenterPage> with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 4, vsync: this);
  bool _loading = true;
  final Set<String> _busyActions = <String>{};
  int _loadVersion = 0;
  String? _error;
  bool _partialLoadIssue = false;
  List<Map<String,dynamic>> _reports = [], _users = [], _audit = [];
  Map<String,dynamic> _revenue = {};
  final _price12 = TextEditingController();
  final _price24 = TextEditingController();
  final _price36 = TextEditingController();
  final _goldMonthly = TextEditingController();
  final _goldYearly = TextEditingController();
  final _coin500 = TextEditingController();
  final _coin1500 = TextEditingController();
  final _coin4000 = TextEditingController();
  final _coin10000 = TextEditingController();
  final _chatRequestCost = TextEditingController();

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() {
    _loadVersion++;
    _tabs.dispose();
    _price12.dispose();
    _price24.dispose();
    _price36.dispose();
    _goldMonthly.dispose();
    _goldYearly.dispose();
    _coin500.dispose();
    _coin1500.dispose();
    _coin4000.dispose();
    _coin10000.dispose();
    _chatRequestCost.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    setState(() { _loading = true; _error = null; _partialLoadIssue = false; });
    if (ownerId == null || ownerId.isEmpty || !ApiService.instance.isLoggedIn) {
      setState(() {
        _reports = [];
        _users = [];
        _audit = [];
        _revenue = {};
        _loading = false;
        _partialLoadIssue = false;
        _error = 'برای دسترسی به مرکز مدیریت ابتدا با حساب مجاز وارد شوید.';
      });
      return;
    }
    try {
      final results = await Future.wait<Map<String, dynamic>?>([
        ApiService.instance.adminModeration().catchError((_) => null),
        ApiService.instance.adminUsers().catchError((_) => null),
        ApiService.instance.adminAudit().catchError((_) => null),
        ApiService.instance.adminRevenue().catchError((_) => null),
      ]);
      if (!mounted || version != _loadVersion) return;
      if (ownerId == null || ownerId != ApiService.instance.currentUser?['id']?.toString()) {
        setState(() {
          _reports = [];
          _users = [];
          _audit = [];
          _revenue = {};
          _loading = false;
          _partialLoadIssue = false;
          _error = 'حساب کاربری تغییر کرده است؛ اطلاعات مدیریت دوباره بارگذاری شود.';
        });
        return;
      }
      if (results.every((result) => result == null)) {
        throw Exception('اطلاعات مرکز مدیریت دریافت نشد؛ اتصال و سطح دسترسی را بررسی کنید.');
      }
      setState(() {
        // A failed section must not keep displaying a previous refresh's data.
        // Clear only the unavailable section and let the partial-load warning
        // explain that its current server state could not be confirmed.
        _reports = results[0] == null
            ? []
            : List<Map<String,dynamic>>.from(results[0]!['reports'] ?? []);
        _users = results[1] == null
            ? []
            : List<Map<String,dynamic>>.from(results[1]!['users'] ?? []);
        _audit = results[2] == null
            ? []
            : List<Map<String,dynamic>>.from(results[2]!['audit_logs'] ?? []);
        _revenue = results[3] == null
            ? {}
            : Map<String,dynamic>.from(results[3]!);
        _partialLoadIssue = results.any((result) => result == null);
        dynamic decodeSetting(dynamic value) {
          if (value is String) { try { return jsonDecode(value); } catch (_) { return value; } }
          return value;
        }
        final settings = Map<String,dynamic>.fromEntries(
          (_revenue['settings'] as List? ?? []).map((e) => MapEntry(e['setting_key'].toString(), decodeSetting(e['setting_value']))));
        final rawPrices = settings['ad_prices'];
        final prices = rawPrices is Map ? Map<String,dynamic>.from(rawPrices) : <String,dynamic>{};
        _price12.text = (prices['12'] ?? '').toString();
        _price24.text = (prices['24'] ?? '').toString();
        _price36.text = (prices['36'] ?? '').toString();
        _chatRequestCost.text = (settings['chat_request_coin_cost'] ?? '0').toString();
        final rawCoinPackages = settings['coin_packages'];
        final coinPackages = rawCoinPackages is List ? rawCoinPackages.whereType<Map>().toList() : <Map>[];
        String coinPrice(String code) {
          final matches = coinPackages.where((p)=>p['code']==code).toList();
          return matches.isEmpty ? '' : (matches.first['price'] ?? '').toString();
        }
        _coin500.text = coinPrice('coins_500');
        _coin1500.text = coinPrice('coins_1500');
        _coin4000.text = coinPrice('coins_4000');
        _coin10000.text = coinPrice('coins_10000');
        final rawPlans = settings['gold_plans'];
        final plans = rawPlans is List ? rawPlans.whereType<Map>().toList() : <Map>[];
        final monthlyMatches = plans.where((p)=>p['code']=='gold_monthly').toList();
        final yearlyMatches = plans.where((p)=>p['code']=='gold_yearly').toList();
        final monthly = monthlyMatches.isEmpty ? null : monthlyMatches.first;
        final yearly = yearlyMatches.isEmpty ? null : yearlyMatches.first;
        _goldMonthly.text = (monthly?['price'] ?? '').toString();
        _goldYearly.text = (yearly?['price'] ?? '').toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted || version != _loadVersion) return;
      if (ownerId != ApiService.instance.currentUser?['id']?.toString()) {
        setState(() {
          _reports = [];
          _users = [];
          _audit = [];
          _revenue = {};
          _loading = false;
          _partialLoadIssue = false;
          _error = 'حساب کاربری تغییر کرده است؛ اطلاعات مدیریت دوباره بارگذاری شود.';
        });
        return;
      }
      setState(() { _loading = false; _error = e.toString().replaceFirst('Exception: ', ''); });
    }
  }

  Future<void> _runAdminAction(
    String key,
    Future<dynamic> Function() action, {
    String? successMessage,
  }) async {
    if (_busyActions.contains(key)) return;
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !ApiService.instance.isLoggedIn) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('برای انجام عملیات مدیریتی ابتدا وارد حساب مجاز شوید.')),
        );
      }
      return;
    }
    setState(() => _busyActions.add(key));
    try {
      await action();
      if (!mounted || ownerId != ApiService.instance.currentUser?['id']?.toString()) return;
      await _load();
      if (successMessage != null && mounted && ownerId == ApiService.instance.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(successMessage)),
        );
      }
    } catch (error) {
      if (mounted && ownerId == ApiService.instance.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _busyActions.remove(key));
    }
  }

  Future<void> _decision(Map<String,dynamic> report, String status, {bool block = false}) {
    final id = report['id']?.toString().trim() ?? '';
    if (id.isEmpty || !const {'resolved', 'dismissed'}.contains(status) ||
        (block && status != 'resolved')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('شناسه یا نوع تصمیم گزارش معتبر نیست.')),
      );
      return Future<void>.value();
    }
    return _runAdminAction(
      'report:$id',
      () => ApiService.instance.adminDecideReport(id, status, blockTarget: block),
      successMessage: 'تصمیم ثبت شد.',
    );
  }

  Future<void> _toggleUser(Map<String,dynamic> user, bool blocked) {
    final id = user['id']?.toString().trim() ?? '';
    if (id.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('شناسه کاربر معتبر نیست؛ عملیات انجام نشد.')),
      );
      return Future<void>.value();
    }
    // The admin-users API exposes is_blocked (not a status field).
    // Read the actual server field so duplicate taps do not send stale toggles.
    final currentBlocked = user['is_blocked'] == true ||
        user['is_blocked']?.toString().toLowerCase() == 'true';
    final requestedStatus = blocked ? 'active' : 'blocked';
    if (currentBlocked != blocked) return Future<void>.value();
    return _runAdminAction(
      'user:$id',
      () => ApiService.instance.adminSetUserStatus(id, requestedStatus),
      successMessage: requestedStatus == 'blocked' ? 'حساب کاربر مسدود شد.' : 'دسترسی کاربر فعال شد.',
    );
  }


  Future<void> _savePrices() async {
    const key = 'save-prices';
    if (_busyActions.contains(key)) return;
    final values = [
      int.tryParse(_price12.text),
      int.tryParse(_price24.text),
      int.tryParse(_price36.text),
      int.tryParse(_goldMonthly.text),
      int.tryParse(_goldYearly.text),
      int.tryParse(_coin500.text),
      int.tryParse(_coin1500.text),
      int.tryParse(_coin4000.text),
      int.tryParse(_coin10000.text),
      int.tryParse(_chatRequestCost.text),
    ];
    if (values.any((value) => value == null || value < 0) ||
        values.take(9).any((value) => value == 0)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('همه تعرفه‌ها باید عدد مثبت باشند.')),
      );
      return;
    }
    final p12 = values[0]!, p24 = values[1]!, p36 = values[2]!;
    final monthly = values[3]!, yearly = values[4]!;
    final c500 = values[5]!, c1500 = values[6]!;
    final c4000 = values[7]!, c10000 = values[8]!;
    final chatCost = values[9]!;
    await _runAdminAction(
      key,
      () => ApiService.instance.adminSaveRevenuePrices(
        adPrices: {'12': p12, '24': p24, '36': p36},
        goldPlans: [
          {'code': 'gold_monthly', 'title': 'Gold ماهانه', 'days': 30, 'price': monthly},
          {'code': 'gold_yearly', 'title': 'Gold سالانه', 'days': 365, 'price': yearly},
        ],
        coinPackages: [
          {'code': 'coins_500', 'title': '۵۰۰ سکه', 'coins': 500, 'bonus': 0, 'price': c500},
          {'code': 'coins_1500', 'title': '۱۵۰۰ سکه', 'coins': 1500, 'bonus': 100, 'price': c1500},
          {'code': 'coins_4000', 'title': '۴۰۰۰ سکه', 'coins': 4000, 'bonus': 400, 'price': c4000},
          {'code': 'coins_10000', 'title': '۱۰۰۰۰ سکه', 'coins': 10000, 'bonus': 1500, 'price': c10000},
        ],
        chatRequestCoinCost: chatCost,
      ),
      successMessage: 'تعرفه‌ها ذخیره شدند.',
    );
  }

  Future<void> _setRevenueStatus(String kind, Map<String,dynamic> item, String status) {
    final id = item['id'].toString();
    return _runAdminAction(
      'revenue:$kind:$id',
      () => ApiService.instance.adminSetRevenueStatus(kind, id, status),
      successMessage: 'وضعیت با موفقیت تغییر کرد.',
    );
  }

  Widget _priceField(String label, TextEditingController controller) => Padding(
    padding:const EdgeInsets.symmetric(vertical:5),
    child:TextField(controller:controller,keyboardType:TextInputType.number,
      style:const TextStyle(color:Colors.white),decoration:InputDecoration(
        labelText:label,labelStyle:const TextStyle(color:Colors.white60),
        filled:true,fillColor:const Color(0xFF171219),
        contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:14),
        enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),
          borderSide:BorderSide(color:_gold.withValues(alpha:.14))),
        focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(14),
          borderSide:const BorderSide(color:_gold,width:1.3)))));

  Widget _surface(Widget child) => Container(
    margin: const EdgeInsets.fromLTRB(14, 7, 14, 7), padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: _panel,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _gold.withValues(alpha: .22)),
      gradient: const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Color(0xFF302129), Color(0xFF20171D)],
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .22),
          blurRadius: 18,
          offset: const Offset(0, 7),
        ),
      ],
    ),
    child: child,
  );

  Widget _empty(String text) => _surface(Center(child: Padding(
    padding: const EdgeInsets.all(20), child: Text(text, style: const TextStyle(color: Colors.white60)))));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _bg,
    appBar: AppBar(
      elevation: 0,
      backgroundColor: _bg,
      flexibleSpace: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [Color(0xFF321D27), Color(0xFF100D16)],
          ),
        ),
      ),
      title: const Text('مرکز مدیریت گپینو', style: TextStyle(color:_gold, fontWeight:FontWeight.w900, letterSpacing: .2)),
      actions: [
        if (_partialLoadIssue)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Tooltip(
              message: 'بخشی از داده‌های مدیریتی دریافت نشد؛ آن بخش خالی شده تا اطلاعات قدیمی نمایش داده نشود.',
              child: Icon(Icons.warning_amber_rounded, color: Colors.orangeAccent),
            ),
          ),
        IconButton(onPressed:_load, tooltip:'تازه‌سازی اطلاعات', icon:const Icon(Icons.refresh_rounded)),
      ],
      bottom: TabBar(
        controller: _tabs,
        isScrollable: true,
        indicatorColor: _gold,
        indicatorWeight: 3,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: Colors.white10,
        labelColor: _gold,
        unselectedLabelColor: Colors.white54,
        labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11),
        tabs: const [Tab(icon:Icon(Icons.flag_outlined),text:'گزارش‌ها'),Tab(icon:Icon(Icons.people_outline),text:'کاربران'),Tab(icon:Icon(Icons.receipt_long),text:'درآمد'),Tab(icon:Icon(Icons.history),text:'سوابق')]),
    ),
    body: _loading ? const Center(child:CircularProgressIndicator(color:_gold))
      : _error != null ? Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Icon(Icons.cloud_off,color:_gold,size:42),const SizedBox(height:12),Text(_error!,textAlign:TextAlign.center),
        const SizedBox(height:12),FilledButton(onPressed:_load,child:const Text('تلاش دوباره'))
      ])))
      : TabBarView(controller:_tabs, children:[
        RefreshIndicator(onRefresh:_load, child:_reports.isEmpty ? ListView(children:[_empty('گزارش بازی برای رسیدگی وجود ندارد.')]) : ListView(children:_reports.map((r)=>_surface(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Row(children:[Expanded(child:Text((r['target_name']??'کاربر ناشناس').toString(),style:const TextStyle(color:_gold,fontWeight:FontWeight.bold))),Text((r['status']??'open').toString(),style:const TextStyle(color:Colors.white54,fontSize:11))]),
          const SizedBox(height:7),Text('دلیل: ${r['reason']??'ثبت نشده'}'),
          if((r['message_excerpt']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:6),child:Text('«${r['message_excerpt']}»',style:const TextStyle(color:Colors.white60))),
          const SizedBox(height:10),Wrap(spacing:8,children:[
            OutlinedButton(onPressed:()=>_decision(r,'resolved'),child:const Text('رسیدگی شد')),
            OutlinedButton(onPressed:()=>_decision(r,'dismissed'),child:const Text('رد گزارش')),
            FilledButton.tonal(onPressed:()=>_decision(r,'resolved',block:true),child:const Text('مسدودسازی و رسیدگی'))
          ])
        ]))).toList())),
        RefreshIndicator(onRefresh:_load,child:_users.isEmpty?ListView(children:[_empty('کاربری برای نمایش نیست.')]):ListView(children:_users.map((u)=>_surface(Row(children:[
          const CircleAvatar(backgroundColor:_gold,child:Icon(Icons.person,color:_bg)),const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text((u['display_name']??'بدون نام').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),Text('${u['phone']??''} • گزارش‌ها: ${u['report_count']??0}',style:const TextStyle(color:Colors.white54,fontSize:11))])),
          TextButton(onPressed:()=>_toggleUser(u,u['is_blocked']==true),child:Text(u['is_blocked']==true?'رفع مسدودی':'مسدودسازی',style:TextStyle(color:u['is_blocked']==true?Colors.lightGreenAccent:Colors.redAccent)))
        ]))).toList())),
        RefreshIndicator(onRefresh:_load,child:ListView(children:[
          _surface(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('تعرفه تبلیغات و اشتراک Gold',style:TextStyle(color:_gold,fontWeight:FontWeight.bold,fontSize:17)),
            _priceField('آگهی ۱۲ ساعته (ریال)',_price12),
            _priceField('آگهی ۲۴ ساعته (ریال)',_price24),
            _priceField('آگهی ۳۶ ساعته (ریال)',_price36),
            _priceField('Gold ماهانه (ریال)',_goldMonthly),
            _priceField('Gold سالانه (ریال)',_goldYearly),
            const Divider(color:Colors.white12,height:24),
            const Text('قیمت بسته‌های سکه (ریال)',style:TextStyle(color:_gold,fontWeight:FontWeight.bold)),
            _priceField('۵۰۰ سکه',_coin500),
            _priceField('۱۵۰۰ سکه',_coin1500),
            _priceField('۴۰۰۰ سکه',_coin4000),
            _priceField('۱۰۰۰۰ سکه',_coin10000),
            const Divider(color:Colors.white12,height:24),
            const Text('هزینه درخواست خصوصی پس از سهمیه رایگان',style:TextStyle(color:_gold,fontWeight:FontWeight.bold)),
            _priceField('تعداد سکه برای هر درخواست (۰ = غیرفعال)',_chatRequestCost),
            const SizedBox(height:8),
            SizedBox(width:double.infinity,child:FilledButton(onPressed:_savePrices,child:const Text('ذخیره تعرفه‌ها'))),
          ])),
          _surface(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('مدیریت آگهی‌ها',style:TextStyle(color:_gold,fontWeight:FontWeight.bold,fontSize:17)),
            ...((_revenue['ads'] as List? ?? []).map((a)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text((a['title']??'بدون عنوان').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
              Text('مدت: ${a['duration_hours']??'—'} ساعت • قیمت: ${a['price']??'—'} • وضعیت: ${a['status']??'—'} • پرداخت: ${a['payment_status']??'نامشخص'}',style:const TextStyle(color:Colors.white54,fontSize:11)),
              Wrap(spacing:6,children:[
                if(a['status']=='pending_review' && a['payment_status']=='paid') OutlinedButton(onPressed:()=>_setRevenueStatus('ads',Map<String,dynamic>.from(a),'active'),child:const Text('تأیید انتشار')),
                if(a['status']=='pending_review' && a['payment_status']!='paid') const Padding(padding:EdgeInsets.symmetric(horizontal:8,vertical:10),child:Text('انتشار پس از تأیید پرداخت',style:TextStyle(color:Colors.orangeAccent,fontSize:12))),
                if(a['status']!='rejected') TextButton(onPressed:()=>_setRevenueStatus('ads',Map<String,dynamic>.from(a),'rejected'),child:const Text('رد آگهی')),
                if(a['status']=='active') TextButton(onPressed:()=>_setRevenueStatus('ads',Map<String,dynamic>.from(a),'paused'),child:const Text('توقف')),
              ])
            ])))),
            if((_revenue['ads'] as List? ?? []).isEmpty) const Text('آگهی‌ای ثبت نشده است.',style:TextStyle(color:Colors.white54))
          ])),
          _surface(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('مدیریت خدمات',style:TextStyle(color:_gold,fontWeight:FontWeight.bold,fontSize:17)),
            ...((_revenue['services'] as List? ?? []).map((s)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text((s['title']??'بدون عنوان').toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
              Text('دسته: ${s['category']??'—'} • وضعیت: ${s['status']??'—'} • قیمت: ${s['price_label']??'توافقی'}',style:const TextStyle(color:Colors.white54,fontSize:11)),
              if((s['description']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:5),child:Text('توضیحات: ${s['description']}',style:const TextStyle(color:Colors.white70,fontSize:12))),
              if((s['contact']??'').toString().isNotEmpty) Padding(padding:const EdgeInsets.only(top:4),child:Text('راه تماس: ${s['contact']}',style:const TextStyle(color:Colors.white70,fontSize:12))),
              Wrap(spacing:6,children:[
                if(s['status']=='pending_review') OutlinedButton(onPressed:()=>_setRevenueStatus('services',Map<String,dynamic>.from(s),'active'),child:const Text('تأیید خدمت')),
                if(s['status']!='rejected') TextButton(onPressed:()=>_setRevenueStatus('services',Map<String,dynamic>.from(s),'rejected'),child:const Text('رد خدمت')),
                if(s['status']=='active') TextButton(onPressed:()=>_setRevenueStatus('services',Map<String,dynamic>.from(s),'paused'),child:const Text('توقف')),
              ])
            ])))),
            if((_revenue['services'] as List? ?? []).isEmpty) const Text('خدمتی ثبت نشده است.',style:TextStyle(color:Colors.white54))
          ])),
          _surface(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('خلاصه سفارش‌ها',style:TextStyle(color:_gold,fontWeight:FontWeight.bold,fontSize:17)),
            ...((_revenue['orders'] as List? ?? []).map((o)=>Padding(
              padding:const EdgeInsets.symmetric(vertical:4),
              child:Text('${o['item_type']??'—'} • ${o['status']??'—'}: ${o['count']??0} سفارش | جمع: ${o['total']??0} ریال'),
            ))),
          ]))
        ])),
        RefreshIndicator(onRefresh:_load,child:_audit.isEmpty?ListView(children:[_empty('هنوز سابقه مدیریتی ثبت نشده است.')]):ListView(children:_audit.map((a)=>_surface(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          Text((a['action']??'اقدام مدیریتی').toString(),style:const TextStyle(color:_gold,fontWeight:FontWeight.bold)),
          Text('مدیر: ${a['admin_name']??'—'} • هدف: ${a['target_name']??'—'}'),
          Text((a['created_at']??'').toString(),style:const TextStyle(color:Colors.white54,fontSize:11))
        ]))).toList()))
      ]),
  );
}
