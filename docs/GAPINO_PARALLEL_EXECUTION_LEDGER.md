# Gapino — Parallel Execution Ledger

**Branch:** `unified-repair/2026-12`  
**Parent workstream:** PR #10  
**Purpose:** Operational tracker for advancing all seven workstreams concurrently. This ledger supplements, and does not replace, the comprehensive engineering criteria in `GAPINO_UNIFIED_REPAIR_AND_COMPLETION.md`.

## Operating rule

Work on every independent branch-safe item in parallel. Do not serialize unrelated work behind one track. When an item depends on an unknown live schema, missing migration history, external provider, user decision, or production permission, continue its safe preparatory work and record the exact dependency. Never represent a proposal, source marker, or static review as a verified production fix.

### Status vocabulary

- **Implemented / unverified:** code or documentation exists on this branch; no authorized runtime verification has occurred.
- **Design / blocked:** the required contract or proposal is documented, but implementation depends on authoritative schema/provider/permission.
- **Review required:** source exists but correctness depends on full policy/schema or runtime evidence.
- **Not started:** no adequate implementation evidence has been established.
- **Verified:** only allowed with reproducible test evidence. No item in this ledger is currently promoted to Verified.

## Current release-critical operating snapshot — 2026-12-27

- **PR merge/release is on hold.** PR #8 and #9 are Draft/open/unmerged; PR #10 is Draft/open/unmerged, `mergeable=false`, and its branch comparison is diverged (264 commits ahead, 1 behind). No merge has been performed.
- **Group UI source status corrected:** `MessagesPage` has group listing, private group creation, and group-conversation opening. Public-group joining is delegated to the live RPC path. Invitations, member administration, leave/removal, moderation and runtime verification remain open.
- **Highest-impact blockers:** recover all 26 authoritative Supabase migration sources; restore the original Android/Gradle project and lockfile; resolve direct-message privacy/block enforcement server-side; implement encrypted durable offline outbox; finish auth/session recovery; verify wallet receipts/refunds; complete media reference/cleanup guards; complete moderation and legal/operations readiness.
- **Evidence boundary unchanged:** no tests, Flutter analysis, app execution, CI dispatch, APK/AAB build, live database mutation, function deployment, PR merge or store submission is claimed.

## Seven-track live ledger

| Track | Current evidence and status | Remaining work to advance | Dependency / release gate |
|---|---|---|---|
| 1. Founder identity and ownership | Owner-binding artifacts exist; lifecycle protection and complete Auth-to-owner binding are not proven. **Review required / P0** | Reconcile owner bootstrap, immutable owner UUID, Auth binding, privileged RPCs, recovery, audit trail, and negative authorization cases. | Complete ordered live migration history; inspect active `owner-bind` implementation and RPC; isolated security verification. |
| 2. Authentication and account security | Phone OTP client service exists. Supabase default session persistence remains SharedPreferences-backed; no secure-storage adapter or migration is implemented. **Implemented / unverified + P0 blocker** | Implement platform-backed session storage with compatibility-safe migration and rollback; verify provider, rate limits, OTP replay resistance, revocation, recovery, deletion, device/session controls. | Version-verified SDK storage contract; Android platform files; provider configuration; explicit test/build authorization. |
| 3. Database permissions and data security | Client service calls and proposal SQL exist, but repository does not contain a complete authoritative migration baseline. Live RLS/grants cannot be inferred from client code. **Blocked / P0** | Reconcile every table/view/RPC/trigger/default grant; verify RLS, function grants, fixed search_path, owner immutability, reporter identity, block enforcement, and Storage access. | Full ordered migration history and current schema snapshot. No schema-dependent migration may be applied before reconciliation. |
| 4. Messaging and social | Account-scoped read/write guards exist. Direct conversation creation remains multi-request; durable offline outbox/retry and stable idempotency are absent. **Partial / P1** | Move direct conversation creation to an authenticated transactional RPC; add durable account-scoped outbox, stable client IDs, server-side replay semantics, bounded retry/backoff, pagination/sync, delivery states, and blocked-user enforcement. | Message/membership schema, uniqueness constraints, RLS, and Realtime policies reconciled first. |
| 5. Wallet, Gold, store and rewards | Client RPC calls exist; each method generates a fresh request UUID, so a retry is not guaranteed to reuse the original intent. Ledger atomicity and payment verification are unproven. **Blocked / P0** | Persist pending operation intent and stable IDs; implement actor+operation+payload idempotency; atomically update ledger/balance; verify rewards/transfers/store fulfillment, refunds, webhook signatures and reconciliation. | Authoritative wallet migrations/RPC bodies, payment provider contract, isolated concurrency and replay verification. |
| 6. Media, profile, privacy and moderation | Avatar/chat upload paths have byte-snapshot and path validation. Orphan-cleanup Edge Function, SQL guard proposal and schedule template are branch-only. Four-bucket visibility helper gaps were observed in a prior read-only snapshot. Reporter UUID is currently included in client report payload. **Partial / P0–P1** | Replace direct report insert with server-derived reporter identity; reconcile all eight media reference tables and four bucket policies; close avatar/channel/group/page and post/channel-post visibility gaps; verify block-aware profile discovery, report moderation workflow, retention and deletion. | Full schema and policies; cleanup claim RPC migration; dry-run evidence; secret/cron setup. Never enable deletion flags before all gates pass. |
| 7. Performance, reliability, operations and release | A manual read-only audit workflow exists. Android Gradle files and lockfile were not found in the repository snapshot inspected. Backup, restore, monitoring, capacity and store-release evidence remain incomplete. **Blocked / P0–P1** | Establish reproducible Android platform inputs and dependency lock; add safe error telemetry, redaction, operational dashboards, backup/restore drills, capacity/load plan, incident response, privacy disclosures, signing and staged release/rollback. | Confirm actual repository platform structure; authorize dependency resolution, tests, builds and isolated operational drills. Production credentials remain outside source control. |

## Cross-track findings that must remain visible

1. **Legacy PHP/JWT versus Supabase:** two identity and data contracts exist. No production cutover until authority, migration, history reconciliation and rollback are explicit.
2. **Session storage:** the current dependency set does not include `flutter_secure_storage`; Supabase initialization does not configure a custom secure adapter. A migration must preserve valid existing sessions and must not silently log users out or copy secrets into logs.
3. **Reporter identity:** `submitReport` currently sends `reporter_id` from the client. A client-side UUID is not proof of identity. The durable correction requires a server-side insert/RPC that derives the actor from `auth.uid()`, plus grants/RLS that prevent spoofing. Do not guess the table constraints or apply an unreviewed migration.
4. **Message delivery:** generated `client_message_id` values are created inside each send invocation. They are not yet a durable retry key reused after a timeout/restart.
5. **Direct conversations:** conversation and membership rows are created in separate requests. Client compensation cannot guarantee atomicity.
6. **Wallet idempotency:** fresh request IDs per method invocation cannot identify a retry of the same purchase/reward/transfer intent.
7. **Media cleanup:** the cleanup function defaults to dry-run and refuses deletion without its claim RPC. Its SQL is a proposal, not an applied migration; cron extensions/schedule are not installed.
8. **Workflow boundary:** the new audit workflow is manual-only and read-only. It has not been dispatched. It is not a test/build/release pipeline.
9. **Evidence boundary:** no tests, Flutter analysis, app execution, CI dispatch, APK/AAB build, deployment, merge, or live Supabase mutation is represented as completed by this ledger.

## Parallel work queue — next branch-safe actions

These tasks can advance independently and should not wait for one another:

- **Identity/auth:** specify secure session adapter and migration state machine; inventory every auth/session call site and account-switch boundary.
- **Database:** produce a table/RPC/policy/grant inventory and migration reconciliation checklist; prepare—but do not apply—server-derived report identity contract.
- **Messaging:** specify transactional direct-conversation RPC and durable outbox record contract, including stable idempotency key and retry state transitions.
- **Wallet:** define canonical operation payload hashing and pending-intent lifecycle for purchase, reward, transfer and paid package; retain server authority.
- **Media/moderation:** reconcile all media references and visibility helpers; complete moderation state machine, reporter identity and retention contracts.
- **Reliability/release:** inventory Android platform files, build inputs, privacy disclosures, backup/restore and observability gaps without running a build.
- **Integration:** maintain a dependency graph, cross-track acceptance criteria and evidence links; ensure each change remains on the unified repair branch until separately reviewed.

## Explicit execution boundaries

Branch-only source and documentation work is permitted. The following actions remain prohibited until the user grants explicit, specific authorization: running tests, Flutter/Dart analysis, executing the app, dispatching CI/workflows, building APK/AAB, applying SQL or changing live Supabase/Auth/Storage configuration, deploying Edge Functions, changing production secrets/schedules, merging PRs, or publishing releases.

## Completion rule

A track is not complete because its document exists. Each acceptance item must link to the source change, authoritative schema/policy, test evidence, environment and result. A cross-track dependency remains open until both sides are reconciled. The release remains **BLOCKED** while any P0 gate lacks evidence.


## Latest branch-only progress — 2026-12-27

- Expanded `scripts/gapino_unified_audit.py` from 14 to 21 static checks across the seven tracks plus privacy governance.
- Added explicit checks for privacy export/account deletion, moderation operations, observability/incident response, backup/restore evidence, accessibility/reduced motion, Android signing posture and dependency reproducibility.
- Corrected the migration-baseline classification: the mere presence of SQL files now yields `REVIEW`, never `PASS`, because static file presence cannot establish complete ordered history or equivalence with the live project.
- The scanner remains read-only with respect to project services and does not connect to Supabase or execute SQL. It writes local report artifacts only when deliberately run.
- **The scanner has not been run**, and no tests, analysis, app execution, CI dispatch, build, deployment, merge or live database change was performed.


### Report identity contract — 2026-12-27

- Added [PR10 report identity and moderation contract](PR10_REPORT_IDENTITY_AND_MODERATION_CONTRACT.md) after confirming the current Flutter report insert sends `reporter_id` from the client.
- The contract requires the server to derive reporter identity from `auth.uid()`, validates targets/rate limits server-side, separates user submission from staff moderation, and defines abuse/privacy acceptance evidence.
- This is a design contract only. The repository branch has no authoritative ordered `supabase/migrations` baseline; exact report schema, RLS, grants, target key types, and moderation roles remain unresolved. No guessed RPC was wired into the client and no live schema was changed.
- Track 6 remains **Partial / P0–P1**; report identity remains an open P0 release gate until schema reconciliation, implementation, and isolated verification.


### Wallet client retry-key handoff — 2026-12-27

- `SupabaseWalletService` now accepts an optional caller-supplied UUID idempotency key for store purchases, reward claims, and transfers; supplied keys are validated and forwarded unchanged. Existing callers remain source-compatible and retain random-per-call behavior unless they provide a key.
- The Gold Store page now retains a pending purchase key in memory, scoped to the current authenticated user and item, and reuses it after an ambiguous failure while the page remains alive. It clears the key only after the RPC returns success.
- Added [wallet client idempotency handoff](PR10_WALLET_CLIENT_IDEMPOTENCY_HANDOFF.md) documenting the scope and limits.
- This is not durable across app/page restarts and does not prove server RPC replay safety. Server idempotency, ledger atomicity, uniqueness scope, and payload conflict handling remain blocked on authoritative migration/RPC reconciliation. No SQL or live wallet data/configuration changed; no tests/analyze/build/workflow were run.


### Messaging client retry-key handoff — 2026-12-27

- `sendTextMessage` now accepts a validated caller-supplied `clientMessageId`; the service exposes a key generator and persists the resolved key in the existing `messages.client_message_id` field.
- The message composer retains a pending key in memory for the exact conversation + trimmed text, reuses it after an ambiguous failure, and clears it after success. It also clears the composer only when the submitted text is still present, preserving any newer draft typed during the request.
- Added [messaging client retry-key handoff](PR10_MESSAGING_CLIENT_RETRY_KEY_HANDOFF.md).
- This is not a durable offline outbox and does not establish server deduplication. Unique constraints, replay semantics, RLS and full migration history remain unresolved. Image sending is not covered. No live DB changes or runtime verification were performed.


### Messaging source correction — 2026-12-27
- Full read-back found a malformed duplicated fragment in the previous `sendTextMessage` method despite the earlier retry-key handoff note.
- Replaced the complete method tail on the unified branch; the validated resolved key is now the value sent as `client_message_id`.
- Read the updated file back from GitHub and confirmed the method closes cleanly in the fetched source text.
- This is not a syntax/test pass. No tests, Flutter analysis, app execution, CI, build, schema change, or live Supabase action was performed. Server-side uniqueness and replay semantics remain unverified.


- Added a best-effort pre-insert lookup for text-message retries, scoped to conversation + authenticated sender + client key; matching payload returns the existing row and mismatched payload is rejected.
- This is sequential retry recovery only. Concurrent insert races still require a verified database uniqueness constraint and server-side idempotency contract; no such guarantee is claimed.
- Updated source was fetched back from GitHub and inspected textually. No tests, analysis, runtime, CI, build, or live database operation was performed.


### Wallet service source integrity correction — 2026-12-27
- Full-file inspection found malformed/duplicated fragments left by earlier wallet retry-key edits.
- Replaced the complete method tail. Exactly one request-ID resolver and one each of purchase, reward-claim, and transfer methods remain; all three pass the resolved request ID to their RPC parameter.
- Fetched the updated source back from GitHub and inspected the method counts, RPC argument usage, and final file ending.
- Gold Store purchase still passes its retained per-account/item key. Reward and transfer call sites have not been integrated with retained keys.
- No tests, Flutter analysis, app execution, CI, build, RPC call, or live Supabase operation was performed. Server-side idempotency and wallet transaction safety remain release blockers.


### Static audit expansion — wallet retry-key handoff — 2026-12-27
- Added a static audit finding that checks for exactly one purchase, reward-claim, and transfer method; checks forwarding of the resolved request ID to wallet RPC calls; and checks the Gold Store's retained purchase-key handoff.
- The finding remains REVIEW even when markers are present because static source inspection cannot establish server-side uniqueness, atomic replay, or live RPC behavior.
- The scanner was fetched back and its new patterns inspected. It was **not run**, consistent with the no-execution restriction.


### Static audit coverage — wallet retry-key handoff — 2026-12-27
- Expanded the read-only scanner to inspect the wallet purchase, reward, and transfer method signatures, the three RPC request-key handoffs, and the Gold Store retained purchase key.
- Static marker presence is REVIEW evidence only; it cannot prove server-side atomic replay or live schema correctness. The scanner remains unexecuted under the current restriction.


### Offline messaging and direct-chat transaction contract — 2026-12-27
- Added `docs/PR10_OFFLINE_OUTBOX_AND_TRANSACTIONAL_CHAT_CONTRACT.md` based on current service/UI inspection.
- Records that text retry keys are memory-only at the chat page, image send currently creates its key inside the service and uploads separately, and direct conversation creation is a two-request sequence.
- Defines encrypted account-scoped outbox requirements, stable idempotency, retry state machine, image upload recovery, and a single transactional server operation for direct conversations.
- Design only. No local persistence dependency, SQL/RPC, source behavior, or live database was changed. No tests, analysis, runtime, CI, or build was performed.


### Offline messaging contract reference
- Detailed implementation requirements: [PR10 offline outbox and transactional chat contract](PR10_OFFLINE_OUTBOX_AND_TRANSACTIONAL_CHAT_CONTRACT.md).
- Current branch remains blocked on durable encrypted outbox persistence, image-send idempotency, and atomic direct-conversation creation.


### Secure-session migration preparation — 2026-12-27
- Added [PR10 secure session migration state machine](PR10_SECURE_SESSION_MIGRATION_STATE_MACHINE.md), defining safe migration phases, recovery, logout/account-switch behavior, backup considerations and acceptance cases.
- Strengthened the static audit to require dependency + custom adapter + lockfile + migration phase markers + Android platform directory before treating secure-session readiness as REVIEW. Missing prerequisites keep it BLOCKED.
- Current branch still lacks the secure-storage dependency, lockfile, custom adapter and Android platform directory. No source adapter or dependency was added because the exact legacy storage key/serializer and platform baseline cannot be established.
- No test, Flutter analysis, app execution, CI dispatch, build, live Supabase operation, deployment, merge or release was performed.


### Canonical owner lifecycle and recovery — 2026-12-27
- Added [PR10_OWNER_RECOVERY_AND_PRIVILEGE_BOUNDARY.md](PR10_OWNER_RECOVERY_AND_PRIVILEGE_BOUNDARY.md), separating Auth principal, canonical owner binding and founder presentation, with new-device, account-switch and two-person break-glass recovery controls.
- Source review confirmed the branch migration `202612270002_protect_owner_identity.sql` guards only UPDATE changes to `owner_uuid` and `owner_name`. It is not complete row lifecycle protection and remains unapplied.
- The deployed `owner-bind` Edge Function source was not found at the expected repository path; no assumptions were made about its implementation.
- Static owner audit now requires markers for INSERT, UPDATE, DELETE, TRUNCATE privilege review, `auth.uid()` binding, owner-check helper and audit path. It cannot prove live enforcement and never reports production verification.
- No live owner/Auth data, Edge Function, secret, policy, trigger, migration, test, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


### Moderation roles and report-case security — 2026-12-27
- Added [PR10_MODERATION_ROLES_AND_CASE_AUDIT_CONTRACT.md](PR10_MODERATION_ROLES_AND_CASE_AUDIT_CONTRACT.md), defining proposed capability boundaries, case workflow, conflicts of interest, append-only audit and schema/RLS prerequisites.
- Reconfirmed `SupabaseAccountService.submitReport` sends `reporter_id` from the client session UUID. No guessed RPC was wired because the exact deployed reports schema, target keys, grants/RLS and moderation role model are not established in the repository.
- Repository search did not surface a staff-role model, moderation review RPC, case audit schema or staff authorization helper; this is not proof of live absence.
- Static audit adds a moderation-role/case-audit gate and client-role-claim detection. It is not executed and cannot prove live authorization.
- No live data, policies, roles, functions, secrets, tests, app execution, CI dispatch, build, deployment or merge was performed.


### Notification privacy and account isolation — 2026-12-27
- Added `docs/PR10_NOTIFICATION_PRIVACY_AND_ACCOUNT_BOUNDARY.md`, covering recipient-only reads, account-switch invalidation, update restrictions, payload minimization, per-account preferences, device token lifecycle and acceptance scenarios.
- Source review: notification service uses explicit selected columns and `user_id = ownerId`; mark-read filters by both notification ID and owner ID. `NotificationsPage` has no direct Auth listener to invalidate an already loaded Future after a later account switch.
- Settings notification/sound toggles use device-wide SharedPreferences; they do not prove server-side opt-out or account-level preference enforcement.
- Push-token bind/revoke, delivery idempotency, payload minimization, and live RLS/grants remain unverified. Static audit checks were added but not executed.
- No live data, policies, push tokens, provider settings, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


### Profile privacy, blocking and private access — 2026-12-27
- Added `docs/PR10_PROFILE_PRIVACY_BLOCKING_AND_PRIVATE_ACCESS.md` with public/private profile projections, block semantics, private conversation/message authorization, account-switch cache invalidation and acceptance scenarios.
- Source review confirms own-profile read/update filters by owner UUID; username lookup requires public and discoverable flags; direct-chat creation checks blocks in both directions.
- The block check and conversation/membership inserts are separate requests, not one atomic server transaction. Client query filters do not prove RLS or Realtime authorization.
- No authoritative Supabase migrations directory is present in this branch snapshot; deployed policies/grants remain unverified. Scanner gate strengthened but not run.
- No live data, policies, grants, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


### Group/channel membership and publishing security — 2026-12-27
- Added `docs/PR10_GROUP_CHANNEL_MEMBERSHIP_AND_PUBLISHING_SECURITY.md` defining group visibility, membership/invitation state, channel posting roles, moderation, atomic operations, media/Realtime enforcement and acceptance scenarios.
- Repository audit found no dedicated Supabase group/channel services, no current UI call sites, and no indexed matches for `group_members`, `channel_members`, `groups`, `channels` or `channel_posts`. No authoritative `supabase/migrations` directory is present in this branch snapshot.
- This means the branch does not evidence an integrated Supabase group/channel implementation; it does not prove that legacy PHP or deployed objects do not exist.
- Added static audit gate for group/channel services, integration markers, SQL RLS and transactional RPC markers. Not run.
- No live data, policies, grants, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


### Feed, media, comments and reactions security — 2026-12-27
- Added `docs/PR10_FEED_MEDIA_COMMENTS_AND_REACTIONS_SECURITY.md` with parent-inherited visibility, post/channel-post publishing, story expiry/audience, comment authorization, idempotent reactions, media/Storage, Realtime and account-switch requirements.
- Repository searches found no feed/story/comment/reaction client call sites or dedicated services. Current media service covers avatar and chat-image flows only.
- Existing unapplied media SQL proposal maps post-media to `posts`/`channel_posts` and story-media to `stories`; it adds parent media-path guards and proposed avatar/post visibility helper changes, but has no comments/reactions policy and does not prove live enforcement.
- Added static audit gate for feed/story services, client call markers, post/channel-post media visibility, story media audience helper and comment/reaction SQL markers. Scanner not run.
- No live data, policies, Storage configuration, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


### Discovery, search, follow and recommendations — 2026-12-27
- Added `docs/PR10_DISCOVERY_SEARCH_FOLLOW_AND_RECOMMENDATIONS_SECURITY.md` defining privacy-aware search projections, discoverability, follow request/approval states, follower-list privacy, safe recommendation signals, block serialization, cache invalidation and acceptance scenarios.
- Confirmed branch behavior: own-profile privacy settings exist; public username lookup requires public visibility and `discoverable_by_username` and returns a limited projection for direct-chat initiation.
- No dedicated discovery/follow services or UI call sites were found. Complete deployed follow schema, RLS, indexes, RPCs and recommendation jobs are not represented in authoritative migrations in this branch snapshot.
- Added static audit gate for discovery/follow services, client integration, follow RLS and transactional RPC markers. Scanner not run.
- No live data, policies, ranking jobs, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


### Account lifecycle, deletion and data rights — 2026-12-27
- Added `docs/PR10_ACCOUNT_LIFECYCLE_DELETION_AND_DATA_RIGHTS.md` covering lifecycle states, session revocation, deletion orchestration, data inventory, export access, retention exceptions, secure-session migration dependency and acceptance scenarios.
- Source review: `SupabaseAuthService` exposes ordinary sign-out; reviewed auth/account services do not evidence account deletion, deactivation, data export or global session revocation. Bootstrap still has no app-defined secure LocalStorage adapter.
- Added static audit gate for deletion/export/revoke service markers, server deletion RPC marker and lifecycle contract. Regex was fetched back and corrected. Scanner not run.
- No live Auth accounts, user data, provider settings, database schema, Storage objects, backups, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge were changed or performed.


### Real-money payments, receipts, refunds and reconciliation — 2026-12-27
- Added `docs/PR10_REAL_MONEY_PAYMENTS_RECEIPTS_REFUNDS_AND_RECONCILIATION.md` covering local score vs Gold vs real-money separation, server-owned order states, provider receipt/webhook verification, unique transaction binding, atomic ledger credit, subscriptions, refunds/chargebacks, reconciliation and acceptance scenarios.
- Source review: wallet service reads `coin_packages` display values (`price_irr`) and reads a subscription row; UI displays subscription status. No `activeCoinPackages()` call site was found in reviewed `main.dart`; no checkout, receipt verifier, webhook, restore, refund handler or reconciliation worker was evidenced in the inspected branch.
- Gold Store's internal item purchase uses a page-memory request key; the service forwards optional request IDs for purchase/reward/transfer, but reward/transfer callers need explicit keys and server idempotency remains unverified.
- Strengthened audit gates for durable owner-scoped wallet intent, provider receipt verification, unique payment schema, refund events and reconciliation. Regex/newline escaping was corrected and fetched back. Scanner not run.
- No provider configuration, checkout, live transaction, wallet balance, ledger row, database schema, test, Flutter analysis, app execution, CI dispatch, build, deployment or merge was changed or performed.

- Follow-up audit hardening: payment source scanning now covers both `supabase/functions` and legacy `backend` PHP/JS/TS sources, and receipt verification requires both provider verification and signed-event markers plus migration-backed order/transaction/refund schema markers. Fetch-back confirmed the source text. No scanner execution.


### Store ownership, entitlements and inventory — 2026-12-27
- Added `docs/PR10_STORE_OWNERSHIP_ENTITLEMENTS_AND_INVENTORY_SECURITY.md` defining permanent, consumable, timed, cosmetic and transferable SKU semantics; atomic debit+purchase+grant; idempotency; owner-scoped inventory reads; use/equip/consume; refund/revocation; abuse/concurrency controls and acceptance scenarios.
- Source review: active catalog and `purchase_store_item` client call exist. No dedicated inventory/entitlement service or inventory UI callsite found in inspected branch. Store page ignores returned RPC map and shows success when RPC returns without throwing; server failure semantics remain unknown.
- Added `store-ownership-and-inventory` static audit gate. Corrected regex escaping and fetched back. Scanner not run.
- No schema, ownership row, item grant, purchase, wallet balance, tests, Flutter analysis, app execution, CI dispatch, build, deployment, live Supabase change or merge.


### Reward claims and Gold transfers — 2026-12-27
- Added `docs/PR10_REWARD_CLAIMS_AND_GOLD_TRANSFERS_SECURITY.md` covering campaign eligibility, atomic reward claim+grant, one-time limits, sender/recipient authorization, paired debit-credit ledger entries, durable request IDs, privacy, abuse controls, reversals and acceptance scenarios.
- Source review: service wrappers exist for `claim_reward` and `transfer_wallet_coins`; no call sites/UI integration found in reviewed Dart files. Service generates a new request UUID when caller omits one; no durable request persistence evidenced. Repository SQL search found no RPC/schema definitions in branch snapshot.
- Added `reward-claim-security` and `gold-transfer-security` audit gates; regex escaping corrected and fetch-back inspected. Scanner not run.
- No balances, claims, transfers, SQL, policies, tests, Flutter analysis, app execution, CI dispatch, build, deployment, live Supabase change or merge.


### Anti-abuse and account integrity — 2026-12-27
- Added `docs/PR10_ANTI_ABUSE_ACCOUNT_INTEGRITY_AND_APPEALS.md`: OTP throttling, multi-account/reward abuse, messaging spam, report brigading, privacy-minimized risk signals, proportionate restrictions, appeals, younger-user safeguards and incident response.
- Source review: phone OTP methods exist; report submission currently performs direct client table insert including client-supplied `reporter_id`. Existing report contract already specifies server-derived identity and server-side rate/duplicate controls. Production controls remain unverified.
- Added `anti-abuse-account-integrity-and-appeals` audit gate and corrected regex escaping; fetched back source. Scanner not run.
- No account, OTP setting, moderation record, report, wallet, SQL, RLS, tests, Flutter analysis, app execution, CI dispatch, build, deployment, live Supabase change or merge.


### Real-money payment provider and client integration — 2026-12-27
- Added `docs/PR10_PAYMENT_PROVIDER_DECISION_AND_INTEGRATION_GATES.md` covering distribution-channel policy, provider selection evidence, catalog/order/checkout/receipt handoff, server verification, restore/recovery, refunds, subscriptions, reconciliation, privacy and operations.
- Rechecked source: `activeCoinPackages()` is not called in reviewed `main.dart`; `myGoldSubscription()` is used only to display subscription status; no payment SDK marker in `pubspec.yaml`; no checkout/order/receipt/restore client flow or payment webhook/server path found in inspected branch snapshot.
- Added `payment-client-checkout-and-restore` static audit gate. Scanner not run; source fetch-back only.
- No provider chosen, credentials, payment orders, Gold/subscription changes, live SQL/RLS/Auth changes, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge.


## Messaging track — follow-on source review (2026-12-27)

**Status: design/blocked; source reviewed, no runtime verification.**

- Text retry IDs exist only in the live Messages page map keyed by conversation and body; they are not durable and identical intentional messages can collide at the UI-key layer.
- Image upload is initiated by the page, while the message idempotency key is generated later inside the service. There is no single caller-retained operation identity spanning upload and insert.
- Text preflight lookup is best-effort; the repository snapshot does not prove a server unique constraint or atomic same-payload replay. Concurrent duplicate sends remain a database/RPC gate.
- Direct conversation still creates the conversation and memberships in separate requests. Client cleanup is compensating best-effort only.
- Account-switch UI invalidation exists, but it does not provide durable outbox isolation or server cancellation.

**Next branch-safe work:** maintain the operation-identity and reconciliation contract, add static audit gates for image operation identity and replay payload binding, and reconcile source references across the unified criteria. Do not add a plaintext SharedPreferences queue or choose an encrypted database until the exact Flutter lockfile/platform baseline is restored.

**Blocked dependencies:** full ordered deployed migrations/schema/RLS/grants; encrypted local database and secure-key lifecycle decision; stable server idempotency RPC/constraints; authorized isolated acceptance tests. No scanner, tests, Flutter analysis, CI, build or live Supabase operation was run.


### Durable message outbox state-machine contract — 2026-12-27
- Added `docs/PR10_DURABLE_MESSAGE_OUTBOX_STATE_MACHINE.md` defining durable per-owner operation identity, state transitions (`queued`, `uploading_media`, `outcome_unknown`, `accepted`, `retry_wait`, `needs_auth`, `blocked`), bounded retry, payload binding, image upload reconciliation, privacy, and required acceptance scenarios.
- Contract explicitly forbids deleting uploaded media after an ambiguous insert exception and requires a server-side reference-aware cleanup claim.
- This is a design artifact only. No package selected, dependency added, client outbox implemented, RPC/migration changed, or runtime behavior verified.
- Existing source still generates image storage paths from timestamps and image message IDs after upload; caller-retained operation identity remains a blocker. Text retry identity remains in-memory only.
- No scanner, tests, Flutter analysis, CI, build, deployment, live Supabase operation or merge performed.


### Encrypted local storage and key lifecycle decision gate — 2026-12-27
- Added `docs/ADR_DURABLE_LOCAL_STORAGE_AND_KEY_LIFECYCLE.md` defining the proposed encrypted-database architecture, Android Keystore-protected key lifecycle, account isolation, backup exclusions, fail-closed key-loss behavior, package-selection criteria, and acceptance gates.
- Re-fetched `pubspec.yaml`: current declared dependencies do not include an encrypted database or secure-key package. `pubspec.lock`, Android Gradle files, and the `android/` directory are absent from this branch snapshot.
- Package/version selection is intentionally deferred until the actual Flutter/Dart/Android baseline is restored; no dependency or platform file was changed.
- No scanner, tests, Flutter analysis, CI, build, deployment, live Supabase operation, or merge performed.


### Legacy source archive inspection — 2026-12-27
- Inspected the ZIP central directory of `Gapino_v0.9_OfflineQueue_Source.zip` from this branch without extracting or executing any project code. Git blob SHA: `83d23253ba85243ff06e308c9c35bc56f80a7879`; archive size: 960,593 bytes; 26 entries.
- The archive contains an older Flutter source snapshot (`lib/main.dart`, `lib/api_service.dart`, `pubspec.yaml`), assets, a separate PHP backend and SQL schema, and legacy workflow files.
- The archive does **not** contain `pubspec.lock`, an `android/` directory, Gradle wrapper/configuration, or any encrypted local-storage implementation. It therefore cannot restore the missing exact Flutter/Android dependency baseline needed to select and pin a secure outbox implementation.
- The PHP backend and its schema remain a separate legacy backend contract; they are not evidence of the current Supabase migration history or RPC semantics. Do not transplant archive files over the current branch without a source-level reconciliation.
- Inspection was metadata-only; no archive code was extracted, executed, built, or tested. No repository runtime, CI, live Supabase, or merge operation was performed.


### Verified dependency compatibility matrix — 2026-12-27
- Added `docs/PR10_DEPENDENCY_VERSION_COMPATIBILITY_MATRIX.md` based on current branch `pubspec.yaml` and current Flutter/Dart/pub.dev release evidence.
- The matrix records candidate stable versions for Flutter/Dart, Supabase Flutter, image_picker, shared_preferences, http, secure storage, and optional Firebase packages; it explicitly defers AGP/Gradle/Kotlin/JDK/Android SDK pinning because the branch has no `android/` project or wrapper.
- Corrected an earlier unsupported patch-level assertion: official evidence reviewed confirms Flutter 3.50 paired with Dart 3.14, but does not establish Flutter 3.50.4. No such patch is approved.
- The matrix prohibits using shared_preferences for durable outbox or financial idempotency state and flags the breaking Firebase Messaging v17 registration migration.
- Documentation-only. No pubspec, lockfile, Android files, dependency resolution, tests, CI, build, live backend, or merge changes.


### Auth/media callsite review — 2026-12-27
- Added `docs/PR10_AUTH_MEDIA_AND_SDK_UPGRADE_READINESS.md` after fetching current branch versions of the auth, account, media, bootstrap and main application source files.
- Findings: `image_picker 1.2.4` requires Flutter 3.41/Dart 3.11 and the app currently has no `retrieveLostData()` startup recovery; phone OTP client service has no cooldown (server-side rate limiting must be authoritative); report insert sends a client-supplied reporter_id that must be bound to auth.uid() by RLS/server logic; profile provisioning depends on authoritative RLS/schema.
- Avatar update immediately attempts to delete a newly uploaded object when profile metadata update throws. Because the database result may be ambiguous, this can delete media after a committed reference; retain and reconcile ambiguous objects, then use reference-aware cleanup claims.
- Chat image upload still lacks caller-supplied stable operation identity and durable picker recovery. Supabase Flutter 2.18.5 includes a realtime reconnect-on-pause fix; upgrade must preserve auth stream and realtime lifecycle behavior.
- Corrected compatibility notes: image_picker 1.2.4 requires Flutter 3.41/Dart 3.11; flutter_secure_storage 11.x requires Android API 24 and has a significant cipher migration gate. No package or app source changes were made.
- Source-only review and documentation. No tests, dependency resolution, Flutter analysis, CI, build, live backend or merge.


### Ambiguous media-write safety correction — 2026-12-27
- In `lib/services/supabase_account_service.dart`, removed immediate avatar-object deletion from the catch path after a profile metadata update throws. The DB update can have committed despite a lost response; retain the object until reference-aware reconciliation.
- In `lib/services/supabase_messaging_service.dart`, removed immediate chat-image deletion from the catch path after message insert throws for the same ambiguous-commit reason.
- Commits: `e8de62aeb578d22e8a8e00ea1e6016ca84f0da2c` and `a82e58c048867ca27db2f19894d23fe87c661358`. Both files were fetched back and the exact replacement snippets verified.
- These are branch-only safety corrections; no tests, Flutter analysis, CI, build, live backend or merge were performed. Runtime behavior remains unverified.

### Wallet UI call-site and purchase-result review — 2026-12-27

- Re-read the wallet service and full relevant Gold/store sections of `lib/main.dart`. The store page is the only located UI caller of `purchaseStoreItem`; no caller for `claimReward` or `transferCoins` was found in the inspected UI.
- Store purchase request IDs are retained only in page memory. The purchase page discards the RPC result map and reports success on a non-throwing return, without verifying a canonical entitlement/ownership record. This is not proof of item delivery.
- Reward and transfer RPC wrappers are not user-facing features in the inspected UI. Their retry IDs and immutable payloads are not durably persisted by any located caller.
- No complete current wallet migration chain or SQL definitions for the three wallet RPCs are present in the checked repository tree. Wallet RLS, ledger atomicity, payload-bound idempotency, purchase entitlements, reward eligibility and paired transfer ledger semantics remain blocked on authoritative schema/RPC evidence.
- Track 5 remains **Blocked / P0**. Do not enable reward/transfer UI, real-money credit, or claim successful item delivery until server contracts, result shapes, durable pending-operation storage, and isolated acceptance evidence are established.
- Source and repository-tree review only. No RPC, live database, tests, analyzer, app, CI, build, deployment, or merge was performed.

### Store ownership and entitlement verification — 2026-12-27

- Re-read `GoldStorePage`, `SupabaseWalletService`, the store-ownership security contract, and tracked SQL. The UI loads active catalog items only; it does not read current-user inventory/entitlements or purchase history.
- The purchase handler discards the RPC result map and treats a non-throwing return as a successful request, then clears its page-memory request key. It does not independently confirm the canonical purchase/grant or read back an owned entitlement.
- No owner-scoped inventory/entitlement query method exists in the checked wallet service. The legacy schema does not define the current wallet/store/purchase/inventory model, and the two other tracked SQL migrations do not supply those objects or purchase RPC definitions.
- Store ownership, purchase-result semantics, inventory RLS and source-grant uniqueness remain **Blocked / P0**. Safer first-release choice, if digital items are not essential, is to disable/hide purchases until authoritative ownership can be proven.
- Documentation updated and read back successfully in commit `e16ae73c263b4dfc1c3a6cb547360b943c8f6004`. No live database/RPC inspection, SQL, app execution, tests, analyzer, CI, build, deployment or merge was performed.

### Reporting, blocking and moderation UI reconciliation — 2026-12-27

- The account service exposes a direct `reports` insert with client-supplied `reporter_id`; the full inspected main UI contains no located report-submission action/call site. No block/unblock service methods, moderator case workflow, appeals or support action call sites were found in the inspected source.
- Repository contracts describe required report intake, staff roles, case audit and appeals, but these are not implementation evidence. The only tracked Edge Function is media cleanup; no moderation function or authoritative ordered Supabase migration chain was found in the branch tree.
- Reporting, blocking and moderation remain **Blocked / P0** as user-facing/security capabilities. Do not list these as available until the report UI and server-derived actor intake, block transaction enforcement, staff-only case workflow, appeals, immutable audit and RLS/grants are implemented and verified.
- Source and repository-tree review only. No live reports/RLS/roles/staff accounts, tests, analyzer, app execution, CI, build, deployment or merge was performed. Supporting contract updated in commit `32a1a71bcdc2d0e76d3992c773807edd9f845a4d`.

### Profile privacy, blocking and private messaging cross-check — 2026-12-27

- Username lookup uses a limited public projection and client filters for public + discoverable profiles; profile editor exposes public/private controls. These are source-level behaviors, not proof of deployed RLS or database constraints.
- Direct conversation creation remains a multi-request sequence (target profile read → two-way block read → conversation insert → membership insert). A concurrent block/privacy change can race the sequence; best-effort client cleanup is not transaction atomicity. A single authenticated transactional RPC is required after schema reconciliation.
- Messages are filtered by conversation ID in the client and the conversation list by membership; server-side message/conversation/Realtime/Storage RLS remains unverified. The messaging page does guard account changes by capturing the owner, listening to Auth state and replacing its UI with an account-changed notice.
- Blocking UI and block/unblock service methods were not found. Text retry keys are page-memory only; image send creates a new key internally per invocation. Privacy/block enforcement and messaging atomicity remain **Review required / P0–P1** pending authoritative schema/RLS and server transaction evidence.
- Contract updated and read back in commit `4d6195e5e693513a9707b4b91f7dc1f09354e3a6`. No live data/policies, SQL, RPC, tests, analyzer, app execution, CI, build, deployment or merge was performed.

### Owner, authentication and media source reconciliation — 2026-12-27

- Added `docs/PR10_OWNER_AUTH_AND_MEDIA_SOURCE_RECONCILIATION.md` after reading the current owner immutability migration, Auth service/bootstrap, package manifest, owner recovery contract, secure-session migration contract, account lifecycle contract and media service.
- Owner migration currently blocks UPDATE changes to `private.app_owner.owner_uuid` and `owner_name` only. It does not by itself establish singleton ownership, prevent INSERT/DELETE/TRUNCATE/recreate, prove Auth binding to `auth.uid()`, or prove every privileged RPC/Edge Function and grants/RLS are protected. Migration remains branch-only and unapplied.
- Owner recovery/break-glass remains design-only. Owner security is **Review required / P0**, not signed off as sufficient.
- Auth service contains email/phone OTP request and verification plus guarded profile provisioning cleanup. Bootstrap does not configure a custom secure session adapter; package manifest has no `flutter_secure_storage` and no lockfile is present. Android platform metadata is absent in this tree snapshot. Do not blindly swap session storage or risk invalidating existing sessions.
- No resend/cooldown, recovery/change-contact, account deletion/export or revoke-all-sessions method is evidenced in reviewed Auth/account services. External provider capabilities remain unknown.
- Media service validates image signatures, byte sizes, path shapes and selected account boundaries; signed URL TTL is clamped. These client checks do not prove deployed Storage RLS. Chat object reads must be authorized by conversation-membership policies; all bucket policies and cleanup/reference rules remain unverified.
- Media remains **Review required / P0–P1** pending live bucket policies, ownership/membership authorization and reference-aware cleanup evidence.
- This is branch-source/documentation work only. No live Auth/DB/Storage state, provider setting, dependency, Android platform file, tests, analyzer, app execution, CI, build, deployment or merge was changed or performed.

### Release documentation and public-claim alignment — 2026-12-27

- Consolidated the seven-track status in `docs/RELEASE_READINESS.md` for the unified repair branch, explicitly distinguishing historical release-branch notes from current PR10 evidence.
- Updated `README.md` to state clearly that Gapino is not yet production/store-ready; OTP source does not prove provider delivery; reliable offline messaging, push, block/report enforcement and paid fulfillment are not certified; and the current manual workflow is internal debug-signed only.
- Corrected public build/release wording so an internal debug-signed APK is not represented as a Bazaar/Myket submission artifact.
- Documentation-only branch changes. No tests, Flutter analysis, app execution, CI dispatch, build, live backend change, deployment, store upload, merge or release was performed.

### Live Supabase owner and migration reconciliation — 2026-12-27

- Read-only live migration registry contains 26 recorded migrations; the repository still lacks the corresponding complete ordered `supabase/migrations/` chain. Reconcile this drift before any schema changes.
- Live `private.app_owner`: RLS enabled, no policies, no direct anon/authenticated table CRUD privileges, exactly one canonical singleton row with a non-null Auth binding. Constraints enforce singleton primary key/check, unique owner UUID and Auth UUID, Auth FK with ON DELETE RESTRICT, and fixed owner name.
- No non-internal trigger is currently attached to live `private.app_owner`; the branch-only owner UUID/name UPDATE trigger is not deployed.
- Live owner binding functions derive caller from `auth.uid()`, require verified primary-email match, and are not executable by anon/PUBLIC. The internal SECURITY DEFINER function uses a fixed search path; the public wrapper is SECURITY INVOKER. The active `owner-bind` Edge Function has JWT verification enabled and forwards the caller bearer token, using a publishable/anon key rather than service-role credentials. Wildcard CORS is a hardening item, not an authorization control.
- Owner ordinary-client protections now have meaningful live evidence. Full lifecycle immutability, break-glass recovery and Git/live migration reconciliation remain open; do not mark owner track fully release-verified.
- Live `private.gold_plan_price_history` has RLS disabled and no policies, but catalog checks found no direct anon/authenticated CRUD privileges and no anon schema USAGE. Direct client exposure is not established; keep the critical RLS advisory as defense-in-depth/schema hygiene, not as a confirmed public leak.
- Supabase also reports leaked-password protection disabled. The current reviewed client uses OTP rather than password sign-in; enable/verify if password auth is used or planned. OTP provider/rate limits remain separate.
- Read-only queries and function retrieval only. No live object or setting was changed.

### Database linter and privilege cross-check — 2026-12-27

- Supabase linter identifies four RLS-enabled/no-policy tables: `private.app_owner`, `public.discount_campaigns`, `public.discount_codes`, and `public.discount_redemptions`.
- Separate read-only catalog checks show no direct anon/authenticated table CRUD grants on those four tables. Do not add broad RLS policies simply to silence the linter; first confirm whether intended access is through narrow privileged RPCs only.
- Performance linter reports 53 unused indexes. No index is approved for removal from this signal alone; review representative query plans, FK support, workload and write cost first.
- The table inventory flags RLS-disabled `private.gold_plan_price_history`, but direct anon/authenticated CRUD privileges are absent in the inspected catalog state. Treat as defense-in-depth/schema hygiene until full grants/API exposure is reconciled, not as confirmed public access.

### Live migration, RPC and policy reconciliation — 2026-12-27

- Recorded all 26 live migration registry version/name pairs in `docs/PR10_LIVE_MIGRATION_RPC_AND_POLICY_RECONCILIATION.md`. The branch has no `supabase/migrations/` directory and only two unrelated/partial backend migration files; original SQL history is not available in the repo. Do not invent historical migration contents.
- Read-only live catalog shows 33 public application tables, 2 private tables; all public app tables have RLS enabled. `private.gold_plan_price_history` is the only app table found with RLS disabled; direct anon/authenticated CRUD grants were absent in catalog checks.
- Live social policies: block rows are actor-scoped; profile visibility excludes blocked pairs; messages require sender identity and conversation membership; report inserts bind reporter to auth.uid(); notification reads suppress blocked actors.
- Found direct-chat trigger mismatch: live `conversations_add_creator` auto-creates the creator membership, but branch client also attempted to insert creator and peer membership, causing a duplicate composite PK conflict. Branch service now calls the existing authenticated transactional `get_or_create_direct_conversation` RPC.
- The live direct-chat RPC currently checks peer existence and bilateral block but omits public/discoverable profile eligibility; the client preflight is bypassable. Proposal `supabase/proposals/202612270002_direct_conversation_privacy_and_block_guard.sql` adds server-side privacy and pair-lock/block guards. Proposal is not applied; do not release code until the authoritative migration source is reconciled and server guard deployed.
- Live message INSERT policy checks sender and membership but not block state. Existing block trigger removes follows; notification trigger filters blocked senders. Existing direct chats can still pass message INSERT policy after block. Proposal adds a BEFORE INSERT direct-message guard serialized against block insertion; not applied.
- Live RPCs for purchase, reward claim, coin transfer, item transfer, and group/direct conversation exist. `claim_reward` exists live and in wallet service; no confirmed UI callsite was found. Purchase RPC is transactional and has unique idempotency ledger key, but concurrent identical first requests may return a uniqueness error. Coin transfer uses deterministic wallet locking and post-lock idempotency recheck.
- Four Storage buckets are private and have authenticated owner/member/visibility policies. Some bucket metadata accepts video/PDF while active upload policies/services are image-only. Realtime publication includes messages, memberships, conversations, blocks and notifications; publication alone does not prove authorization.
- Branch-only code/docs/proposal changes; no live schema/policy/RPC/Storage changes, no tests/analyzer/app execution/CI/build/deployment/merge.

### Live Edge Function deployment reconciliation — 2026-12-27

- Live Edge Function inventory has one active function only: `owner-bind` v1 with JWT verification enabled. Live source forwards caller bearer token to the owner-bind RPC using publishable/anon key, not service-role.
- Live owner-bind source was absent from branch. Added exact live source at `supabase/functions/owner-bind/index.ts` and recorded `verify_jwt=true` in `supabase/config.toml`. Branch-only; not deployed.
- `media-orphan-cleanup` is present in repository source/config but absent from live Edge Function inventory. No production cleanup function or schedule is established; do not claim orphan cleanup is active.
- Wildcard CORS in owner-bind preserved for source parity and flagged for explicit-origin hardening if browser invocation is required.

### Owner-bind client integration note — 2026-12-27

- Read-only source search found no `owner-bind` Edge Function or `bind_gapino_owner_once` callsite in Flutter Auth service or `main.dart`. The live owner row is already bound, so normal login is not thereby shown broken; owner binding/recovery remains an operator-controlled flow, not an integrated user-facing feature.
- Live Edge Function source was copied into the branch and its JWT verification setting recorded. No deployment was performed.

### Store purchase result and ownership verification — 2026-12-27

- Updated wallet service with `ownsStoreItem(itemId, expectedUserId)`, querying canonical `user_items` and enforcing account continuity.
- Updated GoldStore UI to require `success` or `already_processed`, then confirm the same account and canonical inventory ownership before showing a success message. The in-memory request ID is cleared only after ownership is confirmed.
- This removes the prior false-success path for a non-throwing but non-fulfilling RPC result. Durable idempotency, concurrent replay normalization, real-money receipts/refunds and entitlement lifecycle remain release gates.
- Branch-only source update; no tests, analyzer, app execution, CI, build or live purchase.

- Read-only live policy check confirms `public.user_items` SELECT is limited to `user_id = auth.uid()`, supporting the account-scoped ownership verification added to the store UI. No inventory records were read or changed.

### Group service progress — 2026-12-27
- Added branch-only service operations for group creation, visible-group listing and public self-join, complementing the existing RPC-backed group conversation method.
- Operations bind the actor to the current Supabase Auth UID; creation relies on the owner trigger, and public join requests only the regular active-member role.
- No invitation, role escalation, owner transfer, leave/removal, or moderation workflow was added. Those require a fully reconciled server contract.
- GitHub read-back confirmed the new method signatures in `lib/services/supabase_messaging_service.dart` (blob `10268467a60da5135130289285308104f556e9cd`). No tests/analyze/runtime/CI/build/live mutation/merge/deploy was performed.

### Group UI wiring progress — 2026-12-27
- Added the Groups entry to `MessagesPage`: visible group listing, opening an authorized group conversation, and creating a private group then opening its conversation.
- UI relies on the server RPC for membership and conversation authorization; no client-side role escalation or private invitation flow was introduced.
- This is source-only progress. No analyzer, tests, runtime, CI, build or live backend mutation was performed.

### Release-path compression — 2026-12-27
- Added `docs/RELEASE_FAST_PATH_2026-12-27.md` to centralize the shortest safe dependency order across all ten release workstreams, freeze non-launch scope, and state explicit authorization boundaries.
- The plan prioritizes authoritative recovery of the 26 deployed migration sources, privacy/auth correctness, usable core messaging, Android project restoration, and only then authorized QA/build/release.
- It records that the current branch tree lacks `android/`, `pubspec.lock`, and Gradle files; these must be recovered from the original project rather than guessed.
- Group UI source wiring was added to `MessagesPage` and read-back/compile verification remains outstanding.
