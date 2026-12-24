import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/games/mystery_case_progress_store.dart';
import 'package:gapino/games/mystery_case_engine.dart';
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

  group('raceLaneAfterSwipe', () {
    test('accepts a short fast flick to the right', () {
      expect(raceLaneAfterSwipe(lane: 1, distance: -12, velocity: -420), 2);
    });
    test('accepts a deliberate swipe even when release velocity is low', () {
      expect(raceLaneAfterSwipe(lane: 1, distance: 45, velocity: 80), 0);
    });
    test('ignores a short slow movement', () {
      expect(raceLaneAfterSwipe(lane: 1, distance: 12, velocity: 120), 1);
    });
    test('never moves outside the three available lanes', () {
      expect(raceLaneAfterSwipe(lane: 2, distance: -80, velocity: -500), 2);
      expect(raceLaneAfterSwipe(lane: 0, distance: 80, velocity: 500), 0);
    });
  });

  group('MysteryCaseEngine', () {
    test('does not allow connecting evidence before both clues are found', () {
      const engine = MysteryCaseEngine();
      expect(engine.connectEvidence('timeline').connectedLinks, isEmpty);
      expect(engine.evaluate(), MysteryOutcome.incomplete);
    });
    test('unlocks a link only after its required evidence is collected', () {
      final engine = const MysteryCaseEngine()
          .collectEvidence('broken_glass').collectEvidence('burned_letter');
      expect(engine.availableLinks, contains('timeline'));
      expect(engine.connectEvidence('timeline').connectedLinks, contains('timeline'));
    });
    test('unlocks interviews only when their required clue is collected', () {
      const engine = MysteryCaseEngine();
      expect(engine.availableInterviews, isEmpty);
      expect(engine.collectEvidence('brass_key').availableInterviews, contains('archivist'));
    });
    test('cannot accuse a suspect before interviewing them', () {
      final engine = const MysteryCaseEngine().selectSuspect('archivist');
      expect(engine.suspectId, isNull);
    });
    test('requires a conclusion and at least one evidence link', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) { engine = engine.collectEvidence(clue); }
      engine = engine.interviewSuspect('archivist').selectSuspect('archivist');
      expect(engine.evaluate(), MysteryOutcome.incomplete);
    });
    test('awards full score only for correct suspect and all evidence links', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) { engine = engine.collectEvidence(clue); }
      for (final link in MysteryCaseEngine.linkRequirements.keys) { engine = engine.connectEvidence(link); }
      engine = engine.interviewSuspect('archivist').selectSuspect('archivist');
      expect(engine.evaluate(), MysteryOutcome.correct);
      expect(engine.outcomeScore, 100);
    });
    test('gives partial score for a correct but incomplete deduction', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) { engine = engine.collectEvidence(clue); }
      engine = engine.connectEvidence('timeline')
          .interviewSuspect('archivist').selectSuspect('archivist');
      expect(engine.evaluate(), MysteryOutcome.partial);
      expect(engine.outcomeScore, 45);
    });
    test('higher mystery stages require more connected evidence before completion', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) {
        engine = engine.collectEvidence(clue);
      }
      engine = engine.connectEvidence('timeline')
          .connectEvidence('access')
          .interviewSuspect('archivist')
          .selectSuspect('archivist');
      expect(engine.evaluate(difficulty: 3), MysteryOutcome.partial);
      expect(engine.evaluate(difficulty: 4), MysteryOutcome.incomplete);
      engine = engine.connectEvidence('trace');
      expect(engine.evaluate(difficulty: 4), MysteryOutcome.correct);
    });

    test('round-trips saved evidence, links, interviews, and suspect choice', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) {
        engine = engine.collectEvidence(clue);
      }
      engine = engine.connectEvidence('timeline')
          .interviewSuspect('archivist').selectSuspect('archivist');
      final restored = MysteryCaseEngine.fromMap(engine.toMap());
      expect(restored.collectedEvidence, engine.collectedEvidence);
      expect(restored.connectedLinks, engine.connectedLinks);
      expect(restored.interviewedSuspects, engine.interviewedSuspects);
      expect(restored.suspectId, engine.suspectId);
      expect(restored.evaluate(), engine.evaluate());
    });

    test('ignores unknown values when restoring an old or damaged save', () {
      final restored = MysteryCaseEngine.fromMap({
        'collectedEvidence': ['brass_key', 'unknown_clue'],
        'connectedLinks': ['access', 'unknown_link'],
        'interviewedSuspects': ['guard', 'unknown_person'],
        'suspectId': 'unknown_person',
      });
      expect(restored.collectedEvidence, {'brass_key'});
      expect(restored.connectedLinks, isEmpty);
      expect(restored.interviewedSuspects, isEmpty);
      expect(restored.suspectId, isNull);
    });

    test('stores and reloads a checkpoint on device preferences', () async {
      SharedPreferences.setMockInitialValues({});
      final store = MysteryCaseProgressStore(ownerId: 'account-a');
      var engine = const MysteryCaseEngine()
          .collectEvidence('brass_key')
          .interviewSuspect('archivist');
      await store.save(
        engine: engine,
        solved: false,
        outcome: null,
      );
      final saved = await store.load();
      expect(saved, isNotNull);
      final restored = MysteryCaseEngine.fromMap(
        Map<String, dynamic>.from(saved!['engine'] as Map),
      );
      expect(restored.collectedEvidence, {'brass_key'});
      expect(restored.interviewedSuspects, {'archivist'});
      await store.clear();
      expect(await store.load(), isNull);
    });


    test('keeps Mystery Case progress isolated between accounts', () async {
      SharedPreferences.setMockInitialValues({});
      final accountA = MysteryCaseProgressStore(ownerId: 'account-a');
      final accountB = MysteryCaseProgressStore(ownerId: 'account-b');
      final engine = const MysteryCaseEngine().collectEvidence('brass_key');

      await accountA.save(engine: engine, solved: false, outcome: null);
      expect(await accountA.load(), isNotNull);
      expect(await accountB.load(), isNull);

      await accountB.save(
        engine: const MysteryCaseEngine(),
        solved: false,
        outcome: null,
      );
      await accountA.clear();

      expect(await accountA.load(), isNull);
      expect(await accountB.load(), isNotNull);
    });

    test('drops impossible progress when a save contains invalid dependencies', () {
      final restored = MysteryCaseEngine.fromMap({
        'collectedEvidence': ['brass_key'],
        'connectedLinks': ['timeline', 'access'],
        'interviewedSuspects': ['archivist', 'guard'],
        'suspectId': 'archivist',
      });
      expect(restored.connectedLinks, isEmpty);
      expect(restored.interviewedSuspects, {'archivist'});
      expect(restored.suspectId, 'archivist');
    });

    test('rejects an unsupported accusation without awarding points', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) { engine = engine.collectEvidence(clue); }
      engine = engine.connectEvidence('timeline')
          .interviewSuspect('guard').selectSuspect('guard');
      expect(engine.evaluate(), MysteryOutcome.incorrect);
      expect(engine.outcomeScore, 0);
    });
  });
}
