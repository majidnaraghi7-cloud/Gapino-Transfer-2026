import 'package:flutter/material.dart';

import '../services/admin_service.dart';
import '../services/advertisement_service.dart';

const _gold = Color(0xFFD6AD55);
const _panel = Color(0xFF1A1416);

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  final _priceToman = TextEditingController();
  final _priceReason = TextEditingController();

  Map<String, dynamic>? summary;
  List<Map<String, dynamic>> ads = [];
  Map<String, String> adImageUrls = {};
  List<Map<String, dynamic>> packages = [];
  List<Map<String, dynamic>> schedules = [];
  String? selectedPackage;
  DateTime? effectiveAt;
  String? error;
  bool loading = true;
  bool busy = false;
  bool canManagePrices = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() => loading = true);
    try {
      final dashboard = await AdminService.instance.dashboard();
      final pending = await AdminService.instance.pendingAdvertisements();
      final resolvedImages = <String, String>{};
      for (final ad in pending) {
        final reference = ad['image_url']?.toString();
        if (reference == null || reference.isEmpty) continue;
        try {
          resolvedImages[ad['id'].toString()] =
              await AdvertisementService.instance.resolveAdvertisementImageUrl(reference);
        } catch (_) {
          // An unavailable optional image must not block moderation.
        }
      }
      final owner = await AdminService.instance.isOwner();
      final adPackages = owner ? await AdminService.instance.advertisementPackages() : <Map<String, dynamic>>[];
      final priceSchedules = owner ? await AdminService.instance.scheduledPriceChanges() : <Map<String, dynamic>>[];
      if (mounted) {
        setState(() {
          summary = dashboard;
          ads = pending;
          adImageUrls = resolvedImages;
          packages = adPackages;
          schedules = priceSchedules;
          canManagePrices = owner;
          selectedPackage = adPackages.isEmpty
              ? null
              : (adPackages.any((item) => item['package_key'] == selectedPackage)
                  ? selectedPackage
                  : adPackages.first['package_key'].toString());
          error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> review(Map<String, dynamic> ad, String decision) async {
    String? note;
    if (decision == 'reject') {
      final controller = TextEditingController();
      note = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('دلیل رد آگهی'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            decoration: const InputDecoration(hintText: 'دلیل را وارد کن'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('ثبت'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (note == null || note.trim().isEmpty) return;
    }

    setState(() => busy = true);
    try {
      await AdminService.instance.reviewAdvertisement(
        advertisementId: ad['id'].toString(),
        decision: decision,
        note: note,
      );
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('عملیات انجام نشد: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _chooseEffectiveAt() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: effectiveAt ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365 * 5)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(effectiveAt ?? now.add(const Duration(days: 1))),
    );
    if (time == null || !mounted) return;
    final selected = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (!selected.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('زمان اجرای تغییر باید در آینده باشد.')),
      );
      return;
    }
    setState(() => effectiveAt = selected);
  }

  Future<void> _scheduleAdvertisementPrice() async {
    final toman = int.tryParse(_priceToman.text.replaceAll(',', '').trim());
    if (selectedPackage == null || toman == null || toman <= 0 || effectiveAt == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('بسته، قیمت به تومان و زمان اجرای آینده را مشخص کن.')),
      );
      return;
    }
    setState(() => busy = true);
    try {
      await AdminService.instance.scheduleAdvertisementPriceChange(
        packageKey: selectedPackage!,
        priceIrr: toman * 10,
        effectiveAt: effectiveAt!,
        reason: _priceReason.text.trim().isEmpty ? null : _priceReason.text.trim(),
      );
      _priceToman.clear();
      _priceReason.clear();
      setState(() => effectiveAt = null);
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تغییر قیمت برای زمان انتخاب‌شده ثبت شد.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ثبت تغییر قیمت انجام نشد: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _cancelSchedule(String id) async {
    setState(() => busy = true);
    try {
      await AdminService.instance.cancelScheduledPriceChange(id);
      await load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('لغو تغییر قیمت انجام نشد: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String _toman(dynamic rawIrr) {
    final irr = rawIrr is num ? rawIrr.toInt() : int.tryParse('$rawIrr') ?? 0;
    final toman = (irr / 10).round();
    return toman.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  }

  @override
  void dispose() {
    _priceToman.dispose();
    _priceReason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final adPriceSchedules = schedules
        .where((item) => item['product_type'] == 'advertisement_package')
        .toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        const Padding(
          padding: EdgeInsets.all(18),
          child: Text(
            'پنل مدیریت گپینو',
            style: TextStyle(color: _gold, fontSize: 24, fontWeight: FontWeight.w900),
          ),
        ),
        if (loading) const LinearProgressIndicator(),
        if (error != null)
          Card(
            color: _panel,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text('دسترسی پنل یا دریافت اطلاعات ممکن نشد: $error'),
            ),
          ),
        if (summary != null)
          Card(
            color: _panel,
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('خلاصه فروشگاه', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
                  Text('سفارش‌های در انتظار: ' + (((summary!['summary'] as Map?)?['pending_orders'] ?? 0).toString())),
                  Text('سفارش‌های پرداخت‌شده: ' + (((summary!['summary'] as Map?)?['paid_orders'] ?? 0).toString())),
                  Text('هدایا: ' + (((summary!['summary'] as Map?)?['total_gifts'] ?? 0).toString())),
                ],
              ),
            ),
          ),
        if (canManagePrices)
          Card(
          color: _panel,
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('زمان‌بندی تغییر قیمت تبلیغات', style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 17)),
                const SizedBox(height: 6),
                const Text(
                  'قیمت جدید را به تومان وارد کن؛ تغییر فقط در تاریخ و ساعت تعیین‌شده اجرا می‌شود.',
                  style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: selectedPackage,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'بسته تبلیغاتی'),
                  items: packages.map((item) => DropdownMenuItem<String>(
                    value: item['package_key'].toString(),
                    child: Text(item['title'].toString() + ' • ' + item['duration_hours'].toString() + ' ساعت'),
                  )).toList(),
                  onChanged: busy ? null : (value) => setState(() => selectedPackage = value),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _priceToman,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'قیمت جدید (تومان)', hintText: 'مثلاً ۱۵۰۰۰۰۰'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _priceReason,
                  decoration: const InputDecoration(labelText: 'دلیل تغییر (اختیاری)'),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: busy ? null : _chooseEffectiveAt,
                  icon: const Icon(Icons.calendar_month),
                  label: Text(effectiveAt == null
                      ? 'انتخاب تاریخ و ساعت اجرا'
                      : effectiveAt!.toLocal().toString()),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: busy || packages.isEmpty ? null : _scheduleAdvertisementPrice,
                    icon: const Icon(Icons.schedule),
                    label: const Text('ثبت تغییر قیمت زمان‌بندی‌شده'),
                  ),
                ),
                const Divider(height: 24, color: Colors.white24),
                const Text('تغییرهای زمان‌بندی‌شده', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
                if (adPriceSchedules.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('تغییر قیمت تبلیغاتی در انتظار اجرا وجود ندارد.', style: TextStyle(color: Colors.white60, fontSize: 12)),
                  )
                else
                  ...adPriceSchedules.map((item) {
                    final pending = item['status'] == 'pending';
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(item['product_key'].toString() + ' • ' + _toman(item['new_price_irr']) + ' تومان'),
                      subtitle: Text(item['status'].toString() + ' • ' + item['effective_at'].toString()),
                      trailing: pending
                          ? IconButton(
                              tooltip: 'لغو تغییر',
                              onPressed: busy ? null : () => _cancelSchedule(item['id'].toString()),
                              icon: const Icon(Icons.cancel_outlined, color: Colors.orangeAccent),
                            )
                          : null,
                    );
                  }),
              ],
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 12, 18, 4),
          child: Text('درخواست‌های آگهی', style: TextStyle(color: _gold, fontWeight: FontWeight.bold)),
        ),
        if (!loading && ads.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('آگهی در انتظار بررسی وجود ندارد.'),
            ),
          ),
        ...ads.map((ad) => Card(
          color: _panel,
          margin: const EdgeInsets.all(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text((ad['title'] ?? 'آگهی').toString(), style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)),
                Text((ad['category'] ?? '').toString()),
                Text((ad['description'] ?? '').toString()),
                if (adImageUrls[ad['id'].toString()] != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.network(
                        adImageUrls[ad['id'].toString()]!,
                        height: 150,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(
                      onPressed: busy ? null : () => review(ad, 'approve'),
                      child: const Text('تأیید'),
                    ),
                    OutlinedButton(
                      onPressed: busy ? null : () => review(ad, 'reject'),
                      child: const Text('رد آگهی'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        )),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            label: const Text('به‌روزرسانی پنل'),
          ),
        ),
      ],
    );
  }
}
