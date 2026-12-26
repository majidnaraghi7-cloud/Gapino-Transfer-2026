# Gapino — Project Completion Inventory

## Purpose and evidence boundary

This inventory summarizes the active branch `design/no-ci-completion` using repository files and static source inspection. It is not a runtime verification, production audit, or claim that every screen works on a device.

The default branch `main` is not changed. The current hold remains active: no app execution, Flutter analysis, tests, PHP/Composer execution, database migration, or APK/build workflow.

## Reporting boundary

Per the project owner's instruction, this inventory does not publish percentage-based progress estimates. Track work through concrete source evidence, external-service configuration, integration evidence and authorized runtime verification instead.

## Evidence by work area

### 1. Games — mostly implemented in source; runtime verification remains

- The approved scope is exactly two games: Mind Room and Brain Arena.
- Each game has 80 fixed questions across 10 stages, plus a parameterized endless path.
- Source/design records describe local progress, checkpoint snapshots, anti-repeat history, untimed memory practice, and stage-specific scoring adjustments.
- Brain Arena's opponent is a local simulation, not a real online player or multiplayer service.
- Source content and question-bank references exist.
- Remaining: static consistency review, confirm no stale/legacy game entry points are exposed, and later verify timing, scoring, persistence, restart and device behavior during the authorized QA phase.

### 2. Visual identity and navigation — substantial groundwork, final validation outstanding

- The app source includes the shared animated background, ambient effects, theme accent selection, page transitions, and a setting to reduce/disable motion.
- The shared background is intended to appear across the app's primary and nested routes.
- The visual identity documents record the red/gold/dark palette, logo source, creator credit and four theme choices.
- The repository includes launcher/logo and background assets.
- Remaining: confirm actual launcher mipmap output during an authorized build, verify the exact logo asset visually, review all page-specific contrast and RTL layouts, inspect smaller screens, and verify accessibility behavior.
- The existence of assets or configuration does not prove the final Android launcher icon is correct.

### 3. Core app pages and local features — partial

- Main source contains home/dashboard, messages, discovery, Gold/rewards, profile, settings, themes and additional management/help surfaces.
- Profile editing and selected preferences are locally persisted.
- The shared motion setting is persisted and respects a user toggle.
- Some social and messaging surfaces explicitly identify placeholder/sample content.
- The README's knowledge section reports 526 entries, but only 46 are fixed topic questions and 480 are generated arithmetic questions. This must not be represented as 500 diverse curated general-knowledge questions.
- Remaining: preserve the approved navigation placement in the newer design; review empty/loading/error states, complete support/report/block/moderation paths, review accessibility and confirm every feature's local-versus-online status.

### 4. Backend, messaging and social — foundation only

- A PHP REST API and PostgreSQL schema exist in the repository.
- The API source includes OTP, rooms, conversations, messages and subscription-related routes.
- The Flutter API service contains HTTPS-only request handling, local message caching and an owner-bound offline outbox.
- The backend README explicitly says it is a development foundation and that the Flutter client is not yet connected as a production service.
- Text messaging has a server route, but attachments are not implemented; message pagination, push notifications, media storage and production deployment remain outstanding.
- Group cards and some social surfaces are explicitly sample/local UI, not live group services.

- The groups/channels/community/public-page design contract is recorded in `docs/GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_CONTRACT.md`. It distinguishes the current public-room primitive and local/sample YOU & ME cards from the proposed server-managed object, membership, publishing and moderation model. This is design-only; no social API, schema, membership or role implementation is claimed.
- The notification/device/realtime contract is recorded in `docs/NOTIFICATIONS_DEVICE_REGISTRATION_AND_REALTIME_PRESENCE_CONTRACT.md`. It separates Android permission, local preferences, account/category consent and server push preferences; specifies token lifecycle, durable fan-out, privacy checks, notification history, realtime synchronization, approximate presence and typing/read-receipt controls. It is design-only; no provider, device token, push API, realtime service or schema is configured or implemented.
- The search/discovery/follow/feed contract is recorded in `docs/SEARCH_DISCOVERY_FOLLOW_GRAPH_AND_PERSONALIZED_FEED_CONTRACT.md`. It defines typed privacy-filtered search, Persian text normalization, profile discoverability, follow versus friendship, block precedence, transparent feed modes, recommendation safeguards, stories prerequisites and proposed API/data models. It is design-only; no search index, social graph, feed endpoint, ranking model or production data is implemented.
- The stories/live/calls contract is recorded in `docs/STORIES_LIVE_BROADCAST_VOICE_VIDEO_AND_GROUP_CALLS_CONTRACT.md`. It defines local-draft versus published-story states, private media authorization, live-session lifecycle and roles, call invitation/privacy states, group-room admission, device permissions, network resilience, recording consent, abuse controls and proposed API/data models. It is design-only; no media provider, signaling service, TURN infrastructure, call API, live service or production data is implemented.
- No production server deployment, real SMS provider, push provider, or end-to-end live messaging verification is established by the repository evidence.

### 5. Authentication and sessions — design advanced, implementation transition not complete

- The current Flutter client uses the PHP API's own bearer token flow.
- Static source inspection shows the token is persisted under `gapino_token` using SharedPreferences. This is not a secure token vault; secure-storage migration and review are outstanding.
- The PHP API's seven-day HS256 token is distinct from a Supabase Auth access token. The two must never be interchanged.
- The proposed Flutter/PHP wire contract is documented in `docs/PHP_AUTH_API_CONTRACT_FOR_FLUTTER.md`; it distinguishes current legacy responses from target challenge-ID, stable-error, `/v1/me`, and server-revocation behavior.
- The Android credential migration plan documents moving the legacy SharedPreferences bearer token to Android Keystore-backed secure storage, validating it through `/v1/me`, and preventing outbox activity before authenticated bootstrap.
- Supabase JWT verification, legacy-account linking, challenge/recovery, audit, privileges, and session lifecycle are documented as design contracts.
- The Supabase mapping migration is a repository file only; it has not been applied to the database.
- SMS provider setup, deployed PHP database inventory, Supabase Auth integration, account linking, server-side session revocation and Flutter migration remain outstanding.

### 6. Gold, rewards, advertising and monetization — local demonstrations

- Gold balance, cosmetic ownership, and some reward history are local app state.
- The ad center is a preview/demo; it does not submit live campaigns to a server.
- No ad network, publisher account, sponsor campaign, payment gateway, verified callback, or server-authoritative wallet is connected.
- The PHP checkout route intentionally returns HTTP 501 until a real payment provider is configured.
- Remaining: server-authoritative ledger, idempotent reward claims, verified payment callbacks, provider selection, campaign review/management, privacy/consent and age-appropriate ad settings.

### 7. Release engineering and QA — not yet started by design

- The active branch has a manual-only APK workflow safeguard documented in project history.
- The project owner has explicitly deferred tests, app execution, Flutter analysis, PHP execution, and APK generation until the design and implementation work is complete.
- No release-ready claim can be made before the authorized final QA/build/device review.
- Remaining: dependency and platform review, authorized automated/static checks, integration/security testing, Android build, physical-device checks, store/privacy preparation, signing and release process.

## Critical risks and dependencies

1. **Token storage:** the legacy PHP bearer token is currently stored through SharedPreferences. Plan a secure-storage migration before production use.
2. **Backend not production-approved:** repository code is not evidence of a deployed, monitored production backend.
3. **Authentication split:** PHP HS256 and Supabase sessions are separate trust domains; Supabase Auth setup and migration remain unfinished.
4. **Messaging scope:** no production push, attachment upload, media authorization, or full group service is established.
5. **Commercial features:** payments, live advertising, sponsored campaigns and server-authoritative Gold are not active.
6. **QA hold:** no runtime/build evidence is available until the owner authorizes the final phase.
7. **Scope reconciliation:** verify the exact six primary destinations and ensure old/placeholder game or feature routes do not conflict with the approved product scope.

## Next work sequence

1. Complete a static source inventory of navigation, games, profile, Gold, settings, discovery, messages and management surfaces.
2. Complete the PHP/Flutter authentication wire contract and review token persistence; design secure-storage migration without changing runtime code yet.
3. Preserve the approved newer navigation map and identify every placeholder or local-only feature.
4. Close identity/session and deployment prerequisites before activating account-bound services.
5. Resolve social-object policies and notification/realtime provider, consent, privacy and operational decisions before implementation.
6. Keep tests, execution, PHP/Composer, Flutter analysis, database migrations and APK builds paused until explicit approval.

## Reporting rule

In progress reports, distinguish:
- source code present;
- design documented;
- external service configured;
- integration verified;
- runtime/device verified.

Do not mark a feature complete for release merely because its UI or design document exists.

## Progress update — 2026-12-26 static review


### Newly reviewed game data boundaries
- Added static review of reward input validation, per-game metric consistency, bonus-aware scoring, and global session-counter semantics: `docs/GAME_SCORE_INPUT_AND_METRIC_VALIDATION_REVIEW.md`.
- `recordGame()` accepts unvalidated numeric metrics; `add()` can award one Gold for non-positive points; these are defensive-boundary gaps, not demonstrated exploits in the current visible UI.
- Brain Arena bonus points mean a naive `score <= questions * 10` validation rule would be incorrect; score validation must account for mode and stage.
- Global `played` remains semantically mixed because `add()` is called at different granularities by legacy and knowledge game paths.

### Progress reporting distinction
- Static review coverage: the Gold ledger/purchase path, unlock/checkpoint recovery, and game score/metric boundary have now been documented; this is audit coverage, not implementation completion.

## Progress update — 2026-12-26 session and offline messaging review

Static review added: `docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md`.

- The Flutter bearer token is stored in ordinary SharedPreferences; secure-storage migration remains a production prerequisite.
- The inspected PHP API issues seven-day HS256 tokens and checks the user/block state on requests, but the inspected paths do not provide server-side per-session revocation or logout.
- The token claim profile has no visible issuer, audience, purpose, or session identifier.
- The offline outbox correctly binds messages to an owner ID and checks the active account/token before automatic sending; the server schema also has a sender/client-message idempotency index.
- Outbox persistence results are not checked, the process-wide flush flag can delay a newly active account, and logout leaves owner-scoped cached content and queued messages on-device.
- The client queue lacks local size/retention bounds and may let a permanently invalid item block later queued items.
- OTP records are inserted before SMS delivery; a provider failure can leave an unconsumed record until expiry.

### Progress reporting distinction



## Reporting, blocking and moderation follow-up — 2026-12-26

Static review recorded in `docs/REPORTING_BLOCKING_AND_MODERATION_STATIC_REVIEW.md`:
- A `reports` table exists, but the inspected PHP API has no report submission or moderator queue endpoints.
- The report schema lacks an exactly-one-target invariant, constrained status values, and structured moderation decision/audit fields.
- `is_admin` is loaded into the authenticated user record but no admin-only moderation authorization route is implemented.
- No user-to-user block relationship or block/unblock API was found; `users.is_blocked` is only a platform-level account status.
- Conversation creation and message delivery do not check bilateral user-block relationships.
- The management UI explicitly labels moderation and user-management tools as disabled; the social rules mention reporting, but no functional client report action was found in the inspected source.
- Phone lookup has account/IP rate limits but no discoverability consent/opt-out field in the inspected schema/query.

Recommended remediation: implement server-enforced block relationships first, then report intake and moderator queue behind centralized admin authorization, with immutable audit history and later authorization/abuse tests.



## Profile privacy and discoverability review — 2026-12-26

Static review recorded in `docs/PROFILE_PRIVACY_AND_DISCOVERABILITY_REVIEW.md`:
- Profile name and bio are edited and stored locally through SharedPreferences; no server profile update route was found.
- Exact phone lookup returns user id/display name and is rate-limited per account/IP, but no discoverability consent/opt-out is represented in the inspected schema/query.
- `/v1/me` and OTP response expose phone and administrative/enforcement flags in the user object; client DTO should be minimized and server roles must remain authoritative.
- Database profile field limits differ from local editor limits; no server-side profile edit validation exists because no edit endpoint was found.
- No profile/avatar/bio visibility model or account export/deletion workflow was surfaced in the inspected routes.
- Positive safeguards: HTTPS-only client API, rate-limited lookup with transaction advisory locks, local profile save-result checks, and limited lookup response fields.

Recommended order: define privacy defaults, separate public profile from private account data, add server-backed profile contracts, enforce discoverability consent, then specify export/deletion/retention and local-data cleanup.



## Settings, notifications and advertising drafts review — 2026-12-26

Static review recorded in `docs/SETTINGS_NOTIFICATIONS_AND_AD_DRAFTS_REVIEW.md`:
- Notification and sound switches are local SharedPreferences preferences; no push-token/device registration or server notification preference endpoint was found.
- Motion preference is device-local and updates the app motion notifier; this is appropriate as a device/accessibility setting if labeled accordingly.
- Notification preference defaults to enabled locally; this must not be interpreted as consent for future push categories.
- Ad center holds up to five local drafts and explicitly states that real submission, scheduling and publication are not connected.
- Ad drafts are stored in unscoped local keys; account-switch/shared-device lifecycle behavior needs a defined policy.
- Campaign review, advertiser verification, moderation, billing reconciliation, reporting and appeals are not implemented in the inspected API.



## Media, attachments, groups and channels review — 2026-12-26

Static review recorded in `docs/MEDIA_ATTACHMENTS_AND_GROUPS_STATIC_REVIEW.md`:
- Flutter message send and offline outbox are text-only; no file metadata, bucket/object path, upload state, or attachment retry lifecycle is present.
- The PHP `POST /v1/messages` route explicitly rejects `attachment_url` with HTTP 422, despite the database insert shape retaining an attachment column.
- Four private Supabase Storage buckets are documented, but Flutter's custom backend token is not a Supabase Auth JWT; the Storage identity bridge must be resolved before client uploads.
- Post/story media read policies are documented as owner-folder-only; content-aware access for other permitted viewers is not yet designed.
- Message history returns the latest 100 rows without cursor pagination.
- You & Me people/channel cards are hard-coded sample data; the page explicitly identifies itself as a preview and following as device-local.
- The inspected PHP router has public room text messaging but no complete group/channel lifecycle API for discovery, membership, roles, invitations, posting controls or moderation.

Recommended order: resolve identity mapping; design attachment metadata and authorization; implement private-bucket upload and signed retrieval; add attachment-aware offline retry; add message pagination; then implement server-backed groups/channels and replace preview data/local following.



## Visual animation and rendering cost review — 2026-12-26

Static review recorded in `docs/VISUAL_ANIMATION_PERFORMANCE_STATIC_REVIEW.md`:
- Each `GapinoVisualBackground` owns a particle-layer animation controller; multiple mounted route backgrounds can therefore create multiple active controllers.
- The particle painter draws 24 particle positions, six large blurred ambient lights, and an individual blurred glow for each particle.
- A separate global `GapinoLightShowOverlay` draws another six blurred lights above the navigator, duplicating the ambient-light effect in page backgrounds.
- The reduced-motion foundation is present: OS `disableAnimations`, `TickerMode`, and the local motion toggle all stop animation; a static particle frame remains.
- No FPS, memory, battery, or device-performance claim can be made because profiling and app execution remain on hold.

Recommended order: avoid duplicate ambient-light rendering, ensure inactive routes do not keep ticking, retain reduced-motion behavior and repaint isolation, and profile representative Android devices only after the owner lifts the hold.



## Infrastructure remediation roadmap — 2026-12-26

A dependency-aware implementation sequence is recorded in `docs/INFRASTRUCTURE_REMEDIATION_ROADMAP.md`. It orders work as: P0 identity/session foundation; P1 profile/privacy and block enforcement; P2 media/messaging; P3 groups/channels/reporting; P4 server-authoritative Gold/rewards/payments/advertising; P5 notifications, operations, performance and controlled release verification.



## Identity and session integration readiness audit — 2026-12-26

Static review recorded in `docs/IDENTITY_AND_SESSION_INTEGRATION_READINESS_AUDIT.md`:
- PHP phone OTP issues a separate seven-day HS256 application JWT; Flutter stores it in ordinary SharedPreferences.
- Supabase Auth and Storage identities remain disconnected. The PHP JWT is not a Supabase access token.
- The base PHP users schema has no Supabase mapping column; the nullable unique mapping exists only in an unapplied migration file.
- The inspected PHP token has no visible per-session identifier/revocation lookup; Flutter logout clears local values only.
- The proposed dual-token account-link header is absent from current CORS allowed headers.
- A global legacy-auth gate currently precedes protected route dispatch; staged Supabase support must not replace it globally.
- OTP consumption is committed before the subsequent PHP user upsert and token issuance, creating a reliability boundary if provisioning fails.
- Supabase phone OTP provider, trusted issuer/JWKS/audience configuration, verifier, and mapping workflow remain prerequisites.


- Additional dependency check: `pubspec.yaml` declares `shared_preferences` and `http`, but not `flutter_secure_storage` or `supabase_flutter`; the mobile-side secure session and Supabase Auth client foundations are not yet present.


## PHP session revocation and OTP provisioning contract — 2026-12-26

Design contract recorded in `docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md`:
- Defines a target `jti`-backed server session record and strict issuer/audience/expiry/subject validation, while preserving compatibility planning for existing seven-day legacy tokens.
- Specifies server-verified current-device logout, step-up protected logout-all, and an optional minimal session inventory.
- Defines transaction sequencing so newly issued tokens correspond to committed server-side session records.
- Addresses the current OTP reliability boundary: the route commits OTP consumption before PHP user provisioning and token issuance; the target contract keeps provisioning/session issuance and OTP consumption consistent.
- Explicitly preserves separation between PHP API tokens and Supabase Auth tokens and prohibits client-authoritative identity claims.



## Live Supabase database snapshot and remaining work — 2026-12-26

Read-only live catalog snapshot recorded in `docs/LIVE_DATABASE_SNAPSHOT_AND_REMAINING_WORK.md`:
- Project Gapino is ACTIVE_HEALTHY; PostgreSQL 17.12.
- 25 public application tables; all 25 have RLS enabled; 69 public policies.
- 17 non-internal public triggers; 28 functions across public/private; 61 public indexes; 0 public views; 170 public columns.
- Table listing reports 0 rows in each public application table.
- Supabase migration history listing is empty; repository migration files and live schema must be reconciled before deployment.
- Supabase issue checks: security and health complete with no findings returned; performance has one unindexed FK (`reward_claims.reward_id`) and 28 unused-index informational findings. Do not drop unused indexes without representative workload evidence.
- Remaining database work: migration provenance/drift and rollback, 69-policy semantic review, 28-function/17-trigger security/concurrency review, constraints/indexes, Storage access model, PHP/Supabase identity and session integration, product workflow coverage, and controlled verification after the hold is lifted.



## Live RLS policy-by-policy review — 2026-12-26

Read-only policy inventory and static review recorded in `docs/LIVE_RLS_POLICY_BY_POLICY_AUDIT.md`:
- Queried the live `pg_policies` catalog; 69 public policies were returned. All returned policies target `authenticated`.
- Positive patterns: ownership/participant checks are common; many UPDATE policies preserve owner identifiers with `WITH CHECK`; message read/insert requires conversation membership; follow INSERT and profile SELECT explicitly consider bilateral blocks; wallet/Gold/reward records are client-read-only in this policy inventory.
- Priority follow-ups: `post_likes` SELECT/INSERT checks parent-post existence but does not visibly inherit effective post visibility or bilateral-block checks; direct conversation creation/participant insertion does not visibly check bilateral blocks; block checks are not consistently present across posts, stories, messages, groups and channels; report INSERT binds reporter identity but does not visibly constrain initial status or exactly-one-target shape; several UPDATE policies need column/state-transition review.
- These are static policy-expression findings, not confirmed exploits. Helper-function bodies, table/column grants, triggers, PHP server credentials, Storage policies and actual client access paths can change effective behavior and must be reviewed before remediation.



## Live RLS helper-function and constraint review — 2026-12-26

Read-only function/constraint review recorded in `docs/LIVE_RLS_HELPER_FUNCTION_AND_CONSTRAINT_AUDIT.md`:
- Inspected eight SECURITY DEFINER authorization helpers and the `set_follow_status()` trigger function. The inspected functions are in private schema, owned by postgres, pin search_path to `pg_catalog, pg_temp`, use `(select auth.uid())` where applicable, schema-qualify public tables, and show restricted EXECUTE ACLs (authenticated/postgres for helpers; postgres-only for the trigger).
- Membership helpers for groups/channels require active membership; manager helpers require active owner/admin membership. Conversation membership checks active group membership for group conversations, but direct-conversation membership has no bilateral-block predicate. Page membership/management tables have no status column, so that state model needs product confirmation rather than an assumed missing predicate.
- The helper functions do not themselves apply bilateral block checks; callers must explicitly enforce the relationship rule. This reinforces the policy review findings for posts, stories, likes and direct conversations.
- Reports have a pending default and a status CHECK allowing pending/reviewing/resolved/rejected, but the live constraints do not force initial pending status. The table also lacks an exactly-one-target consistency constraint linking target_type to target_id/target_user_id. The INSERT policy binds reporter_id only, so a direct writer may be able to submit a non-pending allowed status or inconsistent target fields if grants permit.
- Corrected interpretation: the report status vocabulary is constrained, but moderation authorization and pending-only initial intake are not enforced by the inspected CHECK/INSERT policy alone.



## Repository-to-live migration reconciliation — 2026-12-26

Static reconciliation is documented in `docs/REPOSITORY_TO_LIVE_DATABASE_MIGRATION_RECONCILIATION.md`:
- The only checked-in SQL files found in the inspected database paths are the PHP bootstrap `backend/database/schema.sql` and one PHP migration `backend/database/migrations/001_add_supabase_identity_mapping.sql`.
- The identity-mapping migration alters the legacy PHP `users` table; it is not a Supabase migration and must not be applied to the live Supabase project.
- The repository branch has no root `supabase/` directory. The live Supabase migration listing previously returned zero entries, so no reproducible checked-in baseline currently represents the live Supabase schema.
- PHP and Supabase schemas are distinct identity/data models. Keep migration streams separate until a reviewed cross-system ownership and mapping plan exists.
- Static issue in PHP bootstrap: default-room seed rows use `ON CONFLICT DO NOTHING`, but the inspected `rooms` table has no matching unique constraint; repeated bootstrap execution may duplicate the four seed rooms.
- No baseline was generated, no SQL was executed, and no migration/DDL/data/grant change was made. No tests, PHP/Composer, Flutter analysis, app execution, workflows or APK builds ran. 


## Live Supabase object/source manifest — 2026-12-26

Added `docs/LIVE_SUPABASE_OBJECT_SOURCE_MANIFEST.md`, a read-only inventory of the current live Supabase catalog and its mapping to checked-in repository SQL. It records the 25 public tables/170 columns, 39 foreign keys, 61 indexes, 69 RLS policies, 17 public triggers, 28 public/private functions, four private Storage buckets, selected grant/default-privilege observations, and the absence of a reproducible Supabase migration source in the reviewed branch. The PHP schema and PHP identity-mapping migration are explicitly classified as separate from Supabase. No database write or migration was performed.

The owner has asked that percentage progress reporting remain paused; future status notes should report verified work and blockers only, without completion percentages. The existing no-test/no-execution/no-build/no-database-write hold remains in force.


## Effective Supabase table privilege audit — 2026-12-26

Added `docs/LIVE_EFFECTIVE_TABLE_PRIVILEGE_AUDIT.md` after a second read-only pass using PostgreSQL `has_table_privilege` and ACL expansion. It confirms that `authenticated` has effective TRUNCATE/TRIGGER/REFERENCES on 18 public application tables and `anon` has those privileges on four tables (`blocks`, `follows`, `profiles`, `reports`). The ACL entries identify `postgres` as grantor. TRUNCATE is not scoped by RLS. This is a high-priority least-privilege concern, but the catalog result alone does not prove arbitrary SQL is remotely reachable through PostgREST. No GRANT/REVOKE or other database change was made. Review Storage separately because its tables and ACLs are provider-managed. The no-write/no-test/no-build hold remains active; do not report completion percentages.


## DML grants and RLS policy alignment audit — 2026-12-26

Added `docs/LIVE_DML_GRANT_RLS_POLICY_ALIGNMENT_AUDIT.md`. A read-only comparison of `has_table_privilege` and `pg_policies` confirms that authenticated has SELECT grants and matching SELECT policies on all 25 public tables; INSERT grants on 16 tables versus 17 INSERT policies; UPDATE grants on five tables versus 13 UPDATE policies; and DELETE grants on 14 tables with 14 matching policies. The policy/grant mismatches are `profiles` INSERT and eight UPDATE policies (`channel_members`, `channel_posts`, `conversation_members`, `follows`, `group_members`, `messages`, `notifications`, `profiles`). These may be intentional server/RPC-only paths, so the document records product decisions rather than recommending automatic privilege expansion. No database changes were made. The no-write/no-test/no-build hold remains active and progress percentages remain omitted from status reports.


## Live RPC and Gold transaction path review — 2026-12-26

Added `docs/LIVE_RPC_AUTH_AND_GOLD_PATH_REVIEW.md` after read-only inspection of live public RPC wrappers and private implementations. The public reward and purchase wrappers are SECURITY INVOKER and delegate to schema-qualified private functions; private implementations are SECURITY DEFINER with restricted search paths and derive the actor through schema-qualified `auth.uid()`. The earlier concern that `auth.uid()` would fail because `auth` is absent from `search_path` was incorrect and has been withdrawn in `docs/SUPABASE_TRIGGER_FUNCTION_STATIC_REVIEW.md`. The Gold credit and purchase idempotency race remains: key lookup occurs before the wallet lock without a post-lock re-check. The new review documents replay semantics and same-key/different-payload decisions required before implementation. No RPC was invoked and no database change, migration, test, app execution, analysis, workflow or APK build occurred. The no-write/no-test/no-build hold remains active; progress percentages remain omitted.


## Final execution blueprint — 2026-12-26

Added the governing execution plan `docs/GAPINO_FINAL_EXECUTION_BLUEPRINT.md`. It consolidates the product definition, non-negotiable execution hold, architecture decisions, dependency order, work packages P0–P5, acceptance criteria, rollback expectations, owner decisions, approval gates and release definition.

The planned sequence is: close read-only audits; establish identity/session trust; implement privacy/profile/block enforcement; complete messaging/media/offline synchronization; implement groups/channels/moderation; harden Gold/rewards/purchases/payments/advertising; finish game/UX/performance work; then conduct separately authorized QA, operations and controlled release.

This is a planning artifact only. It does not authorize tests, app/service execution, PHP/Composer commands, database writes or migrations, workflow runs, APK/AAB builds, deployment or changes to `main`. The existing hold and the rule against percentage progress reporting remain in force.


## Live Gold ledger, constraints and RPC ACL audit — 2026-12-26

Added `docs/LIVE_GOLD_LEDGER_CONSTRAINT_AND_RPC_ACL_AUDIT.md` after read-only inspection of wallet, ledger, reward, store and ownership constraints/indexes; RLS policies; effective table privileges; function owners/security modes/EXECUTE ACLs; and financial trigger/function definitions.

Key findings:
- `wallet_accounts` is the actual balance table; it is created by a profile-insert trigger and is client-readable only for the owning user. Authenticated has SELECT only on wallet, ledger, claims, reward catalogue, store catalogue and owned items; no direct client DML was observed on these tables.
- Internal `ensure_wallet` and `grant_gold` helpers are postgres-only EXECUTE. Authenticated can execute the actor-bound reward and purchase RPC implementations; reviewed functions showed no PUBLIC/anon EXECUTE grant.
- The ledger has a unique (user_id, idempotency_key) index and an UPDATE/DELETE immutability trigger. Reward claims are unique per user/reward/period; user item ownership is unique per user/item.
- High-priority correctness issues: zero-priced items are allowed by the catalogue but the purchase function attempts a zero-amount ledger insert while the ledger CHECK rejects zero; credit idempotency keys are not bound to canonical payload; reward claims and credit request identity can diverge on key reuse; purchase replay does not validate the item payload or return the original result; and pre-lock idempotency checks are not repeated after wallet serialization, leaving a concurrency race that can surface as a unique-constraint error.
- The reward_id FK lacks a leading-key index; the existing composite unique index starts with user_id. Workload/query-plan review is required before adding an index.

These are catalog/source-based findings; no RPC was invoked and no financial data was read or modified. No migration, DDL/DML, grant, policy, trigger, function, test, app execution, workflow or APK build occurred. The no-write/no-test/no-build hold and no-percentage reporting rule remain active.


## Static navigation and feature completeness audit — 2026-12-26

Added `docs/STATIC_NAVIGATION_AND_FEATURE_COMPLETENESS_AUDIT.md` after read-only inspection of the Flutter entry point, game/social modules, API client, local persistence paths and workflow triggers.

Key findings:
- Navigation placement was subsequently clarified by the owner: the newer design's placement for Messaging, YOU & ME and related destinations is accepted. This earlier snapshot must not be treated as a request to move or remove those destinations.
- Messaging, profile, follows, stories, advertisement drafts, Gold balance/purchases/history and game progression are visibly stored locally in SharedPreferences. Group cards are explicitly UI samples; social follower counts are marked as examples; photo/video publishing and live video are disabled.
- A separate `lib/api_service.dart` contains HTTPS OTP/account/room/conversation/message/outbox methods, but `lib/main.dart` has no import or reference to `ApiService`. The reviewed visible messaging/profile/social/Gold pages therefore do not demonstrate backend wiring.
- Gold subscription activation is a preview/disabled control; management/report handling and real ad review/publication are not connected to a server.
- Additional legacy/secondary game screens exist outside the two-game catalogue and require a product-scope decision before route cleanup.

The audit records navigation decisions, local-only and sample UI surfaces, backend wiring boundary, recommended implementation order and verification limits. It is a static review only; no app execution, test, Flutter analysis, PHP/Composer command, workflow dispatch, APK/AAB build, database query/write, migration, RPC or deployment occurred. The documentation-only commit was made on `design/no-ci-completion`; the inspected APK push workflow does not target this branch. The owner hold, untouched `main` and no-percentage reporting rule remain active.


## Static authentication and session integration audit — 2026-12-26

Added `docs/STATIC_AUTHENTICATION_AND_SESSION_INTEGRATION_AUDIT.md` after read-only inspection of all current `lib/` files, the PHP API entry point, backend dependencies/configuration example, schema/migration source, and existing auth design contracts.

Key findings:
- The app launches directly into `HomePage`; `main.dart` does not import or call `ApiService`. No login/register/OTP/session screen or auth gate exists in the current `lib/` tree.
- `ApiService` contains PHP OTP, account, conversation and outbox methods, but `API_BASE_URL` defaults to empty and no current UI calls the client.
- If activated, the client stores the PHP bearer token in SharedPreferences; restore trusts the local token/user pair without calling `/v1/me`; logout clears local values only.
- The PHP API issues a seven-day HS256 token with `sub/iat/exp`, accepts only that PHP token on protected routes, and has no server-side session revocation lookup or Supabase JWT verification.
- OTP verification consumes and commits the OTP before PHP user upsert/token issuance, leaving a failure boundary already described in the session lifecycle contract.
- The SMS route inserts the OTP row before provider delivery; failed/unconfigured delivery can leave a stored row that counts toward rate limits.
- Supabase Flutter dependency, Supabase verifier, and account-linking routes are not implemented in the inspected source. The nullable identity mapping migration remains a source artifact only.
- Corrected interpretation recorded: the older Auth Bridge decision describes API client capability, but current source does not wire that client into the active app.

No PHP/Composer command, Flutter analysis/test, app execution, workflow, APK/AAB build, HTTP request, database query/write, migration, RPC, Supabase Auth setting, SMS provider setup or deployment was performed. The no-test/no-execution/no-build/no-database-change hold remains active; `main` remains untouched.


## Static messaging, groups and offline synchronization audit — 2026-12-26

Added `docs/STATIC_MESSAGING_GROUPS_AND_OFFLINE_SYNC_AUDIT.md` after read-only inspection of the Flutter API client, complete visible `MessagesPage`, PHP API router, PHP schema, existing session/outbox, media/storage and moderation reviews, and workflow triggers.

Key findings:
- The active `MessagesPage` uses `gapino_local_messages` in SharedPreferences; it does not call `ApiService`. The private tab is local-only, and group cards/creation are explicitly UI samples/notices.
- The API client has dormant text-message and offline-outbox methods. Owner/token checks prevent cross-account auto-send, and the PHP schema/endpoint provide sender-scoped client-message idempotency with same-payload replay and conflicting-payload rejection.
- Outbox reliability gaps remain: enqueue ignores the SharedPreferences persistence result; any send error stops the flush and retains the failed item plus later items; retry has no bounded backoff/attempt classification/retention policy; the global flush flag can defer a newly active account; queue and message caches remain plaintext and survive logout.
- PHP supports public rooms and membership-checked direct conversations, but has no conversation inbox/list endpoint, room membership/roles/private group APIs, user-to-user block enforcement, cursor pagination, realtime delivery, or read/delivery receipts. Message history is capped at 100 and uses `SELECT *`.
- Attachments are explicitly rejected by the PHP message endpoint. Supabase Storage remains private and cannot be accessed using the custom PHP bearer token without a verified identity bridge.

The review defines dependency order for authenticated UI wiring, block enforcement, inbox/pagination, encrypted outbox hardening, groups, media and realtime delivery. The documentation-only commit was made on `design/no-ci-completion`; the inspected build triggers do not match this docs-only branch commit. No source code, database, Supabase settings, account data, workflow, test, app execution, analysis, PHP/Composer command, migration, RPC, or APK/AAB build was changed or run. The no-test/no-execution/no-build/no-database-write hold remains active; `main` remains untouched.


## Social discovery, follows, stories and live privacy audit — 2026-12-26

Added `docs/SOCIAL_DISCOVERY_FOLLOW_STORIES_AND_LIVE_PRIVACY_AUDIT.md` after read-only inspection of `lib/features/you_and_me_page.dart` and cross-reference with the profile/privacy and navigation audits.

Key findings:
- Discovery people, handles and follower/following counts are hard-coded sample data; search/filtering is local.
- Follow/unfollow state is stored in SharedPreferences, not a server-side relationship graph.
- Stories are text-only local entries (maximum 30, 240 characters each); they are not published or shared with other users.
- Live audience and comments controls save local preferences only; no streaming service or server-side audience enforcement is established.
- The YOU & ME profile editor allows 40-character names and 160-character bios, while the separate profile editor was previously recorded with 30/120 limits; both use the same local keys, so the validation rules conflict.

The report specifies safe product/API prerequisites and makes clear that local UI preferences do not enforce privacy on a server. Documentation-only work was committed to `design/no-ci-completion`. No source, database, test, execution, workflow, migration, RPC, or build was changed or run; `main` remains untouched and all owner holds remain active.


## Support, help and moderation entry-point audit — 2026-12-26

Added `docs/SUPPORT_HELP_AND_MODERATION_ENTRYPOINT_AUDIT.md` after read-only review of the active Flutter page catalogue, management/rules surfaces, API client and prior moderation findings.

Key findings:
- No dedicated customer-support/ticket/contact workflow was found in the active page catalogue.
- The help/rules page is informational and asks users to report violations, but does not expose an operational report action or server submission.
- Management entries for ad review, reports, groups/channels and user/access management are locked notices, not working queues or controls.
- No operational account export/deletion or privacy-request workflow was found in the reviewed client pages.
- Existing backend audit evidence still shows missing report intake/moderator endpoints, no admin-only moderation route, no user-to-user block API, and no bilateral block enforcement in message/conversation paths.

The audit records acceptance criteria and the safe dependency order: identity/session → block enforcement → report intake/private queue → centralized moderator authorization/audit → appeals and support workflows. It also rechecked the current workflow filters before this docs-only update: the APK push workflow targets `main` and `feature/premium-gapino-redesign`, and docs-only paths are not included; the APK-only and ZIP extraction workflows require manual dispatch. No workflow was dispatched. No source, database, account data, app, test, analysis, PHP/Composer, migration, RPC, deployment or build was changed/run. The no-test/no-execution/no-build/no-database-write hold remains active; `main` remains untouched.


## Advertising, Store, Gold and Payment readiness audit — 2026-12-26

Added `docs/ADVERTISING_STORE_GOLD_AND_PAYMENT_READINESS_AUDIT.md` after read-only reconciliation of the five-slot local ad draft UI, active Gold/store screens, PHP API/schema, and existing live Supabase financial/RPC audits.

Key findings:
- Advertising is local drafts only: no campaign submission, review, scheduling, publication, billing or measurement API is present in the reviewed PHP/API client.
- PHP subscription summary has a basic GET route, but checkout deliberately returns HTTP 501 pending payment-provider integration and merchant credentials; payment_orders/subscriptions schema is not a verified payment flow.
- Flutter Gold balance, cosmetic ownership and recent history are local; the app is not connected to the Supabase financial RPCs.
- Supabase wallet/ledger authorization has useful owner-only/read-only safeguards, but existing audit findings remain: zero-price purchase mismatch, payload-unbound idempotency, claim/credit key mismatch, wallet-lock race, unstable purchase replay and index/service-role review requirements.
- PHP and Supabase identity/payment domains must not be conflated; the identity bridge remains unimplemented.

The audit records a dependency-first remediation plan and keeps all financial, advertising and checkout operations disabled until their server-side contracts and authorization are ready. The APK workflow filters were re-read: docs-only changes do not match its push/pull-request build paths; no workflow was dispatched. No source code, database, account data, payment, RPC, migration, test, analysis, app execution or build was changed/run. The hold remains active; `main` remains untouched.


## Games, scoring, progress and reward integration audit — 2026-12-26

Added `docs/GAMES_SCORING_PROGRESS_AND_REWARD_INTEGRATION_AUDIT.md` after read-only review of `lib/main.dart`, `lib/games/mind_arena.dart`, existing game reviews and release-readiness matrix.

Key findings:
- Two primary games have substantial local gameplay and authored content; the existing content inventory documents 80 questions per game across ten stages, plus an endless generator.
- Progress, question history and Gold remain device-local; no authenticated server progress/reward synchronization is connected.
- The shared score recorder lacks metric consistency bounds; zero/negative points still award at least one Gold.
- Global “best score” is cumulative total, and global played count increments per reward event, so dashboard metrics mix meanings.
- Checkpoint writes can be partial while reads accept missing fields as zero; the unused stage unlock helper reports success without confirming persistence.
- Known content defects include one contradictory sequence explanation, percentage truncation in the endless generator, duplicate comeback-bonus text and capped difficulty scaling. The authored answer bank still needs complete editorial fact-checking.
- Opponent modes reviewed are local simulations, not live multiplayer.

The report records remediation order and acceptance criteria. The current APK workflow was re-read: docs-only paths are not included in its build filters; no workflow was dispatched. No app source, question bank, database, RPC, tests, Flutter analysis, app execution, migration, PHP/Composer, deployment or build was changed/run. The hold remains active; `main` remains untouched.


## Navigation, visual system, accessibility and UI audit — 2026-12-26

Added `docs/NAVIGATION_VISUAL_ACCESSIBILITY_AND_UI_READINESS_AUDIT.md` after read-only review of `lib/main.dart`, `lib/widgets/gapino_visual_background.dart`, asset tree and existing navigation/animation audits.

Key findings:
- Shared branded background, home background asset, 24-particle painter, global light overlay and local reduced-motion control exist.
- Six blurred ambient lights are painted both in the global overlay and in each page particle painter; multiple mounted pages may own independent animation controllers.
- Current bottom navigation has five destinations (Home, Messaging, Discovery, Gold, Profile), while the approved architecture calls for six (Home, Games, Gold & Rewards, Profile, Settings, Themes). Messaging, Discovery and YOU & ME need explicit secondary placement rather than silent removal.
- Theme choices are four accent variants (gold/red/pink/orange), but the product definition should clarify accent-only versus complete themes.
- Launcher/logo/background files exist, but visual crop, transparency, density, splash consistency and accessibility/responsive behavior remain unverified.
- Notification/sound controls are local preferences; the motion preference and OS reduced-motion handling are meaningful local controls.

The report defines route, animation, brand asset, accessibility and acceptance criteria. No source/assets, settings, routes, DB, tests, app execution, Flutter analysis, device profiling, workflow dispatch or build was performed. The documentation-only change is outside the APK workflow's app/build path filters; `main` remains untouched.


## Consolidated functional remediation map — 2026-12-26

Added docs/CONSOLIDATED_FUNCTIONAL_REMEDIATION_MAP.md to combine the existing static audits into a dependency-ordered remediation plan covering identity/session, profile/privacy/blocking, messaging/media/offline delivery, YOU & ME/social services, notifications, support/moderation, Gold/payment/advertising, games and final accessibility/release verification.

Product-owner correction incorporated: the approved placement of Messaging, YOU & ME and related destinations in the newer design is accepted; this plan does not propose moving or deleting those destinations. Navigation placement is separated from backend/service completion.

The map distinguishes local preferences and previews from server-authoritative functionality, defines evidence gates for each phase, and preserves the owner's no-test/no-execution/no-analysis/no-build/no-database-write/no-deployment hold. This is documentation and planning only; no source, asset, account data, database object, Supabase setting, Auth/SMS configuration, workflow, test, app execution, analysis, PHP/Composer command, migration, RPC, deployment or build was changed or run. The main branch remains untouched.


## Executable work packages — 2026-12-26

Added docs/EXECUTABLE_WORK_PACKAGES_AND_FILE_MAP.md. It assigns primary repository files, dependencies and acceptance evidence to eight work packages: identity/session; profile/privacy/blocking; messaging/media/offline delivery; YOU & ME/social; notifications; reporting/moderation/support; Gold/payment/advertising/games; visual accessibility and release verification.

The owner's navigation correction is explicit: preserve the approved newer placement of Messaging, YOU & ME and related destinations. Earlier navigation snapshots are historical audit evidence, not a request to rearrange the newer design.

No percentage-based progress figures are included in this inventory, in accordance with the owner's reporting instruction. No source code, assets, database object/data, Supabase setting, Auth/SMS configuration, workflow, test, app execution, analysis, PHP/Composer command, migration, RPC, deployment or build was changed or run for this update. The active branch remains design/no-ci-completion; main remains untouched.


## Authentication/session phased specification — 2026-12-26

Added docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md after re-reading the current Flutter API client, app startup, PHP auth router and existing session/linking contracts.

The specification records the active source boundary: ApiService is not wired into main.dart; its PHP token is stored in SharedPreferences; restore is local-only; logout clears local credentials without server revocation; the PHP API issues seven-day HS256 tokens without server-side session lookup; OTP consumption commits before user provisioning/token issuance; and the repository documents no production SMS provider. PHP and Supabase credentials remain separate trust domains.

The document defines the target client auth state machine, proposed PHP session/OTP contracts, secure-storage migration requirements, A0–A4 implementation gates, critical failure cases and unresolved owner decisions. It explicitly treats Supabase identity linking as a separate gated phase and does not assume matching phone strings are sufficient proof.

No percentage-based progress estimate is included. No source, dependency, database object/data, Supabase setting, Auth/SMS configuration, workflow, test, app execution, Flutter analysis, PHP/Composer command, migration, RPC, deployment or build was changed or run. The hold remains active and main remains untouched.


## Phase 1 authentication architecture decision — 2026-12-26

Recorded the accepted lower-change sequencing decision in docs/AUTH_PHASE1_PHP_FIRST_DECISION.md: complete and harden the existing PHP OTP/session path first, then integrate Flutter, while keeping the long-term canonical identity and Supabase bridge as a separately gated decision. This supersedes the Supabase-first recommendation in AUTH_BRIDGE_DECISION.md for Phase 1 sequencing only; it does not remove the PHP/Supabase trust-boundary requirements.

Updated Package A in docs/EXECUTABLE_WORK_PACKAGES_AND_FILE_MAP.md to follow this PHP-first sequence without prematurely declaring PHP the permanent identity authority.

No percentages are reported. No source code, dependencies, database schema/data, Supabase Auth, SMS provider, secrets, deployment, tests, app execution, Flutter analysis, PHP/Composer commands, migration, RPC or build were changed or run. The implementation hold remains active; main remains untouched.


## PHP deployment and OTP readiness gate — 2026-12-26

Added docs/PHP_DEPLOYMENT_AND_OTP_READINESS_GATE.md after read-only inspection of the PHP README, environment example, Composer requirements, Dockerfile, Compose file, schema, OTP/session contract and PHP entry point. It separates repository evidence from deployment facts that remain unknown and records a NO-GO gate for real-user authentication until deployment ownership, HTTPS/reverse-proxy, secrets, database/backup, SMS delivery, OTP consistency, revocable sessions and operational monitoring are evidenced.

Specific source-level blockers recorded include OTP rows remaining after SMS delivery failure and OTP consumption committing before user provisioning/token issuance. No production host, database, SMS provider, secret, deployment, source code, tests, app execution, PHP/Composer command, migration, or build was touched. No percentage estimate is reported; implementation hold remains active; main remains untouched.


## OTP challenge delivery state-machine contract — 2026-12-26

Added docs/OTP_CHALLENGE_DELIVERY_STATE_MACHINE.md. It specifies explicit pending, sent, failed, unknown, consumed, expired and superseded states; prevents verification before confirmed delivery; defines safe handling for provider timeouts/crash windows; and requires atomic rate limiting and deterministic challenge supersession. It records the current source gap: OTP rows are created before provider delivery and verification does not require a confirmed delivery state. It also notes that current phone/IP limits are code constants, not approved product policy.

This remains design-only. No source, schema, migration, provider, secrets, database, tests, app execution, PHP/Composer commands, Flutter analysis, deployment or build was changed or run. The implementation hold remains active and main remains untouched.


## Flutter auth screens and session bootstrap contract — 2026-12-26

Added docs/FLUTTER_AUTH_SCREENS_AND_SESSION_BOOTSTRAP_CONTRACT.md after static inspection of lib/main.dart and lib/api_service.dart. The contract records that startup currently opens HomePage directly, API_BASE_URL defaults empty, OTP request/verify methods exist but are not wired into app startup, restore trusts a local SharedPreferences token/user pair, and logout clears local state without remote revocation. It defines the target bootstrap/auth states, screen flow, API contracts for request/verify/current-session/logout, secure-storage migration, race protections, offline behavior and acceptance criteria.

This is design-only; no Flutter/PHP source, API, dependency, database, provider, secret, deployment, tests, app execution, analysis, PHP/Composer command, migration, RPC or build was changed or run. Existing approved Messaging and YOU & ME placement is explicitly preserved. No percentage estimate is reported; implementation hold remains active; main remains untouched.


## Multi-device session lifecycle and account recovery contract — 2026-12-26

Added `docs/MULTI_DEVICE_SESSION_LIFECYCLE_AND_ACCOUNT_RECOVERY_CONTRACT.md` after read-only inspection of the PHP auth router/schema and existing session, API, secure-storage, and account-link recovery contracts.

The contract separates current implementation from the target design. Current PHP tokens are seven-day HS256 JWTs without a `jti`, issuer/audience claims, or server-side session registry; `GET /v1/me` exists, but session listing, per-device revoke, current-session logout, and logout-all are not implemented. The target defines a PHP session registry, request-time revocation checks, proposed session endpoints, safe device metadata, step-up authentication for logout-all, legacy-token cutover, and recovery safeguards for lost phones and suspected compromise. It preserves the strict separation between PHP and Supabase identities and forbids account transfer based only on matching phone values.

This is design-only. No source, schema, database, account, provider, deployment, test, execution, analysis, migration, RPC, workflow dispatch, or build was changed or run. The existing no-test/no-execution/no-build/no-database-write hold remains active; the approved newer Messaging and YOU & ME placements remain untouched; main remains untouched. No percentage estimate is reported.


## Account recovery and support operations contract — 2026-12-26

Added `docs/ACCOUNT_RECOVERY_AND_SUPPORT_OPERATIONS_CONTRACT.md` after reviewing the existing recovery/conflict policy, multi-device session contract, moderation static review and backend README.

The contract defines support case categories and states; minimum intake data; prohibited secret collection; triage for OTP problems, lost devices, inaccessible phone numbers, suspected compromise, blocked accounts and PHP/Supabase identity conflicts; reviewer separation of duties; neutral user communications; audit/privacy/retention requirements; and launch prerequisites. It explicitly distinguishes authentication recovery, security incident response, moderation appeals, identity linking and account merge. It does not invent a support address or claim that a staffed support service exists.

Design-only update. No support channel, endpoint, role, case table, recovery provider, account, source code, database object, external setting, test, execution, analysis, migration, deployment, workflow dispatch or build was created or changed. The existing no-test/no-execution/no-build/no-database-write hold remains active; approved Messaging and YOU & ME placements remain unchanged; main remains untouched. No percentage estimate is reported.


## Reporting, blocking, moderation and appeals contract — 2026-12-26

Added `docs/REPORTING_BLOCKING_MODERATION_AND_APPEALS_CONTRACT.md` based on the existing moderation static review, consolidated remediation map, work-package map, support operations contract, and read-only inspection of the PHP schema/router.

The contract separates user-to-user blocks from platform restrictions and reports from moderation findings. It defines server-enforced block semantics and coverage across discovery, profiles, conversations and messages; privacy-preserving report intake; moderator least-privilege roles; report queue and decision states; scoped moderation actions; immutable decision/reversal history; independent appeals; safe notifications; abuse controls; dependencies and acceptance evidence. It preserves the approved Messaging and YOU & ME navigation placement.

Design-only. No source, database, migration, RLS/policy, PHP route, Flutter UI, role, support channel, report, block, sanction, appeal, external service, test, execution, analysis, deployment, workflow dispatch or build was changed or created. The existing no-test/no-execution/no-build/no-database-write hold remains active; main remains untouched. No percentage estimate is reported.


## Profile privacy, discoverability and personal data lifecycle — 2026-12-26

Added `docs/PROFILE_PRIVACY_DISCOVERABILITY_AND_DATA_LIFECYCLE_CONTRACT.md` based on the existing profile/privacy static review, consolidated remediation map, executable work-package map and read-only inspection of the PHP API/schema and Flutter API service.

The contract separates public profile fields from private account/security and restricted operational data; proposes conservative phone-discoverability and contact-sync defaults; defines profile DTO/API boundaries, audience rules, proposed field limits, presence/read-receipt and notification privacy, account-isolated caches/outbox, export/deletion/correction lifecycle, retention principles and PHP/Supabase trust boundaries. The proposed defaults and field limits remain product decisions requiring approval. The approved Messaging and YOU & ME navigation placement is preserved.

Design-only. No source, database, migration, RLS/policy, grant, trigger, function, Auth/SMS setting, user preference, contact data, external service, test, execution, analysis, deployment, workflow dispatch or build was changed or created. The no-test/no-execution/no-build/no-database-write hold remains active; main remains untouched. No percentage estimate is reported.


## Messaging, offline delivery, media and multi-device synchronization — 2026-12-26

Added `docs/MESSAGING_OFFLINE_MEDIA_AND_MULTI_DEVICE_SYNC_CONTRACT.md` based on read-only inspection of the current Flutter API service, PHP message routes, database message schema and existing session/offline and media static reviews.

The contract distinguishes local queueing, server acceptance, device delivery and read receipts; defines stable idempotency IDs, deterministic ordering, retry classes, encrypted/account-scoped offline outbox, multi-device synchronization, cursor pagination, private attachment upload/retrieval, real-time transport, push-token lifecycle, conversation controls, and integration with block/report/moderation rules. It records the current text-only API, fixed latest-100 history response, existing sender/client-message idempotency foundation, SharedPreferences queue/cache limitations, and unresolved PHP/Supabase Storage identity boundary. Proposed routes and feature behavior are design targets, not existing functionality. Approved Messaging and YOU & ME navigation placement is preserved.

Design-only. No source, database, migration, RLS/policy, grant, trigger, function, Storage bucket, credential, push provider, user/message data, external service, test, execution, analysis, deployment, workflow dispatch or build was changed or created. The no-test/no-execution/no-build/no-database-write hold remains active; main remains untouched. No percentage estimate is reported.


### 6A. Gold, wallet, purchases, rewards and monetization — contract recorded

- The design-only contract is recorded in `docs/GOLD_WALLET_PURCHASES_REWARDS_ADVERTISING_AND_MONETIZATION_CONTRACT.md`.
- It defines an append-only ledger, integer monetary units, balanced journal entries, payload-bound idempotency, wallet locking/rechecks, reconciliation, order and refund state machines, marketplace receipt verification, entitlement restoration, and subscription lifecycle.
- It separates game progress, score, XP, spendable Gold and entitlements; defines server-validated reward events, replay protection, reward caps and pending offline submissions.
- It specifies age/privacy-aware ad placements, voluntary rewarded ads with trusted server-side verification, advertiser moderation and billing, campaign lifecycle, frequency caps and no-fill behavior.
- The contract records existing cross-domain boundaries and known ledger/RPC correctness gaps; it does not claim that PHP, Supabase and Flutter currently share one financial identity or wallet.
- Design only: no source, database, provider, payment, campaign, order or wallet state was changed. Implementation requires identity and financial-source-of-truth decisions plus separate authorization.


### 6B. Security, privacy, trust and safety operations — contract recorded

- The cross-cutting design contract is recorded in `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`.
- It consolidates identity/session trust boundaries, data classification, least-privilege authorization, API/database/storage security, secrets handling, threat areas, abuse prevention and age-appropriate product safeguards.
- It defines secure handling for user-generated media, report/support/moderation workflows, data export/deletion/retention, security incident response, backup/recovery and secure release governance.
- It references the specialized identity, privacy, moderation, recovery, messaging, notification and monetization contracts rather than treating their proposed controls as already implemented.
- It records the current repository evidence boundary and production activation gates.
- Design only: no application/backend source, database, policy, role, provider, user data, support channel or production service was changed; no testing, execution, workflow dispatch or build was performed.


### 6C. Infrastructure, deployment, observability, backup and recovery — contract recorded

- The design-only operational contract is recorded in `docs/INFRASTRUCTURE_DEPLOYMENT_OBSERVABILITY_BACKUP_AND_RECOVERY_CONTRACT.md`.
- It defines logical hosting topology, service trust boundaries, environment separation, DNS/TLS/ingress requirements, PHP runtime and deployment governance, database migration controls, durable background jobs and provider outage behavior.
- It specifies redacted structured logging, metrics, alert ownership, backup scope/encryption/off-host retention, restore evidence, RPO/RTO decision process, disaster scenarios, capacity and cost governance.
- It records the current evidence boundary: the repository's PHP API is explicitly a development foundation, and hosting, domain, production database, TLS, secrets, SMS, monitoring, backup and restore operations remain unverified.
- No hosting or provider vendor, plan, region or domain was selected.
- Design only: no environment, DNS, server, source, workflow, database, secret, backup, provider or production setting was inspected or changed; no tests, analysis, execution, workflow dispatch, APK/AAB build or deployment was performed.


### 6D. PHP, Supabase and Flutter integration/data ownership — contract recorded

- The design-only integration contract is recorded in `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`.
- It consolidates identity and credential separation, route-level authentication, legacy account linking/recovery, proposed source-of-truth ownership by domain, Flutter secure session/outbox boundaries, API response/error/idempotency/pagination conventions, media authorization, observability and staged cutover.
- It explicitly distinguishes the current PHP HS256 login path from the proposed Supabase Auth canonical identity direction; owner approval is still required for the final cutover and coexistence policy.
- It preserves Messaging and YOU & ME navigation placement and does not propose moving or removing those sections.
- Current repository evidence still does not establish a deployed PHP database/API, configured Supabase Auth bridge, production SMS provider, account mapping, secure Flutter token migration or live Storage integration.
- Design only: no Flutter/PHP/SQL source, database, migration, Supabase Auth/RLS/Storage configuration, provider, account or workflow was changed; no tests, analysis, execution, dispatch, build or deployment was performed.


## Profile, privacy, social graph and discovery implementation blueprint — 2026-12-26

Added `docs/PROFILE_PRIVACY_SOCIAL_GRAPH_AND_DISCOVERY_IMPLEMENTATION_BLUEPRINT.md` after read-only reconciliation of the profile privacy/data lifecycle, search/discovery/follow/feed, moderation/blocking, groups/channels, security/trust and PHP/Supabase/Flutter integration contracts. It records the current source evidence for local-only YOU & ME profile/follow state, phone lookup without a discoverability-consent predicate, and missing bilateral block enforcement in the inspected PHP conversation/message paths.

The blueprint unifies profile DTO separation, field-level audience rules, privacy settings, follow-request transitions, block precedence, Persian/Arabic search normalization, phone/contact consent, anti-enumeration, transparent feed modes, API proposals, Flutter migration boundaries, account-scoped cache/offline behavior, dependencies, owner decisions, risks and acceptance criteria. It explicitly preserves existing Messaging and YOU & ME navigation placement and does not treat local samples as live social data.

Design-only. No source, API, database, migration, RLS/policy, grant, account, profile, relationship, block, contact, provider, test, execution, Flutter analysis, PHP/Composer command, workflow dispatch, build or deployment was changed or run. The existing no-test/no-execution/no-build/no-database-write hold remains active; main remains untouched. No percentage estimate is reported.


## Messaging, groups, notifications and realtime integration blueprint — 2026-12-26

Added `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md` after reconciling the existing messaging/offline, groups/channels, notification/realtime, moderation/blocking, profile/privacy, session lifecycle, media and PHP/Supabase/Flutter ownership contracts.

The blueprint records current repository evidence separately from target capabilities; defines PHP-first phase ownership without prematurely deciding permanent canonical identity; unifies authorization and block precedence across messages, memberships, media, push, realtime and deep links; specifies message states and offline outbox behavior; integrates server-backed group/channel lifecycle; defines notification consent layers, device registration and durable fan-out; sets realtime/presence constraints; maps Flutter integration touchpoints; and provides dependency-aware work packages, acceptance scenarios, owner decisions and a risk register.

The approved Messaging and YOU & ME navigation placement is preserved. Proposed routes and capabilities are design targets, not claims of existing implementation. The document explicitly retains the no-test/no-execution/no-build/no-database-write/no-deployment hold.

Design-only. No source, dependency, database object/data, RLS/policy, grant, trigger, function, Storage bucket, Auth/SMS/push/realtime provider, secret, account, device token, workflow dispatch, test, Flutter analysis, app execution, PHP/Composer command, build or deployment was changed or run. Main remains untouched. No percentage estimate is reported.


## Marketplace, Gold, payments, rewards and advertising delivery blueprint — 2026-12-26

Added `docs/MARKETPLACE_GOLD_PAYMENTS_REWARDS_AND_ADVERTISING_DELIVERY_BLUEPRINT.md`, reconciling the existing Gold/commerce contract, Gold ledger consistency review and advertising/store/payment readiness audit into dependency-ordered delivery packages.

The blueprint separates current local Flutter Gold/cosmetics/reward history and slot-indexed ad drafts from the PHP payment_orders/subscriptions foundation and the separately audited Supabase wallet/reward/store model. It defines canonical identity and domain ownership gates; append-only ledger, integer amounts, lock-then-recheck idempotency, payload binding, zero-price grant semantics and reconciliation; catalogue/order/fulfillment/refund lifecycle; marketplace-specific receipt verification; server-validated game rewards; advertiser ownership, campaign moderation, billing and event integrity; proposed API domains; Flutter touchpoints; work packages, acceptance scenarios, owner decisions and risk controls.

It preserves the approved navigation positions and current no-execution hold. It does not claim that checkout, wallet integration, ad campaigns, merchant approval or provider configuration is operational.

Design-only. No source, dependency, database object/data, RPC, RLS/policy, grant, function, trigger, Storage bucket, Auth identity, payment/provider/marketplace/advertiser configuration, secret, campaign, ad event, workflow dispatch, test, Flutter analysis, app execution, PHP/Composer command, build or deployment was changed or run. Main remains untouched. No percentage estimate is reported.


## Administration, support, moderation and operations console blueprint — 2026-12-26

Added `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`, reconciling security/privacy/trust operations, reporting/blocking static findings, support/recovery, community moderation, monetization and infrastructure operations.

The blueprint defines staff identity and capability-based RBAC; scoped user/account operations; report intake, evidence handling, moderation decisions and appeals; support case lifecycle and recovery boundaries; group/channel moderation; advertiser review; read-only finance support and dual-control compensating adjustments; immutable audit events; aggregate-first operational dashboards; incident response; proposed API domains; Flutter/PHP touchpoints; dependency-ordered delivery packages; acceptance/abuse scenarios; owner decisions and risk controls.

It records current static evidence accurately: a basic reports table exists but no complete report/moderation API was established in the inspected route dispatcher; `is_admin` is not a full staff authorization model; the management UI identifies moderation and management controls as inactive; platform suspension differs from user-to-user blocking; backend production operation is not established. The document explicitly does not activate or imply working administration tools.

Design-only. No source, dependency, database object/data, RPC, RLS/policy, grant, function, trigger, Storage bucket, Auth identity, staff account/role, support ticket, report, moderation action, campaign, financial adjustment, secret, workflow dispatch, test, Flutter analysis, app execution, PHP/Composer command, build or deployment was changed or run. Main remains untouched. No percentage estimate is reported.


## Complete UX states, accessibility, RTL and visual consistency blueprint — 2026-12-26

Added `docs/COMPLETE_UX_STATES_ACCESSIBILITY_RTL_AND_VISUAL_CONSISTENCY_BLUEPRINT.md`.

The document specifies a reusable state model for initial loading, empty, offline, queued, stale, error, forbidden/unavailable and confirmed-success states; shared visual tokens and component contracts; Persian typography and mixed-direction text; RTL and responsive layouts; screen-reader/focus/touch accessibility; system and in-app reduced motion; background/contrast and animation ownership; privacy-safe notification presentation; and a page-by-page matrix spanning Home, Games, Gold, Profile, Settings, Themes, Messaging, YOU & ME, groups, stories/calls, support, reports, management, marketplace, wallet and notifications.

It explicitly preserves the approved navigation positions of Messaging and YOU & ME, distinguishes local/sample/queued content from server-confirmed data, and forbids false success claims for messages, payments, rewards and moderation. The existing visual static review remains the evidence source for duplicated ambient-light rendering and the absence of measured runtime performance data.

Design-only. No source, asset, dependency, navigation, backend, database, Auth, RLS, Storage, provider, configuration or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, performance profiling or deployment was run. Main remains untouched; the execution hold remains active.


## Release candidate evidence register and Go/No-Go governance — 2026-12-26

Added `docs/RELEASE_CANDIDATE_EVIDENCE_REGISTER_AND_GO_NO_GO_GOVERNANCE.md`.

This document establishes a shared E0–E5 evidence scale (specified, source-implemented, environment-configured, integrated, verified, operationally accepted) and mandatory release gates for scope/legal readiness, identity/session safety, data/privacy integrity, messaging/social/media, Gold/payments/ads, games, UX/accessibility, infrastructure/operations and Android store artifact integrity. It also defines a signed release decision record, staged rollout model, stop/rollback triggers, dependency order and evidence-register template.

The gate model prevents a successful build, a UI screen, or a configured service from being treated as proof of end-to-end production readiness. It records unresolved external operational facts as unknown until supported by authorized evidence; it does not mark any gate as passed.

Design-only. No source, asset, dependency, database, Auth, RLS, Storage, provider, production configuration or workflow was changed. No tests, analysis, app execution, PHP/Composer command, SQL operation, profiling, restore drill, workflow dispatch, APK/AAB build, deployment, store submission or rollout was performed. Main remains untouched; the execution hold remains active.


## Repository capability evidence audit — static and read-only — 2026-12-26

Added `docs/REPOSITORY_CAPABILITY_EVIDENCE_AUDIT_STATIC_READ_ONLY.md` after reviewing the recursive branch tree and selected Flutter/PHP/schema/configuration files.

Key source-grounded findings:
- The Flutter app shell and multiple screens are present in `lib/main.dart`; shared visual background, motion controls and theme persistence are present in source. No device/runtime/accessibility/performance verification is claimed.
- The two approved game modules are present in `lib/games/mind_arena.dart`; Brain Arena is a local simulated opponent, not online multiplayer. README records 80 authored questions per game and clarifies that 526 knowledge entries comprise 46 fixed topic questions plus 480 generated arithmetic questions, not 500 diverse curated general-knowledge questions.
- Critical integration gap: inspected `lib/main.dart` contains no `ApiService` reference. Its visible `MessagesPage` stores a local message list in SharedPreferences. The separate `lib/api_service.dart` contains PHP API methods and an owner-bound offline outbox, but its existence does not establish that the main UI uses it.
- The API client stores its PHP token in SharedPreferences and the inspected restore method restores a local snapshot; secure token storage and remote session validation remain unresolved.
- PHP source contains OTP, rooms, lookup, conversations, text messages and subscription routes. The backend README calls this a development foundation, not production-approved. Text attachments are rejected; history is bounded to 100 messages without cursor pagination in the inspected route; checkout returns HTTP 501.
- YOU & ME follows, stories and profile fields are locally persisted in its inspected source; no server-backed social graph/feed is proven by that file.
- Ad-center drafts are local-only; production campaign submission is not established.
- Production host, TLS, SMS, push, payment, storage providers, monitoring and restore evidence are not established by repository artifacts.

The audit classifies source presence separately from integration, provider configuration, production deployment and authorized runtime verification. It preserves current Messaging and YOU & ME navigation placement and makes no source changes.

Design/documentation only. No tests, analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or provider operation was performed. Main remains untouched; the execution hold remains active.


## File-by-file remediation and integration work map — 2026-12-26

Added `docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md` based on a fresh read-only fetch of the current Flutter, PHP, schema, README, dependency and workflow files.

The plan defines ordered work packages:
- WP-00: freeze canonical identity/session authority and data ownership before implementation.
- WP-01: client configuration, secure token storage, remote session validation and account-switch safety.
- WP-02: connect the existing Messaging screen to the separate API client and owner-bound offline outbox; add pagination, explicit message states and server-side authorization.
- WP-03: server-backed profile/privacy/discovery/follow/stories while preserving YOU & ME placement.
- WP-04: groups, channels, memberships, roles and moderation.
- WP-05: canonical Gold ledger, entitlements, store, verified purchases and advertising lifecycle; keep checkout disabled while backend returns 501.
- WP-06: retain offline games while separating practice progress from server-verified competitive scores and rewards.
- WP-07: provider-dependent notifications, media and realtime.
- WP-08: accessibility, RTL, performance and release evidence gates.

Important dependencies recorded:
- `API_BASE_URL` defaults to empty in the current API client.
- Main UI and API client remain disconnected in inspected source.
- `pubspec.yaml` does not currently list a secure-storage, media, push or realtime package.
- PHP backend README describes a development foundation, not production-approved.
- Phase 1 sequencing is PHP-first by the owner's accepted lower-change direction; this does not declare PHP the permanent cross-service identity authority. Long-term PHP/Supabase canonical identity remains open and separately gated.
- Existing Messaging and YOU & ME navigation locations are explicitly preserved.

The plan is documentation-only. No application/backend source, dependencies, assets, database, Auth, RLS, Storage, provider, workflow or production settings changed. No tests, analysis, PHP/Composer, execution, SQL, build, dispatch, deployment or store submission occurred. Owner's execution hold remains active.


## WP-00 identity authority and session decision consolidation — 2026-12-26

Added `docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md` as the consolidated decision record for identity and session sequencing.

The record reconciles the accepted PHP-first Phase 1 direction with older Supabase-first wording. It confirms PHP OTP as the first authentication milestone only after deployment, SMS, OTP atomicity, server-side session revocation, secure storage and rollback gates are satisfied. It explicitly leaves long-term cross-service canonical identity open and keeps Supabase Auth/Storage integration as a separately gated bridge. PHP JWT and Supabase access tokens remain distinct credentials; account linking requires independently verified proof of both identities.

Updated `docs/AUTH_BRIDGE_DECISION.md` with a supersession notice: its earlier Supabase-first Phase 1 recommendation is historical, while its trust-boundary and account-linking safeguards remain applicable.

Current source evidence reconciled:
- Flutter's `ApiService` token and user snapshot are stored in SharedPreferences; restore is local-only and logout clears local values only.
- The active app shell is not yet wired to an auth bootstrap or the dormant API client.
- PHP issues a seven-day HS256 token without a server-side session record/revocation lookup; OTP consumption commits before account provisioning/token issuance.
- The PHP API remains documented as a development foundation, not production-approved; deployed database, account inventory and production SMS readiness are not established by repository artifacts.

Documentation-only. No application/backend source, dependencies, assets, database, Auth, RLS, Storage, provider, secret, production configuration or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The execution hold remains active; `main` remains untouched.


## WP-00 canonical data ownership matrix — 2026-12-26

Added `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md` and linked it from the WP-00 identity/session decision record.

The matrix establishes one authoritative writer per domain and separates server truth from Flutter-local drafts, caches and offline practice. It aligns the PHP-first Phase 1 sequence with the existing messaging/groups and commerce contracts:
- PHP is the planned first authority for account/session, profile/privacy/block, text messaging, groups/membership when implemented, support/moderation when implemented, and notification/device records when implemented. This is a target assignment, not a claim that those services are already complete or deployed.
- Flutter retains offline practice progress, local drafts, UI preferences and an account-scoped pending message outbox; local state cannot mint Gold, entitlements, delivery receipts or competitive rewards.
- Supabase Auth, Database, Storage and Realtime remain separately gated. PHP tokens are never accepted as Supabase credentials; no duplicate write authority is created.
- Gold/wallet/rewards/store ownership remains explicitly unresolved between PHP and Supabase. Real-value operations stay blocked until one ledger authority is approved.
- Media object storage, metadata ownership, long-term identity bridge, social/profile migration, realtime providers and retention/deletion policy remain explicit owner decisions.
- Competitive scores and valuable game rewards require server validation; offline practice remains local.

No source or runtime implementation was performed. No tests, Flutter analysis, app execution, PHP/Composer, SQL, database migration, provider configuration, workflow dispatch, APK/AAB build, deployment or store submission occurred. The execution hold remains active; `main` remains untouched.


## Messaging v1 API and offline outbox contract — 2026-12-26

Added `docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md` as a proposed, documentation-only contract under WP-02. It defines target conversation listing/creation, cursor-paginated history, idempotent text send, message reconciliation, stable error semantics, account-scoped durable outbox, retry/backoff, session-generation checks, privacy/block authorization and acceptance evidence.

The contract distinguishes existing repository capabilities from proposed endpoints. It records that the current message history is fixed latest-100, the current send route rejects attachments, the app shell is not yet wired to ApiService, and the backend is not production-approved. It does not claim that any proposed endpoint is implemented.

The Messaging navigation destination and YOU & ME placement are preserved. Attachments, push, read receipts, typing and realtime remain separately gated. No source, dependency, schema, database, provider, Auth, RLS, Storage, workflow or production setting was changed. No tests, analysis, execution, PHP/Composer, SQL, dispatch, APK/AAB build, deployment or store submission occurred. The execution hold remains active; `main` remains untouched.


## WP-01 client foundation and session integration contract — 2026-12-26

Added `docs/WP01_CLIENT_FOUNDATION_AND_SESSION_INTEGRATION_CONTRACT.md` as the next design gate after WP-00. It translates the accepted PHP-first Phase 1 direction into a shared Flutter client architecture and explicit configuration, transport, typed error, auth state, PHP OTP/session, secure credential storage, session-generation and account-isolation contracts.

The document records source-grounded current limitations: the main app shell is not wired to ApiService; API base URL defaults empty; restore trusts local SharedPreferences values; logout is local-only; PHP does not yet have a proven server-side session revocation registry; OTP consumption and account/session issuance have a failure boundary; backend deployment and SMS readiness remain unverified.

It defines A0 environment evidence, A1 server OTP/session hardening and A2 Flutter integration gates. It does not mark any gate passed, select a production hostname or secure-storage package, or authorize source implementation. Messaging and YOU & ME navigation placements remain unchanged.

Documentation-only. No source, dependency, Android platform configuration, database, provider, workflow or production setting changed. No tests, Flutter analysis, app execution, PHP/Composer, SQL, migration, workflow dispatch, APK/AAB build, deployment or store submission occurred. The execution hold remains active; `main` remains untouched.


## WP-01 client configuration, secure session and bootstrap contract — 2026-12-26

Added `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md` as the design contract for the first client integration package.

The contract consolidates existing auth/session and Android secure-storage plans into a single dependency-aware boundary:
- validated HTTPS API configuration with an explicit unconfigured state and no guessed endpoint/fallback;
- one app-level auth state machine, including the distinction between authenticated and offline-unverified;
- Android Keystore-backed credential storage and idempotent, loss-aware migration from legacy SharedPreferences;
- server validation through `GET /v1/me` before authenticated UI;
- honest local logout versus confirmed remote revocation;
- account/generation guards preventing stale requests, cache writes or outbox work from crossing account switches;
- strict separation between PHP credentials and Supabase credentials;
- A0/A1 prerequisites, implementation stop conditions and future acceptance evidence.

The contract does not mark A0/A1/A2 passed, select a production hostname or storage package, or authorize implementation. The PHP backend remains a development foundation, and existing session/OTP limitations remain blockers. Messaging and YOU & ME navigation placements remain unchanged.

Documentation-only. No source, dependency, Android platform configuration, database, provider, session, workflow or production setting changed. No tests, Flutter analysis, app execution, PHP/Composer, SQL, migration, workflow dispatch, APK/AAB build, deployment or store submission occurred. The execution hold remains active; `main` remains untouched.


## WP-00 API endpoint registry and compatibility map — 2026-12-26

Added `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md` to consolidate the PHP-first API boundary, current-route inventory, proposed endpoint surface, request/response envelopes, status/error mapping, authentication/authorization rules, idempotency, pagination and legacy compatibility.

The registry explicitly separates routes observed in repository source/static contracts from proposed routes. It records current OTP and /v1/me paths, messaging/conversation foundations and public-room primitives while identifying proposed logout/revocation, profile/privacy/block, discovery, groups/channels, notification/device, media, wallet/commerce, game, report and support endpoints. Proposed endpoints are not claimed as implemented or deployed.

It preserves the PHP-vs-Supabase credential boundary, one writer per domain, server-derived actor identity, fail-closed private/financial operations, stable request IDs and idempotent retry behavior. It also notes the latest-100 message-history limitation, checkout 501, and the requirement to verify exact legacy room/conversation paths against the router before any implementation.

Documentation-only. No routes, source, schema, database, provider, secrets, workflow, tests, app execution, PHP/Composer, SQL, build or deployment were changed or run. The execution hold remains active; `main` remains untouched.



## WP-02 messaging implementation sequence and integration gates — 2026-12-26

Added `docs/WP02_MESSAGING_IMPLEMENTATION_SEQUENCE_AND_INTEGRATION_GATES.md` as a file-by-file, dependency-aware delivery plan built on the existing Messaging v1 API/offline-outbox contract.

The plan records the key integration gap: the active `MessagesPage` in `lib/main.dart` remains local and the inspected app shell is not wired to the separate `ApiService` in `lib/api_service.dart`. It also preserves the evidence that the PHP history route is latest-100 rather than cursor-paginated, the send route rejects attachments, and the PHP service is not production-approved.

The new plan sequences PHP session/authorization and API compatibility before Flutter repository/outbox/controller integration; defines A0/A1/A2 entry gates, cursor and idempotency behavior, durable account-scoped outbox rules, honest message states, and later acceptance evidence. It explicitly keeps attachments, push, read receipts, typing, presence and realtime out of v1 until separately approved.

The Messaging navigation destination and YOU & ME placement remain unchanged. The plan does not authorize implementation and does not mark any gate passed.

Documentation-only. No Flutter/PHP source, dependency, Android configuration, schema, database, Auth, RLS, Storage, Realtime, provider, secret, account, conversation, message, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was run. The user's hold remains active; `main` remains untouched.


## WP-03 profile, privacy, discovery and YOU & ME delivery sequence — 2026-12-26

Added `docs/WP03_PROFILE_PRIVACY_DISCOVERY_AND_YOU_AND_ME_DELIVERY_SEQUENCE.md` as a file-aware, dependency-gated plan based on the existing profile/privacy and social-graph blueprints.

The plan records the inspected baseline: YOU & ME profile/follow state and sample counts are local; no complete server-backed public profile, privacy audience, follow graph, social search or feed is established; phone lookup lacks an inspected discoverability-consent predicate; and bilateral user-block enforcement is not established in the inspected conversation-creation path.

It sequences identity/session gates, owner approval of privacy defaults, PHP profile/privacy and discovery enforcement, Flutter repository integration, account-scoped caches and later feed/story work. It separates private account/security data from public profile DTOs, requires consent-gated phone lookup and block precedence, and treats contacts as off by default. Feed, stories and live features remain separately gated.

The existing YOU & ME and Messaging navigation placements are explicitly preserved. No gate is marked passed and no implementation is claimed.

Documentation-only. No Flutter/PHP source, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, profile, privacy preference, contact data, social relationship, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-04 groups, channels, communities and public pages delivery sequence — 2026-12-26

Added `docs/WP04_GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_DELIVERY_SEQUENCE.md` as a file-aware, dependency-gated plan based on the existing social-spaces contract and moderation/integration blueprints.

The plan records the current evidence boundary: the inspected PHP model has only a basic public/private `rooms` primitive and limited room-message routes; it does not establish private membership, invitations, scoped roles, ownership transfer, channel publishing or social feed entities. YOU & ME cards/follows/stories remain local/sample in the inspected source. The plan explicitly prohibits treating a public room as a private group or broadcast channel.

It defines distinct group/channel/community/page semantics; visibility and lifecycle states; scoped owner/admin/moderator/editor/member/subscriber capabilities; invitation and membership lifecycle; publication states; report/moderation/appeal controls; ownership transfer/orphan handling; media and notification authorization; conceptual data model; proposed (not implemented) API surface; and later acceptance evidence.

The sequence depends on WP-01 session identity, WP-02 messaging and WP-03 profile/privacy/block gates. Existing Messaging and YOU & ME navigation placements remain unchanged. No gate is marked passed and no implementation is claimed.

Documentation-only. No Flutter/PHP source, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, room, group, membership, invitation, post, report, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-05 Gold, wallet, store, purchases, rewards and advertising delivery sequence — 2026-12-26

Added `docs/WP05_GOLD_WALLET_STORE_PURCHASES_REWARDS_AND_ADVERTISING_DELIVERY_SEQUENCE.md` as a dependency-gated, file-aware delivery plan based on the existing Gold/monetization contract and marketplace delivery blueprint.

The plan preserves the evidence boundary between three currently unintegrated areas: Flutter-local Gold/cosmetics/reward state; PHP orders/subscriptions with checkout returning HTTP 501; and the separately audited Supabase wallet/reward/store model. It explicitly does not treat local balances, repository tables, or client callbacks as proof of funds, payment, entitlement or ad completion.

It defines the mandatory decision to select exactly one canonical ledger authority before financial implementation; integer/append-only ledger invariants; idempotent and atomic order/reward flows; catalogue, entitlements, receipt verification, subscription lifecycle, refunds and restore; server-validated game rewards; age-appropriate ad policy and server-side rewarded-ad verification; advertiser campaign review/billing; finance/support controls; proposed API routes and conceptual schema; and later acceptance evidence.

The plan depends on WP-00 identity/data ownership, secure session gates, release governance and the existing administration/support blueprint. It keeps checkout disabled until provider and merchant verification are evidenced. No gate is marked passed and no implementation is claimed.

Documentation-only. No Flutter/PHP source, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, payment provider, marketplace, ad provider, merchant account, secret, wallet, balance, order, purchase, subscription, reward, campaign, advertiser, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-06 games, progression, competitive integrity and reward delivery sequence — 2026-12-26

Added `docs/WP06_GAMES_PROGRESSION_COMPETITIVE_INTEGRITY_AND_REWARD_DELIVERY_SEQUENCE.md` as a file-aware, dependency-gated plan based on the existing game unlock/checkpoint, progress/reward, score semantics and question-generator static reviews.

The plan records the inspected baseline: Mind Room and Brain Arena progress/checkpoints/question history are local; no authenticated server synchronization or online competitive opponent is established. It captures the score-boundary validation gap, zero/negative Gold edge case, global best-score/session-count semantic mismatches, disconnected local unlock helper, partial checkpoint persistence risk, question explanation contradiction, percentage truncation, duplicate comeback label and late-stage generator scaling limitation. Structural question-bank checks are not misrepresented as independent fact-checking of every answer.

The delivery sequence separates practice, competitive sessions, score, cumulative points, best session score, completed sessions, XP, Gold, unlocks and achievements. It defines local offline practice, server-authoritative competitive session lifecycle, bounded/idempotent result submission, question editorial/versioning and exact generator arithmetic, atomic/versioned checkpoints, privacy-aware leaderboards and WP-05 reward-ledger integration. Proposed API routes and conceptual data entities are explicitly not claimed to exist or be deployed.

The plan depends on WP-00/WP-01 identity and account isolation, and WP-05 canonical ledger selection before any valuable rewards. Existing Messaging and YOU & ME navigation placements remain unchanged. No gate is marked passed and no implementation is claimed.

Documentation-only. No Flutter/PHP source, game screen, question bank, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, game session, player record, score, checkpoint, unlock, reward, leaderboard, provider, secret, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-07 notifications, media, device lifecycle and realtime delivery sequence — 2026-12-26

Added `docs/WP07_NOTIFICATIONS_MEDIA_DEVICE_LIFECYCLE_AND_REALTIME_DELIVERY_SEQUENCE.md` as a file-aware, dependency-gated plan based on the existing notification/device/presence contract, media review, offline outbox review, security operations contract and messaging/social integration blueprints.

The plan records the inspected baseline: notification settings are local SharedPreferences preferences rather than OS permission or server consent; online notification services are described as disconnected; no device registration, push preference/inbox, delivery/read receipt, typing, presence or realtime routes/provider are established. The inspected message path has text-only behavior and attachment rejection; no complete authenticated media lifecycle is established. PHP JWT credentials are not Supabase Auth credentials.

The sequence defines separate OS/app/category/object/quiet-hour/lock-screen preferences; authenticated device-token registration and revocation; transactional notification outbox, eligibility rechecks, deduplication and retry; account-scoped inbox; private media upload quarantine, scanning, grants, revocation and retention; separate push/realtime/history responsibilities; reviewed transport choices; approximate privacy-controlled presence; optional typing/read receipts; and offline reconnect/account-switch protections.

Proposed routes and conceptual data entities are explicitly design-only, not claimed to exist or be deployed. The plan depends on WP-00/WP-01 identity/session, WP-02 messaging, WP-03 privacy/block and WP-04 group authorization gates. Existing Messaging and YOU & ME navigation placements remain unchanged. No gate is marked passed and no implementation is claimed.

Documentation-only. No Flutter/PHP source, dependency, Android permission, device registration, provider token, push provider, media object, storage bucket, upload, notification preference, notification, realtime connection, presence record, database schema/data, migration, Auth, RLS, Storage, Realtime, secret, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-08 UX integration, visual system, accessibility, RTL and release experience sequence — 2026-12-26

Added `docs/WP08_UX_VISUAL_ACCESSIBILITY_RTL_AND_RELEASE_EXPERIENCE_SEQUENCE.md` as a consolidated, source-grounded delivery plan based on the complete UX-state/accessibility blueprint, visual-animation static review, final execution blueprint and release-governance register.

The plan preserves the approved red/white/gold Gapino identity, approved logo and exact creator credit **Majid Naraghizadeh**. It explicitly preserves all approved navigation roles and the existing Messaging and YOU & ME placements.

It records the current evidence boundary: shared animated backgrounds, ambient effects, transitions and reduced-motion behavior exist in source, but route-wide visual correctness, contrast, RTL, small-screen layout, accessibility, launcher output and device performance remain unverified. The static review identifies independently repeating background controllers, 24 particle positions, six blurred ambient lights per particle layer and a separate global six-light overlay; this is an optimization candidate, not a measured performance result.

The sequence defines shared semantic design tokens, page-to-state coverage, honest loading/empty/offline/stale/error/permission/success states, animation lifecycle and reduced-motion rules, accessibility and TalkBack semantics, Persian/Latin mixed-script and RTL handling, page-by-page polish order, proposed source map, and E0–E5 release evidence requirements. It explicitly distinguishes local-only, preview, disconnected and server-confirmed features and does not claim release readiness.

No gate is marked passed. Documentation-only. No Flutter/PHP source, widget, route, theme, asset, logo, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-09 cross-workstream integration audit and remaining-work closure register — 2026-12-26

Added `docs/WP09_CROSS_WORKSTREAM_INTEGRATION_AUDIT_AND_REMAINING_WORK_REGISTER.md` as a documentation-only synthesis of the final execution blueprint, consolidated remediation map, executable work-package map, canonical data ownership matrix, API registry, WP-01 through WP-08 sequences, current inventory and release-governance register.

The register reconciles the product/navigation boundaries and explicitly preserves the approved red/white/gold identity, exact creator credit **Majid Naraghizadeh**, six approved primary destinations, and existing Messaging and YOU & ME placements.

It distinguishes E0–E5 evidence and records cross-workstream findings for identity/session, one-writer data ownership, messaging/social/community authorization, media/push/realtime, Gold/commerce/rewards/advertising, games/competitive integrity, UX/accessibility and production operations. It defines a dependency-aware implementation order, a 12-item conflict/ambiguity register, a single remaining-work register, required owner decision records, future authorized audit procedure and stop/go checklist.

The document does not claim that integrations are complete or release gates passed. It identifies unresolved ownership/provider/deployment decisions as blockers rather than making assumptions. Documentation-only: no source, asset, dependency, database, provider, secret, workflow or production setting was changed; no tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-10 file-by-file implementation runbook and change-control plan — 2026-12-26

Added `docs/WP10_FILE_BY_FILE_IMPLEMENTATION_RUNBOOK_AND_CHANGE_CONTROL.md` as a documentation-only runbook reconciled against WP-09, the file-by-file remediation map, executable work-package map, WP00 ownership/API contracts, WP01–WP08 delivery sequences and release-governance register.

The runbook maps existing and proposed paths across the shared client/session foundation, messaging/outbox, profile/privacy/social, groups/channels/pages, Gold/commerce/advertising, games/progression, notifications/media/realtime and UX/accessibility/release. It defines dependency gates A–I, per-file fetch/SHA/change/re-fetch/rollback protocol, package-close artifacts and high-risk anti-patterns.

It preserves the approved red/white/gold identity, creator credit **Majid Naraghizadeh**, existing navigation roles, and the current Messaging and YOU & ME placements. Proposed files are explicitly distinguished from existing files; exact current contents must be fetched before any future edit. The document does not authorize implementation and does not claim any capability is complete.

Documentation-only: no source, asset, dependency, Android configuration, database, provider, secret, workflow or production setting was changed; no tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-11 shared-file dependency and change-impact map — 2026-12-26

Added `docs/WP11_SHARED_FILE_DEPENDENCY_AND_CHANGE_IMPACT_MAP.md` following fresh read-only retrieval of the key shared Flutter, PHP and manifest files.

The map records exact source snapshot SHAs and static line/import/reference observations for `lib/main.dart`, `lib/api_service.dart`, `lib/games/mind_arena.dart`, `lib/features/you_and_me_page.dart`, `lib/widgets/gapino_visual_background.dart`, `backend/public/index.php` and `pubspec.yaml`. It distinguishes observed textual references from runtime call graphs, identifies shared-file risk tiers, defines a dependency/impact graph, safe change order, collision-control matrix and pre-merge checklist.

Notable evidence boundary: the retrieved `lib/main.dart` snapshot contains no literal `ApiService` reference; the document therefore does not invent an app-shell-to-API edge. It also preserves approved navigation and the existing Messaging and YOU & ME placements. Static occurrence counts are not tests or proof of behavior.

Documentation-only: no source, asset, dependency, Android configuration, database, provider, secret, workflow or production setting was changed; no tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-12 incremental decomposition plan for `lib/main.dart` — 2026-12-26

Added `docs/WP12_MAIN_DART_INCREMENTAL_DECOMPOSITION_PLAN.md` after a fresh read-only inspection of the current 3,736-line `lib/main.dart` snapshot.

The plan inventories the major declarations and line locations, proposes a staged part-file extraction followed by optional independent feature libraries, and highlights Dart library privacy: underscore-prefixed state classes/helpers cannot simply be moved into separately imported files. It defines candidate target paths, extraction order, per-change protocol, collision/rollback rules and future acceptance criteria.

This is planning only. No source extraction, rename, route change, state migration, dependency change or UI redesign was performed. Approved Messaging and YOU & ME placement, visual identity and existing persistence semantics remain protected. The execution hold remains active.

No tests, Flutter analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed; no release gate is marked passed; `main` remains untouched.


## WP-13 module contracts and cross-feature interfaces — 2026-12-26

Added `docs/WP13_MODULE_CONTRACTS_AND_CROSS_FEATURE_INTERFACES.md` based on fresh read-only source snapshots of the API service, YOU & ME feature, game module and main app shell, together with WP00–WP12 contracts.

The document separates observed symbols from proposed abstractions; defines module ownership and dependency direction; proposes typed operation results, session, pagination and offline-write contracts; and sets feature boundaries for Messaging, YOU & ME/profile/social, games/progression, Gold/wallet, notifications and media. It also records forbidden dependency edges, compatibility rules, contract owners, unresolved decisions and a gated implementation sequence.

Important caveats are preserved: current local YOU & ME state is not treated as server-backed social graph; local game logic is not treated as server-authoritative competition; wallet ownership remains unresolved; PHP and Supabase credentials remain distinct. Existing Messaging and YOU & ME placement is preserved.

Documentation-only: no source, asset, dependency, Android configuration, database, provider, secret, workflow or production setting was changed; no tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-14 local data inventory, account isolation and migration plan — 2026-12-26

Added `docs/WP14_LOCAL_DATA_ACCOUNT_ISOLATION_AND_MIGRATION_PLAN.md` following fresh read-only source inspection of local persistence usage in `lib/main.dart`, `lib/api_service.dart` and `lib/features/you_and_me_page.dart`.

The document inventories observed keys for theme/settings, PHP session cache, owner-scoped API cache, local messages/outbox, profile, YOU & ME stories/following/live preferences, game progress/scores/coins/cosmetics, and local advertising drafts. It highlights shared profile name/bio keys used by both main.dart and YOU & ME; distinguishes device preferences, account-owned data, local-only drafts and server-authoritative domains; and defines account/session isolation, versioned envelopes, additive reversible migration, reconciliation, backup/recovery risks and owner decisions.

Important evidence boundary: only source key names and read/write call sites were inspected. No actual device preferences, user tokens, messages, profiles, stories, scores, balances or ad draft values were read. No live database or production data was queried or changed. Local Gold, social and practice state are not treated as canonical server records.

Documentation-only: no source, asset, dependency, Android configuration, database, provider, secret, workflow or production setting was changed; no tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-15 messaging lifecycle, offline delivery and synchronization contract — 2026-12-26

Added `docs/WP15_MESSAGING_LIFECYCLE_OFFLINE_DELIVERY_AND_SYNC_CONTRACT.md` after fresh read-only retrieval of the current messaging client and related contracts.

The document records the current static `ApiService` baseline: owner-scoped message cache keys, remote history refresh, local pending merge, room/private text send methods, SharedPreferences outbox, client message IDs, owner-bound queue records, serialized writes and account/token guards. It also distinguishes unresolved risks: unbounded/global preference queue, non-formal local ID generation, incomplete lifecycle/attempt metadata, coarse retry/error handling, no cursor arguments in inspected history client, and no proven active Messaging UI integration with ApiService. Prior repository audits record a latest-100 history limitation and text-only server route; deployed service behavior remains unverified.

The new contract defines:
- explicit draft/queued/submitting/unknown/retry/accepted/permanent-failure states;
- canonical message identity, stable idempotency and same-key replay/conflict behavior;
- bounded, versioned, account-scoped durable outbox and session-generation fencing;
- transient/permanent error taxonomy and capped retry/backoff;
- cursor pagination, deterministic ordering and safe server/local reconciliation;
- offline/reconnect, account-switch/logout and UX truthfulness requirements;
- v1 exclusions for attachments, push, read receipts, typing, presence and realtime;
- file-level delivery order, verification criteria and stop/go gates.

The existing Messaging and YOU & ME navigation placements remain unchanged. No source, schema, user message, account, provider, workflow or production setting was modified. No tests, analysis, app execution, PHP/Composer, SQL, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.


## WP-16 notifications, realtime, device lifecycle and call architecture — 2026-12-26

Added `docs/WP16_NOTIFICATIONS_REALTIME_DEVICE_AND_CALL_ARCHITECTURE.md` after read-only reconciliation of WP-07, notification/device/presence contracts, stories/live/call contracts, infrastructure and security contracts, WP-15 messaging lifecycle, and current API service source.

Fresh source baseline: `lib/api_service.dart` SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` (314 lines), `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines). Current API service uses the PHP session token in SharedPreferences and provides text messaging/session operations; it does not establish a push registration, realtime subscription or voice/video provider.

The architecture defines:
- distinct in-app preference, Android OS permission and server registration/consent states;
- installation identity, token rotation/revocation and account/device association;
- privacy-minimized notification events, transactional outbox, delivery-state truthfulness and inbox/deep-link authorization;
- short-lived scoped realtime credentials, reconnect/cursor recovery, event deduplication and account-generation fencing;
- privacy-controlled approximate presence, optional typing and read indicators;
- server-authoritative call invitation/accept/join/end state machine, explicit recipient acceptance, OS media permissions, provider credential scope, network adaptation and abuse controls;
- separate stories/live lifecycle, operational metrics/cost model, proposed API domains, dependency order, verification matrix and N0–N8 stop/go gates.

The document does not claim that push, realtime, presence, calls or a production provider are connected. Existing Messaging and YOU & ME placements are preserved. No source, schema, user/device data, provider, secret, workflow or production setting was modified. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-17 marketplace, listings, seller operations and transaction safety — 2026-12-26

Added `docs/WP17_MARKETPLACE_LISTINGS_SELLER_OPERATIONS_AND_TRANSACTION_SAFETY.md` after read-only reconciliation of the marketplace/Gold blueprint, WP-05 commerce sequence, administration/support/moderation blueprint, security and infrastructure contracts, WP-15 messaging lifecycle, WP-16 notification architecture, and current Flutter/PHP source snapshots.

Fresh source baseline:
- `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines).
- `lib/api_service.dart` SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` (314 lines).
- `backend/public/index.php` SHA `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` (138 lines).

The document records existing local advertising drafts and local SharedPreferences Gold state; the prior PHP payment_orders/subscription foundation with checkout HTTP 501; separately audited Supabase wallet/reward/store objects; and the absence of an established complete marketplace listing/order/payment/refund API in the inspected PHP router. It explicitly treats these as static repository evidence, not live service claims.

WP-17 defines:
- distinct classified listings, platform-mediated orders, digital entitlements and promoted advertising;
- age/jurisdiction/seller eligibility and prohibited-category safeguards;
- seller onboarding and verification truthfulness;
- listing lifecycle, structured listing model, private media quarantine and moderation;
- public search, cursor pagination, sponsored labels and privacy-aware location;
- buyer enquiry handoff to existing Messaging, preserving Messaging and YOU & ME placement;
- optional server-authoritative order/payment/refund/dispute lifecycle;
- integer-minor-unit money, append-only ledger, webhook verification, idempotency and reconciliation;
- strict separation of Gold, game score, real-money payment, seller proceeds and advertising credit;
- reviews, seller enforcement, support, appeals and dual-control financial operations;
- canonical data ownership, proposed API domains, UX/accessibility, delivery order, verification matrix and G0–G10 stop/go gates.

The document does not claim that marketplace checkout, escrow, seller payout, buyer protection, verification or payment-provider integration is operational. No source, schema, user/seller/buyer data, account, payment, provider, merchant credential, secret, workflow or production setting was modified. No external transaction was initiated. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-18 unified search, discovery, recommendations and personalization — 2026-12-26

Added `docs/WP18_UNIFIED_SEARCH_DISCOVERY_RECOMMENDATIONS_AND_PERSONALIZATION_CONTRACT.md` after read-only reconciliation of the existing search/discovery/follow/feed contract, WP-03 profile/privacy/YOU & ME delivery sequence, WP-17 marketplace contract, security/privacy contract and current Flutter source snapshots.

Fresh source baseline:
- `lib/features/you_and_me_page.dart` SHA `395143c4d7e036341c2671dfd84f91db9bce03d1` (1,073 lines).
- `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines).

The contract records current local YOU & ME search/follow/profile/story behavior and prior audit findings that sample people and counts are not verified server social data; phone lookup requires separate discoverability/consent controls; no complete server-backed people search, follow graph, public feed, post/reaction search or recommendation service was established by reviewed sources.

WP-18 defines:
- unified typed search across people, groups, channels, public pages, eligible posts/stories, marketplace, games and help;
- Persian/Arabic normalization and mixed-script handling;
- authorization-before-ranking for visibility, discoverability, blocks, membership, content audience, age/jurisdiction and moderation;
- safe people discovery, non-enumerable phone lookup and opt-in/revocable contacts handling;
- optional feed/recommendation modes, candidate sources, transparent ranking and explanation;
- personalization pause/reset, search history controls, mute and not-interested actions;
- privacy-minimized events, retention, index lifecycle, invalidation and cache isolation;
- proposed data model and API domains, abuse controls, accessibility, observability, delivery order, verification matrix and S0–S10 stop/go gates.

The contract explicitly rejects sensitive-trait inference, private-message-based ranking, contact scraping, hidden-result leakage, paid-placement concealment and engagement-only optimization. Existing Messaging and YOU & ME positions remain unchanged.

Documentation-only. No source, schema, user/contact/profile/follow/search data, index, vendor, embedding service, analytics pipeline, workflow or production setting was modified. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-19 loyalty club, XP, missions, achievements and fair rewards — 2026-12-26

Added `docs/WP19_LOYALTY_XP_MISSIONS_ACHIEVEMENTS_AND_FAIR_REWARDS_CONTRACT.md` after read-only reconciliation of WP-06 game progression, WP-05 Gold/wallet/reward delivery, prior game progress/reward and score semantics reviews, WP-18 discovery contract, and current Flutter source snapshots.

Fresh source baseline:
- `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines).
- `lib/games/mind_arena.dart` SHA `fa07443915b5e58c926fbaa2964e84875adf77a5` (1,309 lines).

Static observations: current source has local game progress/checkpoints, session/best/cumulative score fields, SharedPreferences coin/Gold history, equipped and unlocked badge state, and locally derived game achievement thresholds. Local game activity currently derives coin reward from points in the inspected code. These do not prove a server-authoritative XP/loyalty system, account-synced reward issuance or a live leaderboard.

WP-19 defines:
- strict separation of session score, best score, cumulative points, XP, level, streak, badge, Gold, cash payment, seller proceeds and advertising credit;
- non-monetary XP and transparent level progression;
- daily/weekly mission catalogue, versioned lifecycle and idempotent claims;
- healthy engagement rules: no pressure, paid streak repair, screen-time farming or shame-based reminders;
- badge criteria, privacy controls and hideable public display;
- permitted reward types and strict WP-05 ledger integration for any Gold grant;
- anti-cheat, duplicate-claim prevention, correction audit and appeal;
- optional opt-in pseudonymous leaderboards, separate from game practice/simulated opponents;
- notification consent, admin separation of duties, conceptual data model, proposed APIs, delivery sequence, verification matrix and L0–L10 stop/go gates.

The contract rejects loot boxes, chance-based paid rewards, XP-to-cash conversion, peer transfer, spending-based mission completion, contact-upload requirements and client-authoritative reward balances. Existing navigation, Messaging and YOU & ME placement remain unchanged.

Documentation-only. No source, schema, user/account/game data, XP, Gold balance, reward, mission, badge, leaderboard, notification, provider, staff role, workflow or production setting was modified. No reward or transaction was issued. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-20 support center, help, tickets, appeals and account recovery — 2026-12-26

Added `docs/WP20_SUPPORT_CENTER_TICKETS_APPEALS_AND_ACCOUNT_RECOVERY_CONTRACT.md` after read-only reconciliation of the administration/support/moderation blueprint, security/privacy contract, WP-01 secure session/bootstrap, WP-03 profile/privacy, WP-16 notification lifecycle, WP-19 loyalty contract and current PHP/Flutter source snapshots.

Fresh source baseline:
- `backend/public/index.php` SHA `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` (138 lines).
- `lib/api_service.dart` SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` (314 lines).
- `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines).

The inspected PHP router snapshot includes OTP authentication and messaging routes but does not establish a complete support-ticket, case-management, appeal or account-recovery workflow. Flutter Management and local draft/contact fields are not evidence of a staffed helpdesk or secure recovery system. The existing OTP/JWT foundation does not itself solve lost-number, compromised-account, identity-conflict or independent appeal cases. These are static repository observations only.

WP-20 defines:
- localized searchable help center and reviewed knowledge-base lifecycle;
- support taxonomy, minimal intake and ticket states/timeline;
- severity model without invented SLA commitments;
- user-visible replies separated from internal notes;
- private attachment quarantine, scanning, scoped access and retention;
- dedicated account-recovery and compromised-account specialist workflow;
- independent appeals for moderation, account, marketplace, financial and recovery decisions;
- granular staff RBAC, least privilege, audit and separation of duties;
- privacy, legal requests, retention/deletion and notification safety;
- conceptual data model, proposed APIs, delivery sequence, verification matrix and H0–H12 stop/go gates.

The contract forbids collecting passwords, OTPs, tokens or payment secrets through tickets; it does not claim recovery or support operations are live. Existing navigation, Messaging and YOU & ME placement remain unchanged.

Documentation-only. No source, schema, user/account/support evidence, ticket, attachment, recovery case, appeal, staff role, provider, workflow or production setting was modified. No user/private message data was read. No ticket, recovery action or external communication was initiated. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-21 personal security center, device management and suspicious sign-in protection — 2026-12-26

Added `docs/WP21_PERSONAL_SECURITY_CENTER_DEVICE_AND_SESSION_MANAGEMENT_CONTRACT.md` after read-only reconciliation of WP-00 identity authority, WP-01 secure session/bootstrap, account session lifecycle/revocation design, WP-14 local account isolation, WP-16 device/notification lifecycle, security/privacy operations and fresh PHP/Flutter source snapshots.

Fresh source baseline:
- `backend/public/index.php` SHA `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` (138 lines).
- `lib/api_service.dart` SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` (314 lines).

Static observations:
- Inspected PHP issues seven-day HS256 JWTs with subject/issued/expiry claims; the inspected payload does not establish a per-device session ID or server-side session registry.
- Inspected PHP auth validates JWT and loads user; no server-side session list/revocation API was established in the inspected router.
- Flutter persists `gapino_token` and `gapino_user` in SharedPreferences in the inspected ApiService; this is not platform secure storage.
- Flutter account/token guards protect against some stale asynchronous request races but do not provide remote session revocation.
- WP-16 separately records that authenticated device registration and push-token lifecycle are not established in the inspected baseline.
- Existing OTP throttling is visible but does not constitute a complete security-event timeline or suspicious-sign-in service.

WP-21 defines:
- truthful active-session and installation inventory with best-effort metadata;
- server-authoritative revoke-one, revoke-others and revoke-all semantics;
- session lifecycle and alternative revocation strategy decision requirements;
- privacy-minimized security event timeline and suspicious sign-in response;
- step-up verification and false-positive recovery handoff;
- secure local credential storage/migration requirements;
- strict separation of authentication sessions and push endpoints;
- staff access controls, privacy/retention, UX/accessibility;
- conceptual data model, proposed APIs, delivery order, verification matrix and S0–S12 gates.

The accepted PHP-first Phase 1 identity direction remains unchanged; PHP JWT is not treated as a Supabase token. No live session inventory, device list, risk engine or revocation capability is claimed.

Documentation-only. No source, schema, user/account/device/session/token/security-event data, auth state, session, push endpoint, preference, support/recovery case, staff role, provider, workflow or production setting was modified. No user/account/device/session/token/security-event data was read. No session was listed or revoked; no notification sent or security setting changed. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-22 privacy center, personal data controls, consent and data rights — 2026-12-26

Added `docs/WP22_PRIVACY_CENTER_PERSONAL_DATA_CONTROLS_AND_DATA_RIGHTS_CONTRACT.md` after read-only reconciliation of WP-03 profile/privacy/discovery, WP-14 local data/account isolation, WP-18 search/personalization, WP-20 support/privacy requests, WP-21 security center, the cross-cutting security/privacy contract and current Flutter source snapshots.

Fresh source baseline:
- `lib/main.dart` SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` (3,736 lines).
- `lib/features/you_and_me_page.dart` SHA `395143c4d7e036341c2671dfd84f91db9bce03d1` (1,073 lines).

Static observations:
- Main profile name and bio are persisted in local SharedPreferences.
- YOU & ME reads/writes the same local name/bio keys; this is a shared local preference pattern, not a server-backed canonical profile.
- The inspected YOU & ME profile/follow/story behaviors are local; sample people/counts are not verified server-side social graph data.
- Main settings persist local notification/sound/motion preferences; these are not equivalent to OS permission, server-side consent or a complete privacy preference service.
- Inspected profile surfaces do not establish a complete field-level public/private visibility policy or automated data export/deletion workflow.

WP-22 defines:
- user-readable data inventory and purpose transparency;
- field-level profile visibility and phone discoverability;
- contact permission and matching controls, off by default;
- story/group/social audience enforcement requirements;
- search/recommendation controls and paid-result transparency;
- separation of app preferences, OS permissions, server consent and legal processing;
- protected data access/export, correction and deletion request workflows;
- retention, backup expiry, legal holds and processor obligations;
- append-only consent/policy history and specialist privacy request lifecycle;
- conceptual data model, proposed APIs, delivery sequence, verification matrix and P0–P12 gates.

WP-22 explicitly forbids representing local cache clearing as server deletion, generating a full account export from device preferences alone, bundling unrelated optional consents, or claiming deletion/export completion before authoritative systems and processors confirm it. Existing Messaging and YOU & ME placement remains unchanged.

Documentation-only. No source, schema, user/profile/contact/message/export/consent data, visibility/discoverability setting, preference, support request, processor, provider, workflow or production setting was modified. No user/profile/contact/message/export/consent data was read. No consent was granted/withdrawn, no export generated, no data corrected/deleted, and no external communication initiated. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.


## WP-23 — Final source-to-contract gap audit and file-level execution backlog

- Document: `docs/WP23_FINAL_SOURCE_TO_CONTRACT_GAP_AUDIT_AND_FILE_LEVEL_EXECUTION_BACKLOG.md`
- Document creation commit: `d1c0f54d674500f89c407a79410416adff4f79a3`
- Reconciles WP-09 through WP-22, the final execution blueprint and release evidence governance against fresh source snapshots.
- Re-confirms source anchors for `lib/main.dart`, `lib/api_service.dart`, `lib/games/mind_arena.dart`, `lib/features/you_and_me_page.dart`, `lib/widgets/gapino_visual_background.dart`, `backend/public/index.php`, `backend/README.md` and `pubspec.yaml`.
- Separates source-present foundations from design-only contracts and capabilities not proven operational.
- Establishes file-level packages A0–K: identity/session; data ownership; messaging; profile/social; groups/moderation; media/notifications/realtime; commerce/marketplace/Gold; games; UX/accessibility; support/security/privacy; infrastructure; final verification/release.
- Defines dependency order, shared-file collision controls, owner decisions and exact hold boundaries.
- Preserves Messaging and YOU & ME placement and the six approved primary destinations.
- Docs-only. No application/backend source, schema, database, user/device data, secrets, providers, workflows, production settings or store assets changed.
- No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB, deployment or store submission.
- Release gates remain not approved; no implementation or production-readiness claim is made.


## WP-24 — Identity/session architecture decisions and A0 preflight

- Document: `docs/WP24_IDENTITY_SESSION_ARCHITECTURE_DECISIONS_AND_A0_PREFLIGHT.md`
- Document creation commit: `f35362544110fefbdca04b3941679d70a6ac3e3b`
- Reconciles WP-00 identity authority and canonical ownership, WP-01 secure session/bootstrap, WP-21 personal security/session management, and the PHP/Supabase/Flutter integration contract.
- Re-confirms static source anchors for `lib/api_service.dart`, `lib/main.dart`, `backend/public/index.php`, `backend/README.md` and `pubspec.yaml`.
- Records accepted PHP-first Phase 1 and strict PHP JWT/Supabase JWT separation; Supabase bridge remains separately gated.
- Adds explicit owner/environment decision register for identity authority, deployed PHP DB status, API domain/TLS, SMS provider, secret management, session revocation, secure storage, recovery, identity mapping, proxy trust and retention.
- Defines A0.1 configuration, A0.2 PHP session authority/revocation, A0.3 Flutter secure credential/bootstrap, and A0.4 future acceptance evidence.
- Lists proposed paths as targets only; no source files or dependencies were changed.
- A0 remains preflight documented; implementation is not authorized pending owner/environment decisions and separate implementation approval.
- Docs-only. No schema/database/user/device/session/secret/provider/workflow/production changes.
- No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB, deployment or store submission.


## WP-25 — Phase 1 Auth API contract and client migration sequence

- Document: `docs/WP25_PHASE1_AUTH_API_CONTRACT_AND_CLIENT_MIGRATION_SEQUENCE.md`
- Document creation commit: `e28969c64f2eb621797e19270ab41a173ecbc97c`
- Specifies the PHP-first OTP request/verify and `/v1/me` semantics, proposed server session/logout endpoints, stable error taxonomy, Flutter auth state machine and secure-storage migration sequence.
- Clearly labels proposed routes and response fields as target contract, not implemented endpoints.
- Defines token separation, ambiguous timeout handling, OTP single-use/rate limits, server-side session authority, migration rollback and future acceptance evidence.
- Depends on WP-00/WP-01/WP-21 decisions; Supabase bridge remains separately gated.
- Docs-only. No source, dependency, schema, database, account, session, OTP, token, secret, provider, workflow or production setting changed.
- No tests, analysis, runtime, PHP/Composer, SQL, build, deployment or store submission.

## WP-26 — Production environment, provider and operations readiness register

- Document: `docs/WP26_PRODUCTION_ENVIRONMENT_PROVIDER_AND_OPERATIONS_READINESS_REGISTER.md`
- Document creation commit: `3d0f2f63b4c749e42320ed14c2ec032fa1b4b139`
- Converts infrastructure, identity, messaging, media, commerce, support, privacy and release dependencies into a current evidence/owner register.
- Covers domain/DNS/TLS, hosting, PostgreSQL, secrets, SMS, push, object storage, realtime/calls, payments, advertising, monitoring, jobs, backup/restore, staffing, legal/privacy and signing.
- Defines J0–J6 operational gates, environment separation, provider verification, cost/capacity inputs and required runbooks.
- No provider, vendor, budget, production environment or capacity is assumed; no gate is marked passed.
- Docs-only. No account, purchase, DNS/TLS, secret, provider, database, workflow, deployment, test, build or store action performed.


## WP-27 — Cross-domain API consistency and integration standard

- Document: `docs/WP27_CROSS_DOMAIN_API_CONSISTENCY_AND_INTEGRATION_STANDARD.md`
- Document creation commit: `513509a99325986cdbacd0a4b2bba547324322af`
- Defines common target conventions for response envelopes, stable error codes, authorization, idempotency, concurrency, pagination, ordering, versioning and backward compatibility.
- Establishes domain invariants for Messaging, Profile/Social, Groups, Media, Gold/Commerce, Games, Notifications, Support/Moderation and Privacy.
- Defines proposed Flutter transport/repository boundaries and integration order.
- Explicitly marks all target contracts as specifications, not live endpoint claims; owner/data-store decisions remain open where previously unresolved.
- Docs-only. No source, dependency, schema, database, user data, token, secret, provider, workflow or production setting changed.
- No tests, analysis, runtime, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB, deployment or store submission.


## WP-28 — Messaging API, delivery and offline sync execution contract

- Document: `docs/WP28_MESSAGING_API_DELIVERY_AND_OFFLINE_SYNC_EXECUTION_CONTRACT.md`
- Defines message identity/state semantics, target API surface, idempotent outbox, retry/unknown outcomes, cursor ordering, offline recovery, account fencing, privacy and acceptance evidence.
- Preserves Messaging placement; text-only v1 remains distinct from future media.
- Design-only; no source, schema, user messages, tests, build or runtime changes.

## WP-29 — Profile, YOU & ME, social graph and feed API contract

- Document: `docs/WP29_PROFILE_YOU_AND_ME_SOCIAL_GRAPH_AND_FEED_API_CONTRACT.md`
- Defines private/public DTO separation, profile/privacy APIs, consent-based discoverability, follow/block precedence, feed/story audience rules and existing YOU & ME integration boundary.
- Preserves YOU & ME placement and Messaging position.
- Design-only; no profile, contacts, social graph, stories, source, schema, tests or runtime changes.

## WP-30 — Groups, channels, communities, pages and moderation API contract

- Document: `docs/WP30_GROUPS_CHANNELS_COMMUNITIES_MODERATION_API_EXECUTION_CONTRACT.md`
- Defines distinct object types, capability-based roles, membership/invitation lifecycle, publication states, reports, staff moderation, appeals and API delivery order.
- Design-only; no group, member, content, moderation, source, schema, test or runtime changes.

## WP-31 — Media, notifications, devices and realtime API contract

- Document: `docs/WP31_MEDIA_UPLOAD_NOTIFICATION_DEVICE_AND_REALTIME_API_CONTRACT.md`
- Defines private media quarantine/grants/revocation, OS permission vs in-app preference vs server consent, device lifecycle, durable notification inbox, realtime/presence/call boundaries and provider gates.
- Design-only; no media upload, push token, notification, realtime connection, call, source, schema or provider changes.

## WP-32 — Commerce, Gold, marketplace, advertising and financial controls

- Document: `docs/WP32_COMMERCE_GOLD_MARKETPLACE_ADS_AND_FINANCIAL_CONTROL_CONTRACT.md`
- Defines canonical ledger decision, money/Gold/XP/score separation, idempotent order lifecycle, signed provider callbacks, refunds, marketplace, rewarded ads and finance controls.
- Checkout remains gated; no vendor or ledger owner is assumed.
- Design-only; no purchase, payment, balance, provider, source, schema or test changes.

## WP-33 — Games, progression, competition, question bank and rewards

- Document: `docs/WP33_GAMES_PROGRESS_COMPETITION_QUESTION_BANK_AND_REWARD_API_CONTRACT.md`
- Defines distinct score/progress/XP/Gold semantics, offline practice/checkpoints, server-authoritative competitive sessions, leaderboard privacy, question editorial/versioning and reward integration.
- Preserves Games navigation; no question or player data changed.
- Design-only; no source, game data, schema, reward, test, build or runtime changes.

## WP-34 — Visual design, motion, accessibility, RTL and page states

- Document: `docs/WP34_VISUAL_DESIGN_MOTION_ACCESSIBILITY_RTL_AND_PAGE_STATE_EXECUTION_CONTRACT.md`
- Defines brand/navigation invariants, red/white/gold design tokens, bounded particle motion, reduced-motion support, page-state coverage, Persian/RTL and accessibility evidence.
- Preserves six approved primary destinations, Messaging and YOU & ME placement, and exact creator-name spelling.
- Design-only; no source, assets, user settings, tests or build changes.

## WP-35 — Support, security, privacy and trust operations

- Document: `docs/WP35_SUPPORT_SECURITY_PRIVACY_AND_TRUST_OPERATIONS_EXECUTION_CONTRACT.md`
- Defines support lifecycle, secure recovery, staff RBAC/audit, moderation/appeals, privacy rights, retention, incident response and operational runbooks.
- Design-only; no tickets, reports, staff roles, user data, database, source, test or deployment changes.

## WP-36 — Final integration, dependencies, release evidence and handover

- Document: `docs/WP36_FINAL_INTEGRATION_DEPENDENCY_RELEASE_EVIDENCE_AND_HANDOVER_PLAN.md`
- Consolidates workstream dependency map A0–K, E0–E5 evidence levels, mandatory release gates, integration/change-control sequence, rollback criteria and handover package.
- Explicitly does not declare implementation or production readiness complete.
- Design-only; no source, schema, user data, provider, secret, workflow, build artifact, test, deployment or store submission.


### 8. Fresh source baseline and implementation queue — WP-37

- `docs/WP37_FRESH_SOURCE_BASELINE_SECURITY_FINDINGS_AND_SAFE_IMPLEMENTATION_QUEUE.md` records a fresh read-only snapshot of the app shell, API client, visual background, YOU & ME page, game source, PHP API, backend README, dependency manifest and build workflow.
- The latest static review reconfirms that the PHP bearer token is stored in SharedPreferences and restored locally without a server validation step inside `ApiService.restore`; secure-storage migration and authenticated bootstrap remain required before production use.
- The PHP API issues a seven-day HS256 JWT; the reviewed authentication path does not establish a per-device revocation registry. Client-side token deletion is not server-side revocation.
- YOU & ME profile/follow/story/live-preference state remains local in the inspected source; local drafts are not published social content.
- The messaging outbox has owner-scoped records and request guards, but the next implementation design must add an explicit session-generation fence and authenticated-bootstrap gate.
- The shared motion layer already respects the app motion toggle, system reduced-motion preference and ticker mode. A route-by-route overdraw review remains necessary before visual changes.
- WP-37 is static evidence and sequencing only. No source, dependency, backend, database, provider, test, build or deployment change is claimed.


### WP-38 — Unified final QA, defect register and single APK gate

- `docs/WP38_UNIFIED_FINAL_QA_DEFECT_REGISTER_AND_SINGLE_APK_BUILD_GATE.md` records the owner's requested conditional sequence: finish all remaining work, freeze a candidate, run one integrated QA campaign, consolidate every failure into one defect register, fix and retest, run final regression, then create one final APK from the approved commit.
- The QA plan covers static/dependency checks, authentication/session lifecycle, messaging/offline/media/social privacy, groups/moderation/support, Gold/payments/ads, games, UX/accessibility/device behavior, security/recovery and release operations.
- Defects use stable IDs, severity S0–S4, owners, fix commits, retest evidence and regression scope. S0/S1 cannot be waived for full release.
- The plan is conditional and does not lift the current hold. It does not authorize tests, analysis, runtime execution, database changes, provider configuration, workflow dispatch or APK builds.
- Current readiness remains NOT READY FOR FINAL QA because implementation and external-service prerequisites remain outstanding.
