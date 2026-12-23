import 'package:flutter_test/flutter_test.dart';
import 'package:gapino/games/real_3d_games.dart';

void main() {
  group('raceScoreReward', () {
    test('does not award points when the player crashes', () {
      expect(raceScoreReward(completed: false, score: 240), 0);
    });

    test('awards the earned score after reaching the finish line', () {
      expect(raceScoreReward(completed: true, score: 240), 240);
    });

    test('does not create a reward when no score was earned', () {
      expect(raceScoreReward(completed: true, score: 0), 0);
    });
  });
}
