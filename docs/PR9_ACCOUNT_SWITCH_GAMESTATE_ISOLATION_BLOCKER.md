# Gapino — PR #9 account-switch and local game-state isolation blocker

**Branch:** `release-readiness/2026-12`  
**Assessment:** static source review only, 2026-12-27

## Confirmed in current PR #9 source

- `AuthGate` in `lib/main.dart` is a `StatelessWidget` using `StreamBuilder` on Supabase Auth state.
- When a session exists, the builder returns `const HomePage()` without a key derived from `session.user.id`. A change from account A to account B can therefore retain the same HomePage subtree unless another rebuild/disposal condition intervenes.
- `GameScore` is process-global static state: `total`, `best`, `played`, `coins`, `coinBalance`, and `unlockedStages`.
- `GameScore.loadCoins()` reads installation-wide SharedPreferences keys `gapino_coins` and `gapino_unlocked_stages`; these keys are not namespaced by Supabase Auth UUID.
- `GameScore.unlockStage()` and `GameScore.add()` mutate the same global values and write to the same installation-wide keys.
- `HomePage.initState()` calls `GameScore.loadCoins()`, but the static state is not synchronously reset when Auth identity changes.

## Impact

On a shared device, a second authenticated account can see or modify the prior account's local game balance and unlocked-stage state. This local balance is not server Gold, but cross-account exposure still violates account isolation and can confuse users about entitlements.

## Required source correction

1. Introduce an immutable account-session context containing Supabase user UUID and a monotonically increasing generation.
2. On every identity transition, synchronously invalidate the previous generation and reset all account-owned in-memory GameScore state before rendering the new account shell.
3. Namespace every account-owned preference key by the captured UUID; never resolve the active UUID after an await.
4. Capture session context for each queued save, unlock, score update, and rollback. Stale operations may only write to their original account namespace and may not publish into current notifiers.
5. Preserve old unsuffixed preferences as legacy device data; do not silently assign them to the first account or credit them to server Gold.
6. Add account-switch tests for A→B, logout, A→B→A, stale load completion, queued save, and concurrent game callbacks after the test hold is explicitly lifted.

## Related integration note

PR #8 contains a more extensive GameScore call-graph and immutable session design. Its design can be adapted, but its source changes must not be copied blindly: PR #8's auth gate is PHP-ApiService based and incompatible with PR #9's Supabase-only sign-in.

## Verification boundary

This is a static source finding and remediation specification. No Dart code, preference values, database, Auth settings, tests, analysis, app execution, CI, build, or deployment were changed or run.
