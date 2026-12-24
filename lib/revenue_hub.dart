import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'advertising_hub.dart';
import 'theme/gapino_visual_system.dart';

class RevenueHubPage extends StatefulWidget {
  const RevenueHubPage({super.key});
  @override
  State<RevenueHubPage> createState() => _RevenueHubPageState();
}
class _RevenueHubPageState extends State<RevenueHubPage> {
  final api = ApiService.instance;
  final gold = const Color(0xFFFFD66B);
  final panel = const Color(0xFF17191F);
  bool busy = false;
  bool _ready = false;
  List<Map<String, dynamic>> _localDrafts = [];
  String? _draftOwnerKey;
  late Future<List<Map<String,dynamic>>> ads;
  late Future<List<Map<String,dynamic>>> services;
  @override
  void initState(){super.initState();_initialize();}
  Future<void> _initialize() async {
    await api.restore();
    await _loadLocalDrafts();
    if (!mounted) return;
    if (api.configured && api.isLoggedIn) {
      setState(() { reload(); _ready = true; });
    } else {
      setState(() => _ready = true);
    }
  }
  void reload(){ads=api.advertisements();services=api.services();}
  void message(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}

  Future<void> _loadLocalDrafts() async {
    final ownerId = api.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty) return;
    final ownerKey = 'gapino_ad_drafts_$ownerId';
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(ownerKey);
    var drafts = <Map<String, dynamic>>[];
    if (raw != null) {
      try {
        drafts = (jsonDecode(raw) as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      } catch (_) {
        drafts = [];
      }
    }
    if (!mounted || api.currentUser?['id']?.toString() != ownerId) return;
    setState(() {
      _draftOwnerKey = ownerKey;
      _localDrafts = drafts;
    });
  }

  Widget localDraftsSection() => Card(
    color: panel,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('پیش‌نویس‌های همین حساب',
              style: TextStyle(color: gold, fontWeight: FontWeight.bold))),
            Text('${_localDrafts.length} مورد',
              style: const TextStyle(color: Colors.white60, fontSize: 12)),
          ]),
          const SizedBox(height: 8),
          if (_localDrafts.isEmpty)
            const Text('پیش‌نویس محلی‌ای برای این حساب ثبت نشده است.',
              style: TextStyle(color: Colors.white60))
          else
            ..._localDrafts.map((draft) => ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.drafts_outlined, color: Color(0xFFFFC857)),
              title: Text((draft['title'] ?? 'بدون عنوان').toString()),
              subtitle: Text(
                '${draft['duration_hours'] ?? 24} ساعت • ذخیره‌شده روی این دستگاه',
              ),
            )),
          const Text(
            'پیش‌نویس‌ها فقط متعلق به حساب واردشده‌اند و تا زمان ارسال و تأیید سرور منتشر نمی‌شوند.',
            style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.6),
          ),
        ],
      ),
    ),
  );

  Future<void> submitAd() async {
    final ownerIdAtOpen = api.currentUser?['id']?.toString();
    final ownerKey = ownerIdAtOpen == null || ownerIdAtOpen.isEmpty
        ? null
        : 'gapino_ad_drafts_$ownerIdAtOpen';
    final t = TextEditingController();
    final d = TextEditingController();
    final image = TextEditingController();
    int duration = 12;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, refresh) => AlertDialog(
            backgroundColor: panel,
            title: const Text('ثبت آگهی تصویری'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: t, maxLength: 120,
                    decoration: const InputDecoration(labelText: 'عنوان')),
                TextField(controller: d, maxLines: 3, maxLength: 1200,
                    decoration: const InputDecoration(labelText: 'شرح آگهی')),
                TextField(controller: image, keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'نشانی HTTPS تصویر')),
                DropdownButtonFormField<int>(
                  value: duration,
                  decoration: const InputDecoration(labelText: 'مدت نمایش'),
                  items: const [12, 24, 36]
                      .map((v) => DropdownMenuItem(value: v, child: Text('$v ساعت')))
                      .toList(),
                  onChanged: (v) { if (v != null) refresh(() => duration = v); },
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('لغو')),
              FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
                  child: const Text('ثبت')),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      final title = t.text.trim();
      final description = d.text.trim();
      final imageUrl = image.text.trim();
      final imageUri = imageUrl.isEmpty ? null : Uri.tryParse(imageUrl);
      if (title.isEmpty || description.isEmpty) {
        message('عنوان و شرح آگهی را وارد کنید.');
        return;
      }
      if (imageUrl.isEmpty || imageUri == null || imageUri.scheme != 'https' ||
          imageUri.host.isEmpty || imageUri.userInfo.isNotEmpty ||
          imageUrl.length > 2048) {
        message('نشانی تصویر باید HTTPS معتبر باشد.');
        return;
      }
      final draft = <String, dynamic>{
        'title': title,
        'description': description,
        'image_url': imageUrl,
        'duration_hours': duration,
        'created_at': DateTime.now().toIso8601String(),
        'status': 'draft',
      };
      // The form belongs to the account that opened it. If the account
      // changes while the dialog is open, never submit it with another
      // account's token; retain it only in the original owner's local drafts.
      if (ownerKey == null ||
          api.currentUser?['id']?.toString() != ownerIdAtOpen) {
        if (ownerKey != null) {
          await _storeLocalAdDraft(ownerKey, draft);
          message('حساب تغییر کرده است؛ پیش‌نویس فقط برای حساب قبلی ذخیره شد.');
        } else {
          message('حساب کاربری تغییر کرده است؛ آگهی ارسال نشد.');
        }
        return;
      }
      setState(() => busy = true);
      try {
        final result = await api.submitAdvertisement(
          title: title,
          description: description,
          imageUrl: imageUrl,
          durationHours: duration,
        );
        message(result['message']?.toString() ?? 'درخواست آگهی ارسال شد.');
      } catch (error) {
        final details = error.toString();
        final normalized = details.toLowerCase();
        final isNetworkFailure =
            normalized.contains('socketexception') ||
            normalized.contains('failed host lookup') ||
            normalized.contains('connection refused') ||
            normalized.contains('connection reset') ||
            normalized.contains('timed out') ||
            normalized.contains('clientexception');
        if (isNetworkFailure) {
          await _storeLocalAdDraft(ownerKey, draft);
          message('ارتباط با سرور برقرار نشد؛ پیش‌نویس روی گوشی ذخیره شد. انتشار انجام نشده است.');
        } else {
          message(details.replaceFirst('Exception: ', ''));
        }
      } finally {
        if (mounted) setState(() => busy = false);
      }
    } finally {
      t.dispose();
      d.dispose();
      image.dispose();
    }
  }

  Future<void> _storeLocalAdDraft(
    String ownerKey,
    Map<String, dynamic> draft,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(ownerKey);
    var drafts = <Map<String, dynamic>>[];
    if (raw != null) {
      try {
        drafts = (jsonDecode(raw) as List)
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
      } catch (_) {
        drafts = [];
      }
    }
    drafts.insert(0, draft);
    await prefs.setString(ownerKey, jsonEncode(drafts));
    if (mounted && _draftOwnerKey == ownerKey &&
        api.currentUser?['id']?.toString() == ownerKey.substring('gapino_ad_drafts_'.length)) {
      setState(() => _localDrafts = drafts);
    }
  }

  Future<void> submitService() async {
    final t=TextEditingController(),cat=TextEditingController(),d=TextEditingController(),contact=TextEditingController(),price=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(backgroundColor:panel,title:const Text('ثبت خدمت یا کسب‌وکار'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:t,decoration:const InputDecoration(labelText:'عنوان خدمت')),
      TextField(controller:cat,decoration:const InputDecoration(labelText:'دسته‌بندی')),
      TextField(controller:d,maxLines:3,decoration:const InputDecoration(labelText:'توضیحات')),
      TextField(controller:contact,decoration:const InputDecoration(labelText:'راه تماس')),
      TextField(controller:price,decoration:const InputDecoration(labelText:'قیمت (اختیاری)')),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('لغو')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('ارسال'))]));
    if(ok!=true)return;
    setState(()=>busy=true);
    try{final r=await api.submitService(title:t.text.trim(),category:cat.text.trim(),description:d.text.trim(),contact:contact.text.trim(),priceLabel:price.text.trim());message(r['message'].toString());}
    catch(e){message(e.toString());}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<void> editPrices() async {
    final a=TextEditingController(text:'0'), b=TextEditingController(text:'0'), d=TextEditingController(text:'0');
    final gm=TextEditingController(text:'0'), gy=TextEditingController(text:'0');
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:panel,title:const Text('تعرفه تبلیغات و Gold'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
      TextField(controller:a,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تبلیغ ۱۲ ساعت (ریال)')),
      TextField(controller:b,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تبلیغ ۲۴ ساعت (ریال)')),
      TextField(controller:d,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تبلیغ ۳۶ ساعت (ریال)')),
      const Divider(),
      TextField(controller:gm,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Gold ماهانه (ریال)')),
      TextField(controller:gy,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Gold سالانه (ریال)')),
    ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('لغو')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ذخیره'))]));
    if(ok!=true)return;
    final prices={'12':int.tryParse(a.text)??-1,'24':int.tryParse(b.text)??-1,'36':int.tryParse(d.text)??-1};
    final mp=int.tryParse(gm.text)??-1, yp=int.tryParse(gy.text)??-1;
    if(prices.values.any((v)=>v<=0)||mp<=0||yp<=0){message('همه تعرفه‌ها باید بیشتر از صفر باشند.');return;}
    try{
      await api.adminSaveRevenuePrices(adPrices:prices,goldPlans:[
        {'code':'gold_monthly','title':'Gold ماهانه','days':30,'price':mp},
        {'code':'gold_yearly','title':'Gold سالانه','days':365,'price':yp},
      ]);
      message('تعرفه‌ها ذخیره شدند.');setState(reload);
    }catch(e){message(e.toString());}
  }
  bool get admin=>api.currentUser?['is_admin']==true||api.currentUser?['is_admin']==1;
  @override
  Widget build(BuildContext context){
    if(!_ready) return const Center(child:CircularProgressIndicator());
    if(!api.configured) return const AdvertisingOfflineHub(reason:'اتصال سرور هنوز برقرار نیست. می‌توانی آگهی را به‌صورت پیش‌نویس ذخیره کنی؛ برای انتشار عمومی و مدیریت تعرفه‌ها، اتصال سرور لازم است.');
    if(!api.isLoggedIn) return const AdvertisingOfflineHub(reason:'برای ثبت و انتشار عمومی آگهی، ابتدا وارد حساب کاربری شو. پیش‌نویس‌ها تا آن زمان روی همین گوشی نگهداری می‌شوند.');
    return GapinoAtmosphere(palette: GapinoPalette.home, child: Directionality(textDirection:TextDirection.rtl,child:RefreshIndicator(onRefresh:()async{setState(reload);},child:ListView(padding:const EdgeInsets.all(14),children:[
      Container(
        padding: const EdgeInsets.all(19),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF713039), Color(0xFF382128), Color(0xFF171116)]),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: gold.withValues(alpha: .34)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 20, offset: const Offset(0, 8))],
        ),
        child: Row(children: [
          Container(width: 48, height: 48, decoration: BoxDecoration(shape: BoxShape.circle, color: gold.withValues(alpha: .14), border: Border.all(color: gold.withValues(alpha: .4))),
            child: Icon(Icons.auto_graph_rounded, color: gold, size: 25)),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('مرکز آگهی‌ها و خدمات',style:TextStyle(fontSize:22,fontWeight:FontWeight.w900,color:gold)),
            const SizedBox(height: 4),
            const Text('آگهی‌های حمایت‌شده و معرفی خدمات', style: TextStyle(color: Colors.white70, height: 1.6, fontSize: 12)),
          ])),
        ]),
      ),
      const SizedBox(height:14),
      card(Icons.campaign,'تبلیغات تصویری','ثبت آگهی با مدت ۱۲، ۲۴ یا ۳۶ ساعت',submitAd),
      card(Icons.storefront,'بازار خدمات','معرفی مشاغل و خدمات؛ انتشار پس از بررسی مدیر',submitService),
      adsSection(),
      localDraftsSection(),
      section('خدمات منتشرشده',services,'title'),
      if(admin)adminPanel(),
      if(busy)const LinearProgressIndicator(),
      const Text('پرداخت واقعی هنوز فعال نیست. تا اتصال درگاه معتبر، مبلغی دریافت نمی‌شود و آگهی‌ها منتشر نخواهند شد.',style:TextStyle(color:Colors.orangeAccent,fontSize:12)),
    ]))));
  }
  Future<void> checkout(String plan)async{try{await api.revenueCheckout('gold',planCode:plan);}catch(e){message(e.toString());}}
  Widget card(IconData icon,String title,String sub,VoidCallback tap)=>GapinoGlassPanel(palette:GapinoPalette.home,padding:EdgeInsets.zero,child:ListTile(leading:Icon(icon,color:gold),title:Text(title),subtitle:Text(sub),trailing:const Icon(Icons.add),onTap:busy?null:tap));
  Widget adsSection()=>FutureBuilder<List<Map<String,dynamic>>>(future:ads,builder:(c,s)=>Card(color:panel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('آگهی‌های فعال',style:TextStyle(color:gold,fontWeight:FontWeight.bold)),
    if(s.hasError)Text(s.error.toString()),
    if(s.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),
    if(s.hasData&&s.data!.isEmpty)const Text('آگهی فعالی برای نمایش وجود ندارد.'),
    ...?s.data?.map((a)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.network(a['image_url'].toString(),height:150,width:double.infinity,fit:BoxFit.cover,errorBuilder:(c,e,st)=>Container(height:100,color:Colors.black26,child:const Center(child:Icon(Icons.broken_image))))),
      const SizedBox(height:8),
      Text(a['title'].toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
      Text(a['description'].toString()),
      Text(a['duration_hours'].toString()+' ساعت • '+a['price'].toString()+' ریال',style:TextStyle(color:gold,fontSize:12)),
    ]))),
  ]))));
  Widget section(String title,Future<List<Map<String,dynamic>>> f,String field)=>FutureBuilder<List<Map<String,dynamic>>>(future:f,builder:(c,s)=>Card(color:panel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(title,style:TextStyle(color:gold,fontWeight:FontWeight.bold)),if(s.hasError)Text(s.error.toString()),if(s.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),if(s.hasData&&s.data!.isEmpty)const Text('موردی برای نمایش نیست.'),...?s.data?.map((v)=>ListTile(title:Text(v[field].toString()),subtitle:Text((v['status']??v['category']??'').toString())))]))));
  Widget adminPanel()=>FutureBuilder<Map<String,dynamic>>(future:api.adminRevenue(),builder:(c,s){
    if(s.hasError)return Card(color:panel,child:ListTile(title:const Text('پنل مدیریت'),subtitle:Text(s.error.toString())));
    if(!s.hasData)return Card(color:panel,child:const LinearProgressIndicator());
    final a=(s.data!['ads'] as List? ??[]).map((e)=>Map<String,dynamic>.from(e)).toList();
    final v=(s.data!['services'] as List? ??[]).map((e)=>Map<String,dynamic>.from(e)).toList();
    return Card(color:panel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('پنل مدیریت درآمد',style:TextStyle(color:gold,fontSize:18,fontWeight:FontWeight.bold)),
      const Text('مجوز مدیر در سمت سرور کنترل می‌شود.'),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:editPrices,icon:const Icon(Icons.price_change),label:const Text('تغییر تعرفه تبلیغات'))),
      ...a.map((x)=>ListTile(title:Text(x['title'].toString()),subtitle:Text('آگهی: '+x['status'].toString()),trailing:PopupMenuButton<String>(onSelected:(z)=>setStatus('ads',x['id'].toString(),z),itemBuilder:(_)=>const [PopupMenuItem(value:'paid',child:Text('تأیید پرداخت بررسی‌شده')),PopupMenuItem(value:'active',child:Text('انتشار')),PopupMenuItem(value:'rejected',child:Text('رد')),PopupMenuItem(value:'paused',child:Text('توقف'))]))),
      ...v.map((x)=>ListTile(title:Text(x['title'].toString()),subtitle:Text('خدمت: '+x['status'].toString()),trailing:PopupMenuButton<String>(onSelected:(z)=>setStatus('services',x['id'].toString(),z),itemBuilder:(_)=>const [PopupMenuItem(value:'active',child:Text('تأیید')),PopupMenuItem(value:'rejected',child:Text('رد')),PopupMenuItem(value:'paused',child:Text('توقف'))]))),
    ])));
  });
  Future<void> setStatus(String kind,String id,String status)async{try{await api.adminSetRevenueStatus(kind,id,status);setState(reload);}catch(e){message(e.toString());}}
}
