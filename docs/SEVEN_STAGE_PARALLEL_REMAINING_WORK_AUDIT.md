# Gapino — Seven-stage parallel remaining-work audit

Date: 2026-12-27
Branch: `fix/gapino-update-story-duplicate-2026-12-27`
Method: static inspection of current branch source and existing audit notes. This is not a runtime, test, database, or deployment verification.

## Operating boundaries

- Keep PR #8 draft and unmerged.
- Source and documentation changes only.
- No tests, Flutter analysis, app execution, CI, profiling, APK/AAB builds, PHP/Composer execution, or production Supabase writes/configuration.
- Do not request or expose passwords, OTPs, JWTs, service-role keys, or other credentials.
- Do not migrate ambiguous legacy local data to an account or convert local game credit into server Gold.

## Stage 1 — Account isolation and async lifecycle

**Inspected:** `lib/main.dart`, `lib/features/auth_gate.dart`, `lib/features/notifications_page.dart`, and `lib/api_service.dart`.

**Confirmed risks:**
- The account preference helper resolves the current Supabase UUID when called, not when an operation begins.
- Ad draft, local message, and local profile operations may call the helper after awaiting SharedPreferences; multi-field save/rollback paths resolve it repeatedly. Widget disposal does not cancel already-started Futures.
- `AuthGate` invalidates the previous widget subtree and uses a UUID-keyed subtree, but this does not itself cancel every outstanding storage operation or reset static game state.
- Notification page loads and UI completions check the requested UUID, but `ApiService.fetchNotifications` and `markNotificationRead` do not accept an explicit captured owner. Server RLS remains an essential boundary; client-side capture should still be consistent.

**Next source work:** capture immutable owner UUID and operation generation before the first await; use explicit-owner key helpers for all storage and rollback; reject stale UI completions; bind service methods to captured owner where appropriate.

**Status:** captured-owner source correction implemented for local profile, local messages and ad drafts; regression testing remains unauthorized and pending. GameScore remains a separate unresolved account-isolation risk.

## Stage 2 — GameScore and local economy

**Inspected:** `GameScore` inventory and call sites in `lib/main.dart`, plus `docs/LOCAL_GAME_ECONOMY_ACCOUNT_ISOLATION_AND_SERVER_MIGRATION.md`.

**Confirmed risks:** static counters/notifiers outlive the signed-in widget subtree; existing local economy keys are device-wide. A later load can expose prior in-memory values during account transition. Safe refactor requires owner+generation capture through load, queue, checkpoint, purchase and rollback, plus synchronous reset on identity transition.

**Guardrails:** leave legacy unsuffixed keys untouched; never import them into the first signed-in account; never credit local coins/Gold to the server wallet.

**Status:** implementation plan and regression matrix documented; key rewrite deferred.

## Stage 3 — Messaging, media, and offline reconciliation

**Inspected:** `lib/api_service.dart` outbox and image upload/send methods.

**Positive controls:** text outbox items include `owner_id` and `client_message_id`; flush processes only the captured owner, uses a server unique conflict target for idempotent text upsert, and retains uncertain text commits for retry. Message cache keys include owner UUID.

**Confirmed gaps:**
- Text outbox is stored in one secure-storage key and is owner-filtered rather than physically partitioned. Its lock protects queue writes, but sign-out/account-switch concurrency still needs a dedicated regression pass.
- Image messages are uploaded and inserted directly; there is no offline image outbox/retry path.
- `sendPrivateImage` deletes the uploaded object on any insert exception. A timeout after server commit can therefore leave a committed message referencing an object that the client subsequently deletes.
- Image paths use timestamp-derived names; the image insert has no demonstrated retry/reconciliation flow comparable to text idempotent upsert.
- Group image send first resolves a group conversation and then reuses private image send; permissions and membership changes across those awaits need owner/session and server-policy review.

**Next source work:** design an image upload/message state machine with stable client operation ID, captured owner, server reconciliation query, safe orphan cleanup only after proving no committed reference, and offline retry metadata. Do not add speculative cleanup.

**Status:** audit findings confirmed; no image behavior changed.

## Stage 4 — Notifications and push delivery

**Inspected:** notification UI and API methods, plus prior infrastructure inventory.

**Confirmed current scope:** the app reads notification rows and subscribes to Supabase Realtime filtered by `user_id`; mark-read updates the row. The local settings switch is not device-token registration and does not prove OS push delivery.

**Known infrastructure gap from prior audit:** no complete FCM/APNs token registration and push-delivery workflow was identified; a server-side delivery function was not present in the inspected inventory.

**Next work:** specify device-token lifecycle (per-user/per-installation, refresh, revoke on logout, multiple devices), secure server registration, event-to-push delivery, secret isolation, provider error handling, deduplication, and privacy-safe notification payloads. Do not add client-held provider secrets.

**Status:** design gap; no push provider or function configured.

## Stage 5 — Advertising and marketplace

**Inspected:** `AdCenterPage` and `docs/ADVERTISING_DRAFT_AND_ADMIN_WORKFLOW_READINESS.md`.

**Confirmed current scope:** five fixed UI slots save local drafts only. No advertiser identity, server campaign submission, moderation queue, billing, order/payment lifecycle, targeting, scheduling, impression/click tracking, settlement, refund, or chargeback lifecycle exists in this UI.

**Next work:** define server-owned advertiser and seller identities, campaign/ad review state machine, immutable moderation events, catalog/listing validation, order/payment provider callback verification, idempotent settlement/refund/chargeback, and buyer/seller privacy boundaries. Keep publication and payment actions unavailable until server workflows exist.

**Status:** local draft isolation partially implemented; asynchronous owner-capture race remains; marketplace lifecycle is not implemented.

## Stage 6 — Security, admin and moderation

**Inspected:** current API authorization patterns and previous privileged-RPC/security audit records.

**Known risks requiring closure before production:** high-impact moderator operations need strong step-up authentication/MFA enforcement, server-side authorization, rate limits, immutable before/after audit records, and explicit approval policy where appropriate. Client role presentation is not authorization. Existing admin data responses should be minimized to fields required for the task. Bilateral block behavior for shared groups and all message/media paths needs consistent policy enforcement.

**Next work:** produce a per-RPC authorization matrix; verify ownership checks inside every privileged function; define MFA/AAL2 requirements for sensitive actions; add append-only audit event design, rate limits, data minimization and moderator abuse controls. No live policy or RPC changes in this branch.

**Status:** design and verification blockers; production changes prohibited.

## Stage 7 — Release readiness and operational proof

**Current blockers:** no authorized test/analyze/build run; incomplete push, marketplace and image retry paths; unresolved GameScore account-switch/state races; local profile/messages/ad-draft preference operations now use captured-owner namespaces; legacy migration policy intentionally conservative; server payment and moderation lifecycle incomplete.

**Required before release authorization:** source review; authorized static analysis and automated tests; account-switch and uncertain-commit regression tests; backend security review; backup/restore and rollback rehearsal; provider sandbox verification; privacy and store compliance review; signed release build and staged rollout plan.

**Status:** not release-ready. This audit does not claim runtime or production verification.

## Parallel execution order

1. Implement captured-owner/generation safety for local profile, local messages and ad drafts.
2. In parallel, prepare GameScore owner-bound state design and image reconciliation design without overlapping writes to `lib/main.dart`.
3. In parallel, complete push-token and delivery architecture specification and marketplace state-machine specification.
4. In parallel, prepare privileged-RPC authorization/audit matrix from existing source and prior audit evidence.
5. Consolidate blockers, test authorization checklist, backup/rollback plan, and release criteria.

All parallel source changes must fetch the current file SHA immediately before each write, serialize writes to the same file, then re-fetch and verify. No test, runtime, build, CI, PHP execution, production database mutation, or deployment was performed for this audit.

### Stage 3 source correction — 2026-12-27

A narrow source-only correction was made in `lib/api_service.dart`:
- `sendPrivateImage` now passes its captured owner UUID into `uploadChatImage`; the upload helper rejects a mismatched active session and writes the object path under that captured owner.
- After upload, the sender session is checked again before inserting the message row.
- The catch path no longer deletes the uploaded object on every insert exception. An exception can represent an uncertain post-commit outcome; preserving the object avoids breaking a message row that may already reference it.

This intentionally prefers a possible orphaned object over deleting media referenced by a committed message. A safe server-side orphan reconciliation/retention policy is still required. Image offline retry and stable idempotent reconciliation remain unimplemented. No tests, analysis, runtime, CI or build were run.

### Stage 1 source correction — captured-owner local preferences

Source-only changes are now present in `lib/main.dart`:
- Replaced the helper that looked up the current auth UUID at each call with `_accountPreferenceKeyForUser(key, userId)`.
- `_AdCenterPageState`, `_MessagesPageState`, and `_ProfilePageState` capture the authenticated UUID synchronously in `initState`, before starting asynchronous work.
- Every local draft/message/profile preference read, write, delete, and rollback uses that immutable captured UUID. A session switch during a Future therefore cannot redirect an in-flight operation into the next account's key namespace.
- UI completion paths for local preference operations, plus room/conversation list loads in the messages page, check that the widget is mounted and the current UUID still matches the captured owner before mutating the visible state.

The change intentionally does not migrate, delete, or reassign legacy unsuffixed preference keys. It does not change device-level theme/motion/sound/notification settings. Static GameScore state and its device-wide economy keys remain a separate unresolved stage 2 issue.

This is source-level inspection only. No tests, Flutter analysis, runtime, CI, or build were run. Regression tests still required: switch A→B during load/save/rollback; logout during a write; switch A→B→A while old widget is disposed; verify A and B never read/write each other's namespaces; verify old legacy keys remain untouched.


## Stage 4–6 architecture detail — 2026-12-27

### Stage 4 — push token and delivery contract
See docs/PUSH_TOKEN_LIFECYCLE_AND_DELIVERY_ARCHITECTURE.md. The contract separates notification rows/Realtime from OS push, binds each installation token to an authenticated user and installation record, requires server-only provider credentials, and defines revocation, deduplication, privacy-safe payload and retry behavior. No push service is active.

### Stage 5 — marketplace and advertising contract
The ad center is still a five-slot local draft editor. The target workflow must use server-owned advertiser/seller identities and a state machine spanning draft, submitted, moderation, approved, scheduled, active, paused, completed, rejected, cancelled, refunded and disputed states as applicable. Payment provider callbacks must be signature-verified server-side and idempotently reconciled; client redirects never prove payment. See the advertising readiness audit for lifecycle detail. No publication or payment workflow was implemented.

### Stage 6 — privileged operation contract
See docs/PRIVILEGED_RPC_AUTHORIZATION_AND_AUDIT_MATRIX.md. Every privileged function must be inventoried by caller, object ownership, role requirement, AAL/step-up requirement, rate limit, audit event and failure behavior. SECURITY DEFINER functions must pin a safe search path, minimize grants, validate the authenticated subject internally, and avoid trusting client-supplied actor/owner/role fields. No live policy, grant or RPC mutation was performed.


### Stage 6 — live RPC catalog findings (read-only)
- Inspected current application SECURITY DEFINER function definitions, ACLs and selected table privileges. All inspected app private functions pinned search_path to pg_catalog, pg_temp; authenticated has private schema USAGE while anon does not. The API exposed-schema allowlist was not established, so RPC Data API reachability remains unresolved.
- Confirmed moderator authorization uses JWT app_metadata role claims; token freshness/revocation must be addressed. Inspected owner-binding and admin RPC bodies do not enforce AAL2/step-up.
- Confirmed admin_store_dashboard returns broad recent order, gift and wallet details, including provider_reference and user-linked fields; least-privilege redesign is required.
- Confirmed payload-binding gaps in reward/purchase/gift idempotency; transfer_wallet_coins rechecks under deterministic locks but does not compare recipient/amount on replay.
- Supabase security issue report flags leaked-password protection disabled and RLS-enabled/no-policy tables. The public discount tables have no direct anon/authenticated SELECT/INSERT/UPDATE grants; these linter notices alone do not prove direct exposure.
- Evidence and remediation backlog: docs/LIVE_SUPABASE_RPC_CATALOG_REVIEW_2026-12-27.md. Read-only only; no RPC was invoked and no live database change occurred.
