import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/main.dart';
import 'package:gapino/services/game_progress_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('local game account isolation', () {
    test('practice balance and score are loaded separately per account', () async {
      SharedPreferences.setMockInitialValues({
        'gapino_user_account-a_coins': 88,
        'gapino_user_account-a_game_total': 45,
        'gapino_user_account-a_game_best': 30,
        'gapino_user_account-a_game_played': 3,
        'gapino_user_account-a_unlocked_stages': ['mind_room|2'],
        'gapino_user_account-b_coins': 140,
        'gapino_user_account-b_game_total': 12,
        'gapino_user_account-b_unlocked_stages': ['brain_arena|2'],
      });

      await GameScore.loadCoins(userId: 'account-a');
      expect(GameScore.coins, 88);
      expect(GameScore.total, 45);
      expect(GameScore.best, 30);
      expect(GameScore.played, 3);
      expect(GameScore.unlockedStages, contains('mind_room|2'));
      expect(GameScore.unlockedStages, isNot(contains('brain_arena|2')));

      await GameScore.loadCoins(userId: 'account-b');
      expect(GameScore.coins, 140);
      expect(GameScore.total, 12);
      expect(GameScore.best, 0);
      expect(GameScore.played, 0);
      expect(GameScore.unlockedStages, contains('brain_arena|2'));
      expect(GameScore.unlockedStages, isNot(contains('mind_room|2')));
    });

    test('game score writes stay in the active account namespace', () async {
      SharedPreferences.setMockInitialValues({});
      await GameScore.loadCoins(userId: 'account-a');

      GameScore.add(30);
      await Future<void>.delayed(Duration.zero);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('gapino_user_account-a_coins'), 123);
      expect(prefs.getInt('gapino_user_account-b_coins'), isNull);

      await GameScore.loadCoins(userId: 'account-b');
      expect(GameScore.coins, 120);
    });

    test('game progress is isolated between accounts', () async {
      SharedPreferences.setMockInitialValues({});
      final service = GameProgressService.instance;
      await service.saveResult('mind_room', 25, userId: 'account-a');

      final accountA = await service.load('mind_room', userId: 'account-a');
      final accountB = await service.load('mind_room', userId: 'account-b');

      expect(accountA['played'], 1);
      expect(accountA['best'], 25);
      expect(accountA['total'], 25);
      expect(accountB, {'played': 0, 'best': 0, 'total': 0});
    });

    test('legacy guest progress keys remain readable', () async {
      SharedPreferences.setMockInitialValues({
        'gapino_game_progress_mind_room':
            '{"played":2,"best":40,"total":65}',
      });

      final progress = await GameProgressService.instance.load('mind_room');
      expect(progress['played'], 2);
      expect(progress['best'], 40);
      expect(progress['total'], 65);
    });
  });
}
