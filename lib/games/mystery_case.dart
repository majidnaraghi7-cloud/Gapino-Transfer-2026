import 'dart:math';
import 'package:flutter/material.dart';

class MysteryCasePage extends StatefulWidget {
  final void Function(int) onScore;
  const MysteryCasePage({super.key, required this.onScore});

  @override
  State<MysteryCasePage> createState() => _MysteryCasePageState();
}

class _MysteryCasePageState extends State<MysteryCasePage> {
  final _random = Random();
  final List<_CaseFile> _files = const [
    _CaseFile('سرقت تابلوی گالری', 'تابلو ساعت ۲۰ ناپدید شد. نگهبان می‌گوید تمام مدت در ورودی بوده؛ دوربین نشان می‌دهد برق سالن فقط برای ۳ دقیقه قطع شده است.', 'سرنخ: تنها کسی که کلید جعبه برق را داشت، مسئول نورپردازی بود.', ['نگهبان', 'مسئول نورپردازی', 'نقاش', 'بازدیدکننده'], 1, 'مسئول نورپردازی با قطع برق فرصت سرقت را ایجاد کرده است.'),
    _CaseFile('راز اتاق قفل‌شده', 'در اتاق از داخل قفل بود و پنجره بسته مانده بود. روی زمین رد آب دیده می‌شود و کنار پنجره یک گلدان شکسته است.', 'سرنخ: شیء داخل اتاق پیش از آب‌شدن، شکل یخ داشته است.', ['خدمتکار', 'همسایه', 'صاحب‌خانه', 'باغبان'], 0, 'خدمتکار با کلید یخ‌زده‌ای که آب شده، قفل را دستکاری کرده است.'),
    _CaseFile('نامه ناشناس', 'نامه‌ای تهدیدآمیز روی میز مدیر پیدا شده. سه نفر ادعا می‌کنند آن روز وارد دفتر نشده‌اند.', 'سرنخ: نامه با چاپگری چاپ شده که فقط در اتاق بایگانی قرار دارد.', ['حسابدار', 'منشی بایگانی', 'راننده', 'مراجع'], 1, 'منشی بایگانی به چاپگر اختصاصی دسترسی داشته است.'),
    _CaseFile('ناپدیدشدن ساعت', 'ساعت گران‌قیمت از ویترین ناپدید شده، اما شیشه سالم است و هیچ اثری از شکستگی وجود ندارد.', 'سرنخ: قفل ویترین با اثر انگشت صاحب فروشگاه باز شده، ولی او آن روز شهر نبوده است.', ['شاگرد فروشگاه', 'پیک', 'مشتری ثابت', 'نظافتچی'], 0, 'شاگرد فروشگاه به اثر انگشت صاحب فروشگاه دسترسی داشته و قفل را باز کرده است.'),
    _CaseFile('پرونده باغ خاموش', 'چراغ‌های باغ هم‌زمان خاموش شدند و مجسمه کوچک ناپدید شد. باران شدید بود اما ردپا فقط تا انبار ادامه دارد.', 'سرنخ: کف انبار خشک است و تنها فردی که چکمه خشک داشته، باغبان بوده است.', ['نگهبان شب', 'باغبان', 'آشپز', 'مهمان'], 1, 'باغبان از انبار برای پنهان‌کردن مجسمه استفاده کرده است.'),
  ];
  late List<_CaseFile> _round;
  int _index = 0;
  int _score = 0;
  int? _choice;
  bool _showClue = false;

  @override
  void initState() { super.initState(); _newRound(); }

  void _newRound() {
    _round = List<_CaseFile>.of(_files)..shuffle(_random);
    _index = 0; _score = 0; _choice = null; _showClue = false;
    setState(() {});
  }

  void _revealClue() => setState(() => _showClue = true);

  void _answer(int value) {
    if (_choice != null) return;
    setState(() => _choice = value);
    if (value == _round[_index].answer) {
      _score += _showClue ? 15 : 25;
    }
  }

  void _next() {
    if (_index + 1 >= _round.length) {
      widget.onScore(_score);
      showDialog<void>(context: context, builder: (context) => AlertDialog(
        title: const Text('پرونده‌ها بسته شد'),
        content: Text('امتیاز این نوبت: $_score از ۱۲۵'),
        actions: [TextButton(onPressed: () { Navigator.pop(context); _newRound(); }, child: const Text('دور جدید'))],
      ));
      return;
    }
    setState(() { _index++; _choice = null; _showClue = false; });
  }

  @override
  Widget build(BuildContext context) {
    final item = _round[_index];
    return Scaffold(
      backgroundColor: const Color(0xFF10090D),
      appBar: AppBar(
        elevation: 0,
        title: const Text('پرونده مرموز', style: TextStyle(fontWeight: FontWeight.w900)),
        backgroundColor: const Color(0xFF1B0D13),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF451522), Color(0xFF1B0D13)],
            ),
          ),
        ),
      ),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(16), children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('پرونده ${_index + 1} از ${_round.length}', style: const TextStyle(color: Color(0xFFE65B70))),
          Text('امتیاز: $_score از ۱۲۵', style: const TextStyle(color: Color(0xFFE65B70), fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: (_index + (_choice == null ? 0 : 1)) / _round.length,
            minHeight: 7,
            backgroundColor: Colors.white12,
            color: const Color(0xFFE65B70),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          _showClue ? 'سرنخ باز شده؛ پاسخ درست ۱۵ امتیاز دارد.' : 'بدون نمایش سرنخ، پاسخ درست ۲۵ امتیاز دارد.',
          style: const TextStyle(color: Colors.white54, fontSize: 11),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 14),
        Container(padding: const EdgeInsets.all(19), decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topRight,end: Alignment.bottomLeft,colors:[Color(0xFF4A1D2B),Color(0xFF28131B),Color(0xFF171015)]),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: const Color(0xFFE65B70).withValues(alpha:.34)),
          boxShadow:[BoxShadow(color:Colors.black.withValues(alpha:.26),blurRadius:22,offset:const Offset(0,9))],
        ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.folder_special, color: Color(0xFFE65B70), size: 42),
            const SizedBox(height: 10),
            Text(item.title, style: const TextStyle(color: Color(0xFFE65B70), fontSize: 21, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(item.story, style: const TextStyle(height: 1.8, fontSize: 16)),
          ]),
        ),
        const SizedBox(height: 12),
        if (!_showClue && _choice == null)
          OutlinedButton.icon(onPressed: _revealClue, icon: const Icon(Icons.search), label: const Text('نمایش سرنخ')),
        if (_showClue) Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(
            gradient: const LinearGradient(colors:[Color(0xFF54202F),Color(0xFF2D141D)]),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color:const Color(0xFFE65B70).withValues(alpha:.3)),
          ), child: Text(item.clue, style: const TextStyle(height: 1.85))),
        const SizedBox(height: 18),
        const Text('به نظر تو مظنون اصلی کیست؟', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        ...item.suspects.asMap().entries.map((entry) {
          final correct = entry.key == item.answer;
          final selected = _choice == entry.key;
          final color = _choice == null ? const Color(0xFF351923) : correct ? Colors.green.shade800 : selected ? Colors.red.shade800 : const Color(0xFF24131A);
          return Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: Material(color: color, borderRadius: BorderRadius.circular(13), child: InkWell(
            borderRadius: BorderRadius.circular(13), onTap: _choice == null ? () => _answer(entry.key) : null,
            child: Padding(padding: const EdgeInsets.all(15), child: Row(children: [
              const Icon(Icons.person_search, color: Color(0xFFE65B70)),
              const SizedBox(width: 12), Expanded(child: Text(entry.value)),
              if (_choice != null && correct) const Icon(Icons.check_circle, color: Colors.white),
            ]),
          ))));
        }),
        if (_choice != null) ...[
          const SizedBox(height: 12),
          Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(
            color: const Color(0xFF211A32),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: (_choice == item.answer ? Colors.greenAccent : Colors.orangeAccent).withValues(alpha:.28)),
          ), child: Text(_choice == item.answer ? 'آفرین! پرونده را حل کردی. ${item.explanation}' : 'این بار سرنخ‌ها را درست کنار هم نگذاشتی. ${item.explanation}', style: const TextStyle(height: 1.85))),
          ElevatedButton(onPressed: _next, child: Text(_index == _round.length - 1 ? 'مشاهده نتیجه' : 'پرونده بعدی')),
        ],
      ])),
    );
  }
}

class _CaseFile {
  final String title, story, clue;
  final List<String> suspects;
  final int answer;
  final String explanation;
  const _CaseFile(this.title, this.story, this.clue, this.suspects, this.answer, this.explanation);
}
