import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'api_service.dart';
import 'advertising_hub.dart';

class RevenueHubPage extends StatefulWidget {
  const RevenueHubPage({super.key});
  @override
  State<RevenueHubPage> createState() => _RevenueHubPageState();
}
class _RevenueHubPageState extends State<RevenueHubPage> {
  final api = ApiService.instance;
  final gold = const Color(0xFFFFD27A);
  final panel = const Color(0xFF24171D);
  bool busy = false;
  bool _ready = false;
  bool _loadingLocalDrafts = true;
  bool _accountDraftSyncScheduled = false;
  Future<Map<String, dynamic>>? _adminRevenueFuture;
  String? _visibleDraftOwner;
  List<Map<String, dynamic>> _localAdDrafts = [];
  late Future<List<Map<String,dynamic>>> ads;
  late Future<List<Map<String,dynamic>>> services;
  @override
  void initState(){
    super.initState();
    _visibleDraftOwner = _localDraftsKey;
    _initialize();
  }

  void _syncDraftOwnerForBuild() {
    final currentOwner = _localDraftsKey;
    if (currentOwner == _visibleDraftOwner || _accountDraftSyncScheduled) return;
    _accountDraftSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _accountDraftSyncScheduled = false;
      if (!mounted) return;
      final nextOwner = _localDraftsKey;
      if (nextOwner == _visibleDraftOwner) return;
      setState(() {
        _visibleDraftOwner = nextOwner;
        _localAdDrafts = [];
        _loadingLocalDrafts = true;
        // Never carry admin revenue data or list futures across accounts.
        _adminRevenueFuture = null;
        reload();
      });
      _loadLocalAdDrafts();
    });
  }
  Future<void> _initialize() async {
    try {
      await api.restore();
      if (!mounted) return;
      if (api.configured && api.isLoggedIn) {
        await _loadLocalAdDrafts();
        if (!mounted) return;
        setState(() { reload(); _ready = true; });
      } else {
        setState(() => _ready = true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() => _ready = true);
      message('بارگذاری بخش درآمد کامل نشد: ${error.toString().replaceFirst('Exception: ', '')}');
    }
  }
  void reload(){ads=api.advertisements();services=api.services();}

  Future<void> _refreshRevenueHub() async {
    if (!mounted || busy) return;
    final ownerKey = _localDraftsKey;
    setState(reload);
    // Each FutureBuilder owns its section's error state. A failed ads request
    // must not make a successful services refresh look like a total failure.
    final pending = <Future<void>>[
      ads.then<void>((_) {}).catchError((_) {}),
      services.then<void>((_) {}).catchError((_) {}),
    ];
    await Future.wait(pending);
    if (!mounted || ownerKey != _localDraftsKey) return;
    await _loadLocalAdDrafts();
  }
  String get _localDraftsKey => 'gapino_ad_drafts_${api.currentUser?['id']?.toString() ?? ''}';

  int _localDraftLoadVersion = 0;

  Future<void> _loadLocalAdDrafts() async {
    final version = ++_localDraftLoadVersion;
    final userId = api.currentUser?['id']?.toString();
    if (userId == null || userId.isEmpty) {
      if (mounted) setState(() { _localAdDrafts = []; _loadingLocalDrafts = false; });
      return;
    }
    final key = 'gapino_ad_drafts_$userId';
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      final loaded = raw == null
          ? <Map<String, dynamic>>[]
          : (jsonDecode(raw) as List)
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
      if (!mounted || version != _localDraftLoadVersion || key != _localDraftsKey) return;
      setState(() { _localAdDrafts = loaded; _loadingLocalDrafts = false; });
    } catch (error) {
      if (mounted && version == _localDraftLoadVersion && key == _localDraftsKey) {
        setState(() { _localAdDrafts = []; _loadingLocalDrafts = false; });
        message('خواندن پیش‌نویس‌های محلی ممکن نشد: $error');
      }
    }
  }

  Future<void> _submitLocalAdDraft(Map<String, dynamic> draft) async {
    if (busy) return;
    final userId = api.currentUser?['id']?.toString();
    if (userId == null || userId.isEmpty || !api.configured || !api.isLoggedIn) {
      message('برای ارسال پیش‌نویس، اتصال سرور و ورود به همان حساب لازم است.');
      return;
    }
    final ownerKey = 'gapino_ad_drafts_$userId';
    if (ownerKey != _localDraftsKey) {
      message('حساب کاربری تغییر کرده است؛ فهرست را دوباره بارگذاری کنید.');
      return;
    }
    final image = TextEditingController(text: draft['image_url']?.toString() ?? '');
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text('ارسال پیش‌نویس به بازار'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(draft['title']?.toString() ?? ''),
            const SizedBox(height: 8),
            TextField(
              controller: image,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'نشانی تصویر HTTPS'),
            ),
            const SizedBox(height: 8),
            const Text('پس از ثبت موفق، پیش‌نویس از حافظه محلی همین حساب حذف می‌شود. ثبت آگهی به معنی پرداخت یا انتشار نیست.'),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('ارسال')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      // The active account may change while the confirmation dialog is open.
      // Recheck before making the authenticated server request.
      if (ownerKey != _localDraftsKey ||
          api.currentUser?['id']?.toString() != userId) {
        message('حساب کاربری هنگام تأیید تغییر کرده است؛ پیش‌نویس ارسال نشد.');
        return;
      }
      final imageUrl = image.text.trim();
      final uri = Uri.tryParse(imageUrl);
      final title = draft['title']?.toString().trim() ?? '';
      final description = draft['description']?.toString().trim() ?? '';
      final hours = int.tryParse(draft['duration_hours']?.toString() ?? '') ?? 0;
      if (title.isEmpty || title.length > 120 ||
          description.isEmpty || description.length > 1200 ||
          ![12, 24, 36].contains(hours) ||
          imageUrl.length > 2048 || uri == null ||
          uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
        message('اطلاعات پیش‌نویس یا نشانی تصویر معتبر نیست؛ تصویر HTTPS و مدت ۱۲، ۲۴ یا ۳۶ ساعت لازم است.');
        return;
      }
      setState(() => busy = true);
      try {
        final draftCreatedAt = draft['created_at']?.toString() ?? '';
        final draftTimestamp = DateTime.tryParse(draftCreatedAt);
        if (draftTimestamp == null) {
          message('زمان ثبت پیش‌نویس معتبر نیست؛ پیش‌نویس را دوباره ذخیره کنید.');
          return;
        }
        // ISO timestamps may contain characters rejected by the API's
        // idempotency-key contract. A numeric suffix stays stable on retries.
        final requestKey =
            'ad-draft:${draftTimestamp.toUtc().microsecondsSinceEpoch}';
        final result = await api.submitAdvertisement(
          title: title,
          description: description,
          imageUrl: imageUrl,
          durationHours: hours,
          idempotencyKey: requestKey,
        );
        final prefs = await SharedPreferences.getInstance();
        if (ownerKey != _localDraftsKey || api.currentUser?['id']?.toString() != userId) {
          message('آگهی ثبت شد، اما حساب تغییر کرده است؛ پیش‌نویس محلی دست‌نخورده باقی ماند.');
          return;
        }
        final raw = prefs.getString(ownerKey);
        final latest = raw == null
            ? <Map<String, dynamic>>[]
            : (jsonDecode(raw) as List)
                .map((item) => Map<String, dynamic>.from(item as Map))
                .toList();
        final createdAt = draft['created_at']?.toString();
        final removeIndex = latest.indexWhere((item) =>
            createdAt != null && createdAt.isNotEmpty
                ? item['created_at']?.toString() == createdAt
                : item['title']?.toString() == title &&
                    item['description']?.toString() == description);
        if (removeIndex < 0) {
          // The server accepted the request, but the local draft changed or
          // disappeared while the request was in flight. Never rewrite the
          // current account's newer draft list from a stale snapshot.
          if (mounted) {
            message('آگهی در سرور ثبت شد، اما پیش‌نویس محلی در این فاصله تغییر کرده است؛ فهرست محلی دست‌نخورده باقی ماند.');
            setState(reload);
          }
          return;
        }
        latest.removeAt(removeIndex);
        final persisted = await prefs.setString(ownerKey, jsonEncode(latest));
        if (!persisted) {
          if (mounted) {
            message('آگهی در سرور ثبت شد، اما پاک‌سازی پیش‌نویس روی گوشی ذخیره نشد؛ تلاش مجدد با همان شناسه، آگهی تکراری نمی‌سازد.');
            setState(reload);
          }
          return;
        }
        if (!mounted) return;
        // SharedPreferences persistence yields asynchronously. The write is
        // scoped to the original owner's key, but never publish that owner's
        // list into the UI if another account became active meanwhile.
        if (ownerKey != _localDraftsKey ||
            api.currentUser?['id']?.toString() != userId) {
          message('پیش‌نویس حساب قبلی به‌روزرسانی شد؛ فهرست حساب فعلی تغییر نکرد.');
          return;
        }
        setState(() { _localAdDrafts = latest; reload(); });
        final ad = result['advertisement'];
        final status = ad is Map ? (ad['status'] ?? 'pending_payment').toString() : 'pending_payment';
        message('پیش‌نویس به سرور ارسال شد؛ وضعیت: $status. پرداخت و انتشار هنوز جداگانه تأیید نشده‌اند.');
      } catch (error) {
        message('ارسال انجام نشد؛ پیش‌نویس محلی حفظ شد تا دوباره تلاش کنی: $error');
      } finally {
        if (mounted) setState(() => busy = false);
      }
    } finally {
      image.dispose();
    }
  }

  Future<void> _deleteLocalAdDraft(Map<String, dynamic> draft) async {
    final ownerId = api.currentUser?['id']?.toString();
    if (!api.isLoggedIn || ownerId == null || ownerId.isEmpty) {
      message('برای مدیریت پیش‌نویس‌ها، ورود به حساب لازم است.');
      return;
    }
    final ownerKey = 'gapino_ad_drafts_$ownerId';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('حذف پیش‌نویس محلی'),
        content: const Text('این پیش‌نویس از حافظه همین دستگاه حذف می‌شود.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    if (!api.isLoggedIn || ownerId != api.currentUser?['id']?.toString() ||
        ownerKey != _localDraftsKey) {
      message('حساب کاربری تغییر کرده است؛ حذف انجام نشد.');
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || !api.isLoggedIn ||
          ownerId != api.currentUser?['id']?.toString() ||
          ownerKey != _localDraftsKey) {
        return;
      }
      final raw = prefs.getString(ownerKey);
      final latest = raw == null
          ? <Map<String, dynamic>>[]
          : (jsonDecode(raw) as List)
              .map((item) => Map<String, dynamic>.from(item as Map))
              .toList();
      final createdAt = draft['created_at']?.toString();
      final title = draft['title']?.toString();
      final description = draft['description']?.toString();
      final next = latest.where((item) {
        if (createdAt != null && createdAt.isNotEmpty) {
          return item['created_at']?.toString() != createdAt;
        }
        return item['title']?.toString() != title ||
            item['description']?.toString() != description;
      }).toList();
      if (next.length == latest.length) {
        message('این پیش‌نویس دیگر در فهرست محلی وجود ندارد.');
        await _loadLocalAdDrafts();
        return;
      }
      final persisted = await prefs.setString(ownerKey, jsonEncode(next));
      if (!persisted || !mounted ||
          ownerId != api.currentUser?['id']?.toString() ||
          ownerKey != _localDraftsKey) {
        message('حذف پیش‌نویس ذخیره نشد؛ دوباره تلاش کن.');
        return;
      }
      setState(() => _localAdDrafts = next);
      message('پیش‌نویس محلی حذف شد.');
    } catch (error) {
      if (mounted && ownerId == api.currentUser?['id']?.toString()) {
        message('حذف پیش‌نویس انجام نشد: $error');
      }
    }
  }

  Widget _localDraftsSection() {
    if (_loadingLocalDrafts) {
      return const Card(child: Padding(
        padding: EdgeInsets.all(14),
        child: LinearProgressIndicator(),
      ));
    }
    if (_localAdDrafts.isEmpty) return const SizedBox.shrink();
    return Card(
      color: panel,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('پیش‌نویس‌های ذخیره‌شده روی گوشی', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          const Text('ارسال به سرور، پرداخت یا انتشار خودکار ایجاد نمی‌کند.'),
          ..._localAdDrafts.map((draft) => ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(draft['title']?.toString() ?? 'آگهی بدون عنوان'),
            subtitle: Text('${draft['duration_hours'] ?? '—'} ساعت • پیش‌نویس محلی'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'ارسال به سرور',
                  onPressed: busy ? null : () => _submitLocalAdDraft(draft),
                  icon: const Icon(Icons.cloud_upload_outlined),
                ),
                IconButton(
                  tooltip: 'حذف پیش‌نویس',
                  onPressed: busy ? null : () => _deleteLocalAdDraft(draft),
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white60),
                ),
              ],
            ),
          )),
        ]),
      ),
    );
  }

  String _adExpiryLabel(dynamic value) {
    final expiry = DateTime.tryParse(value?.toString() ?? '');
    if (expiry == null) return 'زمان پایان نمایش نامشخص است';
    final remaining = expiry.toLocal().difference(DateTime.now());
    if (remaining.isNegative || remaining.inSeconds == 0) return 'زمان نمایش به پایان رسیده';
    if (remaining.inHours >= 1) {
      final hours = remaining.inHours;
      final minutes = remaining.inMinutes.remainder(60);
      return 'پایان نمایش تا $hours ساعت و $minutes دقیقه دیگر';
    }
    return 'پایان نمایش تا ${remaining.inMinutes.clamp(1, 59)} دقیقه دیگر';
  }

  void message(String s){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(s)));}
  Future<void> submitAd() async {
    final ownerId = api.currentUser?['id']?.toString();
    if (!api.isLoggedIn || ownerId == null || ownerId.isEmpty || !api.configured) {
      message('برای ثبت آگهی، ورود به حساب و اتصال سرور لازم است.');
      return;
    }
    final t = TextEditingController();
    final d = TextEditingController();
    final i = TextEditingController();
    var hours = 12;
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => StatefulBuilder(
          builder: (c, refresh) => AlertDialog(
            backgroundColor: panel,
            title: const Text('ثبت آگهی تصویری'),
            content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: t, maxLength: 120,
                    decoration: const InputDecoration(labelText: 'عنوان')),
                TextField(controller: d, maxLength: 1200, maxLines: 3,
                    decoration: const InputDecoration(labelText: 'شرح آگهی')),
                TextField(controller: i, keyboardType: TextInputType.url,
                    decoration: const InputDecoration(labelText: 'نشانی تصویر (HTTPS الزامی)')),
                DropdownButtonFormField<int>(
                  value: hours,
                  decoration: const InputDecoration(labelText: 'مدت نمایش'),
                  items: const [12, 24, 36]
                      .map((v) => DropdownMenuItem(value: v, child: Text('$v ساعت')))
                      .toList(),
                  onChanged: (v) { if (v != null) refresh(() => hours = v); },
                ),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('لغو')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('ثبت درخواست')),
            ],
          ),
        ),
      );
      if (ok != true || !mounted) return;
      if (!api.isLoggedIn || ownerId != api.currentUser?['id']?.toString()) {
        message('حساب کاربری هنگام باز بودن فرم تغییر کرده است؛ آگهی ارسال نشد.');
        return;
      }
      final title = t.text.trim();
      final description = d.text.trim();
      final imageUrl = i.text.trim();
      final imageUri = Uri.tryParse(imageUrl);
      if (title.isEmpty || title.length > 120 ||
          description.isEmpty || description.length > 1200 ||
          imageUrl.length > 2048 || imageUri == null ||
          imageUri.scheme != 'https' || imageUri.host.isEmpty ||
          imageUri.userInfo.isNotEmpty) {
        message('عنوان، شرح و نشانی تصویر HTTPS معتبر الزامی است.');
        return;
      }
      setState(() => busy = true);
      try {
        final requestKey = 'ad-form:$ownerId:${DateTime.now().microsecondsSinceEpoch}';
        final result = await api.submitAdvertisement(
          title: title,
          description: description,
          imageUrl: imageUrl,
          durationHours: hours,
          idempotencyKey: requestKey,
        );
        if (!mounted || !api.isLoggedIn ||
            ownerId != api.currentUser?['id']?.toString()) {
          return;
        }
        final ad = result['advertisement'];
        final status = ad is Map ? (ad['status'] ?? 'pending_payment').toString() : 'pending_payment';
        message(result['message']?.toString() ??
            'درخواست ثبت شد؛ وضعیت فعلی: $status. انتشار تا تأیید پرداخت و مدیر انجام نمی‌شود.');
        if (mounted) setState(reload);
      } catch (error) {
        message('ثبت آگهی انجام نشد: $error');
      } finally {
        if (mounted) setState(() => busy = false);
      }
    } finally {
      t.dispose();
      d.dispose();
      i.dispose();
    }
  }
  Future<void> submitService() async {
    final ownerId = api.currentUser?['id']?.toString();
    if (!api.isLoggedIn || ownerId == null || ownerId.isEmpty || !api.configured) {
      message('برای ثبت خدمت، ورود به حساب و اتصال سرور لازم است.');
      return;
    }
    final title = TextEditingController();
    final category = TextEditingController();
    final description = TextEditingController();
    final contact = TextEditingController();
    final price = TextEditingController();
    try {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: panel,
          title: const Text('ثبت خدمت یا کسب‌وکار'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, maxLength: 120,
                  decoration: const InputDecoration(labelText: 'عنوان خدمت')),
              TextField(controller: category, maxLength: 60,
                  decoration: const InputDecoration(labelText: 'دسته‌بندی')),
              TextField(controller: description, maxLength: 1600, maxLines: 3,
                  decoration: const InputDecoration(labelText: 'توضیحات')),
              TextField(controller: contact, maxLength: 300,
                  decoration: const InputDecoration(labelText: 'راه تماس')),
              TextField(controller: price, maxLength: 80,
                  decoration: const InputDecoration(labelText: 'قیمت (اختیاری)')),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('لغو'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('ارسال برای بررسی'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
      if (!api.isLoggedIn || ownerId != api.currentUser?['id']?.toString()) {
        message('حساب کاربری هنگام باز بودن فرم تغییر کرده است؛ خدمت ارسال نشد.');
        return;
      }

      final titleValue = title.text.trim();
      final categoryValue = category.text.trim();
      final descriptionValue = description.text.trim();
      final contactValue = contact.text.trim();
      final priceValue = price.text.trim();
      if (titleValue.isEmpty || titleValue.length > 120 ||
          categoryValue.isEmpty || categoryValue.length > 60 ||
          descriptionValue.isEmpty || descriptionValue.length > 1600 ||
          contactValue.isEmpty || contactValue.length > 300 ||
          priceValue.length > 80) {
        message('عنوان، دسته‌بندی، توضیحات و راه تماس الزامی‌اند؛ طول فیلدها را بررسی کنید.');
        return;
      }

      setState(() => busy = true);
      try {
        final requestKey = 'service-form:$ownerId:${DateTime.now().microsecondsSinceEpoch}';
        final result = await api.submitService(
          title: titleValue,
          category: categoryValue,
          description: descriptionValue,
          contact: contactValue,
          priceLabel: priceValue,
          idempotencyKey: requestKey,
        );
        if (!mounted || !api.isLoggedIn ||
            ownerId != api.currentUser?['id']?.toString()) {
          return;
        }
        message(result['message']?.toString() ??
            'درخواست خدمت برای بررسی مدیر ثبت شد.');
        if (mounted) setState(reload);
      } catch (error) {
        message('ثبت خدمت انجام نشد: $error');
      } finally {
        if (mounted) setState(() => busy = false);
      }
    } finally {
      title.dispose();
      category.dispose();
      description.dispose();
      contact.dispose();
      price.dispose();
    }
  }

  Future<void> editPrices() async {
    final ownerId = api.currentUser?['id']?.toString();
    if (!api.isLoggedIn || ownerId == null || ownerId.isEmpty || !admin) {
      message('برای تغییر تعرفه‌ها، ورود مدیر معتبر لازم است.');
      return;
    }
    final a=TextEditingController(text:'0'), b=TextEditingController(text:'0'), d=TextEditingController(text:'0');
    final gm=TextEditingController(text:'0'), gy=TextEditingController(text:'0');
    try {
      final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(backgroundColor:panel,title:const Text('تعرفه تبلیغات و Gold'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        TextField(controller:a,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تبلیغ ۱۲ ساعت (ریال)')),
        TextField(controller:b,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تبلیغ ۲۴ ساعت (ریال)')),
        TextField(controller:d,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'تبلیغ ۳۶ ساعت (ریال)')),
        const Divider(),
        TextField(controller:gm,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Gold ماهانه (ریال)')),
        TextField(controller:gy,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Gold سالانه (ریال)')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('لغو')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('ذخیره'))]));
      if(ok!=true || !mounted) return;
      if (!api.isLoggedIn || ownerId != api.currentUser?['id']?.toString() || !admin) {
        message('حساب یا سطح دسترسی هنگام باز بودن فرم تغییر کرده است؛ ذخیره لغو شد.');
        return;
      }
      final prices={'12':int.tryParse(a.text)??-1,'24':int.tryParse(b.text)??-1,'36':int.tryParse(d.text)??-1};
      final mp=int.tryParse(gm.text)??-1, yp=int.tryParse(gy.text)??-1;
      if(prices.values.any((v)=>v<=0)||mp<=0||yp<=0){message('همه تعرفه‌ها باید بیشتر از صفر باشند.');return;}
      await api.adminSaveRevenuePrices(adPrices:prices,goldPlans:[
        {'code':'gold_monthly','title':'Gold ماهانه','days':30,'price':mp},
        {'code':'gold_yearly','title':'Gold سالانه','days':365,'price':yp},
      ]);
      if (!mounted || !api.isLoggedIn || ownerId != api.currentUser?['id']?.toString()) return;
      message('تعرفه‌ها ذخیره شدند.');setState(reload);
    }catch(e){
      if (mounted && ownerId == api.currentUser?['id']?.toString()) message(e.toString());
    } finally {
      a.dispose(); b.dispose(); d.dispose(); gm.dispose(); gy.dispose();
    }
  }

  bool get admin=>api.currentUser?['is_admin']==true||api.currentUser?['is_admin']==1;
  @override
  Widget build(BuildContext context){
    _syncDraftOwnerForBuild();
    if(!_ready) return const Center(child:CircularProgressIndicator());
    if(!api.configured) return const AdvertisingOfflineHub(reason:'اتصال سرور هنوز برقرار نیست. می‌توانی آگهی را به‌صورت پیش‌نویس ذخیره کنی؛ برای انتشار عمومی و مدیریت تعرفه‌ها، اتصال سرور لازم است.');
    if(!api.isLoggedIn) return const AdvertisingOfflineHub(reason:'برای ثبت و انتشار عمومی آگهی، ابتدا وارد حساب کاربری شو. پیش‌نویس‌ها تا آن زمان روی همین گوشی نگهداری می‌شوند.');
    return Directionality(textDirection:TextDirection.rtl,child:RefreshIndicator(onRefresh:_refreshRevenueHub,child:ListView(padding:const EdgeInsets.all(14),children:[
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
      _localDraftsSection(),
      adsSection(),
      section('خدمات منتشرشده',services,'title',() => setState(() => services = api.services())),
      if(admin)adminPanel(),
      if(busy)const LinearProgressIndicator(),
      const Text('پرداخت واقعی هنوز فعال نیست. تا اتصال درگاه معتبر، مبلغی دریافت نمی‌شود و آگهی‌ها منتشر نخواهند شد.',style:TextStyle(color:Colors.orangeAccent,fontSize:12)),
    ])));
  }
  Future<void> checkout(String plan)async{try{await api.revenueCheckout('gold',planCode:plan);}catch(e){message(e.toString());}}
  Widget card(IconData icon,String title,String sub,VoidCallback tap)=>Card(
    color: panel,
    elevation: 3,
    shadowColor: Colors.black.withValues(alpha: .28),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: gold.withValues(alpha: .20)),
    ),
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: busy ? null : tap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight, end: Alignment.bottomLeft,
                colors: [Color(0xFF76502A), Color(0xFF33251D)],
              ),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: gold.withValues(alpha: .38)),
            ),
            child: Icon(icon, color: gold, size: 23),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
              const SizedBox(height: 4),
              Text(sub, style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.5)),
            ],
          )),
          Icon(Icons.arrow_back_ios_new_rounded, color: gold.withValues(alpha: .8), size: 16),
        ]),
      ),
    ),
  );
  Widget adsSection()=>FutureBuilder<List<Map<String,dynamic>>>(future:ads,builder:(c,s)=>Card(color:panel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
    Text('آگهی‌های فعال',style:TextStyle(color:gold,fontWeight:FontWeight.bold)),
    if (s.hasData) Builder(builder: (context) {
      final allAds = s.data!;
      final activeCount = allAds.where((ad) => ad['status']?.toString() == 'active').length;
      final pendingCount = allAds.where((ad) => ad['status']?.toString() == 'pending').length;
      return Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 4),
        child: Wrap(spacing: 8, runSpacing: 6, children: [
          Chip(
            avatar: const Icon(Icons.campaign_outlined, size: 16),
            label: Text('کل موارد: ${allAds.length}'),
            visualDensity: VisualDensity.compact,
          ),
          Chip(
            avatar: const Icon(Icons.check_circle_outline, size: 16),
            label: Text('فعال: $activeCount'),
            visualDensity: VisualDensity.compact,
          ),
          Chip(
            avatar: const Icon(Icons.hourglass_empty_rounded, size: 16),
            label: Text('در انتظار: $pendingCount'),
            visualDensity: VisualDensity.compact,
          ),
        ]),
      );
    }),
    if(s.hasError) ...[
      Text(s.error.toString(), style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: () => setState(() => ads = api.advertisements()),
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('بارگذاری دوباره آگهی‌ها'),
        ),
      ),
    ],
    if(s.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),
    if(s.hasData&&s.data!.isEmpty)const Text('آگهی فعالی برای نمایش وجود ندارد.'),
    ...?s.data?.map((a)=>Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      ClipRRect(borderRadius:BorderRadius.circular(12),child:Image.network(a['image_url'].toString(),height:150,width:double.infinity,fit:BoxFit.cover,errorBuilder:(c,e,st)=>Container(height:100,color:Colors.black26,child:const Center(child:Icon(Icons.broken_image))))),
      const SizedBox(height:8),
      Text(a['title'].toString(),style:const TextStyle(fontWeight:FontWeight.bold)),
      Text(a['description'].toString()),
      Text(a['duration_hours'].toString()+' ساعت • '+a['price'].toString()+' ریال',style:TextStyle(color:gold,fontSize:12)),
      const SizedBox(height: 4),
      Row(children: [
        const Icon(Icons.schedule_rounded, size: 14, color: Colors.white54),
        const SizedBox(width: 5),
        Expanded(child: Text(_adExpiryLabel(a['expires_at']), style: const TextStyle(color: Colors.white54, fontSize: 11))),
      ]),
    ]))),
  ]))));
  Widget section(
    String title,
    Future<List<Map<String,dynamic>>> f,
    String field,
    VoidCallback onRetry,
  ) => FutureBuilder<List<Map<String,dynamic>>>(
    future: f,
    builder: (c, s) => Card(
      color: panel,
      elevation: 2,
      margin: const EdgeInsets.symmetric(vertical: 7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(19),
        side: BorderSide(color: gold.withValues(alpha: .16)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
            if (s.hasError) ...[
              Text(s.error.toString(), style: const TextStyle(color: Colors.orangeAccent, fontSize: 11)),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('بارگذاری دوباره خدمات'),
                ),
              ),
            ],
            if (s.connectionState == ConnectionState.waiting) const LinearProgressIndicator(),
            if (s.hasData && s.data!.isEmpty) const Text('موردی برای نمایش نیست.'),
            ...?s.data?.map((v) => ListTile(
              title: Text(v[field].toString()),
              subtitle: Text((v['status'] ?? v['category'] ?? '').toString()),
            )),
          ],
        ),
      ),
    ),
  );
  Widget adminPanel()=>FutureBuilder<Map<String,dynamic>>(future:_adminRevenueFuture ??= api.adminRevenue(),builder:(c,s){
    if(s.hasError)return Card(color:panel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('پنل مدیریت'),
      Text(s.error.toString()),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(
        onPressed:busy ? null : () => setState(() => _adminRevenueFuture = api.adminRevenue()),
        icon:const Icon(Icons.refresh_rounded),label:const Text('تلاش دوباره'),
      )),
    ])));
    if(!s.hasData)return Card(color:panel,child:const LinearProgressIndicator());
    final a=(s.data!['ads'] as List? ??[]).map((e)=>Map<String,dynamic>.from(e)).toList();
    final v=(s.data!['services'] as List? ??[]).map((e)=>Map<String,dynamic>.from(e)).toList();
    return Card(color:panel,child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('پنل مدیریت درآمد',style:TextStyle(color:gold,fontSize:18,fontWeight:FontWeight.bold)),
      const Text('مجوز مدیر در سمت سرور کنترل می‌شود.'),
      Align(alignment:Alignment.centerRight,child:TextButton.icon(onPressed:editPrices,icon:const Icon(Icons.price_change),label:const Text('تغییر تعرفه تبلیغات'))),
      ...a.map((x)=>ListTile(title:Text(x['title'].toString()),subtitle:Text('آگهی: '+x['status'].toString()),trailing:PopupMenuButton<String>(onSelected:(z)=>setStatus('ads',x['id'].toString(),z),itemBuilder:(_)=>const [PopupMenuItem(value:'active',child:Text('انتشار پس از تأیید پرداخت درگاه')),PopupMenuItem(value:'rejected',child:Text('رد')),PopupMenuItem(value:'paused',child:Text('توقف'))]))),
      ...v.map((x)=>ListTile(title:Text(x['title'].toString()),subtitle:Text('خدمت: '+x['status'].toString()),trailing:PopupMenuButton<String>(onSelected:(z)=>setStatus('services',x['id'].toString(),z),itemBuilder:(_)=>const [PopupMenuItem(value:'active',child:Text('تأیید')),PopupMenuItem(value:'rejected',child:Text('رد')),PopupMenuItem(value:'paused',child:Text('توقف'))]))),
    ])));
  });
  Future<void> setStatus(String kind,String id,String status) async {
    if (busy) return;
    final ownerId = api.currentUser?['id']?.toString();
    if (!api.isLoggedIn || ownerId == null || ownerId.isEmpty) {
      message('برای انجام عملیات مدیریتی، ورود معتبر لازم است.');
      return;
    }
    if (!const {'ads','services'}.contains(kind) ||
        id.trim().isEmpty ||
        !const {'active','rejected','paused'}.contains(status)) {
      message('نوع یا شناسه عملیات مدیریتی معتبر نیست.');
      return;
    }
    if (kind == 'ads' && status == 'active') {
      message('انتشار آگهی فقط پس از تأیید پرداخت در سمت سرور امکان‌پذیر است.');
    }
    setState(() => busy = true);
    try {
      await api.adminSetRevenueStatus(kind, id, status);
      if (!mounted || ownerId != api.currentUser?['id']?.toString()) return;
      setState(() {
        reload();
        _adminRevenueFuture = api.adminRevenue();
      });
    } catch (error) {
      if (mounted && ownerId == api.currentUser?['id']?.toString()) {
        message(error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}
