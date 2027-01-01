
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'games/mind_arena.dart';
import 'services/gapino_backend.dart';
import 'services/game_progress_service.dart';
import 'services/gold_service.dart';
import 'services/coin_wallet_service.dart';
import 'widgets/gapino_visual_background.dart';
import 'widgets/gapino_premium_icon.dart';
import 'widgets/online_account_page.dart';
import 'widgets/online_chat_page.dart';
import 'widgets/ad_center_page.dart';
import 'widgets/active_ad_feed.dart';
import 'widgets/admin_dashboard_page.dart';
import 'widgets/story_center_page.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GapinoBackend.initialize();
  runApp(const GapinoApp());
}

const gold = Color(0xFFD6AD55);
const purple = Color(0xFFC8102E);
const bg = Color(0xFF101012);
const panel = Color(0xFF1A1416);
const royalRed = Color(0xFF8B001B);
const charcoal = Color(0xFF111214);

/// Distinct visual identity for each primary Gapino destination.
class GapinoPagePalette {
  static const dashboard = Color(0xFFD6AD55); // signature champagne gold
  static const games = Color(0xFF63C7F2); // electric blue
  static const rewards = Color(0xFFE6B94F); // rich amber
  static const profile = Color(0xFF9DABFF); // royal periwinkle
  static const settings = Color(0xFF67CDB8); // calm jade
  static const themes = Color(0xFFE49ACB); // vivid orchid

  static const all = <Color>[
    dashboard, games, rewards, profile, settings, themes,
  ];

  static Color forTab(int index) => all[index.clamp(0, all.length - 1).toInt()];
}

Widget _gapinoBackdrop(Widget child) => GapinoVisualBackground(
  tint: GapinoTheme.accent.value,
  imageOpacity: 0.34,
  child: child,
);

class GapinoTheme {
  static final ValueNotifier<Color> accent = ValueNotifier<Color>(gold);
}

class GapinoApp extends StatelessWidget {
  const GapinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color>(
      valueListenable: GapinoTheme.accent,
      builder: (context, accent, _) => MaterialApp(
      title: 'GAPINO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        cardTheme: CardThemeData(
          color: panel,
          elevation: 7,
          shadowColor: accent.withValues(alpha: 0.18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: accent.withValues(alpha: 0.24), width: 0.8),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFF171719),
          contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent.withValues(alpha: 0.28)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent.withValues(alpha: 0.28)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent, width: 1.6),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: const Color(0xFF21171A),
          contentTextStyle: const TextStyle(color: Colors.white),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      home: const HomePage(),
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
  static String? _userId;
  static int _loadGeneration = 0;

  // Keep guest progress readable while isolating every signed-in account.
  static String _storageKey(String suffix, {String? userId}) =>
      userId == null ? 'gapino_$suffix' : 'gapino_user_${userId}_$suffix';

  static Future<void> loadCoins({String? userId}) async {
    final generation = ++_loadGeneration;
    final prefs = await SharedPreferences.getInstance();
    if (generation != _loadGeneration) return;
    _userId = userId;
    coins = prefs.getInt(_storageKey('coins', userId: userId)) ?? 120;
    total = prefs.getInt(_storageKey('game_total', userId: userId)) ?? 0;
    best = prefs.getInt(_storageKey('game_best', userId: userId)) ?? 0;
    played = prefs.getInt(_storageKey('game_played', userId: userId)) ?? 0;
    coinBalance.value = coins;
    unlockedStages
      ..clear()
      ..add('all|1')
      ..addAll(prefs.getStringList(
        _storageKey('unlocked_stages', userId: userId),
      ) ?? const []);
  }

  static Future<bool> unlockStage(String game, int stage, int amount) async {
    final key = '$game|$stage';
    if (unlockedStages.contains(key) || stage == 1) return true;
    if (coins < amount) return false;
    final userId = _userId;
    coins -= amount;
    unlockedStages.add(key);
    coinBalance.value = coins;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_storageKey('coins', userId: userId), coins);
    await prefs.setStringList(
      _storageKey('unlocked_stages', userId: userId),
      unlockedStages.toList(),
    );
    return true;
  }

  static void add(int points) {
    final userId = _userId;
    total += points;
    played++;
    if (total > best) best = total;
    coins += max(1, points ~/ 10);
    coinBalance.value = coins;
    final savedCoins = coins;
    final savedTotal = total;
    final savedBest = best;
    final savedPlayed = played;
    SharedPreferences.getInstance().then((prefs) async {
      await prefs.setInt(_storageKey('coins', userId: userId), savedCoins);
      await prefs.setInt(_storageKey('game_total', userId: userId), savedTotal);
      await prefs.setInt(_storageKey('game_best', userId: userId), savedBest);
      await prefs.setInt(_storageKey('game_played', userId: userId), savedPlayed);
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

  StreamSubscription<dynamic>? _authSubscription;

  @override
  void initState() {
    super.initState();
    GameScore.coinBalance.addListener(_coinsChanged);
    _loadGameDataForCurrentAccount();
    if (GapinoBackend.isInitialized) {
      _authSubscription = GapinoBackend.client.auth.onAuthStateChange.listen((_) {
        _loadGameDataForCurrentAccount();
      });
    }
  }

  Future<void> _loadGameDataForCurrentAccount() =>
      GameScore.loadCoins(userId: GapinoBackend.currentUser?.id);

  void _coinsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    GameScore.coinBalance.removeListener(_coinsChanged);
    super.dispose();
  }

  final pages = const [
    Dashboard(),
    GamesPage(),
    GoldRewardsPage(),
    ProfilePage(),
    SettingsPage(),
    ThemesPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: SafeArea(
          child: GapinoVisualBackground(
            tint: GapinoPagePalette.forTab(tab),
            imageOpacity: tab == 4 ? 0.20 : 0.34,
            child: Theme(
              data: Theme.of(context).copyWith(
                colorScheme: Theme.of(context).colorScheme.copyWith(
                  primary: GapinoPagePalette.forTab(tab),
                  secondary: GapinoTheme.accent.value,
                ),
              ),
              child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 360),
              reverseDuration: const Duration(milliseconds: 180),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.025, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey<int>(tab),
                child: pages[tab],
              ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: GapinoPagePalette.forTab(tab),
            ),
          ),
          child: NavigationBar(
          backgroundColor: panel,
          indicatorColor: GapinoPagePalette.forTab(tab).withValues(alpha: 0.24),
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(icon: const GapinoPremiumIcon(kind: 'home'), selectedIcon: const GapinoPremiumIcon(kind: 'home', selected: true), label: 'خانه'),
            NavigationDestination(icon: const GapinoPremiumIcon(kind: 'games'), selectedIcon: const GapinoPremiumIcon(kind: 'games', selected: true), label: 'بازی‌ها'),
            NavigationDestination(icon: const GapinoPremiumIcon(kind: 'gold'), selectedIcon: const GapinoPremiumIcon(kind: 'gold', selected: true), label: 'گلد و جوایز'),
            NavigationDestination(icon: const GapinoPremiumIcon(kind: 'profile'), selectedIcon: const GapinoPremiumIcon(kind: 'profile', selected: true), label: 'پروفایل'),
            NavigationDestination(icon: const GapinoPremiumIcon(kind: 'settings'), selectedIcon: const GapinoPremiumIcon(kind: 'settings', selected: true), label: 'تنظیمات'),
            NavigationDestination(icon: const GapinoPremiumIcon(kind: 'themes'), selectedIcon: const GapinoPremiumIcon(kind: 'themes', selected: true), label: 'تم‌ها'),
          ],
          ),
        ),
      ),
    );
  }
}

class _GapinoRouteBackground extends StatelessWidget {
  final Widget child;
  const _GapinoRouteBackground({required this.child});

  @override
  Widget build(BuildContext context) => _gapinoBackdrop(child);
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
        Text(title, style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w900,
          color: Theme.of(context).colorScheme.primary,
          shadows: [
            Shadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.45), offset: const Offset(0, 2), blurRadius: 8),
            const Shadow(color: Color(0x66000000), offset: Offset(0, 5), blurRadius: 8),
          ],
        )),
        const SizedBox(height: 5),
        Text(subtitle, style: TextStyle(
          color: Colors.white.withValues(alpha: 0.6),
        )),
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
      gradient: LinearGradient(
        colors: [
          Theme.of(context).colorScheme.primary.withValues(alpha: 0.19),
          const Color(0xFF171719),
          const Color(0xFF101012),
        ],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.38)),
      boxShadow: [
        BoxShadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.17), blurRadius: 22, spreadRadius: 1, offset: const Offset(0, 7)),
        BoxShadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.09), blurRadius: 14, spreadRadius: -2, offset: const Offset(0, -2)),
        const BoxShadow(color: Color(0x66000000), blurRadius: 14, offset: Offset(0, 9)),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        splashColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
        highlightColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return Theme.of(context).colorScheme.primary.withValues(alpha: 0.13);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return Theme.of(context).colorScheme.primary.withValues(alpha: 0.06);
          }
          return Colors.transparent;
        }),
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
  Widget build(BuildContext context) => Stack(
    children: [
      const Positioned.fill(child: SizedBox.shrink()),
      Positioned(
        top: -90, left: -70,
        child: Container(
          width: 260, height: 260,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Color(0x66C8102E), Colors.transparent]),
          ),
        ),
      ),
      Positioned(
        top: 180, right: -100,
        child: Container(
          width: 260, height: 260,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [Color(0x33D6AD55), Colors.transparent]),
          ),
        ),
      ),
      ListView(
        children: [
          const SizedBox(height: 22),
          Center(child: Column(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              decoration: BoxDecoration(
                color: const Color(0xCC160B0F),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: gold.withValues(alpha: 0.65), width: 1.4),
                boxShadow: [BoxShadow(color: purple.withValues(alpha: 0.22), blurRadius: 24)],
              ),
              child: Image.asset(
                'gapino_logo_official.jpg',
                width: 154,
                height: 154,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('♛  G  ♛', style: TextStyle(
                      fontSize: 43, height: 1.0, fontWeight: FontWeight.w900,
                      color: Color(0xFFC8102E),
                      shadows: [Shadow(color: Color(0xFFD6AD55), blurRadius: 12)],
                    )),
                    SizedBox(height: 5),
                    Text('GAPINO', style: TextStyle(
                      fontSize: 30, fontWeight: FontWeight.w900,
                      letterSpacing: 4, color: gold,
                    )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            const Text('Majid Naraghizadeh', style: TextStyle(
              color: gold, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600,
            )),
            const Text('Founder & Creator of GAPINO', style: TextStyle(
              color: Colors.white54, fontSize: 11,
            )),
            const SizedBox(height: 12),
            const GapinoBrandSlogan(),
          ])),
          const SizedBox(height: 22),
          PremiumCard(child: Column(children: [
            const Text('بازی کن، یاد بگیر، رشد کن',
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Colors.white)),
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
          PremiumCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => const Scaffold(
                body: SafeArea(child: DiscoveryPage()),
              ),
            )),
            child: Row(children: [
              const Icon(Icons.explore, color: gold, size: 32),
              const SizedBox(width: 12),
              const Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('کشف', style: TextStyle(
                    color: gold, fontSize: 19, fontWeight: FontWeight.w900,
                  )),
                  Text('چالش‌های روزانه، دانستنی‌ها و تجربه‌های تازه',
                    style: TextStyle(color: Colors.white70, height: 1.5)),
                ],
              )),
              const Icon(Icons.arrow_back_ios_new, color: gold, size: 17),
            ]),
          ),
          PremiumCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(title: const Text('گفت‌وگوی آنلاین')),
                body: const SafeArea(
                  child: _GapinoRouteBackground(child: OnlineChatPage()),
                ),
              ),
            )),
            child: const Row(children: [
              Icon(Icons.forum_rounded, color: gold, size: 32),
              SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('گفت‌وگوی آنلاین', style: TextStyle(
                    color: gold, fontSize: 19, fontWeight: FontWeight.w900,
                  )),
                  Text('ورود به گروه‌های عمومی و شروع گفت‌وگوی خصوصی با کاربران',
                    style: TextStyle(color: Colors.white70, height: 1.5)),
                ],
              )),
              Icon(Icons.arrow_back_ios_new, color: gold, size: 17),
            ]),
          ),
          PremiumCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(
              builder: (_) => Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(title: const Text('استوری‌های گپینو')),
                body: SafeArea(child: _gapinoBackdrop(const StoryCenterPage())),
              ),
            )),
            child: const Row(children: [
              Icon(Icons.auto_awesome, color: gold, size: 32),
              SizedBox(width: 12),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('استوری‌های گپینو', style: TextStyle(
                    color: gold, fontSize: 19, fontWeight: FontWeight.w900,
                  )),
                  Text('انتشار لحظه‌ها و دیدن استوری‌های تازه کاربران',
                    style: TextStyle(color: Colors.white70, height: 1.5)),
                ],
              )),
              Icon(Icons.arrow_back_ios_new, color: gold, size: 17),
            ]),
          ),
          const ActiveAdFeed(),
          const PageTitle('بازی‌های ویژه', 'چالش‌های متنوع برای ذهن شما'),
          PremiumCard(child: Row(children: [
            const Icon(Icons.sports_esports, color: gold, size: 30),
            const SizedBox(width: 12),
            const Expanded(child: Text('برای ورود به اتاق ذهن و نبرد نخبگان، زبانه «بازی‌ها» را انتخاب کن.')),
          ])),
          const SizedBox(height: 20),
        ],
      ),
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

class DiscoveryPage extends StatelessWidget {
  const DiscoveryPage({super.key});

  void _open(BuildContext context, Widget page) {
    Navigator.push(context, MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(child: _gapinoBackdrop(page)),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) => GapinoVisualBackground(
    tint: Theme.of(context).colorScheme.primary,
    imageOpacity: 0.34,
    child: ListView(
      children: [
        const SizedBox(height: 14),
        const PageTitle('کشف گپینو', 'در لحظه زندگی کن • Live in the Moment'),
        PremiumCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('پیشنهاد امروز', style: TextStyle(
              color: gold, fontWeight: FontWeight.w900, fontSize: 18,
            )),
            const SizedBox(height: 7),
            const Text('یک تجربه تازه انتخاب کن؛ بازی کن، یاد بگیر و امتیاز جمع کن.',
              style: TextStyle(height: 1.7)),
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: FilledButton.icon(
              onPressed: () => _open(context, const KnowledgePage()),
              icon: const Icon(Icons.play_arrow),
              label: const Text('شروع چالش دانستنی'),
            )),
          ],
        )),
        PremiumCard(
          onTap: () => _open(context, const KnowledgePage()),
          child: const Row(children: [
            Icon(Icons.psychology, color: gold, size: 30),
            SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('دانستنی‌ها', style: TextStyle(
                  color: gold, fontWeight: FontWeight.bold, fontSize: 17,
                )),
                Text('پرسش‌های موضوعی و مسابقه با هوش مصنوعی',
                  style: TextStyle(color: Colors.white70)),
              ],
            )),
            Icon(Icons.chevron_left, color: gold),
          ]),
        ),
        PremiumCard(
          onTap: () => _open(context, const GamesPage()),
          child: const Row(children: [
            Icon(Icons.sports_esports, color: gold, size: 30),
            SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('بازی‌های منتخب', style: TextStyle(
                  color: gold, fontWeight: FontWeight.bold, fontSize: 17,
                )),
                Text('ورود به مجموعه بازی‌های گپینو',
                  style: TextStyle(color: Colors.white70)),
              ],
            )),
            Icon(Icons.chevron_left, color: gold),
          ]),
        ),
        PremiumCard(
          onTap: () => _open(context, const GoldRewardsPage()),
          child: const Row(children: [
            Icon(Icons.workspace_premium, color: gold, size: 30),
            SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('گلد و جوایز', style: TextStyle(
                  color: gold, fontWeight: FontWeight.bold, fontSize: 17,
                )),
                Text('مشاهده موجودی و مسیرهای کسب امتیاز',
                  style: TextStyle(color: Colors.white70)),
              ],
            )),
            Icon(Icons.chevron_left, color: gold),
          ]),
        ),
        const SizedBox(height: 18),
      ],
    ),
  );
}

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});

  void _recordScore(String gameKey, int score) {
    final userId = GapinoBackend.currentUser?.id;
    GameScore.add(score);
    GameProgressService.instance.saveResult(gameKey, score, userId: userId);
  }
  void _open(BuildContext context, Widget page, String title) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(title), backgroundColor: panel),
      body: SafeArea(child: _gapinoBackdrop(page)),
    )));
  }
  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(children: [
    const PageTitle('استودیو بازی گپینو', 'دو تجربهٔ تازه برای تقویت ذهن و رقابت مهارتی'),
    PremiumCard(child: Row(children: [
      Icon(Icons.psychology_alt, color: accent, size: 30),
      const SizedBox(width: 12),
      const Expanded(child: Text('هر دو بازی برای تمرین رایگان‌اند. امتیازها فقط برای ثبت پیشرفت هستند و خرید سکه یا پرداخت ورودی برای رقابت لازم نیست.', style: TextStyle(height: 1.6))),
    ])),
    PremiumCard(onTap: () => _open(context, MindRoomPage(onScore: (score) => _recordScore('mind_room', score)), 'اتاق ذهن'),
      child: Row(children: [
        Icon(Icons.lightbulb_outline, color: accent, size: 36), SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اتاق ذهن | Mind Room', style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 18)),
          SizedBox(height: 5), Text('معماهای منطق، الگو، استدلال و توجه؛ با توضیح پاسخ‌ها.', style: TextStyle(color: Colors.white70, height: 1.5)),
          SizedBox(height: 5), Text('تک‌نفره • ۸ پرسش', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])), Icon(Icons.arrow_forward_ios, color: accent, size: 16),
      ])),
    PremiumCard(onTap: () => _open(context, BrainArenaPage(onScore: (score) => _recordScore('brain_arena', score)), 'نبرد نخبگان'),
      child: Row(children: [
        Icon(Icons.emoji_events_outlined, color: accent, size: 36), SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('نبرد نخبگان | Brain Arena', style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 18)),
          SizedBox(height: 5), Text('چالش امتیازی با حریف تمرینی رایانه‌ای؛ دقت مهم‌تر از سرعت است.', style: TextStyle(color: Colors.white70, height: 1.5)),
          SizedBox(height: 5), Text('تمرین رقابتی محلی • ۸ دور', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])), Icon(Icons.arrow_forward_ios, color: accent, size: 16),
      ])),
  ]);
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
    backgroundColor: Colors.transparent,
    appBar: AppBar(title: Text(title), backgroundColor: panel),
    body: SafeArea(child: _gapinoBackdrop(ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text(description, textAlign: TextAlign.center,
          style: const TextStyle(color: gold, fontSize: 17)),
        const SizedBox(height: 18),
        child,
      ],
    ))),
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
  bool duelMode = false;
  bool started = false;
  bool finished = false;
  int index = 0;
  int scoreOne = 0;
  int scoreTwo = 0;
  int? selected;
  List<QuizQuestion> questions = [];

  void startMatch({required bool duel}) {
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
      duelMode = duel;
      started = true;
      finished = false;
      index = 0;
      scoreOne = 0;
      scoreTwo = 0;
      selected = null;
    });
  }

  void answer(int choice) {
    if (selected != null || finished) return;
    setState(() {
      selected = choice;
      if (choice == questions[index].answer) {
        scoreOne += 10;
      }
      if (duelMode && random.nextInt(100) < min(90, 58 + index * 3)) {
        scoreTwo += 10;
      }
    });
  }

  void next() {
    if (index + 1 >= questions.length) {
      setState(() { finished = true; });
      GameScore.add(scoreOne);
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
            onPressed: () => startMatch(duel: false),
            icon: const Icon(Icons.person),
            label: const Text('مسابقه انفرادی'),
          )),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () => startMatch(duel: true),
            icon: const Icon(Icons.smart_toy),
            label: const Text('رقابت با هوش مصنوعی'),
          )),
          const SizedBox(height: 8),
          const Text('در حالت رقابت، شما پاسخ می‌دهید و حریف رایانه‌ای با سطح دشواری متغیر امتیاز می‌گیرد.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6)),
        ])),
        PremiumCard(child: Text(
          'موضوعات قابل انتخاب: ادبیات، جغرافیا، آشپزی، تاریخ، ورزش، علوم، فناوری، روان‌شناسی، موسیقی و موضوعات عمومی و تخصصی دیگر.',
          style: const TextStyle(height: 1.8))),
      ]);
    }

    if (finished) {
      final winner = scoreOne == scoreTwo ? 'مسابقه مساوی شد' :
        scoreOne > scoreTwo ? 'شما برنده شدید' : 'حریف رایانه‌ای برنده شد';
      return GamePage(
        title: 'پایان مسابقه',
        description: winner,
        child: Column(children: [
          PremiumCard(child: Column(children: [
            Text('امتیاز شما: $scoreOne'),
            if (duelMode) Text('حریف رایانه‌ای: $scoreTwo امتیاز'),
            const SizedBox(height: 8),
            Text(winner, style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
          ])),
          FilledButton(onPressed: () => setState(() {
            started = false; finished = false; selected = null;
          }), child: const Text('بازگشت به انتخاب موضوع')),
          OutlinedButton(onPressed: () => startMatch(duel: duelMode),
            child: const Text('مسابقه دوباره')),
        ]),
      );
    }

    final q = questions[index];
    return GamePage(
      title: duelMode ? 'دانستنی‌ها در برابر هوش مصنوعی' : 'مسابقه دانستنی‌ها',
      description: 'پرسش ${index + 1} از ${questions.length} | ${duelMode ? 'رقابت با حریف رایانه‌ای' : 'امتیاز: $scoreOne'}',
      child: Column(children: [
        PremiumCard(child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(children: [const Text('شما'), Text('$scoreOne', style: const TextStyle(color: gold, fontSize: 22))]),
            if (duelMode) Column(children: [const Text('حریف رایانه‌ای'), Text('$scoreTwo', style: const TextStyle(color: gold, fontSize: 22))]),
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

class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) => const OnlineChatPage();
}

class GoldRewardsPage extends StatefulWidget {
  const GoldRewardsPage({super.key});

  @override
  State<GoldRewardsPage> createState() => _GoldRewardsPageState();
}

class _GoldRewardsPageState extends State<GoldRewardsPage> {
  late Future<_GoldPageData> _data;
  bool _isBuying = false;

  Future<void> _buy(String planKey) async {
    if (GapinoBackend.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('برای خرید گپینو گلد ابتدا وارد حساب آنلاین شوید.')));
      return;
    }
    setState(() => _isBuying = true);
    try {
      final checkout = await GoldService.instance.createGoldCheckout(planKey);
      await _openZibalCheckout(checkout);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('شروع پرداخت ناموفق بود: $error')));
    } finally {
      if (mounted) setState(() => _isBuying = false);
    }
  }

  Future<void> _buyCoins(String packageId) async {
    if (GapinoBackend.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('برای خرید سکه ابتدا وارد حساب آنلاین شوید.')));
      return;
    }
    setState(() => _isBuying = true);
    try {
      final checkout = await CoinWalletService.instance.createCoinCheckout(packageId);
      await _openZibalCheckout(checkout);
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('شروع خرید سکه ناموفق بود: $error')));
    } finally {
      if (mounted) setState(() => _isBuying = false);
    }
  }

  Future<void> _openZibalCheckout(Map<String, dynamic> checkout) async {
    final uri = Uri.tryParse(checkout['redirect_url']?.toString() ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host != 'gateway.zibal.ir') {
      throw Exception('نشانی پرداخت زیبال معتبر نیست.');
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('باز کردن صفحه پرداخت ممکن نشد.');
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('پرداخت را در زیبال تکمیل کنید؛ پس از بازگشت، کیف پول را به‌روزرسانی کنید.'),
      ));
    }
  }

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  Future<_GoldPageData> _load() async {
    if (!GapinoBackend.isInitialized) {
      return _GoldPageData(error: GapinoBackend.initializationError ?? 'اتصال به سرور برقرار نیست.');
    }
    try {
      final plans = await GoldService.instance.plans();
      List<Map<String, dynamic>> coinPackages = [];
      String? coinPackagesError;
      try {
        coinPackages = await CoinWalletService.instance.packages();
      } catch (error) {
        coinPackagesError = error.toString();
      }
      Map<String, dynamic>? subscription;
      Map<String, dynamic>? wallet;
      String? subscriptionError;
      String? walletError;
      if (GapinoBackend.currentUser != null) {
        try {
          subscription = await GoldService.instance.mySubscription();
        } catch (error) {
          subscriptionError = error.toString();
        }
        try {
          wallet = await CoinWalletService.instance.myWallet();
        } catch (error) {
          walletError = error.toString();
        }
      }
      return _GoldPageData(
        plans: plans,
        subscription: subscription,
        subscriptionError: subscriptionError,
        coinPackages: coinPackages,
        coinPackagesError: coinPackagesError,
        wallet: wallet,
        walletError: walletError,
      );
    } catch (error) {
      return _GoldPageData(error: error.toString());
    }
  }

  String _money(dynamic raw, String? currency) {
    final value = raw is num ? raw : num.tryParse(raw?.toString() ?? '');
    if (value == null) return 'قیمت اعلام نشده';
    final amount = value.round().toString();
    final formatted = amount.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
    return '$formatted ${currency ?? ''}'.trim();
  }

  String _planName(String key) {
    switch (key) {
      case 'gold_monthly': return 'گلد ماهانه';
      case 'gold_yearly': return 'گلد سالانه';
      case 'gold_lifetime': return 'گلد مادام‌العمر';
      default: return key.replaceAll('_', ' ');
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(children: [
    const PageTitle('گپینو گلد', 'اشتراک ویژه و امکانات حرفه‌ای'),
    PremiumCard(child: ValueListenableBuilder<int>(
      valueListenable: GameScore.coinBalance,
      builder: (_, coins, __) => Row(children: [
        Icon(Icons.diamond, color: accent, size: 34),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('سکه‌های تمرینی', style: TextStyle(color: Colors.white70)),
          Text('$coins', style: TextStyle(color: accent, fontSize: 28, fontWeight: FontWeight.w900)),
          const Text('این سکه‌ها پول یا اعتبار اشتراک نیستند.', style: TextStyle(color: Colors.white54, fontSize: 11)),
        ])),
      ]),
    )),
    FutureBuilder<_GoldPageData>(
      future: _data,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const PremiumCard(child: Center(child: CircularProgressIndicator()));
        }
        final data = snapshot.data;
        if (data == null || data.error != null) {
          return PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('طرح‌های گلد', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Text(data?.error ?? 'دریافت اطلاعات ناموفق بود.'),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(
              onPressed: () => setState(() => _data = _load()),
              icon: const Icon(Icons.refresh), label: const Text('تلاش دوباره'),
            )),
          ]));
        }
        final signedIn = GapinoBackend.currentUser != null;
        final subscription = data.subscription;
        return Column(children: [
          PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('وضعیت اشتراک', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            Text(!signedIn ? 'برای مشاهده اشتراک فعال، ابتدا وارد حساب آنلاین شو.' :
              subscription == null ? 'در حال حاضر اشتراک فعالی در حساب شما ثبت نشده است.' :
              'آخرین وضعیت: ${subscription['status'] ?? 'نامشخص'}'),
            if (data.subscriptionError != null) ...[
              const SizedBox(height: 6),
              Text('جزئیات وضعیت اشتراک دریافت نشد: ${data.subscriptionError}', style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ])),
          PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('کیف پول سکه', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 18)),
            const SizedBox(height: 8),
            if (!signedIn)
              const Text('برای مشاهده موجودی واقعی کیف پول، ابتدا وارد حساب آنلاین شوید.')
            else if (data.walletError != null)
              Text('موجودی کیف پول دریافت نشد: ${data.walletError}')
            else ...[
              Text('موجودی کل: ${data.wallet?['balance'] ?? 0} سکه', style: TextStyle(color: accent, fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 5),
              Text('خریداری‌شده: ${data.wallet?['purchased_balance'] ?? 0}  •  هدیه‌ای: ${data.wallet?['bonus_balance'] ?? 0}', style: const TextStyle(color: Colors.white70)),
              const Text('موجودی این بخش از سرور خوانده می‌شود و با سکه‌های تمرینی بازی‌ها جداست.', style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ])),
          if (data.coinPackages.isEmpty)
            PremiumCard(child: Text(data.coinPackagesError == null
              ? 'در حال حاضر بسته فعالی برای فروش سکه ثبت نشده است.'
              : 'دریافت بسته‌های سکه ناموفق بود: ${data.coinPackagesError}'))
          else ...[
            PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('بسته‌های سکه', style: TextStyle(color: accent, fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 5),
              const Text('قیمت و تعداد سکه از فهرست فعال سرور دریافت می‌شود.', style: TextStyle(color: Colors.white60)),
            ])),
            ...data.coinPackages.map((coinPackage) {
              final id = coinPackage['id']?.toString() ?? '';
              final amount = coinPackage['coin_amount'] ?? 0;
              final rawIrr = coinPackage['price_irr'];
              final irr = rawIrr is num ? rawIrr.round() : int.tryParse(rawIrr?.toString() ?? '') ?? 0;
              final toman = (irr / 10).round();
              final formatted = toman.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
              return PremiumCard(child: Row(children: [
                Icon(Icons.monetization_on, color: accent, size: 30),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$amount سکه', style: TextStyle(color: accent, fontWeight: FontWeight.w900, fontSize: 18)),
                  Text('$formatted تومان', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ])),
                FilledButton(
                  onPressed: _isBuying || !signedIn || id.isEmpty ? null : () => _buyCoins(id),
                  child: Text(_isBuying ? '...' : 'خرید'),
                ),
              ]));
            }),
          ],
          if (data.plans.isEmpty)
            const PremiumCard(child: Text('در حال حاضر طرح فعالی برای فروش گلد ثبت نشده است.'))
          else
            ...data.plans.map((plan) {
              final key = plan['plan_key']?.toString() ?? '';
              final days = plan['duration_days'];
              final features = plan['features'];
              final featureText = features is List
                ? features.map((e) => e.toString()).join(' • ')
                : features is Map ? features.values.map((e) => e.toString()).join(' • ') : '';
              return PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_planName(key), style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 6),
                Text(_money(plan['price_minor_units'], plan['currency_code']), style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                if (days != null) Text('مدت: $days روز', style: const TextStyle(color: Colors.white70)),
                if (featureText.isNotEmpty) Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(featureText, style: const TextStyle(color: Colors.white70, height: 1.6)),
                ),
                const SizedBox(height: 10),
                SizedBox(width: double.infinity, child: FilledButton.icon(
                  onPressed: _isBuying || !signedIn ? null : () => _buy(key),
                  icon: _isBuying ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.payment),
                  label: Text(_isBuying ? 'در حال اتصال به زیبال...' : 'خرید امن با درگاه زیبال'),
                )),
              ]));
            }),
          PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('امنیت پرداخت', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            const Text('مبلغ از قیمت ثبت‌شده در سرور خوانده می‌شود. فعال‌سازی اشتراک فقط پس از تأیید تراکنش توسط زیبال و ثبت قطعی در سرور انجام می‌شود؛ بازگشت ساده از صفحه پرداخت به‌تنهایی به معنی پرداخت موفق نیست.', style: TextStyle(height: 1.6)),
            Align(alignment: Alignment.centerLeft, child: TextButton.icon(
              onPressed: () => setState(() => _data = _load()),
              icon: const Icon(Icons.refresh), label: const Text('به‌روزرسانی اطلاعات'),
            )),
          ])),
        ]);
      },
    ),
  ]);
  }
}

class _GoldPageData {
  final List<Map<String, dynamic>> plans;
  final List<Map<String, dynamic>> coinPackages;
  final String? coinPackagesError;
  final Map<String, dynamic>? subscription;
  final Map<String, dynamic>? wallet;
  final String? error;
  final String? subscriptionError;
  final String? walletError;
  const _GoldPageData({
    this.plans = const [],
    this.coinPackages = const [],
    this.coinPackagesError,
    this.subscription,
    this.wallet,
    this.error,
    this.subscriptionError,
    this.walletError,
  });
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool notifications = true;
  bool sound = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      notifications = prefs.getBool('gapino_notifications') ?? true;
      sound = prefs.getBool('gapino_sound') ?? true;
    });
  }

  Future<void> _save(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(children: [
    const PageTitle('تنظیمات', 'مدیریت ترجیحات برنامه'),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: notifications,
      activeThumbColor: accent,
      title: const Text('اعلان‌ها'),
      subtitle: const Text('تنظیم ترجیح دریافت اعلان‌ها'),
      onChanged: (v) { setState(() => notifications = v); _save('gapino_notifications', v); },
    )),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: sound,
      activeColor: accent,
      title: const Text('صداها'),
      subtitle: const Text('تنظیم ترجیح صداهای برنامه'),
      onChanged: (v) { setState(() => sound = v); _save('gapino_sound', v); },
    )),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('ابزارهای بیشتر', style: TextStyle(color: accent, fontWeight: FontWeight.bold)),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.campaign, color: accent),
        title: const Text('مرکز تبلیغات'),
        subtitle: const Text('مدیریت پیش‌نمایش و درخواست آگهی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdCenterPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.admin_panel_settings, color: accent),
        title: const Text('پنل مدیریت'),
        subtitle: const Text('بررسی آگهی‌ها و خلاصه فروشگاه'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdminDashboardPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.notifications_active_outlined, color: accent),
        title: const Text('صندوق اعلان‌ها'),
        subtitle: const Text('مشاهده و علامت‌گذاری اعلان‌های حساب'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('اعلان‌های گپینو')),
          body: const SafeArea(child: _GapinoRouteBackground(child: NotificationInboxPage())),
        ))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.forum, color: accent),
        title: const Text('پیام‌ها'),
        subtitle: const Text('گفت‌وگوی گروهی آنلاین'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: MessagesPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.verified_user, color: accent),
        title: const Text('حساب آنلاین و ورود با پیامک'),
        subtitle: const Text('ورود با شماره موبایل و مدیریت پروفایل'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(title: const Text('حساب آنلاین')),
          body: const SafeArea(child: _GapinoRouteBackground(child: OnlineAccountPage())),
        ))),
      ),
    ])),
  ]);
  }
}

class ThemesPage extends StatefulWidget {
  const ThemesPage({super.key});

  @override
  State<ThemesPage> createState() => _ThemesPageState();
}

class _ThemesPageState extends State<ThemesPage> {
  static const choices = <String, Color>{
    'طلایی': Color(0xFFD6AD55),
    'قرمز': Color(0xFFC8102E),
    'صورتی': Color(0xFFE7A0BC),
    'نارنجی': Color(0xFFE87924),
  };
  String selected = 'طلایی';

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('gapino_theme') ?? 'طلایی';
    if (!mounted) return;
    setState(() {
      selected = choices.containsKey(saved) ? saved : 'طلایی';
      GapinoTheme.accent.value = choices[selected]!;
    });
  }

  Future<void> _selectTheme(String name) async {
    setState(() => selected = name);
    GapinoTheme.accent.value = choices[name]!;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('gapino_theme', name);
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('تم‌ها', 'انتخاب خانواده رنگی گپینو'),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('تم فعال', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: choices.entries.map((entry) => ChoiceChip(
        label: Text(entry.key),
        selected: selected == entry.key,
        selectedColor: entry.value.withValues(alpha: 0.35),
        side: BorderSide(color: entry.value),
        avatar: CircleAvatar(backgroundColor: entry.value, radius: 8),
        onSelected: (_) => _selectTheme(entry.key),
      )).toList()),
      const SizedBox(height: 10),
      Text('انتخاب فعلی: $selected', style: const TextStyle(color: gold)),
      const Text('هماهنگ‌سازی کامل رنگ همه صفحات با تم انتخابی در مرحله بعدی اتصال سراسری تم انجام می‌شود.',
        style: TextStyle(color: Colors.white60, height: 1.6, fontSize: 12)),
    ])),
  ]);
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  Widget _profileItem(IconData icon, String text, Color accent) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(children: [
      Icon(icon, color: accent, size: 21),
      const SizedBox(width: 12),
      Expanded(child: Text(text, style: const TextStyle(
        fontSize: 14, color: Colors.white, height: 1.6,
      ))),
    ]),
  );

  Widget _row(String title, String value, Color accent) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(title),
      Text(value, style: TextStyle(color: accent)),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return ListView(children: [
    const PageTitle('پروفایل کاربری', 'هویت شما در دنیای گپینو'),
    PremiumCard(child: Column(children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.campaign, color: accent),
        title: const Text('مرکز تبلیغات'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdCenterPage()))))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.forum, color: accent),
        title: const Text('پیام‌ها'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: MessagesPage()))))),
      ),
    ])),
    const SizedBox(height: 12),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: PremiumCard(
        child: Column(children: [
          Text('سازنده گپینو', style: TextStyle(
            color: accent, fontSize: 18, fontWeight: FontWeight.bold,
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
                errorBuilder: (context, error, stackTrace) => SizedBox(
                  height: 220,
                  child: Center(child: Icon(Icons.person, size: 72, color: accent)),
                ),
              ),
            ),
          ),
        ]),
      ),
    ),
    const SizedBox(height: 18),
    Center(child: Text('Majid Naraghizadeh',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 23, color: accent,
        fontWeight: FontWeight.bold, fontStyle: FontStyle.italic))),
    const SizedBox(height: 6),
    const Center(child: Text('Founder & Creator of GAPINO',
      style: TextStyle(color: Colors.white70, letterSpacing: 1, fontSize: 12))),
    const SizedBox(height: 8),
    Center(child: Text('PLAY • LEARN • GROW',
      style: TextStyle(color: accent, letterSpacing: 2, fontSize: 12))),
    PremiumCard(child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Center(child: Text('معرفی سازنده',
          style: TextStyle(color: accent, fontSize: 19, fontWeight: FontWeight.bold))),
        const SizedBox(height: 12),
        _profileItem(Icons.psychology, 'پژوهشگر روانشناسی بالینی', accent),
        _profileItem(Icons.language, 'مدرس و دانشجوی زبان انگلیسی', accent),
        _profileItem(Icons.computer, 'علاقمند به حوزه فناوری و برنامه نویسی', accent),
        _profileItem(Icons.music_note, 'دارای چندین مدرک تخصصی در زمینه موسیقی', accent),
        _profileItem(Icons.brush, 'دارای چندین مدرک تخصصی در زمینه طراحی و خطاطی', accent),
        _profileItem(Icons.edit_note, 'شاعر و نویسنده', accent),
        _profileItem(Icons.lightbulb_outline, 'مبتکر و صاحب اندیشه', accent),
        _profileItem(Icons.code, 'طراح و برنامه نویس گپینو', accent),
      ],
    )),
    PremiumCard(child: Column(children: [
      Text('دستاوردهای گپینو',
        style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _row('امتیاز کل', GameScore.total.toString(), accent),
      _row('بهترین رکورد', GameScore.best.toString(), accent),
      _row('تعداد بازی‌ها', GameScore.played.toString(), accent),
    ])),
    PremiumCard(child: Column(children: [
      Text('درباره گپینو',
        style: TextStyle(color: accent, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      const Text('گپینو؛ فضایی برای بازی، یادگیری و رشد ذهنی.',
        textAlign: TextAlign.center, style: TextStyle(height: 1.8)),
      const SizedBox(height: 12),
      Text('PLAY • LEARN • GROW',
        style: TextStyle(letterSpacing: 2, color: accent, fontWeight: FontWeight.bold)),
    ])),
    const SizedBox(height: 20),
  ]);
  }
}


class NotificationInboxPage extends StatefulWidget {
  const NotificationInboxPage({super.key});

  @override
  State<NotificationInboxPage> createState() => _NotificationInboxPageState();
}

class _NotificationInboxPageState extends State<NotificationInboxPage> {
  late Future<List<Map<String, dynamic>>> _inbox;

  @override
  void initState() {
    super.initState();
    _inbox = _load();
  }

  Future<List<Map<String, dynamic>>> _load() async {
    return NotificationService.instance.inbox(limit: 75);
  }

  Future<void> _refresh() async {
    final next = _load();
    setState(() => _inbox = next);
    await next;
  }

  Future<void> _markRead(Map<String, dynamic> item) async {
    final id = item['id']?.toString();
    if (id == null || item['read_at'] != null) return;
    try {
      await NotificationService.instance.markRead(id);
      if (!mounted) return;
      setState(() {
        item['read_at'] = DateTime.now().toUtc().toIso8601String();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ثبت وضعیت اعلان انجام نشد: $error')),
      );
    }
  }

  String _date(dynamic value) {
    final parsed = DateTime.tryParse(value?.toString() ?? '');
    if (parsed == null) return 'زمان نامشخص';
    final local = parsed.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$y/$m/$d  $h:$minute';
  }

  @override
  Widget build(BuildContext context) {
    if (!GapinoBackend.isInitialized) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'اتصال آنلاین گپینو آماده نیست. اتصال اینترنت و تنظیمات سرویس را بررسی کن.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.7),
          ),
        ),
      );
    }
    if (GapinoBackend.currentUser == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, color: gold, size: 46),
            const SizedBox(height: 12),
            const Text(
              'برای مشاهده اعلان‌های شخصی، ابتدا وارد حساب آنلاین گپینو شو.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white70, height: 1.7),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
                  backgroundColor: Colors.transparent,
                  appBar: AppBar(title: const Text('حساب آنلاین')),
                  body: const SafeArea(
                    child: _GapinoRouteBackground(child: OnlineAccountPage()),
                  ),
                )));
                if (!mounted) return;
                setState(() => _inbox = _load());
              },
              icon: const Icon(Icons.login),
              label: const Text('ورود به حساب'),
            ),
          ]),
        ),
      );
    }
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _inbox,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: gold));
        }
        if (snapshot.hasError) {
          return Center(child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.cloud_off, color: gold, size: 42),
              const SizedBox(height: 12),
              const Text('دریافت اعلان‌ها ممکن نشد.', textAlign: TextAlign.center),
              const SizedBox(height: 8),
              Text(snapshot.error.toString(), textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white60, fontSize: 12)),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _refresh,
                icon: const Icon(Icons.refresh), label: const Text('تلاش دوباره')),
            ]),
          ));
        }
        final rows = snapshot.data ?? const <Map<String, dynamic>>[];
        final unread = rows.where((row) => row['read_at'] == null).length;
        if (rows.isEmpty) {
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(children: const [
              SizedBox(height: 110),
              Icon(Icons.notifications_none, size: 58, color: gold),
              SizedBox(height: 14),
              Center(child: Text('هنوز اعلانی برای حساب شما ثبت نشده است.',
                style: TextStyle(color: Colors.white70))),
              SizedBox(height: 8),
              Center(child: Text('برای به‌روزرسانی صفحه را پایین بکشید.',
                style: TextStyle(color: Colors.white38, fontSize: 12))),
            ]),
          );
        }
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
            child: Row(children: [
              const Icon(Icons.notifications_active, color: gold),
              const SizedBox(width: 8),
              Expanded(child: Text('${rows.length} اعلان  •  $unread خوانده‌نشده',
                style: const TextStyle(color: gold, fontWeight: FontWeight.bold))),
              IconButton(tooltip: 'به‌روزرسانی', onPressed: _refresh,
                icon: const Icon(Icons.refresh, color: gold)),
            ]),
          ),
          Expanded(child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 20),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final item = rows[index];
                final isUnread = item['read_at'] == null;
                final title = item['title']?.toString().trim();
                final body = item['body']?.toString().trim();
                return PremiumCard(
                  onTap: () => _markRead(item),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(isUnread ? Icons.mark_email_unread : Icons.drafts_outlined,
                      color: isUnread ? gold : Colors.white38, size: 25),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text((title?.isNotEmpty ?? false) ? title! : 'اعلان گپینو',
                        style: TextStyle(fontWeight: isUnread ? FontWeight.w900 : FontWeight.w600,
                          color: isUnread ? Colors.white : Colors.white70)),
                      if (body?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 5),
                        Text(body!, style: const TextStyle(color: Colors.white70, height: 1.6)),
                      ],
                      const SizedBox(height: 7),
                      Text(_date(item['created_at']),
                        style: const TextStyle(color: Colors.white38, fontSize: 11)),
                    ])),
                    if (isUnread)
                      const Padding(padding: EdgeInsets.only(top: 5),
                        child: Icon(Icons.circle, size: 8, color: gold)),
                  ]),
                );
              },
            ),
          )),
        ]);
      },
    );
  }
}
