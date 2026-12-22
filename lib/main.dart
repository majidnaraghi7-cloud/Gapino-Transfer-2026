
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'games/speed_race.dart';
import 'games/mystery_case.dart';
import 'content_hub.dart';
import 'entertainment_page.dart';
import 'presentation/gapino_hub.dart';
import 'revenue_hub.dart';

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
      title: 'GAPINO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: purple,
          brightness: Brightness.dark,
          surface: panel,
        ),
        useMaterial3: true,
        fontFamily: 'Vazirmatn',
        visualDensity: VisualDensity.standard,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: <TargetPlatform, PageTransitionsBuilder>{
            TargetPlatform.android: _GapinoPageTransitionsBuilder(),
            TargetPlatform.iOS: _GapinoPageTransitionsBuilder(),
            TargetPlatform.linux: _GapinoPageTransitionsBuilder(),
            TargetPlatform.macOS: _GapinoPageTransitionsBuilder(),
            TargetPlatform.windows: _GapinoPageTransitionsBuilder(),
          },
        ),
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontSize: 30, fontWeight: FontWeight.w900, height: 1.25, letterSpacing: -.5),
          headlineLarge: TextStyle(fontSize: 25, fontWeight: FontWeight.w900, height: 1.3),
          headlineMedium: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, height: 1.35),
          titleLarge: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, height: 1.45),
          titleMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
          bodyLarge: TextStyle(fontSize: 15, height: 1.85, color: Color(0xFFF0ECF8)),
          bodyMedium: TextStyle(fontSize: 13, height: 1.8, color: Color(0xFFD0CADD)),
          bodySmall: TextStyle(fontSize: 11, height: 1.65, color: Color(0xFFA8A1B5)),
          labelLarge: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, height: 1.4),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF171323),
          foregroundColor: Color(0xFFFFD27A),
          centerTitle: false,
          elevation: 0,
          titleTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w900, color: Color(0xFFFFD27A), height: 1.4),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white.withValues(alpha: .045),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          hintStyle: const TextStyle(color: Color(0xFF92899F), fontSize: 13),
          labelStyle: const TextStyle(color: Color(0xFFD7CDE8), fontSize: 13),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: const BorderSide(color: Color(0x332F2A3D))),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: const BorderSide(color: Color(0x332F2A3D))),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(17), borderSide: const BorderSide(color: gold, width: 1.4)),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: const Color(0xFF211A32),
          selectedColor: const Color(0xFF49356F),
          side: BorderSide(color: gold.withValues(alpha: .22)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        ),
        dividerTheme: DividerThemeData(color: Colors.white.withValues(alpha: .08), thickness: 1, space: 22),
        bottomSheetTheme: BottomSheetThemeData(
          backgroundColor: panel,
          modalBackgroundColor: panel,
          showDragHandle: true,
          dragHandleColor: Colors.white24,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6F4BC3),
            foregroundColor: Colors.white,
            elevation: 5,
            shadowColor: purple.withValues(alpha: .25),
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: gold,
            side: BorderSide(color: gold.withValues(alpha: .45)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ),
        cardTheme: CardThemeData(
          color: panel,
          elevation: 7,
          shadowColor: Colors.black.withValues(alpha: .28),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: gold.withValues(alpha: .12))),
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        ),
      ),
      home: const HomePage(),
    );
  }
}

class _GapinoPageTransitionsBuilder extends PageTransitionsBuilder {
  const _GapinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(.035, .018),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class GameScore {
  static int total = 0;
  static int best = 0;
  static int played = 0;
  static int coins = 120;
  static final ValueNotifier<int> coinBalance = ValueNotifier<int>(120);
  static final Set<String> unlockedStages = {'all|1'};

  static Future<void> loadCoins() async {
    final prefs = await SharedPreferences.getInstance();
    coins = prefs.getInt('gapino_coins') ?? 120;
    coinBalance.value = coins;
    unlockedStages.addAll(prefs.getStringList('gapino_unlocked_stages') ?? const []);
  }

  static Future<bool> unlockStage(String game, int stage, int amount) async {
    final key = '$game|$stage';
    if (unlockedStages.contains(key) || stage == 1) return true;
    if (coins < amount) return false;
    coins -= amount;
    unlockedStages.add(key);
    coinBalance.value = coins;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('gapino_coins', coins);
    await prefs.setStringList('gapino_unlocked_stages', unlockedStages.toList());
    return true;
  }

  static void add(int points) {
    total += points;
    played++;
    if (total > best) best = total;
    coins += max(1, points ~/ 10);
    coinBalance.value = coins;
    SharedPreferences.getInstance().then((prefs) => prefs.setInt('gapino_coins', coins));
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    GameScore.coinBalance.addListener(_coinsChanged);
    GameScore.loadCoins();
  }

  void _coinsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    GameScore.coinBalance.removeListener(_coinsChanged);
    super.dispose();
  }

  final pages = const [
    Dashboard(),
    GamesPage(),
    KnowledgePage(),
    ProfilePage(),
    RevenueHubPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(begin: const Offset(.025, 0), end: Offset.zero).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey<int>(tab),
              child: tab == 0
                  ? GapinoDashboard(
                      coins: GameScore.coinBalance,
                      onOpenGames: () => setState(() => tab = 1),
                      onOpenBooks: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BooksPage())),
                      onOpenFilms: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FilmsPage())),
                      onOpenFortune: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EntertainmentHubPage())),
                    )
                  : pages[tab],
            ),
          ),
        ),
        bottomNavigationBar: _PremiumNavigationBar(
          selectedIndex: tab,
          onSelected: (v) => setState(() => tab = v),
        ),
      ),
    );
  }
}

class _PremiumNavigationBar extends StatelessWidget {
  const _PremiumNavigationBar({required this.selectedIndex, required this.onSelected});
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = <(IconData, String)>[
    (Icons.grid_view_rounded, 'خانه'),
    (Icons.sports_esports_rounded, 'بازی'),
    (Icons.auto_awesome_rounded, 'کشف'),
    (Icons.person_rounded, 'من'),
    (Icons.workspace_premium_rounded, 'ویژه'),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 9),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xF0121725),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: Colors.white.withValues(alpha: .10)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Row(
        children: List.generate(_items.length, (index) {
          final selected = selectedIndex == index;
          final item = _items[index];
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(17),
              onTap: () => onSelected(index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17),
                  gradient: selected ? const LinearGradient(colors: [Color(0xFF4C3B86), Color(0xFF292545)]) : null,
                  border: selected ? Border.all(color: const Color(0xFF9C84FF).withValues(alpha: .32)) : null,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(item.$1, size: 20, color: selected ? const Color(0xFFFFD27A) : Colors.white54),
                  const SizedBox(height: 4),
                  Text(item.$2, style: TextStyle(fontSize: 10, fontWeight: selected ? FontWeight.w900 : FontWeight.w600, color: selected ? Colors.white : Colors.white54)),
                ]),
              ),
            ),
          );
        }),
      ),
    ),
  );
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
        Row(children: [
          Container(width: 4, height: 27, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [gold, purple]),
          )),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: const TextStyle(
            fontSize: 25, fontWeight: FontWeight.w900, color: gold, height: 1.35,
          ))),
        ]),
        const SizedBox(height: 7),
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 14),
          child: Text(subtitle, style: TextStyle(
            color: Colors.white.withValues(alpha: 0.66), height: 1.8, fontSize: 13,
          )),
        ),
      ],
    ),
  );
}

class PremiumCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const PremiumCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF302344), Color(0xFF191323)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: gold.withValues(alpha: 0.27)),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: .24), blurRadius: 21, offset: const Offset(0, 8)),
        BoxShadow(color: purple.withValues(alpha: 0.08), blurRadius: 18),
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
      const SizedBox(height: 15),
      const Center(child: Column(children: [
        Text('GAPINO', style: TextStyle(
          fontSize: 36, fontWeight: FontWeight.w900,
          letterSpacing: 4, color: gold,
        )),
        Text('PLAY • LEARN • GROW', style: TextStyle(
          letterSpacing: 2, color: Colors.white70,
        )),
        SizedBox(height: 5),
        Text('Majid Naraghizadeh', style: TextStyle(
          color: gold, fontStyle: FontStyle.italic,
        )),
        Text('Founder & Creator of GAPINO', style: TextStyle(
          color: Colors.white54, fontSize: 11,
        )),
      ])),
      const SizedBox(height: 20),
      PremiumCard(child: Column(children: [
        const Text('بازی کن، یاد بگیر، رشد کن',
          style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
        const SizedBox(height: 15),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _stat('امتیاز کل', GameScore.total, Icons.stars),
          _stat('بهترین رکورد', GameScore.best, Icons.emoji_events),
          _stat('بازی‌ها', GameScore.played, Icons.gamepad),
          ValueListenableBuilder<int>(
            valueListenable: GameScore.coinBalance,
            builder: (_, value, __) => _stat('سکه', value, Icons.monetization_on),
          ),
        ]),
      ])),
      const PageTitle('بازی‌های ویژه', 'چالش‌های متنوع برای ذهن شما'),
      PremiumCard(child: Row(children: [
        const Icon(Icons.sports_esports, color: gold, size: 30),
        const SizedBox(width: 12),
        const Expanded(child: Text('دو تجربه اصلی گپینو را در زبانه «بازی‌ها» امتحان کن: مسابقه سرعت و پرونده مرموز.')),
      ])),
      const PageTitle('کتابخانه‌های گپینو', 'فیلم ببین، کتاب کشف کن و به فهرست شخصی‌ات اضافه کن'),
      PremiumCard(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const FilmsPage())),
        child: const Row(children: [
          Icon(Icons.movie, color: gold, size: 30), SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('کتابخانه فیلم', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('معرفی فیلم‌ها و ذخیره آثار منتخب', style: TextStyle(color: Colors.white60)),
          ])),
          Icon(Icons.chevron_left, color: gold),
        ]),
      ),
      PremiumCard(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BooksPage())),
        child: const Row(children: [
          Icon(Icons.menu_book, color: gold, size: 30), SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('کتابخانه هفتگی', style: TextStyle(fontWeight: FontWeight.bold)),
            Text('سه پیشنهاد تازه با پیش‌نمایش آفلاین', style: TextStyle(color: Colors.white60)),
          ])),
          Icon(Icons.chevron_left, color: gold),
        ]),
      ),
      const SizedBox(height: 20),
    ],
  );

  static Widget _stat(String label, int value, IconData icon) => Column(
    children: [
      Icon(icon, color: gold, size: 25),
      const SizedBox(height: 5),
      Text('$value', style: const TextStyle(
        fontSize: 19, fontWeight: FontWeight.bold,
      )),
      Text(label, style: const TextStyle(
        fontSize: 11, color: Colors.white60,
      )),
    ],
  );


}

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  @override
  Widget build(BuildContext context) => GapinoGamesHub(
    coins: GameScore.coinBalance,
    onOpenFortune: () => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const EntertainmentHubPage()),
    ),
    onGameTap: (game) {
      switch (game) {
        case 'highway':
          _chooseStage(context, 'مسابقه سرعت',
            (stage) => HighwayRacingPage(onScore: GameScore.add, stage: stage));
          break;
        case 'mystery':
          Navigator.push(context, MaterialPageRoute(
            builder: (_) => MysteryCasePage(onScore: GameScore.add),
          ));
          break;
      }
    },
  );

  void _chooseStage(BuildContext context, String title, Widget Function(int stage) buildPage) {
    const costs = [0, 0, 0, 0, 100, 150, 220, 300];
    showDialog<void>(context: context, builder: (dialogContext) =>
      AlertDialog(
        backgroundColor: panel,
        title: Text(title, style: const TextStyle(color: gold)),
        content: ValueListenableBuilder<int>(
          valueListenable: GameScore.coinBalance,
          builder: (_, coins, __) => Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(costs.length, (i) {
              final stage = i + 1;
              final cost = costs[i];
              final canAfford = coins >= cost;
              return ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(cost == 0 ? Icons.lock_open : Icons.stars,
                  color: cost == 0 ? Colors.greenAccent : gold),
                title: Text('مرحله $stage'),
                subtitle: Text(cost == 0 ? 'رایگان' : GameScore.unlockedStages.contains('$title|$stage') ? 'باز شده' : '$cost سکه برای بازکردن'),
                trailing: const Icon(Icons.chevron_left),
                enabled: canAfford || GameScore.unlockedStages.contains('$title|$stage'),
                onTap: () async {
                  Navigator.pop(dialogContext);
                  if (cost > 0) {
                    final paid = await GameScore.unlockStage(title, stage, cost);
                    if (!paid) {
                      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('سکه کافی نداری؛ ابتدا با بازی‌کردن سکه جمع کن.')));
                      return;
                    }
                  }
                  if (!context.mounted) return;
                  Navigator.push(context, MaterialPageRoute(builder: (_) =>
                    Scaffold(
                      appBar: AppBar(title: Text('$title - مرحله $stage'), backgroundColor: panel),
                      body: buildPage(stage),
                    )));
                },
              );
            }),
          ),
        ),
      ),
    );
  }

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
    appBar: AppBar(title: Text(title), backgroundColor: panel),
    body: SafeArea(child: ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text(description, textAlign: TextAlign.center,
          style: const TextStyle(color: gold, fontSize: 17)),
        const SizedBox(height: 18),
        child,
      ],
    )),
  );
}

class CodeBreaker extends StatefulWidget {
  const CodeBreaker({super.key});

  @override
  State<CodeBreaker> createState() => _CodeBreakerState();
}

class _CodeBreakerState extends State<CodeBreaker> {
  final random = Random();
  final controller = TextEditingController();
  final List<String> history = [];
  late String secret;
  String message = 'رمز چهاررقمی را پیدا کن.';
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
      setState(() => message = 'چهار رقم متفاوت وارد کن.');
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

    history.insert(0,
      '$guess | درست: $exact | جابه‌جا: $misplaced');
    controller.clear();

    if (exact == 4) {
      done = true;
      GameScore.add(max(10, 110 - attempts * 10));
      message = 'آفرین! رمز را در $attempts تلاش کشف کردی.';
    } else if (attempts >= 10) {
      done = true;
      message = 'فرصت تمام شد. رمز $secret بود.';
    } else {
      message = 'درست: $exact | جابه‌جا: $misplaced';
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => GamePage(
    title: 'CODE BREAKER',
    description: 'رمز مخفی را در حداکثر ۱۰ تلاش پیدا کن.',
    child: Column(children: [
      PremiumCard(child: Text(message, textAlign: TextAlign.center)),
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        maxLength: 4,
        textAlign: TextAlign.center,
        decoration: const InputDecoration(labelText: 'چهار رقم متفاوت'),
      ),
      ElevatedButton(onPressed: done ? null : check,
        child: const Text('بررسی رمز')),
      OutlinedButton(onPressed: reset, child: const Text('بازی جدید')),
      ...history.map((h) => PremiumCard(child: Text(h))),
    ]),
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
    sequence = List.generate(level + 2, (_) => random.nextInt(9));
    index = 0;
    started = true;
    showing = true;
    setState(() {});

    await Future.delayed(Duration(milliseconds: 650 * sequence.length));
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
    child: Column(children: [
      PremiumCard(child: Text(message, textAlign: TextAlign.center)),
      SizedBox(height: 300, child: GridView.count(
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
              child: Center(child: Text(lit ? '★' : '●',
                style: TextStyle(fontSize: 25,
                  color: lit ? bg : Colors.white24))),
            ),
          );
        }),
      )),
      ElevatedButton(onPressed: start, child: const Text('شروع مرحله')),
    ]),
  );
}

class WordForge extends StatefulWidget {
  const WordForge({super.key});

  @override
  State<WordForge> createState() => _WordForgeState();
}

class _WordForgeState extends State<WordForge> {
  final words = ['کتاب', 'باران', 'بهار', 'دانش', 'آسمان',
    'درخت', 'دوستی', 'اندیشه', 'ستاره', 'زندگی'];
  final random = Random();
  final controller = TextEditingController();
  late String answer;
  late String scrambled;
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
    child: Column(children: [
      PremiumCard(child: Center(child: Text(scrambled,
        style: const TextStyle(fontSize: 28, color: gold)))),
      Text('امتیاز: $score'),
      TextField(controller: controller, textAlign: TextAlign.center,
        decoration: const InputDecoration(labelText: 'پاسخ شما')),
      const SizedBox(height: 12),
      Text(message, textAlign: TextAlign.center),
      ElevatedButton(onPressed: check, child: const Text('ثبت پاسخ')),
      TextButton(onPressed: next, child: const Text('رد کردن')),
    ]),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class QuizQuestion {
  final String question;
  final List<String> options;
  final int answer;
  final String category;

  const QuizQuestion(this.question, this.options, this.answer, this.category);
}

class QuestionBank {
  static final List<QuizQuestion> all = _build();

  static List<QuizQuestion> _build() {
    final q = <QuizQuestion>[
      const QuizQuestion('بزرگ‌ترین سیاره منظومه شمسی کدام است؟',
        ['زمین', 'مشتری', 'مریخ', 'زهره'], 1, 'نجوم'),
      const QuizQuestion('نماد شیمیایی اکسیژن چیست؟',
        ['O', 'Ox', 'C', 'H'], 0, 'علوم'),
      const QuizQuestion('پایتخت ژاپن کدام است؟',
        ['پکن', 'سئول', 'توکیو', 'بانکوک'], 2, 'جغرافیا'),
      const QuizQuestion('نویسنده شاهنامه کیست؟',
        ['حافظ', 'فردوسی', 'سعدی', 'مولوی'], 1, 'ادبیات'),
      const QuizQuestion('کدام سیاره به سیاره سرخ معروف است؟',
        ['مریخ', 'زحل', 'عطارد', 'نپتون'], 0, 'نجوم'),
      const QuizQuestion('آب در فشار معمولی در چند درجه می‌جوشد؟',
        ['۵۰', '۷۵', '۱۰۰', '۱۲۰'], 2, 'علوم'),
      const QuizQuestion('واحد اندازه‌گیری جریان الکتریکی چیست؟',
        ['ولت', 'آمپر', 'وات', 'اهم'], 1, 'فیزیک'),
      const QuizQuestion('کدام قاره بزرگ‌ترین است؟',
        ['آفریقا', 'اروپا', 'آسیا', 'استرالیا'], 2, 'جغرافیا'),
      const QuizQuestion('زبان رسمی برزیل چیست؟',
        ['اسپانیایی', 'پرتغالی', 'فرانسوی', 'انگلیسی'], 1, 'زبان'),
      const QuizQuestion('کدام اندام خون را پمپاژ می‌کند؟',
        ['ریه', 'کبد', 'قلب', 'کلیه'], 2, 'زیست'),
      const QuizQuestion('عدد پی تقریباً برابر است با؟',
        ['۲٫۱۴', '۳٫۱۴', '۴٫۱۳', '۱٫۳۴'], 1, 'ریاضی'),
      const QuizQuestion('نزدیک‌ترین ستاره به زمین چیست؟',
        ['شباهنگ', 'خورشید', 'قطبی', 'نسرواقع'], 1, 'نجوم'),
      const QuizQuestion('کدام فلز در دمای اتاق مایع است؟',
        ['آهن', 'مس', 'جیوه', 'طلا'], 2, 'علوم'),
      const QuizQuestion('سازنده نظریه نسبیت کیست؟',
        ['نیوتن', 'اینشتین', 'گالیله', 'ادیسون'], 1, 'دانش'),
      const QuizQuestion('کدام اقیانوس بزرگ‌تر است؟',
        ['اطلس', 'هند', 'آرام', 'منجمد شمالی'], 2, 'جغرافیا'),
      const QuizQuestion('کدام گاز برای تنفس انسان ضروری است؟',
        ['اکسیژن', 'هلیوم', 'نئون', 'هیدروژن'], 0, 'زیست'),
      const QuizQuestion('پایتخت ایتالیا کدام است؟',
        ['میلان', 'رم', 'ونیز', 'ناپل'], 1, 'جغرافیا'),
      const QuizQuestion('کدام سیاره حلقه‌های برجسته دارد؟',
        ['زحل', 'زمین', 'مریخ', 'عطارد'], 0, 'نجوم'),
      const QuizQuestion('واحد نیرو در SI چیست؟',
        ['ژول', 'نیوتن', 'وات', 'پاسکال'], 1, 'فیزیک'),
      const QuizQuestion('سراینده غزل «الا یا ایها الساقی» کیست؟',
        ['سعدی', 'حافظ', 'مولوی', 'فردوسی'], 1, 'ادبیات'),
      const QuizQuestion('کدام کشور به سرزمین آفتاب تابان مشهور است؟',
        ['چین', 'ژاپن', 'کره جنوبی', 'تایلند'], 1, 'جغرافیا'),
      const QuizQuestion('برای تهیه املت ساده، ماده اصلی در کنار تخم‌مرغ چیست؟',
        ['گوجه‌فرنگی', 'برنج', 'سیب‌زمینی', 'عدس'], 0, 'آشپزی'),
      const QuizQuestion('نخستین پایتخت هخامنشیان کدام شهر بود؟',
        ['پاسارگاد', 'شوش', 'همدان', 'بابل'], 0, 'تاریخ'),
      const QuizQuestion('در فوتبال، هر تیم در آغاز مسابقه چند بازیکن در زمین دارد؟',
        ['۹', '۱۰', '۱۱', '۱۲'], 2, 'ورزش'),
      const QuizQuestion('کدام فناوری برای ثبت زنجیره‌ای و توزیع‌شده داده‌ها شناخته می‌شود؟',
        ['بلوتوث', 'بلاک‌چین', 'GPS', 'NFC'], 1, 'فناوری'),
      const QuizQuestion('کدام ساز در خانواده سازهای زهی-آرشه‌ای قرار می‌گیرد؟',
        ['تار', 'کمانچه', 'نی', 'تنبک'], 1, 'موسیقی'),
      const QuizQuestion('در روان‌شناسی، یادگیری از راه مشاهده رفتار دیگران بیشتر با نام کدام نظریه‌پرداز پیوند دارد؟',
        ['آلبرت بندورا', 'ژان پیاژه', 'زیگموند فروید', 'ویلیام جیمز'], 0, 'روان‌شناسی'),
      const QuizQuestion('کدام ماده غذایی منبع اصلی نشاسته در برنج پخته است؟',
        ['پروتئین', 'کربوهیدرات', 'چربی', 'ویتامین C'], 1, 'آشپزی'),
      const QuizQuestion('جام جهانی فوتبال هر چند سال یک‌بار برگزار می‌شود؟',
        ['۲ سال', '۳ سال', '۴ سال', '۵ سال'], 2, 'ورزش'),
      const QuizQuestion('کدام دوره تاریخی پس از ساسانیان در ایران آغاز شد؟',
        ['صفویان', 'ورود اسلام و دوره اسلامی', 'قاجار', 'اشکانیان'], 1, 'تاریخ'),
      const QuizQuestion('کدام نویسنده اثر «بوف کور» را نوشته است؟',
        ['صادق هدایت', 'جلال آل‌احمد', 'بزرگ علوی', 'هوشنگ گلشیری'], 0, 'ادبیات'),
      const QuizQuestion('نویسنده رمان «کلیدر» کیست؟',
        ['محمود دولت‌آبادی', 'صادق چوبک', 'احمد محمود', 'جلال آل‌احمد'], 0, 'ادبیات'),
      const QuizQuestion('در آشپزی ایرانی، ماده اصلی کشک بادمجان چیست؟',
        ['بادمجان', 'لوبیا', 'کدو', 'اسفناج'], 0, 'آشپزی'),
      const QuizQuestion('زعفران بیشتر در کدام بخش غذا کاربرد دارد؟',
        ['رنگ و عطر', 'افزایش نمک', 'ترد کردن گوشت', 'جایگزینی روغن'], 0, 'آشپزی'),
      const QuizQuestion('انقلاب مشروطه ایران در زمان کدام سلسله رخ داد؟',
        ['صفویه', 'قاجار', 'پهلوی', 'افشاریه'], 1, 'تاریخ'),
      const QuizQuestion('تخت جمشید به فرمان کدام شاه هخامنشی آغاز شد؟',
        ['کوروش', 'داریوش یکم', 'خشایارشا', 'اردشیر سوم'], 1, 'تاریخ'),
      const QuizQuestion('مسابقه تنیس گرند اسلم ویمبلدون روی چه سطحی برگزار می‌شود؟',
        ['خاک رس', 'چمن', 'زمین سخت', 'سیمان'], 1, 'ورزش'),
      const QuizQuestion('در بسکتبال، هر پرتاب آزاد چند امتیاز دارد؟',
        ['۱', '۲', '۳', '۴'], 0, 'ورزش'),
      const QuizQuestion('واحد اصلی پردازش در رایانه معمولاً با چه مخففی شناخته می‌شود؟',
        ['CPU', 'RAM', 'USB', 'HTML'], 0, 'فناوری'),
      const QuizQuestion('کدام پروتکل برای انتقال امن صفحات وب به کار می‌رود؟',
        ['FTP', 'HTTP', 'HTTPS', 'SMTP'], 2, 'فناوری'),
      const QuizQuestion('ساز سه‌تار چند سیم اصلی دارد؟',
        ['سه', 'چهار', 'پنج', 'شش'], 1, 'موسیقی'),
      const QuizQuestion('کدام مفهوم در روان‌شناسی به توانایی درک احساسات دیگران اشاره دارد؟',
        ['همدلی', 'شرطی‌سازی', 'تعمیم', 'خاموشی'], 0, 'روان‌شناسی'),
      const QuizQuestion('نوروز در تقویم خورشیدی با کدام رویداد نجومی هم‌زمان است؟',
        ['انقلاب زمستانی', 'اعتدال بهاری', 'انقلاب تابستانی', 'اعتدال پاییزی'], 1, 'فرهنگ عمومی'),
      const QuizQuestion('کدام اثر تاریخی در اصفهان در میدان نقش جهان قرار دارد؟',
        ['مسجد شیخ لطف‌الله', 'ارگ بم', 'تخت جمشید', 'گنبد سلطانیه'], 0, 'فرهنگ عمومی'),
      const QuizQuestion('کدام ویتامین با نور خورشید در پوست ساخته می‌شود؟',
        ['A', 'B12', 'C', 'D'], 3, 'زیست'),
    ];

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
        q.add(_mathQuestion(a * divisor, divisor, '/', a, i));
        continue;
      }

      q.add(_mathQuestion(a, b, symbol, answer, i));
    }
    return q;
  }

  static QuizQuestion _mathQuestion(
      int a, int b, String op, int answer, int seed) {
    final choices = <int>{
      answer,
      answer + 2 + seed % 5,
      answer - 1 - seed % 4,
      answer + 7 + seed % 9,
    }.toList()..shuffle(Random(seed));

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
  final categories = const [
    'همه موضوعات', 'ادبیات', 'جغرافیا', 'آشپزی', 'تاریخ', 'ورزش',
    'علوم', 'نجوم', 'فناوری', 'روان‌شناسی', 'موسیقی', 'فرهنگ عمومی',
    'فیزیک', 'زیست', 'ریاضی', 'زبان', 'دانش', 'محاسبات ذهنی'
  ];
  String category = 'همه موضوعات';
  bool started = false;
  bool finished = false;
  int index = 0;
  int scoreOne = 0;
  int? selected;
  List<QuizQuestion> questions = [];

  void startMatch() {
    final filtered = QuestionBank.all.where((q) =>
      category == 'همه موضوعات' || q.category == category).toList();
    if (filtered.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('برای این موضوع هنوز پرسشی ثبت نشده است.')));
      return;
    }
    filtered.shuffle(random);
    setState(() {
      questions = filtered.take(10).toList();
      started = true;
      finished = false;
      index = 0;
      scoreOne = 0;
      selected = null;
    });
  }

  void answer(int choice) {
    if (selected != null || finished) return;
    setState(() {
      selected = choice;
      if (choice == questions[index].answer) {
        scoreOne += 10;
        GameScore.add(10);
      }
    });
  }

  void next() {
    if (index + 1 >= questions.length) {
      setState(() { finished = true; });
      return;
    }
    setState(() {
      index++;
      selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!started) {
      return ListView(children: [
        const PageTitle('دانستنی‌ها', 'موضوع را انتخاب کن و دانش خودت را به چالش بکش'),
        PremiumCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('انتخاب موضوع مسابقه',
              style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: categories.map((item) =>
              ChoiceChip(
                label: Text(item),
                selected: category == item,
                onSelected: (_) => setState(() => category = item),
                selectedColor: purple,
              )).toList()),
          ],
        )),
        PremiumCard(child: Column(children: [
          const Text('شیوه رقابت', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: startMatch,
            icon: const Icon(Icons.person),
            label: const Text('مسابقه انفرادی'),
          )),
          const SizedBox(height: 8),
          const Text('هر دور شامل ۱۰ پرسش تصادفی از موضوع انتخابی است؛ پاسخ درست ۱۰ امتیاز دارد.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6)),
        ])),
        PremiumCard(child: Text(
          'موضوعات قابل انتخاب: ادبیات، جغرافیا، آشپزی، تاریخ، ورزش، علوم، فناوری، روان‌شناسی، موسیقی و موضوعات عمومی و تخصصی دیگر.',
          style: const TextStyle(height: 1.8))),
      ]);
    }

    if (finished) {
      const winner = 'مسابقه به پایان رسید';
      return GamePage(
        title: 'پایان مسابقه',
        description: winner,
        child: Column(children: [
          PremiumCard(child: Column(children: [
            Text('امتیاز شما: $scoreOne'),
            const SizedBox(height: 8),
            Text(winner, style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
          ])),
          FilledButton(onPressed: () => setState(() {
            started = false; finished = false; selected = null;
          }), child: const Text('بازگشت به انتخاب موضوع')),
          OutlinedButton(onPressed: startMatch,
            child: const Text('مسابقه دوباره')),
        ]),
      );
    }

    final q = questions[index];
    return GamePage(
      title: 'مسابقه دانستنی‌ها',
      description: 'پرسش ${index + 1} از ${questions.length} | امتیاز: $scoreOne',
      child: Column(children: [
        PremiumCard(child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(children: [const Text('شما'), Text('$scoreOne', style: const TextStyle(color: gold, fontSize: 22))]),
          ],
        )),
        PremiumCard(child: Column(children: [
          Text(q.category, style: const TextStyle(color: gold)),
          const SizedBox(height: 12),
          Text(q.question, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ])),
        ...q.options.asMap().entries.map((e) {
          Color? color;
          if (selected != null && e.key == q.answer) color = Colors.green;
          if (selected == e.key && e.key != q.answer) color = Colors.red;
          return PremiumCard(
            onTap: () => answer(e.key),
            child: SizedBox(width: double.infinity,
              child: Text(e.value, textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, color: color))),
          );
        }),
        if (selected != null)
          FilledButton(onPressed: next,
            child: Text(index + 1 == questions.length ? 'مشاهده نتیجه' : 'پرسش بعدی')),
      ]),
    );
  }
}

class AdCenterPage extends StatefulWidget {
  const AdCenterPage({super.key});

  @override
  State<AdCenterPage> createState() => _AdCenterPageState();
}

class _AdCenterPageState extends State<AdCenterPage> {
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final imageController = TextEditingController();
  final contactController = TextEditingController();
  String selectedSlot = 'ساعات پرترافیک (۱۸ تا ۲۳)';
  int durationHours = 1;
  String selectedCategory = 'کسب‌وکار';
  List<Map<String, dynamic>> localAds = [];
  static const adCategories = ['کسب‌وکار', 'محصولات', 'خدمات', 'استخدام', 'رویدادها', 'آموزش'];
  static const slots = {
    'ساعات کم‌تقاضا (۲۳ تا ۸)': 0.7,
    'ساعات معمولی (۸ تا ۱۸)': 1.0,
    'ساعات پرترافیک (۱۸ تا ۲۳)': 1.5,
  };

  @override
  void initState() {
    super.initState();
    _loadLocalAds();
  }

  Future<void> _loadLocalAds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('gapino_local_ads');
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List && mounted) {
        setState(() => localAds = decoded.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList());
      }
    } catch (_) {
      await prefs.remove('gapino_local_ads');
    }
  }

  Future<void> _deleteLocalAd(int index) async {
    final nextAds = List<Map<String, dynamic>>.from(localAds)..removeAt(index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gapino_local_ads', jsonEncode(nextAds));
    if (mounted) setState(() => localAds = nextAds);
  }

  Future<void> _submitAd() async {
    if (titleController.text.trim().isEmpty || descriptionController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('عنوان و توضیحات آگهی را وارد کن.')));
      return;
    }
    final ad = <String, dynamic>{
      'title': titleController.text.trim(),
      'description': descriptionController.text.trim(),
      'image': imageController.text.trim(),
      'contact': contactController.text.trim(),
      'category': selectedCategory,
      'slot': selectedSlot,
      'hours': durationHours,
      'createdAt': DateTime.now().toIso8601String(),
    };
    final nextAds = [ad, ...localAds];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gapino_local_ads', jsonEncode(nextAds));
    if (!mounted) return;
    setState(() => localAds = nextAds);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('آگهی به‌صورت محلی روی همین دستگاه ذخیره شد؛ هنوز برای عموم منتشر نشده است.')));
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    imageController.dispose();
    contactController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final multiplier = slots[selectedSlot]!;
    return ListView(children: [
      const PageTitle('مرکز تبلیغات گپینو', 'یک فضای چندبخشی برای معرفی و دیده‌شدن'),
      PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('دسته‌بندی آگهی', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: adCategories.map((category) => ChoiceChip(
          label: Text(category), selected: selectedCategory == category,
          selectedColor: purple, onSelected: (_) => setState(() => selectedCategory = category),
        )).toList()),
        const SizedBox(height: 8),
        Text('در حال ثبت آگهی در بخش «$selectedCategory» هستید.', style: const TextStyle(color: Colors.white60, fontSize: 12)),
      ])),
      PremiumCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('نمونه آگهی تصویری', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 12),
          if (imageController.text.trim().startsWith('https://') || imageController.text.trim().startsWith('http://'))
            ClipRRect(borderRadius: BorderRadius.circular(14),
              child: Image.network(imageController.text.trim(), height: 170, width: double.infinity, fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox(height: 100, child: Center(child: Text('تصویر بارگذاری نشد'))))),
          if (imageController.text.trim().isEmpty)
            Container(height: 150, width: double.infinity,
              decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(14)),
              child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_photo_alternate_outlined, color: gold, size: 42),
                SizedBox(height: 8), Text('تصویر تبلیغاتی آگهی'),
              ])),
          const SizedBox(height: 12),
          TextField(controller: titleController, decoration: InputDecoration(labelText: 'عنوان $selectedCategory')),
          TextField(controller: descriptionController, maxLines: 3, decoration: const InputDecoration(labelText: 'توضیحات و مفاهیم آگهی')),
          TextField(controller: imageController, onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'نشانی تصویر آگهی (URL)')),
          TextField(controller: contactController, decoration: const InputDecoration(labelText: 'راه ارتباطی تبلیغ‌دهنده')),
        ],
      )),
      PremiumCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('زمان‌بندی و تعرفه', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: selectedSlot,
            decoration: const InputDecoration(labelText: 'بازه زمانی نمایش'),
            items: slots.keys.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
            onChanged: (v) => setState(() => selectedSlot = v ?? selectedSlot),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<int>(
            value: durationHours,
            decoration: const InputDecoration(labelText: 'مدت نمایش (ساعت)'),
            items: List.generate(24, (i) => i + 1).map((h) => DropdownMenuItem(value: h, child: Text('$h ساعت'))).toList(),
            onChanged: (v) => setState(() => durationHours = v ?? 1),
          ),
          const SizedBox(height: 10),
          Text('ضریب نمونه این بازه: ${multiplier.toStringAsFixed(1)} برابر تعرفه پایه در ساعت',
            style: const TextStyle(color: gold)),
          const Text('مبلغ نهایی پس از تعیین تعرفه پایه و ضرایب توسط مدیریت نمایش داده می‌شود.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6)),
          Text('مجموع ضریب برای $durationHours ساعت: ${(multiplier * durationHours).toStringAsFixed(1)}'),
        ],
      )),
      PremiumCard(child: Column(children: [
        const Text('ثبت درخواست تبلیغ', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('در نسخه نهایی، درخواست پس از بررسی مدیر و پرداخت هزینه منتشر می‌شود.'),
        const SizedBox(height: 12),
        SizedBox(width: double.infinity, child: FilledButton.icon(
          onPressed: _submitAd,
          icon: const Icon(Icons.send),
          label: const Text('بررسی پیش‌نمایش آگهی'),
        )),
      ])),
      if (localAds.isNotEmpty) PremiumCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('آگهی‌های ذخیره‌شده روی این دستگاه', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 8),
          ...localAds.asMap().entries.map((entry) {
            final ad = entry.value;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(12)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text((ad['title'] ?? '').toString(), style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
                    IconButton(tooltip: 'حذف آگهی محلی', onPressed: () => _deleteLocalAd(entry.key), icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
                  ]),
                  Text('${ad['category'] ?? ''} • ${ad['hours'] ?? 1} ساعت', style: const TextStyle(color: Colors.white60, fontSize: 11)),
                  const SizedBox(height: 5),
                  Text((ad['description'] ?? '').toString()),
                  if ((ad['contact'] ?? '').toString().isNotEmpty) Text('راه ارتباطی: ${ad['contact']}', style: const TextStyle(color: Colors.white60, fontSize: 12)),
                ]),
              ),
            );
          }),
          const Text('این فهرست فقط محلی است؛ انتشار عمومی، پرداخت و مدیریت آگهی به اتصال امن سرور و تأیید مدیر نیاز دارد.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.6)),
        ],
      )),
    ]);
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
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('پیام‌ها', 'گفت‌وگوی آزمایشی روی همین دستگاه'),
    Expanded(child: ListView(
      children: messages.map((m) => PremiumCard(child: Text(m))).toList(),
    )),
    Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(child: TextField(
          controller: controller,
          decoration: const InputDecoration(hintText: 'پیام خود را بنویسید'),
        )),
        IconButton(onPressed: send,
          icon: const Icon(Icons.send, color: gold)),
      ]),
    ),
  ]);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Widget _profileItem(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(children: [
      Icon(icon, color: gold, size: 21),
      const SizedBox(width: 12),
      Expanded(child: Text(text, style: const TextStyle(
        fontSize: 14, color: Colors.white, height: 1.6,
      ))),
    ]),
  );

  Widget _row(String title, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(title),
      Text(value, style: const TextStyle(color: gold)),
    ]),
  );

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('پروفایل کاربری', 'هویت شما در دنیای گپینو'),
    const SizedBox(height: 12),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: PremiumCard(
        child: Column(children: [
          const Text('سازنده گپینو', style: TextStyle(
            color: gold, fontSize: 18, fontWeight: FontWeight.bold,
          )),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxHeight: 420),
              color: bg,
              child: Image.asset(
                'assets/gapino_founder_full.jpg',
                width: double.infinity,
                fit: BoxFit.contain,
                alignment: Alignment.center,
                errorBuilder: (context, error, stackTrace) => const SizedBox(
                  height: 220,
                  child: Center(child: Icon(Icons.person, size: 72, color: gold)),
                ),
              ),
            ),
          ),
        ]),
      ),
    ),
    const SizedBox(height: 18),
    const Center(child: Text('Majid Naraghizadeh',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 23, color: gold,
        fontWeight: FontWeight.bold, fontStyle: FontStyle.italic))),
    const SizedBox(height: 6),
    const Center(child: Text('Founder & Creator of GAPINO',
      style: TextStyle(color: Colors.white70, letterSpacing: 1, fontSize: 12))),
    const SizedBox(height: 8),
    const Center(child: Text('PLAY • LEARN • GROW',
      style: TextStyle(color: gold, letterSpacing: 2, fontSize: 12))),
    PremiumCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Center(child: Text('معرفی سازنده',
          style: TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.bold))),
        const SizedBox(height: 12),
        _profileItem(Icons.psychology, 'پژوهشگر روانشناسی بالینی'),
        _profileItem(Icons.language, 'مدرس و دانشجوی زبان انگلیسی'),
        _profileItem(Icons.computer, 'علاقمند به حوزه فناوری و برنامه نویسی'),
        _profileItem(Icons.music_note, 'دارای چندین مدرک تخصصی در زمینه موسیقی'),
        _profileItem(Icons.brush, 'دارای چندین مدرک تخصصی در زمینه طراحی و خطاطی'),
        _profileItem(Icons.edit_note, 'شاعر و نویسنده'),
        _profileItem(Icons.lightbulb_outline, 'مبتکر و صاحب اندیشه'),
        _profileItem(Icons.code, 'طراح و برنامه نویس گپینو'),
      ],
    )),
    PremiumCard(child: Column(children: [
      const Text('دستاوردهای گپینو',
        style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _row('امتیاز کل', GameScore.total.toString()),
      _row('بهترین رکورد', GameScore.best.toString()),
      _row('تعداد بازی‌ها', GameScore.played.toString()),
    ])),
    PremiumCard(child: Column(children: [
      const Text('درباره گپینو',
        style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      const Text('گپینو؛ فضایی برای بازی، یادگیری و رشد ذهنی.',
        textAlign: TextAlign.center, style: TextStyle(height: 1.8)),
      const SizedBox(height: 12),
      const Text('PLAY • LEARN • GROW',
        style: TextStyle(letterSpacing: 2, color: gold, fontWeight: FontWeight.bold)),
    ])),
    const SizedBox(height: 20),
  ]);
}
