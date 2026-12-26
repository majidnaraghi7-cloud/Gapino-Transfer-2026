# Game Score Input and Metric Validation Review

Date: 2026-12-26
Branch: design/no-ci-completion
Sources: lib/main.dart, lib/games/mind_arena.dart
Method: read-only static call-site and data-flow inspection.

## Confirmed findings

### INPUT-01 — Game progress recorder trusts all numeric inputs
`GameScore.recordGame()` accepts points, perfectRounds, bestStreak, correctAnswers and totalQuestions without rejecting negative values or validating relationships. It increments cumulative counters and forwards points to `add()`.
- Impact: malformed or future caller-supplied values can corrupt persisted local statistics. The two visible game pages currently generate values internally, so this is a defensive-boundary gap, not evidence of an exposed user-input exploit.
- Recommendation: validate non-negative counters, `correctAnswers <= totalQuestions`, `perfectRounds <= 1` for one-round callbacks, and sensible streak/question bounds at the recorder boundary. Define separate rules for memory mode and timed/untimed quiz modes.
- Status: CONFIRMED INPUT-VALIDATION GAP.

### INPUT-02 — Reward helper accepts invalid score values
`GameScore.add(int points)` has no positive-value guard and computes `max(1, points ~/ 10)`. Direct calls with zero or negative points still award one Gold. Existing game widgets generally generate non-negative scores; this remains a shared API edge case.
- Recommendation: reject invalid reward events and separate score recording from Gold issuance. Use an idempotent event identifier and server-side validation for economically meaningful rewards.
- Status: CONFIRMED EDGE CASE; ordinary UI exploit not established.

### METRIC-01 — Per-game score includes legitimate bonuses
The timed Brain Arena path adds a speed bonus and, at later stages when behind, a comeback bonus. It separately tracks `_correctCount` and passes that count to `recordGame`; therefore `points` can legitimately exceed `correctAnswers * 10`. The other quiz path can also add comeback points without increasing the correct-answer count.
- Impact: a simplistic validation rule such as `points <= totalQuestions * 10` would reject valid rounds. The score formula must be mode/stage-aware and distinguish base points from bonuses.
- Recommendation: record base score, speed bonus, comeback bonus and final score separately, or validate final score against the exact mode/stage scoring formula.
- Status: CONFIRMED SCORING-MODEL REQUIREMENT.

### METRIC-02 — Global totals mix session and reward-event semantics
`GameScore.add()` increments the global `played` count whenever points are awarded. Call sites include KnowledgePage once per quiz, WordForge once per correct word, MindMatrix once per completed level, and CodeBreaker once on success. Mind Room and Brain Arena use `recordGame()` once per completed round, which also calls `add()`.
- Impact: global played count and badges can advance at inconsistent granularities. This confirms the previously documented SCORE-02 issue.
- Recommendation: make completed-session counting a separate idempotent operation; award points/Gold independently.
- Status: CONFIRMED.

## Positive checks
- The visible Mind Room and Brain Arena routes call `recordGame()` with internally calculated round values.
- Their completion callbacks use `_saved` guards; the reviewed memory and quiz variants reset the guard when preparing a new round.
- Timed Brain Arena separately tracks correct answers and bonus points, so the persistence layer has enough conceptual signals to avoid conflating accuracy with score.

## Recommended remediation order
1. Add recorder-boundary validation using mode-aware rules rather than a universal score cap.
2. Split completed-session accounting from reward issuance.
3. Add stable event IDs and idempotency for both session completion and Gold claims.
4. Store score components separately for transparent results and future balance review.
5. Keep local counters as cache/display state; make server validation authoritative before leaderboards or commercial rewards.

## Non-actions
- No source code was modified.
- No tests, Flutter analysis, app execution, APK build, GitHub Actions workflow, or database mutation was performed.