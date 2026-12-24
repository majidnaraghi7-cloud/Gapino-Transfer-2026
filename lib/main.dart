
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'board_games_hub.dart';
import 'presentation/gapino_hub.dart';
import 'revenue_hub.dart';
import 'chat_hub.dart';
import 'admin_center.dart';
import 'gold_hub.dart';
import 'api_service.dart';

void main() => runApp(const GapinoApp());

const gold = Color(0xFFFFD27A);
const purple = Color(0xFFE0444F);
const bg = Color(0xFF100D16);
const panel = Color(0xFF24171D);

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
          seedColor: const Color(0xFFE0444F),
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
          backgroundColor: Color(0xFF24171D),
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
          backgroundColor: const Color(0xFF2A1B21),
          selectedColor: const Color(0xFF713039),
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
            backgroundColor: const Color(0xFFE0444F),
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
  static bool persistenceFailed = false;
  static final ValueNotifier<int> coinBalance = ValueNotifier<int>(120);
  static final Set<String> unlockedStages = {'all|1'};
  static Future<void> _saveQueue = Future<void>.value();

  static Future<void> loadCoins() async {
    // Startup hydration shares the same queue as score and unlock writes.
    // This prevents a delayed preference read from overwriting newer values
    // already changed in memory by a gameplay action.
    final operation = _saveQueue.catchError((_) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      total = prefs.getInt('gapino_game_total') ?? 0;
      best = prefs.getInt('gapino_game_best') ?? 0;
      played = prefs.getInt('gapino_game_played') ?? 0;
      coins = prefs.getInt('gapino_coins') ?? 120;
      coinBalance.value = coins;
      unlockedStages
        ..clear()
        ..add('all|1')
        ..addAll(prefs.getStringList('gapino_unlocked_stages') ?? const []);
    });
    _saveQueue = operation.then<void>((_) {}).catchError((_) {
      persistenceFailed = true;
    });
    try {
      await operation;
    } catch (_) {
      // Startup should remain usable if local progress cannot be read.
      persistenceFailed = true;
    }
  }

  static Future<bool> unlockStage(String game, int stage, int amount) {
    final key = '$game|$stage';
    if (stage < 1 || amount < 0) return Future.value(false);
    final operation = _saveQueue.catchError((_) {}).then((_) async {
      if (unlockedStages.contains(key) || stage == 1) return true;
      if (coins < amount) return false;
      final nextCoins = coins - amount;
      final nextStages = {...unlockedStages, key};
      final prefs = await SharedPreferences.getInstance();
      final coinsSaved = await prefs.setInt('gapino_coins', nextCoins);
      if (!coinsSaved) {
        persistenceFailed = true;
        return false;
      }
      final stagesSaved = await prefs.setStringList(
        'gapino_unlocked_stages',
        nextStages.toList(),
      );
      if (!stagesSaved) {
        // Restore the previous balance if stage persistence failed. If the
        // rollback itself fails, retain a visible persistence warning.
        final rolledBack = await prefs.setInt('gapino_coins', coins);
        persistenceFailed = !rolledBack;
        return false;
      }
      coins = nextCoins;
      unlockedStages
        ..clear()
        ..addAll(nextStages);
      coinBalance.value = coins;
      persistenceFailed = false;
      return true;
    });
    _saveQueue = operation.then<void>((_) {}).catchError((_) {
      persistenceFailed = true;
    });
    return operation;
  }

  static void add(int points) {
    if (points <= 0) return;
    total += points;
    played++;
    if (total > best) best = total;
    coins += max(1, points ~/ 10);
    coinBalance.value = coins;
    // Read the latest in-memory values when this queued write executes. This
    // prevents an older score snapshot from overwriting a later wallet unlock.
    _saveQueue = _saveQueue.catchError((_) {}).then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final results = await Future.wait<bool>([
        prefs.setInt('gapino_game_total', total),
        prefs.setInt('gapino_game_best', best),
        prefs.setInt('gapino_game_played', played),
        prefs.setInt('gapino_coins', coins),
      ]);
      if (results.any((saved) => !saved)) {
        persistenceFailed = true;
        throw StateError('Game progress could not be persisted.');
      }
      persistenceFailed = false;
    }).catchError((_) {
      persistenceFailed = true;
    });
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  int discoverIndex = 0;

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
    ChatHubPage(),
    DiscoverHubPage(),
    RevenueHubPage(),
    ProfilePage(),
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
                      onOpenChat: () => setState(() => tab = 1),
                      onOpenGames: () => setState(() { tab = 2; discoverIndex = 1; }),
                      onOpenChallenge: () => setState(() { tab = 2; discoverIndex = 0; }),
                    )
                  : tab == 2 ? DiscoverHubPage(initialIndex: discoverIndex) : pages[tab],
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
    (Icons.forum_rounded, 'گفتگو'),
    (Icons.explore_rounded, 'کشف'),
    (Icons.campaign_rounded, 'آگهی‌ها'),
    (Icons.person_rounded, 'حساب من'),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 9),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xF50B0C0E),
        borderRadius: BorderRadius.circular(23),
        border: Border.all(color: Colors.white.withValues(alpha: .075)),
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
                  gradient: selected ? const LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [Color(0xFF7E293A), Color(0xFF351820)]) : null,
                  border: selected ? Border.all(color: const Color(0xFFFFD43B).withValues(alpha: .28)) : null,
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(item.$1, size: 20, semanticLabel: item.$2, color: selected ? const Color(0xFFFFD43B) : Colors.white54),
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
        colors: [Color(0xFF38232A), Color(0xFF1B1419)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: gold.withValues(alpha: 0.19)),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: .24), blurRadius: 21, offset: const Offset(0, 8)),
        BoxShadow(color: purple.withValues(alpha: 0.055), blurRadius: 18),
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
            builder: (_, value, __) => _stat('سکهٔ بازی محلی', value, Icons.monetization_on),
          ),
        ]),
      ])),
      const PageTitle('بازی‌های ویژه', 'چالش‌های متنوع برای ذهن شما'),
      PremiumCard(child: Row(children: [
        const Icon(Icons.sports_esports, color: gold, size: 30),
        const SizedBox(width: 12),
        const Expanded(child: Text('دو تجربه اصلی گپینو را در زبانه «بازی‌ها» امتحان کن: مسابقه سرعت و پرونده مرموز.')),
      ])),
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


class DiscoverHubPage extends StatelessWidget {
  const DiscoverHubPage({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    initialIndex: initialIndex,
    length: 3,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(17, 17, 17, 16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(23),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF39202A), Color(0xFF191417), Color(0xFF0B0C0E)],
              ),
              border: Border.all(color: gold.withValues(alpha: .22)),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 20, offset: const Offset(0, 8)),
              ],
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(Icons.explore_rounded, color: gold, size: 18),
                  SizedBox(width: 7),
                  Text('GAPINO DISCOVER', style: TextStyle(color: gold, fontSize: 9, letterSpacing: 1.8, fontWeight: FontWeight.w900)),
                ]),
                SizedBox(height: 9),
                Text('دنیای کشف گپینو', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
                SizedBox(height: 5),
                Text('چالش روزانه، بازی و دانستنی‌های منتخب؛ هر روز یک تجربه تازه.', style: TextStyle(color: Colors.white70, fontSize: 11, height: 1.7)),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: BoxDecoration(
              color: const Color(0xFF39202A),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: gold.withValues(alpha: .35)),
            ),
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w900),
            unselectedLabelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(text: 'چالش روزانه', icon: Icon(Icons.bolt_rounded)),
              Tab(text: 'بازی‌ها', icon: Icon(Icons.sports_esports_rounded)),
              Tab(text: 'دانستنی‌ها', icon: Icon(Icons.psychology_alt_rounded)),
            ],
            labelColor: gold,
            unselectedLabelColor: Colors.white54,
          ),
        ),
        const Expanded(
          child: TabBarView(
            children: [
              DailyChallengePage(),
              GamesPage(),
              KnowledgePage(),
            ],
          ),
        ),
      ],
    ),
  );
}

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});
  @override
  Widget build(BuildContext context) => BoardGamesHubPage(onScore: GameScore.add);
}

class DailyChallengePage extends StatefulWidget {
  const DailyChallengePage({super.key});

  @override
  State<DailyChallengePage> createState() => _DailyChallengePageState();
}

class _DailyChallengePageState extends State<DailyChallengePage> {
  late final String dayKey;
  late final List<QuizQuestion> questions;
  int index = 0;
  int score = 0;
  int? selected;
  bool completed = false;
  int streak = 0;
  int? savedScore;
  bool loadingProgress = true;
  bool savingResult = false;
  String? storageError;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    dayKey = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final seed = now.year * 10000 + now.month * 100 + now.day;
    final pool = List<QuizQuestion>.from(QuestionBank.all)
      ..shuffle(Random(seed));
    questions = pool.take(5).toList(growable: false);
    _restoreProgress();
  }

  Future<void> _restoreProgress() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        streak = (prefs.getInt('gapino_challenge_streak') ?? 0).clamp(0, 1000000).toInt();
        if (prefs.getString('gapino_challenge_day') == dayKey) {
          completed = true;
          savedScore = prefs.getInt('gapino_challenge_score') ?? 0;
        }
        loadingProgress = false;
        storageError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        loadingProgress = false;
        storageError = 'بازیابی سابقه چالش ممکن نشد؛ می‌توانی چالش را ادامه بدهی.';
      });
    }
  }

  void _answer(int choice) {
    if (selected != null || completed) return;
    setState(() {
      selected = choice;
      if (choice == questions[index].answer) score += 20;
    });
  }

  Future<void> _next() async {
    if (savingResult || selected == null || completed) return;
    if (index < questions.length - 1) {
      setState(() { index++; selected = null; });
      return;
    }
    setState(() { savingResult = true; storageError = null; });
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final yesterday = DateTime(now.year, now.month, now.day)
          .subtract(const Duration(days: 1));
      final yesterdayKey = '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      final lastDay = prefs.getString('gapino_challenge_day');
      final previousScore = prefs.getInt('gapino_challenge_score');
      final previousStreakValue = prefs.getInt('gapino_challenge_streak');
      final previousStreak = previousStreakValue ?? 0;
      final nextStreak = lastDay == yesterdayKey ? previousStreak + 1 : 1;
      final daySaved = await prefs.setString('gapino_challenge_day', dayKey);
      final scoreSaved = await prefs.setInt('gapino_challenge_score', score);
      final streakSaved = await prefs.setInt('gapino_challenge_streak', nextStreak);
      if (!daySaved || !scoreSaved || !streakSaved) {
        // Restore the complete previous snapshot: a partial write must not
        // combine today's marker with an old score or a new streak.
        if (lastDay == null) {
          await prefs.remove('gapino_challenge_day');
        } else {
          await prefs.setString('gapino_challenge_day', lastDay);
        }
        if (previousScore == null) {
          await prefs.remove('gapino_challenge_score');
        } else {
          await prefs.setInt('gapino_challenge_score', previousScore);
        }
        if (previousStreakValue == null) {
          await prefs.remove('gapino_challenge_streak');
        } else {
          await prefs.setInt('gapino_challenge_streak', previousStreakValue);
        }
        throw StateError('Daily challenge progress could not be persisted.');
      }
      // Award the result only after the daily completion record is durable.
      // The completed-day guard prevents awarding the same challenge twice.
      GameScore.add(score);
      if (!mounted) return;
      setState(() {
        completed = true;
        savedScore = score;
        streak = nextStreak;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        storageError = 'ثبت نتیجه انجام نشد؛ اتصال ذخیره‌سازی را بررسی و دوباره تلاش کن.';
      });
    } finally {
      if (mounted) setState(() => savingResult = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loadingProgress) {
      return const Center(child: CircularProgressIndicator(color: gold));
    }
    if (completed) {
      return ListView(children: [
        const PageTitle('چالش روزانه', 'پنج پرسش تازه؛ هر روز یک فرصت جدید'),
        PremiumCard(child: Column(children: [
          const Icon(Icons.emoji_events_rounded, color: gold, size: 48),
          const SizedBox(height: 10),
          const Text('چالش امروز کامل شد', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('${savedScore ?? score} از ۱۰۰ امتیاز', style: const TextStyle(color: gold, fontSize: 24, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('روزهای پیاپی شرکت: $streak', style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          const Text('فردا با پنج پرسش تازه برگرد.', style: TextStyle(color: Colors.white60)),
        ])),
        const PremiumCard(child: Text('رتبه‌بندی دوستان و جدول هفتگی پس از اتصال سرویس امن سمت سرور فعال می‌شود؛ امتیاز فعلی روی همین دستگاه ذخیره می‌شود.', style: TextStyle(height: 1.8))),
      ]);
    }
    final q = questions[index];
    return ListView(children: [
      const PageTitle('چالش روزانه', 'پنج پرسش کوتاه برای سنجش دانش و سرعت عمل'),
      PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('چالش امروز', style: TextStyle(color: gold, fontWeight: FontWeight.w900)),
          Text('پرسش ${index + 1} از ۵', style: const TextStyle(color: Colors.white60)),
        ]),
        const SizedBox(height: 10),
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (index + 1) / 5, minHeight: 8, backgroundColor: const Color(0xFF3A2630), color: const Color(0xFFFFD43B))),
        const SizedBox(height: 12),
        Text('امتیاز: $score از ۱۰۰', style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
      ])),
      PremiumCard(child: Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFF9B3047).withValues(alpha: .16),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF9B3047).withValues(alpha: .42)),
          ),
          child: Text(q.category, style: const TextStyle(color: Color(0xFFE9A4B0), fontSize: 11, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(height: 14),
        Text(q.question, textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900, height: 1.7)),
      ])),
      ...q.options.asMap().entries.map((entry) {
        final isCorrect = entry.key == q.answer;
        final isChosen = selected == entry.key;
        final color = selected == null ? null : isCorrect ? Colors.green : isChosen ? Colors.red : null;
        return PremiumCard(onTap: () => _answer(entry.key), child: Row(children: [
          Expanded(child: Text(entry.value, style: const TextStyle(fontWeight: FontWeight.w700))),
          if (color != null) Icon(isCorrect ? Icons.check_circle : Icons.cancel, color: color),
        ]));
      }),
      if (selected != null)
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: FilledButton(
          onPressed: savingResult ? null : _next,
          child: Text(savingResult
              ? 'در حال ثبت نتیجه...'
              : index == 4 ? 'ثبت نتیجه امروز' : 'پرسش بعدی'),
        )),
      if (storageError != null)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
          child: Text(storageError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
        ),
      const Padding(padding: EdgeInsets.symmetric(horizontal: 18, vertical: 8), child: Text('هر پاسخ درست ۲۰ امتیاز دارد. هر روز فقط یک بار می‌توانی نتیجه چالش روز را ثبت کنی.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11))),
    ]);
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


class _KnowledgeResultMetric extends StatelessWidget {
  const _KnowledgeResultMetric(this.value, this.label, this.icon);
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 7),
    decoration: BoxDecoration(
      color: const Color(0xFF171316),
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: gold.withValues(alpha: .18)),
    ),
    child: Column(children: [
      Icon(icon, color: gold, size: 18),
      const SizedBox(height: 7),
      Text(value, style: const TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
      const SizedBox(height: 3),
      Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white54, fontSize: 9)),
    ]),
  );
}

class _KnowledgeMetric extends StatelessWidget {
  const _KnowledgeMetric(this.icon, this.value, this.label);
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Row(children: [
      Icon(icon, color: gold.withValues(alpha: .9), size: 17),
      const SizedBox(width: 6),
      Flexible(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w900)),
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 9)),
      ])),
    ]),
  );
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
      final availableCount = QuestionBank.all.where((q) =>
        category == 'همه موضوعات' || q.category == category).length;
      return ListView(
        padding: const EdgeInsets.only(bottom: 22),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Container(
              padding: const EdgeInsets.all(19),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: const LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Color(0xFF49202D), Color(0xFF20151D), Color(0xFF0B0C0E)],
                ),
                border: Border.all(color: gold.withValues(alpha: .34)),
                boxShadow: [
                  BoxShadow(color: purple.withValues(alpha: .18), blurRadius: 24, offset: const Offset(0, 10)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: const [
                    Icon(Icons.auto_awesome_rounded, color: gold, size: 17),
                    SizedBox(width: 7),
                    Text('GAPINO KNOWLEDGE', style: TextStyle(color: gold, fontSize: 9, letterSpacing: 1.7, fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 12),
                  const Text('دانشت را به چالش بکش', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w900, color: Colors.white)),
                  const SizedBox(height: 6),
                  const Text('موضوع دلخواهت را انتخاب کن و در یک رقابت کوتاه، امتیاز جمع کن.', style: TextStyle(color: Colors.white70, height: 1.7, fontSize: 12)),
                  const SizedBox(height: 16),
                  Row(children: [
                    _knowledgeMetric(Icons.quiz_outlined, '${QuestionBank.all.length}', 'پرسش موجود'),
                    const SizedBox(width: 18),
                    _knowledgeMetric(Icons.category_outlined, '${categories.length - 1}', 'موضوع'),
                    const SizedBox(width: 18),
                    _knowledgeMetric(Icons.bolt_rounded, '۱۰', 'امتیاز پاسخ'),
                  ]),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 7),
            child: Row(children: [
              const Expanded(child: Text('انتخاب موضوع', style: TextStyle(color: gold, fontSize: 17, fontWeight: FontWeight.w900))),
              Text('${availableCount} پرسش', style: const TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 9,
              children: categories.map((item) {
                final selectedCategory = category == item;
                final count = item == 'همه موضوعات'
                    ? QuestionBank.all.length
                    : QuestionBank.all.where((q) => q.category == item).length;
                return ChoiceChip(
                  avatar: selectedCategory
                      ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                      : null,
                  label: Text('${item}  ·  ${count}'),
                  selected: selectedCategory,
                  onSelected: (_) => setState(() => category = item),
                  selectedColor: const Color(0xFF713044),
                  backgroundColor: const Color(0xFF171316),
                  side: BorderSide(color: selectedCategory ? gold.withValues(alpha: .55) : Colors.white.withValues(alpha: .09)),
                  labelStyle: TextStyle(color: selectedCategory ? Colors.white : Colors.white70, fontSize: 11, fontWeight: selectedCategory ? FontWeight.w900 : FontWeight.w600),
                  showCheckmark: false,
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: const EdgeInsets.all(17),
              decoration: BoxDecoration(
                color: const Color(0xFF151316),
                borderRadius: BorderRadius.circular(23),
                border: Border.all(color: gold.withValues(alpha: .20)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: const [
                    Icon(Icons.emoji_events_rounded, color: gold, size: 20),
                    SizedBox(width: 8),
                    Text('مسابقه انفرادی', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
                  ]),
                  const SizedBox(height: 7),
                  const Text('۱۰ پرسش تصادفی از موضوع انتخابی؛ هر پاسخ درست ۱۰ امتیاز.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.7)),
                  const SizedBox(height: 15),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: availableCount == 0 ? null : startMatch,
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: const Text('شروع مسابقه'),
                      style: FilledButton.styleFrom(
                        backgroundColor: gold,
                        foregroundColor: const Color(0xFF171014),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      );
    }

    if (finished) {
      final correctAnswers = scoreOne ~/ 10;
      final percent = questions.isEmpty ? 0 : (correctAnswers * 100 ~/ questions.length);
      final resultTitle = percent >= 80 ? 'درخشان بود!' : percent >= 50 ? 'خوب پیش رفتی!' : 'تمرین، مسیر پیشرفته!';
      return GamePage(
        title: 'نتیجه مسابقه',
        description: 'گزارش نهایی عملکرد تو',
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [Color(0xFF542333), Color(0xFF21151D), Color(0xFF0B0C0E)],
              ),
              border: Border.all(color: gold.withValues(alpha: .42)),
              boxShadow: [BoxShadow(color: purple.withValues(alpha: .2), blurRadius: 24, offset: const Offset(0, 10))],
            ),
            child: Column(children: [
              const Icon(Icons.workspace_premium_rounded, color: gold, size: 42),
              const SizedBox(height: 10),
              Text(resultTitle, style: const TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              Text('$percent٪ موفقیت', style: const TextStyle(color: gold, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 18),
              Text('$scoreOne', style: const TextStyle(color: Colors.white, fontSize: 42, fontWeight: FontWeight.w900)),
              const Text('امتیاز کسب‌شده', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(child: _knowledgeResultMetric('$correctAnswers', 'پاسخ درست', Icons.check_circle_outline_rounded)),
            const SizedBox(width: 10),
            Expanded(child: _knowledgeResultMetric('${questions.length - correctAnswers}', 'پاسخ نادرست', Icons.highlight_off_rounded)),
            const SizedBox(width: 10),
            Expanded(child: _knowledgeResultMetric('${questions.length}', 'کل پرسش‌ها', Icons.quiz_outlined)),
          ]),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: startMatch,
            icon: const Icon(Icons.replay_rounded),
            label: const Text('مسابقه دوباره'),
            style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF171014), padding: const EdgeInsets.symmetric(vertical: 14)),
          )),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () => setState(() {
              started = false;
              finished = false;
              selected = null;
            }),
            icon: const Icon(Icons.category_outlined),
            label: const Text('انتخاب موضوع دیگر'),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: gold.withValues(alpha: .45)), padding: const EdgeInsets.symmetric(vertical: 13)),
          )),
        ]),
      );
    }

    final q = questions[index];
    final isAnswered = selected != null;
    final isCorrect = isAnswered && selected == q.answer;
    return GamePage(
      title: 'مسابقه دانستنی‌ها',
      description: 'مرحله ${index + 1} از ${questions.length}',
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFF171316),
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: gold.withValues(alpha: .22)),
          ),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('پیشرفت مسابقه', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w800)),
              Text('${index + 1} / ${questions.length}', style: const TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.w900)),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: (index + 1) / questions.length,
                minHeight: 8,
                backgroundColor: const Color(0xFF3A2630),
                color: gold,
              ),
            ),
            const SizedBox(height: 13),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Row(children: const [Icon(Icons.stars_rounded, color: gold, size: 17), SizedBox(width: 6), Text('امتیاز تو', style: TextStyle(color: Colors.white60, fontSize: 11))]),
              Text('$scoreOne', style: const TextStyle(color: gold, fontSize: 19, fontWeight: FontWeight.w900)),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        PremiumCard(child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
            decoration: BoxDecoration(
              color: purple.withValues(alpha: .16),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: purple.withValues(alpha: .48)),
            ),
            child: Text(q.category, style: const TextStyle(color: Color(0xFFE9A4B0), fontSize: 11, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 15),
          Text(q.question, textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, height: 1.7, fontWeight: FontWeight.w900)),
          const SizedBox(height: 8),
          Text('یک گزینه را انتخاب کن', style: TextStyle(color: Colors.white.withValues(alpha: .48), fontSize: 11)),
        ])),
        ...q.options.asMap().entries.map((e) {
          final correctOption = e.key == q.answer;
          final chosenOption = selected == e.key;
          final optionColor = !isAnswered
              ? Colors.white.withValues(alpha: .10)
              : correctOption
                  ? const Color(0xFF2B8C68)
                  : chosenOption
                      ? const Color(0xFF9B3047)
                      : Colors.white.withValues(alpha: .07);
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: PremiumCard(
              onTap: isAnswered ? null : () => answer(e.key),
              child: Row(children: [
                Container(
                  width: 31,
                  height: 31,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: optionColor, borderRadius: BorderRadius.circular(10)),
                  child: Text(String.fromCharCode(65 + e.key), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(e.value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700))),
                if (isAnswered && correctOption) const Icon(Icons.check_circle_rounded, color: Color(0xFF63D6A4)),
                if (isAnswered && chosenOption && !correctOption) const Icon(Icons.cancel_rounded, color: Color(0xFFE58B9B)),
              ]),
            ),
          );
        }),
        if (isAnswered)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 10, bottom: 12),
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: (isCorrect ? const Color(0xFF2B8C68) : const Color(0xFF9B3047)).withValues(alpha: .16),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: (isCorrect ? const Color(0xFF63D6A4) : const Color(0xFFE58B9B)).withValues(alpha: .42)),
            ),
            child: Row(children: [
              Icon(isCorrect ? Icons.verified_rounded : Icons.info_outline_rounded, color: isCorrect ? const Color(0xFF63D6A4) : const Color(0xFFE58B9B), size: 22),
              const SizedBox(width: 10),
              Expanded(child: Text(
                isCorrect ? 'آفرین! پاسخ درست بود؛ ۱۰ امتیاز گرفتی.' : 'این بار درست نبود؛ گزینه صحیح با رنگ سبز مشخص شده است.',
                style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.6, fontWeight: FontWeight.w700),
              )),
            ]),
          ),
        if (isAnswered)
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: next,
            icon: Icon(index + 1 == questions.length ? Icons.emoji_events_rounded : Icons.arrow_forward_rounded),
            label: Text(index + 1 == questions.length ? 'مشاهده نتیجه نهایی' : 'پرسش بعدی'),
            style: FilledButton.styleFrom(backgroundColor: gold, foregroundColor: const Color(0xFF171014), padding: const EdgeInsets.symmetric(vertical: 14)),
          )),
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
  Future<void> _localAdsWriteQueue = Future<void>.value();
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
    if (index < 0 || index >= localAds.length) return;
    final target = localAds[index];
    final operation = _localAdsWriteQueue.catchError((_) {}).then((_) async {
      // Locate the original row again after queued inserts/deletes have run.
      final currentIndex = localAds.indexWhere((ad) => identical(ad, target));
      if (currentIndex < 0) return;
      final nextAds = List<Map<String, dynamic>>.from(localAds)
        ..removeAt(currentIndex);
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString('gapino_local_ads', jsonEncode(nextAds));
      if (!saved) throw StateError('ذخیره حذف آگهی انجام نشد.');
      if (mounted) setState(() => localAds = nextAds);
    });
    _localAdsWriteQueue = operation;
    try {
      await operation;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حذف آگهی ذخیره نشد؛ اطلاعات محلی حفظ شد.')),
        );
      }
    }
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
    final operation = _localAdsWriteQueue.catchError((_) {}).then((_) async {
      // Read the latest list after earlier writes have completed.
      final nextAds = [ad, ...localAds];
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString('gapino_local_ads', jsonEncode(nextAds));
      if (!saved) throw StateError('ذخیره آگهی محلی انجام نشد.');
      if (mounted) setState(() => localAds = nextAds);
    });
    _localAdsWriteQueue = operation;
    try {
      await operation;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آگهی به‌صورت محلی روی همین دستگاه ذخیره شد؛ هنوز برای عموم منتشر نشده است.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ذخیره آگهی انجام نشد؛ اطلاعات فرم را دوباره بررسی کن.')),
      );
    }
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

class _AccountIdentityCard extends StatefulWidget {
  const _AccountIdentityCard();

  @override
  State<_AccountIdentityCard> createState() => _AccountIdentityCardState();
}

class _AccountIdentityCardState extends State<_AccountIdentityCard> {
  Future<Map<String, dynamic>?>? _account;
  int _accountLoadVersion = 0;
  bool _loggingOut = false;

  @override
  void initState() {
    super.initState();
    _account = _loadAccount();
  }

  Future<Map<String, dynamic>?> _loadAccount() async {
    final api = ApiService.instance;
    final version = ++_accountLoadVersion;
    String? ownerId;
    try {
      await api.restore();
      if (!mounted || version != _accountLoadVersion || !api.isLoggedIn) {
        return null;
      }
      ownerId = api.currentUser?['id']?.toString();
      if (ownerId == null || ownerId.isEmpty) return null;
      final profile = await api.me();
      if (!mounted || version != _accountLoadVersion ||
          api.currentUser?['id']?.toString() != ownerId) {
        return null;
      }
      return profile;
    } catch (_) {
      // A cached identity is safe only while the same account still owns the
      // active session; never fall back to a newly switched account.
      if (!mounted || version != _accountLoadVersion ||
          !api.isLoggedIn || ownerId == null ||
          api.currentUser?['id']?.toString() != ownerId) return null;
      return api.currentUser;
    }
  }

  void _refreshAccount() {
    if (!mounted) return;
    setState(() => _account = _loadAccount());
  }

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await ApiService.instance.logout();
      if (!mounted) return;
      setState(() => _account = _loadAccount());
    } catch (error) {
      if (!mounted) return;
      // ApiService clears the in-memory session before reporting a local
      // credential-removal failure. Refresh the card so it cannot imply that
      // the user is still authenticated.
      setState(() => _account = _loadAccount());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'خروج از حساب انجام شد، اما پاک‌سازی اطلاعات ذخیره‌شده کامل نشد: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  void _openSignIn() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatHubPage()),
    ).then((_) {
      if (mounted) setState(() => _account = _loadAccount());
    });
  }

  Future<void> _editProfile(Map<String, dynamic> user) async {
    final ownerId = ApiService.instance.currentUser?['id']?.toString();
    if (ownerId == null || ownerId.isEmpty || !ApiService.instance.isLoggedIn) return;
    final nameController = TextEditingController(text: user['display_name']?.toString() ?? '');
    final bioController = TextEditingController(text: user['bio']?.toString() ?? '');
    final avatarController = TextEditingController(text: user['avatar_url']?.toString() ?? '');
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('ویرایش پروفایل'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: nameController,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'نام نمایشی'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: bioController,
                maxLength: 300,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(labelText: 'درباره من'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: avatarController,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'نشانی تصویر (HTTPS)'),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('ذخیره تغییرات'),
            ),
          ],
        ),
      );
      if (saved != true || !mounted) return;
      if (!ApiService.instance.isLoggedIn ||
          ownerId != ApiService.instance.currentUser?['id']?.toString()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('حساب کاربری تغییر کرده است؛ ویرایش پروفایل لغو شد.')),
        );
        return;
      }
      final displayName = nameController.text.trim();
      final bio = bioController.text.trim();
      final avatarUrl = avatarController.text.trim();
      final avatarUri = avatarUrl.isEmpty ? null : Uri.tryParse(avatarUrl);
      if (displayName.isEmpty || displayName.length > 80 || bio.length > 300 ||
          (avatarUrl.isNotEmpty &&
              (avatarUri == null || avatarUri.scheme != 'https' ||
               avatarUri.host.isEmpty || avatarUri.userInfo.isNotEmpty ||
               avatarUrl.length > 2048))) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('نام، توضیحات یا نشانی تصویر معتبر نیست.')),
        );
        return;
      }
      final updated = await ApiService.instance.updateMyProfile(
        displayName: displayName,
        bio: bio,
        avatarUrl: avatarUrl,
      );
      if (!mounted || ownerId != ApiService.instance.currentUser?['id']?.toString()) return;
      setState(() => _account = Future.value(updated));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پروفایل با موفقیت به‌روزرسانی شد.')),
      );
    } catch (error) {
      if (!mounted ||
          ownerId != ApiService.instance.currentUser?['id']?.toString()) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ذخیره پروفایل انجام نشد: $error')),
      );
    } finally {
      nameController.dispose();
      bioController.dispose();
      avatarController.dispose();
    }
  }

  @override
  void dispose() {
    // Invalidate any pending restore/profile request when this card leaves
    // the tree, so no later refresh can be treated as current.
    _accountLoadVersion++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _account,
    builder: (context, snapshot) {
      final user = snapshot.data;
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: PremiumCard(child: Row(children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: gold.withValues(alpha: .10),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: gold.withValues(alpha: .22)),
              ),
              alignment: Alignment.center,
              child: const SizedBox(
                width: 19,
                height: 19,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: gold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('در حال بررسی حساب کاربری...',
                    style: TextStyle(color: gold, fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                Text('لطفاً تا دریافت وضعیت همگام‌سازی صبر کنید.',
                    style: TextStyle(color: Colors.white60, fontSize: 11)),
              ],
            )),
          ])),
        );
      }
      if (user == null) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: PremiumCard(
            child: Row(children: [
              const Icon(Icons.person_outline_rounded, color: gold, size: 30),
              const SizedBox(width: 12),
              const Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('حساب کاربری گپینو', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
                  SizedBox(height: 4),
                  Text('برای همگام‌سازی گفتگوها و اطلاعات حساب وارد شو.', style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.6)),
                ],
              )),
              TextButton(onPressed: _openSignIn, child: const Text('ورود')),
            ]),
          ),
        );
      }
      final name = (user['display_name'] ?? 'کاربر گپینو').toString();
      final phone = (user['phone'] ?? '').toString();
      final bio = (user['bio'] ?? '').toString().trim();
      final avatarUrl = (user['avatar_url'] ?? '').toString().trim();
      final avatarUri = Uri.tryParse(avatarUrl);
      final hasSecureAvatar = avatarUri != null &&
          avatarUri.scheme == 'https' &&
          avatarUri.host.isNotEmpty &&
          avatarUri.userInfo.isEmpty &&
          avatarUrl.length <= 2048;
      final profileFields = [
        name.trim().isNotEmpty && name != 'کاربر گپینو',
        phone.trim().isNotEmpty,
        bio.isNotEmpty,
        hasSecureAvatar,
      ];
      final profileCompletion = profileFields.where((complete) => complete).length /
          profileFields.length;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: PremiumCard(
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [gold, gold.withValues(alpha: .22), const Color(0xFFE0444F)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: gold.withValues(alpha: .13), blurRadius: 16, spreadRadius: 1),
                ],
              ),
              child: CircleAvatar(
                radius: 27,
                backgroundColor: const Color(0xFF21171B),
                backgroundImage: hasSecureAvatar ? NetworkImage(avatarUrl) : null,
                onBackgroundImageError: hasSecureAvatar ? (_, __) {} : null,
                child: hasSecureAvatar
                    ? null
                    : const Icon(Icons.person_rounded, color: gold, size: 29),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
                if (phone.isNotEmpty) Text(phone, textDirection: TextDirection.ltr,
                    style: const TextStyle(color: Colors.white60, fontSize: 12)),
                if (bio.isNotEmpty) Text(bio, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 11, height: 1.4)),
                const SizedBox(height: 7),
                Row(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: profileCompletion,
                        minHeight: 6,
                        backgroundColor: Colors.white12,
                        valueColor: const AlwaysStoppedAnimation<Color>(gold),
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    '${(profileCompletion * 100).round()}٪ تکمیل',
                    style: TextStyle(color: gold.withValues(alpha: .9), fontSize: 10, fontWeight: FontWeight.w800),
                  ),
                ]),
                const SizedBox(height: 7),
                Row(children: [
                  Container(
                    width: 7, height: 7,
                    decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                  const Text('حساب متصل و همگام‌سازی‌شده', style: TextStyle(color: Colors.greenAccent, fontSize: 10, fontWeight: FontWeight.w700)),
                ]),
              ],
            )),
            IconButton(
              tooltip: 'به‌روزرسانی اطلاعات حساب',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: _refreshAccount,
              icon: const Icon(Icons.refresh_rounded, color: Colors.white70),
            ),
            IconButton(
              tooltip: 'ویرایش پروفایل',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: () => _editProfile(user),
              icon: const Icon(Icons.edit_rounded, color: gold),
            ),
            IconButton(
              tooltip: 'خروج از حساب',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              onPressed: _loggingOut ? null : _logout,
              icon: _loggingOut
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                    )
                  : const Icon(Icons.logout_rounded, color: Colors.white70),
            ),
          ]),
        ),
      );
    },
  );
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
    const _AccountIdentityCard(),
    if (ApiService.instance.currentUser?['is_admin'] == true ||
        ApiService.instance.currentUser?['is_admin'] == 1 ||
        ApiService.instance.currentUser?['is_admin']?.toString() == '1')
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: PremiumCard(
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminCenterPage())),
          child: const Row(children: [
            Icon(Icons.admin_panel_settings_rounded, color: gold, size: 30),
            SizedBox(width: 12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('مرکز مدیریت گپینو', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
              SizedBox(height: 4),
              Text('نظارت، گزارش‌ها، کاربران و سوابق مدیریتی', style: TextStyle(color: Colors.white60, fontSize: 11)),
            ])),
            Icon(Icons.arrow_forward_ios_rounded, color: gold, size: 16),
          ]),
        ),
      ),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: PremiumCard(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoldHubPage())),
        child: const Row(children: [
          Icon(Icons.workspace_premium_rounded, color: gold, size: 30),
          SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('گپینو گلد', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
            SizedBox(height: 4),
            Text('اشتراک، کیف پول، سکه‌ها و تاریخچه تراکنش‌ها', style: TextStyle(color: Colors.white60, fontSize: 11)),
          ])),
          Icon(Icons.arrow_forward_ios_rounded, color: gold, size: 16),
        ]),
      ),
    ),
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
        _profileItem(Icons.psychology, 'پژوهشگر روان‌شناسی بالینی و علوم اعصاب'),
        _profileItem(Icons.language, 'مدرس زبان انگلیسی'),
        _profileItem(Icons.computer, 'علاقه‌مند به فناوری و برنامه‌نویسی'),
        _profileItem(Icons.apps_rounded, 'سازنده گپینو و پروژه‌های بازی'),
        _profileItem(Icons.lightbulb_outline, 'مبتکر و صاحب اندیشه'),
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
