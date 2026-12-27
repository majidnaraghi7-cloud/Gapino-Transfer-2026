# Gapino — PR8 / PR9 reconciliation and integration gate

**Assessment date:** 2026-12-27  
**Scope:** read-only comparison of PR #8 and PR #9 source branches. This document is not approval to merge either branch.

## Current branch facts

- PR #8: `fix/gapino-update-story-duplicate-2026-12-27` → `design/no-ci-completion`; draft, open, GitHub reports mergeable.
- PR #9: `release-readiness/2026-12` → `main`; draft, open, GitHub reports mergeable.
- PR #9 contains the seven-track Supabase migration work and the legacy PHP retirement plan.
- PR #8 contains a larger source and audit pass, including account-switch protections, local-data isolation work, and detailed live Supabase RPC/ledger findings.
- The branches share an older merge base and are not a simple fast-forward sequence. A direct branch comparison reports divergence; do not infer that PR #8 is a drop-in update to PR #9.

## Confirmed integration incompatibilities

### 1. Authentication gate is not portable as-is

- PR #8 `lib/features/auth_gate.dart` imports `../api_service.dart` and calls `ApiService.instance.restore()`.
- PR #8's auth UI calls the legacy PHP API through `ApiService.requestOtp()` and `verifyOtp()`.
- PR #9 removes `lib/api_service.dart` and replaces the active sign-in flow with `SupabaseAuthService`.
- Therefore, copying PR #8's `auth_gate.dart` into PR #9 would introduce a missing import and restore the retired PHP-token path. Do not cherry-pick this file. Re-implement only the account-generation and stale-refresh protections against `SupabaseAuthService` if they are still needed after inspecting PR #9's current gate implementation.

### 2. Secure-storage claims conflict with PR #9 manifest

- PR #8 documentation describes `GapinoSecureAuthStorage` backed by `FlutterSecureStorage`.
- PR #9's current `pubspec.yaml` declares `supabase_flutter`, `shared_preferences`, and `http`, but does not declare `flutter_secure_storage`.
- PR #9's `supabase_bootstrap.dart` calls `Supabase.initialize` without a custom secure local-storage adapter.
- Do not claim that PR #9 uses FlutterSecureStorage until the dependency, adapter, platform configuration, and session persistence behavior are verified in that branch. Supabase SDK defaults must be reviewed against the pinned SDK version and Android backup/key behavior.

### 3. GameScore and local-data protections need selective porting

- PR #8 documents a detailed GameScore account-session/generation design but explicitly defers the GameScore source rewrite.
- PR #8 implements captured-owner protections for selected local profile/message/ad-draft operations, and adds account-scoping for several preference families.
- These protections must be compared against the current PR #9 `lib/main.dart` before porting. Preserve legacy unsuffixed values; do not auto-assign unknown legacy data to the first signed-in account.
- Do not migrate local game credits into server Gold. The server wallet/ledger remains authoritative.

### 4. Valuable PR #8 security findings to carry into PR #9

- Reward/purchase/gift request IDs are not consistently bound to their original payloads; reward replay can consume a claim without a corresponding credit.
- Owner-binding and privileged operations lack demonstrated MFA/AAL2 step-up enforcement.
- Moderator role claims need a token freshness/revocation strategy.
- Moderator dashboard output may disclose broader order/gift/wallet detail than necessary.
- Text outbox, image ownership, uncertain media insert outcomes, push delivery, and local game state have specific account-switch and idempotency gaps.
- The remote Supabase migration history contains 26 versions, but exact SQL bodies are not all mirrored; the remote list is not a replayable migration set.

## Safe integration sequence

1. Keep both PRs open and draft. Do not merge either as a shortcut.
2. Treat PR #9 as the candidate Supabase architecture branch only for further review; verify its current files before each port.
3. Port individual, compatible PR #8 fixes into PR #9 as separate commits: first review current AuthGate implementation, then account-scoped UI state, notification generation guards, outbox owner binding, and messaging cursor correctness.
4. Port the PR #8 audit documents that describe still-current findings, updating branch-specific claims and evidence dates rather than copying stale status snapshots.
5. Reconcile the complete remote migration history and exact SQL bodies before proposing any migration execution. Never replay a partial list.
6. Add regression tests only after the owner explicitly lifts the test/analysis hold.
7. Keep live database changes, provider activation, deployment, APK/AAB builds, and merges behind their existing explicit approval gates.

## Verification boundary

This is a static GitHub source and PR metadata comparison. No source code was changed in this reconciliation pass; no test, Flutter analysis, app execution, CI workflow, build, PHP/Composer command, Supabase SQL/RPC/Auth mutation, deployment, or merge was performed.
