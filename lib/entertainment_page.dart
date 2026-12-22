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
    Text(title, style: const TextStyle(color: _gold, fontSize: 23, fontWeight: FontWeight.w900)),
    const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: Colors.white60, height: 1.6)),
  ]));

  Widget _card(Widget child) => Container(margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7), padding: const EdgeInsets.all(16), decoration: BoxDecoration(
    gradient: const LinearGradient(colors: [Color(0xFF302344), Color(0xFF191323)]),
    borderRadius: BorderRadius.circular(20), border: Border.all(color: _gold.withValues(alpha: 0.3)),
  ), child: child);

  Widget _detail(String title, String value) => Padding(padding: const EdgeInsets.symmetric(vertical: 5), child: RichText(text: TextSpan(
    style: const TextStyle(color: Colors.white, fontSize: 14),
    children: [TextSpan(text: title + ': ', style: const TextStyle(color: _gold, fontWeight: FontWeight.bold)), TextSpan(text: value)],
  )));
}
