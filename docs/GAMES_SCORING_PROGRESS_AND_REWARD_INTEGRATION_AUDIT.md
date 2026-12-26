# Gapino — Games, Scoring, Progress and Reward Integration Readiness Audit

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: read-only inspection of `lib/main.dart`, `lib/games/mind_arena.dart`, the existing game reviews and release-readiness matrix.

## Executive summary

The active product scope is two primary games: Mind Room (`mind_room`) and Brain Arena (`brain_arena`). The source and prior static reviews document substantial local gameplay: fixed question banks, ten authored stages, an endless generator, per-game progress, checkpoints, achievements and a timed opponent-style mode.

The main remaining issue is not absence of all gameplay. It is the boundary between a local single-device game and a reliable, account-bound, competitive/reward-bearing product. Progress, scores, question history and Gold are local; no authenticated game-progress or reward synchronization is connected. Several correctness and recovery defects are already confirmed by source review.

## Confirmed implementation

- The two primary games have separate `GameProgress` records.
- The reviewed content inventory documents 80 authored questions per game, arranged as ten stages of eight questions, with four answer choices per question.
- The source contains an endless question-generation path after the authored stages.
- Stage progression is based on completed-round milestones and continues in five-round increments after the authored milestone list.
- Local statistics include completed rounds, best per-game round score, cumulative score, perfect rounds, best streak, correct answers and total questions.
- Local checkpoint snapshots are intended at the Stage 5 and Stage 10 milestones.
- Achievement badges are derived from local game statistics.
- The visible Brain Arena opponent mode is an in-app simulated opponent, not a live network opponent.
- KnowledgePage is a separate local ten-question quiz path and its opponent score is generated randomly; it is not evidence of a real multiplayer service.

## Findings and blockers

### GAME-01 — Progress and rewards are device-local

`GameScore.loadCoins`, `recordGame`, local question history and the Gold wallet use SharedPreferences. The inspected game screens do not connect to an authenticated server progress API or Supabase reward RPC.

**Impact:** progress can be lost on reinstall/app-data clear, is not shared across devices, and cannot be trusted for public leaderboards or economic rewards.

**Required direction:** keep local progress as a cache/practice record; after canonical identity/session integration, introduce server-owned session records and reward claims with stable event IDs, idempotency, ownership checks and deterministic replay.

### GAME-02 — Shared score recorder accepts unbounded/inconsistent metrics

`GameScore.recordGame` checks only the game ID. It does not validate non-negative points, perfect-round counts, streaks, answer counts, or `correctAnswers <= totalQuestions`. It updates progress and then calls `add(points)`.

**Impact:** unexpected callers or corrupted local state can persist nonsensical totals. This is a defensive boundary gap; the audit does not claim a normal visible UI exploit.

**Required direction:** define mode-aware metric bounds, validate the entire record before mutation, reject inconsistent statistics, and make the server authoritative for competitive values.

### GAME-03 — Zero/negative points still award at least one Gold

`GameScore.add` calculates `max(1, points ~/ 10)`; zero or negative input therefore awards one Gold.

**Impact:** the shared reward boundary has an incorrect edge case even though reviewed normal game callbacks currently calculate non-negative scores.

**Required direction:** reject invalid score events or award zero for non-positive points. Keep economic reward calculation on the trusted server.

### GAME-04 — Global “best score” and “games played” have inconsistent meanings

The global `best` value is updated from cumulative `total`, so the UI label “best record” does not mean best single-round score. Global `played` increments inside `add()`, which is called at different granularities by legacy mini-games and the KnowledgePage. The two primary games separately call `recordGame()` once per completed round.

**Impact:** dashboard/profile statistics and achievement thresholds can mix lifetime total, best round and reward-event counts.

**Required direction:** separate `recordCompletedSession`, `recordScore` and `issueReward`; use a stable session ID to count a completed game exactly once. Rename or replace the global best metric so the label matches its semantics.

### GAME-05 — Checkpoint writes can be partially accepted as successful

The checkpoint writer performs seven separate SharedPreferences writes without checking each returned boolean. The reader accepts a checkpoint if the `played` key exists and defaults missing fields to zero.

**Impact:** a partial write can be treated as a valid checkpoint with fabricated zero-valued fields.

**Required direction:** write one versioned serialized checkpoint record, validate schema and numeric invariants on read, and publish the checkpoint only after successful persistence. Keep recovery behavior explicit when a record is malformed or incomplete.

### GAME-06 — Stage unlock helper reports success without confirming persistence

`unlockStage` adds a key to memory, writes the list without checking the result and returns true. It accepts arbitrary game/stage inputs, and the `amount` parameter is unused. No active call site was established in the reviewed source.

**Impact:** this is a disconnected, misleading persistence API and should not be mistaken for the actual progression source.

**Required direction:** either retire the unused helper or replace it with a validated, tested progression contract. Preserve the existing product rule that normal stage progression does not consume Gold.

### GAME-07 — Question content and endless generator have known defects

The static question review confirms:
- One Stage 7 Mind Room explanation says “subtract 2” while the worked sequence and correct answer use “add 2”.
- The endless percentage generator uses integer division for selected amount/percentage combinations, truncating fractional increases while presenting the percentage as exact.
- The Brain Arena result card renders the comeback bonus label twice in one result path.
- Endless difficulty parameters tied to a capped stage value stop scaling after approximately Stage 35.
- The earlier structural review checks bank shape and duplicate prompts, but it does not independently fact-check all 160 authored answer keys.

**Required direction:** correct the contradictory explanation; generate only mathematically exact percentage cases or use decimal-safe arithmetic; remove duplicate result text; define a deliberate endless difficulty curve; editorially verify every answer and explanation against a source checklist.

### GAME-08 — Question history and progression are not portable

Question repetition history and progress are local preferences. The current history is designed to reduce immediate repetition on the same device, not to provide cross-device or account-wide fairness.

**Impact:** reinstalling or switching devices resets history; future competitive sessions could have inconsistent repetition patterns.

**Required direction:** decide whether question history is device-local practice state or account-level state. For ranked play, use server-selected/versioned question IDs and avoid revealing answer keys to untrusted clients.

### GAME-09 — “Opponent” does not mean online multiplayer

The inspected Brain Arena opponent mode calculates an in-app simulated score. KnowledgePage uses a random local opponent response rate. No live matchmaker, authoritative room, server-side turn state, anti-cheat validation or network multiplayer session was found in the reviewed active game paths.

**Impact:** the UI must not imply that a real person is competing in real time.

**Required direction:** retain clear “simulated opponent” labeling until a separate multiplayer service exists. Treat real-time competition as a distinct product scope with matchmaking, authenticated sessions, authoritative state, disconnect/reconnect handling, abuse controls and ranking rules.

## Recommended implementation order

1. Resolve score semantics and separate session accounting from score/reward events.
2. Specify mode-aware metric bounds and validation.
3. Fix local persistence correctness: checkpoint atomicity, restore validation and obsolete unlock helper.
4. Correct the known authored/generated question defects and complete editorial answer review.
5. Define stable question IDs, bank versions and question-history policy.
6. Complete canonical account identity and server-owned progress/reward contracts.
7. Only then add ranked multiplayer, leaderboards or server-confirmed competitive rewards.
8. After the owner lifts the hold, add tests for score bounds, repeated completion events, interrupted writes, checkpoint recovery, generator arithmetic, unique options, bank correctness and reconnect behavior.

## Acceptance criteria

- A completed round is counted once even if its completion callback is retried.
- Best-round score, cumulative score, session count and Gold reward are separate, accurately labelled metrics.
- Invalid or inconsistent metrics cannot mutate progress or reward balances.
- Checkpoints are either fully valid or rejected; partial records never become valid snapshots.
- Every authored answer and explanation is independently reviewed; generated questions are mathematically exact.
- Simulated opponents are clearly identified; real multiplayer is not advertised before the service exists.
- Local progress is never described as cross-device or server-confirmed.
- Competitive ranking and economic rewards are derived from authenticated server-owned records, not client-supplied totals.

## Non-actions and verification boundary

This audit is source-level only. No game source, question bank, database schema/data, Supabase RPC, policy, function, trigger, Auth setting, workflow or user account was changed. No tests, Flutter analysis, app execution, PHP/Composer command, migration, RPC invocation, deployment or APK/AAB build was run.

The active APK workflow was re-read before this documentation-only update. Its push branches are `main` and `feature/premium-gapino-redesign`, and its pull-request target is `main`; app/test/dependency/workflow paths are filtered, while `docs/**` is not included. No workflow was dispatched. Work remains on `design/no-ci-completion`; `main` remains untouched.
