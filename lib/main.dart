
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'services/supabase_bootstrap.dart';
import 'services/supabase_auth_service.dart';
import 'services/supabase_messaging_service.dart';
import 'services/supabase_wallet_service.dart';
import 'services/zarinpal_checkout_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/supabase_account_service.dart';
import 'services/supabase_presence_service.dart';
import 'services/supabase_media_service.dart';
import 'games/mind_arena.dart';
import 'widgets/social_channels_pages.dart';
import 'widgets/gapino_visual_background.dart';
import 'widgets/advertisement_management_page.dart';
import 'widgets/advertisement_moderation_page.dart';
import 'widgets/promoted_advertisements_section.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseBootstrap.initializeIfConfigured();
  runApp(const GapinoApp());
}

const gold = Color(0xFFD6AD55);
const purple = Color(0xFFC8102E);
const bg = Color(0xFF101012);
const panel = Color(0xFF1A1416);
const royalRed = Color(0xFF8B001B);
const charcoal = Color(0xFF111214);

Widget _gapinoBackdrop(Widget child) => GapinoVisualBackground(
  tint: const Color(0xFF8B001B),
  imageOpacity: 0.34,
  child: child,
);

class GapinoTheme {
  static final ValueNotifier<Color> accent = ValueNotifier<Color>(gold);
}

class _OutboxLifecycle extends StatefulWidget {
  const _OutboxLifecycle({required this.child});

  final Widget child;

  @override
  State<_OutboxLifecycle> createState() => _OutboxLifecycleState();
}

class _OutboxLifecycleState extends State<_OutboxLifecycle>
    with WidgetsBindingObserver {
  Timer? _retryTimer;
  StreamSubscription<AuthState>? _authSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _flushing = false;

  @override
  void initState() {
    super.initState();
    if (!SupabaseBootstrap.isInitialized) return;
    WidgetsBinding.instance.addObserver(this);
    final initialUserId = SupabaseAuthService.instance.currentUser?.id;
    if (initialUserId != null) {
      unawaited(SupabasePresenceService.instance.startForCurrentUser());
    }
    _authSubscription = SupabaseAuthService.instance.onAuthStateChange.listen((event) {
      if (event.session != null) {
        unawaited(SupabasePresenceService.instance.startForCurrentUser());
        unawaited(_flushQueues());
      } else {
        unawaited(SupabasePresenceService.instance.stop());
      }
    });
    // Reconnect promptly when Android reports network availability. Transport
    // errors remain authoritative because Wi-Fi does not guarantee Internet.
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((results) {
      if (results.any((result) => result != ConnectivityResult.none)) {
        unawaited(_flushQueues());
      }
    });
    _retryTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_flushQueues()),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_flushQueues());
    });
  }

  Future<void> _flushQueues() async {
    if (!SupabaseBootstrap.isInitialized || _flushing) return;
    final ownerId = SupabaseAuthService.instance.currentUser?.id;
    if (ownerId == null) return;
    _flushing = true;
    try {
      await Future.wait([
        SupabaseMessagingService.instance.flushPendingTextMessages(
          expectedOwnerId: ownerId,
        ),
        SupabaseMessagingService.instance.flushPendingMediaMessages(
          expectedOwnerId: ownerId,
        ),
      ]);
    } catch (_) {
      // The encrypted queues persist and will retry on the next resume/tick.
    } finally {
      _flushing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_flushQueues());
      unawaited(SupabasePresenceService.instance.startForCurrentUser());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _retryTimer?.cancel();
    _authSubscription?.cancel();
    _connectivitySubscription?.cancel();
    unawaited(SupabasePresenceService.instance.stop());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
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
      ),
      home: const _OutboxLifecycle(child: AuthGate()),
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

  // Local game progress is isolated by the authenticated Supabase user UUID.
  // Legacy installation-wide keys are intentionally left untouched and are
  // never assigned to whichever account happens to sign in first.
  static String? _accountId;
  static int _generation = 0;

  static String _coinsKey(String accountId) => 'gapino_coins_$accountId';
  static String _stagesKey(String accountId) => 'gapino_unlocked_stages_$accountId';
  static String _totalKey(String accountId) => 'gapino_game_total_$accountId';
  static String _bestKey(String accountId) => 'gapino_game_best_$accountId';
  static String _playedKey(String accountId) => 'gapino_games_played_$accountId';

  static bool _isCurrent(String accountId, int generation) =>
      _accountId == accountId && _generation == generation;

  static void _resetInMemory() {
    total = 0;
    best = 0;
    played = 0;
    coins = 120;
    coinBalance.value = 120;
    unlockedStages
      ..clear()
      ..add('all|1');
  }

  static void clearAccount() {
    if (_accountId == null) return;
    _accountId = null;
    _generation++;
    _resetInMemory();
  }

  static Future<void> bindAccount(String accountId) async {
    if (_accountId == accountId) return;

    _accountId = accountId;
    final generation = ++_generation;
    _resetInMemory();

    final prefs = await SharedPreferences.getInstance();
    if (!_isCurrent(accountId, generation)) return;

    coins = prefs.getInt(_coinsKey(accountId)) ?? 120;
    total = prefs.getInt(_totalKey(accountId)) ?? 0;
    best = prefs.getInt(_bestKey(accountId)) ?? 0;
    played = prefs.getInt(_playedKey(accountId)) ?? 0;
    unlockedStages.addAll(
      prefs.getStringList(_stagesKey(accountId)) ?? const [],
    );
    coinBalance.value = coins;
  }

  static Future<bool> unlockStage(String game, int stage, int amount) async {
    final accountId = _accountId;
    if (accountId == null) return false;

    final generation = _generation;
    final key = '$game|$stage';
    if (unlockedStages.contains(key) || stage == 1) return true;
    if (coins < amount) return false;

    coins -= amount;
    unlockedStages.add(key);
    coinBalance.value = coins;

    final savedCoins = coins;
    final savedStages = unlockedStages.toList();
    final prefs = await SharedPreferences.getInstance();
    if (!_isCurrent(accountId, generation)) return false;

    await prefs.setInt(_coinsKey(accountId), savedCoins);
    if (!_isCurrent(accountId, generation)) return false;
    await prefs.setStringList(_stagesKey(accountId), savedStages);
    return _isCurrent(accountId, generation);
  }

  static void add(int points) {
    final accountId = _accountId;
    if (accountId == null) return;

    final generation = _generation;
    total += points;
    played++;
    if (total > best) best = total;
    coins += max(1, points ~/ 10);
    coinBalance.value = coins;

    final savedCoins = coins;
    SharedPreferences.getInstance().then((prefs) async {
      if (!_isCurrent(accountId, generation)) return;
      await prefs.setInt(_coinsKey(accountId), savedCoins);
      if (!_isCurrent(accountId, generation)) return;
      await prefs.setInt(_totalKey(accountId), total);
      if (!_isCurrent(accountId, generation)) return;
      await prefs.setInt(_bestKey(accountId), best);
      if (!_isCurrent(accountId, generation)) return;
      await prefs.setInt(_playedKey(accountId), played);
    });
  }
}

class HomePage extends StatefulWidget {
  final String userId;

  const HomePage({super.key, required this.userId});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    GameScore.coinBalance.addListener(_coinsChanged);
    GameScore.bindAccount(widget.userId);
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
            tint: tab == 2
                ? const Color(0xFFD6AD55)
                : tab == 3
                    ? const Color(0xFF303744)
                    : tab == 4
                        ? const Color(0xFF25282D)
                        : tab == 5
                            ? Theme.of(context).colorScheme.primary
                            : const Color(0xFF8B001B),
            imageOpacity: tab == 4 ? 0.20 : 0.34,
            child: pages[tab],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          backgroundColor: panel,
          indicatorColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.25),
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home), label: 'خانه'),
            NavigationDestination(icon: Icon(Icons.sports_esports), label: 'بازی‌ها'),
            NavigationDestination(icon: Icon(Icons.workspace_premium), label: 'گلد و جوایز'),
            NavigationDestination(icon: Icon(Icons.person), label: 'پروفایل'),
            NavigationDestination(icon: Icon(Icons.settings), label: 'تنظیمات'),
            NavigationDestination(icon: Icon(Icons.palette), label: 'تم‌ها'),
          ],
        ),
      ),
    );
  }
}

class _GapinoRouteBackground extends StatelessWidget {
  final Widget child;
  const _GapinoRouteBackground({required this.child});

  @override
  Widget build(BuildContext context) =>
      _AccountSessionBoundary(child: _gapinoBackdrop(child));
}

/// Prevents a route opened by one account from remaining interactive after an
/// authentication transition. Server-side RLS remains the security boundary.
class _AccountSessionBoundary extends StatefulWidget {
  final Widget child;
  const _AccountSessionBoundary({required this.child});

  @override
  State<_AccountSessionBoundary> createState() =>
      _AccountSessionBoundaryState();
}

class _AccountSessionBoundaryState extends State<_AccountSessionBoundary> {
  late final String? _ownerId;
  StreamSubscription<dynamic>? _authSubscription;
  bool _invalidated = false;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseBootstrap.isConfigured
        ? SupabaseBootstrap.client.auth.currentUser?.id
        : null;
    if (_ownerId == null) {
      _invalidated = true;
      return;
    }
    _authSubscription =
        SupabaseBootstrap.client.auth.onAuthStateChange.listen((_) {
      final currentId = SupabaseBootstrap.client.auth.currentUser?.id;
      if (currentId != _ownerId && mounted && !_invalidated) {
        setState(() => _invalidated = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_invalidated) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'حساب کاربری تغییر کرده است. این صفحه را ببندید و دوباره وارد بخش موردنظر شوید.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70, height: 1.7),
          ),
        ),
      );
    }
    return widget.child;
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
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
        Text(title, style: const TextStyle(
          fontSize: 26, fontWeight: FontWeight.w900, color: gold,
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
      gradient: const LinearGradient(
        colors: [Color(0xFF321019), Color(0xFF171214)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: gold.withValues(alpha: 0.35)),
      boxShadow: [
        BoxShadow(color: purple.withValues(alpha: 0.18), blurRadius: 18, spreadRadius: 1),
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
          const PromotedAdvertisementsSection(),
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
    tint: const Color(0xFF8B001B),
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
          onTap: () => _open(context, const SocialChannelsPage()),
          child: const Row(children: [
            Icon(Icons.campaign_outlined, color: gold, size: 30),
            SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('کانال‌ها', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
                Text('ساخت کانال، عضویت و انتشار پیام برای اعضا', style: TextStyle(color: Colors.white70)),
              ],
            )),
            Icon(Icons.chevron_left, color: gold),
          ]),
        ),
        PremiumCard(
          onTap: () => _open(context, const StoriesPage()),
          child: const Row(children: [
            Icon(Icons.auto_awesome, color: gold, size: 30),
            SizedBox(width: 12),
            Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('استوری‌ها', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
                Text('انتشار استوری متنی با انقضای ۲۴ ساعته', style: TextStyle(color: Colors.white70)),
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
  void _open(BuildContext context, Widget page, String title) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(title), backgroundColor: panel),
      body: SafeArea(child: _gapinoBackdrop(page)),
    )));
  }
  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('استودیو بازی گپینو', 'دو تجربهٔ تازه برای تقویت ذهن و رقابت مهارتی'),
    PremiumCard(child: Row(children: [
      const Icon(Icons.psychology_alt, color: gold, size: 30),
      const SizedBox(width: 12),
      const Expanded(child: Text('هر دو بازی برای تمرین رایگان‌اند. امتیازها فقط برای ثبت پیشرفت هستند و خرید سکه یا پرداخت ورودی برای رقابت لازم نیست.', style: TextStyle(height: 1.6))),
    ])),
    PremiumCard(onTap: () => _open(context, MindRoomPage(onScore: GameScore.add), 'اتاق ذهن'),
      child: const Row(children: [
        Icon(Icons.lightbulb_outline, color: gold, size: 36), SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اتاق ذهن | Mind Room', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 18)),
          SizedBox(height: 5), Text('معماهای منطق، الگو، استدلال و توجه؛ با توضیح پاسخ‌ها.', style: TextStyle(color: Colors.white70, height: 1.5)),
          SizedBox(height: 5), Text('تک‌نفره • ۸ پرسش', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])), Icon(Icons.arrow_forward_ios, color: gold, size: 16),
      ])),
    PremiumCard(onTap: () => _open(context, BrainArenaPage(onScore: GameScore.add), 'نبرد نخبگان'),
      child: const Row(children: [
        Icon(Icons.emoji_events_outlined, color: gold, size: 36), SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('نبرد نخبگان | Brain Arena', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 18)),
          SizedBox(height: 5), Text('چالش امتیازی با حریف تمرینی رایانه‌ای؛ دقت مهم‌تر از سرعت است.', style: TextStyle(color: Colors.white70, height: 1.5)),
          SizedBox(height: 5), Text('تمرین رقابتی محلی • ۸ دور', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])), Icon(Icons.arrow_forward_ios, color: gold, size: 16),
      ])),
  ]);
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

    for (int i = 0; i < 455; i++) {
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
    assert(q.length == 500, 'QuestionBank must contain exactly 500 questions.');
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
        PremiumCard(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('بانک پرسش‌ها: ${QuestionBank.all.length} سؤال',
              style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              'موضوعات قابل انتخاب: ادبیات، جغرافیا، آشپزی، تاریخ، ورزش، علوم، فناوری، روان‌شناسی، موسیقی و محاسبات ذهنی.',
              style: TextStyle(height: 1.8),
            ),
          ],
        )),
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

class AdCenterPage extends StatelessWidget {
  const AdCenterPage({super.key});

  @override
  Widget build(BuildContext context) => const AdvertisementManagementPage();
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> with WidgetsBindingObserver {
  final controller = TextEditingController();
  late Future<List<Map<String, dynamic>>> conversationsFuture;
  late final String? _ownerId;
  StreamSubscription<dynamic>? _authSubscription;
  String? activeConversationId;
  bool sending = false;
  bool uploadingImage = false;
  bool _accountChanged = false;
  int _sessionGeneration = 0;
  // In-memory retry keys preserve the same message identity after an
  // ambiguous network failure while this page remains open.
  final Map<String, String> _pendingTextMessageIds = {};
  final List<Map<String, dynamic>> _pendingTextRows = <Map<String, dynamic>>[];

  bool _isCurrentAccount(int generation) =>
      mounted &&
      !_accountChanged &&
      generation == _sessionGeneration &&
      _ownerId != null &&
      SupabaseAuthService.instance.currentUser?.id == _ownerId;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    conversationsFuture =
        SupabaseMessagingService.instance.listMyConversations();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_restorePendingOutbox());
    _flushOutbox();
    _authSubscription =
        SupabaseAuthService.instance.onAuthStateChange.listen((event) {
      final nextId = event.session?.user.id;
      if (nextId == _ownerId || _accountChanged) return;
      _sessionGeneration++;
      if (mounted) {
        setState(() {
          _accountChanged = true;
          activeConversationId = null;
        });
      }
    });
  }

  Future<void> _restorePendingOutbox() async {
    final ownerId = _ownerId;
    final generation = _sessionGeneration;
    if (ownerId == null || !_isCurrentAccount(generation)) return;
    try {
      final rows = await SupabaseMessagingService.instance.queuedOutboxRows(
        expectedOwnerId: ownerId,
      );
      if (!mounted || !_isCurrentAccount(generation)) return;
      setState(() {
        final knownIds = _pendingTextRows
            .map((row) => row['client_message_id']?.toString())
            .whereType<String>()
            .toSet();
        for (final row in rows) {
          final id = row['client_message_id']?.toString();
          if (id != null && knownIds.add(id)) {
            _pendingTextRows.add(row);
          }
        }
      });
    } catch (_) {
      // Keep the durable queue untouched; a later resume/reconnect can recover it.
    }
  }

  void _flushOutbox() {
    final ownerId = _ownerId;
    if (ownerId == null || !_isCurrentAccount(_sessionGeneration)) return;
    Future.wait([
      SupabaseMessagingService.instance.flushPendingTextMessages(
        expectedOwnerId: ownerId,
      ),
      SupabaseMessagingService.instance.flushPendingMediaMessages(
        expectedOwnerId: ownerId,
      ),
    ]).then((_) {
      if (mounted && _isCurrentAccount(_sessionGeneration)) setState(() {});
    }).catchError((_) {
      // Encrypted queues remain durable; a later timer/resume retries.
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _flushOutbox();
  }

  void _refreshConversations() {
    if (_accountChanged || _ownerId == null ||
        SupabaseAuthService.instance.currentUser?.id != _ownerId) return;
    setState(() {
      conversationsFuture =
          SupabaseMessagingService.instance.listMyConversations();
    });
  }

  Future<void> _sendImage() async {
    final conversationId = activeConversationId;
    final generation = _sessionGeneration;
    final ownerId = _ownerId;
    if (conversationId == null || ownerId == null || sending || uploadingImage ||
        !_isCurrentAccount(generation)) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null || !_isCurrentAccount(generation)) return;
      final name = picked.name.toLowerCase();
      final mimeType = name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
              ? 'image/webp'
              : name.endsWith('.jpg') || name.endsWith('.jpeg')
                  ? 'image/jpeg'
                  : null;
      if (mimeType == null) {
        throw const FormatException('فقط تصاویر JPG، PNG و WebP پشتیبانی می‌شوند.');
      }
      final fileSize = await picked.length();
      if (!_isCurrentAccount(generation)) return;
      if (fileSize <= 0 || fileSize > 20 * 1024 * 1024) {
        throw const FormatException('حجم تصویر باید حداکثر ۲۰ مگابایت باشد.');
      }
      final imageBytes = await picked.readAsBytes();
      if (!_isCurrentAccount(generation)) return;
      if (imageBytes.isEmpty || imageBytes.length > 20 * 1024 * 1024) {
        throw const FormatException('حجم تصویر باید حداکثر ۲۰ مگابایت باشد.');
      }
      setState(() => uploadingImage = true);
      final result = await SupabaseMessagingService.instance.sendImageMessageQueued(
        conversationId: conversationId,
        bytes: imageBytes,
        mimeType: mimeType,
        expectedSenderId: ownerId,
      );
      if (result['delivery_state'] == 'queued' && _isCurrentAccount(generation)) {
        final operationId = result['client_message_id']?.toString() ?? '';
        if (operationId.isNotEmpty) {
          setState(() {
            if (!_pendingTextRows.any((row) => row['client_message_id'] == operationId)) {
              _pendingTextRows.add({
                'id': 'pending:$operationId',
                'conversation_id': conversationId,
                'sender_id': ownerId,
                'body': '',
                'media_path': null,
                'message_type': 'image',
                'client_message_id': operationId,
                'created_at': DateTime.now().toUtc().toIso8601String(),
                'delivery_state': 'queued',
              });
            }
          });
        }
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تصویر در صف امن ذخیره شد و پس از اتصال دوباره ارسال می‌شود.'),
          ),
        );
      }
    } catch (error) {
      if (_isCurrentAccount(generation)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ارسال تصویر ناموفق بود: ${error.toString().replaceFirst('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => uploadingImage = false);
    }
  }

  Future<void> _send() async {
    final body = controller.text.trim();
    final conversationId = activeConversationId;
    final generation = _sessionGeneration;
    final ownerId = _ownerId;
    if (body.isEmpty || conversationId == null || ownerId == null || sending ||
        !_isCurrentAccount(generation)) return;
    final pendingKey = '$conversationId\n$body';
    final messageId = _pendingTextMessageIds.putIfAbsent(
      pendingKey,
      SupabaseMessagingService.instance.createClientMessageId,
    );
    setState(() => sending = true);
    try {
      final result = await SupabaseMessagingService.instance.sendTextMessage(
        conversationId: conversationId,
        text: body,
        expectedSenderId: ownerId,
        clientMessageId: messageId,
      );
      if (result['delivery_state'] == 'queued' && _isCurrentAccount(generation)) {
        setState(() {
          if (!_pendingTextRows.any((row) => row['client_message_id'] == messageId)) {
            _pendingTextRows.add({
              'id': 'pending:$messageId',
              'conversation_id': conversationId,
              'sender_id': ownerId,
              'body': body,
              'message_type': 'text',
              'client_message_id': messageId,
              'created_at': DateTime.now().toUtc().toIso8601String(),
              'delivery_state': 'queued',
            });
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('پیام در صف امن قرار گرفت و پس از اتصال دوباره ارسال می‌شود.')),
        );
      }
      _pendingTextMessageIds.remove(pendingKey);
      // Do not erase a newer draft typed while this request was in flight.
      if (_isCurrentAccount(generation) && controller.text.trim() == body) {
        controller.clear();
      }
    } catch (_) {
      if (_isCurrentAccount(generation)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ارسال پیام انجام نشد؛ اتصال و عضویت گفتگو را بررسی کنید.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _inviteGroupMember(
    String groupId,
    String ownerId,
    int generation,
  ) async {
    final username = TextEditingController();
    try {
      final value = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF182235),
          title: const Text('دعوت عضو به گروه'),
          content: TextField(
            controller: username,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(labelText: 'نام کاربری عمومی'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, username.text),
              child: const Text('ارسال دعوت'),
            ),
          ],
        ),
      );
      if (value == null || !_isCurrentAccount(generation)) return;
      await SupabaseMessagingService.instance.inviteGroupMemberByUsername(
        groupId, value, expectedOwnerId: ownerId,
      );
      if (mounted && _isCurrentAccount(generation)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('دعوت گروه ارسال شد.')),
        );
      }
    } catch (error) {
      if (mounted && _isCurrentAccount(generation)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      username.dispose();
    }
  }

  Future<void> _openGroups() async {
    final generation = _sessionGeneration;
    final ownerId = _ownerId;
    if (ownerId == null || !_isCurrentAccount(generation)) return;
    try {
      final groups = await SupabaseMessagingService.instance.listVisibleGroups(
        expectedUserId: ownerId,
      );
      if (!_isCurrentAccount(generation)) return;
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF182235),
          title: const Text('گروه‌های گپینو'),
          content: SizedBox(
            width: double.maxFinite,
            height: 360,
            child: groups.isEmpty
                ? const Center(child: Text('هنوز گروه قابل‌نمایشی وجود ندارد.'))
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: groups.length,
                    itemBuilder: (context, index) {
                      final group = groups[index];
                      final groupId = group['id']?.toString() ?? '';
                      final groupName = group['name']?.toString() ?? 'گروه';
                      final visibility =
                          group['visibility']?.toString() ?? 'private';
                      return ListTile(
                        leading: const CircleAvatar(
                          backgroundColor: Color(0x33D4AF37),
                          child: Icon(Icons.groups, color: gold),
                        ),
                        title: Text(groupName),
                        subtitle: Text(
                          visibility == 'public' ? 'عمومی' : 'خصوصی',
                        ),
                        trailing: FutureBuilder<Map<String, dynamic>?>(
                          future: SupabaseMessagingService.instance.myGroupMembership(
                            groupId, expectedUserId: ownerId,
                          ),
                          builder: (context, memberSnapshot) {
                            final role = memberSnapshot.data?['role']?.toString();
                            if (['owner', 'admin', 'moderator'].contains(role)) {
                              return IconButton(
                                tooltip: 'دعوت عضو',
                                onPressed: () => _inviteGroupMember(
                                  groupId, ownerId, generation,
                                ),
                                icon: const Icon(Icons.person_add_alt, color: gold),
                              );
                            }
                            return const Icon(Icons.chevron_left, color: gold);
                          },
                        ),
                        onTap: () async {
                          try {
                            final membership = await SupabaseMessagingService.instance
                                .myGroupMembership(groupId, expectedUserId: ownerId);
                            if (!_isCurrentAccount(generation)) return;
                            if (membership?['status'] == 'invited') {
                              await SupabaseMessagingService.instance.acceptGroupInvitation(
                                groupId, expectedUserId: ownerId,
                              );
                            } else if (membership == null && visibility == 'public') {
                              await SupabaseMessagingService.instance.joinPublicGroup(
                                groupId, expectedUserId: ownerId,
                              );
                            }
                            final conversationId =
                                await SupabaseMessagingService.instance
                                    .createOrGetGroupConversation(
                              groupId,
                              expectedCreatorId: ownerId,
                            );
                            if (!_isCurrentAccount(generation)) return;
                            if (!mounted) return;
                            Navigator.pop(dialogContext);
                            setState(() {
                              activeConversationId = conversationId;
                              conversationsFuture = SupabaseMessagingService
                                  .instance.listMyConversations();
                            });
                          } catch (error) {
                            if (!mounted || !_isCurrentAccount(generation)) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(error.toString().replaceFirst(
                                  'Exception: ',
                                  '',
                                )),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('بستن'),
            ),
            FilledButton.icon(
              onPressed: () async {
                final nameController = TextEditingController();
                final descriptionController = TextEditingController();
                try {
                  final details = await showDialog<Map<String, String>>(
                    context: dialogContext,
                    builder: (formContext) => AlertDialog(
                      backgroundColor: const Color(0xFF182235),
                      title: const Text('ایجاد گروه'),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TextField(
                            controller: nameController,
                            maxLength: 80,
                            decoration: const InputDecoration(
                              labelText: 'نام گروه',
                            ),
                          ),
                          TextField(
                            controller: descriptionController,
                            maxLength: 1000,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'توضیحات (اختیاری)',
                            ),
                          ),
                        ],
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(formContext),
                          child: const Text('انصراف'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(
                            formContext,
                            {
                              'name': nameController.text,
                              'description': descriptionController.text,
                            },
                          ),
                          child: const Text('ایجاد گروه خصوصی'),
                        ),
                      ],
                    ),
                  );
                  if (details == null || !_isCurrentAccount(generation)) return;
                  final group = await SupabaseMessagingService.instance.createGroup(
                    name: details['name'] ?? '',
                    description: details['description'],
                    visibility: 'private',
                    expectedOwnerId: ownerId,
                  );
                  final conversationId =
                      await SupabaseMessagingService.instance
                          .createOrGetGroupConversation(
                    group['id'].toString(),
                    expectedCreatorId: ownerId,
                  );
                  if (!_isCurrentAccount(generation) || !mounted) return;
                  Navigator.pop(dialogContext);
                  setState(() {
                    activeConversationId = conversationId;
                    conversationsFuture = SupabaseMessagingService.instance
                        .listMyConversations();
                  });
                } catch (error) {
                  if (mounted && _isCurrentAccount(generation)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(error.toString().replaceFirst(
                          'Exception: ',
                          '',
                        )),
                      ),
                    );
                  }
                } finally {
                  nameController.dispose();
                  descriptionController.dispose();
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('گروه جدید'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (_isCurrentAccount(generation) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    }
  }

  Future<void> _startConversation() async {
    final usernameController = TextEditingController();
    try {
      final username = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: const Color(0xFF182235),
          title: const Text('گفتگوی جدید'),
          content: TextField(
            controller: usernameController,
            autofocus: true,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'نام کاربری عمومی مخاطب',
              prefixText: '@',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                usernameController.text.trim(),
              ),
              child: const Text('ادامه'),
            ),
          ],
        ),
      );
      final generation = _sessionGeneration;
      final ownerId = _ownerId;
      if (username == null || username.trim().isEmpty || ownerId == null ||
          !_isCurrentAccount(generation)) return;
      final profile = await SupabaseMessagingService.instance
          .findPublicProfileByUsername(
            username,
            expectedUserId: ownerId,
          );
      if (!_isCurrentAccount(generation)) return;
      final conversationId = await SupabaseMessagingService.instance
          .createDirectConversation(
            profile['id'].toString(),
            expectedCreatorId: ownerId,
          );
      if (!_isCurrentAccount(generation)) return;
      setState(() {
        activeConversationId = conversationId;
        conversationsFuture =
            SupabaseMessagingService.instance.listMyConversations();
      });
    } catch (error) {
      if (_isCurrentAccount(_sessionGeneration)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      usernameController.dispose();
    }
  }

  Widget _conversationList() => FutureBuilder<List<Map<String, dynamic>>>(
    future: conversationsFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('برای مشاهده پیام‌ها وارد حساب شوید یا اتصال را بررسی کنید.'),
            TextButton(onPressed: _refreshConversations,
              child: const Text('تلاش دوباره')),
          ]),
        );
      }
      final items = snapshot.data ?? [];
      if (items.isEmpty) {
        return const Center(
          child: Text(
            'هنوز گفتگوی فعالی ندارید. پس از ایجاد گفتگوی خصوصی، آن را اینجا خواهید دید.',
            textAlign: TextAlign.center,
          ),
        );
      }
      return RefreshIndicator(
        onRefresh: () async => _refreshConversations(),
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];
            final id = item['id']?.toString() ?? '';
            final kind = item['kind']?.toString() ?? 'direct';
            return PremiumCard(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0x33D4AF37),
                  child: Icon(Icons.forum, color: gold),
                ),
                title: Text(kind == 'group' ? 'گفتگوی گروهی' : 'گفتگوی خصوصی'),
                subtitle: Text(id.length > 8 ? id.substring(0, 8) : id),
                trailing: const Icon(Icons.chevron_left, color: gold),
                onTap: () => setState(() => activeConversationId = id),
              ),
            );
          },
        ),
      );
    },
  );

  Future<void> _handleConversationSafetyAction(String action) async {
    final conversationId = activeConversationId;
    final generation = _sessionGeneration;
    final ownerId = _ownerId;
    if (conversationId == null || ownerId == null ||
        !_isCurrentAccount(generation)) return;
    try {
      final peerId = await SupabaseMessagingService.instance.directPeerId(
        conversationId,
        expectedUserId: ownerId,
      );
      if (!_isCurrentAccount(generation)) return;
      if (peerId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('این عملیات فقط برای گفتگوی خصوصی در دسترس است.')),
        );
        return;
      }

      if (action == 'block') {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('مسدودسازی کاربر'),
            content: const Text('پس از مسدودسازی، ارسال پیام خصوصی بین دو حساب متوقف می‌شود.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('مسدود کن'),
              ),
            ],
          ),
        );
        if (confirmed != true || !_isCurrentAccount(generation)) return;
        await SupabaseAccountService.instance.blockUser(peerId);
        if (_isCurrentAccount(generation) && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('کاربر مسدود شد.')),
          );
        }
        return;
      }

      final reasonController = TextEditingController();
      final detailsController = TextEditingController();
      try {
        final report = await showDialog<Map<String, String>>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('گزارش تخلف'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: reasonController,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'دلیل گزارش (حداقل ۳ نویسه)'),
                ),
                TextField(
                  controller: detailsController,
                  maxLength: 1000,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'توضیحات تکمیلی (اختیاری)'),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, {
                  'reason': reasonController.text,
                  'details': detailsController.text,
                }),
                child: const Text('ارسال گزارش'),
              ),
            ],
          ),
        );
        if (report == null || !_isCurrentAccount(generation)) return;
        await SupabaseAccountService.instance.submitReport(
          targetType: 'user',
          targetUserId: peerId,
          reason: report['reason'] ?? '',
          details: report['details'] ?? '',
        );
        if (_isCurrentAccount(generation) && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('گزارش شما ثبت شد و برای بررسی ارسال شد.')),
          );
        }
      } finally {
        reasonController.dispose();
        detailsController.dispose();
      }
    } catch (error) {
      if (_isCurrentAccount(generation) && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Widget _messageView() {
    final id = activeConversationId!;
    return Column(children: [
      Row(children: [
        IconButton(
          onPressed: () => setState(() => activeConversationId = null),
          icon: const Icon(Icons.arrow_back, color: gold),
        ),
        Expanded(
          child: FutureBuilder<String?>(
            future: _ownerId == null
                ? Future<String?>.value(null)
                : SupabaseMessagingService.instance.directPeerId(
                    id,
                    expectedUserId: _ownerId,
                  ),
            builder: (context, peerSnapshot) {
              final peerId = peerSnapshot.data;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('گفتگوی گپینو',
                    style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
                  if (peerId != null)
                    StreamBuilder<Set<String>>(
                      stream: SupabasePresenceService.instance.onlineUserIds,
                      initialData: SupabasePresenceService.instance.currentOnlineUserIds,
                      builder: (context, presenceSnapshot) {
                        final online = presenceSnapshot.data?.contains(peerId) ?? false;
                        return Text(
                          online ? 'آنلاین' : 'آفلاین',
                          style: TextStyle(
                            fontSize: 11,
                            color: online ? Colors.lightGreenAccent : Colors.white54,
                          ),
                        );
                      },
                    ),
                ],
              );
            },
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'امنیت گفتگو',
          onSelected: _handleConversationSafetyAction,
          itemBuilder: (context) => const [
            PopupMenuItem(value: 'block', child: Text('مسدودسازی کاربر')),
            PopupMenuItem(value: 'report', child: Text('گزارش تخلف')),
          ],
          icon: const Icon(Icons.more_vert, color: gold),
        ),
      ]),
      Expanded(
        child: StreamBuilder<List<Map<String, dynamic>>>(
          stream: SupabaseMessagingService.instance.watchMessages(id),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('دریافت پیام‌ها با خطا روبه‌رو شد.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final rows = snapshot.data!;
            final deliveredIds = rows
                .map((row) => row['client_message_id']?.toString())
                .whereType<String>()
                .toSet();
            final pendingRows = _pendingTextRows.where((row) =>
                row['conversation_id'] == id &&
                !deliveredIds.contains(row['client_message_id'])).toList();
            final displayRows = <Map<String, dynamic>>[
              ...rows.map((row) => Map<String, dynamic>.from(row)),
              ...pendingRows,
            ]..sort((a, b) {
                final left = DateTime.tryParse(a['created_at']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                final right = DateTime.tryParse(b['created_at']?.toString() ?? '') ??
                    DateTime.fromMillisecondsSinceEpoch(0);
                return left.compareTo(right);
              });
            if (displayRows.isEmpty) {
              return const Center(child: Text('هنوز پیامی در این گفتگو نیست.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: displayRows.length,
              itemBuilder: (context, index) {
                final row = displayRows[index];
                final mine = row['sender_id'] ==
                    SupabaseAuthService.instance.currentUser?.id;
                return Align(
                  alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(12),
                    constraints: const BoxConstraints(maxWidth: 300),
                    decoration: BoxDecoration(
                      color: mine ? const Color(0x443D8B65) : const Color(0x332D3B50),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: row['message_type'] == 'image' &&
                            (row['media_path']?.toString().isNotEmpty ?? false)
                        ? FutureBuilder<String>(
                            future: SupabaseMediaService.instance.createChatImageUrl(
                              row['media_path'].toString(),
                              conversationId: id,
                            ),
                            builder: (context, imageSnapshot) {
                              if (imageSnapshot.hasError) {
                                return const Text('تصویر در دسترس نیست.');
                              }
                              if (!imageSnapshot.hasData) {
                                return const SizedBox(
                                  width: 180, height: 140,
                                  child: Center(child: CircularProgressIndicator()),
                                );
                              }
                              return ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(
                                  imageSnapshot.data!,
                                  width: 220, height: 220, fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Text('بارگذاری تصویر ناموفق بود.'),
                                ),
                              );
                            },
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(row['message_type'] == 'image'
                                  ? 'تصویر در صف ارسال'
                                  : row['body']?.toString() ?? ''),
                              if (row['delivery_state'] == 'queued')
                                const Padding(
                                  padding: EdgeInsets.only(top: 5),
                                  child: Text(
                                    'در انتظار اتصال',
                                    style: TextStyle(fontSize: 10, color: gold),
                                  ),
                                ),
                            ],
                          ),
                  ),
                );
              },
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 12),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              decoration: const InputDecoration(hintText: 'پیام خود را بنویسید'),
              onSubmitted: (_) => _send(),
            ),
          ),
          IconButton(
            tooltip: 'ارسال تصویر',
            onPressed: sending || uploadingImage ? null : _sendImage,
            icon: uploadingImage
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.image_outlined, color: gold),
          ),
          IconButton(
            onPressed: sending || uploadingImage ? null : _send,
            icon: sending
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send, color: gold),
          ),
        ]),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (_accountChanged || _ownerId == null ||
        SupabaseAuthService.instance.currentUser?.id != _ownerId) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'حساب کاربری تغییر کرده است. برای جلوگیری از نمایش اطلاعات حساب قبلی، این صفحه را ببندید و دوباره وارد پیام‌ها شوید.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return Column(children: [
    const PageTitle('پیام‌ها', 'گفتگوهای متصل به حساب کاربری'),
    if (activeConversationId == null)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          children: [
            TextButton.icon(
              onPressed: _startConversation,
              icon: const Icon(Icons.add_comment, color: gold),
              label: const Text('گفتگوی جدید'),
            ),
            TextButton.icon(
              onPressed: _openGroups,
              icon: const Icon(Icons.groups, color: gold),
              label: const Text('گروه‌ها'),
            ),
          ],
        ),
      ),
    Expanded(
      child: activeConversationId == null
          ? _conversationList()
          : _messageView(),
    ),
  ]);
  }

  @override
  void dispose() {
    _sessionGeneration++;
    WidgetsBinding.instance.removeObserver(this);
    _authSubscription?.cancel();
    controller.dispose();
    super.dispose();
  }
}

class GoldRewardsPage extends StatefulWidget {
  const GoldRewardsPage({super.key});

  @override
  State<GoldRewardsPage> createState() => _GoldRewardsPageState();
}

class _GoldRewardsPageState extends State<GoldRewardsPage>
    with WidgetsBindingObserver {
  static const _legacyPendingStorageKey = 'gapino.payment.pending.v1';
  late final String? _ownerId;
  String get _pendingStorageKey => 'gapino.payment.pending.v2.${_ownerId ?? 'signed_out'}';
  final Map<String, String> _pendingCheckoutKeys = {};
  final Map<String, String> _pendingOrderIds = {};
  bool _startingCheckout = false;
  late Future<void> _restoreFuture;

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    WidgetsBinding.instance.addObserver(this);
    _restoreFuture = _restorePendingCheckoutState();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _restorePendingCheckoutState() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final ownerId = _ownerId;
      if (ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
      final raw = preferences.getString(_pendingStorageKey) ??
          preferences.getString(_legacyPendingStorageKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      for (final entry in decoded.entries) {
        if (entry.key is! String || entry.value is! Map) continue;
        final operationKey = entry.key as String;
        final values = entry.value as Map;
        final requestId = values['idempotencyKey'];
        final orderId = values['orderId'];
        if (!operationKey.startsWith('$ownerId:') ||
            !RegExp(r'^[0-9a-fA-F-]{36}:[a-zA-Z0-9_-]+            !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(requestId)) {
          continue;
        }
        _pendingCheckoutKeys[operationKey] = requestId;
        if (orderId is String && orderId.isNotEmpty) {
          _pendingOrderIds[operationKey] = orderId;
        }
      }
    } catch (_) {
      // A damaged local cache must not prevent the Gold page from opening.
    }
  }

  Future<void> _persistPendingCheckoutState() async {
    final values = <String, dynamic>{};
    for (final entry in _pendingCheckoutKeys.entries) {
      values[entry.key] = {
        'idempotencyKey': entry.value,
        'orderId': _pendingOrderIds[entry.key],
      };
    }
    final ownerId = _ownerId;
    if (ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    final preferences = await SharedPreferences.getInstance();
    if (SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    await preferences.setString(_pendingStorageKey, jsonEncode(values));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_restoreFuture.then((_) => _refreshPendingCheckoutOrders()));
      if (mounted) setState(() {});
    }
  }

  Future<void> _refreshPendingCheckoutOrders() async {
    final ownerId = _ownerId;
    if (ownerId == null || SupabaseAuthService.instance.currentUser?.id != ownerId) return;
    var changed = false;
    for (final entry in Map<String, String>.from(_pendingOrderIds).entries) {
      if (SupabaseAuthService.instance.currentUser?.id != ownerId) return;
      try {
        final status = await ZarinpalCheckoutService.instance.orderStatus(entry.value);
        if (status == 'paid' || status == 'failed' ||
            status == 'cancelled' || status == 'refunded') {
          _pendingOrderIds.remove(entry.key);
          _pendingCheckoutKeys.remove(entry.key);
          changed = true;
        }
      } catch (_) {
        // Keep the idempotency key if status cannot be checked; never create
        // another order merely because the device temporarily lost connection.
      }
    }
    if (changed) {
      try {
        await _persistPendingCheckoutState();
      } catch (_) {
        // Server-side idempotency remains the final duplicate-order safeguard.
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _startGoldCheckout(String planKey) async {
    if (_startingCheckout) return;
    setState(() => _startingCheckout = true);
    try {
      await _restoreFuture;
      final userId = SupabaseAuthService.instance.currentUser?.id;
      if (userId == null || userId != _ownerId) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('برای خرید اشتراک ابتدا وارد حساب شوید.')),
          );
        }
        return;
      }
      final operationKey = '$userId:$planKey';
      final requestId = _pendingCheckoutKeys.putIfAbsent(
        operationKey,
        SupabaseWalletService.instance.createRequestId,
      );
      // Persist before the network call so app termination cannot lose the
      // server idempotency key and accidentally create a second order.
      await _persistPendingCheckoutState();
      final checkout = await ZarinpalCheckoutService.instance.startGoldCheckout(
        planKey: planKey,
        idempotencyKey: requestId,
      );
      _pendingOrderIds[operationKey] = checkout.orderId;
      await _persistPendingCheckoutState();
      if (!mounted) return;
      final launched = await launchUrl(
        checkout.redirectUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw StateError('مرورگر برای بازکردن درگاه در دسترس نیست.');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پرداخت را در زرین‌پال تکمیل کنید؛ فعال‌سازی فقط پس از تأیید سرور انجام می‌شود.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('شروع پرداخت انجام نشد: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _startingCheckout = false);
    }
  }

  Future<void> _startCoinPackageCheckout(String packageId) async {
    if (_startingCheckout) return;
    setState(() => _startingCheckout = true);
    try {
      await _restoreFuture;
      final userId = SupabaseAuthService.instance.currentUser?.id;
      if (userId == null || userId != _ownerId) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('برای خرید سکه ابتدا وارد حساب شوید.')),
          );
        }
        return;
      }
      final operationKey = '$userId:coin_$packageId';
      final requestId = _pendingCheckoutKeys.putIfAbsent(
        operationKey,
        SupabaseWalletService.instance.createRequestId,
      );
      await _persistPendingCheckoutState();
      final checkout = await ZarinpalCheckoutService.instance.startCoinPackageCheckout(
        coinPackageId: packageId,
        idempotencyKey: requestId,
      );
      _pendingOrderIds[operationKey] = checkout.orderId;
      await _persistPendingCheckoutState();
      if (!mounted) return;
      final launched = await launchUrl(
        checkout.redirectUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw StateError('مرورگر برای بازکردن درگاه در دسترس نیست.');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پرداخت بسته سکه را تکمیل کنید؛ سکه‌ها فقط پس از تأیید سرور افزوده می‌شوند.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('شروع خرید سکه انجام نشد: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _startingCheckout = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('گلد و جوایز', 'موجودی، امتیازها و فعالیت‌های تشویقی گپینو'),
    PremiumCard(
      child: FutureBuilder<int>(
        future: SupabaseWalletService.instance.balance(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.diamond, color: gold, size: 34),
              title: Text('کیف پول گلد'),
              subtitle: Text('برای مشاهده موجودی وارد حساب شوید یا اتصال را بررسی کنید.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.diamond, color: gold, size: 34),
              title: Text('دریافت موجودی کیف پول...'),
              trailing: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          return ListTile(
            leading: const Icon(Icons.diamond, color: gold, size: 34),
            title: const Text('موجودی واقعی گلد'),
            subtitle: const Text('موجودی ثبت‌شده در سرور گپینو'),
            trailing: Text(
              snapshot.data.toString(),
              style: const TextStyle(
                color: gold, fontSize: 25, fontWeight: FontWeight.w900,
              ),
            ),
          );
        },
      ),
    ),
    PremiumCard(
      child: ValueListenableBuilder<int>(
        valueListenable: GameScore.coinBalance,
        builder: (_, coins, __) => ListTile(
          leading: const Icon(Icons.sports_esports, color: Colors.white70),
          title: const Text('امتیاز محلی بازی‌ها'),
          subtitle: const Text('این امتیاز روی دستگاه ذخیره می‌شود و پول یا موجودی قابل خرید نیست.'),
          trailing: Text(
            '$coins',
            style: const TextStyle(color: Colors.white70, fontSize: 20),
          ),
        ),
      ),
    ),
    PremiumCard(
      child: FutureBuilder<Map<String, dynamic>?>(
        future: SupabaseWalletService.instance.goldSubscriptionOverview(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.workspace_premium, color: gold),
              title: Text('اشتراک طلایی'),
              subtitle: Text('وضعیت اشتراک از سرور دریافت نشد؛ دسترسی ویژه تا تأیید سرور فعال نمی‌شود.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.workspace_premium, color: gold),
              title: Text('اشتراک طلایی'),
              subtitle: Text('در حال بررسی اعتبار اشتراک از سرور...'),
              trailing: SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final subscription = snapshot.data;
          if (subscription == null) {
            return const ListTile(
              leading: Icon(Icons.workspace_premium, color: gold),
              title: Text('اشتراک طلایی'),
              subtitle: Text('برای این حساب سابقه اشتراکی ثبت نشده است.'),
            );
          }
          final active = subscription['has_active'] == true;
          final lifetime = subscription['is_lifetime'] == true;
          final end = DateTime.tryParse(subscription['ends_at']?.toString() ?? '');
          final starts = DateTime.tryParse(subscription['starts_at']?.toString() ?? '');
          final remaining = end == null ? null : end.toLocal().difference(DateTime.now()).inDays;
          final status = active
              ? (lifetime ? 'فعال • مادام‌العمر' : 'فعال')
              : (subscription['status'] == 'pending' ? 'در انتظار تأیید' : 'منقضی یا غیرفعال');
          final detail = active
              ? (lifetime
                  ? 'اعتبار اشتراک محدودیت زمانی ندارد.'
                  : end == null
                      ? 'زمان پایان اشتراک از سرور ثبت نشده است.'
                      : 'پایان اعتبار: ${end.toLocal().toString().substring(0, 16)}'
                        '${remaining != null ? ' • ${remaining < 0 ? 0 : remaining} روز باقی‌مانده' : ''}')
              : (starts != null && starts.isAfter(DateTime.now())
                  ? 'شروع اعتبار: ${starts.toLocal().toString().substring(0, 16)}'
                  : 'برای فعال‌سازی، وضعیت سفارش باید از سمت سرور تأیید شود.');
          return ListTile(
            leading: Icon(Icons.workspace_premium, color: active ? gold : Colors.white54),
            title: Text('اشتراک طلایی • $status'),
            subtitle: Text(detail),
            isThreeLine: true,
            trailing: lifetime && active
                ? const Icon(Icons.all_inclusive, color: gold)
                : null,
          );
        },
      ),
    ),
    PremiumCard(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: SupabaseWalletService.instance.activeGoldPlans(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.card_membership, color: gold),
              title: Text('طرح‌های گلد'),
              subtitle: Text('فهرست طرح‌ها از سرور در دسترس نیست.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.card_membership, color: gold),
              title: Text('طرح‌های گلد'),
              subtitle: Text('در حال دریافت فهرست طرح‌ها...'),
            );
          }
          final plans = snapshot.data!;
          if (plans.isEmpty) {
            return const ListTile(title: Text('در حال حاضر طرح فعالی ارائه نشده است.'));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('طرح‌های اشتراک گلد',
                style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 8),
              ...plans.map((plan) {
                final key = plan['plan_key']?.toString() ?? 'Gold';
                final days = (plan['duration_days'] as num?)?.toInt();
                final price = (plan['price_minor_units'] as num?)?.toInt() ?? 0;
                final currency = plan['currency_code']?.toString() ?? '';
                final label = key == 'gold_monthly' ? 'ماهانه'
                    : key == 'gold_yearly' ? 'سالانه'
                    : key == 'gold_lifetime' ? 'مادام‌العمر' : key;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: _startingCheckout ? null : () => _startGoldCheckout(key),
                  leading: const Icon(Icons.workspace_premium, color: gold),
                  title: Text(label),
                  subtitle: Text(days == null ? 'بدون انقضای زمانی' : '$days روز اعتبار'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$price $currency',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      _startingCheckout
                          ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.open_in_browser, color: gold, size: 18),
                    ],
                  ),
                );
              }),
              const Text(
                'با انتخاب هر طرح، درخواست پرداخت از سرور ایجاد و به درگاه زرین‌پال هدایت می‌شوید. فعال‌سازی اشتراک فقط پس از تأیید سرور انجام می‌شود.',
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6),
              ),
            ],
          );
        },
      ),
    ),
    PremiumCard(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: SupabaseWalletService.instance.activeCoinPackages(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.monetization_on, color: gold),
              title: Text('بسته‌های سکه'),
              subtitle: Text('فهرست بسته‌ها از سرور دریافت نشد.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.monetization_on, color: gold),
              title: Text('بسته‌های سکه'),
              subtitle: Text('در حال دریافت بسته‌ها...'),
              trailing: SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final packages = snapshot.data!.where((item) =>
            ((item['price_irr'] as num?)?.toInt() ?? 0) >= 10000).toList();
          if (packages.isEmpty) {
            return const ListTile(
              leading: Icon(Icons.monetization_on, color: gold),
              title: Text('بسته‌های سکه'),
              subtitle: Text('در حال حاضر بسته قابل خریدی ارائه نشده است.'),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('خرید بسته سکه',
                style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 8),
              ...packages.map((item) {
                final id = item['id']?.toString() ?? '';
                final amount = (item['coin_amount'] as num?)?.toInt() ?? 0;
                final price = (item['price_irr'] as num?)?.toInt() ?? 0;
                final currency = item['currency_code']?.toString() ?? 'IRR';
                final title = item['package_key']?.toString() ?? 'بسته سکه';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: id.isNotEmpty && !_startingCheckout,
                  onTap: id.isEmpty || _startingCheckout
                      ? null : () => _startCoinPackageCheckout(id),
                  leading: const Icon(Icons.monetization_on, color: gold),
                  title: Text('$amount سکه'),
                  subtitle: Text(title),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$price $currency',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      _startingCheckout
                          ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.open_in_browser, color: gold, size: 18),
                    ],
                  ),
                );
              }),
              const Text(
                'مبلغ از فهرست معتبر سرور محاسبه می‌شود؛ سکه‌ها پس از تأیید تراکنش در سرور به کیف پول افزوده می‌شوند.',
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6),
              ),
            ],
          );
        },
      ),
    ),
    PremiumCard(
      child: ListTile(
        leading: const Icon(Icons.receipt_long, color: gold),
        title: const Text('تاریخچه تراکنش‌ها'),
        subtitle: const Text('گردش رسمی گلد ثبت‌شده در سرور'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: GoldTransactionsPage())),
        ))),
      ),
    ),
    PremiumCard(
      child: ListTile(
        leading: const Icon(Icons.receipt, color: gold),
        title: const Text('سفارش‌ها و بازپرداخت‌ها'),
        subtitle: const Text('پیگیری وضعیت پرداخت و ثبت درخواست بازپرداخت'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: OrderHistoryPage())),
        ))),
      ),
    ),
    PremiumCard(
      child: ListTile(
        leading: const Icon(Icons.storefront, color: gold, size: 30),
        title: const Text('فروشگاه گپینو'),
        subtitle: const Text('اقلام دیجیتال و خرید با موجودی سرور'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: GoldStorePage())),
        ))),
      ),
    ),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('کسب امتیاز و جایزه', style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('با انجام بازی‌ها و پاسخ به پرسش‌های دانستنی، امتیاز جمع‌آوری کن.'),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: KnowledgePage())),
        ))),
        icon: const Icon(Icons.psychology),
        label: const Text('ورود به مسابقه‌های دانستنی'),
      )),
    ])),
  ]);
}

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key});

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  late Future<List<Map<String, dynamic>>> _ordersFuture;
  late Future<List<Map<String, dynamic>>> _refundsFuture;

  @override
  void initState() {
    super.initState();
    _ordersFuture = SupabaseWalletService.instance.myOrders();
    _refundsFuture = SupabaseWalletService.instance.myRefundRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _ordersFuture = SupabaseWalletService.instance.myOrders();
      _refundsFuture = SupabaseWalletService.instance.myRefundRequests();
    });
    await Future.wait([_ordersFuture, _refundsFuture]);
  }

  Future<void> _requestRefund(Map<String, dynamic> order) async {
    final reasonController = TextEditingController();
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('درخواست بازپرداخت'),
          content: TextField(
            controller: reasonController,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'دلیل درخواست (حداقل ۳ نویسه)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                reasonController.text.trim(),
              ),
              child: const Text('ثبت درخواست'),
            ),
          ],
        ),
      );
      if (reason == null || !mounted) return;
      if (reason.length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('دلیل درخواست باید حداقل ۳ نویسه باشد.')),
        );
        return;
      }
      final result = await SupabaseWalletService.instance.requestOrderRefund(
        orderId: order['id'].toString(),
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('درخواست بازپرداخت: ${result['status'] ?? 'requested'}'),
        ),
      );
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      reasonController.dispose();
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending': return 'در انتظار پرداخت';
      case 'paid': return 'پرداخت تأییدشده';
      case 'failed': return 'ناموفق';
      case 'refunded': return 'بازپرداخت‌شده';
      case 'cancelled': return 'لغوشده';
      case 'requested': return 'درخواست ثبت‌شده';
      case 'approved': return 'تأیید بازپرداخت';
      case 'processing': return 'در حال پردازش';
      case 'completed': return 'تکمیل‌شده';
      case 'rejected': return 'ردشده';
      default: return status;
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('سفارش‌ها و بازپرداخت‌ها', 'رسیدهای تأییدشده و وضعیت درخواست‌ها'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('تاریخچه سفارش‌ها در دسترس نیست.'));
          }
          final orders = snapshot.data ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (orders.isEmpty)
                  const PremiumCard(child: Text('هنوز سفارشی ثبت نشده است.')),
                ...orders.map((order) {
                  final status = order['status']?.toString() ?? 'unknown';
                  final amount = order['amount_irr']?.toString() ?? '—';
                  final orderId = order['id']?.toString() ?? '';
                  return PremiumCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order['order_type']?.toString() ?? 'سفارش',
                          style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text('شناسه سفارش: ${orderId.length > 8 ? orderId.substring(0, 8) : orderId}'),
                        Text('مبلغ: $amount ریال'),
                        Text('وضعیت: ${_statusLabel(status)}'),
                        if (order['payment_provider'] != null)
                          Text('درگاه: ${order['payment_provider']}'),
                        if (order['provider_reference'] != null)
                          Text('کد پیگیری پرداخت: ${order['provider_reference']}'),
                        if (order['paid_at'] != null)
                          Text('زمان تأیید پرداخت: ${order['paid_at']}'),
                        if (status == 'paid' && orderId.isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => _requestRefund(order),
                              icon: const Icon(Icons.assignment_return, color: gold),
                              label: const Text('درخواست بازپرداخت'),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _refundsFuture,
                  builder: (context, refundSnapshot) {
                    if (refundSnapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox.shrink();
                    }
                    final refunds = refundSnapshot.data ?? const <Map<String, dynamic>>[];
                    if (refunds.isEmpty) return const SizedBox.shrink();
                    return PremiumCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('درخواست‌های بازپرداخت', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          ...refunds.map((refund) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_statusLabel(refund['status']?.toString() ?? 'unknown')),
                            subtitle: Text(refund['reason']?.toString() ?? ''),
                            trailing: Text('${refund['refund_amount_irr'] ?? '—'} ریال'),
                          )),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    ),
  ]);
}

class GoldTransactionsPage extends StatefulWidget {
  const GoldTransactionsPage({super.key});

  @override
  State<GoldTransactionsPage> createState() => _GoldTransactionsPageState();
}

class _GoldTransactionsPageState extends State<GoldTransactionsPage> {
  late Future<List<Map<String, dynamic>>> future;

  @override
  void initState() {
    super.initState();
    future = SupabaseWalletService.instance.transactions();
  }

  void _reload() {
    setState(() => future = SupabaseWalletService.instance.transactions());
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('تراکنش‌های گلد', 'سوابق ثبت‌شده در کیف پول سرور'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(onPressed: _reload,
                child: const Text('دریافت تراکنش‌ها ناموفق بود؛ تلاش دوباره')),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('تراکنشی برای نمایش وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final amount = (row['amount'] as num?)?.toInt() ?? 0;
                final positive = amount >= 0;
                return PremiumCard(
                  child: ListTile(
                    leading: Icon(
                      positive ? Icons.add_circle_outline : Icons.remove_circle_outline,
                      color: positive ? Colors.greenAccent : Colors.orangeAccent,
                    ),
                    title: Text(row['description']?.toString().isNotEmpty == true
                        ? row['description'].toString()
                        : row['transaction_type']?.toString() ?? 'تراکنش'),
                    subtitle: Text(row['created_at']?.toString() ?? ''),
                    trailing: Text(
                      '${positive ? '+' : ''}$amount',
                      style: TextStyle(
                        color: positive ? Colors.greenAccent : Colors.orangeAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class GoldStorePage extends StatefulWidget {
  const GoldStorePage({super.key});

  @override
  State<GoldStorePage> createState() => _GoldStorePageState();
}

class _GoldStorePageState extends State<GoldStorePage> {
  late Future<List<Map<String, dynamic>>> itemsFuture;
  bool purchasing = false;
  // Retain the same server idempotency key after an ambiguous failure while
  // this store page remains alive. Durable persistence is a separate gate.
  final Map<String, String> _pendingPurchaseRequestIds = {};

  @override
  void initState() {
    super.initState();
    itemsFuture = SupabaseWalletService.instance.activeStoreItems();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final next = SupabaseWalletService.instance.activeStoreItems();
    setState(() => itemsFuture = next);
    // Let FutureBuilder render any load error; a refresh gesture should still
    // finish cleanly and must not turn a successful purchase into a false error.
    try {
      await next;
    } catch (_) {}
  }

  Future<void> _purchase(Map<String, dynamic> item) async {
    final id = item['id']?.toString() ?? '';
    if (id.isEmpty || purchasing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF182235),
        title: const Text('تأیید خرید'),
        content: Text(
          'آیا می‌خواهید «${item['title']}» را با ${item['price_gold']} گلد خریداری کنید؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأیید خرید'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ownerId = SupabaseAuthService.instance.currentUser?.id;
    if (ownerId == null) return;
    final operationKey = '$ownerId:$id';
    final requestId = _pendingPurchaseRequestIds.putIfAbsent(
      operationKey, SupabaseWalletService.instance.createRequestId,
    );
    setState(() => purchasing = true);
    try {
      final result = await SupabaseWalletService.instance.purchaseStoreItem(
        id,
        requestId: requestId,
      );
      final status = result['status']?.toString();
      if (status != 'success' && status != 'already_processed') {
        throw StateError('سرور وضعیت نهایی خرید را تأیید نکرد.');
      }
      if (SupabaseAuthService.instance.currentUser?.id != ownerId) {
        throw StateError('حساب کاربری هنگام تأیید خرید تغییر کرده است.');
      }
      final isOwned = await SupabaseWalletService.instance.ownsStoreItem(
        id,
        expectedUserId: ownerId,
      );
      if (!isOwned) {
        throw StateError('مالکیت کالا در موجودی سرور تأیید نشد.');
      }
      if (SupabaseAuthService.instance.currentUser?.id != ownerId) {
        throw StateError('حساب کاربری هنگام تأیید مالکیت تغییر کرده است.');
      }
      if (_pendingPurchaseRequestIds[operationKey] == requestId) {
        _pendingPurchaseRequestIds.remove(operationKey);
      }
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('کالا با موفقیت به موجودی شما اضافه شد.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('خرید انجام نشد؛ موجودی و وضعیت کالا را بررسی کنید.')),
        );
      }
    } finally {
      if (mounted) setState(() => purchasing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('فروشگاه گپینو', 'خرید اقلام دیجیتال با کیف پول سرور'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: itemsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(onPressed: _reload,
                child: const Text('فروشگاه بارگذاری نشد؛ تلاش دوباره')),
            );
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('در حال حاضر کالای فعالی در فروشگاه نیست.'));
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return PremiumCard(
                  child: ListTile(
                    leading: const Icon(Icons.card_giftcard, color: gold, size: 30),
                    title: Text(item['title']?.toString() ?? 'کالای گپینو'),
                    subtitle: Text(
                      '${item['description']?.toString() ?? ''}\n${item['price_gold']} گلد',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: 'خرید کالا',
                      onPressed: purchasing ? null : () => _purchase(item),
                      icon: const Icon(Icons.shopping_cart_checkout, color: gold),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final displayName = TextEditingController();
  final username = TextEditingController();
  final bio = TextEditingController();
  late Future<Map<String, dynamic>> profileFuture;
  bool loaded = false;
  bool saving = false;
  bool uploadingAvatar = false;
  String? avatarUrl;
  late final String? _ownerId;
  bool discoverableByUsername = false;
  String visibility = 'public';

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    profileFuture = SupabaseAccountService.instance.myProfile();
    _loadAvatarPreview();
  }

  bool _isCurrentProfileAccount() =>
      mounted &&
      _ownerId != null &&
      SupabaseAuthService.instance.currentUser?.id == _ownerId;

  Future<void> _loadAvatarPreview() async {
    try {
      final profile = await profileFuture;
      if (!_isCurrentProfileAccount()) return;
      final path = profile['avatar_path']?.toString() ?? '';
      if (path.isEmpty) return;
      final url = await SupabaseMediaService.instance.createAvatarImageUrl(path);
      if (_isCurrentProfileAccount()) setState(() => avatarUrl = url);
    } catch (_) {
      // A missing avatar or denied Storage policy is shown as the fallback icon.
    }
  }

  Future<void> _pickAvatar() async {
    if (saving || uploadingAvatar || !_isCurrentProfileAccount()) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null || !_isCurrentProfileAccount()) return;
      final name = picked.name.toLowerCase();
      final mimeType = name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
              ? 'image/webp'
              : name.endsWith('.jpg') || name.endsWith('.jpeg')
                  ? 'image/jpeg'
                  : null;
      if (mimeType == null) {
        throw const FormatException('فقط تصاویر JPG، PNG و WebP پشتیبانی می‌شوند.');
      }
      setState(() => uploadingAvatar = true);
      final path = await SupabaseAccountService.instance.updateAvatar(
        bytes: await picked.readAsBytes(),
        mimeType: mimeType,
      );
      if (!_isCurrentProfileAccount()) return;
      final url = await SupabaseMediaService.instance.createAvatarImageUrl(path);
      if (_isCurrentProfileAccount()) {
        setState(() {
          avatarUrl = url;
          profileFuture = SupabaseAccountService.instance.myProfile();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تصویر پروفایل به‌روزرسانی شد.')),
        );
      }
    } catch (error) {
      if (_isCurrentProfileAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تغییر تصویر انجام نشد: ${error.toString().replaceFirst('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  Future<void> _save() async {
    if (saving || !_isCurrentProfileAccount()) return;
    setState(() => saving = true);
    try {
      await SupabaseAccountService.instance.updateMyProfile(
        displayName: displayName.text,
        username: username.text,
        bio: bio.text,
        discoverableByUsername: discoverableByUsername,
        visibility: visibility,
      );
      if (_isCurrentProfileAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('پروفایل ذخیره شد.')),
        );
      }
    } catch (error) {
      if (_isCurrentProfileAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('ویرایش پروفایل', 'اطلاعات نمایشی حساب کاربری'),
    Expanded(
      child: FutureBuilder<Map<String, dynamic>>(
        future: profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('دریافت پروفایل ناموفق بود.'));
          }
          final data = snapshot.data!;
          if (!loaded) {
            displayName.text = data['display_name']?.toString() ?? '';
            username.text = data['username']?.toString() ?? '';
            bio.text = data['bio']?.toString() ?? '';
            discoverableByUsername = data['discoverable_by_username'] == true;
            visibility = data['visibility']?.toString() == 'private' ? 'private' : 'public';
            loaded = true;
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            PremiumCard(child: Column(children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: const Color(0x33D4AF37),
                backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                child: avatarUrl == null
                    ? const Icon(Icons.person, color: gold, size: 48)
                    : null,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: saving || uploadingAvatar ? null : _pickAvatar,
                icon: uploadingAvatar
                    ? const SizedBox(width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_a_photo),
                label: Text(uploadingAvatar ? 'در حال بارگذاری تصویر...' : 'انتخاب یا تغییر تصویر پروفایل'),
              ),
              const Text('حداکثر ۵ مگابایت؛ JPG، PNG یا WebP',
                style: TextStyle(color: Colors.white54, fontSize: 11)),
            ])),
            PremiumCard(child: Column(children: [
              TextField(
                controller: displayName,
                enabled: !saving && !uploadingAvatar,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'نام نمایشی'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: username,
                enabled: !saving && !uploadingAvatar,
                maxLength: 24,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'نام کاربری عمومی',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bio,
                enabled: !saving && !uploadingAvatar,
                maxLength: 500,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'درباره من'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: visibility,
                decoration: const InputDecoration(labelText: 'نمایش پروفایل'),
                items: const [
                  DropdownMenuItem(value: 'public', child: Text('عمومی')),
                  DropdownMenuItem(value: 'private', child: Text('خصوصی')),
                ],
                onChanged: saving || uploadingAvatar ? null : (value) {
                  if (value != null) setState(() => visibility = value);
                },
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: discoverableByUsername,
                onChanged: saving || uploadingAvatar || visibility == 'private' ? null : (value) {
                  setState(() => discoverableByUsername = value ?? false);
                },
                title: const Text('قابل جستجو با نام کاربری'),
                subtitle: const Text('فقط در حالت پروفایل عمومی فعال است؛ دیگران می‌توانند با نام کاربری شما گفتگوی جدید شروع کنند.'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: saving || uploadingAvatar ? null : _save,
                  child: saving
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : const Text('ذخیره تغییرات'),
                ),
              ),
            ])),
          ]);
        },
      ),
    ),
  ]);

  @override
  void dispose() {
    displayName.dispose();
    username.dispose();
    bio.dispose();
    super.dispose();
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Stream<List<Map<String, dynamic>>> stream;
  final Set<String> _markingRead = <String>{};

  @override
  void initState() {
    super.initState();
    stream = SupabaseAccountService.instance.watchNotifications();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => stream = SupabaseAccountService.instance.watchNotifications());
  }

  Future<void> _markRead(String notificationId) async {
    if (notificationId.isEmpty || _markingRead.contains(notificationId)) return;
    setState(() => _markingRead.add(notificationId));
    try {
      await SupabaseAccountService.instance.markNotificationRead(notificationId);
      if (mounted) await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('علامت‌گذاری اعلان انجام نشد؛ دوباره تلاش کنید.')),
        );
      }
    } finally {
      if (mounted) setState(() => _markingRead.remove(notificationId));
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('اعلان‌ها', 'رویدادها و پیام‌های حساب کاربری'),
    Expanded(
      child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('دریافت اعلان‌ها ناموفق بود؛ تلاش دوباره'),
              ),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('اعلان تازه‌ای ندارید.')),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final read = row['read_at'] != null;
                final notificationId = row['id']?.toString() ?? '';
                final marking = _markingRead.contains(notificationId);
                return PremiumCard(
                  child: ListTile(
                    leading: Icon(
                      read ? Icons.notifications_none : Icons.notifications_active,
                      color: read ? Colors.white54 : gold,
                    ),
                    title: Text(row['title']?.toString() ?? 'اعلان گپینو'),
                    subtitle: Text(row['body']?.toString() ?? ''),
                    trailing: marking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : read
                            ? null
                            : const Icon(Icons.circle, size: 9, color: gold),
                    onTap: read || marking || notificationId.isEmpty
                        ? null
                        : () => _markRead(notificationId),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class RefundModerationPage extends StatefulWidget {
  const RefundModerationPage({super.key});

  @override
  State<RefundModerationPage> createState() => _RefundModerationPageState();
}

class _RefundModerationPageState extends State<RefundModerationPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.listModerationRefundRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.listModerationRefundRequests();
    });
    await _future;
  }

  Future<void> _review(String id, String status) async {
    try {
      await SupabaseAccountService.instance.reviewRefundRequest(
        requestId: id,
        status: status,
      );
      if (!mounted) return;
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تصمیم بازپرداخت ثبت شد.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('رسیدگی به بازپرداخت', 'بررسی درخواست‌ها و ثبت تصمیم مدیریتی'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Text('دسترسی مدیران تأیید نشد یا دریافت درخواست‌ها ناموفق بود.'),
            );
          }
          final requests = snapshot.data ?? const <Map<String, dynamic>>[];
          if (requests.isEmpty) {
            return const Center(child: Text('درخواست بازپرداختی وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              itemCount: requests.length,
              itemBuilder: (context, index) {
                final request = requests[index];
                final id = request['id']?.toString() ?? '';
                final status = request['status']?.toString() ?? 'unknown';
                return PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'درخواست $id',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                      ),
                      Text('مبلغ: ${request['refund_amount_irr'] ?? '—'} ریال'),
                      Text('وضعیت: $status'),
                      Text(request['reason']?.toString() ?? ''),
                      if (status == 'requested')
                        Align(
                          alignment: Alignment.centerLeft,
                          child: PopupMenuButton<String>(
                            onSelected: (value) => _review(id, value),
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'approved', child: Text('تأیید درخواست')),
                              PopupMenuItem(value: 'rejected', child: Text('رد درخواست')),
                            ],
                            child: TextButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.fact_check, color: gold),
                              label: const Text('ثبت تصمیم'),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class ModerationConsolePage extends StatefulWidget {
  const ModerationConsolePage({super.key});

  @override
  State<ModerationConsolePage> createState() => _ModerationConsolePageState();
}

class _ModerationConsolePageState extends State<ModerationConsolePage> {
  late Future<List<Map<String, dynamic>>> _reportsFuture;

  @override
  void initState() {
    super.initState();
    _reportsFuture = SupabaseAccountService.instance.listModerationReports();
  }

  Future<void> _reload() async {
    setState(() {
      _reportsFuture = SupabaseAccountService.instance.listModerationReports();
    });
    await _reportsFuture;
  }

  Future<void> _review(String id, String status) async {
    try {
      await SupabaseAccountService.instance.reviewReport(
        reportId: id,
        status: status,
      );
      if (!mounted) return;
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('نتیجه رسیدگی به‌صورت امن ثبت شد.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('مرکز رسیدگی', 'گزارش‌های تخلف و تصمیم‌های مدیران مجاز'),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: AdvertisementModerationPage()),
          ),
        )),
        icon: const Icon(Icons.campaign, color: gold),
        label: const Text('بررسی آگهی‌های کسب‌وکار'),
      )),
    ),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _reportsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'دسترسی مدیران تأیید نشد یا دریافت گزارش‌ها با خطا روبه‌رو شد.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final reports = snapshot.data ?? const <Map<String, dynamic>>[];
          if (reports.isEmpty) {
            return const Center(child: Text('گزارش در انتظار رسیدگی وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                final id = report['id']?.toString() ?? '';
                final status = report['status']?.toString() ?? 'pending';
                return PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report['reason']?.toString() ?? 'گزارش',
                        style: const TextStyle(
                          color: gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('نوع هدف: ${report['target_type'] ?? 'نامشخص'}'),
                      Text('وضعیت: $status'),
                      if ((report['details']?.toString() ?? '').isNotEmpty)
                        Text(report['details'].toString()),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PopupMenuButton<String>(
                          tooltip: 'ثبت نتیجه رسیدگی',
                          onSelected: (value) => _review(id, value),
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'reviewing',
                              child: Text('در حال بررسی'),
                            ),
                            PopupMenuItem(
                              value: 'resolved',
                              child: Text('رسیدگی تکمیل شد'),
                            ),
                            PopupMenuItem(
                              value: 'rejected',
                              child: Text('رد گزارش'),
                            ),
                          ],
                          child: TextButton.icon(
                            onPressed: null,
                            icon: const Icon(Icons.fact_check, color: gold),
                            label: const Text('رسیدگی مدیر'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class SupportThreadPage extends StatefulWidget {
  const SupportThreadPage({super.key, required this.requestId, required this.subject});
  final String requestId;
  final String subject;

  @override
  State<SupportThreadPage> createState() => _SupportThreadPageState();
}

class _SupportThreadPageState extends State<SupportThreadPage> {
  late Future<List<Map<String, dynamic>>> _future;
  final TextEditingController _replyController = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.getSupportThread(widget.requestId);
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.getSupportThread(widget.requestId);
    });
    await _future;
  }

  Future<void> _sendReply() async {
    final body = _replyController.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await SupabaseAccountService.instance.replySupportRequest(
        requestId: widget.requestId,
        body: body,
      );
      _replyController.clear();
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    PageTitle('درخواست پشتیبانی', widget.subject),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('گفتگوی پشتیبانی در دسترس نیست.'));
          }
          final messages = snapshot.data ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: messages.map((message) => PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message['is_internal'] == true ? 'یادداشت داخلی مدیر' : 'پیام',
                      style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(message['body']?.toString() ?? ''),
                  ],
                ),
              )).toList(),
            ),
          );
        },
      ),
    ),
    Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _replyController,
            maxLength: 3000,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'پیام به پشتیبانی'),
          ),
        ),
        IconButton(
          onPressed: _sending ? null : _sendReply,
          icon: const Icon(Icons.send, color: gold),
        ),
      ]),
    ),
  ]);
}

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.listMySupportRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.listMySupportRequests();
    });
    await _future;
  }

  Future<void> _createTicket() async {
    final subjectController = TextEditingController();
    final bodyController = TextEditingController();
    var category = 'technical';
    try {
      final draft = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('درخواست جدید پشتیبانی'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'دسته‌بندی'),
                    items: const [
                      DropdownMenuItem(value: 'account', child: Text('حساب کاربری')),
                      DropdownMenuItem(value: 'payments', child: Text('پرداخت و فروشگاه')),
                      DropdownMenuItem(value: 'privacy', child: Text('حریم خصوصی')),
                      DropdownMenuItem(value: 'safety', child: Text('ایمنی و تخلف')),
                      DropdownMenuItem(value: 'technical', child: Text('مشکل فنی')),
                      DropdownMenuItem(value: 'other', child: Text('سایر')),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialogState(() => category = value);
                    },
                  ),
                  TextField(
                    controller: subjectController,
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: 'موضوع'),
                  ),
                  TextField(
                    controller: bodyController,
                    maxLength: 3000,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'شرح درخواست'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, {
                  'category': category,
                  'subject': subjectController.text,
                  'body': bodyController.text,
                }),
                child: const Text('ثبت درخواست'),
              ),
            ],
          ),
        ),
      );
      if (draft == null || !mounted) return;
      await SupabaseAccountService.instance.createSupportRequest(
        category: draft['category'] ?? 'other',
        subject: draft['subject'] ?? '',
        body: draft['body'] ?? '',
      );
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      subjectController.dispose();
      bodyController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('پشتیبانی گپینو', 'ثبت درخواست و پیگیری پاسخ‌ها'),
    Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: FilledButton.icon(
          onPressed: _createTicket,
          icon: const Icon(Icons.add),
          label: const Text('درخواست جدید'),
        ),
      ),
    ),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('دریافت درخواست‌های پشتیبانی ناموفق بود.'));
          }
          final requests = snapshot.data ?? const <Map<String, dynamic>>[];
          if (requests.isEmpty) {
            return const Center(child: Text('درخواستی ثبت نشده است.'));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: requests.map((request) => PremiumCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(request['subject']?.toString() ?? 'درخواست'),
                  subtitle: Text('وضعیت: ${request['status'] ?? 'open'}'),
                  trailing: const Icon(Icons.chevron_left, color: gold),
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.transparent,
                      body: SafeArea(
                        child: _GapinoRouteBackground(
                          child: SupportThreadPage(
                            requestId: request['id'].toString(),
                            subject: request['subject']?.toString() ?? 'پشتیبانی',
                          ),
                        ),
                      ),
                    ),
                  )),
                ),
              )).toList(),
            ),
          );
        },
      ),
    ),
  ]);
}

class ModeratorSupportPage extends StatefulWidget {
  const ModeratorSupportPage({super.key});

  @override
  State<ModeratorSupportPage> createState() => _ModeratorSupportPageState();
}

class _ModeratorSupportPageState extends State<ModeratorSupportPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.listSupportRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.listSupportRequests();
    });
    await _future;
  }

  Future<void> _setStatus(String id, String status) async {
    try {
      await SupabaseAccountService.instance.updateSupportRequestStatus(
        requestId: id,
        status: status,
      );
      if (mounted) await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('پشتیبانی مدیران', 'صف درخواست‌های کاربران'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('دسترسی مدیران پشتیبانی تأیید نشد.'));
          }
          final requests = snapshot.data ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: requests.map((request) {
                final id = request['id'].toString();
                final status = request['status']?.toString() ?? 'open';
                return PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(request['subject']?.toString() ?? 'درخواست',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                      Text('دسته: ${request['category'] ?? 'other'}'),
                      Text('وضعیت: $status'),
                      Row(children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => Scaffold(
                                backgroundColor: Colors.transparent,
                                body: SafeArea(
                                  child: _GapinoRouteBackground(
                                    child: SupportThreadPage(
                                      requestId: id,
                                      subject: request['subject']?.toString() ?? 'پشتیبانی',
                                    ),
                                  ),
                                ),
                              ),
                            )),
                            child: const Text('بازکردن گفتگو'),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) => _setStatus(id, value),
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'in_progress', child: Text('در حال رسیدگی')),
                            PopupMenuItem(value: 'resolved', child: Text('حل‌شده')),
                            PopupMenuItem(value: 'closed', child: Text('بستن درخواست')),
                          ],
                          child: const Icon(Icons.more_vert, color: gold),
                        ),
                      ]),
                    ],
                  ),
                );
              }).toList(),
            ),
          );
        },
      ),
    ),
  ]);
}

class LegalInfoPage extends StatelessWidget {
  const LegalInfoPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      const PageTitle('حریم خصوصی و شرایط', 'خلاصه سیاست‌ها و حقوق کاربران'),
      PremiumCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('حریم خصوصی', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('گپینو برای ارائه حساب، پیام‌رسانی، گروه‌ها، محتوا، ایمنی و خدمات فروشگاه داده‌های لازم را پردازش می‌کند. دسترسی باید محدود و متناسب با هدف باشد. جزئیات کامل در سیاست حریم خصوصی منتشرشده در نسخه نهایی درج خواهد شد.'),
          SizedBox(height: 14),
          Text('شرایط استفاده', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('استفاده از گپینو برای آزار، جعل هویت، کلاهبرداری، نقض حریم خصوصی یا انتشار محتوای غیرقانونی ممنوع است. کاربران می‌توانند حساب‌ها را مسدود و تخلف‌ها را گزارش کنند.'),
          SizedBox(height: 14),
          Text('پشتیبانی و درخواست داده', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('مسیر درخواست حذف حساب و گزارش تخلف در برنامه فراهم شده است. اطلاعات تماس رسمی پشتیبانی و نسخه نهایی اسناد حقوقی پیش از انتشار عمومی باید تکمیل و تأیید شوند.'),
        ],
      )),
    ],
  );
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

  Future<void> _requestContactChange({required bool email}) async {
    final controller = TextEditingController();
    try {
      final value = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(email ? 'تغییر ایمیل حساب' : 'تغییر شماره تلفن حساب'),
          content: TextField(
            controller: controller,
            keyboardType: email ? TextInputType.emailAddress : TextInputType.phone,
            decoration: InputDecoration(
              labelText: email ? 'ایمیل جدید' : 'شماره جدید',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('ارسال درخواست تأیید'),
            ),
          ],
        ),
      );
      if (value == null || value.isEmpty || !mounted) return;
      if (email) {
        await SupabaseAuthService.instance.requestEmailChange(value);
      } else {
        await SupabaseAuthService.instance.requestPhoneChange(value);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            email
                ? 'درخواست تغییر ایمیل ثبت شد؛ نشانی جدید باید تأیید شود.'
                : 'درخواست تغییر شماره ثبت شد؛ شماره جدید باید تأیید شود.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _requestAccountDeletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('درخواست حذف حساب'),
        content: const Text(
          'درخواست شما به‌صورت امن ثبت می‌شود. ثبت درخواست به معنی حذف فوری نیست؛ تکمیل حذف پس از پردازش سروری و بررسی موارد قانونی انجام می‌شود.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ثبت درخواست'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result = await SupabaseAccountService.instance.requestAccountDeletion();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('درخواست حذف ثبت شد: ${result['status'] ?? 'pending'}'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _showDeletionStatus() async {
    try {
      final request = await SupabaseAccountService.instance.myAccountDeletionRequest();
      if (!mounted) return;
      if (request == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('درخواستی برای حذف حساب ثبت نشده است.')),
        );
        return;
      }
      final requestId = request['id']?.toString() ?? '';
      final status = request['status']?.toString() ?? 'نامشخص';
      final cancel = status == 'pending' && requestId.isNotEmpty;
      final shouldCancel = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('وضعیت درخواست حذف'),
          content: Text('وضعیت فعلی: $status'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('بستن'),
            ),
            if (cancel)
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('لغو درخواست'),
              ),
          ],
        ),
      );
      if (shouldCancel != true || !mounted) return;
      await SupabaseAccountService.instance.cancelAccountDeletion(requestId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('درخواست حذف لغو شد.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _signOutEverywhere() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('خروج از همه دستگاه‌ها'),
        content: const Text('نشست‌های تمدیدپذیر حساب در همه دستگاه‌ها لغو می‌شوند.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('خروج از همه'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await SupabaseAuthService.instance.signOutEverywhere();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _save(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('تنظیمات', 'مدیریت ترجیحات برنامه'),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: notifications,
      activeThumbColor: gold,
      title: const Text('اعلان‌ها'),
      subtitle: const Text('تنظیم ترجیح دریافت اعلان‌ها'),
      onChanged: (v) { setState(() => notifications = v); _save('gapino_notifications', v); },
    )),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: sound,
      activeThumbColor: gold,
      title: const Text('صداها'),
      subtitle: const Text('تنظیم ترجیح صداهای برنامه'),
      onChanged: (v) { setState(() => sound = v); _save('gapino_sound', v); },
    )),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('حساب و حریم خصوصی', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.support_agent, color: gold),
        title: const Text('پشتیبانی گپینو'),
        subtitle: const Text('ثبت و پیگیری درخواست پشتیبانی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: SupportPage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.support, color: gold),
        title: const Text('صف پشتیبانی مدیران'),
        subtitle: const Text('رسیدگی به درخواست‌های کاربران با مجوز سرور'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: ModeratorSupportPage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.privacy_tip_outlined, color: gold),
        title: const Text('حریم خصوصی و شرایط استفاده'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: LegalInfoPage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.alternate_email, color: gold),
        title: const Text('تغییر ایمیل حساب'),
        subtitle: const Text('تغییر پس از تأیید ایمیل جدید نهایی می‌شود'),
        onTap: () => _requestContactChange(email: true),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.phone_android, color: gold),
        title: const Text('تغییر شماره تلفن'),
        subtitle: const Text('شماره جدید باید با کد تأیید شود'),
        onTap: () => _requestContactChange(email: false),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.delete_outline, color: gold),
        title: const Text('درخواست حذف حساب'),
        onTap: _requestAccountDeletion,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.pending_actions, color: gold),
        title: const Text('وضعیت یا لغو درخواست حذف'),
        onTap: _showDeletionStatus,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.logout, color: gold),
        title: const Text('خروج از همه دستگاه‌ها'),
        onTap: _signOutEverywhere,
      ),
    ])),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('ابزارهای بیشتر', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.campaign, color: gold),
        title: const Text('مرکز تبلیغات'),
        subtitle: const Text('مدیریت پیش‌نمایش و درخواست آگهی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdCenterPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.forum, color: gold),
        title: const Text('پیام‌ها'),
        subtitle: const Text('گفت‌وگوی محلی این نسخه'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: MessagesPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.gavel, color: gold),
        title: const Text('مرکز رسیدگی مدیران'),
        subtitle: const Text('نمایش گزارش‌ها و ثبت تصمیم با مجوز سرور'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: ModerationConsolePage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.assignment_return, color: gold),
        title: const Text('رسیدگی به بازپرداخت‌ها'),
        subtitle: const Text('بررسی و تأیید یا رد درخواست‌های مالی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: RefundModerationPage())),
          ),
        )),
      ),
    ])),
  ]);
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
    PremiumCard(child: Column(children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.manage_accounts, color: gold),
        title: const Text('ویرایش پروفایل'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: ProfileEditPage())),
        ))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.notifications_active, color: gold),
        title: const Text('اعلان‌ها'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: NotificationsPage())),
        ))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.campaign, color: gold),
        title: const Text('مرکز تبلیغات'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdCenterPage()))))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.forum, color: gold),
        title: const Text('پیام‌ها'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: MessagesPage()))))),
      ),
    ])),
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
    PremiumCard(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.logout, color: Colors.redAccent),
        title: const Text(
          'خروج امن از حساب',
          style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
        ),
        onTap: () async {
          try {
            await SupabaseAuthService.instance.signOut();
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('خروج از حساب انجام نشد. دوباره تلاش کنید.')),
              );
            }
          }
        },
      ),
    ),
    const SizedBox(height: 20),
  ]);
}


/// Keeps the application behind Supabase Auth in configured release builds.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!SupabaseBootstrap.isConfigured) {
      return const _SupabaseSetupRequiredPage();
    }

    return StreamBuilder(
      stream: SupabaseAuthService.instance.onAuthStateChange,
      builder: (context, snapshot) {
        final userId = snapshot.data?.session?.user.id ??
            SupabaseAuthService.instance.currentSession?.user.id;
        if (userId != null) {
          return HomePage(key: ValueKey<String>(userId), userId: userId);
        }
        GameScore.clearAccount();
        return const PhoneSignInPage();
      },
    );
  }
}

class _SupabaseSetupRequiredPage extends StatelessWidget {
  const _SupabaseSetupRequiredPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: PremiumCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.lock_outline, color: gold, size: 48),
                SizedBox(height: 14),
                Text(
                  'پیکربندی اتصال امن گپینو کامل نیست',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: gold,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'نسخه انتشار باید با نشانی پروژه و کلید عمومی Supabase '
                  'در زمان ساخت پیکربندی شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, height: 1.6),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class PhoneSignInPage extends StatefulWidget {
  const PhoneSignInPage({super.key});

  @override
  State<PhoneSignInPage> createState() => _PhoneSignInPageState();
}

class _PhoneSignInPageState extends State<PhoneSignInPage> {
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final codeController = TextEditingController();
  bool useEmail = false;
  bool codeSent = false;
  bool busy = false;
  String? errorMessage;
  int _resendCooldown = 0;
  Timer? _resendTimer;

  Future<void> _requestCode() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (useEmail) {
        await SupabaseAuthService.instance.requestEmailOtp(emailController.text);
      } else {
        await SupabaseAuthService.instance.requestPhoneOtp(phoneController.text);
      }
      if (!mounted) return;
      setState(() => codeSent = true);
      _startResendCooldown();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage =
            'ارسال کد انجام نشد. اطلاعات ورود و تنظیمات سرویس احراز هویت را بررسی کنید.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendCooldown = (_resendCooldown - 1).clamp(0, 60).toInt();
        if (_resendCooldown == 0) timer.cancel();
      });
    });
  }

  Future<void> _resendCode() async {
    if (busy || _resendCooldown > 0) return;
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (useEmail) {
        await SupabaseAuthService.instance.resendEmailOtp(emailController.text);
      } else {
        await SupabaseAuthService.instance.resendPhoneOtp(phoneController.text);
      }
      if (!mounted) return;
      _startResendCooldown();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'ارسال مجدد انجام نشد؛ محدودیت ارسال یا تنظیمات سرویس را بررسی کنید.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verifyCode() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (useEmail) {
        await SupabaseAuthService.instance.verifyEmailOtp(
          email: emailController.text,
          token: codeController.text,
        );
      } else {
        await SupabaseAuthService.instance.verifyPhoneOtp(
          phone: phoneController.text,
          token: codeController.text,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'کد معتبر نیست یا منقضی شده است. دوباره بررسی کنید.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'GAPINO',
                style: TextStyle(
                  color: gold,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ورود امن به حساب کاربری',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 22),
              PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!codeSent) ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('شماره تلفن'),
                            icon: Icon(Icons.phone_android),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('ایمیل'),
                            icon: Icon(Icons.email_outlined),
                          ),
                        ],
                        selected: {useEmail},
                        onSelectionChanged: busy
                            ? null
                            : (selection) => setState(() {
                                  useEmail = selection.first;
                                  errorMessage = null;
                                }),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: useEmail ? emailController : phoneController,
                        enabled: !busy,
                        keyboardType: useEmail
                            ? TextInputType.emailAddress
                            : TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: useEmail ? 'نشانی ایمیل' : 'شماره تلفن با کد کشور',
                          hintText: useEmail ? 'name@example.com' : '09123456789 یا +989123456789',
                          prefixIcon: Icon(useEmail ? Icons.email_outlined : Icons.phone_android),
                        ),
                      ),
                    ],
                    if (codeSent) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: codeController,
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          labelText: useEmail ? 'کد شش‌رقمی ارسال‌شده به ایمیل' : 'کد شش‌رقمی پیامک‌شده',
                          prefixIcon: Icon(Icons.password),
                        ),
                      ),
                    ],
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : codeSent
                              ? _verifyCode
                              : _requestCode,
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Text(codeSent ? 'تأیید و ورود' : 'دریافت کد ورود'),
                    ),
                    if (codeSent) ...[
                      TextButton(
                        onPressed: busy || _resendCooldown > 0 ? null : _resendCode,
                        child: Text(
                          _resendCooldown > 0
                              ? 'ارسال مجدد کد ($_resendCooldown)'
                              : 'ارسال مجدد کد',
                        ),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () {
                                _resendTimer?.cancel();
                                setState(() {
                                  codeSent = false;
                                  codeController.clear();
                                  errorMessage = null;
                                  _resendCooldown = 0;
                                });
                              },
                        child: Text(useEmail ? 'اصلاح نشانی ایمیل' : 'اصلاح شماره تلفن'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'کد ورود از طریق روش انتخاب‌شده و سرویس تأییدشده ارسال می‌شود.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    phoneController.dispose();
    emailController.dispose();
    _resendTimer?.cancel();
    codeController.dispose();
    super.dispose();
  }
}).hasMatch(operationKey) ||
            requestId is! String ||
            !RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(requestId)) {
          continue;
        }
        _pendingCheckoutKeys[operationKey] = requestId;
        if (orderId is String && orderId.isNotEmpty) {
          _pendingOrderIds[operationKey] = orderId;
        }
      }
    } catch (_) {
      // A damaged local cache must not prevent the Gold page from opening.
    }
  }

  Future<void> _persistPendingCheckoutState() async {
    final values = <String, dynamic>{};
    for (final entry in _pendingCheckoutKeys.entries) {
      values[entry.key] = {
        'idempotencyKey': entry.value,
        'orderId': _pendingOrderIds[entry.key],
      };
    }
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_pendingStorageKey, jsonEncode(values));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_restoreFuture.then((_) => _refreshPendingCheckoutOrders()));
      if (mounted) setState(() {});
    }
  }

  Future<void> _refreshPendingCheckoutOrders() async {
    var changed = false;
    for (final entry in Map<String, String>.from(_pendingOrderIds).entries) {
      try {
        final status = await ZarinpalCheckoutService.instance.orderStatus(entry.value);
        if (status == 'paid' || status == 'failed' ||
            status == 'cancelled' || status == 'refunded') {
          _pendingOrderIds.remove(entry.key);
          _pendingCheckoutKeys.remove(entry.key);
          changed = true;
        }
      } catch (_) {
        // Keep the idempotency key if status cannot be checked; never create
        // another order merely because the device temporarily lost connection.
      }
    }
    if (changed) {
      try {
        await _persistPendingCheckoutState();
      } catch (_) {
        // Server-side idempotency remains the final duplicate-order safeguard.
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _startGoldCheckout(String planKey) async {
    if (_startingCheckout) return;
    setState(() => _startingCheckout = true);
    try {
      await _restoreFuture;
      final userId = SupabaseAuthService.instance.currentUser?.id;
      if (userId == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('برای خرید اشتراک ابتدا وارد حساب شوید.')),
          );
        }
        return;
      }
      final operationKey = '$userId:$planKey';
      final requestId = _pendingCheckoutKeys.putIfAbsent(
        operationKey,
        SupabaseWalletService.instance.createRequestId,
      );
      // Persist before the network call so app termination cannot lose the
      // server idempotency key and accidentally create a second order.
      await _persistPendingCheckoutState();
      final checkout = await ZarinpalCheckoutService.instance.startGoldCheckout(
        planKey: planKey,
        idempotencyKey: requestId,
      );
      _pendingOrderIds[operationKey] = checkout.orderId;
      await _persistPendingCheckoutState();
      if (!mounted) return;
      final launched = await launchUrl(
        checkout.redirectUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw StateError('مرورگر برای بازکردن درگاه در دسترس نیست.');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پرداخت را در زرین‌پال تکمیل کنید؛ فعال‌سازی فقط پس از تأیید سرور انجام می‌شود.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('شروع پرداخت انجام نشد: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _startingCheckout = false);
    }
  }

  Future<void> _startCoinPackageCheckout(String packageId) async {
    if (_startingCheckout) return;
    setState(() => _startingCheckout = true);
    try {
      await _restoreFuture;
      final userId = SupabaseAuthService.instance.currentUser?.id;
      if (userId == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('برای خرید سکه ابتدا وارد حساب شوید.')),
          );
        }
        return;
      }
      final operationKey = '$userId:coin_$packageId';
      final requestId = _pendingCheckoutKeys.putIfAbsent(
        operationKey,
        SupabaseWalletService.instance.createRequestId,
      );
      await _persistPendingCheckoutState();
      final checkout = await ZarinpalCheckoutService.instance.startCoinPackageCheckout(
        coinPackageId: packageId,
        idempotencyKey: requestId,
      );
      _pendingOrderIds[operationKey] = checkout.orderId;
      await _persistPendingCheckoutState();
      if (!mounted) return;
      final launched = await launchUrl(
        checkout.redirectUrl,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) throw StateError('مرورگر برای بازکردن درگاه در دسترس نیست.');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('پرداخت بسته سکه را تکمیل کنید؛ سکه‌ها فقط پس از تأیید سرور افزوده می‌شوند.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('شروع خرید سکه انجام نشد: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _startingCheckout = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('گلد و جوایز', 'موجودی، امتیازها و فعالیت‌های تشویقی گپینو'),
    PremiumCard(
      child: FutureBuilder<int>(
        future: SupabaseWalletService.instance.balance(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.diamond, color: gold, size: 34),
              title: Text('کیف پول گلد'),
              subtitle: Text('برای مشاهده موجودی وارد حساب شوید یا اتصال را بررسی کنید.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.diamond, color: gold, size: 34),
              title: Text('دریافت موجودی کیف پول...'),
              trailing: SizedBox(
                width: 20, height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            );
          }
          return ListTile(
            leading: const Icon(Icons.diamond, color: gold, size: 34),
            title: const Text('موجودی واقعی گلد'),
            subtitle: const Text('موجودی ثبت‌شده در سرور گپینو'),
            trailing: Text(
              snapshot.data.toString(),
              style: const TextStyle(
                color: gold, fontSize: 25, fontWeight: FontWeight.w900,
              ),
            ),
          );
        },
      ),
    ),
    PremiumCard(
      child: ValueListenableBuilder<int>(
        valueListenable: GameScore.coinBalance,
        builder: (_, coins, __) => ListTile(
          leading: const Icon(Icons.sports_esports, color: Colors.white70),
          title: const Text('امتیاز محلی بازی‌ها'),
          subtitle: const Text('این امتیاز روی دستگاه ذخیره می‌شود و پول یا موجودی قابل خرید نیست.'),
          trailing: Text(
            '$coins',
            style: const TextStyle(color: Colors.white70, fontSize: 20),
          ),
        ),
      ),
    ),
    PremiumCard(
      child: FutureBuilder<Map<String, dynamic>?>(
        future: SupabaseWalletService.instance.goldSubscriptionOverview(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.workspace_premium, color: gold),
              title: Text('اشتراک طلایی'),
              subtitle: Text('وضعیت اشتراک از سرور دریافت نشد؛ دسترسی ویژه تا تأیید سرور فعال نمی‌شود.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.workspace_premium, color: gold),
              title: Text('اشتراک طلایی'),
              subtitle: Text('در حال بررسی اعتبار اشتراک از سرور...'),
              trailing: SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final subscription = snapshot.data;
          if (subscription == null) {
            return const ListTile(
              leading: Icon(Icons.workspace_premium, color: gold),
              title: Text('اشتراک طلایی'),
              subtitle: Text('برای این حساب سابقه اشتراکی ثبت نشده است.'),
            );
          }
          final active = subscription['has_active'] == true;
          final lifetime = subscription['is_lifetime'] == true;
          final end = DateTime.tryParse(subscription['ends_at']?.toString() ?? '');
          final starts = DateTime.tryParse(subscription['starts_at']?.toString() ?? '');
          final remaining = end == null ? null : end.toLocal().difference(DateTime.now()).inDays;
          final status = active
              ? (lifetime ? 'فعال • مادام‌العمر' : 'فعال')
              : (subscription['status'] == 'pending' ? 'در انتظار تأیید' : 'منقضی یا غیرفعال');
          final detail = active
              ? (lifetime
                  ? 'اعتبار اشتراک محدودیت زمانی ندارد.'
                  : end == null
                      ? 'زمان پایان اشتراک از سرور ثبت نشده است.'
                      : 'پایان اعتبار: ${end.toLocal().toString().substring(0, 16)}'
                        '${remaining != null ? ' • ${remaining < 0 ? 0 : remaining} روز باقی‌مانده' : ''}')
              : (starts != null && starts.isAfter(DateTime.now())
                  ? 'شروع اعتبار: ${starts.toLocal().toString().substring(0, 16)}'
                  : 'برای فعال‌سازی، وضعیت سفارش باید از سمت سرور تأیید شود.');
          return ListTile(
            leading: Icon(Icons.workspace_premium, color: active ? gold : Colors.white54),
            title: Text('اشتراک طلایی • $status'),
            subtitle: Text(detail),
            isThreeLine: true,
            trailing: lifetime && active
                ? const Icon(Icons.all_inclusive, color: gold)
                : null,
          );
        },
      ),
    ),
    PremiumCard(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: SupabaseWalletService.instance.activeGoldPlans(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.card_membership, color: gold),
              title: Text('طرح‌های گلد'),
              subtitle: Text('فهرست طرح‌ها از سرور در دسترس نیست.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.card_membership, color: gold),
              title: Text('طرح‌های گلد'),
              subtitle: Text('در حال دریافت فهرست طرح‌ها...'),
            );
          }
          final plans = snapshot.data!;
          if (plans.isEmpty) {
            return const ListTile(title: Text('در حال حاضر طرح فعالی ارائه نشده است.'));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('طرح‌های اشتراک گلد',
                style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 8),
              ...plans.map((plan) {
                final key = plan['plan_key']?.toString() ?? 'Gold';
                final days = (plan['duration_days'] as num?)?.toInt();
                final price = (plan['price_minor_units'] as num?)?.toInt() ?? 0;
                final currency = plan['currency_code']?.toString() ?? '';
                final label = key == 'gold_monthly' ? 'ماهانه'
                    : key == 'gold_yearly' ? 'سالانه'
                    : key == 'gold_lifetime' ? 'مادام‌العمر' : key;
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  onTap: _startingCheckout ? null : () => _startGoldCheckout(key),
                  leading: const Icon(Icons.workspace_premium, color: gold),
                  title: Text(label),
                  subtitle: Text(days == null ? 'بدون انقضای زمانی' : '$days روز اعتبار'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$price $currency',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      _startingCheckout
                          ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.open_in_browser, color: gold, size: 18),
                    ],
                  ),
                );
              }),
              const Text(
                'با انتخاب هر طرح، درخواست پرداخت از سرور ایجاد و به درگاه زرین‌پال هدایت می‌شوید. فعال‌سازی اشتراک فقط پس از تأیید سرور انجام می‌شود.',
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6),
              ),
            ],
          );
        },
      ),
    ),
    PremiumCard(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: SupabaseWalletService.instance.activeCoinPackages(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const ListTile(
              leading: Icon(Icons.monetization_on, color: gold),
              title: Text('بسته‌های سکه'),
              subtitle: Text('فهرست بسته‌ها از سرور دریافت نشد.'),
            );
          }
          if (!snapshot.hasData) {
            return const ListTile(
              leading: Icon(Icons.monetization_on, color: gold),
              title: Text('بسته‌های سکه'),
              subtitle: Text('در حال دریافت بسته‌ها...'),
              trailing: SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2)),
            );
          }
          final packages = snapshot.data!.where((item) =>
            ((item['price_irr'] as num?)?.toInt() ?? 0) >= 10000).toList();
          if (packages.isEmpty) {
            return const ListTile(
              leading: Icon(Icons.monetization_on, color: gold),
              title: Text('بسته‌های سکه'),
              subtitle: Text('در حال حاضر بسته قابل خریدی ارائه نشده است.'),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('خرید بسته سکه',
                style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 8),
              ...packages.map((item) {
                final id = item['id']?.toString() ?? '';
                final amount = (item['coin_amount'] as num?)?.toInt() ?? 0;
                final price = (item['price_irr'] as num?)?.toInt() ?? 0;
                final currency = item['currency_code']?.toString() ?? 'IRR';
                final title = item['package_key']?.toString() ?? 'بسته سکه';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: id.isNotEmpty && !_startingCheckout,
                  onTap: id.isEmpty || _startingCheckout
                      ? null : () => _startCoinPackageCheckout(id),
                  leading: const Icon(Icons.monetization_on, color: gold),
                  title: Text('$amount سکه'),
                  subtitle: Text(title),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('$price $currency',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                      const SizedBox(width: 8),
                      _startingCheckout
                          ? const SizedBox(width: 16, height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.open_in_browser, color: gold, size: 18),
                    ],
                  ),
                );
              }),
              const Text(
                'مبلغ از فهرست معتبر سرور محاسبه می‌شود؛ سکه‌ها پس از تأیید تراکنش در سرور به کیف پول افزوده می‌شوند.',
                style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.6),
              ),
            ],
          );
        },
      ),
    ),
    PremiumCard(
      child: ListTile(
        leading: const Icon(Icons.receipt_long, color: gold),
        title: const Text('تاریخچه تراکنش‌ها'),
        subtitle: const Text('گردش رسمی گلد ثبت‌شده در سرور'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: GoldTransactionsPage())),
        ))),
      ),
    ),
    PremiumCard(
      child: ListTile(
        leading: const Icon(Icons.receipt, color: gold),
        title: const Text('سفارش‌ها و بازپرداخت‌ها'),
        subtitle: const Text('پیگیری وضعیت پرداخت و ثبت درخواست بازپرداخت'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: OrderHistoryPage())),
        ))),
      ),
    ),
    PremiumCard(
      child: ListTile(
        leading: const Icon(Icons.storefront, color: gold, size: 30),
        title: const Text('فروشگاه گپینو'),
        subtitle: const Text('اقلام دیجیتال و خرید با موجودی سرور'),
        trailing: const Icon(Icons.chevron_left, color: gold),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: GoldStorePage())),
        ))),
      ),
    ),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('کسب امتیاز و جایزه', style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('با انجام بازی‌ها و پاسخ به پرسش‌های دانستنی، امتیاز جمع‌آوری کن.'),
      const SizedBox(height: 12),
      SizedBox(width: double.infinity, child: FilledButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: KnowledgePage())),
        ))),
        icon: const Icon(Icons.psychology),
        label: const Text('ورود به مسابقه‌های دانستنی'),
      )),
    ])),
  ]);
}

class OrderHistoryPage extends StatefulWidget {
  const OrderHistoryPage({super.key});

  @override
  State<OrderHistoryPage> createState() => _OrderHistoryPageState();
}

class _OrderHistoryPageState extends State<OrderHistoryPage> {
  late Future<List<Map<String, dynamic>>> _ordersFuture;
  late Future<List<Map<String, dynamic>>> _refundsFuture;

  @override
  void initState() {
    super.initState();
    _ordersFuture = SupabaseWalletService.instance.myOrders();
    _refundsFuture = SupabaseWalletService.instance.myRefundRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _ordersFuture = SupabaseWalletService.instance.myOrders();
      _refundsFuture = SupabaseWalletService.instance.myRefundRequests();
    });
    await Future.wait([_ordersFuture, _refundsFuture]);
  }

  Future<void> _requestRefund(Map<String, dynamic> order) async {
    final reasonController = TextEditingController();
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('درخواست بازپرداخت'),
          content: TextField(
            controller: reasonController,
            maxLength: 500,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'دلیل درخواست (حداقل ۳ نویسه)',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                reasonController.text.trim(),
              ),
              child: const Text('ثبت درخواست'),
            ),
          ],
        ),
      );
      if (reason == null || !mounted) return;
      if (reason.length < 3) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('دلیل درخواست باید حداقل ۳ نویسه باشد.')),
        );
        return;
      }
      final result = await SupabaseWalletService.instance.requestOrderRefund(
        orderId: order['id'].toString(),
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('درخواست بازپرداخت: ${result['status'] ?? 'requested'}'),
        ),
      );
      await _reload();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      reasonController.dispose();
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending': return 'در انتظار پرداخت';
      case 'paid': return 'پرداخت تأییدشده';
      case 'failed': return 'ناموفق';
      case 'refunded': return 'بازپرداخت‌شده';
      case 'cancelled': return 'لغوشده';
      case 'requested': return 'درخواست ثبت‌شده';
      case 'approved': return 'تأیید بازپرداخت';
      case 'processing': return 'در حال پردازش';
      case 'completed': return 'تکمیل‌شده';
      case 'rejected': return 'ردشده';
      default: return status;
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('سفارش‌ها و بازپرداخت‌ها', 'رسیدهای تأییدشده و وضعیت درخواست‌ها'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _ordersFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('تاریخچه سفارش‌ها در دسترس نیست.'));
          }
          final orders = snapshot.data ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (orders.isEmpty)
                  const PremiumCard(child: Text('هنوز سفارشی ثبت نشده است.')),
                ...orders.map((order) {
                  final status = order['status']?.toString() ?? 'unknown';
                  final amount = order['amount_irr']?.toString() ?? '—';
                  final orderId = order['id']?.toString() ?? '';
                  return PremiumCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order['order_type']?.toString() ?? 'سفارش',
                          style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text('شناسه سفارش: ${orderId.length > 8 ? orderId.substring(0, 8) : orderId}'),
                        Text('مبلغ: $amount ریال'),
                        Text('وضعیت: ${_statusLabel(status)}'),
                        if (order['payment_provider'] != null)
                          Text('درگاه: ${order['payment_provider']}'),
                        if (order['provider_reference'] != null)
                          Text('کد پیگیری پرداخت: ${order['provider_reference']}'),
                        if (order['paid_at'] != null)
                          Text('زمان تأیید پرداخت: ${order['paid_at']}'),
                        if (status == 'paid' && orderId.isNotEmpty)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton.icon(
                              onPressed: () => _requestRefund(order),
                              icon: const Icon(Icons.assignment_return, color: gold),
                              label: const Text('درخواست بازپرداخت'),
                            ),
                          ),
                      ],
                    ),
                  );
                }),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _refundsFuture,
                  builder: (context, refundSnapshot) {
                    if (refundSnapshot.connectionState == ConnectionState.waiting) {
                      return const SizedBox.shrink();
                    }
                    final refunds = refundSnapshot.data ?? const <Map<String, dynamic>>[];
                    if (refunds.isEmpty) return const SizedBox.shrink();
                    return PremiumCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('درخواست‌های بازپرداخت', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          ...refunds.map((refund) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(_statusLabel(refund['status']?.toString() ?? 'unknown')),
                            subtitle: Text(refund['reason']?.toString() ?? ''),
                            trailing: Text('${refund['refund_amount_irr'] ?? '—'} ریال'),
                          )),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    ),
  ]);
}

class GoldTransactionsPage extends StatefulWidget {
  const GoldTransactionsPage({super.key});

  @override
  State<GoldTransactionsPage> createState() => _GoldTransactionsPageState();
}

class _GoldTransactionsPageState extends State<GoldTransactionsPage> {
  late Future<List<Map<String, dynamic>>> future;

  @override
  void initState() {
    super.initState();
    future = SupabaseWalletService.instance.transactions();
  }

  void _reload() {
    setState(() => future = SupabaseWalletService.instance.transactions());
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('تراکنش‌های گلد', 'سوابق ثبت‌شده در کیف پول سرور'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(onPressed: _reload,
                child: const Text('دریافت تراکنش‌ها ناموفق بود؛ تلاش دوباره')),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return const Center(child: Text('تراکنشی برای نمایش وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final amount = (row['amount'] as num?)?.toInt() ?? 0;
                final positive = amount >= 0;
                return PremiumCard(
                  child: ListTile(
                    leading: Icon(
                      positive ? Icons.add_circle_outline : Icons.remove_circle_outline,
                      color: positive ? Colors.greenAccent : Colors.orangeAccent,
                    ),
                    title: Text(row['description']?.toString().isNotEmpty == true
                        ? row['description'].toString()
                        : row['transaction_type']?.toString() ?? 'تراکنش'),
                    subtitle: Text(row['created_at']?.toString() ?? ''),
                    trailing: Text(
                      '${positive ? '+' : ''}$amount',
                      style: TextStyle(
                        color: positive ? Colors.greenAccent : Colors.orangeAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class GoldStorePage extends StatefulWidget {
  const GoldStorePage({super.key});

  @override
  State<GoldStorePage> createState() => _GoldStorePageState();
}

class _GoldStorePageState extends State<GoldStorePage> {
  late Future<List<Map<String, dynamic>>> itemsFuture;
  bool purchasing = false;
  // Retain the same server idempotency key after an ambiguous failure while
  // this store page remains alive. Durable persistence is a separate gate.
  final Map<String, String> _pendingPurchaseRequestIds = {};

  @override
  void initState() {
    super.initState();
    itemsFuture = SupabaseWalletService.instance.activeStoreItems();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final next = SupabaseWalletService.instance.activeStoreItems();
    setState(() => itemsFuture = next);
    // Let FutureBuilder render any load error; a refresh gesture should still
    // finish cleanly and must not turn a successful purchase into a false error.
    try {
      await next;
    } catch (_) {}
  }

  Future<void> _purchase(Map<String, dynamic> item) async {
    final id = item['id']?.toString() ?? '';
    if (id.isEmpty || purchasing) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF182235),
        title: const Text('تأیید خرید'),
        content: Text(
          'آیا می‌خواهید «${item['title']}» را با ${item['price_gold']} گلد خریداری کنید؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تأیید خرید'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ownerId = SupabaseAuthService.instance.currentUser?.id;
    if (ownerId == null) return;
    final operationKey = '$ownerId:$id';
    final requestId = _pendingPurchaseRequestIds.putIfAbsent(
      operationKey, SupabaseWalletService.instance.createRequestId,
    );
    setState(() => purchasing = true);
    try {
      final result = await SupabaseWalletService.instance.purchaseStoreItem(
        id,
        requestId: requestId,
      );
      final status = result['status']?.toString();
      if (status != 'success' && status != 'already_processed') {
        throw StateError('سرور وضعیت نهایی خرید را تأیید نکرد.');
      }
      if (SupabaseAuthService.instance.currentUser?.id != ownerId) {
        throw StateError('حساب کاربری هنگام تأیید خرید تغییر کرده است.');
      }
      final isOwned = await SupabaseWalletService.instance.ownsStoreItem(
        id,
        expectedUserId: ownerId,
      );
      if (!isOwned) {
        throw StateError('مالکیت کالا در موجودی سرور تأیید نشد.');
      }
      if (SupabaseAuthService.instance.currentUser?.id != ownerId) {
        throw StateError('حساب کاربری هنگام تأیید مالکیت تغییر کرده است.');
      }
      if (_pendingPurchaseRequestIds[operationKey] == requestId) {
        _pendingPurchaseRequestIds.remove(operationKey);
      }
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('کالا با موفقیت به موجودی شما اضافه شد.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('خرید انجام نشد؛ موجودی و وضعیت کالا را بررسی کنید.')),
        );
      }
    } finally {
      if (mounted) setState(() => purchasing = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('فروشگاه گپینو', 'خرید اقلام دیجیتال با کیف پول سرور'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: itemsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(onPressed: _reload,
                child: const Text('فروشگاه بارگذاری نشد؛ تلاش دوباره')),
            );
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return const Center(child: Text('در حال حاضر کالای فعالی در فروشگاه نیست.'));
          }
          return RefreshIndicator(
            onRefresh: () async => _reload(),
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                return PremiumCard(
                  child: ListTile(
                    leading: const Icon(Icons.card_giftcard, color: gold, size: 30),
                    title: Text(item['title']?.toString() ?? 'کالای گپینو'),
                    subtitle: Text(
                      '${item['description']?.toString() ?? ''}\n${item['price_gold']} گلد',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: IconButton(
                      tooltip: 'خرید کالا',
                      onPressed: purchasing ? null : () => _purchase(item),
                      icon: const Icon(Icons.shopping_cart_checkout, color: gold),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});

  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  final displayName = TextEditingController();
  final username = TextEditingController();
  final bio = TextEditingController();
  late Future<Map<String, dynamic>> profileFuture;
  bool loaded = false;
  bool saving = false;
  bool uploadingAvatar = false;
  String? avatarUrl;
  late final String? _ownerId;
  bool discoverableByUsername = false;
  String visibility = 'public';

  @override
  void initState() {
    super.initState();
    _ownerId = SupabaseAuthService.instance.currentUser?.id;
    profileFuture = SupabaseAccountService.instance.myProfile();
    _loadAvatarPreview();
  }

  bool _isCurrentProfileAccount() =>
      mounted &&
      _ownerId != null &&
      SupabaseAuthService.instance.currentUser?.id == _ownerId;

  Future<void> _loadAvatarPreview() async {
    try {
      final profile = await profileFuture;
      if (!_isCurrentProfileAccount()) return;
      final path = profile['avatar_path']?.toString() ?? '';
      if (path.isEmpty) return;
      final url = await SupabaseMediaService.instance.createAvatarImageUrl(path);
      if (_isCurrentProfileAccount()) setState(() => avatarUrl = url);
    } catch (_) {
      // A missing avatar or denied Storage policy is shown as the fallback icon.
    }
  }

  Future<void> _pickAvatar() async {
    if (saving || uploadingAvatar || !_isCurrentProfileAccount()) return;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (picked == null || !_isCurrentProfileAccount()) return;
      final name = picked.name.toLowerCase();
      final mimeType = name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
              ? 'image/webp'
              : name.endsWith('.jpg') || name.endsWith('.jpeg')
                  ? 'image/jpeg'
                  : null;
      if (mimeType == null) {
        throw const FormatException('فقط تصاویر JPG، PNG و WebP پشتیبانی می‌شوند.');
      }
      setState(() => uploadingAvatar = true);
      final path = await SupabaseAccountService.instance.updateAvatar(
        bytes: await picked.readAsBytes(),
        mimeType: mimeType,
      );
      if (!_isCurrentProfileAccount()) return;
      final url = await SupabaseMediaService.instance.createAvatarImageUrl(path);
      if (_isCurrentProfileAccount()) {
        setState(() {
          avatarUrl = url;
          profileFuture = SupabaseAccountService.instance.myProfile();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تصویر پروفایل به‌روزرسانی شد.')),
        );
      }
    } catch (error) {
      if (_isCurrentProfileAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تغییر تصویر انجام نشد: ${error.toString().replaceFirst('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => uploadingAvatar = false);
    }
  }

  Future<void> _save() async {
    if (saving || !_isCurrentProfileAccount()) return;
    setState(() => saving = true);
    try {
      await SupabaseAccountService.instance.updateMyProfile(
        displayName: displayName.text,
        username: username.text,
        bio: bio.text,
        discoverableByUsername: discoverableByUsername,
        visibility: visibility,
      );
      if (_isCurrentProfileAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('پروفایل ذخیره شد.')),
        );
      }
    } catch (error) {
      if (_isCurrentProfileAccount()) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('ویرایش پروفایل', 'اطلاعات نمایشی حساب کاربری'),
    Expanded(
      child: FutureBuilder<Map<String, dynamic>>(
        future: profileFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(child: Text('دریافت پروفایل ناموفق بود.'));
          }
          final data = snapshot.data!;
          if (!loaded) {
            displayName.text = data['display_name']?.toString() ?? '';
            username.text = data['username']?.toString() ?? '';
            bio.text = data['bio']?.toString() ?? '';
            discoverableByUsername = data['discoverable_by_username'] == true;
            visibility = data['visibility']?.toString() == 'private' ? 'private' : 'public';
            loaded = true;
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            PremiumCard(child: Column(children: [
              CircleAvatar(
                radius: 48,
                backgroundColor: const Color(0x33D4AF37),
                backgroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl!),
                child: avatarUrl == null
                    ? const Icon(Icons.person, color: gold, size: 48)
                    : null,
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: saving || uploadingAvatar ? null : _pickAvatar,
                icon: uploadingAvatar
                    ? const SizedBox(width: 16, height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.add_a_photo),
                label: Text(uploadingAvatar ? 'در حال بارگذاری تصویر...' : 'انتخاب یا تغییر تصویر پروفایل'),
              ),
              const Text('حداکثر ۵ مگابایت؛ JPG، PNG یا WebP',
                style: TextStyle(color: Colors.white54, fontSize: 11)),
            ])),
            PremiumCard(child: Column(children: [
              TextField(
                controller: displayName,
                enabled: !saving && !uploadingAvatar,
                maxLength: 80,
                decoration: const InputDecoration(labelText: 'نام نمایشی'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: username,
                enabled: !saving && !uploadingAvatar,
                maxLength: 24,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(
                  labelText: 'نام کاربری عمومی',
                  prefixText: '@',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bio,
                enabled: !saving && !uploadingAvatar,
                maxLength: 500,
                minLines: 3,
                maxLines: 5,
                decoration: const InputDecoration(labelText: 'درباره من'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: visibility,
                decoration: const InputDecoration(labelText: 'نمایش پروفایل'),
                items: const [
                  DropdownMenuItem(value: 'public', child: Text('عمومی')),
                  DropdownMenuItem(value: 'private', child: Text('خصوصی')),
                ],
                onChanged: saving || uploadingAvatar ? null : (value) {
                  if (value != null) setState(() => visibility = value);
                },
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: discoverableByUsername,
                onChanged: saving || uploadingAvatar || visibility == 'private' ? null : (value) {
                  setState(() => discoverableByUsername = value ?? false);
                },
                title: const Text('قابل جستجو با نام کاربری'),
                subtitle: const Text('فقط در حالت پروفایل عمومی فعال است؛ دیگران می‌توانند با نام کاربری شما گفتگوی جدید شروع کنند.'),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: saving || uploadingAvatar ? null : _save,
                  child: saving
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : const Text('ذخیره تغییرات'),
                ),
              ),
            ])),
          ]);
        },
      ),
    ),
  ]);

  @override
  void dispose() {
    displayName.dispose();
    username.dispose();
    bio.dispose();
    super.dispose();
  }
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Stream<List<Map<String, dynamic>>> stream;
  final Set<String> _markingRead = <String>{};

  @override
  void initState() {
    super.initState();
    stream = SupabaseAccountService.instance.watchNotifications();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => stream = SupabaseAccountService.instance.watchNotifications());
  }

  Future<void> _markRead(String notificationId) async {
    if (notificationId.isEmpty || _markingRead.contains(notificationId)) return;
    setState(() => _markingRead.add(notificationId));
    try {
      await SupabaseAccountService.instance.markNotificationRead(notificationId);
      if (mounted) await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('علامت‌گذاری اعلان انجام نشد؛ دوباره تلاش کنید.')),
        );
      }
    } finally {
      if (mounted) setState(() => _markingRead.remove(notificationId));
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('اعلان‌ها', 'رویدادها و پیام‌های حساب کاربری'),
    Expanded(
      child: StreamBuilder<List<Map<String, dynamic>>>(
        stream: stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: TextButton(
                onPressed: _reload,
                child: const Text('دریافت اعلان‌ها ناموفق بود؛ تلاش دوباره'),
              ),
            );
          }
          final rows = snapshot.data ?? [];
          if (rows.isEmpty) {
            return RefreshIndicator(
              onRefresh: _reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(child: Text('اعلان تازه‌ای ندارید.')),
                ],
              ),
            );
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final row = rows[index];
                final read = row['read_at'] != null;
                final notificationId = row['id']?.toString() ?? '';
                final marking = _markingRead.contains(notificationId);
                return PremiumCard(
                  child: ListTile(
                    leading: Icon(
                      read ? Icons.notifications_none : Icons.notifications_active,
                      color: read ? Colors.white54 : gold,
                    ),
                    title: Text(row['title']?.toString() ?? 'اعلان گپینو'),
                    subtitle: Text(row['body']?.toString() ?? ''),
                    trailing: marking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : read
                            ? null
                            : const Icon(Icons.circle, size: 9, color: gold),
                    onTap: read || marking || notificationId.isEmpty
                        ? null
                        : () => _markRead(notificationId),
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class RefundModerationPage extends StatefulWidget {
  const RefundModerationPage({super.key});

  @override
  State<RefundModerationPage> createState() => _RefundModerationPageState();
}

class _RefundModerationPageState extends State<RefundModerationPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.listModerationRefundRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.listModerationRefundRequests();
    });
    await _future;
  }

  Future<void> _review(String id, String status) async {
    try {
      await SupabaseAccountService.instance.reviewRefundRequest(
        requestId: id,
        status: status,
      );
      if (!mounted) return;
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تصمیم بازپرداخت ثبت شد.')),
        );
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('رسیدگی به بازپرداخت', 'بررسی درخواست‌ها و ثبت تصمیم مدیریتی'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Text('دسترسی مدیران تأیید نشد یا دریافت درخواست‌ها ناموفق بود.'),
            );
          }
          final requests = snapshot.data ?? const <Map<String, dynamic>>[];
          if (requests.isEmpty) {
            return const Center(child: Text('درخواست بازپرداختی وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              itemCount: requests.length,
              itemBuilder: (context, index) {
                final request = requests[index];
                final id = request['id']?.toString() ?? '';
                final status = request['status']?.toString() ?? 'unknown';
                return PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'درخواست $id',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                      ),
                      Text('مبلغ: ${request['refund_amount_irr'] ?? '—'} ریال'),
                      Text('وضعیت: $status'),
                      Text(request['reason']?.toString() ?? ''),
                      if (status == 'requested')
                        Align(
                          alignment: Alignment.centerLeft,
                          child: PopupMenuButton<String>(
                            onSelected: (value) => _review(id, value),
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'approved', child: Text('تأیید درخواست')),
                              PopupMenuItem(value: 'rejected', child: Text('رد درخواست')),
                            ],
                            child: TextButton.icon(
                              onPressed: null,
                              icon: const Icon(Icons.fact_check, color: gold),
                              label: const Text('ثبت تصمیم'),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class ModerationConsolePage extends StatefulWidget {
  const ModerationConsolePage({super.key});

  @override
  State<ModerationConsolePage> createState() => _ModerationConsolePageState();
}

class _ModerationConsolePageState extends State<ModerationConsolePage> {
  late Future<List<Map<String, dynamic>>> _reportsFuture;

  @override
  void initState() {
    super.initState();
    _reportsFuture = SupabaseAccountService.instance.listModerationReports();
  }

  Future<void> _reload() async {
    setState(() {
      _reportsFuture = SupabaseAccountService.instance.listModerationReports();
    });
    await _reportsFuture;
  }

  Future<void> _review(String id, String status) async {
    try {
      await SupabaseAccountService.instance.reviewReport(
        reportId: id,
        status: status,
      );
      if (!mounted) return;
      await _reload();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('نتیجه رسیدگی به‌صورت امن ثبت شد.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('مرکز رسیدگی', 'گزارش‌های تخلف و تصمیم‌های مدیران مجاز'),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: SizedBox(width: double.infinity, child: OutlinedButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: AdvertisementModerationPage()),
          ),
        )),
        icon: const Icon(Icons.campaign, color: gold),
        label: const Text('بررسی آگهی‌های کسب‌وکار'),
      )),
    ),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _reportsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'دسترسی مدیران تأیید نشد یا دریافت گزارش‌ها با خطا روبه‌رو شد.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final reports = snapshot.data ?? const <Map<String, dynamic>>[];
          if (reports.isEmpty) {
            return const Center(child: Text('گزارش در انتظار رسیدگی وجود ندارد.'));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView.builder(
              itemCount: reports.length,
              itemBuilder: (context, index) {
                final report = reports[index];
                final id = report['id']?.toString() ?? '';
                final status = report['status']?.toString() ?? 'pending';
                return PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report['reason']?.toString() ?? 'گزارش',
                        style: const TextStyle(
                          color: gold,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text('نوع هدف: ${report['target_type'] ?? 'نامشخص'}'),
                      Text('وضعیت: $status'),
                      if ((report['details']?.toString() ?? '').isNotEmpty)
                        Text(report['details'].toString()),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: PopupMenuButton<String>(
                          tooltip: 'ثبت نتیجه رسیدگی',
                          onSelected: (value) => _review(id, value),
                          itemBuilder: (context) => const [
                            PopupMenuItem(
                              value: 'reviewing',
                              child: Text('در حال بررسی'),
                            ),
                            PopupMenuItem(
                              value: 'resolved',
                              child: Text('رسیدگی تکمیل شد'),
                            ),
                            PopupMenuItem(
                              value: 'rejected',
                              child: Text('رد گزارش'),
                            ),
                          ],
                          child: TextButton.icon(
                            onPressed: null,
                            icon: const Icon(Icons.fact_check, color: gold),
                            label: const Text('رسیدگی مدیر'),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    ),
  ]);
}

class SupportThreadPage extends StatefulWidget {
  const SupportThreadPage({super.key, required this.requestId, required this.subject});
  final String requestId;
  final String subject;

  @override
  State<SupportThreadPage> createState() => _SupportThreadPageState();
}

class _SupportThreadPageState extends State<SupportThreadPage> {
  late Future<List<Map<String, dynamic>>> _future;
  final TextEditingController _replyController = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.getSupportThread(widget.requestId);
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.getSupportThread(widget.requestId);
    });
    await _future;
  }

  Future<void> _sendReply() async {
    final body = _replyController.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await SupabaseAccountService.instance.replySupportRequest(
        requestId: widget.requestId,
        body: body,
      );
      _replyController.clear();
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    PageTitle('درخواست پشتیبانی', widget.subject),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('گفتگوی پشتیبانی در دسترس نیست.'));
          }
          final messages = snapshot.data ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: messages.map((message) => PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      message['is_internal'] == true ? 'یادداشت داخلی مدیر' : 'پیام',
                      style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(message['body']?.toString() ?? ''),
                  ],
                ),
              )).toList(),
            ),
          );
        },
      ),
    ),
    Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(
          child: TextField(
            controller: _replyController,
            maxLength: 3000,
            minLines: 1,
            maxLines: 4,
            decoration: const InputDecoration(hintText: 'پیام به پشتیبانی'),
          ),
        ),
        IconButton(
          onPressed: _sending ? null : _sendReply,
          icon: const Icon(Icons.send, color: gold),
        ),
      ]),
    ),
  ]);
}

class SupportPage extends StatefulWidget {
  const SupportPage({super.key});

  @override
  State<SupportPage> createState() => _SupportPageState();
}

class _SupportPageState extends State<SupportPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.listMySupportRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.listMySupportRequests();
    });
    await _future;
  }

  Future<void> _createTicket() async {
    final subjectController = TextEditingController();
    final bodyController = TextEditingController();
    var category = 'technical';
    try {
      final draft = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('درخواست جدید پشتیبانی'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: const InputDecoration(labelText: 'دسته‌بندی'),
                    items: const [
                      DropdownMenuItem(value: 'account', child: Text('حساب کاربری')),
                      DropdownMenuItem(value: 'payments', child: Text('پرداخت و فروشگاه')),
                      DropdownMenuItem(value: 'privacy', child: Text('حریم خصوصی')),
                      DropdownMenuItem(value: 'safety', child: Text('ایمنی و تخلف')),
                      DropdownMenuItem(value: 'technical', child: Text('مشکل فنی')),
                      DropdownMenuItem(value: 'other', child: Text('سایر')),
                    ],
                    onChanged: (value) {
                      if (value != null) setDialogState(() => category = value);
                    },
                  ),
                  TextField(
                    controller: subjectController,
                    maxLength: 120,
                    decoration: const InputDecoration(labelText: 'موضوع'),
                  ),
                  TextField(
                    controller: bodyController,
                    maxLength: 3000,
                    maxLines: 4,
                    decoration: const InputDecoration(labelText: 'شرح درخواست'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('انصراف'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, {
                  'category': category,
                  'subject': subjectController.text,
                  'body': bodyController.text,
                }),
                child: const Text('ثبت درخواست'),
              ),
            ],
          ),
        ),
      );
      if (draft == null || !mounted) return;
      await SupabaseAccountService.instance.createSupportRequest(
        category: draft['category'] ?? 'other',
        subject: draft['subject'] ?? '',
        body: draft['body'] ?? '',
      );
      await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      subjectController.dispose();
      bodyController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('پشتیبانی گپینو', 'ثبت درخواست و پیگیری پاسخ‌ها'),
    Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: FilledButton.icon(
          onPressed: _createTicket,
          icon: const Icon(Icons.add),
          label: const Text('درخواست جدید'),
        ),
      ),
    ),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('دریافت درخواست‌های پشتیبانی ناموفق بود.'));
          }
          final requests = snapshot.data ?? const <Map<String, dynamic>>[];
          if (requests.isEmpty) {
            return const Center(child: Text('درخواستی ثبت نشده است.'));
          }
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: requests.map((request) => PremiumCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(request['subject']?.toString() ?? 'درخواست'),
                  subtitle: Text('وضعیت: ${request['status'] ?? 'open'}'),
                  trailing: const Icon(Icons.chevron_left, color: gold),
                  onTap: () => Navigator.push(context, MaterialPageRoute(
                    builder: (_) => Scaffold(
                      backgroundColor: Colors.transparent,
                      body: SafeArea(
                        child: _GapinoRouteBackground(
                          child: SupportThreadPage(
                            requestId: request['id'].toString(),
                            subject: request['subject']?.toString() ?? 'پشتیبانی',
                          ),
                        ),
                      ),
                    ),
                  )),
                ),
              )).toList(),
            ),
          );
        },
      ),
    ),
  ]);
}

class ModeratorSupportPage extends StatefulWidget {
  const ModeratorSupportPage({super.key});

  @override
  State<ModeratorSupportPage> createState() => _ModeratorSupportPageState();
}

class _ModeratorSupportPageState extends State<ModeratorSupportPage> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = SupabaseAccountService.instance.listSupportRequests();
  }

  Future<void> _reload() async {
    setState(() {
      _future = SupabaseAccountService.instance.listSupportRequests();
    });
    await _future;
  }

  Future<void> _setStatus(String id, String status) async {
    try {
      await SupabaseAccountService.instance.updateSupportRequestStatus(
        requestId: id,
        status: status,
      );
      if (mounted) await _reload();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('پشتیبانی مدیران', 'صف درخواست‌های کاربران'),
    Expanded(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('دسترسی مدیران پشتیبانی تأیید نشد.'));
          }
          final requests = snapshot.data ?? const <Map<String, dynamic>>[];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              children: requests.map((request) {
                final id = request['id'].toString();
                final status = request['status']?.toString() ?? 'open';
                return PremiumCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(request['subject']?.toString() ?? 'درخواست',
                        style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
                      Text('دسته: ${request['category'] ?? 'other'}'),
                      Text('وضعیت: $status'),
                      Row(children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => Scaffold(
                                backgroundColor: Colors.transparent,
                                body: SafeArea(
                                  child: _GapinoRouteBackground(
                                    child: SupportThreadPage(
                                      requestId: id,
                                      subject: request['subject']?.toString() ?? 'پشتیبانی',
                                    ),
                                  ),
                                ),
                              ),
                            )),
                            child: const Text('بازکردن گفتگو'),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) => _setStatus(id, value),
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'in_progress', child: Text('در حال رسیدگی')),
                            PopupMenuItem(value: 'resolved', child: Text('حل‌شده')),
                            PopupMenuItem(value: 'closed', child: Text('بستن درخواست')),
                          ],
                          child: const Icon(Icons.more_vert, color: gold),
                        ),
                      ]),
                    ],
                  ),
                );
              }).toList(),
            ),
          );
        },
      ),
    ),
  ]);
}

class LegalInfoPage extends StatelessWidget {
  const LegalInfoPage({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 24),
    children: [
      const PageTitle('حریم خصوصی و شرایط', 'خلاصه سیاست‌ها و حقوق کاربران'),
      PremiumCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: const [
          Text('حریم خصوصی', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('گپینو برای ارائه حساب، پیام‌رسانی، گروه‌ها، محتوا، ایمنی و خدمات فروشگاه داده‌های لازم را پردازش می‌کند. دسترسی باید محدود و متناسب با هدف باشد. جزئیات کامل در سیاست حریم خصوصی منتشرشده در نسخه نهایی درج خواهد شد.'),
          SizedBox(height: 14),
          Text('شرایط استفاده', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('استفاده از گپینو برای آزار، جعل هویت، کلاهبرداری، نقض حریم خصوصی یا انتشار محتوای غیرقانونی ممنوع است. کاربران می‌توانند حساب‌ها را مسدود و تخلف‌ها را گزارش کنند.'),
          SizedBox(height: 14),
          Text('پشتیبانی و درخواست داده', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('مسیر درخواست حذف حساب و گزارش تخلف در برنامه فراهم شده است. اطلاعات تماس رسمی پشتیبانی و نسخه نهایی اسناد حقوقی پیش از انتشار عمومی باید تکمیل و تأیید شوند.'),
        ],
      )),
    ],
  );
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

  Future<void> _requestContactChange({required bool email}) async {
    final controller = TextEditingController();
    try {
      final value = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(email ? 'تغییر ایمیل حساب' : 'تغییر شماره تلفن حساب'),
          content: TextField(
            controller: controller,
            keyboardType: email ? TextInputType.emailAddress : TextInputType.phone,
            decoration: InputDecoration(
              labelText: email ? 'ایمیل جدید' : 'شماره جدید',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('انصراف'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
              child: const Text('ارسال درخواست تأیید'),
            ),
          ],
        ),
      );
      if (value == null || value.isEmpty || !mounted) return;
      if (email) {
        await SupabaseAuthService.instance.requestEmailChange(value);
      } else {
        await SupabaseAuthService.instance.requestPhoneChange(value);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            email
                ? 'درخواست تغییر ایمیل ثبت شد؛ نشانی جدید باید تأیید شود.'
                : 'درخواست تغییر شماره ثبت شد؛ شماره جدید باید تأیید شود.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<void> _requestAccountDeletion() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('درخواست حذف حساب'),
        content: const Text(
          'درخواست شما به‌صورت امن ثبت می‌شود. ثبت درخواست به معنی حذف فوری نیست؛ تکمیل حذف پس از پردازش سروری و بررسی موارد قانونی انجام می‌شود.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ثبت درخواست'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result = await SupabaseAccountService.instance.requestAccountDeletion();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('درخواست حذف ثبت شد: ${result['status'] ?? 'pending'}'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _showDeletionStatus() async {
    try {
      final request = await SupabaseAccountService.instance.myAccountDeletionRequest();
      if (!mounted) return;
      if (request == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('درخواستی برای حذف حساب ثبت نشده است.')),
        );
        return;
      }
      final requestId = request['id']?.toString() ?? '';
      final status = request['status']?.toString() ?? 'نامشخص';
      final cancel = status == 'pending' && requestId.isNotEmpty;
      final shouldCancel = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('وضعیت درخواست حذف'),
          content: Text('وضعیت فعلی: $status'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('بستن'),
            ),
            if (cancel)
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('لغو درخواست'),
              ),
          ],
        ),
      );
      if (shouldCancel != true || !mounted) return;
      await SupabaseAccountService.instance.cancelAccountDeletion(requestId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('درخواست حذف لغو شد.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _signOutEverywhere() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('خروج از همه دستگاه‌ها'),
        content: const Text('نشست‌های تمدیدپذیر حساب در همه دستگاه‌ها لغو می‌شوند.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('خروج از همه'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await SupabaseAuthService.instance.signOutEverywhere();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  Future<void> _save(String key, bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(key, value);
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('تنظیمات', 'مدیریت ترجیحات برنامه'),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: notifications,
      activeThumbColor: gold,
      title: const Text('اعلان‌ها'),
      subtitle: const Text('تنظیم ترجیح دریافت اعلان‌ها'),
      onChanged: (v) { setState(() => notifications = v); _save('gapino_notifications', v); },
    )),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: sound,
      activeThumbColor: gold,
      title: const Text('صداها'),
      subtitle: const Text('تنظیم ترجیح صداهای برنامه'),
      onChanged: (v) { setState(() => sound = v); _save('gapino_sound', v); },
    )),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('حساب و حریم خصوصی', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.support_agent, color: gold),
        title: const Text('پشتیبانی گپینو'),
        subtitle: const Text('ثبت و پیگیری درخواست پشتیبانی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: SupportPage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.support, color: gold),
        title: const Text('صف پشتیبانی مدیران'),
        subtitle: const Text('رسیدگی به درخواست‌های کاربران با مجوز سرور'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: ModeratorSupportPage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.privacy_tip_outlined, color: gold),
        title: const Text('حریم خصوصی و شرایط استفاده'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: LegalInfoPage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.alternate_email, color: gold),
        title: const Text('تغییر ایمیل حساب'),
        subtitle: const Text('تغییر پس از تأیید ایمیل جدید نهایی می‌شود'),
        onTap: () => _requestContactChange(email: true),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.phone_android, color: gold),
        title: const Text('تغییر شماره تلفن'),
        subtitle: const Text('شماره جدید باید با کد تأیید شود'),
        onTap: () => _requestContactChange(email: false),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.delete_outline, color: gold),
        title: const Text('درخواست حذف حساب'),
        onTap: _requestAccountDeletion,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.pending_actions, color: gold),
        title: const Text('وضعیت یا لغو درخواست حذف'),
        onTap: _showDeletionStatus,
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.logout, color: gold),
        title: const Text('خروج از همه دستگاه‌ها'),
        onTap: _signOutEverywhere,
      ),
    ])),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('ابزارهای بیشتر', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.campaign, color: gold),
        title: const Text('مرکز تبلیغات'),
        subtitle: const Text('مدیریت پیش‌نمایش و درخواست آگهی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdCenterPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.forum, color: gold),
        title: const Text('پیام‌ها'),
        subtitle: const Text('گفت‌وگوی محلی این نسخه'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: MessagesPage()))))),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.gavel, color: gold),
        title: const Text('مرکز رسیدگی مدیران'),
        subtitle: const Text('نمایش گزارش‌ها و ثبت تصمیم با مجوز سرور'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: ModerationConsolePage())),
          ),
        )),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.assignment_return, color: gold),
        title: const Text('رسیدگی به بازپرداخت‌ها'),
        subtitle: const Text('بررسی و تأیید یا رد درخواست‌های مالی'),
        onTap: () => Navigator.push(context, MaterialPageRoute(
          builder: (_) => const Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(child: _GapinoRouteBackground(child: RefundModerationPage())),
          ),
        )),
      ),
    ])),
  ]);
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
    PremiumCard(child: Column(children: [
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.manage_accounts, color: gold),
        title: const Text('ویرایش پروفایل'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: ProfileEditPage())),
        ))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.notifications_active, color: gold),
        title: const Text('اعلان‌ها'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(child: _GapinoRouteBackground(child: NotificationsPage())),
        ))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.campaign, color: gold),
        title: const Text('مرکز تبلیغات'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: AdCenterPage()))))),
      ),
      const Divider(color: Colors.white12),
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.forum, color: gold),
        title: const Text('پیام‌ها'),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const Scaffold(backgroundColor: Colors.transparent, body: SafeArea(child: _GapinoRouteBackground(child: MessagesPage()))))),
      ),
    ])),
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
    PremiumCard(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.logout, color: Colors.redAccent),
        title: const Text(
          'خروج امن از حساب',
          style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold),
        ),
        onTap: () async {
          try {
            await SupabaseAuthService.instance.signOut();
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('خروج از حساب انجام نشد. دوباره تلاش کنید.')),
              );
            }
          }
        },
      ),
    ),
    const SizedBox(height: 20),
  ]);
}


/// Keeps the application behind Supabase Auth in configured release builds.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!SupabaseBootstrap.isConfigured) {
      return const _SupabaseSetupRequiredPage();
    }

    return StreamBuilder(
      stream: SupabaseAuthService.instance.onAuthStateChange,
      builder: (context, snapshot) {
        final userId = snapshot.data?.session?.user.id ??
            SupabaseAuthService.instance.currentSession?.user.id;
        if (userId != null) {
          return HomePage(key: ValueKey<String>(userId), userId: userId);
        }
        GameScore.clearAccount();
        return const PhoneSignInPage();
      },
    );
  }
}

class _SupabaseSetupRequiredPage extends StatelessWidget {
  const _SupabaseSetupRequiredPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: PremiumCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.lock_outline, color: gold, size: 48),
                SizedBox(height: 14),
                Text(
                  'پیکربندی اتصال امن گپینو کامل نیست',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: gold,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'نسخه انتشار باید با نشانی پروژه و کلید عمومی Supabase '
                  'در زمان ساخت پیکربندی شود.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, height: 1.6),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class PhoneSignInPage extends StatefulWidget {
  const PhoneSignInPage({super.key});

  @override
  State<PhoneSignInPage> createState() => _PhoneSignInPageState();
}

class _PhoneSignInPageState extends State<PhoneSignInPage> {
  final phoneController = TextEditingController();
  final emailController = TextEditingController();
  final codeController = TextEditingController();
  bool useEmail = false;
  bool codeSent = false;
  bool busy = false;
  String? errorMessage;
  int _resendCooldown = 0;
  Timer? _resendTimer;

  Future<void> _requestCode() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (useEmail) {
        await SupabaseAuthService.instance.requestEmailOtp(emailController.text);
      } else {
        await SupabaseAuthService.instance.requestPhoneOtp(phoneController.text);
      }
      if (!mounted) return;
      setState(() => codeSent = true);
      _startResendCooldown();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage =
            'ارسال کد انجام نشد. اطلاعات ورود و تنظیمات سرویس احراز هویت را بررسی کنید.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void _startResendCooldown() {
    _resendTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        _resendCooldown = (_resendCooldown - 1).clamp(0, 60).toInt();
        if (_resendCooldown == 0) timer.cancel();
      });
    });
  }

  Future<void> _resendCode() async {
    if (busy || _resendCooldown > 0) return;
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (useEmail) {
        await SupabaseAuthService.instance.resendEmailOtp(emailController.text);
      } else {
        await SupabaseAuthService.instance.resendPhoneOtp(phoneController.text);
      }
      if (!mounted) return;
      _startResendCooldown();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'ارسال مجدد انجام نشد؛ محدودیت ارسال یا تنظیمات سرویس را بررسی کنید.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _verifyCode() async {
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      errorMessage = null;
    });
    try {
      if (useEmail) {
        await SupabaseAuthService.instance.verifyEmailOtp(
          email: emailController.text,
          token: codeController.text,
        );
      } else {
        await SupabaseAuthService.instance.verifyPhoneOtp(
          phone: phoneController.text,
          token: codeController.text,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'کد معتبر نیست یا منقضی شده است. دوباره بررسی کنید.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: bg,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'GAPINO',
                style: TextStyle(
                  color: gold,
                  fontSize: 34,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'ورود امن به حساب کاربری',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 22),
              PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!codeSent) ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment<bool>(
                            value: false,
                            label: Text('شماره تلفن'),
                            icon: Icon(Icons.phone_android),
                          ),
                          ButtonSegment<bool>(
                            value: true,
                            label: Text('ایمیل'),
                            icon: Icon(Icons.email_outlined),
                          ),
                        ],
                        selected: {useEmail},
                        onSelectionChanged: busy
                            ? null
                            : (selection) => setState(() {
                                  useEmail = selection.first;
                                  errorMessage = null;
                                }),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: useEmail ? emailController : phoneController,
                        enabled: !busy,
                        keyboardType: useEmail
                            ? TextInputType.emailAddress
                            : TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: useEmail ? 'نشانی ایمیل' : 'شماره تلفن با کد کشور',
                          hintText: useEmail ? 'name@example.com' : '09123456789 یا +989123456789',
                          prefixIcon: Icon(useEmail ? Icons.email_outlined : Icons.phone_android),
                        ),
                      ),
                    ],
                    if (codeSent) ...[
                      const SizedBox(height: 14),
                      TextField(
                        controller: codeController,
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        decoration: InputDecoration(
                          labelText: useEmail ? 'کد شش‌رقمی ارسال‌شده به ایمیل' : 'کد شش‌رقمی پیامک‌شده',
                          prefixIcon: Icon(Icons.password),
                        ),
                      ),
                    ],
                    if (errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.redAccent),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : codeSent
                              ? _verifyCode
                              : _requestCode,
                      child: busy
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : Text(codeSent ? 'تأیید و ورود' : 'دریافت کد ورود'),
                    ),
                    if (codeSent) ...[
                      TextButton(
                        onPressed: busy || _resendCooldown > 0 ? null : _resendCode,
                        child: Text(
                          _resendCooldown > 0
                              ? 'ارسال مجدد کد ($_resendCooldown)'
                              : 'ارسال مجدد کد',
                        ),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () {
                                _resendTimer?.cancel();
                                setState(() {
                                  codeSent = false;
                                  codeController.clear();
                                  errorMessage = null;
                                  _resendCooldown = 0;
                                });
                              },
                        child: Text(useEmail ? 'اصلاح نشانی ایمیل' : 'اصلاح شماره تلفن'),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'کد ورود از طریق روش انتخاب‌شده و سرویس تأییدشده ارسال می‌شود.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    phoneController.dispose();
    emailController.dispose();
    _resendTimer?.cancel();
    codeController.dispose();
    super.dispose();
  }
}