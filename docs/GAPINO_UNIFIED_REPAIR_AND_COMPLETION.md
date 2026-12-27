# Gapino Unified Repair & Completion

Branch: unified-repair/2026-12
Baseline: release-readiness/2026-12
Mode: branch-only engineering and read-only repository audit
Status: BLOCKED pending schema reconciliation and separately authorized verification

## Purpose

This is the single coordination point for the seven Gapino workstreams. It replaces isolated fixes with one dependency-aware repair sequence, a shared evidence register, and one static audit entry point.

The audit implementation is scripts/gapino_unified_audit.py. It uses only Python's standard library, reads repository files, and writes JSON/Markdown reports beneath artifacts/gapino-unified-audit/. It does not connect to Supabase, execute SQL, mutate source files, run Flutter, or deploy.

## Seven workstreams

| Track | Scope | Current gate |
|---|---|---|
| 1. Founder identity | Canonical owner UUID, Auth binding, immutable ownership, recovery | P0 — full INSERT/UPDATE/DELETE and privileged RPC lifecycle not proven |
| 2. Authentication | OTP provider, rate limits, secure sessions, revocation, recovery | P0 — secure storage adapter and provider verification outstanding |
| 3. Database security | Complete migrations, RLS, grants, views, RPCs, indexes | P0 — repository does not contain a complete replayable Supabase baseline |
| 4. Messaging | Membership authorization, atomic conversation creation, outbox, retries, idempotency | P1 — durable offline outbox and verified server idempotency outstanding |
| 5. Wallet and commerce | Atomic ledger, replay-safe request IDs, reward uniqueness, transfers, receipts | P0 — request retry identity and trusted payment verification outstanding |
| 6. Media/profile/moderation | Private objects, ownership references, visibility, reports, blocks, moderator audit | P0/P1 — reporter identity is included in client payload; live policy contract requires verification |
| 7. Reliability/release | Reproducible dependency graph, Android platform files, safe workflows, operational gates | P1 — lockfile/platform/build/signing and release evidence incomplete |

## Dependency-aware execution order

1. Freeze contracts: inventory every active client table/column/RPC/bucket and separate the legacy PHP JWT schema from Supabase Auth.
2. Reconcile authoritative schema: retrieve the complete live Supabase migration history and compare it with repository proposals. Do not apply proposal SQL blindly.
3. Establish trust boundaries: owner identity, Auth/session lifecycle, RLS/grants, moderator roles, Storage authorization and server-derived actor identity.
4. Make writes transactional: conversation creation, wallet ledger operations, report submission and media reference lifecycle.
5. Add durable delivery: message outbox, stable client-generated operation IDs, retry/backoff and same-payload replay guarantees.
6. Complete client integration: secure session persistence, profile/privacy/block flows, media lifecycle, notifications and wallet UX.
7. Verify and release: isolated test accounts, authorization regression tests, Flutter analysis, tests, reproducible Android build, signing, backup/restore and store compliance.

A downstream step must not be marked complete while its upstream contract remains unresolved.

## Single audit entry point

Run only after repository-side verification is explicitly authorized:

    python3 scripts/gapino_unified_audit.py --root . --output artifacts/gapino-unified-audit

Exit codes:
- 0: no static blockers detected; not a production-readiness claim.
- 2: one or more static blockers remain.
- 1: execution/configuration error.

The report includes evidence, status, severity and a next action for each check. Source markers do not prove live database policy or runtime correctness.

## Mandatory safety boundaries

The following require separate explicit authorization:
- Flutter analyze, unit/widget/integration tests, app execution, CI dispatch and APK/AAB builds.
- Any live Supabase SQL, Auth, Storage, policy, secret, extension, Edge Function, scheduler or data mutation.
- Deployment, merge, release, payment activation, destructive cleanup or account changes.

No secret, OTP, service-role key, private signing key or personal data may be written to repository files or audit artifacts.

## Source-grounded issues registered

- SupabaseAccountService.submitReport includes reporter_id from the client session. The database must derive/verify reporter identity from auth.uid(); a client-supplied UUID is not an authorization boundary.
- SupabaseWalletService creates a new request UUID inside each purchase/reward/transfer method invocation. A retry after an ambiguous timeout needs a persisted pending operation ID and server-enforced payload-bound idempotency.
- SupabaseBootstrap initializes Supabase without a custom secure session storage adapter; pubspec.yaml does not declare flutter_secure_storage, and the repository baseline has no pubspec.lock.
- The messaging source does not yet evidence a durable offline outbox or reconnect worker. Client-side session checks do not replace RLS or server transactionality.
- The legacy PHP SQL schema is a separate backend contract and is not the Supabase migration baseline.
- Existing media cleanup SQL/function material is proposal/branch source only. It is not deployed or applied, and deletion flags must remain off until references and policies are reconciled.

## Completion evidence standard

A workstream may be marked implemented only when source changes are committed and reviewed. It may be marked verified only after approved tests or isolated integration evidence are recorded. It may be marked production-ready only after live policy/configuration, rollback, monitoring, privacy and operational controls are independently verified.

Never convert a design document, static scan, successful source upload or an unrun workflow into a claim that the feature works in production.
