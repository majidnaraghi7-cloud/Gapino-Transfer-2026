import 'dart:math' as math;
import 'package:flutter/material.dart';

const _gold = Color(0xFFFFC857);
const _purple = Color(0xFF8B45FF);
const _panel = Color(0xFF211A32);

class EntertainmentHubPage extends StatefulWidget {
  const EntertainmentHubPage({super.key});
  @override
  State<EntertainmentHubPage> createState() => _EntertainmentHubPageState();
}

class _EntertainmentHubPageState extends State<EntertainmentHubPage> {
  int selectedMonth = 1;
  String selectedFortune = 'فال روزانه';
  int fortuneIndex = 0;
  int riddleIndex = 0;
  int? dailyRiddleChoice;

  static const riddles = <Map<String, Object>>[
    {
      'title': 'معمای سه کلید',
      'question': 'سه کلید بیرون اتاق و سه لامپ داخل اتاق هستند. فقط یک‌بار اجازه داری وارد اتاق شوی. چطور می‌فهمی هر کلید برای کدام لامپ است؟',
      'options': <String>['کلیدها را تصادفی روشن و خاموش می‌کنم', 'از گرمای لامپ‌ها هم کمک می‌گیرم', 'بدون ورود به اتاق نمی‌شود'],
      'answer': 1,
      'explanation': 'درست است! کلید اول را چند دقیقه روشن و سپس خاموش کن؛ کلید دوم را کوتاه روشن و خاموش کن؛ کلید سوم را روشن بگذار. لامپ روشن برای کلید سوم است و گرمای دو لامپ خاموش، دو کلید دیگر را مشخص می‌کند.',
    },
    {
      'title': 'سبقت در مسابقه',
      'question': 'در یک مسابقه از نفر دوم سبقت می‌گیری. حالا در چه جایگاهی هستی؟',
      'options': <String>['نفر اول', 'نفر دوم', 'نفر سوم'],
      'answer': 1,
      'explanation': 'درست است! جای نفر دومی را گرفته‌ای؛ پس خودت نفر دوم هستی، نه اول.',
    },
    {
      'title': 'پنج دستگاه',
      'question': 'اگر ۵ دستگاه در ۵ دقیقه ۵ قطعه بسازند، ۱۰۰ دستگاه در ۵ دقیقه چند قطعه می‌سازند؟',
      'options': <String>['۲۰ قطعه', '۵۰ قطعه', '۱۰۰ قطعه'],
      'answer': 2,
      'explanation': 'درست است! هر دستگاه در ۵ دقیقه یک قطعه می‌سازد؛ پس ۱۰۰ دستگاه در همان مدت ۱۰۰ قطعه تولید می‌کنند.',
    },
    {
      'title': 'عدد بعدی',
      'question': 'الگوی ۲، ۶، ۱۲، ۲۰، ۳۰ را ادامه بده. عدد بعدی چیست؟',
      'options': <String>['۳۶', '۴۰', '۴۲'],
      'answer': 2,
      'explanation': 'درست است! اختلاف‌ها ۴، ۶، ۸ و ۱۰ هستند؛ اختلاف بعدی ۱۲ است و ۳۰ + ۱۲ = ۴۲.',
    },
  ];

  static const weeklyChallenges = <String>[
    'از یکی از دوستان یا اعضای خانواده یک خاطره بامزه بپرس؛ بعد یک خاطره مشابه از خودت تعریف کن.',
    'یک عکس قدیمی را انتخاب کن و داستان پشت آن را در چند جمله بنویس.',
    'سه کاربرد تازه و غیرمعمول برای یک وسیله ساده در خانه پیدا کن.',
    'یک موضوع تازه را طوری توضیح بده که کودک ده‌ساله هم آن را بفهمد.',
    'امروز یک تشکر مشخص و صادقانه از کسی که کمکت کرده بیان کن.',
    'یک مسیر کوتاه و امن تازه برای پیاده‌روی یا گردش انتخاب و محیط اطراف را با دقت مشاهده کن.',
    'با کاغذ و قلم یک معمای کوتاه طراحی کن و آن را با یکی از نزدیکانت به اشتراک بگذار.',
  ];

  void _newFortune() {
    final count = fortunes[selectedFortune]!.length;
    setState(() => fortuneIndex = math.Random().nextInt(count));
  }

  static const months = <Map<String, String>>[
    {'name':'فروردین','sign':'حمل','element':'آتش','traits':'پرانرژی، پیش‌قدم، شجاع و اهل تجربه‌های تازه','strength':'انگیزه و جسارت','growth':'صبوری و سنجیدن پیامدها'},
    {'name':'اردیبهشت','sign':'ثور','element':'خاک','traits':'با‌ثبات، قابل‌اعتماد، واقع‌گرا و علاقه‌مند به زیبایی','strength':'پشتکار و وفاداری','growth':'انعطاف‌پذیری در تغییر'},
    {'name':'خرداد','sign':'جوزا','element':'هوا','traits':'کنجکاو، اجتماعی، سریع‌آموز و علاقه‌مند به گفت‌وگو','strength':'یادگیری و ارتباط','growth':'تمرکز بر اولویت‌ها'},
    {'name':'تیر','sign':'سرطان','element':'آب','traits':'عاطفی، مراقبت‌گر، خانواده‌دوست و خیال‌پرداز','strength':'همدلی و توجه','growth':'مرزبندی عاطفی سالم'},
    {'name':'مرداد','sign':'اسد','element':'آتش','traits':'خلاق، گرم، بااعتمادبه‌نفس و علاقه‌مند به اثرگذاری','strength':'خلاقیت و رهبری','growth':'پذیرش دیدگاه دیگران'},
    {'name':'شهریور','sign':'سنبله','element':'خاک','traits':'دقیق، تحلیل‌گر، منظم و توجه‌مند به جزئیات','strength':'دقت و مسئولیت‌پذیری','growth':'کمال‌گرایی کمتر و انعطاف بیشتر'},
    {'name':'مهر','sign':'میزان','element':'هوا','traits':'اهل تعامل، منصف، دیپلماتیک و زیبایی‌دوست','strength':'مذاکره و ایجاد تعادل','growth':'تصمیم‌گیری مستقل'},
    {'name':'آبان','sign':'عقرب','element':'آب','traits':'ژرف‌نگر، مصمم، رازدار و پیگیر','strength':'تمرکز و اراده','growth':'اعتماد و بیان روشن احساسات'},
    {'name':'آذر','sign':'قوس','element':'آتش','traits':'ماجراجو، خوش‌بین، حقیقت‌جو و مشتاق یادگیری','strength':'نگاه گسترده و امید','growth':'توجه به جزئیات و استمرار'},
    {'name':'دی','sign':'جدی','element':'خاک','traits':'هدف‌مند، مسئولیت‌پذیر، واقع‌بین و صبور','strength':'برنامه‌ریزی و استمرار','growth':'تعادل کار و استراحت'},
    {'name':'بهمن','sign':'دلو','element':'هوا','traits':'نوآور، مستقل، انسان‌دوست و علاقه‌مند به ایده‌های تازه','strength':'تفکر خلاق و استقلال','growth':'توجه به نیازهای عاطفی'},
    {'name':'اسفند','sign':'حوت','element':'آب','traits':'خیال‌پرداز، هنردوست، شهودی و همدل','strength':'تخیل و همدلی','growth':'واقع‌بینی و مرزبندی'},
  ];

  static const fortunes = <String, List<String>>{
    'فال روزانه':['امروز فرصت خوبی است تا یک کار نیمه‌تمام را با قدمی کوچک پیش ببری.','گفت‌وگویی آرام می‌تواند سوءتفاهمی قدیمی را روشن‌تر کند.','برای تصمیم تازه، کمی مکث و جمع‌آوری اطلاعات به نفعت است.'],
    'فال حافظ':['پیام نمادین: امید را حفظ کن و در سختی‌ها شتاب‌زده تصمیم نگیر.','پیام نمادین: قدر لحظه‌های روشن را بدان و از تجربه‌ها بیاموز.'],
    'تاروت نمادین':['کارت «خورشید»: روشن‌بینی و قدردانی از موفقیت‌های کوچک.','کارت «اعتدال»: تعادل، صبر و ترکیب سنجیده راه‌حل‌ها.','کارت «ستاره»: امید، الهام و بازسازی انگیزه.'],
    'فال عشق و دوستی':['رابطه سالم با گفت‌وگوی صادقانه و احترام متقابل رشد می‌کند.','به جای حدس‌زدن، خواسته‌ها و مرزهایت را محترمانه بیان کن.'],
    'فال کار و موفقیت':['یک اولویت مشخص انتخاب کن و آن را تا پایان دنبال کن.','پیشرفت پایدار معمولاً از عادت‌های کوچک و منظم ساخته می‌شود.'],
    'فال سفر و تجربه':['برای تجربه‌ای تازه، اول برنامه‌ریزی و ایمنی را در نظر بگیر.','گاهی دیدن یک مسیر یا موضوع از زاویه‌ای تازه الهام‌بخش است.'],
    'فال حال خوب':['امروز یک کار کوچک و لذت‌بخش را آگاهانه در برنامه‌ات بگذار.','چند دقیقه فاصله از شلوغی می‌تواند به مرتب‌شدن فکرها کمک کند.'],
    'فال ماهانه':['این ماه روی یک هدف واقع‌بینانه تمرکز کن و پیشرفتت را هفتگی مرور کن.','در این ماه برای یادگیری یک مهارت کوچک و تازه زمان بگذار.'],
  };

  @override
  Widget build(BuildContext context) {
    final month = months[selectedMonth - 1];
    final options = fortunes[selectedFortune]!;
    final fortune = options[fortuneIndex % options.length];
    final weekNumber = DateTime.now().difference(DateTime(2026, 1, 1)).inDays ~/ 7;
    final weeklyChallenge = weeklyChallenges[weekNumber % weeklyChallenges.length];
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: const Color(0xFF100D1B),
      appBar: AppBar(title: const Text('سرگرمی و فال'), backgroundColor: _panel),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        _heading('کتاب فال حافظ','گنجینه شعر و معنا؛ یک غزل را بخوان و با تفسیر آن همراه شو.'),
        _card(
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const HafezReadingPage(),
            )),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF5A351D), Color(0xFF25182B), Color(0xFF171323)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [BoxShadow(color: Color(0x665A351D), blurRadius: 22, offset: Offset(0, 10))],
              ),
              child: Row(children: [
                Container(
                  width: 76, height: 104,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFD5A34D), Color(0xFF6D3B20)]),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFFFE3A0), width: 1.4),
                    boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 12, offset: Offset(3, 5))],
                  ),
                  child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.auto_stories_rounded, color: Color(0xFFFFF0C2), size: 34),
                    SizedBox(height: 7),
                    Text('دیوان حافظ', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFFFFF0C2), fontWeight: FontWeight.bold, fontSize: 11)),
                  ]),
                ),
                const SizedBox(width: 14),
                const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('دیوان حافظ', style: TextStyle(color: Color(0xFFFFD98A), fontSize: 19, fontWeight: FontWeight.w900)),
                  SizedBox(height: 7),
                  Text('غزل منتخب • شعر، معنی واژه‌ها و تفسیر نمادین', style: TextStyle(color: Colors.white70, height: 1.7)),
                  SizedBox(height: 8),
                  Row(children: [Text('گشودن کتاب', style: TextStyle(color: Color(0xFFFFD98A), fontWeight: FontWeight.bold)), SizedBox(width: 5), Icon(Icons.arrow_back_rounded, color: Color(0xFFFFD98A), size: 17)]),
                ])),
              ]),
            ),
          ),
        ),
        _heading('فال‌های متنوع','یک بخش را انتخاب کن و پیام سرگرمی امروز را بخوان.'),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 8, runSpacing: 8, children: fortunes.keys.map((name) => ChoiceChip(label: Text(name), selected: selectedFortune == name, selectedColor: _purple, onSelected: (_) => setState(() => selectedFortune = name))).toList()),
          const SizedBox(height: 16),
          const Text('پیام امروز', style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 10),
          Text(fortune, style: const TextStyle(fontSize: 16, height: 1.9)),
          const SizedBox(height: 14),
          Align(alignment: Alignment.centerLeft, child: FilledButton.icon(
            onPressed: _newFortune,
            icon: const Icon(Icons.refresh),
            label: const Text('گرفتن پیام تازه'),
            style: FilledButton.styleFrom(backgroundColor: _purple, foregroundColor: Colors.white),
          )),
          const SizedBox(height: 8),
          const Text('این پیام‌ها صرفاً برای سرگرمی و تأمل شخصی هستند؛ پیش‌بینی قطعی آینده نیستند و مبنای تصمیم‌های مهم زندگی نیستند.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.7)),
        ])),
        _heading('چالش سرگرمی هفتگی','هر هفته یک تمرین کوتاه برای گفت‌وگو، خلاقیت و حال بهتر.'),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('چالش این هفته', style: TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 10),
          Text(weeklyChallenge, style: const TextStyle(fontSize: 15, height: 1.9)),
          const SizedBox(height: 8),
          const Text('چالش تازه هر هفته به‌صورت خودکار و بدون نیاز به اینترنت نمایش داده می‌شود.', style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.8)),
        ])),
        _heading('چالش معما','چند معمای کوتاه؛ پاسخ را انتخاب کن و منطق راه‌حل را ببین.'),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.psychology_alt_rounded, color: _gold, size: 25),
            const SizedBox(width: 9),
            Expanded(child: Text(riddles[riddleIndex]['title'] as String, style: const TextStyle(color: _gold, fontWeight: FontWeight.bold, fontSize: 17))),
            Text('${riddleIndex + 1}/${riddles.length}', style: const TextStyle(color: Colors.white54)),
          ]),
          const SizedBox(height: 10),
          Text(riddles[riddleIndex]['question'] as String, style: const TextStyle(height: 1.85)),
          const SizedBox(height: 12),
          ...(riddles[riddleIndex]['options'] as List<String>).asMap().entries.map((entry) =>
            Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: SizedBox(width: double.infinity, child: OutlinedButton(
              onPressed: dailyRiddleChoice == null ? () => setState(() => dailyRiddleChoice = entry.key) : null,
              style: OutlinedButton.styleFrom(
                foregroundColor: dailyRiddleChoice == entry.key ? _gold : Colors.white,
                side: BorderSide(color: dailyRiddleChoice == entry.key ? _gold : Colors.white24),
              ),
              child: Align(alignment: Alignment.centerRight, child: Text(entry.value)),
            ))),
          ),
          if (dailyRiddleChoice != null) ...[
            const SizedBox(height: 10),
            Text(dailyRiddleChoice == riddles[riddleIndex]['answer']
              ? riddles[riddleIndex]['explanation'] as String
              : 'این گزینه درست نیست. پاسخ درست: ${(riddles[riddleIndex]['options'] as List<String>)[riddles[riddleIndex]['answer'] as int]}. ${riddles[riddleIndex]['explanation']}',
              style: const TextStyle(color: Colors.white70, height: 1.8)),
            TextButton(onPressed: () => setState(() {
              riddleIndex = (riddleIndex + 1) % riddles.length;
              dailyRiddleChoice = null;
            }), child: const Text('معمای بعدی')),
          ],
        ])),
        _heading('متولدین ماه‌ها','ماه تولدت را انتخاب کن و توصیف نمادین آن را ببین.'),
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: 7, runSpacing: 7, children: List.generate(12, (i) => ChoiceChip(label: Text(months[i]['name']!), selected: selectedMonth == i + 1, selectedColor: _purple, onSelected: (_) => setState(() => selectedMonth = i + 1)))),
          const Divider(height: 28, color: Colors.white24),
          Text(month['name']! + ' • برج ' + month['sign']!, style: const TextStyle(color: _gold, fontSize: 21, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('عنصر نمادین: ' + month['element']!, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          Text(month['traits']!, style: const TextStyle(fontSize: 15, height: 1.9)),
          const SizedBox(height: 12),
          _detail('نقاط قوت نمادین', month['strength']!),
          _detail('زمینه رشد پیشنهادی', month['growth']!),
          const SizedBox(height: 8),
          const Text('ویژگی‌های شخصیتی را نمی‌توان با اعتبار علمی از ماه تولد تعیین کرد؛ این توصیف‌ها کلی و تفننی‌اند.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.7)),
        ])),
      ]),
    ));
  }

  Widget _heading(String title, String subtitle) => Padding(padding: const EdgeInsets.fromLTRB(18,18,18,8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      Container(width: 4, height: 24, decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_gold, _purple]),
      )),
      const SizedBox(width: 10),
      Expanded(child: Text(title, style: const TextStyle(color: _gold, fontSize: 22, fontWeight: FontWeight.w900, height: 1.35))),
    ]),
    const SizedBox(height: 7),
    Padding(padding: const EdgeInsetsDirectional.only(start: 14),
      child: Text(subtitle, style: const TextStyle(color: Colors.white60, height: 1.8, fontSize: 13))),
  ]));

  Widget _card(Widget child) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF352747), Color(0xFF211A32), Color(0xFF171323)]),
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: _gold.withValues(alpha: .24)),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 20, offset: const Offset(0, 8)),
        BoxShadow(color: _purple.withValues(alpha: .07), blurRadius: 18),
      ],
    ),
    child: child,
  );

  Widget _detail(String title, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: RichText(text: TextSpan(
    style: const TextStyle(color: Colors.white, fontSize: 14),
    children: [TextSpan(text: title + ': ', style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)), TextSpan(text: value)],
  )));
}


class HafezReadingPage extends StatefulWidget {
  const HafezReadingPage({super.key});
  @override
  State<HafezReadingPage> createState() => _HafezReadingPageState();
}

class _HafezReadingPageState extends State<HafezReadingPage> {
  final PageController _controller = PageController();
  int _page = 0;
  static const _count = 5;
  @override
  void dispose() { _controller.dispose(); super.dispose(); }
  void _move(int delta) => _controller.animateToPage((_page + delta).clamp(0, _count - 1), duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      backgroundColor: const Color(0xFF100D1B),
      appBar: AppBar(
        title: const Text('دیوان حافظ'),
        backgroundColor: const Color(0xFF211A32),
        actions: [Center(child: Padding(padding: const EdgeInsetsDirectional.only(end: 18), child: Text('${_page + 1} / $_count', style: const TextStyle(color: Color(0xFFFFD98A), fontWeight: FontWeight.bold))))],
      ),
      body: Column(children: [
        Expanded(child: PageView(
          controller: _controller,
          onPageChanged: (v) => setState(() => _page = v),
          children: [
            _pageSheet(null, Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                width: 138,
                height: 138,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(colors: [Color(0xFFFFE6A8), Color(0xFF9C622C)]),
                  boxShadow: const [BoxShadow(color: Color(0x665A351D), blurRadius: 24, offset: Offset(0, 10))],
                ),
                child: ClipOval(
                  child: Image.network(
                    'https://commons.wikimedia.org/wiki/Special:FilePath/Divan_hafiz.jpg',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => const ColoredBox(
                      color: Color(0xFFE8D2A9),
                      child: Icon(Icons.menu_book_rounded, size: 82, color: Color(0xFF44291F)),
                    ),
                    loadingBuilder: (context, child, progress) => progress == null
                        ? child
                        : const ColoredBox(color: Color(0xFFE8D2A9), child: Center(child: CircularProgressIndicator(color: Color(0xFF9C622C)))),
                  ),
                ),
              ),
              const SizedBox(height: 25),
              const Text('دیوان حافظ', style: TextStyle(fontFamily: 'Vazirmatn', fontSize: 38, fontWeight: FontWeight.w900, color: Color(0xFF5A321E))),
              const SizedBox(height: 12),
              const Text('برگزیده‌ای از غزل‌های خواجه شمس‌الدین محمد حافظ شیرازی', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 2, color: Color(0xFF72523A))),
              const SizedBox(height: 8),
              const Text('نگاره تاریخی حافظ • منبع: Wikimedia Commons', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, color: Color(0xFF8A7764))),
              const SizedBox(height: 26),
              Container(width: 90, height: 2, color: const Color(0xFFB88B4A)),
              const SizedBox(height: 16),
              const Text('شعر • معنا • تأمل', style: TextStyle(color: Color(0xFF8A633D), fontWeight: FontWeight.bold)),
              const SizedBox(height: 28),
              const Text('برای ورق‌زدن، صفحه را بکشید یا دکمه صفحه بعد را بزنید', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8A7764), fontSize: 12)),
            ])),
            _pageSheet('غزل نخست • آغاز راه', const Text('الا یا ایها الساقی\n\nالا یا ایها الساقی ادر کأسا و ناولها\nکه عشق آسان نمود اول ولی افتاد مشکل‌ها\n\nبه بوی نافه‌ای کآخر صبا زان طره بگشاید\nز تاب جعد مشکینش چه خون افتاد در دل‌ها\n\nمرا در منزل جانان چه امن عیش چون هر دم\nجرس فریاد می‌دارد که بربندید محمل‌ها', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Vazirmatn', fontStyle: FontStyle.italic, color: Color(0xFF43291F), fontSize: 21, height: 2.1, fontWeight: FontWeight.w700))),
            _pageSheet('غزل نخست • ادامه', const Text('شب تاریک و بیم موج\n\nبه می سجاده رنگین کن گرت پیر مغان گوید\nکه سالک بی‌خبر نبود ز راه و رسم منزل‌ها\n\nشب تاریک و بیم موج و گردابی چنین هایل\nکجا دانند حال ما سبکباران ساحل‌ها\n\nحافظ شیرازی', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Vazirmatn', fontStyle: FontStyle.italic, color: Color(0xFF43291F), fontSize: 21, height: 2.2, fontWeight: FontWeight.w700))),
            _pageSheet('شرح واژگان', const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              _BookTerm(term: 'ساقی', meaning: 'باده‌دهنده؛ در خوانش عرفانی نمادی از بخشنده شور و معرفت.'),
              _BookTerm(term: 'نافه', meaning: 'کیسه خوش‌بوی مشک؛ نماد عطر و لطافت.'),
              _BookTerm(term: 'طره', meaning: 'زلف و موی پیچیده و تاب‌دار.'),
              _BookTerm(term: 'محمل', meaning: 'کجاوه یا وسیله سفر؛ نشانه حرکت و کوچ.'),
              SizedBox(height: 18),
              Text('شب، موج و گرداب در این غزل می‌توانند نماد دشواری، تردید و گذر از مسیرهای ناشناخته باشند.', style: TextStyle(color: Color(0xFF654A36), height: 2, fontSize: 15)),
            ])),
            _pageSheet('تفسیر و برداشت', const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text('راهی که آسان نمی‌ماند', style: TextStyle(color: Color(0xFF8D5129), fontSize: 22, fontWeight: FontWeight.w900)),
              SizedBox(height: 14),
              Text('حافظ از دشواری راه عشق و جست‌وجوی حقیقت سخن می‌گوید. آغاز یک مسیر ممکن است دل‌انگیز و ساده به نظر برسد، اما ادامه آن به صبر، آگاهی و پذیرش دشواری‌ها نیاز دارد. تصویر شب تاریک و موج و گرداب، تجربه روزهای مبهم و پراضطراب را به یاد می‌آورد؛ تجربه‌ای که تماشاگر ساحل‌نشین لزوماً آن را درک نمی‌کند.', style: TextStyle(color: Color(0xFF654A36), height: 2, fontSize: 15)),
              SizedBox(height: 18),
              Text('برداشت برای امروز', style: TextStyle(color: Color(0xFF9A5B2C), fontSize: 18, fontWeight: FontWeight.w900)),
              SizedBox(height: 8),
              Text('اگر در مسیر هدفی با دشواری روبه‌رو شده‌ای، پیش از ناامیدی مکث کن و مسیر را دوباره بسنج. سختی همیشه نشانه بی‌ارزش‌بودن راه نیست؛ اما امید نیز جای بررسی واقعیت‌ها را نمی‌گیرد.', style: TextStyle(color: Color(0xFF654A36), height: 2, fontSize: 15)),
              SizedBox(height: 14),
              Text('این برداشت ادبی و نمادین است؛ فال حافظ پیش‌بینی قطعی آینده یا مبنای تصمیم‌های مهم نیست.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8A7764), height: 1.8, fontSize: 12)),
            ])),
          ],
        )),
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 18), child: Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _page == 0 ? null : () => _move(-1), icon: const Icon(Icons.arrow_forward), label: const Text('صفحه قبل'), style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFFFD98A)))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton.icon(onPressed: _page == _count - 1 ? null : () => _move(1), icon: const Icon(Icons.auto_stories), label: Text(_page == 0 ? 'گشودن کتاب' : 'صفحه بعد'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFF8B45FF)))),
        ])),
      ]),
    ),
  );

  Widget _pageSheet(String? heading, Widget content) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFFFFF4D9), Color(0xFFE8D2A9), Color(0xFFFFF0D0)]),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFB88B4A), width: 2),
        boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Stack(children: [
        Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _BookBorderPainter()))),
        Column(children: [
          if (heading != null) ...[Text(heading, style: const TextStyle(color: Color(0xFF9A5B2C), fontSize: 13, fontWeight: FontWeight.bold)), const SizedBox(height: 10), Container(height: 1, color: const Color(0x66B88B4A)), const SizedBox(height: 8)],
          Expanded(child: Center(child: SingleChildScrollView(child: content))),
          const SizedBox(height: 8),
          const Text('✦  دیوان حافظ  ✦', style: TextStyle(color: Color(0xFF9A5B2C), fontSize: 11, letterSpacing: 1)),
        ]),
      ]),
    ),
  );
}

class _BookTerm extends StatelessWidget {
  const _BookTerm({required this.term, required this.meaning});
  final String term;
  final String meaning;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: RichText(text: TextSpan(style: const TextStyle(color: Color(0xFF654A36), fontSize: 14, height: 1.8), children: [
      TextSpan(text: '$term: ', style: const TextStyle(color: Color(0xFF9A5B2C), fontWeight: FontWeight.w900)),
      TextSpan(text: meaning),
    ])),
  );
}

class _BookBorderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0x229A5B2C)..style = PaintingStyle.stroke..strokeWidth = 1;
    const m = 9.0;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(m, m, size.width - 2*m, size.height - 2*m), const Radius.circular(5)), p);
    for (final x in [m, size.width-m]) { for (final y in [m, size.height-m]) { canvas.drawCircle(Offset(x, y), 5, p); } }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
