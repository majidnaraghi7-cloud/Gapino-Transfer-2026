import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class GameProgressService {
  GameProgressService._();
  static final instance = GameProgressService._();

  String _storageKey(String gameKey, {String? userId}) =>
      userId == null
          ? 'gapino_game_progress_$gameKey'
          : 'gapino_game_progress_user_${userId}_$gameKey';

  Future<Map<String, dynamic>> load(String gameKey, {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey(gameKey, userId: userId));
    if (raw == null) return {'played': 0, 'best': 0, 'total': 0};
    try { return Map<String, dynamic>.from(jsonDecode(raw) as Map); }
    catch (_) { return {'played': 0, 'best': 0, 'total': 0}; }
  }

  Future<void> saveResult(String gameKey, int score, {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = await load(gameKey, userId: userId);
    final played = (progress['played'] as num? ?? 0).toInt() + 1;
    final previousBest = (progress['best'] as num? ?? 0).toInt();
    final best = previousBest > score ? previousBest : score;
    final total = (progress['total'] as num? ?? 0).toInt() + score;
    await prefs.setString(_storageKey(gameKey, userId: userId), jsonEncode({
      'played': played, 'best': best, 'total': total,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    }));
  }
}
