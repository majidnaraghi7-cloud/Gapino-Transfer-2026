import 'package:flutter/material.dart';
import '../theme/gapino_theme.dart';
import '../services/supabase_advertisement_service.dart';

const _reviewGold = GapinoPalette.gold;
const _reviewPanel = GapinoPalette.panel;

class AdvertisementModerationPage extends StatefulWidget {
  const AdvertisementModerationPage({super.key});
  @override
  State<AdvertisementModerationPage> createState() => _AdvertisementModerationPageState();
}

class _AdvertisementModerationPageState extends State<AdvertisementModerationPage> {
  late Future<List<Map<String, dynamic>>> _pending;
  bool _busy = false;
  SupabaseAdvertisementService get _service => SupabaseAdvertisementService.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _pending = _service.pendingAdvertisements();

  Future<void> _refresh() async {
    setState(_load);
    await _pending;
  }

  Future<String?> _rejectionNote() async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('دلیل رد آگهی'),
        content: TextField(
          controller: controller,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(hintText: 'دلیل مشخص و قابل اقدام را بنویسید.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () {
            if (controller.text.trim().length >= 3) Navigator.pop(dialogContext, controller.text.trim());
          }, child: const Text('ثبت دلیل')),
        ],
      ),
    );
    controller.dispose();
    return note;
  }

  Future<void> _review(String id, String decision) async {
    if (_busy) return;
    String? note;
    if (decision == 'reject') {
      note = await _rejectionNote();
      if (note == null) return;
    }
    setState(() => _busy = true);
    try {
      await _service.reviewAdvertisement(advertisementId: id, decision: decision, note: note);
      await _refresh();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(decision == 'approve' ? 'آگهی تأیید شد.' : 'آگهی با ذکر دلیل رد شد.')),
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ثبت تصمیم انجام نشد: $error')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _refresh,
    child: FutureBuilder<List<Map<String, dynamic>>>(
      future: _pending,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
        if (snapshot.hasError) return const Center(child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('دسترسی مدیران تأیید نشد یا دریافت آگهی‌ها با خطا روبه‌رو شد.', textAlign: TextAlign.center),
        ));
        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        if (rows.isEmpty) return ListView(children: const [
          SizedBox(height: 80),
          Center(child: Text('آگهی در انتظار بررسی وجود ندارد.')),
        ]);
        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: rows.length,
          itemBuilder: (context, index) {
            final row = rows[index];
            final image = row['image_url']?.toString() ?? '';
            final id = row['id'].toString();
            return Card(
              color: _reviewPanel,
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (image.startsWith('https://'))
                    ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.network(
                      image, height: 150, width: double.infinity, fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(height: 60, child: Center(child: Text('تصویر در دسترس نیست'))),
                    )),
                  Text(row['title']?.toString() ?? 'آگهی', style: const TextStyle(color: _reviewGold, fontWeight: FontWeight.bold, fontSize: 17)),
                  const SizedBox(height: 6),
                  Text(row['category']?.toString() ?? ''),
                  Text(row['description']?.toString() ?? ''),
                  if ((row['destination_url']?.toString() ?? '').isNotEmpty)
                    SelectableText(row['destination_url'].toString()),
                  if ((row['contact_details']?.toString() ?? '').isNotEmpty)
                    Text('راه ارتباطی: ' + row['contact_details'].toString()),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _review(id, 'reject'),
                      icon: const Icon(Icons.close),
                      label: const Text('رد با ذکر دلیل'),
                    )),
                    const SizedBox(width: 8),
                    Expanded(child: FilledButton.icon(
                      onPressed: _busy ? null : () => _review(id, 'approve'),
                      icon: const Icon(Icons.check),
                      label: const Text('تأیید آگهی'),
                    )),
                  ]),
                ]),
              ),
            );
          },
        );
      },
    ),
  );
}
