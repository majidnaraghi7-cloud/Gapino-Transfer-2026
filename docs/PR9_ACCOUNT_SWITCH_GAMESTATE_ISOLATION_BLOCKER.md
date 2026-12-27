# Gapino — PR #9 account-switch and local game-state isolation

**Branch:** `release-readiness/2026-12`  
**Status:** source remediation committed; runtime verification pending  
**Assessment date:** 2026-12-27

## Original finding

Static review found that `GameScore` used process-global state and installation-wide SharedPreferences keys (`gapino_coins`, `gapino_unlocked_stages`). `AuthGate` also returned an unkeyed `HomePage`, so account transitions had no explicit user-identity boundary.

On a shared device, this could expose local game balance and unlocked-stage state between accounts. This local balance is separate from server Gold, but still requires account isolation.

## Source correction committed

Commit: `7cbc4d051cb3cef06c5c9a443e5511bcdfe17127`

Files changed:
- `lib/main.dart`

Implementation:
1. `AuthGate` derives the authenticated Supabase user UUID and creates `HomePage` with a `ValueKey<String>(userId)`.
2. `HomePage` receives the immutable UUID captured for that authenticated screen and binds GameScore to it.
3. `GameScore.bindAccount()` synchronously resets in-memory totals, coins, notifier value, and unlocked stages before awaiting local preferences.
4. Coin and unlocked-stage preference keys are namespaced by the captured Supabase UUID.
5. Every asynchronous load/save captures the account UUID and generation; stale loads and writes are rejected before publishing or writing.
6. On transition to signed-out state, `AuthGate` calls `GameScore.clearAccount()`, invalidating the previous generation and resetting in-memory state.
7. The old unsuffixed preference keys are deliberately not imported or assigned to the first account. They remain untouched as legacy device data; local game coins are not credited to server Gold.

## Scope and limitations

- Repository-wide static scan of the current `lib/` tree found no additional `GameScore` references outside `lib/main.dart`.
- `total`, `best`, and `played` remain in-memory session statistics, consistent with the previous implementation; this change isolates them by resetting on identity transition but does not add persistence.
- This is local-device separation, not a server-authoritative entitlement system. Server Gold remains separate.
- A storage failure can still surface through the existing caller path; this commit does not add a broader persistence-retry queue.

## Verification still required

The source change has not been validated by executing the app. After the user explicitly authorizes testing, add/run regression coverage for:
- Account A → account B: no in-memory or preference leakage.
- Logout: immediate reset and generation invalidation.
- A → B → A: account A reloads only A's namespaced data.
- Delayed A load completing after B becomes active: stale result is ignored.
- Queued A save completing after B becomes active: it cannot update B's state or keys.
- Multiple score callbacks and stage unlocks during account transitions.

## Safety boundary

This commit changes only source on the PR branch. No tests, Flutter analysis, app execution, CI dispatch, APK build, Supabase database/Auth mutation, deployment, merge, or release was performed.
