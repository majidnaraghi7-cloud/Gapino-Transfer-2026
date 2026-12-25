# Gapino — Current Project Baseline

**Repository:** `majidnaraghi7-cloud/Gapino-Transfer-2026`  
**Active development branch:** `design/no-ci-completion`  
**Default branch:** `main` (do not modify or merge without the user's explicit approval)

## 1. Work priority and sequence

The current priority is to complete the two approved games first. Only after their agreed functionality and source review are complete should the broader app's visual redesign proceed.

During this development phase, do not run or record app executions, automated tests, Flutter analysis, builds or APK generation. Source inspection and code/documentation edits are allowed. The final QA/build/device phase is deferred until the user explicitly authorizes it. Never describe source review as a successful runtime test.

## 2. Exactly two active games

The only approved games are:

1. **Mind Room (اتاق ذهن)**
2. **Brain Arena (نبرد نخبگان)**

Do not add new games or restore legacy games. The following unused game modules have been removed from the active branch: Speed Race, Mystery Case, Action Games, Code Breaker and Extra Games. The two approved game experiences are implemented in `lib/games/mind_arena.dart` and surfaced from `lib/main.dart`.

## 3. Question banks and progression

- Stages 1–5: 8 questions per stage, 40 introductory questions per game.
- Stages 6–10: 8 new advanced questions per stage, 40 additional questions per game.
- Total authored content: 80 questions per game; 160 across both games.
- Stage names 6–10: راهبردگر، تحلیلگر، استاد بزرگ، فرمانده ذهن، اسطوره.
- Stage 11 onward: offline parameterized question generation using reviewed templates; it is a personal endless path, not an online leaderboard.
- Each game has separate local progress: completed sessions, best round score, cumulative points, perfect rounds, best streak, correct answers and total answered questions.
- Stage-5 and stage-10 checkpoints are captured locally at the corresponding progression boundaries (10 and 35 completed sessions) with score, accuracy, perfect-round and streak summaries; each snapshot is persisted independently.
- Stage entry and replays are free. Coins are not spent to unlock stages.

## 4. Game-specific behavior

### Mind Room
- Logic and reasoning question rounds.
- Sequence-memory mode with 3–12 symbols depending on stage.
- Optional untimed memory practice: the player manually hides the sequence before answering.

### Brain Arena
- Multi-skill question rounds and a 12-second timed duel.
- The opponent is a local probability-based simulation, not a human player, online service or independent AI.
- From stage 7 onward, the timed-mode speed bonus is capped lower so accuracy matters more.
- From stage 8, accurate answers can earn a transparent +3 comeback bonus while the player remains behind; cumulative comeback points are shown in the score breakdown.
- Endless generated prompts are compared against a per-game persisted recent-history list (last 40 prompts) to reduce immediate repeats.

## 5. Current code-level work and limits

Implemented in the active branch:
- Both 80-question banks integrated into the game source and aligned with their Markdown reference banks.
- Stage progression through 10 and a parameterized endless path after stage 10.
- Free stage progression, local simulated opponent scaling, untimed memory practice, cumulative accuracy tracking and stage checkpoint markers.
- Separate per-game local score/progress records.
- Removal of unused legacy game modules outside the approved two-game scope.

Not yet verified:
- No app execution, test suite, analyzer, APK build or physical-device check has been run in this phase.
- Endless-question anti-repeat history, stage-8 comeback scoring and archived stage-5/stage-10 checkpoint snapshots have been implemented in source; final runtime verification remains deferred.
- No production backend, online multiplayer, cloud sync, verified payment service or server-side wallet is established by these game changes.

## 6. Git and change-control rules

- Continue source changes only on `design/no-ci-completion`.
- Keep `main` untouched until explicit user approval.
- Check GitHub Actions before every commit; do not commit while a workflow is active.
- Report only commits and changes that are actually verified in the repository.
- Do not claim release readiness or device correctness before the authorized final QA phase.
