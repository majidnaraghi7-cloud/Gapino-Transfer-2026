# Game Achievements, Checkpoints and Persistence Review

Date: 2026-12-26
Branch: design/no-ci-completion
Source: lib/main.dart and lib/games/mind_arena.dart
Method: read-only source inspection. No tests or execution.

## Confirmed findings

### CHECKPOINT-01 — Checkpoint writes do not verify SharedPreferences results
`_saveCheckpoint()` writes seven integer fields using `prefs.setInt()` but ignores each returned boolean. The caller checks the main progress-field writes, then awaits `_saveCheckpoint()` without checking a result. SharedPreferences setters can report failure with `false` without throwing; therefore a checkpoint can be partially persisted while `_queueProgressSave()` does not raise `progressSaveWarning`.
- Impact: the checkpoint may be marked as present because its `_played` key exists while some other snapshot fields are missing; `_readCheckpoint()` then substitutes zero for missing fields, presenting an incomplete snapshot as valid.
- Recommendation: check every setter result, throw/report on any false result, and persist the checkpoint as a single versioned serialized record or use a completion marker written only after all fields succeed.
- Status: CONFIRMED ERROR-HANDLING GAP.

### CHECKPOINT-02 — Checkpoint thresholds are fixed to completed-round counts
Each game stores a stageFiveCheckpoint when completed rounds cross 10 (current.played < 10 and nextPlayed >= 10), and stageTenCheckpoint when crossing 35. These match the existing `_gameMilestones` array where milestone index 5 is 10 rounds and index 10 is 35 rounds. The snapshot is captured once and is not overwritten on later rounds.
- Impact: no defect established in threshold selection or immutability. The labels refer to progression milestone numbers, not five or ten completed rounds.
- Recommendation: preserve the once-only behavior; make the threshold-to-stage mapping explicit in a named constant or documentation to avoid future confusion.
- Status: CONFIRMED EXPECTED BEHAVIOR.

### ACH-01 — Achievement unlocks are recalculated from persisted progress
`_refreshAchievementBadges()` derives the general badges from global counters and game-specific badges from each game's perfect-round and best-streak metrics. It merges newly earned badge IDs into owned cosmetics, and `_saveProgress()` persists both the owned cosmetics and unlocked achievement IDs. On load, achievement state is recalculated after game progress and cosmetics are loaded.
- Impact: no confirmed persistence defect in this path; the derived unlock rules are recoverable from the stored progress metrics.
- Recommendation: keep the unlock rules centralized and ensure any future account-sync implementation treats server-side progress as authoritative.
- Status: CONFIRMED SAFEGUARD.

### ACH-02 — Game-specific streak badges use each game's maximum streak
The four-answer streak badges compare the persisted `bestStreak` for the relevant game against four. This is a lifetime maximum streak, not a count of separate streak events; the current descriptions (“four correct answers in a row”) are consistent with that metric.
- Impact: no mismatch established in the inspected implementation.
- Status: CONFIRMED CONSISTENCY.

## Existing safeguards
- Mind Room and Brain Arena protect their completion callbacks with `_saved`; restart/preparation paths reset it for the next round.
- Checkpoint snapshots are immutable after first creation, avoiding later rounds overwriting milestone history.
- Main per-game aggregate writes check all setter booleans and surface a progress-save warning when one fails.

## Recommended remediation
1. Make checkpoint persistence detect every false setter result and avoid treating a partial record as complete.
2. Prefer one versioned serialized checkpoint value or a final commit marker for atomic-read semantics.
3. Keep the 10-round and 35-round thresholds unchanged unless the product's stage milestone map changes.
4. Retain derived achievement unlocks and test their restoration only after the explicit QA hold is lifted.

## Non-actions
- No source code was modified.
- No tests, Flutter analysis, app execution, APK build, GitHub Actions workflow, or database mutation was performed.
## Checkpoint persistence follow-up
`_saveCheckpoint()` awaits seven SharedPreferences setters but ignores their boolean results. `_queueProgressSave()` catches exceptions, not unchecked false results. `_readCheckpoint()` accepts a checkpoint when the played key exists and defaults missing fields to zero, so partial snapshots can be treated as valid. See docs/GAME_UNLOCK_AND_CHECKPOINT_RECOVERY_REVIEW.md.