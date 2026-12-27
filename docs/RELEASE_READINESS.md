# Gapino Release Readiness

**Target:** Android production release  
**Status:** BLOCKED — not release-ready  
**Assessment date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`

This document records verified release gates. It is intentionally conservative: a feature is not marked complete merely because a database table or an unfinished UI exists.

## Unified ten-workstream execution status — 2026-12-27

This is a source-and-read-only-evidence status update, not a release certification. No tests, Flutter analysis, app execution, CI dispatch, APK/AAB build, live database mutation, Edge Function deployment, PR merge, or store submission has been performed.

| Workstream | Current evidence / branch work | Remaining release gate |
|---|---|---|
| 1. Group messaging | Branch service methods and `MessagesPage` group entry/listing/private creation/conversation opening are present; public joining delegates to the live RPC. | Invitations, member lifecycle/moderation, compile/runtime checks and end-to-end authorization tests. |
| 2. Offline outbox | Current app has only in-memory text retry keys; no encrypted durable outbox dependency or replay worker is present. | Choose compatible encrypted persistence, stable text/image operation IDs, account isolation, retry/backoff and process-death replay tests. |
| 3. Media | Private bucket upload service validates image signatures and owner/conversation paths. Cleanup function exists in source but is not deployed; its claim RPC is not established in live migrations. | Reconcile object-reference schema, orphan-claim transaction, dry-run evidence, retention policy and operator authorization before deployment. |
| 4. Authentication | Phone/email OTP request and verification services exist; profile provisioning and account-continuity checks are present. | Recovery, contact change, deletion/export, resend/cooldown UX, secure session storage, rate limits and provider configuration. |
| 5. Moderation | Live block/report RLS contracts inspected; actor identity is constrained by RLS. | User-facing report/block flows, trusted moderation console, audit and abuse-response process. |
| 6. Store / wallet | Earlier branch work verifies ownership after purchase RPC and avoids false-success UI. | Provider receipt verification, refund/revocation, subscription lifecycle, concurrency normalization and durable idempotency tests. |
| 7. Android platform | Flutter manifest and package list read; current manifest does not prove a complete production Android project. | Verify Gradle wrapper, Android manifest, signing, permissions, app links, SDK versions and reproducible release configuration. |
| 8. Legal / operations | Release-readiness documentation exists. | Final privacy policy, terms, support contact, data retention/deletion process, incident response and store declarations. |
| 9. Quality assurance | No test or build evidence is claimed. | Unit, integration, RLS/security, offline, device compatibility, accessibility, performance and regression suites; execute only after authorization. |
| 10. Release | PR8/9/10 remain Draft/open/unmerged; PR10 is not mergeable and its head is one commit behind/diverged from its base. No merge performed. | Reconcile stacked branch ancestry, review, explicit merge/build/deploy approval, signed artifact verification and store submission. |

**Current gate:** BLOCKED. The ten workstreams are coordinated, but none is certified complete solely from source presence. The 26 live migration history entries still lack an authoritative tracked source reconstruction; do not fabricate migrations or apply schema changes from incomplete history.

## Release blockers

## Changes started on the release branch

- Added the stable Supabase Flutter v2 client dependency (minimum Dart SDK raised to 3.4, compatible with the existing project baseline).
- App startup now initializes Supabase when `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY` are supplied as build-time defines; the app can still open without them, but Supabase-backed features remain unavailable.
- Added a Supabase phone OTP service using the official Auth SDK. OTP delivery depends on a real SMS provider configured in Supabase Auth.
- These changes are foundation work only: the existing screens and `ApiService` still use the legacy API and have not yet been migrated to Supabase. No database mutation, build, test, or deployment was performed.
- Added an initial Supabase messaging repository for listing the signed-in user's conversations, loading messages, listening to message changes, and sending text messages. It relies on the existing membership RLS checks and never accepts a sender UUID from the UI. The existing MessagesPage is still local-only until the UI is migrated and the flow is exercised against an authenticated test account.


### CRITICAL — live database exposure finding
- [ ] The Supabase table inventory reports `private.gold_plan_price_history` with RLS disabled. The Supabase advisor classifies this as critical and warns that anon/authenticated client roles may access its rows. Do not assume the private schema name alone makes this safe.
- [ ] Before enabling RLS, define the intended access model. Current schema shows a `changed_by` foreign key to `auth.users`; price history should normally be readable only through a trusted owner/admin path and never writable directly by clients.
- [ ] Review grants and all RPC/function paths, then enable RLS and add the narrowly scoped policy or revoke direct client grants as appropriate. The suggested statement alone is not a complete fix because enabling RLS without a policy can block legitimate access.


### P0 — Architecture and data integrity
- [ ] Select one production identity and data authority. Current Flutter client calls a legacy PHP REST API; the live Supabase project has a different schema and identity model.
- [ ] Replace or formally retire the legacy PHP database contract. Its `users`, `otp_codes`, `rooms`, legacy message columns, and `subscriptions` contract do not match the live Supabase schema.
- [ ] Define a single authentication contract. Do not send the legacy HS256 token to Supabase/PostgREST as if it were a Supabase Auth access token.
- [ ] Migrate user identity and message history with explicit mapping, reconciliation, rollback, and duplicate handling before switching production traffic.
- [ ] Keep the service-role/secret key exclusively on trusted server infrastructure.
- [ ] Review the active `owner-bind` Edge Function: it forwards the caller's bearer token to the owner-binding RPC, has JWT verification enabled, and currently allows wildcard CORS. Confirm the trusted mobile/web origin policy and verify end-to-end identity binding before release.

### P0 — Authentication and account security
- [ ] Enable Supabase leaked-password protection and configure password policy.
- [ ] Implement verified phone/email enrollment using a supported provider; do not return OTPs to production clients.
- [ ] Apply rate limits by phone, IP, and abuse signals; make OTP consumption atomic and single-use.
- [ ] Implement session refresh/revocation, logout invalidation, device/session management, and blocked-account enforcement.
- [ ] Store mobile credentials in platform-backed secure storage; remove long-lived bearer tokens from ordinary preferences.
- [ ] Complete account deletion, recovery, and privacy/export flows.

### P0 — Authorization and ownership
- [ ] Protect the canonical founder identity from reassignment at database level.
- [ ] Audit every public RPC wrapper and its private implementation for grants, role checks, fixed search_path, input validation, and safe error handling.
- [ ] Verify that moderator/admin privileges come only from trusted app metadata or server-side role records, never user-editable metadata.
- [ ] Review all exposed tables, views, functions, and default privileges. RLS without a policy is not a substitute for a documented access model.
- [ ] Add automated authorization tests for cross-user reads/writes, blocked users, conversation membership, group membership, and moderator actions.

### P0 — Core social features
- [ ] Replace the local-only MessagesPage with the production messaging repository.
- [ ] Connect sign-in, profile, follow/block, conversations, groups, channels, posts, comments, notifications, and reports to the same identity authority.
- [ ] Verify membership-based read/write rules and Realtime authorization for each conversation.
- [ ] Make offline queue durable, bounded, encrypted where appropriate, attachment-aware, and idempotent; handle retry/backoff and permanent failures.
- [ ] Add pagination, cursor-based synchronization, delivery state, message edit/delete rules, and abuse controls.

### P0 — Payments, wallet, Gold, and store
- [ ] Keep all balances and entitlements server-authoritative; local game coins must never be treated as purchased currency.
- [ ] Complete provider checkout, signed webhook verification, amount/currency validation, replay protection, and idempotent fulfillment.
- [ ] Add reconciliation for pending/failed/refunded/disputed orders.
- [ ] Verify atomicity and concurrency behavior for wallet transfers, reward claims, store purchases, discount redemptions, and subscription grants.
- [ ] Add immutable financial ledger constraints and admin audit records.
- [ ] Do not enable purchase UI until a real provider and end-to-end verification are operational.

### P0 — Storage and moderation
- [ ] Verify upload, download, replacement/upsert, and delete policies for each private bucket.
- [ ] Enforce object path ownership and conversation/group membership on every operation.
- [ ] Use short-lived signed URLs where appropriate; validate MIME type, size, and content server-side.
- [ ] Complete report review, moderation audit, appeal, retention, and escalation workflows.
- [ ] Add abuse prevention for spam, impersonation, harassment, and malicious uploads.

### P1 — Android release engineering
- [ ] Confirm Android platform project files and Gradle configuration are present and reproducible.
- [ ] Pin Flutter/Dart and Android build toolchain versions; commit dependency lockfiles.
- [ ] Verify every declared asset exists at the exact path and generate launcher icons from the approved source.
- [ ] Set production application ID, version/build number, signing configuration, minimum/target SDK, permissions, network security policy, and release obfuscation/symbol handling.
- [ ] Keep signing keys and service credentials in protected CI secrets, never in Git.
- [ ] Add CI stages for formatting, static analysis, unit/widget tests, dependency audit, Android release build, and artifact provenance.
- [ ] Add crash reporting, privacy-safe telemetry, health monitoring, alerting, and rollback procedure.
- [ ] Prepare store listing, privacy policy, terms, data safety declarations, support contact, age/content rating, and regional compliance review.

### P1 — Performance and reliability
- [ ] Add indexes only after query-plan and representative workload review; do not remove currently unused indexes solely from advisor output.
- [ ] Establish pagination limits, payload limits, request timeouts, bounded retries, and connection pooling.
- [ ] Measure cold start, memory, frame stability, battery/network use, API latency, and database query latency on representative Android devices.
- [ ] Validate backup retention, point-in-time recovery availability, restore procedure, and migration rollback.
- [ ] Add load, soak, failure-injection, and concurrent financial-operation tests before public launch.

## Verified implementation facts

- Flutter currently uses `ApiService` with a configurable legacy HTTP base URL and stores its token/user using `SharedPreferences`.
- The Flutter messaging screen currently displays local in-memory messages; it is not connected to the API.
- The Flutter client exposes a local coin balance and stage unlocks through `SharedPreferences`; this is not a production wallet.
- The PHP API depends on legacy tables such as `users` and `otp_codes`, and its schema file defines a legacy data model.
- The live Supabase project has a different public schema and uses Supabase Auth identity/RLS. These two models have not been shown to interoperate.
- The live project has 26 recorded migrations at the time of assessment.
- Supabase security advisors report leaked-password protection disabled and four RLS-enabled tables without policies (`private.app_owner`, `public.discount_campaigns`, `public.discount_codes`, `public.discount_redemptions`). Direct grants and privileged RPC access must be reviewed together.
- Supabase performance advisors report 53 unused indexes. No index removal is authorized by this report.
- Four Storage buckets are private; policy coverage must be verified for all CRUD/upsert paths.
- The Android Gradle/manifest files and dependency lockfile were not found at the checked repository paths during this assessment. Repository structure must be inspected before assuming a reproducible Android release build exists.

## Required release sequence

1. Approve the target architecture and canonical identity source.
2. Build and review the migration plan on an isolated development database.
3. Implement authentication, authorization, and data migration.
4. Integrate Flutter screens with the production repositories and remove mock/local-only purchase and messaging behavior.
5. Complete storage, moderation, payment, and notification integrations.
6. Add CI, tests, observability, backup/restore, and release signing.
7. Execute security, functional, performance, recovery, and device-compatibility gates.
8. Release to a closed testing track; expand rollout only after telemetry and support readiness are acceptable.

## Safety rules for release work

- Never commit credentials, OTPs, JWTs, service-role keys, signing keys, or production user data.
- Never run schema mutations against production as part of exploratory work.
- Never claim a build, test, migration, or payment integration passed without an actual recorded result.
- Treat any unverified feature as incomplete and keep purchase/production claims disabled until end-to-end verification.


## Seven-track implementation update

### 1. Founder identity and ownership
- Existing private owner binding remains unchanged; the owner identity must continue to be validated by Supabase Auth and server-side owner checks.
- Added a branch-only migration trigger that prevents changes to the canonical owner UUID and owner name. It is NOT applied to production.
- No owner UUID, email, or account identifier is exposed in this report.
- Phone OTP alone is not treated as proof of founder ownership; the existing verified-email owner-binding rule remains authoritative.

### 2. Authentication and account security
- Added Supabase phone OTP sign-in, an authenticated app gate, and sign-out. Iranian local/international phone formats and Persian/Arabic digits in OTP codes are normalized.
- Newly verified accounts provision their own `profiles` row under the existing self-insert RLS policy.
- Removed the unused Flutter `ApiService` that persisted legacy PHP JWTs in SharedPreferences; a repository-wide check of the Flutter source files found no remaining imports or references. The standalone PHP backend and its legacy schema still require retirement or a deliberate migration plan. Secure Supabase session-storage review remains open.

### 3. Database permissions and security
- Added a release-branch migration to enable RLS on `private.gold_plan_price_history`.
- Read-only inspection confirmed the table is owned by postgres, has no direct anon/authenticated grants, and is written by the postgres-owned SECURITY DEFINER owner-guarded price-change routine.
- The migration is committed but NOT applied to the live database. No production SQL was executed.

### 4. Messaging and social features
- Replaced the local-only MessagesPage with Supabase conversation listing, realtime message display, and authenticated text sending.
- Added username-based public profile lookup and a new-chat dialog; direct-conversation creation checks profile visibility and two-way blocks before inserting members.
- The existing offline outbox and legacy room messaging are not yet migrated to Supabase; attachment UI and push notifications remain outstanding.

### 5. Wallet, Gold subscription, and store
- Added server-authoritative wallet balance and transaction history reads, reward claim, coin transfer, store catalog, store purchase, coin package, and Gold subscription access methods.
- The Gold screen now displays server wallet balance separately from device-local game points.
- Real payment checkout and signed provider webhook verification remain unavailable; coin packages are catalog data only and cannot be purchased through an unverified flow.

### 6. Media, profiles, notifications, and moderation
- Added private avatar and chat-image upload helpers using user-owned storage paths and current bucket limits.
- Added profile provisioning, profile read/update/avatar, report submission, notification listing, and notification read operations.
- Profile editor now lets users set public/private visibility and opt into public username discovery.
- Added profile editor and notifications screens. Upload and moderation flows have not been exercised against test accounts.

### 7. Reliability and release readiness
- Changed the APK workflow to manual dispatch only so code updates do not automatically start analysis, tests, or APK generation without explicit authorization.
- GitHub Actions had already started PR build/test runs before this workflow change. The latest run reached Flutter analysis successfully, failed at the existing widget test, and skipped APK generation; the widget test was updated to reflect the new unauthenticated startup gate. These runs were triggered automatically by the pre-existing PR workflow, not manually. No further automatic runs are enabled on this branch.
- Android platform files and `pubspec.lock` are not present in the repository baseline; the existing workflow generates Android files dynamically. Reproducible release signing, CI verification, backup/restore, and production load tests remain open.


- Store UI is now connected to the active item catalog and purchase RPC with explicit confirmation; real-money checkout remains disabled.

- Founder identity immutability migration: `backend/database/migrations/202612270002_protect_owner_identity.sql` (branch-only, not applied).


## Current branch correction — 2026-12-27 follow-up

This addendum supersedes earlier implementation-status bullets above where they conflict with the current PR9 source.

- PR9 now has an active Supabase Auth gate and Supabase-backed messaging, wallet, profile, notification, report, and media service code. This does **not** mean those flows are production-verified; test-account validation remains blocked by the explicit no-test/no-build authorization gate.
- The standalone PHP REST API under `backend/` remains a separate legacy trust and schema domain. Its `backend/database/schema.sql` is **not** the complete schema for the active Supabase Flutter services. See `docs/PR9_SUPABASE_SCHEMA_CONTRACT_GAP.md`.
- Account-switch protections now cover local GameScore isolation, MessagesPage, messaging service reads/writes, profile/account service methods, wallet service methods, media service methods, OTP profile provisioning, and nested route presentation. These are client-side defense-in-depth; server-side RLS and authorization remain authoritative.
- The secure Supabase session-storage adapter is not implemented. The branch still has no Android platform files and no `pubspec.lock`; exact dependency resolution, session-key migration, Android Keystore and backup behavior must be reconciled before changing session persistence. See `docs/PR9_SECURE_SESSION_STORAGE_COMPATIBILITY_GATE.md`.
- Offline message delivery/retry is not implemented. The Supabase idempotency constraint and same-payload replay behavior have not been verified from the complete Supabase migration SQL. Do not infer this from the legacy PHP schema.
- The ZIP extraction workflow is now read-only and artifact-only; it no longer pushes extracted contents to `main`. See `docs/PR9_GITHUB_WORKFLOW_SAFETY.md`.
- The Supabase client/schema contract is incomplete in the repository. Table names, selected columns, RPC parameters, Storage buckets, grants and RLS must be compared against the exact live migration history before integration tests or any live change.
- PR #9 remains draft/open/unmerged. The branch has not been tested or built in this follow-up. No live Supabase change, CI dispatch, deployment, merge or release was performed.


### Migration and Storage audit correction — 2026-12-27

The repository-only follow-up found no complete replayable Supabase migration chain and no versioned Storage bucket policies for `avatars` or `chat-attachments`. The two branch-only SQL migrations cover narrow changes only: RLS enablement for the private Gold price history table and UPDATE immutability for two owner identity columns. They do not prove complete owner lifecycle protection, canonical Auth-binding immutability, or Storage authorization. The legacy PHP schema remains a separate database contract. These are explicit release blockers; see `docs/PR9_SUPABASE_SCHEMA_CONTRACT_GAP.md` for evidence and required disposition. No live Supabase operation or runtime verification was performed for this follow-up.

## Media implementation and live Storage audit update — 2026-12-27

The current PR9 branch now includes profile-image gallery selection/replacement, private signed-URL preview, conversation image selection/upload, image-message insertion and signed-URL rendering. It also attempts policy-authorized compensating deletion when avatar metadata updates or image-message inserts fail, and removes the previous avatar after a successful replacement.

Read-only inspection of the configured Supabase project confirmed the `avatars` and `chat-attachments` buckets are private and have active owner-folder, profile-visibility and conversation-membership policies for the relevant operations. The exact policy/helper audit is recorded in `docs/PR9_ACCOUNT_SCOPED_SERVICE_GUARDRAILS.md`.

**Remaining release blocker:** no media-cleanup Edge Function or scheduled orphan reconciler exists in the project (the only deployed Edge Function found is `owner-bind`). Client compensation cannot clean objects left by app termination, network loss or revoked conversation membership. A server-side reconciler with reference checks, a retention window and controlled service-role access remains required before media cleanup can be called fully reliable.

The image-picker dependency is declared, but dependency resolution, Android plugin wiring, end-to-end testing and actual runtime Storage/message operations have not been tested. No tests, Flutter analysis, app execution, CI dispatch, build, deployment, merge or release was performed.

## Server-side media orphan cleanup — branch implementation, not activated (2026-12-27)

This addendum supersedes the earlier statement that no server cleanup design existed; the function and safety proposal are now present in PR9, but are **not deployed or active**.

- Added `supabase/functions/media-orphan-cleanup/index.ts`: private-bucket scan, 30-day retention, strict generated-path allowlist, dry-run by default, per-bucket deletion flags off by default, maximum 50 delete attempts per invocation, and fail-closed handling for reference/list/claim/delete errors.
- Added `supabase/proposals/202612270001_media_cleanup_claims_and_reference_guards.sql`: proposed transaction-scoped advisory locks and durable tombstones shared by the cleanup RPC and profile/message RLS checks. The proposal guards profile INSERT/UPDATE and message INSERT/UPDATE against re-referencing claimed objects. It also checks private bucket status and rejects versioned buckets. **It has not been applied.**
- Added `supabase/operations/media_orphan_cleanup_schedule.sql.example` and `docs/PR9_MEDIA_ORPHAN_CLEANUP_RUNBOOK.md`.
- Read-only live inspection confirms both buckets are private and report `versioning_status = 'DISABLED'`. `supabase_vault` is installed; `pg_cron` and `pg_net` are not installed. Only `owner-bind` is deployed; `media-orphan-cleanup` is not deployed.
- The scheduler template starts in dry-run mode. A real scheduled cleanup requires extension enablement, secret configuration, reviewed SQL application, function deployment, and inspection of dry-run reports.
- The complete live 26-migration history is still absent from the repository. The proposal cannot be safely applied until reconciled with that history and current policies.

No live migration, function deployment, secret creation, extension enablement, cron scheduling, object deletion, test, Flutter analysis, app execution, CI dispatch, build, merge or release was performed. All Supabase inspection in this follow-up was read-only.


## Complete media inventory correction — 2026-12-27

The earlier media notes described only the two buckets used by the current Flutter media UI. A broader read-only live schema audit found four private buckets and eight reference tables:

- `avatars`: `profiles`, `channels`, `groups`, `pages`.
- `chat-attachments`: `messages`.
- `post-media`: `channel_posts`, `posts`.
- `story-media`: `stories`.

All four buckets report private visibility and versioning DISABLED. A live read-only count query found zero objects and zero delete markers in all four buckets at the audit time. The existing avatar visibility helper was profile-only and the post-media visibility helper was posts-only; the SQL proposal extends both to include channel/group/page avatars and channel-post media.

The branch cleanup Edge Function and SQL proposal now scan and guard all four buckets and all eight reference tables. The proposal remains unapplied and the function undeployed. The migration history is incomplete in the repository; no live cleanup is active. The earlier statement that media cleanup was limited to two buckets is superseded by this inventory correction.


## Profile/chat media UI status correction — 2026-12-27

The current PR9 branch already contains both media user flows; earlier wording that profile image selection and chat image sending were not implemented is superseded by direct source inspection.

- Profile: gallery selection, client-side image sizing, JPG/PNG/WebP filtering, 5 MiB service limit, private-bucket upload, profile metadata update, signed preview, success/error state.
- Chat: gallery selection in an active conversation, JPG/PNG/WebP filtering, 20 MiB service limit, private-bucket upload, image-message insertion, and signed image rendering.
- A newly found account-switch race in profile editing has been guarded in `lib/main.dart`: async profile preview/picker/upload/save callbacks are bound to the account that opened the page.
- This does not certify runtime compatibility. Image-picker Android behavior, package resolution, live Storage policies, and end-to-end operation still require authorized verification. The server-side orphan cleanup and policy proposal remain unactivated release gates.


## Messaging reliability correction — current branch source review 2026-12-27

The current `MessagesPage` and messaging service have stronger account-boundary handling than the older checklist text above describes: owner UUID and session generation are captured; Auth changes invalidate the page; image/text send and new-conversation flows re-check account identity after awaits; read/history/stream results are account-bound; and image-message insertion attempts sender-authorized compensation on failure.

The remaining blockers are not solved by these client guards: there is no durable offline text outbox/reconnect worker or proven idempotent retry contract; direct conversation creation is not a single server transaction; and a committed image upload can become orphaned if the session changes before message insertion/cleanup. The branch-only orphan reconciler remains undeployed and its SQL guard proposal unapplied. Runtime verification remains unauthorized and unperformed.


## New branch-only design contracts — 2026-12-27

- **Atomic direct conversations:** `docs/PR9_TRANSACTIONAL_DIRECT_CONVERSATION_RPC_CONTRACT.md` specifies a single transactional server operation, caller identity from `auth.uid()`, participant validation, pair uniqueness, idempotency, and rollback acceptance criteria. No SQL was guessed because the complete live migration history and exact table/policy definitions are not mirrored in the repository.
- **Offline message delivery:** `docs/PR9_DURABLE_MESSAGE_OUTBOX_CONTRACT.md` specifies an owner-partitioned durable queue, stable client message UUID, server-side idempotency, bounded retry/backoff, account-switch pause, and accurate queued/uncertain/accepted UI states. No queue implementation was added because the live idempotency constraint is unverified.
- **Secure session storage:** implementation remains deferred. No lockfile or Android platform tree is present in the repository snapshot, so the exact package resolution, legacy session key, minSdk, backup behavior and Keystore handling cannot be safely established. A new empty secure-store adapter could break existing sessions. Keep the current adapter unchanged until the read-verify-delete migration can be implemented and tested under explicit authorization.

All three tracks remain release gates. No live Supabase operation, test, Flutter analysis, app execution, build, deployment, merge or release was performed.


## Wallet correctness and retry safety gate — 2026-12-27

A source review found that Gold wallet reads and mutations are account-bound on the client, but request UUIDs are generated anew on each method call. A retry after an uncertain timeout therefore does not reuse the original request identifier. Until the live RPC implementation is reconciled, purchases, reward claims and transfers must not be described as retry-idempotent or proven exactly-once.

Added `docs/PR9_WALLET_LEDGER_AND_PURCHASE_IDEMPOTENCY_CONTRACT.md` defining atomic ledger/balance updates, server-derived ownership, concurrency-safe transfers, reward uniqueness, same-ID/same-payload replay, conflict behavior, provider-side paid receipt verification, and the required evidence before implementation. This is design-only; no wallet client code, SQL, RPC, payment integration, live balance or ledger data was changed.

No tests, Flutter analysis, app execution, CI dispatch, build, deployment, merge or release was performed.


## Reporting and moderation security gate — 2026-12-27

A source review found that report submission currently includes a client-supplied `reporter_id`. The client fills it from the current session, but this is not sufficient protection against a modified client. The authoritative database policy/function must derive or verify reporter identity from `auth.uid()`, validate target authorization, isolate report visibility, restrict moderator roles and audit every moderation action.

Added `docs/PR9_REPORTING_AND_MODERATION_SECURITY_CONTRACT.md` with submission authorization, privacy, least-privilege moderation, abuse controls, data minimization, schema evidence and acceptance criteria. This is design-only; no RLS, report data, moderation code or live Supabase setting was changed. Keep report submission and moderation authorization as release gates until the live schema and policies are reconciled.


## Canonical owner identity lifecycle review — 2026-12-27

The branch-only migration `backend/database/migrations/202612270002_protect_owner_identity.sql` blocks UPDATE changes to `private.app_owner.owner_uuid` and `owner_name`. It does not by itself protect INSERT, DELETE, TRUNCATE, delete-and-recreate, other Auth-binding fields, or every privileged routine. The full `private.app_owner` definition, owner-check helper, all privileged write paths and deployed `owner-bind` source must be reconciled before calling founder ownership immutable end-to-end.

Added `docs/PR9_CANONICAL_OWNER_IDENTITY_LIFECYCLE_CONTRACT.md` defining the required single canonical record, Auth UUID binding, lifecycle protections, safe privileged-function requirements, recovery audit and acceptance criteria. No live owner/Auth data, Edge Function, secret, policy or migration was changed. Keep this as a release blocker.

## Unified repair branch consolidated status — 2026-12-27

This section is the current branch-level summary for PR #10 (`unified-repair/2026-12`). Earlier bullets in this file are historical release-branch observations and are superseded wherever current PR10 source audits below are more specific. The PR remains open/draft/unmerged. No runtime verification is claimed.

### Current seven-track disposition

| Track | Current disposition | Required release evidence |
|---|---|---|
| Founder identity and ownership | **Review required / P0.** The branch trigger blocks UPDATE changes to owner UUID/name only; it does not prove singleton lifecycle, Auth binding, all privileged RPC checks or break-glass recovery. | Full live migration history, canonical owner row/constraints, deployed owner-bind source, grants/RLS and negative authorization evidence. |
| Authentication and account security | **Partial / P0.** Email/phone OTP client flows exist. Secure session adapter, migration and Android platform baseline are absent from this tree. | Auth provider/template and throttling verification; exact SDK storage contract; interruption-safe session migration; recovery/revocation and account lifecycle. |
| Database authorization and schema | **Blocked / P0.** The repository lacks a complete authoritative ordered Supabase migration chain. Legacy PHP schema is not the active Flutter schema. | Reconcile every live table, view, RPC, trigger, default grant, RLS policy, Storage policy and function grant before implementing/applying schema changes. |
| Messaging and social | **Partial / P1.** Client account guards exist; direct-conversation creation is multi-request; durable offline outbox and verified server idempotency are absent. Blocking/report enforcement is not proven. | Transactional conversation RPC, durable account-scoped outbox, stable operation IDs, server uniqueness/replay, block-aware authorization and Realtime policy evidence. |
| Wallet, Gold and store | **Blocked / P0.** Purchase UI does not establish canonical entitlement/inventory fulfillment; payment provider and signed webhook verification are not complete. | Authoritative ledger/entitlement schema and RPCs, stable pending IDs, atomic grants, verified receipts/refunds/reconciliation and replay/concurrency evidence. Keep purchases disabled until then. |
| Media, privacy and moderation | **Partial / P0–P1.** Client upload/path checks exist. Four private buckets/eight reference tables were identified in prior read-only review; cleanup function/proposal are not activated. Reporter identity and moderation workflow remain open. | Live policy reconciliation for all buckets/references, membership authorization, cleanup claim migration/deployment, server-derived reporter identity, staff workflow and appeals. |
| Reliability and Android release | **Blocked / P0–P1.** Android platform tree and dependency lock are absent; current manual workflow produces only an internal debug-signed APK and is not store-ready. | Restore reproducible Android inputs, pin toolchain/dependencies, persistent owner-controlled signing, CI/test/build evidence, telemetry, backup/restore and staged rollout/rollback. |

### Public product claims and launch scope

- Do not advertise reliable offline delivery, push notifications, fully operational private messaging, verified moderation/blocking, paid store fulfillment, or production-ready account recovery until their server/provider and runtime gates are evidenced.
- The current client has OTP request/verification code; do not claim phone or email delivery works until SMS provider/email templates, sender configuration, rate controls and real delivery are verified.
- Keep real-money purchase and any wallet/entitlement grant flow disabled until the canonical server-side purchase and fulfillment contract is verified.
- A manual debug-signed APK is for internal inspection only; it is not a Bazaar/Myket submission artifact.
- README and store descriptions must distinguish implemented UI/source scaffolding from end-to-end verified production features.

### Execution boundary reaffirmed

This consolidated assessment is branch documentation only. It does not authorize or claim tests, Flutter analysis, app execution, CI dispatch, APK/AAB build, live Supabase/Auth/Storage changes, Edge Function deployment, secrets/schedule changes, store upload, merge or release.

### Live Supabase owner and RLS read-only evidence — 2026-12-27

A read-only inspection of the active Supabase project adds important precision to the earlier repository-only gates:

- The live migration registry contains **26 migrations**, while the checked-in repository still lacks a canonical ordered `supabase/migrations/` chain. This migration-history drift is a P0 reconciliation gate before any schema change.
- The live `private.app_owner` table has RLS enabled, no policies, no direct anon/authenticated table privileges, and exactly one row with `singleton=true` and a non-null Auth binding. Constraints enforce singleton primary key/check, unique `owner_uuid` and `auth_user_id`, Auth foreign key with ON DELETE RESTRICT, and fixed owner name.
- No non-internal trigger is currently attached to live `private.app_owner`; the branch-only owner UUID/name immutability trigger is not deployed. The live owner binding functions do provide a server-side `auth.uid()` + verified-primary-email binding path, with authenticated-only EXECUTE and fixed search paths on the SECURITY DEFINER internal function. The public wrapper is SECURITY INVOKER and not executable by anon/PUBLIC.
- The active `owner-bind` Edge Function has JWT verification enabled and forwards the caller bearer token to the RPC; it uses the publishable/anon API key, not a service-role key. Wildcard CORS remains a configuration-hardening item if browser clients invoke it.
- **Owner assessment refined:** ordinary-client takeover/edit paths have meaningful live protections; owner lifecycle immutability, operational recovery and full migration-to-Git reconciliation remain open. This is not a claim of full release sign-off.
- The Supabase table inventory flags `private.gold_plan_price_history` RLS-disabled. Direct catalog checks found no anon/authenticated table CRUD privileges and no policies, so direct client exposure is not established by the inspected grant state. Keep the RLS warning open as defense-in-depth/schema hygiene; do not describe it as a confirmed public data leak.
- Supabase security issues also report leaked-password protection disabled. The inspected client currently uses OTP rather than password sign-in; enable/verify this setting if password sign-in is used or planned. OTP provider and rate-limit verification remain separate gates.

All evidence above is read-only. No SQL, migration, grant, policy, trigger, function, Auth setting, secret or Edge Function was changed. No tests, analysis, build or deployment was performed.

### Live database linter and privilege cross-check — 2026-12-27

- Supabase linter reports four RLS-enabled tables without policies: `private.app_owner`, `public.discount_campaigns`, `public.discount_codes`, and `public.discount_redemptions`.
- Read-only privilege checks found no direct anon/authenticated SELECT/INSERT/UPDATE/DELETE grants on any of these four tables. For `private.app_owner`, authenticated has schema USAGE but no table privileges; anon has no private-schema USAGE. For the three discount tables, RLS is enabled and there are no direct client table privileges. These appear service/privileged-path-only at the inspected snapshot; confirm intended RPC paths and grants before adding policies. Do not add broad policies just to silence the linter.
- Supabase performance linter reports 53 unused indexes. This is informational only: do not drop indexes based solely on "unused" status without workload, query-plan, FK and write-cost review.
- The security issues endpoint returned no critical issue records, but the table inventory independently flags `private.gold_plan_price_history` RLS-disabled. Direct table grants to anon/authenticated are absent in the catalog snapshot, so this remains a defense-in-depth issue rather than a confirmed client-access path.

### Live RPC and policy reconciliation update — 2026-12-27

- The live database has 26 registered migrations, while the branch has no canonical `supabase/migrations/` history. Only two SQL files under `backend/database/migrations/` and one proposal exist; they do not reconstruct the live migration source. Do not fabricate the 26 historical SQL files.
- Live direct/group conversation RPCs exist. The live creator trigger automatically inserts the creator membership. The branch's former direct-chat method attempted to insert creator and peer membership again, which conflicted with the membership primary key. Branch code has now been updated to call the existing transactional direct-conversation RPC.
- The live direct-conversation RPC checks peer existence and bilateral block state but does **not** enforce public visibility or username discoverability. The client preflight is not a server authorization boundary. Do not release the new client call until the proposal's server-side profile check is reconciled and deployed.
- Live message INSERT RLS checks sender identity and membership but does not deny direct messages after a block. Block insert cleanup removes follows and notification trigger suppresses blocked notifications; neither currently prevents messages in an existing direct conversation. A proposal adds serialized pair locking and a direct-message guard; not applied.
- Live Storage buckets are all private. Their authenticated object policies scope avatar access by owner/visibility, chat attachments by conversation membership and uploader folder, and post/story media by ownership/visibility helpers. Bucket metadata permits some video/PDF types that the current upload policy/service does not accept; do not advertise broader media upload yet.
- Live public wrappers exist for purchase, reward claim, coin transfer, item transfer, and direct/group conversation creation. The wallet service exposes reward claim, but no confirmed user-facing claim/transfer callsite was found. Purchase still lacks client-side canonical ownership confirmation; concurrent purchase replay can return a uniqueness error rather than normalized success.
- Live Realtime publication includes messages, conversation membership, conversations, blocks, notifications, profiles and social tables. Publication membership is not proof of per-user delivery authorization; runtime acceptance remains required.

### Live Edge Function deployment inventory — 2026-12-27

- The live Supabase project currently lists exactly one active Edge Function: `owner-bind` version 1, `verify_jwt=true`. Its live source forwards the caller bearer token to the owner-binding RPC and uses a publishable/anon API key, not a service-role key.
- The branch previously lacked the deployed `owner-bind` source. It has now been copied into `supabase/functions/owner-bind/index.ts`, and `supabase/config.toml` now records `verify_jwt=true` for it. This is branch-only source alignment; it was not redeployed.
- Live Edge Function inventory does **not** contain `media-orphan-cleanup`. Its repository source/proposal is not an active cleanup service. Do not claim orphan cleanup is deployed or scheduled.
- Live `owner-bind` uses wildcard CORS; narrow to explicit browser origins if needed, while retaining JWT and server-side authorization as the actual controls.

### Store fulfillment UI correction — 2026-12-27

- The store UI no longer treats any non-throwing purchase RPC response as a completed delivery. It checks the response status, confirms the same authenticated account, and reads `user_items` to verify canonical ownership before showing success.
- The wallet service exposes an account-guarded `ownsStoreItem` query. The in-memory idempotency key is cleared only after inventory ownership is confirmed.
- This improves client fulfillment evidence but does not establish durable request-key storage across process death, normalized concurrent replay, real-money payment verification, receipts/refunds, or subscription fulfillment. Do not enable paid purchases based on this change alone.
- Branch-only source change; no tests, analysis, app execution, CI, build or live purchase was performed.

- Read-only live policy inspection confirms `user_items` has authenticated SELECT restricted to `user_id = auth.uid()`, supporting the new post-purchase ownership check without cross-account inventory access. Runtime verification remains pending.

### Group service implementation — 2026-12-27
- Branch-only group data methods now exist in `SupabaseMessagingService`: create group, list groups visible under RLS, join a public group as a regular active member, and obtain/validate the group's conversation through the live RPC.
- GitHub read-back verified the new method signatures and current blob SHA `10268467a60da5135130285308104f556e9cd`.
- Group UI integration and safe handling of duplicate membership, leave/removal, invitations, member management and moderation remain open. This source change has not been tested or analyzed; release gate remains BLOCKED.

### Group UI wiring — 2026-12-27
- `MessagesPage` now includes group discovery, private group creation and group-conversation opening using the existing RLS/RPC-backed service methods.
- The source update has been committed to the repair branch. This is not a tested or analyzed build; the release gate remains BLOCKED pending compile/runtime and authorization verification.


## Fresh database and platform evidence — 2026-12-27

A new read-only Supabase catalog pass confirmed 35 application tables (33 public, 2 private), 76 policies, 67 functions, 22 non-internal triggers, 109 indexes and 223 constraints. A full non-system-schema listing returned 77 tables. The sole application-table RLS exception is `private.gold_plan_price_history`; anon/authenticated/service_role have no direct CRUD grants, and the only discovered application routine referencing it is the owner-guarded SECURITY DEFINER function `private.admin_set_gold_plan_price`. The branch already contains a narrow RLS-enable candidate, but it is NOT applied and must remain pending explicit approval.

The same inspection confirmed the 26 live migration records but no original `supabase/migrations/` source directory in the repair branch. Only two new branch-only SQL candidates exist under `backend/database/migrations/`; the legacy `backend/database/schema.sql` is not the current schema. See [the authoritative catalog snapshot](PR10_AUTHORITATIVE_SUPABASE_SCHEMA_SNAPSHOT_2026-12-27.md). Supabase Auth also reports leaked-password protection disabled.

**Release remains BLOCKED.** The missing original migration source, missing Android/Gradle project and lockfile, direct-message server-side privacy/block enforcement gap (the Flutter client calls the existing public RPC wrapper correctly), incomplete durable offline outbox, unverified auth lifecycle, media cleanup guards, moderation UX, payment receipt/refund lifecycle, and absent authorized QA/build evidence remain release gates.



## Production execution update — 2026-12-27

Completed and read back on `unified-repair/2026-12`:
- Restored the Android platform scaffold using Flutter stable 3.50.4, package id `com.gapino.app`, Android Gradle Kotlin DSL and minSdk 23; generated and committed `pubspec.lock`.
- Added encrypted account-scoped durable text-message outbox with stable client IDs, exponential retry, app-resume/foreground replay and server-side unique-key reconciliation. Image/file payloads are not yet in the durable outbox.
- Added platform secure session storage with verified migration from legacy SharedPreferences, email/phone OTP request/verify/resend methods, resend cooldown UI and global refresh-session revocation control.
- Added user block/report actions, moderator report review and audit, refund review console, support ticket/reply workflows, support moderator inbox, account deletion request/status/cancel UI, privacy/terms summary and Persian legal drafts.
- Added server-side media reference guards, owner-only dry-run cleanup Edge Function, private account deletion queue, payment receipt/event/refund ledger, verified-payment subscription/coin fulfillment RPCs and checkout-order Edge Function.
- Corrected the direct-message RPC assessment: Flutter already calls the public RPC wrapper correctly; the server-side private implementation was missing discoverability checks and a shared pair lock.

Live Supabase now has 38 migration registry entries. All 12 newly applied migration sources are recorded in `backend/database/migrations/`. No payment provider webhook is configured, no live charge/refund has been processed, no deletion worker has deleted accounts, and media cleanup remains dry-run only.

### Current quality gate

Android scaffold and lockfile are committed. Flutter 3.50.4 analysis previously found only 15 informational deprecation notices (no compile errors); the quality workflow was changed to keep infos non-fatal while errors/warnings remain fatal. The latest workflow run is pending behind an earlier in-progress run; widget tests passed on a previous source snapshot, but the current image-outbox/auth changes still need fresh analysis, tests and Android emulator smoke verification. No release APK/AAB has been built or signed.

### Remaining hard blockers

1. Original SQL bodies for the first 26 deployed migrations are still missing from all 29 branches; the 26 historical files must come from the deployment archive/checkout.
2. Supabase Auth leaked-password protection remains disabled; the available connector does not expose the Auth security configuration mutation.
3. Payment provider selection, merchant account credentials and provider-specific signed webhook/refund integration are not configured.
4. Account deletion queue exists, but a reviewed retention policy and deletion worker are still required before claiming full deletion.
5. Durable outbox now covers text and image messages; encrypted media replay still needs fresh workflow and real-device process-death/network-transition verification.
6. Physical-device testing on a real Android handset remains unavailable from this GitHub Actions environment.
7. Legal drafts need the responsible legal entity, contact details, market/age policy, retention schedule and professional review.


Storage upload policies now consult the cleanup-claim lock for all four private buckets, and chat image upserts use a stable object name. The media queue is AES-256-GCM encrypted and account-scoped; no media object has been deleted.


### Legal and support drafts — 2026-12-27

Created dedicated Persian drafts for the privacy policy, terms of service, account deletion/retention and support/incident response. The in-app Settings page includes a privacy/terms summary and a working support ticket route. The drafts intentionally retain placeholders for the legal entity, minimum age/guardian consent, jurisdiction, support contact, retention periods and response SLA. They are not final legal terms and require completion and professional review before public release.


### Live SQL security regression — 2026-12-27

Added and executed `supabase/tests/20261227_security_regression_assertions.sql` against the live project. All nine read-only assertions passed. This verifies current RLS/grants, privileged RPC execution boundaries, moderation wrapper security, direct-message trigger/guard, and Storage cleanup-claim policy coverage. Authenticated multi-user abuse testing and external penetration testing remain outstanding.


## Unified parallel execution

The active seven-track repair queue and evidence-based status ledger are maintained on the `unified-repair/2026-12` branch in [`GAPINO_PARALLEL_EXECUTION_LEDGER.md`](GAPINO_PARALLEL_EXECUTION_LEDGER.md). The release remains blocked until P0 gates have reproducible evidence; branch-only preparation is not production verification.
