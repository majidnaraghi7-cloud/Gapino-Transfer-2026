# Gapino — shortest safe path to first Android release

Date: 2026-12-27
Branch: `unified-repair/2026-12`
Status: execution plan and source-only progress; NOT release approval.

## Objective

Reach a small, stable, privacy-safe first public release by closing launch-blocking defects before adding optional features. Do not broaden scope while a P0/P1 release gate is open. Parallelize independent preparation, but respect the dependency order below.

## Critical path

1. **Recover source-of-truth backend history (P0).** Obtain the complete authoritative 26-entry Supabase migration source set from the project owner/backups. Compare exact order, schema, grants, RLS, triggers and RPC signatures. Never synthesize missing history.
2. **Close identity and privacy contracts (P0).** Reconcile direct-message visibility/block enforcement and report identity against the full migration history. Implement server-side fixes only after the contract and exact migration baseline are reviewed.
3. **Make core messaging usable (P0).** Group list/private creation/conversation opening are already wired in branch source; close invitation/member lifecycle and authorization checks. Implement durable offline outbox only after encrypted storage and server idempotency are proven. Do not advertise offline delivery until process-death replay is verified.
4. **Close authentication lifecycle (P0).** Restore Android baseline first; then decide secure session storage migration, OTP throttling/provider limits, recovery, contact change, account deletion/export and session revocation.
5. **Constrain media lifecycle (P1).** Reconcile object-reference schema and cleanup claims; keep cleanup dry-run-only until server guards and deletion behavior are tested. No cleanup deployment or deletion before approval.
6. **Make store/wallet safe (P1).** Preserve server ownership verification; add provider receipt verification, refund/revocation and subscription lifecycle only for the payment provider actually selected. Do not sell items until fulfillment is end-to-end verified.
7. **Restore Android project reproducibility (P0).** Recover the original Android Gradle project, wrapper, manifest, SDK settings, app links and signing configuration. The current repair tree inspection found no `android/`, `pubspec.lock` or Gradle files; do not fabricate a release project from guessed versions.
8. **Legal and operations minimum (P1).** Finalize privacy notice, terms, support contact, retention/deletion, moderation process, incident response and store declarations. Block public launch if required declarations are incomplete.
9. **Run release QA (P0).** Only after explicit authorization: unit/widget/integration tests, RLS/security tests, OTP/account-switch, messaging, image upload, offline/replay, accessibility, performance and physical Android-device regression. Capture reproducible CI logs.
10. **Release and verify (P0).** Resolve stacked PR base/branch ancestry; review all changes; obtain explicit merge/build/deploy/store-submission approval; produce signed AAB/APK; verify package ID, signing certificate, versioning and artifact hash; submit and monitor staged rollout.

## Workstream status

| Workstream | Source-only progress | Remaining release gate |
|---|---|---|
| Owner identity and authorization | Existing owner-bind source/config reconciled; no deployment | Verify owner auth end-to-end and server-side controls |
| Authentication | Existing OTP/session code reviewed | Android baseline, secure session migration, recovery and rate limits |
| Database/RLS | Read-only inspection and proposals documented | Recover and reconcile all 26 authoritative migrations |
| Messaging/groups | Direct RPC path and group service methods; MessagesPage group entry, listing, private creation and conversation opening added | Invitations/member lifecycle, block/report UX, server privacy guard and authorized compile/test |
| Offline delivery | Durable outbox state machine documented | Encrypted durable store, replay worker, idempotent server contract and process-death tests |
| Media | Private buckets and cleanup function source reviewed | Reference claims/guards, dry-run evidence and explicit deployment approval |
| Wallet/store | Client ownership confirmation and RPC semantics reviewed | Provider receipts, refunds/revocations, subscription lifecycle and integration tests |
| Android | Repository tree inspected | Recover real Android/Gradle project and signing setup |
| Legal/operations | Required documents identified | Final policies, support and operational ownership |
| QA/release | Release gates documented | Authorized tests, reproducible signed build, review and store submission |

## Current pull-request hold — read-only snapshot 2026-12-27

- PR #8: Draft/open/unmerged; base `design/no-ci-completion`, head `fix/gapino-update-story-duplicate-2026-12-27`; ancestry comparison reports 93 commits ahead and 0 behind.
- PR #9: Draft/open/unmerged; base `main`, head `release-readiness/2026-12`; ancestry comparison reports 167 commits ahead and 0 behind.
- PR #10: Draft/open/unmerged and `mergeable=false`; base `release-readiness/2026-12`, head `unified-repair/2026-12`; latest ancestry comparison reports 276 commits ahead and 1 behind (diverged).
- Merge/release actions are intentionally on hold. Do not merge stacked PRs solely because a comparison reports zero commits behind; PR8/9 still require diff review and authorized QA. PR10 requires base-history reconciliation and conflict resolution.

## Fresh release-critical evidence — 2026-12-27

- Read-only live catalog: 35 application tables, 76 policies, 67 functions, 22 triggers, 109 indexes, 223 constraints; 77 total tables across non-system schemas.
- One RLS exception remains: `private.gold_plan_price_history`. Direct anon/authenticated/service_role CRUD grants are absent; its only discovered app routine is owner-guarded SECURITY DEFINER. A narrow RLS-enable SQL candidate exists in branch but has NOT been applied. Supabase Auth also reports leaked-password protection disabled.
- The 26 live migration registry records are available, but the original SQL bodies are not in this branch. The only two tracked SQL migration candidates are new 2026-12-27 branch files; `backend/database/schema.sql` is a legacy model, not the current live baseline.
- Android platform project, Gradle wrapper and `pubspec.lock` remain absent. No build/test evidence exists.
- Full findings and the exact registry are recorded in [the authoritative schema snapshot](PR10_AUTHORITATIVE_SUPABASE_SCHEMA_SNAPSHOT_2026-12-27.md).

## Shortening rules

- Freeze non-launch features and visual extras until P0/P1 gates close.
- Prefer one authoritative server operation over client-side multi-step writes.
- Reuse existing RPCs only after exact argument, return, grant and RLS contracts are verified.
- Do not add dependencies until the real Flutter/Android SDK baseline and lockfile are restored.
- Keep PRs small and reviewable; no merge of the current Draft PR without explicit approval.
- A source read-back is not a compile, test, security proof, deployment or release.
- Record blockers once in this file and link the owning handoff instead of duplicating investigations.

## Authorization boundary

This plan does not authorize live Supabase mutations, migrations, function deployment, CI dispatch, Flutter analyze/tests, app execution, APK/AAB builds, PR merge, signing, store submission or release. Obtain explicit approval before each such high-impact action.


## Latest PR10 comparison — 2026-12-27

The current comparison is `unified-repair/2026-12` ahead by 276 commits and behind by 1 commit relative to `release-readiness/2026-12`. GitHub still reports PR10 as Draft and `mergeable=false`; do not merge or force-update the base until the divergence is reconciled and reviewed.


## Latest PR10 comparison — 2026-12-27 (refresh)

The current comparison is `unified-repair/2026-12` ahead by **360 commits** and behind by **1 commit** relative to `release-readiness/2026-12`. PR10 remains open and Draft; GitHub reports `mergeable=false`. Do not merge, force-push or rewrite the base while the branch histories are diverged. Reconcile the single base-side commit and review the complete 360-commit diff before any merge decision.
