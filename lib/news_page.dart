import 'package:flutter/material.dart';
import 'api_service.dart';

const _newsGold = Color(0xFFFFC857);
const _newsPanel = Color(0xFF211A32);

class NewsPage extends StatefulWidget {
  const NewsPage({super.key});
  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String? _error;

  bool get _isAdmin => ApiService.instance.currentUser?['is_admin'] == true ||
      ApiService.instance.currentUser?['is_admin']?.toString() == '1';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final rows = await ApiService.instance.news();
      if (!mounted) return;
      setState(() { _items = rows; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString().replaceFirst('Exception: ', ''); _loading = false; });
    }
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final title = TextEditingController(text: item?['title']?.toString() ?? '');
    final body = TextEditingController(text: item?['content']?.toString() ?? '');
    final image = TextEditingController(text: item?['image_url']?.toString() ?? '');
    final formKey = GlobalKey<FormState>();
    final ok = await showModalBottomSheet<bool>(
      context: context, isScrollControlled: true, backgroundColor: _newsPanel,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(18, 18, 18, MediaQuery.of(ctx).viewInsets.bottom + 18),
        child: Form(key: formKey, child: SingleChildScrollView(child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(item == null ? 'انتشار خبر جدید' : 'ویرایش خبر', style: const TextStyle(color: _newsGold, fontSize: 19, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            TextFormField(controller: title, decoration: const InputDecoration(labelText: 'عنوان خبر'), validator: (v) => (v == null || v.trim().isEmpty) ? 'عنوان را وارد کن' : null),
            TextFormField(controller: body, minLines: 4, maxLines: 9, decoration: const InputDecoration(labelText: 'متن خبر'), validator: (v) => (v == null || v.trim().isEmpty) ? 'متن خبر را وارد کن' : null),
            TextFormField(controller: image, decoration: const InputDecoration(labelText: 'نشانی تصویر (اختیاری)')),
            const SizedBox(height: 14),
            FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(ctx, true); }, child: const Text('ذخیره و انتشار')),
          ],
        ))),
      ),
    );
    if (ok == true) {
      try {
        if (item == null) {
          await ApiService.instance.publishNews(title: title.text.trim(), content: body.text.trim(), imageUrl: image.text.trim());
        } else {
          await ApiService.instance.updateNews(item['id'].toString(), title: title.text.trim(), content: body.text.trim(), imageUrl: image.text.trim());
        }
        await _load();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('خبر ذخیره شد.')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
    title.dispose(); body.dispose(); image.dispose();
  }

  Future<void> _delete(String id) async {
    final yes = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: _newsPanel, title: const Text('حذف خبر'),
      content: const Text('این خبر حذف شود؟'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حذف'))],
    ));
    if (yes != true) return;
    try { await ApiService.instance.deleteNews(id); await _load(); }
    catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: _load,
    child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      Container(
        margin: const EdgeInsets.fromLTRB(16, 16, 16, 10), padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(colors: [Color(0xFF8A4B26), Color(0xFF42243C), Color(0xFF211A32)], begin: Alignment.topRight, end: Alignment.bottomLeft),
          boxShadow: [BoxShadow(color: Colors.deepOrange.withValues(alpha: .14), blurRadius: 22, offset: const Offset(0, 8))],
        ),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.newspaper_rounded, color: _newsGold, size: 34),
          SizedBox(height: 10),
          Text('اخبار و تازه‌های گپینو', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          SizedBox(height: 5),
          Text('خبرها، اطلاعیه‌ها و مطالب منتخب؛ تازه‌ترین نوشته‌ها در ابتدای فهرست.', style: TextStyle(color: Colors.white70, height: 1.6)),
        ]),
      ),
      if (_isAdmin) Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6), child: FilledButton.icon(
        onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('ثبت و انتشار خبر جدید'),
      )),
      if (_loading) const Padding(padding: EdgeInsets.all(35), child: Center(child: CircularProgressIndicator())),
      if (!_loading && _error != null) Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
        const SizedBox(height: 10), OutlinedButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('تلاش دوباره')),
      ])),
      if (!_loading && _error == null && _items.isEmpty) const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('هنوز خبری منتشر نشده است.'))),
      ..._items.map((item) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(color: _newsPanel, borderRadius: BorderRadius.circular(20), border: Border.all(color: Colors.white.withValues(alpha: .08))),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if ((item['image_url'] ?? '').toString().startsWith('http'))
            Image.network(item['image_url'].toString(), height: 175, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox(height: 12)),
          Padding(padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item['title']?.toString() ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _newsGold)),
            const SizedBox(height: 7),
            Text(item['content']?.toString() ?? '', style: const TextStyle(height: 1.8, color: Colors.white.withValues(alpha: .88))),
            const SizedBox(height: 9),
            Row(children: [
              const Icon(Icons.schedule, size: 14, color: Colors.white38),
              const SizedBox(width: 5),
              Expanded(child: Text(item['created_at']?.toString() ?? '', style: const TextStyle(fontSize: 11, color: Colors.white38))),
              if (_isAdmin) IconButton(onPressed: () => _edit(item), icon: const Icon(Icons.edit_outlined, color: _newsGold)),
              if (_isAdmin) IconButton(onPressed: () => _delete(item['id'].toString()), icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
            ]),
          ])),
        ]),
      )),
    ]),
  );
}
