# Gapino launch blockers and parallel execution plan

Status: active planning baseline; source/documentation work only. This plan does not authorize database changes, provider activation, deployment, tests, app execution, or release builds.

## Live-state and branch-status correction — 2026-12-27

This dated correction supersedes older snapshots below wherever they conflict:

- The active Flutter client now uses Supabase Auth and Supabase-backed social/profile/conversation/group/story/follow/block/report/notification paths in the inspected source. PHP authentication remains a separate trust domain; the earlier PHP-first statements are historical, not the current Flutter sign-in path.
- The connected Supabase project currently reports 26 remote migration-history records, not seven. The exact SQL bodies are not all mirrored and verified in the repository; the remote inventory is therefore not a replayable migration set.
- The current project issue inventory at warning severity reports one warning: **Leaked Password Protection Disabled**. Security, performance and health check categories report complete. This does not establish that the overall application is secure or launch-ready; password protection relevance depends on the enabled/planned Auth methods.
- The custom `private.gold_plan_price_history` table has RLS disabled, but the prior privilege audit found no direct anon/authenticated SELECT or DML grants. This remains a defense-in-depth review item; no RLS change has been applied.
- The active review change is PR #8 on `fix/gapino-update-story-duplicate-2026-12-27`, targeting `design/no-ci-completion`. It is draft and unmerged. Do not treat the PR branch as the authoritative baseline.
- Owner-binding review confirms one-time binding to the verified owner email and a restricted SECURITY DEFINER predicate, but first binding does not require MFA/AAL2. See `docs/OWNER_BINDING_AND_PRIVILEGED_AUTHORIZATION_READINESS_AUDIT.md`; privileged RPC step-up and recovery remain launch gates.
- Gold review now also records a reward request-ID reuse path that can create a second claim without a corresponding credit. See `docs/GOLD_LEDGER_AND_PURCHASE_CONSISTENCY_REVIEW.md`.
- The source review has identified and corrected profile/session cache and older-message pagination defects on that review branch. Image sending still has no offline retry queue; the shared text outbox remains a separate implementation concern.
- A fresh PHP API audit found the legacy HS256 token path has no demonstrated session revocation/step-up, OTP request throttling is not serialized across concurrent requests, and its conversation endpoints do not enforce bilateral blocks. The PHP API is a separate trust domain and is not the active Flutter auth path; see `docs/PHP_BACKEND_API_AND_TRUST_BOUNDARY_AUDIT.md`.
- The notifications page now clears/rebinds its realtime channel on account changes and discards stale asynchronous loads. This is not OS push: device registration and a server-side push outbox/worker remain absent; see `docs/NOTIFICATION_ACCOUNT_SWITCH_AND_PUSH_GAP_AUDIT.md`.
- No tests, Flutter analysis, app execution, PHP/Composer commands, CI workflows, live SQL changes, provider activation, deployment or APK/AAB builds have been performed under the current hold.

## Executive release assessment

Gapino has useful source-level foundations (authenticated sessions, profile sync, private conversation list and paginated messages, public-room text chat, report pathways, and an owner-bound offline outbox). It is not launch-ready. Source presence is not evidence of deployment, provider configuration, operational readiness, or successful production verification.

## P0 — launch blockers (must close before public release)

| Blocker | Current evidence / gap | Required closure evidence | Dependency |
|---|---|---|---|
| Production backend and environment | Production deployment, domain/TLS, environment isolation, secrets, backup/restore and monitoring are not confirmed | Staging and production deployment records, TLS/security configuration, secret inventory, restore drill, alerts and runbooks | Infrastructure owner |
| Authentication and OTP | Production SMS/OTP provider, delivery callbacks, anti-abuse and recovery flow are not confirmed | Provider integration, verified delivery, throttling, abuse monitoring, account recovery and security review | Provider credentials and backend deployment |
| Personal blocking and privacy enforcement | No personal block relation; private conversation create/send/read and lookup need server-side bilateral policy | Approved schema/API, enforcement on every endpoint, migration rollback plan, security review | Explicit DB approval |
| Contact discovery | Current UI supports consented manual one-number lookup only; no address-book matching or discoverability preference | Privacy threat model, opt-in discoverability, reviewed PSI/OPRF or approved protocol, server-side matching, revocation and rate controls | Block/privacy model and DB approval |
| Stories and follow graph | Stories and follows are local-only; no authoritative server records/feed | Approved schema/API, audience authorization, expiry, moderation, reporting and remote UI state | DB approval, block enforcement |
| Media attachments | API rejects arbitrary attachment_url; no secure upload lifecycle | Private upload intent, quarantine/scanning, object authorization, signed access, deletion and abuse controls | Storage provider and DB/API approval |
| Realtime and push | No production realtime or push provider confirmed | Device lifecycle, privacy-safe push, transactional event outbox, reconnect/cursor recovery, dedupe and operational metrics | Provider choice and backend deployment |
| Payments/subscriptions | Checkout returns 501; no payment provider or authoritative ledger | Provider integration, verified webhooks, idempotent ledger, refunds/reconciliation and store compliance | Merchant/provider credentials |
| Room security and management | Rooms are public; no room_members, private rooms, invites, moderators or owner transfer | Membership/role schema, server authorization for all operations, moderation and abuse policy | DB approval and product decisions |
| Release assurance | No authorized final QA, security/load/accessibility review, signed artifact or store verification | Explicit freeze lift, staged test evidence, signing, privacy disclosures and store checklist | All P0 blockers above |

## P1 — important before broad growth

- Encrypted local storage for unsent message bodies; queue expiry, limits, cancellation and clear pending/failed states.
- Message delivery/read semantics; server-authoritative deduplication and robust retry after uncertain network outcomes.
- Account export/deletion, retention schedules, privacy request workflow and audit coverage.
- Moderator tooling, report SLAs, appeals, abuse throttles and incident response.
- Accessibility review, reduced-motion behavior, localization, low-bandwidth performance and crash/health telemetry.
- Operational capacity planning, database indexes, backup retention and cost controls.

## P2 — post-launch expansion

- Advanced group features, richer story interactions, live streaming, expanded games, recommendations and monetization experiments.
- These must not delay P0 security, privacy, reliability, and operational gates.

## Parallel workstreams

### Track A — social discovery and contacts
1. Preserve current explicit manual lookup consent; never silently read or upload the address book.
2. Define discoverability defaults, opt-out, revocation, abuse controls and bilateral block filtering.
3. Choose a reviewed contact-matching protocol; do not invent cryptography.
4. After separate DB approval, implement schema/API and integrate a native Android permission flow with a non-blocking denial path.
5. Only call it “contacts on Gapino” after matching and server authorization are deployed and verified.

### Track B — messages, blocks and offline reliability
1. Keep existing authenticated conversation and cursor pagination behavior.
2. Approve the personal-block policy and enforce it server-side on create, send, list, read, lookup and notification paths.
3. Move the outbox to encrypted local storage and specify retention, account-switch, expiry and user-visible failure behavior.
4. Add realtime as an optimization; cursor-based API fetch remains the source of truth.

### Track C — stories and follows
1. Keep local-only state visibly labelled as local.
2. Implement server follow graph, private-profile approval, story audiences, expiry and moderation only after schema approval.
3. Replace sample counts/people with server-backed values or remove sample presentation.
4. Integrate reporting and block enforcement before enabling public posting.

### Track D — rooms and moderation
1. Keep current rooms clearly described as public rooms.
2. Design room membership, roles, invites, owner succession and authorization matrix.
3. Reconcile report handling, room moderation and member blocking.
4. Do not expose private-room UI before server authorization exists.

### Track E — media, push and realtime
1. Keep attachments disabled and arbitrary attachment_url rejection intact.
2. Select storage and push/realtime providers; keep secrets outside source control.
3. Implement private media quarantine and access lifecycle.
4. Implement transactional notification events, device revocation, deduplication and recovery.

### Track F — release operations and compliance
1. Confirm backend hosting, domain/TLS, environment separation and managed secrets.
2. Configure OTP and payment providers only with approved credentials and compliance review.
3. Establish monitoring, alerts, backups, restore drills, incident response and deletion operations.
4. After explicit authorization only: run QA/security/load/accessibility checks, sign builds and prepare store submissions.

## Hard sequencing and approval gates

- Source/documentation work can proceed in parallel while the freeze remains active.
- Database migrations and live data changes require separate explicit authorization; no schema or migration work is applied by this plan.
- Provider activation, production deployment, tests, app execution and APK/AAB builds remain paused until explicitly authorized.
- No public launch claim until every P0 row has concrete, independently verifiable evidence.
- Keep `main` unchanged; work only on `design/no-ci-completion`.

## Immediate next actions

1. Continue source-only audits of API authorization, registration/session lifecycle, report moderation and social UI accuracy.
2. Convert each P0 blocker into a separately reviewable implementation packet with schema/API/UI/operations acceptance criteria.
3. Prepare a dependency-aware migration proposal for later approval, without applying it.
4. Keep a change log with exact commit IDs and verification scope; never report a test, deployment or build that did not occur.

## Additional P0 authentication and moderation detail

- OTP request rate-limit checks need transaction/lock serialization to resist concurrent request races.
- The current seven-day stateless JWT flow has no confirmed server-side session revocation or refresh-token rotation; logout on the client is not token revocation.
- OTP provider callbacks/status reconciliation and moderation audit/governance are not confirmed.
- Source CORS allow-methods now includes PATCH for the existing admin report status route; this source correction is not yet staging-verified.
- See `docs/AUTH_OTP_AND_MODERATION_PRODUCTION_REVIEW.md` for evidence and acceptance criteria.


## Detailed implementation packets

- docs/P0_IMPLEMENTATION_PACKETS.md breaks the six tracks into implementation slices, dependencies, acceptance evidence, and explicit freeze boundaries. It also records a conservative readiness snapshot; percentages are estimates, not test coverage.


## Supabase social integration progress

- Seven remote Supabase migrations are applied and recorded; current advisor checks report no warnings. This is database-level inspection, not end-to-end verification.
- The Flutter client now initializes Supabase, stores sessions securely, and routes the social API adapter through Supabase for profile, conversation, group, story, follow, block, report and notification operations.
- Realtime is wired for message and social feed updates. The in-app notification center is connected to the notifications table.
- See `docs/SUPABASE_SOCIAL_CUTOVER_STATUS.md` for migration versions and remaining blockers. The initial Supabase base schema still needs a repository baseline before a fresh environment can be recreated reliably.


## Revalidation and incremental source work — 2026-12-27 (continued)

- Hardened `ApiService.flushOutbox()` on this review branch: processed queue identity now combines account owner ID and client message ID; a flush stops processing the original account's remaining messages after detecting an account switch; confirmed upserts remove only the matching owner's item; ambiguous failures remain queued for idempotent retry. This is static source work only and still requires runtime tests after the hold is lifted.
- Added `docs/MESSAGING_BLOCK_ENFORCEMENT_AND_PRIVILEGED_RPC_AUDIT.md`. Fresh read-only live catalog review confirms bilateral block enforcement for direct-message creation and message access/insertion; shared-group block semantics remain a product decision. Moderator/owner RPC boundaries and service-role-only checkout are documented.
- Reconciled stale historical status in `docs/PRODUCTION_GAPS_AND_MIGRATIONS.md` and `docs/REPOSITORY_TO_LIVE_DATABASE_MIGRATION_RECONCILIATION.md`: the current project has 26 remote migration metadata entries, but the repository still lacks their exact SQL bodies and a replayable baseline.
- Checkout order creation currently requires service_role and is not executable by anon/authenticated; do not grant client execute. The PHP checkout route remains a placeholder, so provider checkout/settlement is not operational.
- No tests, analysis, app execution, PHP/Composer commands, CI workflows, builds, live SQL writes, RPC calls, Auth changes, Storage changes, or deployments were performed.


## Gold and privileged authorization deepening — 2026-12-27

- Added `docs/PRIVILEGED_RPC_INVENTORY_AND_STEP_UP_READINESS.md`: six live private SECURITY DEFINER admin RPCs were inventoried. They deny anon execution, authorize owner/moderator roles, and use restricted search paths, but no inspected function checks MFA/AAL assurance. The moderator upsert RPCs do not write append-only audit records; the store dashboard returns sensitive order/provider/wallet data.
- Expanded `docs/OWNER_BINDING_AND_PRIVILEGED_AUTHORIZATION_READINESS_AUDIT.md` with the precise role/ACL inventory and the difference between role authorization and MFA step-up.
- Revalidated exact Gold function bodies and table constraints; expanded `docs/GOLD_LEDGER_AND_PURCHASE_CONSISTENCY_REVIEW.md` with payload-reuse behavior in `grant_gold`, wallet-lock/idempotency ordering, zero-price item incompatibility, and the reward-claim-without-credit path.
- Fresh static review of `lib/main.dart` confirms the current game-facing Gold balance, reward issuance, cosmetic purchases, and ownership are still local `SharedPreferences` state. They are not integrated with the server wallet/ledger. This must be resolved before Gold or cosmetic items are presented as transferable/commercial value; a migration policy for existing local balances is required.
- No source-side currency integration was attempted because doing so safely requires the approved account/balance migration policy and server idempotency contract. No tests, analysis, app execution, PHP/Composer, CI, builds, SQL writes, RPC calls, grants, Auth changes, or deployment were performed.


## Local game-economy account isolation finding — 2026-12-27

Static review of `lib/main.dart` found that `GameScore` stores coins, Gold history, cosmetic ownership/equipment, achievements, and game progress under device-wide SharedPreferences keys without a Supabase user UUID namespace or an auth-state listener to clear/reload this static state. This creates a cross-account data-bleed risk on shared devices, in addition to the already documented fact that game coins/rewards/purchases are local-only and not integrated with Supabase wallet/ledger.

Added `docs/LOCAL_GAME_ECONOMY_ACCOUNT_ISOLATION_AND_SERVER_MIGRATION.md` with a phased design. Recommended safe default: preserve existing local progress only as non-transferable legacy progress, do not auto-credit untrusted local coins or cosmetics to server Gold, scope account-owned local data by immutable Auth UUID, invalidate stale writes on account switch, and make server wallet/reward/purchase RPCs authoritative before enabling commercial value. No Dart source or live database was changed in this pass.


## Advertising and shared-device account isolation — 2026-12-27

- Static review of `AdCenterPage` confirms the five ad slots are only local draft editors. Draft title/description/contact/status/duration are stored in device-wide SharedPreferences keys; the UI correctly says they are not submitted or published. These drafts are not an advertiser/campaign service and are not tied to an account UUID, creating cross-account exposure of contact details on shared devices.
- `ManagementPage` keeps ad moderation/publication, group/channel administration, and user/access administration locked until secure server integration; this is safer than presenting mock actions as operational.
- Added `docs/ADVERTISING_DRAFT_AND_ADMIN_WORKFLOW_READINESS.md` with the local-only findings, account-isolation requirement, and full server lifecycle needed before advertising can go live.
- No Dart source or live backend was changed.


## Local profile and message ownership audit — 2026-12-27

- `ProfilePage` in `lib/main.dart` uses device-wide SharedPreferences keys for display name and bio and does not call the existing Supabase `ApiService.updateProfile()` method. This creates a second, conflicting profile source and cross-account exposure on shared devices.
- The local messaging panel stores a `gapino_local_messages` string list in SharedPreferences. It is explicitly local-only, not the Supabase direct/group messaging system, and is not account-scoped. It should be replaced by a clear route to online conversations or retained only as clearly labeled device-private notes with account isolation; never auto-import it into conversations.
- Theme, sound, motion, and notification toggles can reasonably remain device-level preferences; avoid unnecessarily coupling accessibility preferences to account identity.
- Added `docs/LOCAL_PROFILE_MESSAGES_AND_PREFERENCE_ISOLATION_AUDIT.md` with data ownership classification and remediation sequence. No Dart source or user data was changed.


## Authenticated subtree account-switch containment — 2026-12-27

- Added a source-side containment fix in `lib/features/auth_gate.dart`: the AuthGate tracks the active Supabase user UUID, immediately unmounts the previous signed-in widget subtree on user-ID change, and keys the replacement subtree by UUID. This disposes open private/group conversation pages and their realtime channels before the next account's UI is shown.
- The existing refresh-generation guard remains. Static re-fetch confirms the code is present; no runtime tests were run. Test account A→B while a conversation is open, logout, login as B, token refresh with same user, and rapid account transitions after the explicit verification hold is lifted.


## Local profile disclosure correction — 2026-12-27

- Updated the local profile editor copy in `lib/main.dart`: its page subtitle, name-field hint and edit action now explicitly describe the values as local/device-only. This aligns the primary wording with the existing notice that the data is not synchronized or visible as the public Supabase profile.
- This is a disclosure correction only. The local profile values remain device-wide SharedPreferences data and are still not account-isolated; the existing audit remains open. No automatic migration, deletion or upload of legacy local profile text was performed.
- Revalidated the adjacent commerce boundary in `lib/main.dart`: the inspected Gold/cosmetic flow still calls local `GameScore.purchaseCosmetic()`; the app source does not show a connected checkout/provider purchase path. Existing commerce audits remain the authoritative design record; no subscription/payment feature was activated.
- No tests, Flutter analysis, app execution, CI, PHP/Composer, SQL writes, RPC calls, builds or deployment were performed.

## Local profile and note account isolation — 2026-12-27

The review branch now derives the local profile display-name, profile-bio and local-message SharedPreferences keys from the authenticated Supabase user UUID. The helper refuses to produce a key when no authenticated UUID exists. This prevents future reads/writes through those three features from sharing the same preference key across signed-in accounts.

The old unsuffixed keys are deliberately not imported into any account: their owner is unknown. They remain untouched on device and are not uploaded or deleted. This is a conservative containment step, not a complete local-data migration.

Still outstanding:
- GameScore balance, history, cosmetics, achievements and progress remain device-wide.
- AdCenter drafts/contact fields remain device-wide.
- Runtime account-switch, sign-out and persistence behavior still requires authorized testing.
- No tests, analysis, app execution, CI, builds, SQL writes, RPC calls, Auth changes or deployment were performed.
## Advertising draft account isolation — 2026-12-27

The five advertising draft slots now scope title, description, contact, local status and duration preferences by authenticated Supabase user UUID. The old unsuffixed draft keys remain untouched; no automatic legacy ownership assignment or deletion occurs. This does not implement server-side campaign submission or publication.

The GameScore preference family remains device-wide and unresolved. A safe account-scoped refactor must cover every read/write path, asynchronous save queue, account transition and in-memory notifier reset together; local balances must never be treated as authoritative server wallet funds. No tests or runtime verification were performed.

## GameScore auth-transition review and local Gold disclosure — 2026-12-27

Call-site inspection confirms `HomePage.initState()` starts `GameScore.loadCoins()`, while `GameScore` is static and has no direct auth-state subscription/reset. Disposing the signed-in widget subtree through `AuthGate` does not clear static notifiers or counters. Therefore account B can temporarily inherit account A's in-memory game balance/progress, and the subsequent load still reads shared installation-wide keys.

The Gold balance UI now discloses that the displayed credit is local to the current device and is not a server wallet or transferable balance. This does not resolve account isolation. The full safe refactor order and regression cases are recorded in `docs/LOCAL_GAME_ECONOMY_ACCOUNT_ISOLATION_AND_SERVER_MIGRATION.md`.

**Implementation remains deliberately deferred:** all GameScore operations must carry a captured UUID and generation through queued writes, rollback, checkpoints and loads; every notifier must reset on identity transition; legacy global keys must remain untouched; local credits must never be imported as server Gold. No GameScore key rewrite was made in this pass.

## Local preference namespace audit — 2026-12-27

The remaining unscoped SharedPreferences keys in `lib/main.dart` were reviewed. The following are currently device-level presentation/behavior preferences and can intentionally remain shared across accounts on one installation: `gapino_theme`, `gapino_motion_effects`, and `gapino_sound`. The `gapino_notifications` switch is also presently only a local preference; it does not constitute server-side push registration or delivery control. The UI already describes notification and sound preferences as local.

Account-owned content keys for local profile, local message notes, advertising drafts and GameScore must not be treated as device-level preferences. A new async identity-switch race has been documented in `docs/LOCAL_PROFILE_MESSAGES_AND_PREFERENCE_ISOLATION_AUDIT.md`: several local profile/message/ad operations resolve the current UUID after awaiting SharedPreferences, and some resolve it repeatedly during save/rollback. Those operations still need captured-owner key binding and stale-operation guards. This audit did not change the settings keys or claim the account-owned race is fixed.

## Seven-stage parallel remaining-work audit — 2026-12-27

A consolidated audit is now available at `docs/SEVEN_STAGE_PARALLEL_REMAINING_WORK_AUDIT.md`. It organizes remaining work into seven parallel tracks:

1. Captured-owner and operation-generation safety for local profile, message notes and ad drafts.
2. Account-bound GameScore state, queues, checkpoints, purchase rollback and local-credit boundaries.
3. Image upload/send reconciliation, offline retry design and safe orphan cleanup; text outbox controls were separately reviewed.
4. Device-token lifecycle and server-side push delivery architecture.
5. Server-owned advertising, marketplace, payment, moderation and settlement lifecycle.
6. Privileged RPC authorization, MFA step-up, rate limits, audit trails and data minimization.
7. Release readiness, regression evidence, backup/rollback and staged rollout criteria.

New source-level confirmations include: `sendPrivateImage` removes the uploaded object on any message insert exception, which is unsafe under an uncertain post-commit timeout; image sending has no offline retry path comparable to text outbox; text outbox is owner-filtered in one secure-storage key; and notification UI is Realtime/in-app, not evidence of OS push delivery.

The audit explicitly marks unresolved risks as open and does not claim implementation or production verification. PR remains draft/unmerged. No tests, Flutter analysis, app execution, CI, builds, PHP execution, database/RPC/Auth mutation or deployment were performed.

### Stage 3 implementation progress — chat image ownership and uncertain commit

`lib/api_service.dart` now passes the sender's captured UUID into `uploadChatImage`, rejects a session mismatch before upload, checks the same session again before message insertion, and no longer deletes the uploaded object on an ambiguous insert exception. This avoids cross-account upload-path binding and avoids deleting media that may already be referenced by a committed message. It can leave an orphaned object, so server-side reconciliation remains required. Offline image retry and idempotent image-message reconciliation are still open. No runtime or test claim is made.

### Stage 1 implementation progress — local preference account-switch race

`lib/main.dart` now captures the owner UUID in `initState` for the ad center, local messages, and local profile pages. All corresponding preference keys (including rollback keys) are constructed from the captured UUID rather than re-reading the current session after an await. Stale UI completions are ignored unless the widget is mounted and the active UUID still matches. Messages-page room/conversation loads also guard stale UI completion.

Legacy unsuffixed keys remain untouched; device-level settings remain device-level. This does not solve static device-wide `GameScore` state, which is the next separate workstream. No tests, analysis, runtime, CI or build were run; account-switch regression coverage remains mandatory.


## Additional execution contracts — 2026-12-27

### GameScore sequencing gate
The detailed session/generation contract is recorded in docs/LOCAL_GAME_ECONOMY_ACCOUNT_ISOLATION_AND_SERVER_MIGRATION.md. No partial key rewrite is approved. The next implementation change must be a single coherent refactor across session lifecycle, notifier reset, loads, queues, checkpoints, purchases, rollback and every caller. Regression tests remain blocked pending explicit authorization.

### Push architecture gate
A dedicated design is recorded in docs/PUSH_TOKEN_LIFECYCLE_AND_DELIVERY_ARCHITECTURE.md. In-app/Realtime notifications must not be described as OS push. No provider tokens, secrets, functions or deployment have been configured.

### Marketplace architecture gate
The ad editor remains a local draft feature. The campaign/order/payment/moderation lifecycle must be server-owned and auditable before any submit, publish, purchase or settlement control is enabled. The updated advertising readiness audit defines the required state machine and idempotency boundaries.

### Privileged RPC gate
A per-operation authorization and audit matrix is recorded in docs/PRIVILEGED_RPC_AUTHORIZATION_AND_AUDIT_MATRIX.md. Client role flags are presentation only. High-impact operations require server-side owner/role checks and step-up assurance; no live RPC or policy was changed.


## Read-only live RPC catalog reconciliation — 2026-12-27

A read-only review of live function definitions and ACLs is recorded in docs/LIVE_SUPABASE_RPC_CATALOG_REVIEW_2026-12-27.md. It identified concrete P0 gates: step-up assurance is absent from inspected owner-binding/admin function bodies; moderator JWT app_metadata claims need a freshness/revocation strategy; admin_store_dashboard returns broad user-linked order/gift/wallet detail; reward/purchase/gift idempotency keys are not consistently bound to request payloads. The public discount tables flagged by the linter have RLS enabled and no direct anon/authenticated SELECT/INSERT/UPDATE grants; do not treat the linter notice alone as proof of client exposure. The private API schema exposure allowlist remains unresolved.

No RPC, SQL write, grant, policy, Auth setting or deployment was performed. Remediation remains blocked pending exact migration-source reconciliation, staging plan and explicit approval.
