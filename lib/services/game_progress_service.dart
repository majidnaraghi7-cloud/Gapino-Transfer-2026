import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class GameProgressService {
  GameProgressService._();
  static final instance = GameProgressService._();

  Future<Map<String, dynamic>> load(String gameKey) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('gapino_game_progress_' + gameKey);
    if (raw == null) return {'played': 0, 'best': 0, 'total': 0};
    try { return Map<String, dynamic>.from(jsonDecode(raw) as Map); }
    catch (_) { return {'played': 0, 'best': 0, 'total': 0}; }
  }

  Future<void> saveResult(String gameKey, int score) async {
    final prefs = await SharedPreferences.getInstance();
    final progress = await load(gameKey);
    final played = (progress['played'] as num? ?? 0).toInt() + 1;
    final previousBest = (progress['best'] as num? ?? 0).toInt();
    final best = previousBest > score ? previousBest : score;
    final total = (progress['total'] as num? ?? 0).toInt() + score;
    await prefs.setString('gapino_game_progress_' + gameKey, jsonEncode({
      'played': played, 'best': best, 'total': total,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    }));
  }
}
