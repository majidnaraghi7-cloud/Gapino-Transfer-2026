import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/supabase_advertisement_service.dart';
import '../services/supabase_auth_service.dart';
import '../services/supabase_wallet_service.dart';

const _adGold = Color(0xFFD6AD55);
const _adPanel = Color(0xFF1A1416);

class AdvertisementManagementPage extends StatefulWidget {
  const AdvertisementManagementPage({super.key});
  @override
  State<AdvertisementManagementPage> createState() => _AdvertisementManagementPageState();
}

class _AdvertisementManagementPageState extends State<AdvertisementManagementPage>
    with WidgetsBindingObserver {
  static const _legacyPendingStorageKey = 'gapino.ad.checkout.pending.v1';
  late final String? _ownerId;
  String get _pendingStorageKey => 'gapino.ad.checkout.pending.v2.${_ownerId ?? 'signed_out'}';
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _category = TextEditingController(text: 'کسب‌وکار');
  final _imageUrl = TextEditingController();
  final _destinationUrl = TextEditingController();
  final _contact = TextEditingController();
  final _packageKey = TextEditingController();
  final _packageTitle = TextEditingController();
  final _packageDescription = TextEditingController();
  final _packagePrice = TextEditingController();
  final _packageDuration = TextEditingController(text: '24');
  String? _editingPackageId;
  String _placement = 'feed';
  bool _packageActive = false;
  bool _busy = false;
  late Future<List<Map<String, dynamic>>> _adsFuture;
  late Future<List<Map<String, dynamic>>> _packagesFuture;
  late Future<List<Map<String, dynamic>>> _campaignsFuture;
  late Future<bool> _ownerFuture;
  final Map<String, String> _pendingKeys = {};
  final Map<String, String> _pendingOrders = {};
  SupabaseAdvertisementService get _service => SupabaseAdvertisementService.instance;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    WidgetsBinding.instance.addObserver(this);
    _load();
    _restorePending();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _title.dispose(); _description.dispose(); _category.dispose();
    _imageUrl.dispose(); _destinationUrl.dispose(); _contact.dispose();
    _packageKey.dispose(); _packageTitle.dispose(); _packageDescription.dispose();
    _packagePrice.dispose(); _packageDuration.dispose();
    super.dispose();
  }

  void _load() {
    _adsFuture = _service.myAdvertisements();
    _packagesFuture = _service.packages();
    _campaignsFuture = _service.myCampaigns();
    _ownerFuture = _service.isOwner();
  }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait([_adsFuture, _packagesFuture, _campaignsFuture, _ownerFuture]);
  }

  Future<void> _restorePending() async {
    try {
      final ownerId = _ownerId;
      if (ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_pendingStorageKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            if (entry.key is String && entry.value is Map) {
              final values = entry.value as Map;
              if (values['key'] is String) _pendingKeys[entry.key as String] = values['key'] as String;
              if (values['order'] is String) _pendingOrders[entry.key as String] = values['order'] as String;
            }
          }
        }
      }
      await _reconcilePending();
    } catch (_) {}
  }

  Future<void> _persistPending() async {
    final ownerId = _ownerId;
    if (ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    final prefs = await SharedPreferences.getInstance();
    if (SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    final data = <String, dynamic>{};
    for (final id in _pendingKeys.keys) {
      data[id] = {'key': _pendingKeys[id], 'order': _pendingOrders[id]};
    }
    await prefs.setString(_pendingStorageKey, jsonEncode(data));
  }

  Future<void> _reconcilePending() async {
    final ownerId = _ownerId;
    if (ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    final finished = <String>[];
    for (final entry in Map<String, String>.from(_pendingOrders).entries) {
      if (SupabaseAuthService.instance.currentUser?.id != ownerId) return;
      try {
        final status = await _service.orderStatus(entry.value);
        if (status == 'paid' || status == 'failed' || status == 'cancelled' || status == 'refunded') {
          finished.add(entry.key);
        }
      } catch (_) {}
    }
    for (final id in finished) {
      _pendingKeys.remove(id);
      _pendingOrders.remove(id);
    }
    if (finished.isNotEmpty) await _persistPending();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reconcilePending();
      _refresh();
    }
  }

  void _message(String value) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _submitAdvertisement() async {
    if (_busy) return;
    if (_title.text.trim().length < 3 || _description.text.trim().isEmpty || _category.text.trim().length < 2) {
      _message('عنوان، توضیحات و دسته‌بندی را کامل کن.');
      return;
    }
    for (final url in [_imageUrl.text.trim(), _destinationUrl.text.trim()]) {
      if (url.isNotEmpty && !url.startsWith('https://')) {
        _message('نشانی تصویر و مقصد باید با https:// شروع شود.');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      final id = await _service.createAdvertisement(
        title: _title.text, description: _description.text, category: _category.text,
        imageUrl: _imageUrl.text, destinationUrl: _destinationUrl.text,
        contactDetails: _contact.text,
      );
      await _service.submitForReview(id);
      _title.clear(); _description.clear(); _imageUrl.clear(); _destinationUrl.clear(); _contact.clear();
      await _refresh();
      _message('آگهی ثبت شد و برای بررسی مدیران ارسال شد.');
    } catch (error) {
      _message('ثبت آگهی انجام نشد: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startCampaign(String advertisementId, Map<String, dynamic> package) async {
    final ownerId = _ownerId;
    if (_busy || ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    setState(() => _busy = true);
    try {
      final campaignId = await _service.createCampaign(advertisementId: advertisementId, package: package);
      if (!mounted || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
      final key = _pendingKeys.putIfAbsent(campaignId, SupabaseWalletService.instance.createRequestId);
      await _persistPending();
      final session = await _service.startCampaignCheckout(campaignId: campaignId, idempotencyKey: key);
      if (!mounted || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
      _pendingOrders[campaignId] = session.orderId;
      await _persistPending();
      final launched = await launchUrl(session.redirectUrl, mode: LaunchMode.externalApplication);
      if (!launched) throw StateError('مرورگر برای بازکردن درگاه در دسترس نیست.');
      _message('پرداخت تبلیغ را تکمیل کن؛ آگهی فقط پس از تأیید پرداخت سرور فعال می‌شود.');
    } catch (error) {
      _message('شروع پرداخت تبلیغ انجام نشد: $error');
    } finally {
      if (mounted) {
        await _refresh();
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _savePackage() async {
    final priceToman = int.tryParse(_packagePrice.text.trim());
    final hours = int.tryParse(_packageDuration.text.trim());
    if (_packageKey.text.trim().isEmpty || _packageTitle.text.trim().isEmpty ||
        priceToman == null || priceToman < 1000 || hours == null || hours < 1 || hours > 8760) {
      _message('نام بسته، عنوان، مدت ۱ تا ۸۷۶۰ ساعت و مبلغ را به تومان وارد کن.');
      return;
    }
    setState(() => _busy = true);
    try {
      await _service.savePackage(
        packageId: _editingPackageId,
        packageKey: _packageKey.text, title: _packageTitle.text,
        description: _packageDescription.text, durationHours: hours,
        priceIrr: priceToman * 10, placement: _placement, active: _packageActive,
      );
      _packageKey.clear(); _packageTitle.clear(); _packageDescription.clear(); _packagePrice.clear();
      _packageDuration.text = '24'; _editingPackageId = null;
      await _refresh();
      _message('بسته تبلیغاتی ذخیره شد.');
    } catch (error) {
      _message('ذخیره تعرفه انجام نشد: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _editPackage(Map<String, dynamic> package) {
    setState(() {
      _editingPackageId = package['id']?.toString();
      _packageKey.text = package['package_key']?.toString() ?? '';
      _packageTitle.text = package['title']?.toString() ?? '';
      _packageDescription.text = package['description']?.toString() ?? '';
      _packageDuration.text = package['duration_hours']?.toString() ?? '24';
      _packagePrice.text = (((package['price_irr'] as num?)?.toInt() ?? 0) ~/ 10).toString();
      _placement = package['placement']?.toString() ?? 'feed';
      _packageActive = package['is_active'] == true;
    });
  }

  Future<void> _campaignAction(String id, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _service.manageCampaign(id, action);
      await _refresh();
      _message(action == 'pause' ? 'کمپین متوقف شد.' : action == 'resume' ? 'کمپین ادامه یافت.' : 'کمپین پایان داده شد.');
    } catch (error) {
      _message('عملیات کمپین انجام نشد: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _renewCampaign(String advertisementId) async {
    final packages = (await _packagesFuture).where((item) => item['is_active'] == true).toList();
    if (packages.isEmpty || !mounted) {
      _message('بسته فعالی برای تمدید وجود ندارد.');
      return;
    }
    final selected = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text('انتخاب تعرفه تمدید')),
          ...packages.map((item) => ListTile(
            title: Text(item['title']?.toString() ?? 'بسته تبلیغاتی'),
            subtitle: Text(item['duration_hours'].toString() + ' ساعت • ' + (((item['price_irr'] as num?)?.toInt() ?? 0) ~/ 10).toString() + ' تومان'),
            onTap: () => Navigator.pop(sheetContext, item),
          )),
        ]),
      ),
    );
    if (selected != null && mounted) await _startCampaign(advertisementId, selected);
  }
  String _statusLabel(String value) => switch (value) {
    'draft' => 'پیش‌نویس',
    'pending_review' => 'در انتظار بررسی',
    'approved' => 'تأیید شده',
    'rejected' => 'نیازمند اصلاح',
    'paused' => 'متوقف',
    'expired' => 'پایان‌یافته',
    'awaiting_payment' => 'در انتظار پرداخت',
    'active' => 'فعال',
    'scheduled' => 'زمان‌بندی‌شده',
    'completed' => 'تکمیل‌شده',
    'cancelled' => 'لغوشده',
    _ => value,
  };

  Widget _section(String title, Widget child) => Card(
    color: _adPanel,
    margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: _adGold, fontWeight: FontWeight.bold, fontSize: 17)),
        const SizedBox(height: 10), child,
      ]),
    ),
  );

  Widget _field(TextEditingController controller, String label, {int lines = 1, TextInputType? keyboard}) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(controller: controller, maxLines: lines, keyboardType: keyboard,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
    );

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refresh,
    child: ListView(
      padding: const EdgeInsets.only(bottom: 24, top: 8),
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('تبلیغات گپینو', style: TextStyle(color: _adGold, fontSize: 22, fontWeight: FontWeight.bold)),
            Text('ثبت آگهی، بررسی مدیران و فعال‌سازی با پرداخت امن'),
          ]),
        ),
        _section('ثبت آگهی کسب‌وکار', Column(children: [
          _field(_title, 'عنوان آگهی'),
          _field(_description, 'توضیحات', lines: 3),
          _field(_category, 'دسته‌بندی'),
          _field(_imageUrl, 'نشانی تصویر (اختیاری، HTTPS)'),
          _field(_destinationUrl, 'نشانی مقصد یا وب‌سایت (اختیاری، HTTPS)'),
          _field(_contact, 'راه ارتباطی (اختیاری)'),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: _busy ? null : _submitAdvertisement,
            icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.send),
            label: const Text('ثبت و ارسال برای بررسی'),
          )),
          const SizedBox(height: 6),
          const Text('آگهی پس از تأیید مدیر و انتخاب تعرفه، آماده پرداخت و انتشار می‌شود.',
            style: TextStyle(color: Colors.white60, fontSize: 12)),
        ])),
        _section('آگهی‌های من', FutureBuilder<List<Map<String, dynamic>>>(
          future: _adsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
            if (snapshot.hasError) return const Text('دریافت آگهی‌ها با خطا روبه‌رو شد.');
            final ads = snapshot.data ?? const <Map<String, dynamic>>[];
            if (ads.isEmpty) return const Text('هنوز آگهی ثبت نکرده‌ای.');
            return FutureBuilder<List<Map<String, dynamic>>>(
              future: _packagesFuture,
              builder: (context, packageSnapshot) {
                final packages = (packageSnapshot.data ?? const <Map<String, dynamic>>[])
                    .where((p) => p['is_active'] == true).toList();
                return Column(children: ads.map((ad) {
                  final adId = ad['id'].toString();
                  final status = ad['status']?.toString() ?? 'draft';
                  final image = ad['image_url']?.toString() ?? '';
                  return Container(
                    width: double.infinity, margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(12)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      if (image.startsWith('https://'))
                        ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.network(
                          image, height: 120, width: double.infinity, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(height: 60, child: Center(child: Text('تصویر در دسترس نیست'))),
                        )),
                      Text(ad['title']?.toString() ?? 'آگهی', style: const TextStyle(color: _adGold, fontWeight: FontWeight.bold)),
                      Text(_statusLabel(status)),
                      if (status == 'approved') ...[
                        const SizedBox(height: 8),
                        if (packageSnapshot.connectionState == ConnectionState.waiting)
                          const LinearProgressIndicator()
                        else if (packages.isEmpty)
                          const Text('تعرفه فعالی برای خرید ثبت نشده است.')
                        else
                          ...packages.map((pkg) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(pkg['title']?.toString() ?? 'بسته تبلیغاتی'),
                            subtitle: Text((pkg['duration_hours']?.toString() ?? '') + ' ساعت • ' + (((pkg['price_irr'] as num?)?.toInt() ?? 0) ~/ 10).toString() + ' تومان'),
                            trailing: IconButton(
                              onPressed: _busy ? null : () => _startCampaign(adId, pkg),
                              icon: const Icon(Icons.payment, color: _adGold),
                              tooltip: 'پرداخت و فعال‌سازی',
                            ),
                          )),
                      ],
                    ]),
                  );
                }).toList());
              },
            );
          },
        )),
        _section('وضعیت کمپین‌های تبلیغاتی', FutureBuilder<List<Map<String, dynamic>>>(
          future: _campaignsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
            if (snapshot.hasError) return const Text('دریافت وضعیت کمپین‌ها با خطا روبه‌رو شد.');
            final rows = snapshot.data ?? const <Map<String, dynamic>>[];
            if (rows.isEmpty) return const Text('هنوز کمپین تبلیغاتی ایجاد نشده است.');
            return Column(children: rows.map((row) {
              final ad = row['business_advertisements'];
              final title = ad is Map ? (ad['title']?.toString() ?? 'آگهی') : 'آگهی';
              final start = DateTime.tryParse(row['starts_at']?.toString() ?? '');
              final end = DateTime.tryParse(row['ends_at']?.toString() ?? '');
              final period = start == null || end == null
                  ? 'زمان‌بندی پس از تأیید پرداخت ثبت می‌شود.'
                  : 'از ' + start.toLocal().toString().substring(0,16) + ' تا ' + end.toLocal().toString().substring(0,16);
              final campaignId = row['id'].toString();
              final campaignStatus = row['status']?.toString() ?? 'draft';
              final advertisementId = row['advertisement_id']?.toString();
              final campaignEnded = end != null && !end.isAfter(DateTime.now());
              final canRenew = campaignStatus == 'completed' || campaignStatus == 'expired' || campaignEnded;
              final displayStatus = campaignStatus == 'active' && campaignEnded ? 'expired' : campaignStatus;
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(title, style: const TextStyle(color: _adGold)),
                  subtitle: Text(_statusLabel(displayStatus) + '\n' + period),
                  isThreeLine: true,
                  trailing: Wrap(spacing: 2, children: [
                    if (canRenew && advertisementId != null)
                      TextButton.icon(onPressed: _busy ? null : () => _renewCampaign(advertisementId), icon: const Icon(Icons.refresh, size: 18), label: const Text('تمدید')),
                    if (campaignStatus == 'active' && !campaignEnded)
                      IconButton(tooltip: 'توقف موقت', onPressed: _busy ? null : () => _campaignAction(campaignId, 'pause'), icon: const Icon(Icons.pause_circle_outline)),
                    if (campaignStatus == 'paused')
                      IconButton(tooltip: 'ادامه کمپین', onPressed: _busy ? null : () => _campaignAction(campaignId, 'resume'), icon: const Icon(Icons.play_circle_outline)),
                    if ((campaignStatus == 'active' && !campaignEnded) || campaignStatus == 'paused')
                      IconButton(tooltip: 'توقف دائمی', onPressed: _busy ? null : () => _campaignAction(campaignId, 'stop'), icon: const Icon(Icons.stop_circle_outlined)),
                  ]),
                ),
                FutureBuilder<Map<String, dynamic>>(
                  future: _service.campaignAnalytics(campaignId),
                  builder: (context, analytics) {
                    if (analytics.connectionState == ConnectionState.waiting) return const LinearProgressIndicator();
                    if (analytics.hasError || !analytics.hasData) return const Text('گزارش آمار فعلاً در دسترس نیست.');
                    final data = analytics.data!;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text('بازدید: ${data['impressions']}  •  کلیک: ${data['clicks']}  •  نرخ کلیک: ${data['ctr_percent']}٪',
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    );
                  },
                ),
              ]);
            }).toList());
          },
        )),
        FutureBuilder<bool>(
          future: _ownerFuture,
          builder: (context, snapshot) {
            if (snapshot.data != true) return const SizedBox.shrink();
            return _section('مدیریت تعرفه‌های تبلیغات', Column(children: [
              FutureBuilder<List<Map<String, dynamic>>>(
                future: _packagesFuture,
                builder: (context, packagesSnapshot) {
                  final items = packagesSnapshot.data ?? const <Map<String, dynamic>>[];
                  return Column(children: items.map((item) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item['title']?.toString() ?? ''),
                    subtitle: Text('${item['duration_hours']} ساعت • ${((item['price_irr'] as num?)?.toInt() ?? 0) ~/ 10} تومان • ${item['is_active'] == true ? 'فعال' : 'غیرفعال'}'),
                    trailing: IconButton(tooltip: 'ویرایش بسته', icon: const Icon(Icons.edit, color: _adGold), onPressed: _busy ? null : () => _editPackage(item)),
                  )).toList());
                },
              ),
              if (_editingPackageId != null)
                Align(alignment: Alignment.centerRight, child: TextButton(
                  onPressed: () => setState(() { _editingPackageId = null; _packageKey.clear(); _packageTitle.clear(); _packageDescription.clear(); _packagePrice.clear(); _packageDuration.text = '24'; _packageActive = false; }),
                  child: const Text('لغو ویرایش'),
                )),
              _field(_packageKey, 'شناسه انگلیسی بسته'),
              _field(_packageTitle, 'عنوان بسته'),
              _field(_packageDescription, 'توضیحات'),
              _field(_packageDuration, 'مدت به ساعت', keyboard: TextInputType.number),
              _field(_packagePrice, 'قیمت به تومان', keyboard: TextInputType.number),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('جایگاه نمایش'),
                subtitle: Text('صفحه اصلی گپینو (فعلاً تنها جایگاه فعال)'),
                leading: Icon(Icons.home, color: _adGold),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero, title: const Text('فعال‌سازی برای خرید کاربران'),
                value: _packageActive,
                onChanged: _busy ? null : (value) => setState(() => _packageActive = value),
              ),
              SizedBox(width: double.infinity, child: FilledButton.icon(
                onPressed: _busy ? null : _savePackage,
                icon: const Icon(Icons.save), label: Text(_editingPackageId == null ? 'ایجاد بسته تبلیغاتی' : 'ذخیره تغییرات بسته'),
              )),
              const Text('قیمت از این بخش تعیین می‌شود و مبلغ نهایی در سمت سرور کنترل خواهد شد.',
                style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]));
          },
        ),
      ],
    ),
  );
}
