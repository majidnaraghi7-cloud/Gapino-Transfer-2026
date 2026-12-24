import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gapino/games/mystery_case_progress_store.dart';
import 'package:gapino/games/mystery_case_engine.dart';
import 'package:gapino/games/real_3d_games.dart';

void main() {
  group('racePassReward', () {
    test('rewards a close controlled pass more than a distant pass', () {
      expect(
        racePassReward(combo: 1, laneDistance: 1),
        greaterThan(racePassReward(combo: 1, laneDistance: 2)),
      );
    });

    test('does not award points for a collision or invalid lane distance', () {
      expect(racePassReward(combo: 5, laneDistance: 0), 0);
      expect(racePassReward(combo: 5, laneDistance: 3), 0);
    });

    test('caps combo contribution to keep pass rewards bounded', () {
      expect(
        racePassReward(combo: 80, laneDistance: 1),
        racePassReward(combo: 8, laneDistance: 1),
      );
    });

    test('does not let negative combo reduce the base reward', () {
      expect(racePassReward(combo: -4, laneDistance: 2), 30);
    });
  });

  group('raceBestScore', () {
    test('keeps the previous record when a run scores less', () {
      expect(raceBestScore(current: 120, previous: 250), 250);
    });

    test('replaces the record when a completed run scores more', () {
      expect(raceBestScore(current: 310, previous: 250), 310);
    });

    test('keeps an equal record stable', () {
      expect(raceBestScore(current: 250, previous: 250), 250);
    });
  });

  group('Mystery Case reward submission guard', () {
    test('allows one valid submission before the case is solved', () {
      expect(
        canSubmitMysteryResult(
          solved: false,
          progressLoading: false,
          outcome: MysteryOutcome.correct,
        ),
        isTrue,
      );
    });

    test('blocks duplicate submissions after solving', () {
      expect(
        canSubmitMysteryResult(
          solved: true,
          progressLoading: false,
          outcome: MysteryOutcome.correct,
        ),
        isFalse,
      );
    });

    test('blocks submission while progress is restoring or incomplete', () {
      expect(
        canSubmitMysteryResult(
          solved: false,
          progressLoading: true,
          outcome: MysteryOutcome.correct,
        ),
        isFalse,
      );
      expect(
        canSubmitMysteryResult(
          solved: false,
          progressLoading: false,
          outcome: MysteryOutcome.incomplete,
        ),
        isFalse,
      );
    });
  });

  group('mysteryCaseRewardAfterSave', () {
    test('releases points only after a successful checkpoint save', () {
      expect(mysteryCaseRewardAfterSave(persisted: true, score: 120), 120);
      expect(mysteryCaseRewardAfterSave(persisted: false, score: 120), 0);
      expect(mysteryCaseRewardAfterSave(persisted: true, score: 0), 0);
      expect(mysteryCaseRewardAfterSave(persisted: true, score: -5), 0);
    });
  });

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

  group('MysteryCaseProgressStore account isolation', () {
    test('stores checkpoints under separate account keys', () async {
      SharedPreferences.setMockInitialValues({});
      final first = MysteryCaseProgressStore(ownerId: 'account-a');
      final second = MysteryCaseProgressStore(ownerId: 'account-b');
      final engineA = const MysteryCaseEngine().collectEvidence('brass_key');
      final engineB = const MysteryCaseEngine().collectEvidence('burned_letter');
      await first.save(engine: engineA, solved: false, outcome: null);
      await second.save(engine: engineB, solved: false, outcome: null);
      final savedA = await first.load();
      final savedB = await second.load();
      expect(
        MysteryCaseEngine.fromMap(Map<String, dynamic>.from(savedA!['engine'] as Map)).collectedEvidence,
        {'brass_key'},
      );
      expect(
        MysteryCaseEngine.fromMap(Map<String, dynamic>.from(savedB!['engine'] as Map)).collectedEvidence,
        {'burned_letter'},
      );
    });
  });

  group('MysteryCaseEngine progress', () {
    test('starts at zero and increases as investigation steps are completed', () {
      var engine = const MysteryCaseEngine();
      expect(engine.progressPercent, 0);
      engine = engine.collectEvidence('brass_key');
      expect(engine.progressPercent, greaterThan(0));
      engine = engine.interviewSuspect('archivist');
      expect(engine.progressPercent, greaterThan(10));
    });

    test('reaches one hundred only after all investigation stages and selection', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) {
        engine = engine.collectEvidence(clue);
      }
      for (final link in MysteryCaseEngine.linkRequirements.keys) {
        engine = engine.connectEvidence(link);
      }
      for (final suspect in MysteryCaseEngine.interviewRequirements.keys) {
        engine = engine.interviewSuspect(suspect);
      }
      expect(engine.progressPercent, 90);
      engine = engine.selectSuspect('archivist');
      expect(engine.progressPercent, 100);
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
    test('requires every suspect interview before evaluating a conclusion', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) {
        engine = engine.collectEvidence(clue);
      }
      for (final link in MysteryCaseEngine.linkRequirements.keys) {
        engine = engine.connectEvidence(link);
      }
      engine = engine.interviewSuspect('archivist').selectSuspect('archivist');
      expect(engine.evaluate(), MysteryOutcome.incomplete);
    });

    test('awards the higher partial score when two evidence links support the deduction', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) {
        engine = engine.collectEvidence(clue);
      }
      engine = engine.connectEvidence('timeline').connectEvidence('access');
      for (final suspect in MysteryCaseEngine.interviewRequirements.keys) {
        engine = engine.interviewSuspect(suspect);
      }
      engine = engine.selectSuspect('archivist');
      expect(engine.evaluate(), MysteryOutcome.partial);
      expect(engine.outcomeScore, 70);
    });

    test('gives partial score for a correct but incomplete deduction', () {
      var engine = const MysteryCaseEngine();
      for (final clue in MysteryCaseEngine.evidenceIds) { engine = engine.collectEvidence(clue); }
      engine = engine.connectEvidence('timeline')
          .interviewSuspect('archivist').selectSuspect('archivist');
      expect(engine.evaluate(), MysteryOutcome.partial);
      expect(engine.outcomeScore, 45);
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
      final store = MysteryCaseProgressStore();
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
