
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'board_games_hub.dart';
import 'presentation/gapino_hub.dart';
import 'revenue_hub.dart';
import 'chat_hub.dart';
import 'admin_center.dart';
import 'gold_hub.dart';
import 'api_service.dart';
import 'godot_game_bridge.dart';
import 'wallet_state.dart';
import 'theme/gapino_visual_system.dart';

final GlobalKey<NavigatorState> gapinoNavigatorKey =
    GlobalKey<NavigatorState>();
const MethodChannel _gapinoHostChannel = MethodChannel('gapino/godot');

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  GodotGameBridge.configureUiActions(_handleGodotUiAction);
  runApp(const GapinoApp());
}

Future<void> _handleGodotUiAction(String action) async {
  final navigator = gapinoNavigatorKey.currentState;
  Widget? destination;
  switch (action) {
    case 'messages':
      destination = const ChatHubPage();
      break;
    case 'games':
      destination = const GamesPage();
      break;
    case 'gold':
      destination = const GoldHubPage();
      break;
    case 'profile':
    case 'about':
      destination = const ProfilePage();
      break;
    case 'revenue':
      destination = const RevenueHubPage();
      break;
    case 'dashboard':
      destination = const Dashboard();
      break;
    case 'daily_challenge':
      destination = const DiscoverHubPage(initialIndex: 0);
      break;
    case 'knowledge':
      destination = const DiscoverHubPage(initialIndex: 2);
      break;
  }
  if (navigator == null || destination == null) {
    await _gapinoHostChannel.invokeMethod<void>('showHome');
    return;
  }
  try {
    await navigator.push<void>(
      MaterialPageRoute<void>(builder: (_) => destination!),
    );
  } finally {
    await _gapinoHostChannel.invokeMethod<void>('showHome');
  }
}

const gold = Color(0xFFFFD66B);
const purple = Color(0xFFE31E36);
const bg = Color(0xFF08090D);
const panel = Color(0xFF17191F);

class GapinoApp extends StatelessWidget {
  const GapinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: gapinoNavigatorKey,
      title: 'GAPINO',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFFFD66B),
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
          backgroundColor: Color(0xFF101115),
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
          selectedColor: const Color(0xFF514018),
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
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, .0016)
          ..rotateY((1 - t) * -.13)
          ..translate(0.0, (1 - t) * 22.0);
        return Opacity(
          opacity: t,
          child: Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: Transform.scale(
              scale: .965 + (.035 * t),
              child: child,
            ),
          ),
        );
      },
    );
  }
}

String dailyChallengeProgressPrefix(String? ownerId) {
  if (ownerId == null || ownerId.isEmpty) return 'gapino_challenge_guest';
  final scope = base64Url.encode(utf8.encode(ownerId)).replaceAll('=', '');
  return 'gapino_challenge_$scope';
}

DateTime previousCalendarDay(DateTime date) =>
    DateTime(date.year, date.month, date.day - 1);

class GameScore {
  static int total = 0;
  static int best = 0;
  static int played = 0;
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);
  static String? _ownerId;
  static String _storageKey = 'gapino_game_score_guest';
  static bool _initialized = false;
  static int _generation = 0;
  static Future<void> _saveQueue = Future<void>.value();
  static final List<int> _pendingScores = <int>[];

  static String _keyFor(String? ownerId) {
    if (ownerId == null || ownerId.isEmpty) return 'gapino_game_score_guest';
    final scope = base64Url.encode(utf8.encode(ownerId)).replaceAll('=', '');
    return 'gapino_game_score_$scope';
  }

  static Future<void> initialize(String? ownerId) async {
    final key = _keyFor(ownerId);
    if (_initialized && _ownerId == ownerId && _storageKey == key) return;
    final generation = ++_generation;
    if (_ownerId != ownerId) _pendingScores.clear();
    _initialized = false;
    _ownerId = ownerId;
    _storageKey = key;
    total = 0;
    best = 0;
    played = 0;
    revision.value++;
    try {
      final prefs = await SharedPreferences.getInstance();
      final loadedTotal = prefs.getInt('${key}_total') ?? 0;
      final loadedBest = prefs.getInt('${key}_best') ?? 0;
      final loadedPlayed = prefs.getInt('${key}_played') ?? 0;
      if (generation != _generation) return;
      total = loadedTotal < 0 ? 0 : loadedTotal;
      best = loadedBest < 0 ? 0 : loadedBest;
      played = loadedPlayed < 0 ? 0 : loadedPlayed;
      _initialized = true;
      revision.value++;
      if (_pendingScores.isNotEmpty) {
        final pending = List<int>.from(_pendingScores);
        _pendingScores.clear();
        for (final points in pending) {
          _apply(points);
        }
      }
    } catch (_) {
      if (generation == _generation) _initialized = true;
    }
  }

  static void _apply(int points) {
    total += points;
    played++;
    if (points > best) best = points;
    revision.value++;
    final key = _storageKey;
    final savedTotal = total;
    final savedBest = best;
    final savedPlayed = played;
    _saveQueue = _saveQueue.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('${key}_total', savedTotal);
      await prefs.setInt('${key}_best', savedBest);
      await prefs.setInt('${key}_played', savedPlayed);
    }).catchError((_) {
      // Keep the in-memory score available; a later completed game retries persistence.
    });
  }

  static void add(int points) {
    if (!_initialized) {
      _pendingScores.add(points);
      return;
    }
    _apply(points);
    // Game score is not currency. Coins are awarded only by the server wallet.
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
    WalletState.balance.addListener(_coinsChanged);
    _initializeSessionState();
  }

  Future<void> _initializeSessionState() async {
    final api = ApiService.instance;
    await api.restore();
    final user = api.currentUser;
    final ownerId = api.isLoggedIn && user != null
        ? user['id']?.toString()
        : null;
    await GameScore.initialize(ownerId);
    await WalletState.refresh();
  }

  void _coinsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WalletState.balance.removeListener(_coinsChanged);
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
        drawerEnableOpenDragGesture: true,
        drawer: _GapinoNavigationDrawer(
          selectedIndex: tab,
          onSelected: (index) => setState(() => tab = index),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 520),
            switchInCurve: Curves.easeOutQuart,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (currentChild, previousChildren) => Stack(
              alignment: Alignment.center,
              children: [
                ...previousChildren,
                if (currentChild != null) currentChild,
              ],
            ),
            transitionBuilder: (child, animation) {
              if (MediaQuery.disableAnimationsOf(context)) return child;
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutQuart,
                reverseCurve: Curves.easeInCubic,
              );
              return AnimatedBuilder(
                animation: curved,
                child: child,
                builder: (context, child) {
                  final t = curved.value;
                  final matrix = Matrix4.identity()
                    ..setEntry(3, 2, .0018)
                    ..rotateY((1 - t) * -.19)
                    ..rotateX((1 - t) * .035)
                    ..translate(0.0, (1 - t) * 30.0);
                  return Opacity(
                    opacity: t,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: matrix,
                      child: Transform.scale(
                        scale: .94 + (.06 * t),
                        child: child,
                      ),
                    ),
                  );
                },
              );
            },
            child: KeyedSubtree(
              key: ValueKey<int>(tab),
              child: tab == 0
                  ? GapinoDashboard(
                      onOpenChat: () => setState(() => tab = 1),
                      onOpenGames: () => setState(() { tab = 2; discoverIndex = 1; }),
                      onOpenChallenge: () => setState(() { tab = 2; discoverIndex = 0; }),
                    )
                  : GapinoAtmosphere(
                      palette: GapinoPalette.home,
                      child: tab == 2
                          ? DiscoverHubPage(initialIndex: discoverIndex)
                          : pages[tab],
                    ),
              ))),
              const GapinoBrandFooter(),
            ],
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

class _GapinoNavigationDrawer extends StatelessWidget {
  const _GapinoNavigationDrawer({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = <(IconData, String, String)>[
    (Icons.grid_view_rounded, 'خانه', 'صفحه اصلی گپینو'),
    (Icons.forum_rounded, 'گفتگو', 'پیام‌ها و گفتگوها'),
    (Icons.explore_rounded, 'کشف', 'چالش‌ها، بازی‌ها و دانستنی‌ها'),
    (Icons.campaign_rounded, 'آگهی‌ها', 'مرکز آگهی‌ها و خدمات'),
    (Icons.person_rounded, 'حساب من', 'پروفایل و تنظیمات حساب'),
  ];

  @override
  Widget build(BuildContext context) => Drawer(
    width: MediaQuery.sizeOf(context).width < 340
        ? MediaQuery.sizeOf(context).width * .88
        : 304,
    backgroundColor: const Color(0xFF100D12),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF211914), Color(0xFF100D12), Color(0xFF090A0E)],
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('GAPINO', style: TextStyle(
                          color: gold, fontSize: 24,
                          fontWeight: FontWeight.w900, letterSpacing: 2,
                        )),
                        SizedBox(height: 4),
                        Text('در لحظه زندگی کن', style: TextStyle(color: gold, fontSize: 11, fontWeight: FontWeight.w900, shadows: [Shadow(color: gold, blurRadius: 12), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
                        SizedBox(height: 3),
                        Text('LIVE IN THE MOMENT', style: TextStyle(color: Color(0xFFFFE6A0), fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w900, shadows: [Shadow(color: gold, blurRadius: 10), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
                        SizedBox(height: 7),
                        Text('Majid Naraghizadeh', style: TextStyle(
                          color: Color(0xFFFFD66B), fontSize: 11,
                          fontWeight: FontWeight.w800,
                        )),
                      ],
                    ),
                  ),
                  const GapinoBrandMark(size: 66, showCreator: false),
                ],
              ),
            ),
            const Divider(color: Color(0x33FFD66B), height: 1, indent: 18, endIndent: 18),
            const Padding(
              padding: EdgeInsetsDirectional.fromSTEB(22, 18, 22, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('دسترسی سریع', style: TextStyle(
                  color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w700,
                )),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final selected = selectedIndex == index;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Semantics(
                      button: true,
                      selected: selected,
                      label: item.$2,
                      child: ListTile(
                        selected: selected,
                        selectedTileColor: const Color(0x443E321B),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: selected
                              ? const BorderSide(color: Color(0x66FFD66B))
                              : BorderSide.none,
                        ),
                        leading: Icon(item.$1, color: selected ? gold : Colors.white60),
                        title: Text(item.$2, style: TextStyle(
                          color: selected ? Colors.white : Colors.white70,
                          fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                        )),
                        subtitle: Text(item.$3, style: const TextStyle(
                          color: Colors.white38, fontSize: 10,
                        )),
                        trailing: selected
                            ? const Icon(Icons.check_circle_rounded, color: gold, size: 18)
                            : const Icon(Icons.chevron_left_rounded, color: Colors.white30),
                        onTap: () {
                          Navigator.of(context).pop();
                          onSelected(index);
                        },
                      ),
                    ),
                  );
                }),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 18),
              child: Text('GAPINO • Premium Experience', style: TextStyle(
                color: Colors.white30, fontSize: 10, letterSpacing: .6,
              )),
            ),
          ],
        ),
      ),
    ),
  );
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
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(10) > 12;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(10, 0, 10, 8),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xF01B1419),
          borderRadius: BorderRadius.circular(23),
          border: Border.all(color: Colors.white.withValues(alpha: .10)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 24, offset: const Offset(0, 8))],
        ),
        child: Row(
          children: List.generate(_items.length, (index) {
            final selected = selectedIndex == index;
            final item = _items[index];
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                label: item.$2,
                child: Tooltip(
                  message: item.$2,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(17),
                    onTap: () => onSelected(index),
                    child: AnimatedContainer(
                      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 1),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(17),
                        gradient: selected ? const LinearGradient(colors: [Color(0xFF594314), Color(0xFF2A2417)]) : null,
                        border: selected ? Border.all(color: const Color(0xFFFFD66B).withValues(alpha: .42)) : null,
                      ),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(item.$1, size: 20, color: selected ? const Color(0xFFFFD66B) : Colors.white54),
                        if (!compact) ...[
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(item.$2, maxLines: 1, softWrap: false,
                              style: TextStyle(fontSize: 10, fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                                color: selected ? Colors.white : Colors.white54)),
                          ),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}


class GapinoBrandFooter extends StatelessWidget {
  const GapinoBrandFooter({super.key});

  TextStyle _raised(Color color, {double size = 10, double spacing = .6}) =>
      TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w900,
        letterSpacing: spacing, height: 1.15,
        shadows: const [
          Shadow(color: Color(0xCC000000), offset: Offset(1.5, 2.5), blurRadius: 1),
          Shadow(color: Color(0x99FFD66B), offset: Offset(-.6, -.6), blurRadius: 3),
          Shadow(color: Color(0x88000000), offset: Offset(0, 3), blurRadius: 3),
        ]);

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(8, 5, 8, 7),
    decoration: BoxDecoration(color: const Color(0xE90D0D12),
      border: Border(top: BorderSide(color: gold.withValues(alpha: .24))),
      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 10, offset: Offset(0, -3))]),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('در لحظه زندگی کن', textAlign: TextAlign.center, style: _raised(gold, size: 10)),
      const SizedBox(height: 2),
      Text('LIVE IN THE MOMENT', textAlign: TextAlign.center,
        style: _raised(const Color(0xFFFFE6A0), size: 9, spacing: 1.15)),
      const SizedBox(height: 2),
      Text('Majid Naraghizadeh', textAlign: TextAlign.center,
        style: _raised(const Color(0xFFFFD66B), size: 9, spacing: .9)),
    ]),
  );
}

class PageTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final Color? accent;

  const PageTitle(this.title, this.subtitle, {super.key, this.accent});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Container(width: 4, height: 27, decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [accent ?? gold, purple]),
          )),
          const SizedBox(width: 10),
          Expanded(child: Text(title, style: TextStyle(
            fontSize: 25, fontWeight: FontWeight.w900, color: accent ?? gold, height: 1.35,
            shadows: const [Shadow(color: Color(0xAA000000), offset: Offset(2, 3), blurRadius: 1), Shadow(color: Color(0x88FFD66B), offset: Offset(-1, -1), blurRadius: 5), Shadow(color: Color(0x66000000), offset: Offset(0, 5), blurRadius: 3)],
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
  final Color? accent;

  const PremiumCard({super.key, required this.child, this.onTap, this.accent});

  @override
  Widget build(BuildContext context) {
    final cardAccent = accent ?? gold;
    return Container(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFF24252A), Color(0xFF111216)],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ),
      borderRadius: BorderRadius.circular(23),
      border: Border.all(color: cardAccent.withValues(alpha: 0.30)),
      boxShadow: [
        BoxShadow(color: Colors.black.withValues(alpha: .30), blurRadius: 22, offset: const Offset(0, 9)),
        BoxShadow(color: cardAccent.withValues(alpha: 0.08), blurRadius: 18),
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
        Text('در لحظه زندگی کن', style: TextStyle(fontWeight: FontWeight.w900, color: gold, shadows: [Shadow(color: gold, blurRadius: 12), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
        SizedBox(height: 3),
        Text('LIVE IN THE MOMENT', style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w900, color: gold, shadows: [Shadow(color: gold, blurRadius: 10), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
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
        const SizedBox(height: 15),
        ValueListenableBuilder<int>(
          valueListenable: GameScore.revision,
          builder: (_, __, ___) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _stat('امتیاز کل', GameScore.total, Icons.stars),
              _stat('بهترین رکورد', GameScore.best, Icons.emoji_events),
              _stat('بازی‌ها', GameScore.played, Icons.gamepad),
              ValueListenableBuilder<int>(
                valueListenable: WalletState.balance,
                builder: (_, value, __) => _stat('سکه', value, Icons.monetization_on),
              ),
            ],
          ),
        ),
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
        const Padding(
          padding: EdgeInsets.fromLTRB(18, 16, 18, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('دنیای کشف گپینو', style: TextStyle(color: gold, fontSize: 23, fontWeight: FontWeight.w900)),
              SizedBox(height: 4),
              Text('یک خانه برای بازی، یادگیری و محتوای منتخب', style: TextStyle(color: Colors.white60, fontSize: 12)),
            ],
          ),
        ),
        const TabBar(
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: [
            Tab(text: 'چالش روزانه', icon: Icon(Icons.bolt_rounded)),
            Tab(text: 'بازی‌ها', icon: Icon(Icons.sports_esports_rounded)),
            Tab(text: 'دانستنی‌ها', icon: Icon(Icons.psychology_alt_rounded)),
          ],
          indicatorColor: gold,
          labelColor: gold,
          unselectedLabelColor: Colors.white54,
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
  late final String progressPrefix;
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
    progressPrefix = dailyChallengeProgressPrefix(
      ApiService.instance.currentUser?['id']?.toString(),
    );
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
        streak = (prefs.getInt('${progressPrefix}_streak') ?? 0).clamp(0, 1000000).toInt();
        if (prefs.getString('${progressPrefix}_day') == dayKey) {
          completed = true;
          savedScore = (prefs.getInt('${progressPrefix}_score') ?? 0)
              .clamp(0, 100)
              .toInt();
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
      final yesterday = previousCalendarDay(now);
      final yesterdayKey = '${yesterday.year.toString().padLeft(4, '0')}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}';
      final lastDay = prefs.getString('${progressPrefix}_day');
      final previousStreak = prefs.getInt('${progressPrefix}_streak') ?? 0;
      final nextStreak = lastDay == yesterdayKey ? previousStreak + 1 : 1;
      final daySaved = await prefs.setString('${progressPrefix}_day', dayKey);
      final scoreSaved = await prefs.setInt('${progressPrefix}_score', score);
      final streakSaved = await prefs.setInt('${progressPrefix}_streak', nextStreak);
      if (!daySaved || !scoreSaved || !streakSaved) {
        throw StateError('Daily challenge progress could not be persisted.');
      }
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
        ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (index + 1) / 5, minHeight: 7, backgroundColor: Colors.white12, color: gold)),
        const SizedBox(height: 12),
        Text('امتیاز: $score از ۱۰۰', style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
      ])),
      PremiumCard(child: Column(children: [
        Text(q.category, style: const TextStyle(color: gold)),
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
      }
    });
  }

  void next() {
    if (index + 1 >= questions.length) {
      GameScore.add(scoreOne);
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
      return GapinoAtmosphere(palette: GapinoPalette.knowledge, child: ListView(children: [
        const PageTitle('دانستنی‌ها', 'موضوع را انتخاب کن و دانش خودت را به چالش بکش', accent: Color(0xFFFF8A24)),
        PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(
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
        PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(children: [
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
        PremiumCard(accent: GapinoPalette.knowledge.accent, child: Text(
          'موضوعات قابل انتخاب: ادبیات، جغرافیا، آشپزی، تاریخ، ورزش، علوم، فناوری، روان‌شناسی، موسیقی و موضوعات عمومی و تخصصی دیگر.',
          style: const TextStyle(height: 1.8))),
      ]));
    }

    if (finished) {
      const winner = 'مسابقه به پایان رسید';
      return GamePage(
        title: 'پایان مسابقه',
        description: winner,
        child: GapinoAtmosphere(palette: GapinoPalette.knowledge, child: Column(children: [
          PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(children: [
            Text('امتیاز شما: $scoreOne'),
            const SizedBox(height: 8),
            Text(winner, style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
          ])),
          FilledButton(onPressed: () => setState(() {
            started = false; finished = false; selected = null;
          }), child: const Text('بازگشت به انتخاب موضوع')),
          OutlinedButton(onPressed: startMatch,
            child: const Text('مسابقه دوباره')),
        ])),
      );
    }

    final q = questions[index];
    return GamePage(
      title: 'مسابقه دانستنی‌ها',
      description: 'پرسش ${index + 1} از ${questions.length} | امتیاز: $scoreOne',
      child: GapinoAtmosphere(palette: GapinoPalette.knowledge, child: Column(children: [
        PremiumCard(accent: GapinoPalette.knowledge.accent, child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            Column(children: [const Text('شما'), Text('$scoreOne', style: const TextStyle(color: gold, fontSize: 22))]),
          ],
        )),
        PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(children: [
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
      ])),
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
      PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('دسته‌بندی آگهی', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: adCategories.map((category) => ChoiceChip(
          label: Text(category), selected: selectedCategory == category,
          selectedColor: purple, onSelected: (_) => setState(() => selectedCategory = category),
        )).toList()),
        const SizedBox(height: 8),
        Text('در حال ثبت آگهی در بخش «$selectedCategory» هستید.', style: const TextStyle(color: Colors.white60, fontSize: 12)),
      ])),
      PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(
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
      PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(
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
      PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(children: [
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
      if (localAds.isNotEmpty) PremiumCard(accent: GapinoPalette.knowledge.accent, child: Column(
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
      children: messages.map((m) => PremiumCard(accent: GapinoPalette.knowledge.accent, child: Text(m))).toList(),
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

  @override
  void initState() {
    super.initState();
    _account = _loadAccount();
  }

  Future<Map<String, dynamic>?> _loadAccount() async {
    final api = ApiService.instance;
    await api.restore();
    if (!api.isLoggedIn) return null;
    try {
      return await api.me();
    } catch (_) {
      return api.currentUser;
    }
  }

  Future<void> _logout() async {
    await ApiService.instance.logout();
    await GameScore.initialize(null);
    await WalletState.refresh();
    if (!mounted) return;
    setState(() => _account = _loadAccount());
  }

  void _openSignIn() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ChatHubPage()),
    ).then((_) async {
      final api = ApiService.instance;
      final user = api.currentUser;
      final ownerId = api.isLoggedIn && user != null
          ? user['id']?.toString()
          : null;
      await GameScore.initialize(ownerId);
      await WalletState.refresh();
      if (mounted) setState(() => _account = _loadAccount());
    });
  }

  Future<void> _editProfile(Map<String, dynamic> user) async {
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
        displayName: nameController.text.trim(),
        bio: bioController.text.trim(),
        avatarUrl: avatarController.text.trim(),
      );
      if (!mounted) return;
      setState(() => _account = Future.value(updated));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پروفایل با موفقیت به‌روزرسانی شد.')),
      );
    } catch (error) {
      if (!mounted) return;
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
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>?>(
    future: _account,
    builder: (context, snapshot) {
      final user = snapshot.data;
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Card(child: Padding(
            padding: EdgeInsets.all(18),
            child: Row(children: [
              SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              SizedBox(width: 12),
              Expanded(child: Text('در حال بررسی حساب کاربری...')),
            ]),
          )),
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
      final hasSecureAvatar = Uri.tryParse(avatarUrl)?.scheme == 'https' &&
          Uri.tryParse(avatarUrl)?.hasAuthority == true;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: PremiumCard(
          child: Row(children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: const Color(0xFF4A252D),
              backgroundImage: hasSecureAvatar ? NetworkImage(avatarUrl) : null,
              onBackgroundImageError: hasSecureAvatar ? (_, __) {} : null,
              child: hasSecureAvatar
                  ? null
                  : const Icon(Icons.person_rounded, color: gold, size: 27),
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
                const Text('حساب متصل', style: TextStyle(color: Colors.greenAccent, fontSize: 11)),
              ],
            )),
            IconButton(
              tooltip: 'ویرایش پروفایل',
              onPressed: () => _editProfile(user),
              icon: const Icon(Icons.edit_rounded, color: gold),
            ),
            IconButton(
              tooltip: 'خروج از حساب',
              onPressed: _logout,
              icon: const Icon(Icons.logout_rounded, color: Colors.white70),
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
  Widget build(BuildContext context) => GapinoAtmosphere(
    palette: GapinoPalette.mystery,
    child: ListView(children: [
    const SizedBox(height: 16),
    const Center(child: GapinoBrandMark(size: 104, showCreator: true)),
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
    const Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
      Text('در لحظه زندگی کن', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 13, shadows: [Shadow(color: gold, blurRadius: 12), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
      SizedBox(height: 3),
      Text('LIVE IN THE MOMENT', style: TextStyle(color: gold, letterSpacing: 1.5, fontSize: 12, fontWeight: FontWeight.w900, shadows: [Shadow(color: gold, blurRadius: 10), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
    ])),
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
    ValueListenableBuilder<int>(
      valueListenable: GameScore.revision,
      builder: (_, __, ___) => PremiumCard(child: Column(children: [
        const Text('دستاوردهای گپینو',
          style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        _row('امتیاز کل', GameScore.total.toString()),
        _row('بهترین رکورد', GameScore.best.toString()),
        _row('تعداد بازی‌ها', GameScore.played.toString()),
      ])),
    ),
    PremiumCard(child: Column(children: [
      const Text('درباره گپینو',
        style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      const Text('گپینو؛ فضایی برای بازی، یادگیری و رشد ذهنی.',
        textAlign: TextAlign.center, style: TextStyle(height: 1.8)),
      const SizedBox(height: 12),
      const Text('در لحظه زندگی کن',
        style: TextStyle(color: gold, fontWeight: FontWeight.w900, shadows: [Shadow(color: gold, blurRadius: 10), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
      const SizedBox(height: 3),
      const Text('LIVE IN THE MOMENT',
        style: TextStyle(letterSpacing: 1.5, color: gold, fontWeight: FontWeight.w900, shadows: [Shadow(color: gold, blurRadius: 10), Shadow(color: Colors.black, offset: Offset(1, 2), blurRadius: 2)])),
    ])),
    const SizedBox(height: 20),
  ]),
  );
}
