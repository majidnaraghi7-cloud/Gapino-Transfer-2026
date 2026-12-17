import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';

void main() => runApp(const GapinoApp());

const gold = Color(0xFFFFC857);
const purple = Color(0xFF8B45FF);
const bg = Color(0xFF100D1B);
const panel = Color(0xFF211A32);

class GapinoApp extends StatelessWidget {
  const GapinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'GAPINO',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: purple,
          brightness: Brightness.dark,
        ),
        fontFamily: 'Roboto',
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class GameScore {
  static int total = 0;
  static int best = 0;
  static int played = 0;

  static void add(int points) {
    total += points;
    played++;
    if (total > best) best = total;
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;

  final pages = const [
    Dashboard(),
    GamesPage(),
    KnowledgePage(),
    MessagesPage(),
    ProfilePage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(child: pages[tab]),
        bottomNavigationBar: NavigationBar(
          backgroundColor: panel,
          indicatorColor: purple.withValues(alpha: 0.25),
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_rounded),
              label: 'خانه',
            ),
            NavigationDestination(
              icon: Icon(Icons.sports_esports),
              label: 'بازی‌ها',
            ),
            NavigationDestination(
              icon: Icon(Icons.psychology),
              label: 'دانستنی',
            ),
            NavigationDestination(
              icon: Icon(Icons.forum),
              label: 'پیام‌ها',
            ),
            NavigationDestination(
              icon: Icon(Icons.person),
              label: 'پروفایل',
            ),
          ],
        ),
      ),
    );
  }
}

class PageTitle extends StatelessWidget {
  final String title;
  final String subtitle;

  const PageTitle(this.title, this.subtitle, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w900,
                color: gold,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              subtitle,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
}

class PremiumCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const PremiumCard({
    super.key,
    required this.child,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF302344), Color(0xFF191323)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: gold.withValues(alpha: 0.35),
          ),
          boxShadow: [
            BoxShadow(
              color: purple.withValues(alpha: 0.10),
              blurRadius: 15,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          ),
        ),
      );
}

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const SizedBox(height: 12),
          Center(
            child: Column(
              children: [
                const Text(
                  'GAPINO',
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4,
                    color: gold,
                  ),
                ),
                const Text(
                  'PLAY • LEARN • GROW',
                  style: TextStyle(
                    letterSpacing: 2,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Majid Naraghizadeh',
                  style: TextStyle(
                    color: gold,
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const Text(
                  'Founder & Creator of GAPINO',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          PremiumCard(
            child: Column(
              children: [
                const Text(
                  'بازی کن، یاد بگیر، رشد کن',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _stat(
                      'امتیاز کل',
                      GameScore.total.toString(),
                      Icons.stars,
                    ),
                    _stat(
                      'بهترین رکورد',
                      GameScore.best.toString(),
                      Icons.emoji_events,
                    ),
                    _stat(
                      'بازی‌ها',
                      GameScore.played.toString(),
                      Icons.gamepad,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const PageTitle(
            'بازی‌های ویژه',
            'چالش‌های متنوع برای ذهن شما',
          ),
          _homeGame(
            context,
            'Code Breaker',
            'رمزگشایی هوشمندانه',
            Icons.lock,
            const CodeBreaker(),
          ),
          _homeGame(
            context,
            'Mind Matrix',
            'تقویت حافظه و تمرکز',
            Icons.grid_view,
            const MindMatrix(),
          ),
          _homeGame(
            context,
            'Word Forge',
            'واژه‌سازی و سرعت ذهن',
            Icons.text_fields,
            const WordForge(),
          ),
          _homeGame(
            context,
            'Mystery Case',
            'پرونده‌های معمایی',
            Icons.manage_search,
            const MysteryCase(),
          ),
          _homeGame(
            context,
            'Knowledge Arena',
            '۵۰۰ پرسش دانستنی',
            Icons.lightbulb,
            const KnowledgePage(),
          ),
          const SizedBox(height: 20),
        ],
      );

  Widget _stat(String label, String value, IconData icon) =>
      Column(
        children: [
          Icon(icon, color: gold, size: 25),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white60,
            ),
          ),
        ],
      );

  Widget _homeGame(
    BuildContext context,
    String title,
    String sub,
    IconData icon,
    Widget page,
  ) =>
      PremiumCard(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => page),
        ),
        child: Row(
          children: [
            Icon(icon, size: 32, color: gold),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.arrow_forward_ios,
              size: 16,
              color: gold,
            ),
          ],
        ),
      );
}

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
        children: [
          const PageTitle(
            'بازی‌ها',
            'پنج تجربه متفاوت و سرگرم‌کننده',
          ),
          _item(
            context,
            'Code Breaker',
            'رمز چهاررقمی را کشف کن',
            Icons.lock,
            const CodeBreaker(),
          ),
          _item(
            context,
            'Mind Matrix',
            'الگوی خانه‌ها را به خاطر بسپار',
            Icons.grid_view,
            const MindMatrix(),
          ),
          _item(
            context,
            'Word Forge',
            'حروف را به واژه تبدیل کن',
            Icons.abc,
            const WordForge(),
          ),
          _item(
            context,
            'Mystery Case',
            'معماها را حل کن',
            Icons.search,
            const MysteryCase(),
          ),
          _item(
            context,
            'Knowledge Arena',
            'دانش عمومی خود را بسنج',
            Icons.school,
            const KnowledgePage(),
          ),
        ],
      );

  Widget _item(
    BuildContext c,
    String t,
    String s,
    IconData i,
    Widget p,
  ) =>
      PremiumCard(
        onTap: () => Navigator.push(
          c,
          MaterialPageRoute(builder: (_) => p),
        ),
        child: Row(
          children: [
            Icon(i, color: gold, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    s,
                    style: const TextStyle(
                      color: Colors.white60,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.play_circle,
              color: purple,
            ),
          ],
        ),
      );
}

class GamePage extends StatelessWidget {
  final String title;
  final String description;
  final Widget child;

  const GamePage({
    super.key,
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(title),
          backgroundColor: panel,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: gold,
                  fontSize: 17,
                ),
              ),
              const SizedBox(height: 18),
              child,
            ],
          ),
        ),
      );
}

class CodeBreaker extends StatefulWidget {
  const CodeBreaker({super.key});

  @override
  State<CodeBreaker> createState() => _CodeBreakerState();
}

class _CodeBreakerState extends State<CodeBreaker> {
  final random = Random();
  late String secret;
  final controller = TextEditingController();
  final List<String> history = [];

  String message = 'یک عدد چهاررقمی بدون رقم تکراری وارد کن.';
  int attempts = 0;
  bool done = false;

  @override
  void initState() {
    super.initState();
    reset();
  }

  void reset() {
    final digits = List.generate(10, (i) => i)..shuffle(random);
    secret = digits.take(4).join();

    history.clear();
    attempts = 0;
    done = false;
    message = 'رمز چهاررقمی را پیدا کن.';
    controller.clear();

    setState(() {});
  }

  void check() {
    final guess = controller.text.trim();

    if (done) return;

    if (guess.length != 4 ||
        int.tryParse(guess) == null ||
        guess.split('').toSet().length != 4) {
      setState(() {
        message = 'چهار رقم متفاوت وارد کن.';
      });
      return;
    }

    attempts++;
    int exact = 0;
    int misplaced = 0;

    for (int i = 0; i < 4; i++) {
      if (guess[i] == secret[i]) {
        exact++;
      } else if (secret.contains(guess[i])) {
        misplaced++;
      }
    }

    history.insert(
      0,
      '$guess  |  درست: $exact  |  جابه‌جا: $misplaced',
    );

    controller.clear();

    if (exact == 4) {
      done = true;
      GameScore.add(max(10, 110 - attempts * 10));
      message = 'آفرین! رمز را در $attempts تلاش کشف کردی.';
    } else if (attempts >= 10) {
      done = true;
      message = 'فرصت تمام شد. رمز $secret بود.';
    } else {
      message = 'درست: $exact  |  جابه‌جا: $misplaced';
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) => GamePage(
        title: 'CODE BREAKER',
        description: 'رمز مخفی را در حداکثر ۱۰ تلاش پیدا کن.',
        child: Column(
          children: [
            PremiumCard(
              child: Text(
                message,
                textAlign: TextAlign.center,
              ),
            ),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              maxLength: 4,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                labelText: 'چهار رقم متفاوت',
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: done ? null : check,
              child: const Text('بررسی رمز'),
            ),
            OutlinedButton(
              onPressed: reset,
              child: const Text('بازی جدید'),
            ),
            const SizedBox(height: 15),
            ...history.map(
              (h) => PremiumCard(child: Text(h)),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class MindMatrix extends StatefulWidget {
  const MindMatrix({super.key});

  @override
  State<MindMatrix> createState() => _MindMatrixState();
}

class _MindMatrixState extends State<MindMatrix> {
  final random = Random();
  List<int> sequence = [];
  int index = 0;
  int level = 1;
  bool showing = false;
  bool started = false;

  String message = 'شروع را بزن و الگو را به خاطر بسپار.';

  Future<void> start() async {
    sequence = List.generate(
      level + 2,
      (_) => random.nextInt(9),
    );

    index = 0;
    started = true;
    showing = true;

    setState(() {});

    await Future.delayed(
      Duration(milliseconds: 650 * sequence.length),
    );

    if (!mounted) return;

    showing = false;
    message = 'حالا خانه‌ها را به ترتیب انتخاب کن.';

    setState(() {});
  }

  void tap(int cell) {
    if (!started || showing) return;

    if (sequence[index] != cell) {
      message = 'اشتباه شد! دوباره تلاش کن.';
      level = max(1, level - 1);
      started = false;
      setState(() {});
      return;
    }

    index++;

    if (index == sequence.length) {
      GameScore.add(level * 20);
      level++;
      started = false;
      message = 'عالی بود! مرحله بعد آماده است.';
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) => GamePage(
        title: 'MIND MATRIX',
        description: 'مرحله $level',
        child: Column(
          children: [
            PremiumCard(
              child: Text(
                message,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 300,
              child: GridView.count(
                crossAxisCount: 3,
                physics: const NeverScrollableScrollPhysics(),
                children: List.generate(9, (i) {
                  final lit = showing && sequence.contains(i);

                  return GestureDetector(
                    onTap: () => tap(i),
                    child: Container(
                      margin: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: lit ? gold : panel,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: purple),
                      ),
                      child: Center(
                        child: Text(
                          lit ? '★' : '●',
                          style: TextStyle(
                            fontSize: 25,
                            color: lit ? bg : Colors.white24,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            ElevatedButton(
              onPressed: start,
              child: const Text('شروع مرحله'),
            ),
          ],
        ),
      );
}

class WordForge extends StatefulWidget {
  const WordForge({super.key});

  @override
  State<WordForge> createState() => _WordForgeState();
}

class _WordForgeState extends State<WordForge> {
  final words = [
    'کتاب',
    'باران',
    'بهار',
    'دانش',
    'آسمان',
    'درخت',
    'دوستی',
    'اندیشه',
    'ستاره',
    'زندگی',
  ];

  final random = Random();
  late String answer;
  late String scrambled;
  final controller = TextEditingController();

  String message = 'حروف به‌هم‌ریخته را مرتب کن.';
  int score = 0;

  @override
  void initState() {
    super.initState();
    next();
  }

  void next() {
    answer = words[random.nextInt(words.length)];

    final chars = answer.split('')..shuffle(random);
    scrambled = chars.join('  ');

    controller.clear();
    setState(() {});
  }

  void check() {
    if (controller.text.trim() == answer) {
      score += 10;
      GameScore.add(10);
      message = 'درست گفتی! امتیاز: $score';
      next();
    } else {
      message = 'این واژه درست نیست؛ دوباره امتحان کن.';
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) => GamePage(
        title: 'WORD FORGE',
        description: 'واژه پنهان را کشف کن.',
        child: Column(
          children: [
            PremiumCard(
              child: Center(
                child: Text(
                  scrambled,
                  style: const TextStyle(
                    fontSize: 28,
                    color: gold,
                  ),
                ),
              ),
            ),
            Text('امتیاز: $score'),
            TextField(
              controller: controller,
              textAlign: TextAlign.center,
              decoration: const InputDecoration(
                labelText: 'پاسخ شما',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            ElevatedButton(
              onPressed: check,
              child: const Text('ثبت پاسخ'),
            ),
            TextButton(
              onPressed: next,
              child: const Text('رد کردن'),
            ),
          ],
        ),
      );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class MysteryCase extends StatefulWidget {
  const MysteryCase({super.key});

  @override
  State<MysteryCase> createState() => _MysteryCaseState();
}

class _MysteryCaseState extends State<MysteryCase> {
  final List<List<dynamic>> cases = const [
    [
      'آن چیست که هرچه از آن برداری بزرگ‌تر می‌شود؟',
      ['چاله', 'کوه', 'کتاب', 'ساعت'],
      0,
    ],
    [
      'کدام مورد همیشه در آینده است؟',
      ['دیروز', 'امروز', 'فردا', 'دیشب'],
      2,
    ],
    [
      'چه چیزی کلید دارد اما قفل باز نمی‌کند؟',
      ['در', 'پیانو', 'صندوق', 'پنجره'],
      1,
    ],
    [
      'کدام عدد با وارونه شدن تغییری نمی‌کند؟',
      ['۶', '۸', '۹', '۲'],
      1,
    ],
    [
      'چه چیزی بدون پا حرکت می‌کند؟',
      ['سنگ', 'رودخانه', 'درخت', 'میز'],
      1,
    ],
  ];

  int current = 0;
  String message = 'پاسخ درست را انتخاب کن.';
  bool answered = false;

  void choose(int i) {
    if (answered) return;

    answered = true;

    if (i == cases[current][2]) {
      message = 'درست است! پرونده حل شد.';
      GameScore.add(25);
    } else {
      message =
          'پاسخ صحیح: ${cases[current][1][cases[current][2]]}';
    }

    setState(() {});
  }

  void next() {
    current = (current + 1) % cases.length;
    answered = false;
    message = 'پرونده جدید آماده است.';
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final item = cases[current];

    return GamePage(
      title: 'MYSTERY CASE',
      description: 'پرونده ${current + 1}',
      child: Column(
        children: [
          PremiumCard(
            child: Text(
              item[0] as String,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19),
            ),
          ),
          ...(item[1] as List<String>).asMap().entries.map(
                (e) => PremiumCard(
                  onTap: () => choose(e.key),
                  child: Center(child: Text(e.value)),
                ),
              ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
          ),
          ElevatedButton(
            onPressed: next,
            child: const Text('پرونده بعدی'),
          ),
        ],
      ),
    );
  }
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int answer;
  final String category;

  const QuizQuestion(
    this.question,
    this.options,
    this.answer,
    this.category,
  );
}

class QuestionBank {
  static final List<QuizQuestion> all = _build();

  static List<QuizQuestion> _build() {
    final q = <QuizQuestion>[
      const QuizQuestion(
        'بزرگ‌ترین سیاره منظومه شمسی کدام است؟',
        ['زمین', 'مشتری', 'مریخ', 'زهره'],
        1,
        'نجوم',
      ),
      const QuizQuestion(
        'نماد شیمیایی اکسیژن چیست؟',
        ['O', 'Ox', 'C', 'H'],
        0,
        'علوم',
      ),
      const QuizQuestion(
        'پایتخت ژاپن کدام است؟',
        ['پکن', 'سئول', 'توکیو', 'بانکوک'],
        2,
        'جغرافیا',
      ),
      const QuizQuestion(
        'نویسنده شاهنامه کیست؟',
        ['حافظ', 'فردوسی', 'سعدی', 'مولوی'],
        1,
        'ادبیات',
      ),
      const QuizQuestion(
        'کدام سیاره به سیاره سرخ معروف است؟',
        ['مریخ', 'زحل', 'عطارد', 'نپتون'],
        0,
        'نجوم',
      ),
      const QuizQuestion(
        'آب در فشار معمولی در چند درجه می‌جوشد؟',
        ['۵۰', '۷۵', '۱۰۰', '۱۲۰'],
        2,
        'علوم',
      ),
      const QuizQuestion(
        'واحد اندازه‌گیری جریان الکتریکی چیست؟',
        ['ولت', 'آمپر', 'وات', 'اهم'],
        1,
        'فیزیک',
      ),
      const QuizQuestion(
        'کدام قاره بزرگ‌ترین است؟',
        ['آفریقا', 'اروپا', 'آسیا', 'استرالیا'],
        2,
        'جغرافیا',
      ),
      const QuizQuestion(
        'زبان رسمی برزیل چیست؟',
        ['اسپانیایی', 'پرتغالی', 'فرانسوی', 'انگلیسی'],
        1,
        'زبان',
      ),
      const QuizQuestion(
        'کدام اندام خون را پمپاژ می‌کند؟',
        ['ریه', 'کبد', 'قلب', 'کلیه'],
        2,
        'زیست',
      ),
      const QuizQuestion(
        'عدد پی تقریباً برابر است با؟',
        ['۲٫۱۴', '۳٫۱۴', '۴٫۱۳', '۱٫۳۴'],
        1,
        'ریاضی',
      ),
      const QuizQuestion(
        'نزدیک‌ترین ستاره به زمین چیست؟',
        ['شباهنگ', 'خورشید', 'قطبی', 'نسرواقع'],
        1,
        'نجوم',
      ),
      const QuizQuestion(
        'کدام فلز در دمای اتاق مایع است؟',
        ['آهن', 'مس', 'جیوه', 'طلا'],
        2,
        'علوم',
      ),
      const QuizQuestion(
        'سازنده نظریه نسبیت کیست؟',
        ['نیوتن', 'اینشتین', 'گالیله', 'ادیسون'],
        1,
        'دانش',
      ),
      const QuizQuestion(
        'کدام اقیانوس بزرگ‌تر است؟',
        ['اطلس', 'هند', 'آرام', 'منجمد شمالی'],
        2,
        'جغرافیا',
      ),
      const QuizQuestion(
        'کدام گاز برای تنفس انسان ضروری است؟',
        ['اکسیژن', 'هلیوم', 'نئون', 'هیدروژن'],
        0,
        'زیست',
      ),
      const QuizQuestion(
        'پایتخت ایتالیا کدام است؟',
        ['میلان', 'رم', 'ونیز', 'ناپل'],
        1,
        'جغرافیا',
      ),
      const QuizQuestion(
        'کدام سیاره حلقه‌های برجسته دارد؟',
        ['زحل', 'زمین', 'مریخ', 'عطارد'],
        0,
        'نجوم',
      ),
      const QuizQuestion(
        'واحد نیرو در SI چیست؟',
        ['ژول', 'نیوتن', 'وات', 'پاسکال'],
        1,
        'فیزیک',
      ),
      const QuizQuestion(
        'کدام ویتامین با نور خورشید در پوست ساخته می‌شود؟',
        ['A', 'B12', 'C', 'D'],
        3,
        'زیست',
      ),
    ];

    // ۴۸۰ پرسش محاسباتی؛ مجموع بانک پرسش‌ها ۵۰۰ سؤال است.
    for (int i = 0; i < 480; i++) {
      final a = 11 + (i * 7 % 89);
      final b = 2 + (i * 11 % 37);
      final op = i % 4;

      late int answer;
      late String symbol;

      if (op == 0) {
        answer = a + b;
        symbol = '+';
      } else if (op == 1) {
        answer = a - b;
        symbol = '−';
      } else if (op == 2) {
        answer = a * (b % 9 + 1);
        symbol = '×';
      } else {
        final divisor = b % 9 + 1;
        answer = a;
        final dividend = a * divisor;

        q.add(
          _mathQuestion(
            dividend,
            divisor,
            '/',
            answer,
            i,
          ),
        );
        continue;
      }

      q.add(
        _mathQuestion(
          a,
          b,
          symbol,
          answer,
          i,
        ),
      );
    }

    return q;
  }

  static QuizQuestion _mathQuestion(
    int a,
    int b,
    String op,
    int answer,
    int seed,
  ) {
    final choices = <int>{
      answer,
      answer + 2 + seed % 5,
      answer - 1 - seed % 4,
      answer + 7 + seed % 9,
    }.toList()
      ..shuffle(Random(seed));

    return QuizQuestion(
      '$a $op $b = ؟',
      choices.map((e) => e.toString()).toList(),
      choices.indexOf(answer),
      'محاسبات ذهنی',
    );
  }
}

class KnowledgePage extends StatefulWidget {
  const KnowledgePage({super.key});

  @override
  State<KnowledgePage> createState() => _KnowledgePageState();
}

class _KnowledgePageState extends State<KnowledgePage> {
  final random = Random();

  int index = 0;
  int score = 0;
  int? selected;

  late List<QuizQuestion> questions;

  @override
  void initState() {
    super.initState();
    questions = List.of(QuestionBank.all)..shuffle(random);
  }

  void answer(int i) {
    if (selected != null) return;

    selected = i;

    if (i == questions[index].answer) {
      score += 10;
      GameScore.add(10);
    }

    setState(() {});
  }

  void next() {
    index++;
    selected = null;

    if (index >= questions.length) {
      index = 0;
      questions.shuffle(random);
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = questions[index];

    return GamePage(
      title: 'KNOWLEDGE ARENA',
      description:
          'پرسش ${index + 1} از ${questions.length}  |  امتیاز: $score',
      child: Column(
        children: [
          PremiumCard(
            child: Column(
              children: [
                Text(
                  q.category,
                  style: const TextStyle(color: gold),
                ),
                const SizedBox(height: 12),
                Text(
                  q.question,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          ...q.options.asMap().entries.map((e) {
            Color? color;

            if (selected != null && e.key == q.answer) {
              color = Colors.green;
            }

            if (selected == e.key && e.key != q.answer) {
              color = Colors.red;
            }

            return PremiumCard(
              onTap: () => answer(e.key),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(3),
                child: Text(
                  e.value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    color: color,
                  ),
                ),
              ),
            );
          }),
          if (selected != null)
            ElevatedButton(
              onPressed: next,
              child: const Text('سؤال بعدی'),
            ),
        ],
      ),
    );
  }
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final controller = TextEditingController();

  final messages = <String>[
    'به گپینو خوش آمدید! این بخش فعلاً محلی است.',
  ];

  void send() {
    final value = controller.text.trim();

    if (value.isEmpty) return;

    setState(() {
      messages.add(value);
      controller.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const PageTitle(
            'پیام‌ها',
            'گفت‌وگوی آزمایشی روی همین دستگاه',
          ),
          Expanded(
            child: ListView(
              children: messages
                  .map((m) => PremiumCard(child: Text(m)))
                  .toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    decoration: const InputDecoration(
                      hintText: 'پیام خود را بنویسید',
                    ),
                  ),
                ),
                IconButton(
                  onPressed: send,
                  icon: const Icon(
                    Icons.send,
                    color: gold,
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Widget _profileItem(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, color: gold, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.white,
                height: 1.6,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title),
          Text(
            value,
            style: const TextStyle(color: gold),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const PageTitle(
          'پروفایل کاربری',
          'هویت شما در دنیای گپینو',
        ),
        const SizedBox(height: 12),

        // تصویر پروفایل سازنده
        Center(
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: gold,
                width: 2,
              ),
              boxShadow: [
                BoxShadow(
                  color: purple.withValues(alpha: 0.35),
                  blurRadius: 22,
                  spreadRadius: 3,
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/gapino_founder_full.jpg',
                width: 116,
                height: 116,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 116,
                    height: 116,
                    color: purple,
                    child: const Icon(
                      Icons.person,
                      size: 65,
                      color: Colors.white,
                    ),
                  );
                },
              ),
            ),
          ),
        ),

        const SizedBox(height: 18),

        const Center(
          child: Text(
            'Majid Naraghizadeh',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 23,
              color: gold,
              fontWeight: FontWeight.bold,
              fontStyle: FontStyle.italic,
            ),
          ),
        ),

        const SizedBox(height: 6),

        const Center(
          child: Text(
            'Founder & Creator of GAPINO',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white70,
              letterSpacing: 1,
              fontSize: 12,
            ),
          ),
        ),

        const SizedBox(height: 8),

        const Center(
          child: Text(
            'PLAY • LEARN • GROW',
            style: TextStyle(
              color: gold,
              letterSpacing: 2,
              fontSize: 12,
            ),
          ),
        ),

        PremiumCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: Text(
                  'معرفی سازنده',
                  style: TextStyle(
                    color: gold,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _profileItem(
                Icons.psychology,
                'پژوهشگر روانشناسی بالینی',
              ),
              _profileItem(
                Icons.language,
                'معلم و دانشجوی زبان انگلیسی',
              ),
              _profileItem(
                Icons.computer,
                'علاقمند به حوزه فناوری و برنامه نویسی',
              ),
              _profileItem(
                Icons.lightbulb_outline,
                'مبتکر و صاحب اندیشه',
              ),
              _profileItem(
                Icons.code,
                'طراح و برنامه نویس گپینو',
              ),
            ],
          ),
        ),

        PremiumCard(
          child: Column(
            children: [
              const Text(
                'دستاوردهای گپینو',
                style: TextStyle(
                  color: gold,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              _row(
                'امتیاز کل',
                GameScore.total.toString(),
              ),
              _row(
                'بهترین رکورد',
                GameScore.best.toString(),
              ),
              _row(
                'تعداد بازی‌ها',
                GameScore.played.toString(),
              ),
            ],
          ),
        ),

        PremiumCard(
          child: Column(
            children: [
              const Text(
                'درباره گپینو',
                style: TextStyle(
                  color: gold,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'گپینو؛ فضایی برای بازی، یادگیری و رشد ذهنی.',
                textAlign: TextAlign.center,
                style: TextStyle(height: 1.8),
              ),
              const SizedBox(height: 12),
              const Text(
                'PLAY • LEARN • GROW',
                style: TextStyle(
                  letterSpacing: 2,
                  color: gold,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
      ],
    );
  }
}
