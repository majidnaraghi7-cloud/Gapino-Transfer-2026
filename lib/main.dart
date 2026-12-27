
import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'api_service.dart';
import 'features/auth_gate.dart';
import 'features/notifications_page.dart';
import 'supabase_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'games/mind_arena.dart';
import 'features/you_and_me_page.dart';
import 'features/real_room_page.dart';
import 'features/real_conversation_page.dart';
import 'widgets/gapino_visual_background.dart';

String _requireAccountOwnerId() {
  final userId = Supabase.instance.client.auth.currentUser?.id;
  if (userId == null || userId.isEmpty) {
    throw StateError('An authenticated account is required for account-owned local data.');
  }
  return userId;
}

String _accountPreferenceKeyForUser(String key, String userId) {
  if (userId.isEmpty) {
    throw StateError('An authenticated account is required for account-owned local data.');
  }
  return '${key}_${userId}';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(
    url: const String.fromEnvironment(
      'SUPABASE_URL',
      defaultValue: 'https://jibcjtvvzkixdcxzpzkm.supabase.co',
    ),
    publishableKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
      defaultValue: 'sb_publishable_6U7i_cf8mfrQci5aPQA0Yg_2M2gjU67',
    ),
    authOptions: FlutterAuthClientOptions(
      localStorage: GapinoSecureAuthStorage(),
    ),
  );
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('gapino_theme') ?? 'طلایی';
  GapinoTheme.accent.value = GapinoTheme.choices[savedTheme] ?? gold;
  GapinoMotion.enabled.value = prefs.getBool('gapino_motion_effects') ?? true;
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
  imageOpacity: 0.40,
  child: child,
);

class GapinoTheme {
  static const choices = <String, Color>{
    'طلایی': Color(0xFFD6AD55),
    'قرمز': Color(0xFFC8102E),
    'صورتی': Color(0xFFE7A0BC),
    'نارنجی': Color(0xFFE87924),
  };
  static final ValueNotifier<Color> accent = ValueNotifier<Color>(gold);
}

class GapinoPageTransitionsBuilder extends PageTransitionsBuilder {
  const GapinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (!GapinoMotion.enabled.value) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.025),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

class GapinoApp extends StatelessWidget {
  const GapinoApp({super.key, this.requireAuthentication = true});

  final bool requireAuthentication;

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
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: GapinoPageTransitionsBuilder(),
            TargetPlatform.iOS: GapinoPageTransitionsBuilder(),
            TargetPlatform.linux: GapinoPageTransitionsBuilder(),
            TargetPlatform.macOS: GapinoPageTransitionsBuilder(),
            TargetPlatform.windows: GapinoPageTransitionsBuilder(),
          },
        ),
        primaryColor: accent,
        appBarTheme: AppBarTheme(
          backgroundColor: panel.withValues(alpha: 0.88),
          foregroundColor: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: charcoal,
            overlayColor: accent.withValues(alpha: 0.14),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: accent,
            overlayColor: accent.withValues(alpha: 0.12),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: accent,
            overlayColor: accent.withValues(alpha: 0.12),
          ),
        ),
        iconButtonTheme: IconButtonThemeData(
          style: IconButton.styleFrom(
            foregroundColor: accent,
            overlayColor: accent.withValues(alpha: 0.12),
          ),
        ),
        switchTheme: SwitchThemeData(
          thumbColor: MaterialStateProperty.resolveWith((states) =>
            states.contains(MaterialState.selected) ? accent : Colors.white54),
          trackColor: MaterialStateProperty.resolveWith((states) =>
            states.contains(MaterialState.selected) ? accent.withValues(alpha: 0.38) : Colors.white12),
        ),
        progressIndicatorTheme: ProgressIndicatorThemeData(
          color: accent,
          linearTrackColor: Colors.white12,
        ),
      ),
      builder: (context, child) => Stack(
        fit: StackFit.expand,
        children: [
          if (child != null) child,
          const Positioned.fill(
            child: IgnorePointer(
              child: GapinoLightShowOverlay(),
            ),
          ),
        ],
      ),
      home: requireAuthentication
          ? const AuthGate(child: HomePage())
          : const HomePage(),
      ),
    );
  }
}

class GameCheckpoint {
  const GameCheckpoint({
    required this.played,
    required this.best,
    required this.total,
    required this.perfectRounds,
    required this.bestStreak,
    required this.correctAnswers,
    required this.totalQuestions,
  });
  final int played;
  final int best;
  final int total;
  final int perfectRounds;
  final int bestStreak;
  final int correctAnswers;
  final int totalQuestions;
  int get accuracyPercent => totalQuestions == 0 ? 0 : (correctAnswers * 100 / totalQuestions).round();
}

class GameProgress {
  const GameProgress({
    this.played = 0,
    this.best = 0,
    this.total = 0,
    this.perfectRounds = 0,
    this.bestStreak = 0,
    this.correctAnswers = 0,
    this.totalQuestions = 0,
    this.stageFiveCheckpoint,
    this.stageTenCheckpoint,
  });
  final int played;
  final int best;
  final int total;
  final int perfectRounds;
  final int bestStreak;
  final int correctAnswers;
  final int totalQuestions;
  final GameCheckpoint? stageFiveCheckpoint;
  final GameCheckpoint? stageTenCheckpoint;
}

class GameScore {
  static int total = 0;
  static int best = 0;
  static int played = 0;
  static int coins = 120;
  static bool coinsLoaded = false;
  static bool coinsLoading = false;
  static final ValueNotifier<bool> coinsLoadFailed = ValueNotifier<bool>(false);
  static final ValueNotifier<int> coinBalance = ValueNotifier<int>(120);
  static final ValueNotifier<List<String>> goldHistory = ValueNotifier<List<String>>(<String>[]);
  static final ValueNotifier<bool> goldHistoryWarning = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> purchaseRecoveryWarning = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> progressSaveWarning = ValueNotifier<bool>(false);
  static Future<void> _progressSaveQueue = Future<void>.value();
  static final ValueNotifier<Set<String>> ownedCosmetics = ValueNotifier<Set<String>>({});
  static final ValueNotifier<String?> equippedCosmetic = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> equippedFrame = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> equippedBadge = ValueNotifier<String?>(null);
  static final ValueNotifier<Set<String>> unlockedAchievementBadges = ValueNotifier<Set<String>>({});
  static final ValueNotifier<Map<String, GameProgress>> gameProgress =
      ValueNotifier<Map<String, GameProgress>>({
    'mind_room': const GameProgress(),
    'brain_arena': const GameProgress(),
  });
  static final Set<String> _purchasingCosmetics = {};
  static final Set<String> unlockedStages = {'all|1'};

  static Future<void> loadCoins() async {
    if (coinsLoading) return;
    coinsLoading = true;
    coinsLoaded = false;
    coinsLoadFailed.value = false;
    try {
      final prefs = await SharedPreferences.getInstance();
          final storedCoins = prefs.getInt('gapino_coins') ?? 120;
          final storedTotal = prefs.getInt('gapino_total_score') ?? 0;
          final storedBest = prefs.getInt('gapino_best_score') ?? 0;
          final storedPlayed = prefs.getInt('gapino_games_played') ?? 0;
          coins = storedCoins.clamp(0, 1000000000).toInt();
          total = storedTotal.clamp(0, 1000000000).toInt();
          best = storedBest.clamp(0, 1000000000).toInt();
          played = storedPlayed.clamp(0, 1000000000).toInt();
          coinBalance.value = coins;
          if (coins != storedCoins || total != storedTotal ||
              best != storedBest || played != storedPlayed) {
            final repaired = await Future.wait<bool>([
              prefs.setInt('gapino_coins', coins),
              prefs.setInt('gapino_total_score', total),
              prefs.setInt('gapino_best_score', best),
              prefs.setInt('gapino_games_played', played),
            ]);
            if (repaired.any((saved) => !saved)) {
              progressSaveWarning.value = true;
            }
          }
          final storedGoldHistory = prefs.getStringList('gapino_gold_history') ?? const <String>[];
          final validGoldHistory = storedGoldHistory.where((entry) {
            final parts = entry.split('|');
            if (parts.length < 3) return false;
            final timestamp = int.tryParse(parts[0]);
            final amount = int.tryParse(parts[1]);
            final description = parts.sublist(2).join('|').trim();
            return timestamp != null &&
                timestamp > 0 &&
                timestamp <= 8640000000000000 &&
                amount != null &&
                description.isNotEmpty &&
                description.length <= 240;
          }).take(100).toList();
          goldHistory.value = validGoldHistory;
          if (validGoldHistory.length != storedGoldHistory.length) {
            final cleaned = await prefs.setStringList('gapino_gold_history', validGoldHistory);
            goldHistoryWarning.value = !cleaned;
          } else {
            goldHistoryWarning.value = false;
          }
          unlockedStages.addAll(prefs.getStringList('gapino_unlocked_stages') ?? const []);
          final catalogIds = {
            ..._gapinoCosmetics.map((item) => item.id),
            ..._gapinoProfileStyles.map((item) => item.id),
          };
          final storedOwned = (prefs.getStringList('gapino_owned_cosmetics') ?? const <String>[]).toSet();
          final validOwned = storedOwned.intersection(catalogIds);
          ownedCosmetics.value = validOwned;
          if (validOwned.length != storedOwned.length) {
            final repaired = await prefs.setStringList('gapino_owned_cosmetics', validOwned.toList());
            if (!repaired) purchaseRecoveryWarning.value = true;
          }
          unlockedAchievementBadges.value =
              (prefs.getStringList('gapino_achievement_badges') ?? const <String>[]).toSet();
          gameProgress.value = {
            'mind_room': GameProgress(
              played: prefs.getInt('gapino_mind_room_played') ?? 0,
              best: prefs.getInt('gapino_mind_room_best') ?? 0,
              total: prefs.getInt('gapino_mind_room_total') ?? 0,
              perfectRounds: prefs.getInt('gapino_mind_room_perfect') ?? 0,
              bestStreak: prefs.getInt('gapino_mind_room_streak') ?? 0,
              correctAnswers: prefs.getInt('gapino_mind_room_correct') ?? 0,
              totalQuestions: prefs.getInt('gapino_mind_room_questions') ?? 0,
              stageFiveCheckpoint: _readCheckpoint(prefs, 'mind_room', 5),
              stageTenCheckpoint: _readCheckpoint(prefs, 'mind_room', 10),
            ),
            'brain_arena': GameProgress(
              played: prefs.getInt('gapino_brain_arena_played') ?? 0,
              best: prefs.getInt('gapino_brain_arena_best') ?? 0,
              total: prefs.getInt('gapino_brain_arena_total') ?? 0,
              perfectRounds: prefs.getInt('gapino_brain_arena_perfect') ?? 0,
              bestStreak: prefs.getInt('gapino_brain_arena_streak') ?? 0,
              correctAnswers: prefs.getInt('gapino_brain_arena_correct') ?? 0,
              totalQuestions: prefs.getInt('gapino_brain_arena_questions') ?? 0,
              stageFiveCheckpoint: _readCheckpoint(prefs, 'brain_arena', 5),
              stageTenCheckpoint: _readCheckpoint(prefs, 'brain_arena', 10),
            ),
          };
          final savedCosmetic = prefs.getString('gapino_equipped_cosmetic');
          final savedFrame = prefs.getString('gapino_equipped_frame');
          final savedBadge = prefs.getString('gapino_equipped_badge');
          final ownedIds = ownedCosmetics.value;
          equippedCosmetic.value = savedCosmetic != null &&
                  ownedIds.contains(savedCosmetic) &&
                  _gapinoCosmetics.any((item) => item.id == savedCosmetic)
              ? savedCosmetic
              : null;
          equippedFrame.value = savedFrame != null &&
                  ownedIds.contains(savedFrame) &&
                  _gapinoProfileStyles.any((item) => item.id == savedFrame && item.id.startsWith('frame_'))
              ? savedFrame
              : null;
          equippedBadge.value = savedBadge != null &&
                  ownedIds.contains(savedBadge) &&
                  _gapinoProfileStyles.any((item) => item.id == savedBadge && item.id.startsWith('badge_'))
              ? savedBadge
              : null;
          _refreshAchievementBadges();
          coinsLoaded = true;
          coinsLoadFailed.value = false;
    } catch (_) {
      coinsLoadFailed.value = true;
    } finally {
      coinsLoading = false;
    }
  }

  static GameCheckpoint? _readCheckpoint(SharedPreferences prefs, String gameId, int stage) {
    final prefix = 'gapino_${gameId}_checkpoint_${stage}';
    final playedAt = prefs.getInt('${prefix}_played');
    if (playedAt == null) return null;
    return GameCheckpoint(
      played: playedAt,
      best: prefs.getInt('${prefix}_best') ?? 0,
      total: prefs.getInt('${prefix}_total') ?? 0,
      perfectRounds: prefs.getInt('${prefix}_perfect') ?? 0,
      bestStreak: prefs.getInt('${prefix}_streak') ?? 0,
      correctAnswers: prefs.getInt('${prefix}_correct') ?? 0,
      totalQuestions: prefs.getInt('${prefix}_questions') ?? 0,
    );
  }

  static Future<void> _saveCheckpoint(
    SharedPreferences prefs,
    String gameId,
    int stage,
    GameCheckpoint checkpoint,
  ) async {
    final prefix = 'gapino_${gameId}_checkpoint_${stage}';
    await prefs.setInt('${prefix}_played', checkpoint.played);
    await prefs.setInt('${prefix}_best', checkpoint.best);
    await prefs.setInt('${prefix}_total', checkpoint.total);
    await prefs.setInt('${prefix}_perfect', checkpoint.perfectRounds);
    await prefs.setInt('${prefix}_streak', checkpoint.bestStreak);
    await prefs.setInt('${prefix}_correct', checkpoint.correctAnswers);
    await prefs.setInt('${prefix}_questions', checkpoint.totalQuestions);
  }

  static Future<bool> unlockStage(String game, int stage, int amount) async {
    // Game progression is earned by play; stages never consume coins.
    final key = '$game|$stage';
    if (unlockedStages.contains(key) || stage <= 1) return true;
    unlockedStages.add(key);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('gapino_unlocked_stages', unlockedStages.toList());
    return true;
  }

  static Future<void> _goldHistoryQueue = Future<void>.value();

  static Future<bool> _recordGoldTransaction(String description, int amount) {
    final operation = _goldHistoryQueue.then((_) async {
      try {
        final entry = '${DateTime.now().millisecondsSinceEpoch}|$amount|$description';
        final next = <String>[entry, ...goldHistory.value].take(100).toList();
        final prefs = await SharedPreferences.getInstance();
        final saved = await prefs.setStringList('gapino_gold_history', next);
        if (!saved) {
          goldHistoryWarning.value = true;
          return false;
        }
        goldHistory.value = next;
        goldHistoryWarning.value = false;
        return true;
      } catch (_) {
        goldHistoryWarning.value = true;
        return false;
      }
    });
    _goldHistoryQueue = operation.then<void>((_) {}, onError: (_) {});
    return operation;
  }

  static Future<String> purchaseCosmetic(String id, int price) async {
    if (!coinsLoaded) return 'loading';
    if (ownedCosmetics.value.contains(id)) return 'owned';
    if (_purchasingCosmetics.isNotEmpty) return 'pending';
    final catalogItems = [..._gapinoCosmetics, ..._gapinoProfileStyles];
    final catalogMatches = catalogItems.where((item) => item.id == id).toList();
    if (catalogMatches.length != 1 || catalogMatches.single.price != price) return 'error';
    if (price <= 0) return 'error';
    if (coins < price) return 'insufficient';
    _purchasingCosmetics.add(id);
    final previousCoins = coins;
    final previousOwned = {...ownedCosmetics.value};
    try {
      final prefs = await SharedPreferences.getInstance();
      final nextCoins = previousCoins - price;
      final nextOwned = {...previousOwned, id};
      final coinsSaved = await prefs.setInt('gapino_coins', nextCoins);
      if (!coinsSaved) return 'error';
      final ownedSaved = await prefs.setStringList('gapino_owned_cosmetics', nextOwned.toList());
      if (!ownedSaved) {
        final restored = await prefs.setInt('gapino_coins', previousCoins);
        if (!restored) purchaseRecoveryWarning.value = true;
        return 'error';
      }
      final historySaved = await _recordGoldTransaction('خرید آیتم: $id', -price);
      if (!historySaved) {
        final rollback = await Future.wait<bool>([
          prefs.setInt('gapino_coins', previousCoins),
          prefs.setStringList('gapino_owned_cosmetics', previousOwned.toList()),
        ]);
        if (rollback.any((saved) => !saved)) purchaseRecoveryWarning.value = true;
        return 'error';
      }
      coins = nextCoins;
      coinBalance.value = coins;
      ownedCosmetics.value = nextOwned;
      purchaseRecoveryWarning.value = false;
      return 'success';
    } catch (_) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final rollback = await Future.wait<bool>([
          prefs.setInt('gapino_coins', previousCoins),
          prefs.setStringList('gapino_owned_cosmetics', previousOwned.toList()),
        ]);
        if (rollback.any((saved) => !saved)) purchaseRecoveryWarning.value = true;
      } catch (_) {
        purchaseRecoveryWarning.value = true;
      }
      return 'error';
    } finally {
      _purchasingCosmetics.remove(id);
    }
  }

  static Future<void> equipCosmetic(String? id) async {
    if (id != null &&
        (!ownedCosmetics.value.contains(id) ||
         !_gapinoCosmetics.any((item) => item.id == id))) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = id == null
          ? await prefs.remove('gapino_equipped_cosmetic')
          : await prefs.setString('gapino_equipped_cosmetic', id);
      if (!saved) return;
      equippedCosmetic.value = id;
    } catch (_) {
      // Keep the previous in-memory selection when local persistence fails.
    }
  }

  static Future<void> equipProfileStyle(String kind, String? id) async {
    if (kind != 'frame' && kind != 'badge') return;
    if (id != null) {
      final expectedPrefix = kind == 'frame' ? 'frame_' : 'badge_';
      if (!ownedCosmetics.value.contains(id) ||
          !id.startsWith(expectedPrefix) ||
          !_gapinoProfileStyles.any((item) => item.id == id)) return;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = kind == 'frame' ? 'gapino_equipped_frame' : 'gapino_equipped_badge';
      final saved = id == null
          ? await prefs.remove(key)
          : await prefs.setString(key, id);
      if (!saved) return;
      if (kind == 'frame') {
        equippedFrame.value = id;
      } else {
        equippedBadge.value = id;
      }
    } catch (_) {
      // Keep the previous in-memory selection when local persistence fails.
    }
  }

  static void _refreshAchievementBadges() {
    final unlocked = <String>{
      if (played >= 1) 'badge_focus',
      if (best >= 100) 'badge_logic',
      if (played >= 5) 'badge_streak',
      if (total >= 500) 'badge_star',
      if ((gameProgress.value['mind_room']?.perfectRounds ?? 0) >= 3) 'badge_mind_perfect',
      if ((gameProgress.value['brain_arena']?.perfectRounds ?? 0) >= 3) 'badge_brain_perfect',
      if ((gameProgress.value['mind_room']?.bestStreak ?? 0) >= 4) 'badge_mind_streak',
      if ((gameProgress.value['brain_arena']?.bestStreak ?? 0) >= 4) 'badge_brain_streak',
    };
    final newlyOwned = {...ownedCosmetics.value, ...unlocked};
    unlockedAchievementBadges.value = unlocked;
    if (newlyOwned.length != ownedCosmetics.value.length) {
      ownedCosmetics.value = newlyOwned;
    }
  }

  static Future<void> _queueProgressSave(
    Future<void> Function(SharedPreferences) write, {
    bool clearWarningOnSuccess = false,
  }) {
    final operation = _progressSaveQueue.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await write(prefs);
        if (clearWarningOnSuccess) progressSaveWarning.value = false;
      } catch (_) {
        progressSaveWarning.value = true;
      }
    });
    _progressSaveQueue = operation.then<void>((_) {}, onError: (_) {});
    return operation;
  }

  static Future<void> _saveProgress() {
    final savedCoins = coins;
    final savedTotal = total;
    final savedBest = best;
    final savedPlayed = played;
    final savedOwned = ownedCosmetics.value.toList();
    final savedBadges = unlockedAchievementBadges.value.toList();
    return _queueProgressSave((prefs) async {
      final results = await Future.wait<bool>([
        prefs.setInt('gapino_coins', savedCoins),
        prefs.setInt('gapino_total_score', savedTotal),
        prefs.setInt('gapino_best_score', savedBest),
        prefs.setInt('gapino_games_played', savedPlayed),
        prefs.setStringList('gapino_owned_cosmetics', savedOwned),
        prefs.setStringList('gapino_achievement_badges', savedBadges),
      ]);
      if (results.any((saved) => !saved)) {
        throw Exception('one or more progress values were not saved');
      }
    }, clearWarningOnSuccess: true);
  }

  static void recordGame(String gameId, int points, {int perfectRounds = 0, int bestStreak = 0, int correctAnswers = 0, int totalQuestions = 0}) {
    if (gameId != 'mind_room' && gameId != 'brain_arena') return;
    final current = gameProgress.value[gameId] ?? const GameProgress();
    final nextPlayed = current.played + 1;
    final nextBest = max(current.best, points);
    final nextTotal = current.total + points;
    final nextPerfect = current.perfectRounds + perfectRounds;
    final nextStreak = max(current.bestStreak, bestStreak);
    final nextCorrect = current.correctAnswers + correctAnswers;
    final nextQuestions = current.totalQuestions + totalQuestions;
    GameCheckpoint? stageFive = current.stageFiveCheckpoint;
    GameCheckpoint? stageTen = current.stageTenCheckpoint;
    if (stageFive == null && current.played < 10 && nextPlayed >= 10) {
      stageFive = GameCheckpoint(
        played: nextPlayed, best: nextBest, total: nextTotal,
        perfectRounds: nextPerfect, bestStreak: nextStreak,
        correctAnswers: nextCorrect, totalQuestions: nextQuestions,
      );
    }
    if (stageTen == null && current.played < 35 && nextPlayed >= 35) {
      stageTen = GameCheckpoint(
        played: nextPlayed, best: nextBest, total: nextTotal,
        perfectRounds: nextPerfect, bestStreak: nextStreak,
        correctAnswers: nextCorrect, totalQuestions: nextQuestions,
      );
    }
    final updated = GameProgress(
      played: nextPlayed,
      best: nextBest,
      total: nextTotal,
      perfectRounds: nextPerfect,
      bestStreak: nextStreak,
      correctAnswers: nextCorrect,
      totalQuestions: nextQuestions,
      stageFiveCheckpoint: stageFive,
      stageTenCheckpoint: stageTen,
    );
    gameProgress.value = {...gameProgress.value, gameId: updated};
    _queueProgressSave((prefs) async {
      final results = await Future.wait<bool>([
        prefs.setInt('gapino_${gameId}_played', updated.played),
        prefs.setInt('gapino_${gameId}_best', updated.best),
        prefs.setInt('gapino_${gameId}_total', updated.total),
        prefs.setInt('gapino_${gameId}_perfect', updated.perfectRounds),
        prefs.setInt('gapino_${gameId}_streak', updated.bestStreak),
        prefs.setInt('gapino_${gameId}_correct', updated.correctAnswers),
        prefs.setInt('gapino_${gameId}_questions', updated.totalQuestions),
      ]);
      if (results.any((saved) => !saved)) {
        throw Exception('game progress was not saved');
      }
      if (current.stageFiveCheckpoint == null && stageFive != null) {
        await _saveCheckpoint(prefs, gameId, 5, stageFive);
      }
      if (current.stageTenCheckpoint == null && stageTen != null) {
        await _saveCheckpoint(prefs, gameId, 10, stageTen);
      }
    });
    add(points);
  }

  static void add(int points) {
    total += points;
    played++;
    if (total > best) best = total;
    final earnedCoins = max(1, points ~/ 10);
    coins += earnedCoins;
    coinBalance.value = coins;
    _recordGoldTransaction('پاداش فعالیت و بازی', earnedCoins);
    _refreshAchievementBadges();
    _saveProgress();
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
  void _coinsChanged() { if (mounted) setState(() {}); }
  @override
  void dispose() { GameScore.coinBalance.removeListener(_coinsChanged); super.dispose(); }

  final pages = const [Dashboard(), MessagesPage(), DiscoveryPage(), GoldRewardsPage(), ProfilePage()];

  void _open(Widget page, String title) {
    Navigator.pop(context);
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.1)),
            const Text('گپینو؛ یک هویت تازه', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.2)),
            const Text('Majid Naraghizadeh', style: TextStyle(color: gold, fontSize: 9, height: 1.2)),
          ],
        ),
        backgroundColor: panel,
      ),
      body: SafeArea(child: _gapinoBackdrop(page)),
    )));
  }

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('GAPINO', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.5, height: 1.05)),
            Text('گپینو؛ یک هویت تازه', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.2)),
            Text('Majid Naraghizadeh', style: TextStyle(color: gold, fontSize: 9, height: 1.2, letterSpacing: 0.2)),
          ],
        ),
        backgroundColor: panel.withValues(alpha: .92),
        actions: [
          IconButton(
            tooltip: 'اعلان‌ها',
            icon: const Icon(Icons.notifications_none_rounded, color: gold),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsPage()),
            ),
          ),
          Builder(builder: (context) => IconButton(
            tooltip: 'منوی بیشتر',
            icon: const Icon(Icons.menu_rounded, color: gold),
            onPressed: () => Scaffold.of(context).openEndDrawer(),
          )),
        ],
      ),
      endDrawer: Drawer(
        backgroundColor: const Color(0xFF171316),
        child: SafeArea(child: ListView(padding: const EdgeInsets.all(12), children: [
          const ListTile(
            leading: Icon(Icons.diamond, color: gold, size: 30),
            title: Text('GAPINO', style: TextStyle(color: gold, fontWeight: FontWeight.w900, letterSpacing: 1.5)),
            subtitle: Text('منوی خدمات و مدیریت  •  Majid Naraghizadeh', style: TextStyle(color: Colors.white60, fontSize: 10)),
          ),
          const Divider(color: Colors.white12),
          ListTile(leading: const Icon(Icons.favorite, color: gold), title: const Text('YOU & ME'),
            subtitle: const Text('استوری، کانال‌ها و پیج کاربران'),
            onTap: () => _open(const YouAndMePage(), 'YOU & ME')),
          ListTile(leading: const Icon(Icons.campaign, color: gold), title: const Text('مرکز تبلیغات'),
            onTap: () => _open(const AdCenterPage(), 'مرکز تبلیغات')),
          ListTile(leading: const Icon(Icons.admin_panel_settings, color: gold), title: const Text('مدیریت'),
            onTap: () => _open(const ManagementPage(), 'مدیریت')),
          ListTile(leading: const Icon(Icons.settings, color: gold), title: const Text('تنظیمات، امکانات و قواعد'),
            onTap: () => _open(const SettingsPage(), 'تنظیمات، امکانات و قواعد')),
        ])),
      ),
      body: SafeArea(child: GapinoVisualBackground(
        tint: tab == 3 ? const Color(0xFFD6AD55) : const Color(0xFF8B001B),
        imageOpacity: .40,
        child: pages[tab],
      )),
      bottomNavigationBar: NavigationBar(
        height: 76,
        backgroundColor: const Color(0xF2121012),
        surfaceTintColor: Colors.transparent,
        indicatorColor: Theme.of(context).colorScheme.primary.withValues(alpha: .20),
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'خانه'),
          NavigationDestination(icon: Icon(Icons.forum_outlined), selectedIcon: Icon(Icons.forum), label: 'پیام‌رسانی'),
          NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'کشف'),
          NavigationDestination(icon: Icon(Icons.workspace_premium_outlined), selectedIcon: Icon(Icons.workspace_premium), label: 'گلد'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'پروفایل'),
        ],
      ),
    ),
  );
}

void _showManagementNotice(BuildContext context, String title, String detail) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: panel,
      title: Text(title, style: const TextStyle(color: gold, fontWeight: FontWeight.bold)),
      content: Text(detail, style: const TextStyle(color: Colors.white70, height: 1.7)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('متوجه شدم'),
        ),
      ],
    ),
  );
}

class ModerationReportsPage extends StatefulWidget {
  const ModerationReportsPage({super.key});

  @override
  State<ModerationReportsPage> createState() => _ModerationReportsPageState();
}

class _ModerationReportsPageState extends State<ModerationReportsPage> {
  String _statusFilter = 'open';
  List<Map<String, dynamic>> _reports = [];
  bool _loading = false;
  bool _updating = false;
  String? _error;

  Future<void> _loadReports() async {
    if (_loading) return;
    setState(() { _loading = true; _error = null; });
    try {
      final reports = await ApiService.instance.fetchModerationReports(
        status: _statusFilter,
        limit: 100,
      );
      if (!mounted) return;
      setState(() => _reports = reports);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _reports = [];
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeStatus(Map<String, dynamic> report, String status) async {
    if (_updating) return;
    final id = report['id']?.toString() ?? '';
    if (id.isEmpty) return;
    setState(() => _updating = true);
    try {
      await ApiService.instance.updateModerationReportStatus(
        reportId: id,
        status: status,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('وضعیت گزارش ثبت شد.'),
      ));
      await _loadReports();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('ثبت وضعیت انجام نشد: ${error.toString().replaceFirst('Exception: ', '')}'),
      ));
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'reviewing': return 'در حال بررسی';
      case 'resolved': return 'رسیدگی‌شده';
      case 'dismissed': return 'ردشده';
      default: return 'باز';
    }
  }

  @override
  void initState() {
    super.initState();
    _loadReports();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ApiService.instance.currentUser?['is_admin'] == true;
    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: panel,
        title: const Text('گزارش‌ها و تخلفات'),
        actions: [
          IconButton(
            tooltip: 'بارگذاری دوباره',
            onPressed: _loading || !isAdmin ? null : _loadReports,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _gapinoBackdrop(!isAdmin
        ? const Center(child: Text(
            'دسترسی این بخش فقط برای حساب مدیر فعال است.',
            style: TextStyle(color: Colors.white70),
          ))
        : Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(children: [
                const Expanded(
                  child: Text('صف رسیدگی', style: TextStyle(
                    color: gold, fontSize: 18, fontWeight: FontWeight.w800,
                  )),
                ),
                DropdownButton<String>(
                  value: _statusFilter,
                  dropdownColor: panel,
                  style: const TextStyle(color: Colors.white),
                  items: const [
                    DropdownMenuItem(value: 'open', child: Text('باز')),
                    DropdownMenuItem(value: 'reviewing', child: Text('در حال بررسی')),
                    DropdownMenuItem(value: 'resolved', child: Text('رسیدگی‌شده')),
                    DropdownMenuItem(value: 'dismissed', child: Text('ردشده')),
                    DropdownMenuItem(value: 'all', child: Text('همه')),
                  ],
                  onChanged: _loading ? null : (value) {
                    if (value == null) return;
                    setState(() => _statusFilter = value);
                    _loadReports();
                  },
                ),
              ]),
            ),
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.orangeAccent)),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _loadReports,
                    icon: const Icon(Icons.refresh),
                    label: const Text('تلاش دوباره'),
                  ),
                ]),
              )
            else if (!_loading && _reports.isEmpty)
              const Expanded(child: Center(child: Text(
                'گزارشی در این فیلتر وجود ندارد.',
                style: TextStyle(color: Colors.white60),
              )))
            else
              Expanded(child: RefreshIndicator(
                onRefresh: _loadReports,
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: _reports.length,
                  itemBuilder: (context, index) {
                    final report = _reports[index];
                    final reason = report['reason']?.toString() ?? 'بدون توضیح';
                    final reporter = report['reporter_name']?.toString() ?? 'کاربر';
                    final target = report['target_name']?.toString();
                    final message = report['message_body']?.toString();
                    final status = report['status']?.toString() ?? 'open';
                    return PremiumCard(child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Icon(Icons.flag_outlined, color: gold, size: 19),
                          const SizedBox(width: 8),
                          Expanded(child: Text(
                            'گزارش ${index + 1}',
                            style: const TextStyle(color: gold, fontWeight: FontWeight.bold),
                          )),
                          Text(_statusLabel(status),
                            style: const TextStyle(color: Colors.white60, fontSize: 11)),
                        ]),
                        const SizedBox(height: 9),
                        Text(reason, style: const TextStyle(
                          color: Colors.white, height: 1.6, fontWeight: FontWeight.w600,
                        )),
                        const SizedBox(height: 7),
                        Text('گزارش‌دهنده: $reporter',
                          style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        if (target != null && target.isNotEmpty)
                          Text('کاربر گزارش‌شده: $target',
                            style: const TextStyle(color: Colors.white60, fontSize: 12)),
                        if (message != null && message.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.black26,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(message,
                              style: const TextStyle(color: Colors.white70, height: 1.5)),
                          ),
                        ],
                        if (status == 'open' || status == 'reviewing') ...[
                          const SizedBox(height: 10),
                          Wrap(spacing: 7, runSpacing: 4, children: [
                            OutlinedButton(
                              onPressed: _updating ? null : () => _changeStatus(report, 'reviewing'),
                              child: const Text('شروع بررسی'),
                            ),
                            TextButton(
                              onPressed: _updating ? null : () => _changeStatus(report, 'resolved'),
                              child: const Text('رسیدگی شد'),
                            ),
                            TextButton(
                              onPressed: _updating ? null : () => _changeStatus(report, 'dismissed'),
                              child: const Text('رد گزارش'),
                            ),
                          ]),
                        ],
                      ],
                    ));
                  },
                ),
              )),
          ]),
      ),
    );
  }
}

class ManagementPage extends StatelessWidget {
  const ManagementPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('مدیریت گپینو', 'مرکز یکپارچهٔ نظارت و رسیدگی'),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('ابزارهای مدیریتی', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
      ListTile(
        leading: const Icon(Icons.campaign, color: gold),
        title: const Text('بررسی تبلیغات'),
        subtitle: const Text('درخواست‌ها و وضعیت انتشار'),
        trailing: const Icon(Icons.lock_outline, color: Colors.white38, size: 18),
        onTap: () => _showManagementNotice(context, 'بررسی تبلیغات',
          'فهرست درخواست‌ها و تأیید انتشار هنوز به پنل سرور متصل نیست. پیش‌نویس‌های محلی را می‌توانید از مرکز تبلیغات مدیریت کنید.'),
      ),
      ListTile(
        leading: const Icon(Icons.flag_outlined, color: gold),
        title: const Text('گزارش‌ها و تخلفات'),
        subtitle: const Text('صف گزارش‌های آنلاین و رسیدگی مدیر'),
        trailing: const Icon(Icons.chevron_left, color: gold, size: 20),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => const ModerationReportsPage(),
        )),
      ),
      ListTile(
        leading: const Icon(Icons.groups_outlined, color: gold),
        title: const Text('مدیریت گروه‌ها و کانال‌ها'),
        trailing: const Icon(Icons.lock_outline, color: Colors.white38, size: 18),
        onTap: () => _showManagementNotice(context, 'مدیریت گروه‌ها و کانال‌ها',
          'مدیریت اعضا، نقش‌ها و وضعیت کانال‌ها پس از راه‌اندازی سرویس آنلاین و احراز دسترسی مدیر فعال می‌شود.'),
      ),
      ListTile(
        leading: const Icon(Icons.people_outline, color: gold),
        title: const Text('مدیریت کاربران و دسترسی‌ها'),
        trailing: const Icon(Icons.lock_outline, color: Colors.white38, size: 18),
        onTap: () => _showManagementNotice(context, 'مدیریت کاربران و دسترسی‌ها',
          'اطلاعات کاربران و تغییر سطح دسترسی نباید به‌صورت محلی یا نمایشی انجام شود؛ این ابزار تا اتصال امن به سرور غیرفعال است.'),
      ),
    ])),
    const Text('این ابزارها عمداً تا زمان اتصال حساب مدیر و سرویس امن سمت سرور غیرفعال‌اند؛ انتخاب هر مورد، دلیل و پیش‌نیاز آن را نشان می‌دهد.',
      textAlign: TextAlign.center, style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.6)),
  ]);
}

class FeaturesRulesPage extends StatelessWidget {
  const FeaturesRulesPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('امکانات و قواعد', 'راهنمای استفادهٔ مسئولانه از گپینو'),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('امکانات اصلی', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
      ListTile(leading: Icon(Icons.chat, color: gold), title: Text('پیام‌رسانی و گروه‌ها'), subtitle: Text('گفت‌وگوهای خصوصی و گروهی')),
      ListTile(leading: Icon(Icons.favorite, color: gold), title: Text('YOU & ME'), subtitle: Text('استوری، کانال‌ها و پیج‌های کاربران')),
      ListTile(leading: Icon(Icons.explore, color: gold), title: Text('کشف و بازی‌ها'), subtitle: Text('دانستنی‌ها، چالش‌ها و سرگرمی')),
      ListTile(leading: Icon(Icons.workspace_premium, color: gold), title: Text('گلد و جوایز')),
    ])),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
      Text('قواعد اجتماعی', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
      Text('به حریم خصوصی دیگران احترام بگذارید؛ از آزار، تهدید، جعل هویت، انتشار اطلاعات خصوصی و محتوای ناقض حقوق دیگران خودداری کنید. در صورت مشاهدهٔ تخلف، از مسیر گزارش استفاده کنید.',
        style: TextStyle(color: Colors.white70, height: 1.8)),
    ])),
  ]);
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
    padding: const EdgeInsets.fromLTRB(18, 20, 18, 13),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(mainAxisSize: MainAxisSize.min, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: Image.asset(
              'assets/gapino_launcher.png',
              width: 24,
              height: 24,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.high,
              semanticLabel: 'لوگوی رسمی گپینو',
              errorBuilder: (_, __, ___) => Icon(
                Icons.diamond_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text('GAPINO  •  PREMIUM EXPERIENCE', style: TextStyle(
            fontSize: 9, letterSpacing: 1.15, fontWeight: FontWeight.w800,
            color: Colors.white.withValues(alpha: 0.55),
          )),
        ]),
        const SizedBox(height: 4),
        const Text('Majid Naraghizadeh  •  Founder & Creator',
          style: TextStyle(color: Colors.white54, fontSize: 9, letterSpacing: 0.25)),
        const SizedBox(height: 7),
        Text(title, style: TextStyle(
          fontSize: 25, height: 1.2, fontWeight: FontWeight.w900,
          color: Theme.of(context).colorScheme.primary,
          shadows: [Shadow(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.18), blurRadius: 14)],
        )),
        const SizedBox(height: 6),
        Text(subtitle, style: TextStyle(
          color: Colors.white.withValues(alpha: 0.68), height: 1.55, fontSize: 12,
        )),
        const SizedBox(height: 9),
        const Center(child: Text('گپینو؛ یک هویت تازه',
          textAlign: TextAlign.center,
          style: TextStyle(color: gold, fontSize: 11, fontWeight: FontWeight.w700))),
      ],
    ),
  );
}

class PremiumCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;

  const PremiumCard({super.key, required this.child, this.onTap});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: GapinoMotion.enabled,
    builder: (context, motionEnabled, _) => Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xE62B1119), Color(0xE8171418), Color(0xE60D0E12)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.34),
          width: 1,
        ),
        boxShadow: [
          const BoxShadow(color: Color(0xAA000000), blurRadius: 20, offset: Offset(0, 8)),
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.09),
            blurRadius: 16,
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          splashColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
          highlightColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.07),
          enableFeedback: true,
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    ),
  );
}

class GapinoBrandMark extends StatelessWidget {
  const GapinoBrandMark({super.key, this.size = 154, this.showWordmark = true});

  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.055),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF3B101B), Color(0xFF100D12), Color(0xFF211018)],
          ),
          border: Border.all(color: gold.withValues(alpha: 0.82), width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x553D0715), blurRadius: 24, spreadRadius: 3),
            BoxShadow(color: Color(0x33D6AD55), blurRadius: 12),
          ],
        ),
        child: Image.asset(
          'assets/gapino_launcher.png',
          width: size * 0.88,
          height: size * 0.88,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          semanticLabel: 'لوگوی رسمی گپینو',
          errorBuilder: (_, __, ___) => Center(
            child: Text(
              'G',
              style: TextStyle(
                fontSize: size * 0.67,
                height: 1,
                fontWeight: FontWeight.w900,
                color: const Color(0xFFE11B3D),
              ),
            ),
          ),
        ),
      ),
      if (showWordmark) ...[
        const SizedBox(height: 9),
        const Text(
          'GAPINO',
          style: TextStyle(
            color: gold,
            fontSize: 25,
            fontWeight: FontWeight.w900,
            letterSpacing: 4,
            shadows: [Shadow(color: Color(0x88D6AD55), blurRadius: 10)],
          ),
        ),
      ],
    ],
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
            const GapinoBrandMark(size: 154),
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
                backgroundColor: Colors.transparent,
                body: SafeArea(child: _GapinoRouteBackground(child: DiscoveryPage())),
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
          PremiumCard(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
              backgroundColor: Colors.transparent,
              appBar: AppBar(title: const Text('کشف گپینو'), backgroundColor: panel),
              body: SafeArea(child: _gapinoBackdrop(const DiscoveryPage())),
            ))),
            child: Row(children: [
              const Icon(Icons.sports_esports, color: gold, size: 30),
              const SizedBox(width: 12),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('بازی‌های گپینو', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
                Text('برای ورود به اتاق ذهن و نبرد نخبگان، از بخش کشف وارد مجموعه بازی‌ها شوید.',
                  style: TextStyle(color: Colors.white70, height: 1.5)),
              ])),
              const Icon(Icons.chevron_left, color: gold),
            ]),
          ),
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
  void _open(BuildContext context, Widget page, String title) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.1)),
            const Text('گپینو؛ یک هویت تازه', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.2)),
            const Text('Majid Naraghizadeh', style: TextStyle(color: gold, fontSize: 9, height: 1.2)),
          ],
        ),
        backgroundColor: panel,
      ),
      body: SafeArea(child: _gapinoBackdrop(page)),
    )));
  }
  Widget _item(BuildContext context, IconData icon, String title, String subtitle, Widget page) =>
    PremiumCard(onTap: () => _open(context, page, title), child: Row(children: [
      Icon(icon, color: gold, size: 30), const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
        Text(subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ])),
      const Icon(Icons.chevron_left, color: gold),
    ]));
  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('کشف گپینو', 'بازی، دانستنی، چالش و تجربه‌های تازه'),
    _item(context, Icons.sports_esports, 'بازی‌های گپینو', 'ورود به مجموعه بازی‌ها و مسیر پیشرفت', const GamesPage()),
    _item(context, Icons.quiz_outlined, 'چالش روزانه و دانستنی‌ها', 'پرسش‌های موضوعی و مسابقه‌های دانشی', const KnowledgePage()),
    _item(context, Icons.favorite, 'YOU & ME', 'استوری، پیج کاربران، کانال‌ها و دنبال‌کردن', const YouAndMePage()),
    _item(context, Icons.rule, 'امکانات و قواعد', 'آشنایی با قابلیت‌ها و قوانین استفاده', const FeaturesRulesPage()),
    const SizedBox(height: 16),
  ]);
}

const _gameMilestones = <int>[0, 1, 3, 5, 10, 15, 20, 25, 30, 35, 40];
const _gameMilestoneNames = <String>[
  'تازه‌وارد', 'آغازگر', 'پیگیر', 'ماهر', 'استاد',
  'راهبردگر', 'تحلیلگر', 'استاد بزرگ', 'فرمانده ذهن', 'اسطوره',
];

int _gameStage(int completedRounds) {
  var stage = 0;
  for (var i = 1; i < _gameMilestones.length; i++) {
    if (completedRounds >= _gameMilestones[i]) stage = i;
  }
  if (completedRounds >= _gameMilestones.last) {
    stage += (completedRounds - _gameMilestones.last) ~/ 5;
  }
  return stage;
}

Widget _gameProgressRow(String title, GameProgress progress) {
  final stage = _gameStage(progress.played);
  final endless = stage >= _gameMilestoneNames.length;
  final currentTarget = endless
      ? _gameMilestones.last + (stage - _gameMilestoneNames.length) * 5
      : _gameMilestones[stage];
  final nextTarget = endless ? currentTarget + 5 : _gameMilestones[stage + 1];
  final progressValue = ((progress.played - currentTarget) / (nextTarget - currentTarget))
      .clamp(0.0, 1.0).toDouble();
  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [
      Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold))),
      Text('مرحله ${stage + 1}: ${endless ? 'مسیر بی‌پایان' : _gameMilestoneNames[stage]}',
        style: const TextStyle(color: gold, fontSize: 12, fontWeight: FontWeight.bold)),
    ]),
    const SizedBox(height: 9),
    ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: progressValue,
        minHeight: 7,
        backgroundColor: Colors.white12,
        color: gold,
      ),
    ),
    const SizedBox(height: 7),
    Row(children: [
      Expanded(child: Text(
        '${progress.played} از ${nextTarget} دور برای مرحلهٔ بعد',
        style: const TextStyle(color: Colors.white60, fontSize: 11),
      )),
      Text('رکورد: ${progress.best}  •  کل: ${progress.total}',
        style: const TextStyle(color: Colors.white70, fontSize: 11)),
    ]),
    const SizedBox(height: 5),
    Text('دقت تجمعی: ${progress.totalQuestions == 0 ? '—' : '${(progress.correctAnswers * 100 / progress.totalQuestions).round()}٪'}  •  پاسخ درست: ${progress.correctAnswers}/${progress.totalQuestions}',
      style: const TextStyle(color: Colors.white54, fontSize: 11)),
    const SizedBox(height: 3),
    Text('ایستگاه ۵: ${progress.stageFiveCheckpoint == null ? 'در مسیر' : 'ثبت شد'}  •  ایستگاه ۱۰: ${progress.stageTenCheckpoint == null ? 'در مسیر' : 'ثبت شد'}',
      style: const TextStyle(color: Colors.white54, fontSize: 11)),
    if (progress.stageFiveCheckpoint != null) Text(
      'گزارش ایستگاه ۵: ${progress.stageFiveCheckpoint!.played} دور • ${progress.stageFiveCheckpoint!.total} امتیاز • دقت ${progress.stageFiveCheckpoint!.accuracyPercent}٪',
      style: const TextStyle(color: Colors.white54, fontSize: 11)),
    if (progress.stageTenCheckpoint != null) Text(
      'گزارش ایستگاه ۱۰: ${progress.stageTenCheckpoint!.played} دور • ${progress.stageTenCheckpoint!.total} امتیاز • دقت ${progress.stageTenCheckpoint!.accuracyPercent}٪',
      style: const TextStyle(color: Colors.white54, fontSize: 11)),
    const SizedBox(height: 3),
    Text('دور بی‌نقص: ${progress.perfectRounds}  •  بهترین پاسخ پیاپی: ${progress.bestStreak}',
      style: const TextStyle(color: Colors.white54, fontSize: 11)),
  ]);
}

class _GameAchievement {
  const _GameAchievement(this.id, this.title, this.description, this.gameId, this.target, this.usePerfectRounds, this.icon);
  final String id, title, description, gameId;
  final int target;
  final bool usePerfectRounds;
  final IconData icon;
}
const _gameAchievements = <_GameAchievement>[
  _GameAchievement('badge_mind_perfect', 'استاد اتاق ذهن', 'سه دور بی‌نقص در اتاق ذهن', 'mind_room', 3, true, Icons.psychology),
  _GameAchievement('badge_brain_perfect', 'قهرمان نبرد', 'سه دور بی‌نقص در نبرد نخبگان', 'brain_arena', 3, true, Icons.emoji_events),
  _GameAchievement('badge_mind_streak', 'زنجیرهٔ ذهن', 'چهار پاسخ صحیح پیاپی در اتاق ذهن', 'mind_room', 4, false, Icons.bolt),
  _GameAchievement('badge_brain_streak', 'زنجیرهٔ نخبگان', 'چهار پاسخ صحیح پیاپی در نبرد نخبگان', 'brain_arena', 4, false, Icons.flash_on),
];

class AchievementsPage extends StatelessWidget {
  const AchievementsPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('مرکز دستاوردها', 'شرایط دریافت نشان‌ها و میزان پیشرفتت'),
    PremiumCard(child: ValueListenableBuilder<Set<String>>(
      valueListenable: GameScore.unlockedAchievementBadges,
      builder: (context, unlocked, _) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('نشان‌های قابل‌کسب', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 18)),
        const SizedBox(height: 6),
        const Text('نشان‌ها با فعالیت واقعی آزاد می‌شوند؛ خرید گلد یا پرداخت هزینه برای دریافت آن‌ها لازم نیست.', style: TextStyle(color: Colors.white60, height: 1.6, fontSize: 12)),
        const SizedBox(height: 12),
        ..._gapinoProfileStyles.where((item) => item.id.startsWith('badge_')).map((item) {
          final earned = unlocked.contains(item.id);
          final current = item.id == 'badge_focus' || item.id == 'badge_streak'
              ? GameScore.played
              : item.id == 'badge_logic' ? GameScore.best : GameScore.total;
          final target = item.id == 'badge_focus' ? 1 : item.id == 'badge_logic' ? 100 : item.id == 'badge_streak' ? 5 : 500;
          final value = (current / target).clamp(0.0, 1.0).toDouble();
          final progressText = item.id == 'badge_focus' ? '$current از ۱ بازی'
              : item.id == 'badge_logic' ? '$current از ۱۰۰ امتیاز'
              : item.id == 'badge_streak' ? '$current از ۵ بازی' : '$current از ۵۰۰ امتیاز';
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 19, backgroundColor: earned ? gold.withValues(alpha: 0.18) : Colors.white10,
                  child: Icon(item.icon, color: earned ? gold : Colors.white38, size: 20)),
                const SizedBox(width: 11),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, style: TextStyle(fontWeight: FontWeight.bold, color: earned ? Colors.white : Colors.white70)),
                  Text(_achievementRequirement(item.id), style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ])),
                Icon(earned ? Icons.verified : Icons.lock_outline, color: earned ? gold : Colors.white38),
              ]),
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
                value: earned ? 1 : value, minHeight: 6, backgroundColor: Colors.white12,
                color: earned ? gold : Theme.of(context).colorScheme.primary)),
              const SizedBox(height: 4),
              Text(earned ? 'دریافت‌شده' : progressText, style: const TextStyle(color: Colors.white54, fontSize: 10)),
            ]),
          );
        }),
        ..._gameAchievements.map((item) {
          final progress = GameScore.gameProgress.value[item.gameId] ?? const GameProgress();
          final current = item.usePerfectRounds ? progress.perfectRounds : progress.bestStreak;
          final earned = unlocked.contains(item.id);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                CircleAvatar(radius: 19, backgroundColor: earned ? gold.withValues(alpha: 0.18) : Colors.white10,
                  child: Icon(item.icon, color: earned ? gold : Colors.white38, size: 20)),
                const SizedBox(width: 11),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, style: TextStyle(fontWeight: FontWeight.bold, color: earned ? Colors.white : Colors.white70)),
                  Text(item.description, style: const TextStyle(color: Colors.white54, fontSize: 11)),
                ])),
                Icon(earned ? Icons.verified : Icons.lock_outline, color: earned ? gold : Colors.white38),
              ]),
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
                value: earned ? 1 : (current / item.target).clamp(0.0, 1.0).toDouble(),
                minHeight: 6, backgroundColor: Colors.white12,
                color: earned ? gold : Theme.of(context).colorScheme.primary)),
              const SizedBox(height: 4),
              Text(earned ? 'دریافت‌شده' : '$current از ${item.target}',
                style: const TextStyle(color: Colors.white54, fontSize: 10)),
            ]),
          );
        }),
      ]),
    )),
    PremiumCard(child: ValueListenableBuilder<Map<String, GameProgress>>(
      valueListenable: GameScore.gameProgress,
      builder: (context, progress, _) {
        final mind = progress['mind_room'] ?? const GameProgress();
        final brain = progress['brain_arena'] ?? const GameProgress();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('رکوردهای مستقل بازی‌ها', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 10),
          _gameProgressRow('اتاق ذهن', mind),
          const Divider(color: Colors.white12, height: 20),
          _gameProgressRow('نبرد نخبگان', brain),
        ]);
      },
    )),
  ]);
}

class GamesPage extends StatelessWidget {
  const GamesPage({super.key});
  void _open(BuildContext context, Widget page, String title) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.1)),
            const Text('گپینو؛ یک هویت تازه', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.2)),
            const Text('Majid Naraghizadeh', style: TextStyle(color: gold, fontSize: 9, height: 1.2)),
          ],
        ),
        backgroundColor: panel.withValues(alpha: 0.88),
      ),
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
    PremiumCard(child: ValueListenableBuilder<Map<String, GameProgress>>(
      valueListenable: GameScore.gameProgress,
      builder: (context, progress, _) {
        final mind = progress['mind_room'] ?? const GameProgress();
        final brain = progress['brain_arena'] ?? const GameProgress();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('مسیر مرحله‌ای پیشرفت بازی‌ها', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 17)),
          const SizedBox(height: 5),
          const Text('مرحله‌ها با تکمیل دورهای رایگان باز می‌شوند؛ هیچ گلد یا پرداختی برای پیشرفت لازم نیست.',
            style: TextStyle(color: Colors.white60, height: 1.5, fontSize: 12)),
          const SizedBox(height: 12),
          _gameProgressRow('اتاق ذهن', mind),
          const Divider(color: Colors.white12, height: 18),
          _gameProgressRow('نبرد نخبگان', brain),
        ]);
      },
    )),
    PremiumCard(onTap: () => _open(context, const AchievementsPage(), 'مرکز دستاوردها'),
      child: const Row(children: [
        Icon(Icons.workspace_premium, color: gold, size: 32),
        SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('مرکز دستاوردها', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 17)),
          SizedBox(height: 4),
          Text('شرایط دریافت نشان‌ها، نوار پیشرفت و رکوردهای مستقل دو بازی', style: TextStyle(color: Colors.white70, height: 1.5, fontSize: 12)),
        ])),
        Icon(Icons.arrow_forward_ios, color: gold, size: 16),
      ])),
    PremiumCard(onTap: () => _open(context, MindRoomPage(stage: _gameStage(GameScore.gameProgress.value['mind_room']?.played ?? 0) + 1, onScore: (score, perfect, streak, correct, questions) => GameScore.recordGame('mind_room', score, perfectRounds: perfect, bestStreak: streak, correctAnswers: correct, totalQuestions: questions)), 'اتاق ذهن'),
      child: const Row(children: [
        Icon(Icons.lightbulb_outline, color: gold, size: 36), SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('اتاق ذهن | Mind Room', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 18)),
          SizedBox(height: 5), Text('معماهای منطق، الگو، استدلال و توجه؛ با توضیح پاسخ‌ها.', style: TextStyle(color: Colors.white70, height: 1.5)),
          SizedBox(height: 5), Text('تک‌نفره • ۸ پرسش اختصاصی در هر مرحله', style: TextStyle(color: Colors.white54, fontSize: 12)),
        ])), Icon(Icons.arrow_forward_ios, color: gold, size: 16),
      ])),
    PremiumCard(onTap: () => _open(context, BrainArenaPage(stage: _gameStage(GameScore.gameProgress.value['brain_arena']?.played ?? 0) + 1, onScore: (score, perfect, streak, correct, questions) => GameScore.recordGame('brain_arena', score, perfectRounds: perfect, bestStreak: streak, correctAnswers: correct, totalQuestions: questions)), 'نبرد نخبگان'),
      child: const Row(children: [
        Icon(Icons.emoji_events_outlined, color: gold, size: 36), SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('نبرد نخبگان | Brain Arena', style: TextStyle(color: gold, fontWeight: FontWeight.w900, fontSize: 18)),
          SizedBox(height: 5), Text('چالش امتیازی با حریف تمرینی رایانه‌ای؛ دقت مهم‌تر از سرعت است.', style: TextStyle(color: Colors.white70, height: 1.5)),
          SizedBox(height: 5), Text('تمرین رقابتی محلی • ۸ پرسش اختصاصی در هر مرحله', style: TextStyle(color: Colors.white54, fontSize: 12)),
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
    appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.1)),
            const Text('گپینو؛ یک هویت تازه', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.2)),
            const Text('Majid Naraghizadeh', style: TextStyle(color: gold, fontSize: 9, height: 1.2)),
          ],
        ),
        backgroundColor: panel,
      ),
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
                selectedColor: Theme.of(context).colorScheme.primary,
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

class AdCenterPage extends StatefulWidget {
  const AdCenterPage({super.key});
  @override
  State<AdCenterPage> createState() => _AdCenterPageState();
}

class _AdCenterPageState extends State<AdCenterPage> with SingleTickerProviderStateMixin {
  late final String _ownerId;
  bool get _isCurrentOwner =>
      mounted && Supabase.instance.client.auth.currentUser?.id == _ownerId;

  late final TabController _tabs = TabController(length: 5, vsync: this);
  final titles = List.generate(5, (_) => TextEditingController());
  final descriptions = List.generate(5, (_) => TextEditingController());
  final contacts = List.generate(5, (_) => TextEditingController());
  final statuses = List<String>.filled(5, 'پیش‌نویس');
  final durations = List<int>.filled(5, 24);
  bool _loaded = false;
  bool _loadingDrafts = false;
  bool _loadDraftFailed = false;
  bool _savingDraft = false;
  static const slots = ['خانه', 'کشف', 'گلد و جوایز', 'پیام‌رسانی', 'YOU & ME'];

  @override
  void initState() {
    super.initState();
    _ownerId = _requireAccountOwnerId();
    _loadDrafts();
  }

  Future<void> _loadDrafts() async {
    if (_loadingDrafts || _savingDraft) return;
    setState(() {
      _loadingDrafts = true;
      _loaded = false;
      _loadDraftFailed = false;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_isCurrentOwner) return;
      final loadedTitles = <String>[];
      final loadedDescriptions = <String>[];
      final loadedContacts = <String>[];
      final loadedStatuses = <String>[];
      final loadedDurations = <int>[];
      for (var i = 0; i < 5; i++) {
        loadedTitles.add(prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${i}_title', _ownerId)) ?? '');
        loadedDescriptions.add(prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${i}_description', _ownerId)) ?? '');
        loadedContacts.add(prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${i}_contact', _ownerId)) ?? '');
        final savedStatus = prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${i}_status', _ownerId)) ?? 'پیش‌نویس';
        loadedStatuses.add(savedStatus == 'آمادهٔ بازبینی' ? 'ذخیره‌شده محلی' : savedStatus);
        final duration = prefs.getInt(_accountPreferenceKeyForUser('gapino_ad_${i}_duration', _ownerId)) ?? 24;
        loadedDurations.add([6, 12, 24, 48, 72].contains(duration) ? duration : 24);
      }
      if (!_isCurrentOwner) return;
      setState(() {
        for (var i = 0; i < 5; i++) {
          titles[i].text = loadedTitles[i];
          descriptions[i].text = loadedDescriptions[i];
          contacts[i].text = loadedContacts[i];
          statuses[i] = loadedStatuses[i];
          durations[i] = loadedDurations[i];
        }
        _loaded = true;
        _loadDraftFailed = false;
      });
    } catch (_) {
      if (!_isCurrentOwner) return;
      setState(() {
        _loaded = false;
        _loadDraftFailed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('بارگذاری پیش‌نویس‌های تبلیغات انجام نشد؛ ذخیره تا تلاش دوباره غیرفعال است.'),
      ));
    } finally {
      if (_isCurrentOwner) setState(() => _loadingDrafts = false);
    }
  }

  Future<void> _saveDraft(int index) async {
    if (_savingDraft || !_loaded || index < 0 || index >= 5) return;
    setState(() => _savingDraft = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final oldTitle = prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${index}_title', _ownerId));
      final oldDescription = prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${index}_description', _ownerId));
      final oldContact = prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${index}_contact', _ownerId));
      final oldStatus = prefs.getString(_accountPreferenceKeyForUser('gapino_ad_${index}_status', _ownerId));
      final oldDuration = prefs.getInt(_accountPreferenceKeyForUser('gapino_ad_${index}_duration', _ownerId));
      try {
        if (!await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_title', _ownerId), titles[index].text.trim())) {
          throw Exception('title save failed');
        }
        if (!await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_description', _ownerId), descriptions[index].text.trim())) {
          throw Exception('description save failed');
        }
        if (!await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_contact', _ownerId), contacts[index].text.trim())) {
          throw Exception('contact save failed');
        }
        if (!await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_status', _ownerId), 'ذخیره‌شده محلی')) {
          throw Exception('status save failed');
        }
        if (!await prefs.setInt(_accountPreferenceKeyForUser('gapino_ad_${index}_duration', _ownerId), durations[index])) {
          throw Exception('duration save failed');
        }
      } catch (_) {
        final titleRestored = oldTitle == null
            ? await prefs.remove(_accountPreferenceKeyForUser('gapino_ad_${index}_title', _ownerId))
            : await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_title', _ownerId), oldTitle);
        final descriptionRestored = oldDescription == null
            ? await prefs.remove(_accountPreferenceKeyForUser('gapino_ad_${index}_description', _ownerId))
            : await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_description', _ownerId), oldDescription);
        final contactRestored = oldContact == null
            ? await prefs.remove(_accountPreferenceKeyForUser('gapino_ad_${index}_contact', _ownerId))
            : await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_contact', _ownerId), oldContact);
        final statusRestored = oldStatus == null
            ? await prefs.remove(_accountPreferenceKeyForUser('gapino_ad_${index}_status', _ownerId))
            : await prefs.setString(_accountPreferenceKeyForUser('gapino_ad_${index}_status', _ownerId), oldStatus);
        final durationRestored = oldDuration == null
            ? await prefs.remove(_accountPreferenceKeyForUser('gapino_ad_${index}_duration', _ownerId))
            : await prefs.setInt(_accountPreferenceKeyForUser('gapino_ad_${index}_duration', _ownerId), oldDuration);
        final restored = titleRestored && descriptionRestored &&
            contactRestored && statusRestored && durationRestored;
        if (!restored) throw Exception('draft rollback failed');
        rethrow;
      }
      if (!_isCurrentOwner) return;
      setState(() => statuses[index] = 'ذخیره‌شده محلی');
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('پیش‌نویس این جایگاه روی دستگاه ذخیره شد؛ هنوز برای انتشار ارسال نشده است.'),
      ));
    } catch (_) {
      if (_isCurrentOwner) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ پیش‌نویس کامل نشد؛ مقادیر قبلی حفظ یا برای بازیابی گزارش شدند.'),
        ));
      }
    } finally {
      if (_isCurrentOwner) setState(() => _savingDraft = false);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final c in [...titles, ...descriptions, ...contacts]) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.only(bottom: 20), children: [
    const PageTitle('مرکز تبلیغات', 'ساخت و پیگیری حداکثر پنج آگهی مستقل'),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: const [
        Icon(Icons.info_outline, color: gold), SizedBox(width: 10),
        Expanded(child: Text('هر جایگاه آگهی فرم و وضعیت مستقل دارد. پیش‌نویس‌ها روی همین دستگاه ذخیره می‌شوند؛ ثبت، زمان‌بندی و انتشار واقعی به سرویس تبلیغات و پنل مدیریت نیاز دارد.',
          style: TextStyle(color: Colors.white70, height: 1.6, fontSize: 12))),
      ]),
      const SizedBox(height: 12),
      Row(children: [
        const Icon(Icons.dashboard_customize_outlined, color: gold, size: 18),
        const SizedBox(width: 7),
        Text('${statuses.where((s) => s == 'ذخیره‌شده محلی').length} از ۵ پیش‌نویس ذخیره‌شده روی دستگاه',
          style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 12)),
      ]),
    ])),
    if (_loadDraftFailed)
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: PremiumCard(child: Row(children: [
          const Expanded(child: Text(
            'پیش‌نویس‌ها بارگذاری نشدند؛ برای جلوگیری از بازنویسی اطلاعات قبلی، ذخیره غیرفعال است.',
            style: TextStyle(color: Colors.orangeAccent, fontSize: 11, height: 1.5),
          )),
          TextButton(
            onPressed: _loadingDrafts ? null : _loadDrafts,
            child: Text(_loadingDrafts ? 'در حال بارگذاری…' : 'تلاش دوباره'),
          ),
        ])),
      ),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: TabBar(
      controller: _tabs, isScrollable: true, indicatorColor: gold, labelColor: gold,
      unselectedLabelColor: Colors.white60,
      tabs: List.generate(5, (i) => Tab(text: 'آگهی ${i+1}')),
    )),
    AnimatedBuilder(animation: _tabs, builder: (context, _) {
      final i = _tabs.index;
      return Padding(padding: const EdgeInsets.all(14), child: PremiumCard(child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text('جایگاه: ${slots[i]}', style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17))),
            Chip(label: Text(statuses[i]), backgroundColor: Colors.white10),
          ]),
          const SizedBox(height: 8),
          TextField(controller: titles[i], decoration: const InputDecoration(labelText: 'عنوان آگهی')),
          TextField(controller: descriptions[i], maxLines: 3, decoration: const InputDecoration(labelText: 'شرح آگهی')),
          TextField(controller: contacts[i], decoration: const InputDecoration(labelText: 'راه ارتباطی')),
          const SizedBox(height: 12),
          DropdownButtonFormField<int>(
            value: durations[i],
            decoration: const InputDecoration(labelText: 'مدت پیشنهادی نمایش'),
            items: [6, 12, 24, 48, 72].map((h) => DropdownMenuItem(value: h, child: Text('$h ساعت'))).toList(),
            onChanged: (v) { if (v != null) setState(() => durations[i] = v); },
          ),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: !_loaded || _loadingDrafts || _loadDraftFailed || _savingDraft ? null : () {
              if (titles[i].text.trim().isEmpty || descriptions[i].text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('عنوان و شرح آگهی را وارد کنید.')));
                return;
              }
              _saveDraft(i);
            },
            icon: Icon(_savingDraft || _loadingDrafts ? Icons.hourglass_top : Icons.save_outlined),
            label: Text(
              _loadingDrafts ? 'در حال بارگذاری پیش‌نویس‌ها'
                  : _loadDraftFailed ? 'بارگذاری ناموفق'
                      : _savingDraft ? 'در حال ذخیره…' : 'ذخیره پیش‌نویس',
            ),
          )),
        ],
      )));
    }),
  ]);
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});
  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> with SingleTickerProviderStateMixin {
  late final String _ownerId;
  bool get _isCurrentOwner =>
      mounted && Supabase.instance.client.auth.currentUser?.id == _ownerId;

  late final TabController _tabs = TabController(length: 2, vsync: this);
  final controller = TextEditingController();
  final messages = <String>[];
  bool _messagesLoaded = false;
  bool _messageLoadFailed = false;
  bool _savingMessage = false;
  final _rooms = <Map<String, dynamic>>[];
  bool _roomsLoading = false;
  bool _roomsLoadFailed = false;
  final _conversations = <Map<String, dynamic>>[];
  bool _conversationsLoading = false;
  bool _conversationsLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _ownerId = _requireAccountOwnerId();
    _loadMessages();
    _loadRooms();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    if (!mounted) return;
    setState(() {
      _conversationsLoading = true;
      _conversationsLoadFailed = false;
    });
    try {
      final loaded = await ApiService.instance.conversations();
      if (!_isCurrentOwner) return;
      setState(() {
        _conversations..clear()..addAll(loaded);
        _conversationsLoading = false;
        _conversationsLoadFailed = false;
      });
    } catch (_) {
      if (!_isCurrentOwner) return;
      setState(() {
        _conversationsLoading = false;
        _conversationsLoadFailed = true;
      });
    }
  }

  Future<void> _createPublicRoom() async {
    final titleController = TextEditingController();
    final descriptionController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ایجاد اتاق عمومی'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
              'این اتاق عمومی است و در فهرست قابل مشاهده خواهد بود. مدیریت اعضا و نقش‌های مدیریتی هنوز فعال نیست.',
              style: TextStyle(fontSize: 12, height: 1.5),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: titleController,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'عنوان اتاق'),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty || text.length > 100) return 'عنوان معتبر وارد کنید.';
                return null;
              },
            ),
            TextFormField(
              controller: descriptionController,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'توضیحات (اختیاری)'),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('انصراف'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() ?? false) {
                Navigator.of(dialogContext).pop(true);
              }
            },
            child: const Text('ایجاد اتاق'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_isCurrentOwner) {
      titleController.dispose();
      descriptionController.dispose();
      return;
    }
    try {
      await ApiService.instance.createRoom(
        title: titleController.text,
        description: descriptionController.text,
      );
      if (!_isCurrentOwner) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('اتاق عمومی در سرور ثبت شد.'),
      ));
      await _loadRooms();
    } catch (error) {
      if (_isCurrentOwner) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
        ));
      }
    } finally {
      titleController.dispose();
      descriptionController.dispose();
    }
  }

  Future<void> _loadRooms() async {
    if (!mounted) return;
    setState(() {
      _roomsLoading = true;
      _roomsLoadFailed = false;
    });
    try {
      final loadedRooms = await ApiService.instance.rooms();
      if (!_isCurrentOwner) return;
      setState(() {
        _rooms
          ..clear()
          ..addAll(loadedRooms);
        _roomsLoading = false;
        _roomsLoadFailed = false;
      });
    } catch (_) {
      if (!_isCurrentOwner) return;
      setState(() {
        _roomsLoading = false;
        _roomsLoadFailed = true;
      });
    }
  }

  Future<void> _loadMessages() async {
    if (_isCurrentOwner) {
      setState(() {
        _messagesLoaded = false;
        _messageLoadFailed = false;
      });
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_isCurrentOwner) return;
      final saved = prefs.getStringList(_accountPreferenceKeyForUser('gapino_local_messages', _ownerId));
      setState(() {
        messages
          ..clear()
          ..addAll(saved == null
            ? ['یادداشت محلی گپینو؛ این متن به کاربران دیگر ارسال نمی‌شود.']
            : saved);
        _messagesLoaded = true;
        _messageLoadFailed = false;
      });
    } catch (_) {
      if (!_isCurrentOwner) return;
      setState(() {
        messages.clear();
        _messagesLoaded = true;
        _messageLoadFailed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('بارگذاری پیام‌های ذخیره‌شده انجام نشد؛ می‌توانید دوباره تلاش کنید.'),
      ));
    }
  }

  Future<void> send() async {
    final value = controller.text.trim();
    if (value.isEmpty || !_messagesLoaded || _savingMessage) return;
    setState(() => _savingMessage = true);
    try {
      final nextMessages = [...messages, value];
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList(_accountPreferenceKeyForUser('gapino_local_messages', _ownerId), nextMessages);
      if (!_isCurrentOwner) return;
      if (!saved) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ محلی پیام انجام نشد؛ دوباره تلاش کنید.'),
        ));
        return;
      }
      setState(() {
        messages
          ..clear()
          ..addAll(nextMessages);
        if (controller.text.trim() == value) controller.clear();
      });
    } catch (_) {
      if (_isCurrentOwner) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ پیام با خطا روبه‌رو شد؛ پیام را دوباره ارسال کنید.'),
        ));
      }
    } finally {
      if (_isCurrentOwner) setState(() => _savingMessage = false);
    }
  }

  Future<void> _deleteLocalMessage(int index) async {
    if (!_messagesLoaded || _savingMessage || index < 0 || index >= messages.length) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف این پیام؟'),
        content: const Text('این پیام فقط از فهرست محلی همین دستگاه حذف می‌شود.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف')),
        ],
      ),
    );
    if (confirmed != true || !_isCurrentOwner) return;
    setState(() => _savingMessage = true);
    try {
      final nextMessages = [...messages]..removeAt(index);
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList(_accountPreferenceKeyForUser('gapino_local_messages', _ownerId), nextMessages);
      if (!saved) throw Exception('local message was not deleted');
      if (_isCurrentOwner) {
        setState(() {
          messages
            ..clear()
            ..addAll(nextMessages);
        });
      }
    } catch (_) {
      if (_isCurrentOwner) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('حذف پیام انجام نشد؛ پیام قبلی حفظ شده است.'),
        ));
      }
    } finally {
      if (_isCurrentOwner) setState(() => _savingMessage = false);
    }
  }

  Future<void> _clearLocalMessages() async {
    if (!_messagesLoaded || _savingMessage || messages.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('پاک‌کردن گفت‌وگوی محلی؟'),
        content: const Text('همهٔ پیام‌های ذخیره‌شده روی این دستگاه پاک می‌شوند. این کار قابل بازگشت نیست.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('انصراف')),
          TextButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('پاک‌کردن')),
        ],
      ),
    );
    if (confirmed != true || !_isCurrentOwner) return;
    setState(() => _savingMessage = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setStringList(_accountPreferenceKeyForUser('gapino_local_messages', _ownerId), const []);
      if (!saved) throw Exception('local messages were not cleared');
      if (_isCurrentOwner) setState(messages.clear);
    } catch (_) {
      if (_isCurrentOwner) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('پاک‌کردن پیام‌ها انجام نشد؛ اطلاعات قبلی حفظ شده‌اند.'),
        ));
      }
    } finally {
      if (_isCurrentOwner) setState(() => _savingMessage = false);
    }
  }

  @override
  void dispose() { _tabs.dispose(); controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Column(children: [
    const PageTitle('پیام‌رسانی و گروه‌ها', 'یادداشت‌های محلی این دستگاه و دسترسی به فضاهای گروهی'),
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
      child: Row(children: [
        Expanded(child: Text(
          !_messagesLoaded ? 'در حال بارگذاری پیام‌ها…'
              : (_messageLoadFailed ? 'بارگذاری پیام‌ها ناموفق بود'
                  : '${messages.length} پیام محلی ذخیره‌شده'),
          style: TextStyle(
            color: _messageLoadFailed ? Colors.orangeAccent : Colors.white54,
            fontSize: 10,
          ),
        )),
        if (_messageLoadFailed)
          IconButton(
            tooltip: 'تلاش دوباره برای بارگذاری',
            onPressed: _savingMessage ? null : _loadMessages,
            icon: const Icon(Icons.refresh_rounded, color: gold, size: 19),
          ),
        TextButton.icon(
          onPressed: _messagesLoaded && !_savingMessage && messages.isNotEmpty
              ? _clearLocalMessages : null,
          icon: const Icon(Icons.delete_outline, size: 17),
          label: const Text('پاک‌کردن گفتگو'),
          style: TextButton.styleFrom(foregroundColor: Colors.white70,
            visualDensity: VisualDensity.compact),
        ),
      ]),
    ),
    Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: TabBar(
      controller: _tabs, indicatorColor: gold, labelColor: gold, unselectedLabelColor: Colors.white60,
      tabs: const [Tab(icon: Icon(Icons.chat_bubble_outline), text: 'خصوصی'), Tab(icon: Icon(Icons.groups_outlined), text: 'گروه‌ها')],
    )),
    Expanded(child: AnimatedBuilder(animation: _tabs, builder: (context, _) {
      if (_tabs.index == 1) return ListView(
        padding: const EdgeInsets.all(12),
        children: [
          PremiumCard(child: Row(children: [
            const Expanded(child: Text('اتاق‌های عمومی گپینو',
              style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17))),
            IconButton(
              tooltip: 'ایجاد اتاق عمومی',
              onPressed: _roomsLoading ? null : _createPublicRoom,
              icon: const Icon(Icons.add_circle_outline, color: gold),
            ),
            IconButton(
              tooltip: 'بارگذاری دوبارهٔ اتاق‌ها',
              onPressed: _roomsLoading ? null : _loadRooms,
              icon: const Icon(Icons.refresh_rounded, color: gold),
            ),
          ])),
          if (_roomsLoading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator(color: gold)),
            )
          else if (_roomsLoadFailed)
            PremiumCard(child: Column(children: [
              const Icon(Icons.cloud_off_outlined, color: Colors.orangeAccent, size: 30),
              const SizedBox(height: 8),
              const Text('دریافت اتاق‌های عمومی از سرور انجام نشد.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70)),
              TextButton.icon(
                onPressed: _loadRooms,
                icon: const Icon(Icons.refresh),
                label: const Text('تلاش دوباره'),
              ),
            ]))
          else if (_rooms.isEmpty)
            const PremiumCard(child: Column(children: [
              Icon(Icons.forum_outlined, color: Colors.white38, size: 32),
              SizedBox(height: 8),
              Text('هنوز اتاق عمومی فعالی برای نمایش وجود ندارد.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60)),
            ]))
          else ..._rooms.map((room) => PremiumCard(child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.public)),
            title: Text(room['title']?.toString() ?? 'اتاق عمومی',
              style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(
              (room['description']?.toString().trim().isNotEmpty ?? false)
                  ? room['description'].toString()
                  : 'اتاق عمومی ثبت‌شده در سرور',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            onTap: () {
              final roomId = room['id']?.toString().trim() ?? '';
              if (roomId.isEmpty) return;
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => RealRoomPage(
                  roomId: roomId,
                  roomTitle: room['title']?.toString() ?? 'اتاق عمومی',
                ),
              ));
            },
          ))),
          const PremiumCard(child: Text(
            'این فهرست و ایجاد اتاق از سرور انجام می‌شوند. اتاق‌ها عمومی‌اند؛ عضویت، نقش‌ها و ابزارهای مدیریتی هنوز فعال نیستند.',
            style: TextStyle(color: Colors.white54, fontSize: 11, height: 1.5),
          )),
        ],
      );
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
          child: PremiumCard(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('ارتباط زنده', style: TextStyle(
                color: gold, fontWeight: FontWeight.bold, fontSize: 15,
              )),
              const SizedBox(height: 4),
              const Text(
                'تماس صوتی، تماس تصویری و پخش زنده در نقشهٔ راه گپینو هستند. ارسال فایل ویدئویی جداگانه غیرفعال می‌ماند؛ پخش زنده فقط پس از راه‌اندازی سرویس امن و ابزارهای نظارت فعال می‌شود.',
                style: TextStyle(color: Colors.white60, fontSize: 11, height: 1.5),
              ),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                OutlinedButton.icon(
                  onPressed: () => _showManagementNotice(
                    context, 'تماس صوتی',
                    'قابلیت تماس صوتی در نقشهٔ راه گپینو قرار دارد، اما هنوز سرویس تماس و زیرساخت امن آن متصل نشده است.',
                  ),
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: const Text('تماس صوتی'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showManagementNotice(
                    context, 'تماس تصویری زنده',
                    'قابلیت تماس تصویری در نظر گرفته شده است؛ برای فعال‌شدن واقعی به سرویس ارتباط زنده، مجوز دوربین و میکروفون و زیرساخت امن نیاز است.',
                  ),
                  icon: const Icon(Icons.video_call_outlined, size: 18),
                  label: const Text('تماس تصویری'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showManagementNotice(
                    context, 'شروع پخش زنده',
                    'پخش زندهٔ تصویری برای ارتباط هم‌زمان با مخاطبان در نقشهٔ راه گپینو قرار دارد. راه‌اندازی آن به سرویس پخش زنده، مجوز دوربین و میکروفون، کنترل دسترسی، گزارش تخلف و ابزار توقف پخش نیاز دارد؛ این قابلیت هنوز فعال نیست.',
                  ),
                  icon: const Icon(Icons.wifi_tethering_rounded, size: 18),
                  label: const Text('شروع پخش زنده'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _showManagementNotice(
                    context, 'تماشای پخش زنده',
                    'فهرست و تماشای پخش‌های زنده پس از راه‌اندازی سرویس پخش و ابزارهای مدیریت و گزارش محتوا فعال می‌شود.',
                  ),
                  icon: const Icon(Icons.live_tv_outlined, size: 18),
                  label: const Text('تماشای زنده'),
                ),
              ]),
            ],
          )),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: PremiumCard(
            child: SizedBox(
              height: 205,
              child: Column(children: [
                Row(children: [
                  const Expanded(child: Text('گفت‌وگوهای خصوصی واقعی',
                    style: TextStyle(color: gold, fontWeight: FontWeight.bold))),
                  IconButton(
                    tooltip: 'به‌روزرسانی گفت‌وگوها',
                    onPressed: _conversationsLoading ? null : _loadConversations,
                    icon: const Icon(Icons.refresh, color: gold, size: 19),
                  ),
                ]),
                Expanded(child: _conversationsLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _conversationsLoadFailed
                        ? Center(child: TextButton.icon(
                            onPressed: _loadConversations,
                            icon: const Icon(Icons.refresh),
                            label: const Text('دریافت گفت‌وگوها ناموفق بود؛ تلاش دوباره'),
                          ))
                        : _conversations.isEmpty
                            ? const Center(child: Text(
                                'هنوز گفت‌وگوی خصوصی سروری ندارید. از بخش مخاطبان، گفت‌وگوی تازه‌ای آغاز کنید.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.white54, fontSize: 11),
                              ))
                            : ListView.builder(
                                itemCount: _conversations.length,
                                itemBuilder: (context, index) {
                                  final item = _conversations[index];
                                  final conversationId = item['id']?.toString() ?? '';
                                  final peerName = item['peer_name']?.toString().trim();
                                  final name = (peerName == null || peerName.isEmpty)
                                      ? 'کاربر گپینو' : peerName;
                                  final lastMessage = item['last_message']?.toString().trim() ?? '';
                                  return ListTile(
                                    dense: true,
                                    leading: const CircleAvatar(
                                      radius: 17,
                                      child: Icon(Icons.person_outline, size: 18),
                                    ),
                                    title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                                    subtitle: Text(
                                      lastMessage.isEmpty ? 'گفت‌وگوی خصوصی' : lastMessage,
                                      maxLines: 1, overflow: TextOverflow.ellipsis,
                                    ),
                                    onTap: conversationId.isEmpty ? null : () {
                                      Navigator.of(context).push(MaterialPageRoute(
                                        builder: (_) => RealConversationPage(
                                          conversationId: conversationId,
                                          peerName: name,
                                        ),
                                      )).then((_) {
                                        if (mounted) _loadConversations();
                                      });
                                    },
                                  );
                                },
                              )),
              ]),
            ),
          ),
        ),
        Expanded(child: ListView(
          padding: const EdgeInsets.all(12),
          children: messages.isEmpty
              ? const [
                  SizedBox(height: 44),
                  Icon(Icons.chat_bubble_outline, color: Colors.white30, size: 38),
                  SizedBox(height: 10),
                  Center(child: Text('گفت‌وگوی محلی خالی است',
                    style: TextStyle(color: Colors.white60, fontWeight: FontWeight.bold))),
                  SizedBox(height: 5),
                  Center(child: Text('پیام تازه‌ای بنویسید تا در همین دستگاه ذخیره شود.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white38, fontSize: 11))),
                ]
              : messages.asMap().entries.map((entry) => PremiumCard(
                  child: Row(children: [
                    Expanded(child: Text(entry.value, style: const TextStyle(height: 1.5))),
                    IconButton(
                      tooltip: 'حذف پیام',
                      onPressed: _savingMessage ? null : () => _deleteLocalMessage(entry.key),
                      icon: const Icon(Icons.delete_outline, color: Colors.white54, size: 19),
                    ),
                  ]),
                )).toList(),
        )),
        Padding(padding: const EdgeInsets.fromLTRB(10, 4, 10, 10), child: Row(children: [
          IconButton(onPressed: null, tooltip: 'ارسال صوت پس از اتصال سرویس فعال می‌شود',
            icon: const Icon(Icons.mic_none, color: Colors.white30)),
          IconButton(onPressed: null, tooltip: 'ارسال تصویر پس از اتصال سرویس فعال می‌شود',
            icon: const Icon(Icons.image_outlined, color: Colors.white30)),
          IconButton(onPressed: null, tooltip: 'ارسال فیلم در گپینو غیرفعال است',
            icon: const Icon(Icons.videocam_off_outlined, color: Colors.white30)),
          Expanded(child: TextField(
            controller: controller,
            enabled: _messagesLoaded && !_savingMessage && !_messageLoadFailed,
            maxLength: 1000,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            buildCounter: (context, {required currentLength, required isFocused, maxLength}) => null,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => send(),
            decoration: const InputDecoration(
              hintText: 'پیام خود را بنویسید',
              counterText: '',
              isDense: true,
            ),
          )),
          IconButton(
            onPressed: _messagesLoaded && !_savingMessage ? send : null,
            tooltip: !_messagesLoaded ? 'در حال بارگذاری پیام‌های ذخیره‌شده' : (_savingMessage ? 'در حال ذخیرهٔ پیام' : 'ارسال پیام محلی'),
            icon: const Icon(Icons.send, color: gold),
          ),
        ])),
      ]);
    })),
    const Padding(padding: EdgeInsets.fromLTRB(12, 0, 12, 8), child: Text(
      'ارسال فیلم در پیام‌رسان غیرفعال است. تماس صوتی و تصویری هنوز به سرویس زنده متصل نشده‌اند؛ پیام متنی فعلی فقط محلی است.',
      textAlign: TextAlign.center, style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.5))),
  ]);
}

class _GapinoCosmetic {
  const _GapinoCosmetic(this.id, this.title, this.description, this.price, this.icon);
  final String id, title, description;
  final int price;
  final IconData icon;
}

const _gapinoCosmetics = <_GapinoCosmetic>[
  _GapinoCosmetic('title_scholar', 'پژوهشگر', 'عنوان ویژهٔ پروفایل', 80, Icons.school),
  _GapinoCosmetic('title_creator', 'خلاق', 'عنوان ویژهٔ پروفایل', 90, Icons.lightbulb),
  _GapinoCosmetic('title_strategist', 'استراتژیست', 'عنوان ویژهٔ پروفایل', 100, Icons.psychology),
  _GapinoCosmetic('title_pioneer', 'پیشگام', 'عنوان ویژهٔ پروفایل', 110, Icons.explore),
  _GapinoCosmetic('title_master', 'استاد تمرین', 'عنوان ویژهٔ پروفایل', 120, Icons.workspace_premium),
  _GapinoCosmetic('title_visionary', 'دوراندیش', 'عنوان ویژهٔ پروفایل', 130, Icons.visibility),
  _GapinoCosmetic('title_analyst', 'تحلیل‌گر', 'عنوان ویژهٔ پروفایل', 140, Icons.analytics),
  _GapinoCosmetic('title_legend', 'افسانهٔ ذهن', 'عنوان ویژهٔ پروفایل', 160, Icons.auto_awesome),
  _GapinoCosmetic('title_mind_explorer', 'ذهن‌کاو', 'عنوان ویژهٔ پروفایل', 95, Icons.travel_explore),
  _GapinoCosmetic('title_idea_architect', 'معمار ایده', 'عنوان ویژهٔ پروفایل', 105, Icons.architecture),
  _GapinoCosmetic('title_memory_keeper', 'حافظه‌یار', 'عنوان ویژهٔ پروفایل', 115, Icons.memory),
  _GapinoCosmetic('title_problem_solver', 'حل‌مسئله‌گر', 'عنوان ویژهٔ پروفایل', 125, Icons.extension),
  _GapinoCosmetic('title_curiosity', 'کاوشگر کنجکاو', 'عنوان ویژهٔ پروفایل', 135, Icons.travel_explore),
  _GapinoCosmetic('title_dynamic_mind', 'ذهن پویا', 'عنوان ویژهٔ پروفایل', 145, Icons.bolt),
  _GapinoCosmetic('title_logic_master', 'استاد منطق', 'عنوان ویژهٔ پروفایل', 155, Icons.account_tree),
  _GapinoCosmetic('title_innovator', 'نوآور', 'عنوان ویژهٔ پروفایل', 170, Icons.tips_and_updates),
  _GapinoCosmetic('title_pathfinder', 'راه‌یاب', 'عنوان ویژهٔ پروفایل', 165, Icons.explore_outlined),
  _GapinoCosmetic('title_idea_smith', 'پردازشگر ایده', 'عنوان ویژهٔ پروفایل', 175, Icons.auto_awesome),
  _GapinoCosmetic('title_focus_keeper', 'نگهبان تمرکز', 'عنوان ویژهٔ پروفایل', 180, Icons.center_focus_strong),
  _GapinoCosmetic('title_mastermind', 'ذهن برتر', 'عنوان ویژهٔ پروفایل', 190, Icons.psychology_alt),
];

const _gapinoProfileStyles = <_GapinoCosmetic>[
  _GapinoCosmetic('frame_ruby', 'قاب یاقوتی', 'قاب تزئینی پروفایل', 90, Icons.crop_square),
  _GapinoCosmetic('frame_gold', 'قاب زرین', 'قاب تزئینی پروفایل', 110, Icons.stars),
  _GapinoCosmetic('frame_royal', 'قاب سلطنتی', 'قاب تزئینی پروفایل', 140, Icons.shield),
  _GapinoCosmetic('frame_aurora', 'قاب شفق', 'قاب تزئینی پروفایل', 150, Icons.auto_awesome),
  _GapinoCosmetic('badge_focus', 'نشان تمرکز', 'نشان افتخار پروفایل', 70, Icons.center_focus_strong),
  _GapinoCosmetic('badge_logic', 'نشان منطق', 'نشان افتخار پروفایل', 85, Icons.account_tree),
  _GapinoCosmetic('badge_streak', 'نشان استمرار', 'نشان افتخار پروفایل', 100, Icons.local_fire_department),
  _GapinoCosmetic('badge_star', 'نشان ستاره', 'نشان افتخار پروفایل', 120, Icons.military_tech),
];

class _GoldBenefitChip extends StatelessWidget {
  const _GoldBenefitChip({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
    decoration: BoxDecoration(
      color: gold.withValues(alpha: .10),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: gold.withValues(alpha: .24)),
    ),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, color: gold, size: 14),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
    ]),
  );
}

class GoldRewardsPage extends StatelessWidget {
  const GoldRewardsPage({super.key});

  Future<bool> _confirmPurchase(BuildContext context, _GapinoCosmetic item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('تأیید خرید آیتم'),
        content: Text(
          'آیا می‌خواهی «${item.title}» را با ${item.price} گلد از موجودی محلی خود باز کنی؟',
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
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('گلد و جوایز', 'موجودی، امتیازها و فعالیت‌های تشویقی گپینو'),
    PremiumCard(child: Row(children: [
      const Icon(Icons.info_outline, color: gold),
      const SizedBox(width: 10),
      const Expanded(child: Text('موجودی گلد و خریدهای این نسخه روی همین دستگاه ذخیره می‌شوند؛ همگام‌سازی حساب و کیف پول سروری هنوز فعال نیست.', style: TextStyle(color: Colors.white70, height: 1.5, fontSize: 12))),
    ])),
    PremiumCard(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              gold.withValues(alpha: .20),
              const Color(0xFF7B4E18).withValues(alpha: .10),
              const Color(0xFF211B20),
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          border: Border.all(color: gold.withValues(alpha: .42)),
        ),
        padding: const EdgeInsets.all(15),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.workspace_premium, color: gold, size: 27),
            const SizedBox(width: 9),
            const Expanded(child: Text('اشتراک گلد گپینو',
              style: TextStyle(color: gold, fontSize: 17, fontWeight: FontWeight.w900))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: gold.withValues(alpha: .16),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text('پیش‌نمایش', style: TextStyle(color: gold, fontSize: 10)),
            ),
          ]),
          const SizedBox(height: 9),
          const Text('جایگاهی برای مزایای ویژهٔ اعضای گلد؛ فعال‌سازی اشتراک پس از آماده‌شدن سرویس حساب و پرداخت انجام می‌شود.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.6)),
          const SizedBox(height: 10),
          const Wrap(spacing: 8, runSpacing: 8, children: [
            _GoldBenefitChip(icon: Icons.palette_outlined, label: 'تم‌ها و جلوه‌های ویژه'),
            _GoldBenefitChip(icon: Icons.auto_awesome, label: 'آیتم‌های اختصاصی'),
            _GoldBenefitChip(icon: Icons.card_giftcard, label: 'پاداش‌های ویژه'),
          ]),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.lock_outline, size: 17),
              label: const Text('فعال‌سازی پس از اتصال سرویس'),
            ),
          ),
          const Text('در این نسخه هیچ پرداخت یا تمدید خودکاری انجام نمی‌شود.',
            style: TextStyle(color: Colors.white38, fontSize: 10)),
        ]),
      ),
    ),
    ValueListenableBuilder<bool>(
      valueListenable: GameScore.coinsLoadFailed,
      builder: (context, failed, _) => failed
          ? PremiumCard(child: Row(children: [
              const Expanded(child: Text(
                'بارگذاری اطلاعات گلد انجام نشد؛ خرید تا بارگذاری موفق غیرفعال می‌ماند.',
                style: TextStyle(color: Colors.orangeAccent, fontSize: 11, height: 1.5),
              )),
              TextButton(
                onPressed: GameScore.coinsLoading ? null : GameScore.loadCoins,
                child: const Text('تلاش دوباره'),
              ),
            ]))
          : const SizedBox.shrink(),
    ),
    PremiumCard(child: ValueListenableBuilder<int>(
      valueListenable: GameScore.coinBalance,
      builder: (_, coins, __) => Row(children: [
        const Icon(Icons.diamond, color: gold, size: 34),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('موجودی گلد', style: TextStyle(color: Colors.white70)),
          Text('$coins', style: const TextStyle(color: gold, fontSize: 28, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          const Text(
            'اعتبار محلی بازی روی همین دستگاه است؛ کیف پول سرور یا موجودی قابل انتقال محسوب نمی‌شود.',
            style: TextStyle(color: Colors.orangeAccent, fontSize: 10, height: 1.5),
          ),
        ])),
      ]),
    )),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ValueListenableBuilder<Set<String>>(
        valueListenable: GameScore.ownedCosmetics,
        builder: (context, owned, _) => Row(children: [
          const Expanded(child: Text('فروشگاه نشان و عنوان',
            style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold))),
          Text('${owned.intersection(_gapinoCosmetics.map((item) => item.id).toSet()).length}/${_gapinoCosmetics.length} بازشده',
            style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ]),
      ),
      const SizedBox(height: 6),
      const Text('هر آیتم قیمت مشخص دارد و مستقیماً با گلدی که از فعالیت‌ها به دست آورده‌ای باز می‌شود؛ جعبه شانسی و پرداخت پولی وجود ندارد.', style: TextStyle(color: Colors.white70, height: 1.6)),
      const SizedBox(height: 10),
      ..._gapinoCosmetics.map((item) => ValueListenableBuilder<Set<String>>(
        valueListenable: GameScore.ownedCosmetics,
        builder: (context, owned, _) {
          final isOwned = owned.contains(item.id);
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              Icon(item.icon, color: Theme.of(context).colorScheme.primary, size: 25),
              const SizedBox(width: 10),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(item.description, style: const TextStyle(color: Colors.white60, fontSize: 11)),
              ])),
              const SizedBox(width: 8),
              if (isOwned)
                ValueListenableBuilder<String?>(
                  valueListenable: GameScore.equippedCosmetic,
                  builder: (context, equipped, _) => TextButton(
                    onPressed: equipped == item.id ? null : () => GameScore.equipCosmetic(item.id),
                    child: Text(equipped == item.id ? 'فعال' : 'استفاده'),
                  ),
                )
              else
                FilledButton.tonal(
                  onPressed: () async {
                    final confirmed = await _confirmPurchase(context, item);
                    if (!confirmed || !context.mounted) return;
                    final result = await GameScore.purchaseCosmetic(item.id, item.price);
                    if (!context.mounted) return;
                    final message = result == 'success' ? 'آیتم به مجموعه‌ات اضافه شد.' :
                      result == 'insufficient' ? 'گلد کافی نیست؛ با فعالیت و بازی رایگان گلد جمع کن.' :
                      result == 'owned' ? 'این آیتم قبلاً باز شده است.' :
                      result == 'loading' ? 'موجودی در حال بارگذاری است؛ کمی بعد دوباره تلاش کن.' :
                      result == 'pending' ? 'یک خرید دیگر در حال ثبت است؛ کمی صبر کن.' : 'ذخیره‌سازی خرید انجام نشد؛ دوباره تلاش کن.';
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                  },
                  child: Text('${item.price} گلد'),
                ),
            ]),
          );
        },
      )),
    ])),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ValueListenableBuilder<Set<String>>(
        valueListenable: GameScore.ownedCosmetics,
        builder: (context, owned, _) => Row(children: [
          const Expanded(child: Text('قاب‌ها و نشان‌های پروفایل',
            style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold))),
          Text('${owned.intersection(_gapinoProfileStyles.map((item) => item.id).toSet()).length}/${_gapinoProfileStyles.length} بازشده',
            style: const TextStyle(color: Colors.white60, fontSize: 10)),
        ]),
      ),
      const SizedBox(height: 5),
      const Text('قاب و نشان را جداگانه باز کن و هرکدام را مستقل روی پروفایل فعال کن.', style: TextStyle(color: Colors.white70)),
      const SizedBox(height: 10),
      ..._gapinoProfileStyles.map((item) => ValueListenableBuilder<Set<String>>(
        valueListenable: GameScore.ownedCosmetics,
        builder: (context, owned, _) {
          final isFrame = item.id.startsWith('frame_');
          final equipped = isFrame ? GameScore.equippedFrame : GameScore.equippedBadge;
          return ValueListenableBuilder<String?>(
            valueListenable: equipped,
            builder: (context, selected, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Icon(item.icon, color: Theme.of(context).colorScheme.primary, size: 24),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(item.description, style: const TextStyle(color: Colors.white60, fontSize: 11)),
                ])),
                if (owned.contains(item.id))
                  TextButton(
                    onPressed: selected == item.id ? null : () => GameScore.equipProfileStyle(isFrame ? 'frame' : 'badge', item.id),
                    child: Text(selected == item.id ? 'فعال' : 'استفاده'),
                  )
                else
                  FilledButton.tonal(
                    onPressed: () async {
                      final confirmed = await _confirmPurchase(context, item);
                      if (!confirmed || !context.mounted) return;
                      final result = await GameScore.purchaseCosmetic(item.id, item.price);
                      if (!context.mounted) return;
                      final msg = result == 'success' ? 'آیتم به مجموعه اضافه شد.' :
                        result == 'insufficient' ? 'گلد کافی نیست.' :
                        result == 'loading' ? 'موجودی در حال بارگذاری است.' :
                        result == 'pending' ? 'خرید دیگری در حال ثبت است.' : 'خرید انجام نشد؛ دوباره تلاش کن.';
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                    },
                    child: Text('${item.price} گلد'),
                  ),
              ]),
            ),
          );
        },
      )),
    ])),
    PremiumCard(child: ValueListenableBuilder<Set<String>>(
      valueListenable: GameScore.ownedCosmetics,
      builder: (context, owned, _) {
        final allItems = [..._gapinoCosmetics, ..._gapinoProfileStyles];
        final ownedItems = allItems.where((item) => owned.contains(item.id)).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('مجموعهٔ آیتم‌های من',
              style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold))),
            Text('${ownedItems.length} آیتم', style: const TextStyle(color: Colors.white60, fontSize: 11)),
          ]),
          const SizedBox(height: 8),
          if (ownedItems.isEmpty)
            const Text('هنوز آیتمی باز نکرده‌ای؛ می‌توانی از فروشگاه آیتم‌های دلخواهت را انتخاب کنی.',
              style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.5))
          else
            Column(children: ownedItems.map((item) {
              final isFrame = item.id.startsWith('frame_');
              final isBadge = item.id.startsWith('badge_');
              final ValueListenable<String?> equippedValue = isFrame
                  ? GameScore.equippedFrame
                  : isBadge ? GameScore.equippedBadge : GameScore.equippedCosmetic;
              return ValueListenableBuilder<String?>(
                valueListenable: equippedValue,
                builder: (context, equippedId, _) {
                  final isEquipped = equippedId == item.id;
                  return Container(
                    margin: const EdgeInsets.only(top: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF211B20),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: isEquipped ? gold : gold.withValues(alpha: .20),
                      ),
                    ),
                    child: ListTile(
                      dense: true,
                      leading: Icon(item.icon, color: gold),
                      title: Text(item.title, style: const TextStyle(fontSize: 12)),
                      subtitle: Text(
                        isEquipped ? 'اکنون روی پروفایل فعال است'
                            : isFrame ? 'قاب پروفایل'
                                : isBadge ? 'نشان پروفایل' : 'عنوان نمایشی',
                        style: TextStyle(
                          color: isEquipped ? gold : Colors.white54,
                          fontSize: 10,
                        ),
                      ),
                      trailing: TextButton(
                        onPressed: () {
                          if (isFrame) {
                            GameScore.equipProfileStyle('frame', isEquipped ? null : item.id);
                          } else if (isBadge) {
                            GameScore.equipProfileStyle('badge', isEquipped ? null : item.id);
                          } else {
                            GameScore.equipCosmetic(isEquipped ? null : item.id);
                          }
                        },
                        child: Text(isEquipped ? 'برداشتن' : 'فعال‌سازی'),
                      ),
                    ),
                  );
                },
              );
            }).toList()),
        ]);
      },
    )),
    PremiumCard(child: ValueListenableBuilder<List<String>>(
      valueListenable: GameScore.goldHistory,
      builder: (context, history, _) {
        final earnedGold = history.fold<int>(0, (sum, entry) {
          final parts = entry.split('|');
          final amount = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
          return sum + (amount > 0 ? amount : 0);
        });
        final spentGold = history.fold<int>(0, (sum, entry) {
          final parts = entry.split('|');
          final amount = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
          return sum + (amount < 0 ? -amount : 0);
        });
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('تاریخچهٔ گلد', style: TextStyle(color: gold, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text(
          'این گزارش محلی است و با حساب یا دستگاه دیگری همگام‌سازی نمی‌شود.',
          style: TextStyle(color: Colors.white38, fontSize: 10, height: 1.5),
        ),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: gold.withValues(alpha: .09),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withValues(alpha: .22)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مجموع دریافتی', style: TextStyle(color: Colors.white60, fontSize: 10)),
              const SizedBox(height: 3),
              Text('+$earnedGold', style: const TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
            ]),
          )),
          const SizedBox(width: 9),
          Expanded(child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.orange.withValues(alpha: .07),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.orangeAccent.withValues(alpha: .2)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('مجموع هزینه', style: TextStyle(color: Colors.white60, fontSize: 10)),
              const SizedBox(height: 3),
              Text('-$spentGold', style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 16)),
            ]),
          )),
        ]),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: Text(
                'خالص تغییرات: ${earnedGold - spentGold >= 0 ? '+' : ''}${earnedGold - spentGold} گلد',
                style: TextStyle(
                  color: earnedGold >= spentGold ? gold : Colors.orangeAccent,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Text(
              '${history.length} تراکنش ثبت‌شده',
              style: const TextStyle(color: Colors.white38, fontSize: 10),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ValueListenableBuilder<bool>(
          valueListenable: GameScore.progressSaveWarning,
          builder: (context, hasWarning, _) => hasWarning
              ? const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'هشدار: ذخیرهٔ پیشرفت یا امتیازها کامل نشد؛ اطلاعات محلی را دوباره بررسی کن.',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 11, height: 1.5),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: GameScore.purchaseRecoveryWarning,
          builder: (context, hasWarning, _) => hasWarning
              ? const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'هشدار مهم: بازیابی کامل اطلاعات یک خرید ناموفق نبود؛ موجودی و مجموعهٔ محلی را بررسی کن.',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 11, height: 1.5),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: GameScore.goldHistoryWarning,
          builder: (context, hasWarning, _) => hasWarning
              ? const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'هشدار: ذخیرهٔ یکی از سوابق گلد انجام نشد؛ موجودی و سابقهٔ محلی را دوباره بررسی کن.',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 11, height: 1.5),
                  ),
                )
              : const SizedBox.shrink(),
        ),
        if (history.isEmpty)
          const Text('هنوز تراکنش محلی ثبت نشده است.', style: TextStyle(color: Colors.white60, fontSize: 12))
        else
          if (history.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 4, bottom: 2),
              child: Text(
                'نمایش ۸ تراکنش اخیر؛ حداکثر ۱۰۰ سابقهٔ محلی نگهداری می‌شود.',
                style: TextStyle(color: Colors.white38, fontSize: 9),
              ),
            ),
          ...history.take(8).map((entry) {
            final parts = entry.split('|');
            final timestamp = int.tryParse(parts.isNotEmpty ? parts[0] : '') ?? 0;
            final amount = int.tryParse(parts.length > 1 ? parts[1] : '') ?? 0;
            final description = parts.length > 2 ? parts.sublist(2).join('|') : 'فعالیت گلد';
            final date = timestamp > 0 ? DateTime.fromMillisecondsSinceEpoch(timestamp).toLocal() : null;
            final dateLabel = date == null
                ? 'زمان ثبت نامشخص'
                : '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}  •  ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(amount < 0 ? Icons.shopping_bag_outlined : Icons.add_circle_outline, color: amount < 0 ? Colors.orangeAccent : gold),
              title: Text(description, style: const TextStyle(fontSize: 12)),
              subtitle: Text(dateLabel, style: const TextStyle(color: Colors.white38, fontSize: 10)),
              trailing: Text('${amount > 0 ? '+' : ''}$amount', style: TextStyle(color: amount < 0 ? Colors.orangeAccent : gold, fontWeight: FontWeight.bold)),
            );
          }),
      ]);
      },
    )),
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

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool notifications = true;
  bool sound = true;
  bool motionEffects = true;
  bool _settingsLoaded = false;
  final Set<String> _savingSettings = {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        notifications = prefs.getBool('gapino_notifications') ?? true;
        sound = prefs.getBool('gapino_sound') ?? true;
        motionEffects = prefs.getBool('gapino_motion_effects') ?? true;
        GapinoMotion.enabled.value = motionEffects;
        _settingsLoaded = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _settingsLoaded = true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('بارگذاری تنظیمات انجام نشد؛ مقادیر پیش‌فرض نمایش داده می‌شوند.'),
      ));
    }
  }

  Future<void> _saveSetting(
    String key,
    bool value,
    bool previous,
    void Function(bool) update,
  ) async {
    if (_savingSettings.contains(key)) return;
    setState(() {
      _savingSettings.add(key);
      update(value);
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setBool(key, value);
      if (!saved) throw Exception('setting was not saved');
    } catch (_) {
      if (mounted) {
        setState(() => update(previous));
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ تنظیم انجام نشد؛ مقدار قبلی بازگردانده شد.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _savingSettings.remove(key));
    }
  }
  void _open(BuildContext context, Widget page, String title) {
    Navigator.push(context, MaterialPageRoute(builder: (_) => Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, height: 1.1)),
            const Text('گپینو؛ یک هویت تازه', style: TextStyle(color: Colors.white70, fontSize: 9, height: 1.2)),
            const Text('Majid Naraghizadeh', style: TextStyle(color: gold, fontSize: 9, height: 1.2)),
          ],
        ),
        backgroundColor: panel,
      ),
      body: SafeArea(child: _GapinoRouteBackground(child: page)),
    )));
  }
  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('تنظیمات، امکانات و قواعد', 'همهٔ ابزارهای راهنما و شخصی‌سازی در یک منو'),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero, value: notifications,
      activeColor: Theme.of(context).colorScheme.primary,
      title: const Text('اعلان‌ها'), subtitle: const Text('ترجیح محلی دریافت اعلان‌ها'),
      onChanged: !_settingsLoaded || _savingSettings.contains('gapino_notifications')
          ? null
          : (v) => _saveSetting('gapino_notifications', v, notifications,
              (value) => notifications = value),
    )),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero, value: sound,
      activeColor: Theme.of(context).colorScheme.primary,
      title: const Text('صداها'), subtitle: const Text('ترجیح محلی صداهای برنامه'),
      onChanged: !_settingsLoaded || _savingSettings.contains('gapino_sound')
          ? null
          : (v) => _saveSetting('gapino_sound', v, sound,
              (value) => sound = value),
    )),
    PremiumCard(child: SwitchListTile(
      contentPadding: EdgeInsets.zero,
      value: motionEffects,
      activeColor: Theme.of(context).colorScheme.primary,
      secondary: _savingSettings.contains('gapino_motion_effects')
          ? const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2, color: gold),
            )
          : const Icon(Icons.blur_on_rounded, color: gold),
      title: const Text('پس‌زمینهٔ پویا و ذرات متحرک'),
      subtitle: const Text('رقص نور شش‌رنگ و ذرات متحرک در همهٔ صفحات؛ قابل خاموش‌کردن برای کاهش حرکت'),
      onChanged: !_settingsLoaded || _savingSettings.contains('gapino_motion_effects')
          ? null
          : (value) => _saveSetting(
              'gapino_motion_effects',
              value,
              motionEffects,
              (next) {
                motionEffects = next;
                GapinoMotion.enabled.value = next;
              },
            ),
    )),
    PremiumCard(child: Column(children: [
      ListTile(leading: const Icon(Icons.palette_outlined, color: gold), title: const Text('تم‌ها و رنگ‌بندی'),
        subtitle: const Text('طلایی، قرمز، صورتی و نارنجی'),
        onTap: () => _open(context, const ThemesPage(), 'تم‌ها')),
      const Divider(color: Colors.white12),
      ListTile(leading: const Icon(Icons.menu_book_outlined, color: gold), title: const Text('امکانات و قواعد'),
        subtitle: const Text('راهنمای بخش‌ها و اصول استفاده'),
        onTap: () => _open(context, const FeaturesRulesPage(), 'امکانات و قواعد')),
    ])),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: const [
      Text('وضعیت خدمات', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
      SizedBox(height: 7),
      Text('تنظیمات اعلان و صدا فعلاً محلی ذخیره می‌شوند. سرویس‌های آنلاین پیام‌رسانی، گروه‌ها، استوری و تبلیغات هنوز به زیرساخت سرور متصل نشده‌اند.',
        style: TextStyle(color: Colors.white60, height: 1.7, fontSize: 12)),
    ])),
  ]);
}

class ThemesPage extends StatefulWidget {
  const ThemesPage({super.key});

  @override
  State<ThemesPage> createState() => _ThemesPageState();
}

class _ThemesPageState extends State<ThemesPage> {
  String selected = 'طلایی';
  bool _themeLoaded = false;
  bool _themeLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString('gapino_theme') ?? 'طلایی';
      if (!mounted) return;
      setState(() {
        selected = GapinoTheme.choices.containsKey(saved) ? saved : 'طلایی';
        GapinoTheme.accent.value = GapinoTheme.choices[selected]!;
        _themeLoadFailed = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        selected = 'طلایی';
        GapinoTheme.accent.value = GapinoTheme.choices['طلایی'] ?? gold;
        _themeLoadFailed = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('بارگذاری تم ذخیره‌شده انجام نشد؛ تم پیش‌فرض نمایش داده می‌شود.'),
      ));
    } finally {
      if (mounted) setState(() => _themeLoaded = true);
    }
  }

  bool _savingTheme = false;

  Future<void> _selectTheme(String name) async {
    if (!_themeLoaded || _savingTheme || !GapinoTheme.choices.containsKey(name)) return;
    final previous = selected;
    setState(() {
      _savingTheme = true;
      selected = name;
    });
    GapinoTheme.accent.value = GapinoTheme.choices[name]!;
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString('gapino_theme', name);
      if (!saved) throw Exception('theme preference was not saved');
    } catch (_) {
      if (mounted) {
        setState(() => selected = previous);
        GapinoTheme.accent.value = GapinoTheme.choices[previous] ?? gold;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ تم انجام نشد؛ تم قبلی حفظ شد.'),
        ));
      }
    } finally {
      if (mounted) setState(() => _savingTheme = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('تم‌ها', 'انتخاب خانواده رنگی گپینو'),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('تم فعال', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      if (!_themeLoaded)
        const LinearProgressIndicator(minHeight: 2),
      if (_themeLoadFailed)
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'تنظیم ذخیره‌شده در دسترس نبود؛ تم پیش‌فرض فعال است.',
            style: TextStyle(color: Colors.orangeAccent, fontSize: 11),
          ),
        ),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: GapinoTheme.choices.entries.map((entry) => ChoiceChip(
        label: Text(entry.key),
        selected: selected == entry.key,
        selectedColor: entry.value.withValues(alpha: 0.35),
        side: BorderSide(color: entry.value),
        avatar: CircleAvatar(backgroundColor: entry.value, radius: 8),
        onSelected: !_themeLoaded || _savingTheme ? null : (_) => _selectTheme(entry.key),
      )).toList()),
      const SizedBox(height: 10),
      Text('انتخاب فعلی: $selected', style: const TextStyle(color: gold)),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(colors: [
            GapinoTheme.choices[selected]!.withValues(alpha: 0.38),
            const Color(0xCC181619),
          ]),
          border: Border.all(color: GapinoTheme.choices[selected]!.withValues(alpha: 0.75)),
        ),
        child: Row(children: [
          Icon(Icons.auto_awesome, color: GapinoTheme.choices[selected]!, size: 27),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('GAPINO • تم $selected', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            const Text('پیش‌نمایش رنگ فعال در کارت‌ها و کنترل‌ها', style: TextStyle(color: Colors.white70, fontSize: 11)),
          ])),
          Container(width: 24, height: 24, decoration: BoxDecoration(
            color: GapinoTheme.choices[selected]!, shape: BoxShape.circle,
            border: Border.all(color: Colors.white70, width: 1.5),
          )),
        ]),
      ),
      const Text('رنگ انتخابی در دکمه‌ها، نشانگرهای پیشرفت، کنترل‌ها و قاب‌های اصلی اعمال می‌شود؛ زمینه تیره و هویت قرمز و طلایی گپینو حفظ می‌شود.',
        style: TextStyle(color: Colors.white60, height: 1.6, fontSize: 12)),
    ])),
  ]);
}

String _achievementRequirement(String id) {
  switch (id) {
    case 'badge_focus': return 'با پایان اولین بازی';
    case 'badge_logic': return 'با رسیدن امتیاز کل به ۱۰۰';
    case 'badge_streak': return 'با انجام ۵ بازی';
    case 'badge_star': return 'با رسیدن امتیاز کل به ۵۰۰';
    case 'badge_mind_perfect': return 'سه دور بی‌نقص در اتاق ذهن';
    case 'badge_brain_perfect': return 'سه دور بی‌نقص در نبرد نخبگان';
    case 'badge_mind_streak': return 'چهار پاسخ صحیح پیاپی در اتاق ذهن';
    case 'badge_brain_streak': return 'چهار پاسخ صحیح پیاپی در نبرد نخبگان';
    default: return 'با پیشرفت در بازی‌ها';
  }
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final String _ownerId;
  bool get _isCurrentOwner =>
      mounted && Supabase.instance.client.auth.currentUser?.id == _ownerId;

  String _displayName = 'عضو گپینو';
  String _bio = 'هنوز توضیحی برای پروفایل ثبت نشده است.';
  bool _profileLoaded = false;
  bool _profileSaving = false;

  @override
  void initState() {
    super.initState();
    _ownerId = _requireAccountOwnerId();
    _loadLocalProfile();
  }

  Future<void> _loadLocalProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_isCurrentOwner) return;
      setState(() {
        _displayName = prefs.getString(_accountPreferenceKeyForUser('gapino_profile_display_name', _ownerId)) ?? 'عضو گپینو';
        _bio = prefs.getString(_accountPreferenceKeyForUser('gapino_profile_bio', _ownerId)) ?? 'هنوز توضیحی برای پروفایل ثبت نشده است.';
        _profileLoaded = true;
      });
    } catch (_) {
      if (_isCurrentOwner) setState(() => _profileLoaded = true);
    }
  }

  Future<void> _editLocalProfile() async {
    final nameController = TextEditingController(text: _displayName == 'عضو گپینو' ? '' : _displayName);
    final bioController = TextEditingController(text: _bio == 'هنوز توضیحی برای پروفایل ثبت نشده است.' ? '' : _bio);
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: panel,
        title: const Text('ویرایش یادداشت پروفایل محلی', style: TextStyle(color: gold)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nameController, maxLength: 30,
            decoration: const InputDecoration(labelText: 'نام نمایشی محلی', hintText: 'فقط روی همین دستگاه ذخیره می‌شود')),
          const SizedBox(height: 8),
          TextField(controller: bioController, maxLength: 120, maxLines: 3,
            decoration: const InputDecoration(labelText: 'معرفی محلی', hintText: 'این متن در پروفایل عمومی منتشر نمی‌شود')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('انصراف')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, [
            nameController.text.trim(), bioController.text.trim(),
          ]), child: const Text('ذخیره')),
        ],
      ),
    );
    nameController.dispose();
    bioController.dispose();
    if (result == null || !_isCurrentOwner) return;
    final nextName = result[0].isEmpty ? 'عضو گپینو' : result[0];
    final nextBio = result[1].isEmpty ? 'هنوز توضیحی برای پروفایل ثبت نشده است.' : result[1];
    setState(() => _profileSaving = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final previousName = prefs.getString(_accountPreferenceKeyForUser('gapino_profile_display_name', _ownerId));
      final previousBio = prefs.getString(_accountPreferenceKeyForUser('gapino_profile_bio', _ownerId));
      final nameSaved = await prefs.setString(_accountPreferenceKeyForUser('gapino_profile_display_name', _ownerId), nextName);
      final bioSaved = nameSaved && await prefs.setString(_accountPreferenceKeyForUser('gapino_profile_bio', _ownerId), nextBio);
      if (!nameSaved || !bioSaved) {
        if (previousName == null) {
          await prefs.remove(_accountPreferenceKeyForUser('gapino_profile_display_name', _ownerId));
        } else {
          await prefs.setString(_accountPreferenceKeyForUser('gapino_profile_display_name', _ownerId), previousName);
        }
        if (previousBio == null) {
          await prefs.remove(_accountPreferenceKeyForUser('gapino_profile_bio', _ownerId));
        } else {
          await prefs.setString(_accountPreferenceKeyForUser('gapino_profile_bio', _ownerId), previousBio);
        }
        if (!_isCurrentOwner) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ اطلاعات پروفایل کامل نشد؛ اطلاعات قبلی حفظ شد.'),
        ));
        return;
      }
      if (!_isCurrentOwner) return;
      setState(() {
        _displayName = nextName;
        _bio = nextBio;
      });
    } catch (_) {
      if (_isCurrentOwner) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('ذخیرهٔ پروفایل با خطا روبه‌رو شد.'),
        ));
      }
    } finally {
      if (_isCurrentOwner) setState(() => _profileSaving = false);
    }
  }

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

  String _profileStyleTitle(String? id, {required String fallback}) {
    final matches = _gapinoProfileStyles.where((item) => item.id == id);
    return matches.isEmpty ? fallback : matches.first.title;
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
    const PageTitle('پروفایل کاربری', 'اطلاعات محلی ذخیره‌شده روی این دستگاه'),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('اطلاعات پایه', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 16)),
      const SizedBox(height: 6),
      Text(_profileLoaded ? _displayName : 'در حال بارگذاری پروفایل…',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      const SizedBox(height: 4),
      Text(_bio, style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.5)),
      const SizedBox(height: 10),
      Align(alignment: Alignment.centerLeft, child: OutlinedButton.icon(
        onPressed: !_profileLoaded || _profileSaving ? null : _editLocalProfile,
        icon: const Icon(Icons.edit_outlined, size: 17),
        label: Text(_profileSaving ? 'در حال ذخیره…' : 'ویرایش اطلاعات محلی'),
      )),
      const Text('این اطلاعات فعلاً فقط روی همین دستگاه ذخیره می‌شوند.',
        style: TextStyle(color: Colors.white38, fontSize: 10)),
    ])),
    PremiumCard(child: ValueListenableBuilder<String?>(
      valueListenable: GameScore.equippedFrame,
      builder: (context, frame, _) => ValueListenableBuilder<String?>(
        valueListenable: GameScore.equippedBadge,
        builder: (context, badge, _) => ValueListenableBuilder<String?>(
          valueListenable: GameScore.equippedCosmetic,
          builder: (context, titleId, _) {
            final frameColors = <String, Color>{
              'frame_ruby': const Color(0xFFE34D68),
              'frame_gold': const Color(0xFFD6AD55),
              'frame_royal': const Color(0xFF9AADE0),
              'frame_aurora': const Color(0xFFC19BEA),
            };
            final frameColor = frameColors[frame] ?? Theme.of(context).colorScheme.primary;
            final titleMatches = _gapinoCosmetics.where((item) => item.id == titleId).toList();
            final title = titleMatches.isEmpty ? null : titleMatches.first.title;
            final badgeMatches = _gapinoProfileStyles.where((item) => item.id == badge).toList();
            final badgeItem = badgeMatches.isEmpty ? null : badgeMatches.first;
            final frameMatches = _gapinoProfileStyles.where((item) => item.id == frame).toList();
            final frameTitle = frameMatches.isEmpty ? 'ویژه' : frameMatches.first.title;
            final styleLabels = [
              if (frame != null) 'قاب: $frameTitle',
              if (badgeItem != null) 'نشان: ${badgeItem.title}',
            ].join('  •  ');
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  colors: [Color(0xCC282126), Color(0xCC151619)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                border: Border.all(color: frame == null ? Colors.white24 : frameColor, width: frame == null ? 1 : 3),
                boxShadow: [BoxShadow(color: frameColor.withOpacity(frame == null ? 0.08 : 0.28), blurRadius: 18)],
              ),
              child: Column(children: [
                Stack(clipBehavior: Clip.none, children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: frameColor, width: frame == null ? 1.5 : 3)),
                    child: const CircleAvatar(
                      radius: 38,
                      backgroundColor: Color(0xFF343238),
                      child: Icon(Icons.person, size: 42, color: Colors.white70),
                    ),
                  ),
                  if (badgeItem != null)
                    Positioned(right: -5, bottom: -3, child: CircleAvatar(
                      radius: 15, backgroundColor: const Color(0xFF211B20),
                      child: Icon(badgeItem.icon, size: 17, color: gold),
                    )),
                ]),
                const SizedBox(height: 12),
                Text(_displayName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                const SizedBox(height: 4),
                Text(title ?? 'عضو گپینو', style: TextStyle(color: frameColor, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(_bio, textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 11, height: 1.5)),
                const SizedBox(height: 8),
                Text(
                  styleLabels.isEmpty ? 'قاب و نشان دلخواهت را از فروشگاه انتخاب کن' : styleLabels,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ]),
            );
          },
        ),
      ),
    )),
    PremiumCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('ظاهر پروفایل', style: TextStyle(color: gold, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      ValueListenableBuilder<String?>(
        valueListenable: GameScore.equippedFrame,
        builder: (context, frame, _) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.crop_square, color: Theme.of(context).colorScheme.primary),
          title: const Text('قاب فعال'),
          subtitle: Text(_profileStyleTitle(frame, fallback: 'بدون قاب ویژه')),
          trailing: frame == null ? null : TextButton(
            onPressed: () => GameScore.equipProfileStyle('frame', null),
            child: const Text('برداشتن'),
          ),
        ),
      ),
      ValueListenableBuilder<String?>(
        valueListenable: GameScore.equippedBadge,
        builder: (context, badge, _) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.military_tech, color: Theme.of(context).colorScheme.primary),
          title: const Text('نشان فعال'),
          subtitle: Text(_profileStyleTitle(badge, fallback: 'بدون نشان ویژه')),
          trailing: badge == null ? null : TextButton(
            onPressed: () => GameScore.equipProfileStyle('badge', null),
            child: const Text('برداشتن'),
          ),
        ),
      ),
    ])),
    PremiumCard(child: ValueListenableBuilder<String?>(
      valueListenable: GameScore.equippedCosmetic,
      builder: (context, equipped, _) {
        final title = _gapinoCosmetics.where((item) => item.id == equipped).map((item) => item.title).toList();
        return Row(children: [
          const Icon(Icons.workspace_premium, color: gold, size: 28),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('عنوان پروفایل', style: TextStyle(color: Colors.white60, fontSize: 12)),
            Text(title.isEmpty ? 'بدون عنوان ویژه' : title.first,
              style: const TextStyle(color: gold, fontSize: 17, fontWeight: FontWeight.bold)),
          ])),
          if (equipped != null) TextButton(
            onPressed: () => GameScore.equipCosmetic(null),
            child: const Text('برداشتن'),
          ),
        ]);
      },
    )),
    PremiumCard(child: ValueListenableBuilder<Set<String>>(
      valueListenable: GameScore.unlockedAchievementBadges,
      builder: (context, unlocked, _) {
        final achievementItems = _gapinoProfileStyles.where((item) => item.id.startsWith('badge_')).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('نشان‌های دستاورد', style: TextStyle(color: gold, fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 5),
          const Text('این نشان‌ها با پیشرفت واقعی در بازی‌ها آزاد می‌شوند و خریدنی نیستند.', style: TextStyle(color: Colors.white60, height: 1.5, fontSize: 12)),
          const SizedBox(height: 10),
          ...achievementItems.map((item) {
            final earned = unlocked.contains(item.id);
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: earned ? gold.withValues(alpha: 0.18) : Colors.white10,
                  child: Icon(item.icon, size: 18, color: earned ? gold : Colors.white30),
                ),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(item.title, style: TextStyle(color: earned ? Colors.white : Colors.white60, fontWeight: FontWeight.w600)),
                  Text(_achievementRequirement(item.id), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                ])),
                Icon(earned ? Icons.verified : Icons.lock_outline, color: earned ? gold : Colors.white30, size: 19),
              ]),
            );
          }),
        ]);
      },
    )),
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
        _profileItem(Icons.language, 'مدرس زبان انگلیسی'),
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
      const Text('گپینو؛ یک هویت تازه',
        textAlign: TextAlign.center, style: TextStyle(height: 1.8)),
      const SizedBox(height: 12),
      const Text('PLAY • LEARN • GROW',
        style: TextStyle(letterSpacing: 2, color: gold, fontWeight: FontWeight.bold)),
    ])),
    const SizedBox(height: 20),
  ]);
}
