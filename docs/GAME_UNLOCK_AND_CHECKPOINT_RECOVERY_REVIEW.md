# Game Unlock and Checkpoint Recovery Review

Date: 2026-12-26
Branch: design/no-ci-completion
Source: lib/main.dart
Method: read-only static inspection.

## Confirmed findings

### STAGE-01 — Unlock reports success without confirming persistence
`unlockStage()` adds the stage key to the in-memory `unlockedStages` set, awaits `prefs.setStringList(...)` without checking its boolean result, and then returns `true`.
- Impact: a failed preference write can still be reported as a successful unlock. The current session may show the stage as unlocked while a later app load does not restore it.
- Recommendation: validate game/stage inputs, persist a candidate set first, check the returned boolean, and only then publish the updated in-memory set and return success. Surface a recoverable warning on failure.
- Status: CONFIRMED.

### CHECKPOINT-03 — Checkpoint fields are written without checking boolean results
`_saveCheckpoint()` awaits seven `setInt()` operations but does not inspect their boolean return values. Its caller is inside `_queueProgressSave()`, whose try/catch catches thrown exceptions but cannot detect a `false` result that was not checked.
- Impact: some checkpoint fields may fail to persist while the queued save is treated as successful. `_readCheckpoint()` treats the presence of the `_played` key as sufficient to construct a checkpoint and defaults missing fields to zero, so a partial record can be accepted as valid.
- Recommendation: write a versioned single serialized checkpoint record, or check every result and write a completion marker only after all fields succeed. On read, validate the complete record and its numeric invariants before accepting it.
- Status: CONFIRMED.

### STAGE-02 — Unlock input has no explicit domain validation
`unlockStage(game, stage, amount)` accepts arbitrary `game` and `stage` values; `amount` is unused and the method returns early only for an existing key or `stage <= 1`.
- Impact: the method can persist keys outside the intended game/stage domain if called with unexpected inputs. No current call site was established in the inspected source, so actual user-facing reachability remains unconfirmed.
- Recommendation: constrain game IDs to supported game identifiers, require a valid positive stage, remove the unused amount parameter, and keep server authority for competitive/unlockable progression.
- Status: API HARDENING GAP; CALL-SITE REACHABILITY NOT ESTABLISHED.

## Recovery behavior observed
- `loadCoins()` clamps global coins/score counters to 0..1,000,000,000 and attempts to write repaired values.
- Owned cosmetic IDs are intersected with the current catalog before being published.
- Equipped cosmetic/frame/badge values are restored only if the referenced item is owned and belongs to the corresponding catalog category.
- Gold history entries are filtered for basic timestamp, amount and description validity and capped at 100.
- Per-game progress counters are loaded directly from individual integer keys; no comprehensive cross-field consistency validation was observed in this path.

## Recommended remediation order
1. Correct `unlockStage()` persistence result handling and input validation.
2. Replace multi-key checkpoints with a versioned serialized record and completion validation.
3. Add domain/range consistency checks to restored per-game progress counters.
4. Keep competitive progression authoritative on the backend rather than trusting client preferences.

## Non-actions
- No source code was modified.
- No tests, Flutter analysis, app execution, APK build, CI workflow, or database mutation was performed.