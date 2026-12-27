# Gapino live migration, RPC and policy reconciliation

**Assessment date:** 2026-12-27  
**Repository:** `majidnaraghi7-cloud/Gapino-Transfer-2026`  
**Branch:** `unified-repair/2026-12`  
**Scope:** read-only Supabase catalog/function/policy inspection and branch-source comparison. No live mutation, SQL migration, test, Flutter analysis, app execution, CI dispatch, build, deployment or merge.

## 1. Migration history: definitive source drift

The live `supabase_migrations.schema_migrations` registry contains these 26 records, ordered by the recorded version:

| Version | Recorded name |
|---|---|
| 20261226140245 | 20261226160000_social_block_enforcement |
| 20261226140407 | 20261226143000_social_api_primitives |
| 20261226140703 | 20261226150000_group_membership_and_story_updates |
| 20261226141157 | 20261226153000_linter_and_rpc_hardening |
| 20261226141318 | 20261226160000_private_username_discovery |
| 20261226141332 | 20261226163000_follow_request_api |
| 20261226141930 | 20261226170000_social_notifications |
| 20261226142730 | 20261226173000_media_upload_validation |
| 20261226142746 | 20261226174000_media_extension_policy_fix |
| 20261226154758 | prevent_group_owner_id_privilege_escalation |
| 20261226154947 | revoke_excess_client_table_privileges |
| 20261226155025 | secure_postgres_public_default_privileges |
| 20261226155131 | revoke_client_execute_on_private_trigger_functions |
| 20261226181042 | add_gapino_owner_authorization |
| 20261226190548 | gold_plan_catalog_and_subscription_guards |
| 20261226190603 | gold_subscription_entitlement_helper |
| 20261226190622 | harden_owner_binding_and_gold_permissions |
| 20261226193030 | finalize_gold_founder_store_commerce_foundation |
| 20261226193248 | secure_coin_gifts_and_store_admin_rpcs |
| 20261226193311 | add_item_gifting_and_coin_package_admin |
| 20261226193332 | add_owner_store_management_dashboard_rpc |
| 20261226193603 | add_discount_redemption_ledger_and_order_snapshots |
| 20261226193749 | add_secure_checkout_order_creation_rpc |
| 20261226194530 | add_owner_adjustable_lifetime_gold_plan |
| 20261226194827 | secure_owner_gold_price_function_wrapper |
| 20261226200558 | add_missing_foreign_key_indexes |

The branch tree has **no `supabase/migrations/` directory**. It contains only two SQL files under `backend/database/migrations/` plus a separate proposal:
- `backend/database/migrations/202612270001_enable_rls_gold_plan_price_history.sql`
- `backend/database/migrations/202612270002_protect_owner_identity.sql`
- `supabase/proposals/202612270001_media_cleanup_claims_and_reference_guards.sql`

These files do not reconstruct the 26 live migrations. The registry stores version/name metadata, not the original SQL text. Do not synthesize historical migration files from current catalog state and pretend they are the original source. Obtain the authoritative migration SQL/source archive or reconstruct a separately reviewed baseline from a full schema/function/policy/storage export. Reconcile checksums and deployment history before enabling CLI migration workflows or applying any new migration.

## 2. Live schema inventory and RLS posture

Read-only table inventory returned 33 public base tables and 2 private base tables (plus managed Auth/Realtime/Storage/Vault schemas).

- All 33 public application tables currently have RLS enabled.
- `private.app_owner` has RLS enabled and no policies; the ordinary client roles have no direct table CRUD privileges.
- `private.gold_plan_price_history` is the one application table found with RLS disabled. It has no direct anon/authenticated table CRUD privileges in the inspected catalog snapshot. Treat this as a real defense-in-depth and schema-hygiene issue, but do not claim a confirmed direct client data leak from the evidence collected.
- `public.discount_campaigns`, `public.discount_codes`, and `public.discount_redemptions` have RLS enabled and no policies. The inspected anon/authenticated roles have no direct CRUD grants on these tables. Their access appears intended to be through narrow privileged RPCs; verify that intended architecture and avoid broad policies simply to silence the linter.

Selected live policies:
- Blocks: authenticated users can insert/delete only rows where they are the blocker; participants can read the block relation.
- Profiles: self insert/update; reads are constrained by visibility/follow relationship and bilateral block exclusion.
- Conversations: creator-scoped insert/delete and member-scoped select; conversation membership has its own role/membership policies.
- Messages: insert requires `sender_id = auth.uid()` and conversation membership; select requires membership; update is sender-scoped and retains membership check.
- Reports: insert requires `reporter_id = auth.uid()`; reporter and moderators can read their permitted cases; updates require moderator authorization and audit metadata triggers.
- Notifications: read/update are recipient-scoped; blocked actors are filtered from notification reads.

## 3. Important live messaging finding: a client/server creation mismatch

Live trigger `conversations_add_creator` runs AFTER INSERT on `public.conversations` and calls `private.bootstrap_conversation()`. That trigger automatically inserts the creator into `conversation_members` with role `owner`.

The current branch's `SupabaseMessagingService.createDirectConversation()` then inserts **both** the creator and recipient into `conversation_members` without `ON CONFLICT`. Since the creator row has already been inserted by the trigger and `conversation_members` has primary key `(conversation_id,user_id)`, the creator membership insert conflicts. The client catches the failure and attempts to delete the conversation. Based on the current live trigger plus branch code, direct conversation creation is therefore expected to fail at this duplicate membership step. This is a source/catalog-derived deterministic mismatch, not a runtime test claim.

A better server path already exists:
- `public.get_or_create_direct_conversation(p_peer_id uuid)` is executable by authenticated and not anon.
- Its private SECURITY DEFINER implementation derives the actor from `auth.uid()`, rejects self/invalid peer, checks a block in either direction, serializes the pair with a transaction advisory lock, reuses an existing direct conversation, creates the conversation, lets the trigger create the owner membership, then inserts only the peer membership. The operation is transactional.
- The current Flutter method does **not** call this RPC; it performs a client-side profile lookup, block lookup, conversation insert and two membership inserts.

**Release action (branch code only, pending implementation/review):** replace the multi-request direct conversation creation with the existing RPC, preserve the expected-account guard before/after the call, and verify that the returned UUID is used as the conversation ID. Do not change the live RPC or trigger.

The live group RPC `public.get_or_create_group_conversation(p_group_id uuid)` also exists and is authenticated-only. It checks group existence, admits public-group membership or requires active membership for private groups, creates/reuses the group conversation, and adds the caller membership. The branch's group-chat callsites still need explicit reconciliation.

## 4. Messaging authorization, Realtime and blocking

- `messages` has a unique index on `(sender_id, client_message_id)`, matching the intended server-side duplicate-key guard for client message retries.
- The `supabase_realtime` publication includes `messages`, `conversation_members`, `conversations`, `blocks`, `notifications`, `profiles`, and other social tables. Publication membership alone is not proof of row visibility; RLS and Realtime authorization must still be validated with authorized tests.
- Inserting a block invokes `private.cleanup_social_links_on_block()`, which deletes follows in both directions. The live `private.is_blocked_pair()` helper checks both directions.
- Messaging UI/service still lacks a complete block/unblock management surface in the reviewed branch. Database block primitives are present; do not describe the user-facing block feature as complete.
- The current client direct-conversation path bypasses the existing transactional RPC even though the server RPC is available.

## 5. Wallet, store and reward RPC reconciliation

Live RPC catalog confirms authenticated-only public wrappers for:
- `purchase_store_item(p_item_id, p_request_id)`
- `claim_reward(p_reward_key, p_request_id)`
- `transfer_wallet_coins(p_recipient_id, p_amount, p_request_id)`
- `transfer_store_item(p_recipient_id, p_item_id, p_request_id)`
- owner/moderator store and discount administration functions.

The earlier source review statement that a reward RPC definition was not found must be qualified: the live public `claim_reward` wrapper and private SECURITY DEFINER implementation **do exist**. The Flutter wallet service also has a `claimReward` method. However, the reviewed main UI has no confirmed claim/transfer callsites, so the end-user feature remains unexposed/unverified.

Positive live server controls:
- Purchase derives purchaser from `auth.uid()`, checks active item, locks the wallet row, checks balance and existing ownership, updates balance, inserts inventory and ledger in one transaction. `gold_transactions` has unique `(user_id,idempotency_key)`.
- Purchase checks idempotency before locking the wallet. The unique constraint prevents duplicate ledger application, but two concurrent identical first-time requests can race and the loser may receive a uniqueness error rather than a normalized `already_processed` response. A retry after commit can return `already_processed`. Treat graceful concurrent replay as a P1 hardening item.
- Reward claim is protected by unique `(user_id,reward_id,period_key)`; the reward grant is server-side and uses the ledger.
- Coin transfer derives sender from `auth.uid()`, rejects invalid/self recipient and non-positive amount, rejects blocked pairs, creates/locks both wallets in deterministic UUID order, rechecks idempotency after locks, atomically updates both balances, and writes paired ledger entries.
- Store-item transfer rejects self/blocked/invalid recipient, uses a sender-scoped idempotency key and performs inventory removal/grant in one transaction. The `store_gifts(sender_id,idempotency_key)` unique index backs replay protection.

Remaining app-side release gates:
- Purchase UI still discards the RPC result map and reports success after a non-throwing call; it does not verify canonical ownership/entitlement after the RPC.
- Wallet service request IDs can be generated by the service, but persistence across page disposal/process death is not yet demonstrated in the UI call path.
- Store ownership query/read API is absent from the reviewed service, so delivery cannot be confirmed from the client.
- Do not expose reward/transfer UI or enable paid purchases until canonical responses, durable request IDs, ownership reads and payment/receipt integration are complete.

## 6. Private Storage and Realtime publication

Live Storage buckets:
- `avatars`: private, 5 MiB limit, JPEG/PNG/WebP.
- `chat-attachments`: private, 20 MiB limit; bucket metadata permits images, MP4 and PDF.
- `post-media`: private, 15 MiB limit; image and MP4 metadata.
- `story-media`: private, 15 MiB limit; image and MP4 metadata.

Policies are authenticated-only:
- Avatar objects are readable by owner and by users allowed through `private.can_view_avatar_media(name)`; upload/delete are owner-folder scoped.
- Chat attachments are readable by conversation members; uploads require the conversation ID folder, caller UUID folder, membership, allowed image extension/MIME and size metadata; delete is sender-folder and membership scoped.
- Post/story objects have owner-folder read/delete and visibility-helper read policies; upload is owner-folder scoped and validates image extension/MIME/size. Current upload policies are image-only even where bucket metadata allows video/PDF, so broader media support must not be advertised.
- All four buckets are private. This is positive evidence, but the cleanup proposal/function lifecycle remains a separate release gate.

## 7. Immediate branch-only implementation priorities

1. **P0:** fix direct conversation creation to call the existing transactional RPC instead of the trigger-conflicting two-member insert.
2. **P0:** reconcile and preserve the 26 live migrations as an authoritative source artifact; do not fabricate original migration SQL from catalog state.
3. **P0:** correct store UI success semantics and add a canonical ownership/entitlement read path before enabling purchase fulfillment.
4. **P1:** harden concurrent purchase idempotency response normalization.
5. **P1:** reconcile group-chat UI with the existing group RPC and live group membership semantics.
6. **P1:** complete block/report UI and moderation case workflow, keeping server enforcement authoritative.
7. **P1:** validate Realtime authorization, all Storage policy behavior, and cleanup lifecycle with explicitly authorized tests.

## 8. Non-claims and execution boundary

This document is based on live catalog reads, function definitions, policy definitions, publication membership, migration registry metadata, and branch source inspection. It does not prove runtime success, end-to-end authorization, push delivery, payment provider integration, or store readiness. No live objects/settings/data were changed; no SQL migration was applied; no tests, Flutter analysis, app execution, CI, build, deployment, merge or release was performed.

## 9. Branch-only direct conversation correction — 2026-12-27

The branch service `SupabaseMessagingService.createDirectConversation()` was updated to call the existing `get_or_create_direct_conversation` RPC and return its UUID, rather than inserting a conversation and both membership rows from the client. This removes the deterministic duplicate-membership conflict caused by the live `conversations_add_creator` trigger. The client retains its preflight public/discoverable profile lookup and checks the authenticated account after the RPC.

**Important deployment dependency:** the live RPC currently checks that the peer profile exists and that neither direction is blocked, but it does not check `visibility='public'` or `discoverable_by_username=true`. The client preflight is bypassable by a modified client calling the RPC directly. Therefore the new client call must not be released until the server-side privacy check in `supabase/proposals/202612270002_direct_conversation_privacy_and_block_guard.sql` is reconciled, approved and applied through the authoritative migration process.

## 10. Block enforcement gap confirmed in live policy

The live `messages_insert_member` policy checks sender identity and conversation membership, but does not check the direct peer's block state. The live block trigger removes follow relationships, and the notification trigger filters blocked senders, but an existing direct conversation remains a member conversation and its message INSERT policy can still accept messages after a block. This means block creation and notification filtering exist, but **blocking does not yet fully enforce direct-message send denial**.

The proposal adds a shared pair-level transaction lock to direct conversation creation, block insertion and direct-message insertion, and a server trigger that rejects a direct message when the pair is blocked. It is proposal-only and has not been applied. Historical message visibility after blocking remains a product policy choice and is intentionally not changed by the proposal.

## 11. Current source/database alignment summary

- Direct conversation creation: branch now calls the existing transactional RPC; deployment remains gated on server-side privacy enforcement.
- Block/unblock: live block table policies and follow cleanup exist; branch UI/service remains incomplete, and direct message send denial is not currently enforced by the live INSERT policy.
- Wallet rewards: live `public.claim_reward` and private implementation exist, and the Flutter service has a `claimReward` method. No verified user-facing callsite was found in the reviewed UI.
- Store purchase: live RPC exists and service calls it; UI result/ownership confirmation remains insufficient.
- Group conversations: live transactional RPC exists; branch callsite reconciliation remains open.

## 12. Live Edge Function inventory and source-control alignment

The live Supabase Edge Function inventory currently contains exactly one active function: `owner-bind`, version 1, with `verify_jwt=true`. Its live source forwards the incoming caller Authorization bearer token to `public.bind_gapino_owner_once`, using the publishable key (or anon-key fallback), and does not use a service-role credential. It returns generic failure messages. CORS currently allows every origin; narrow this to explicit browser origins if browser invocation is required. CORS is not an authorization boundary.

The branch previously contained only `media-orphan-cleanup` source/config and did not contain the deployed `owner-bind` source. The live `media-orphan-cleanup` function is **not deployed** in the current Edge Function inventory. This means the cleanup code/proposal in GitHub is not an active production cleanup service; no scheduled cleanup should be claimed.

Branch-only source alignment performed:
- Added `supabase/functions/owner-bind/index.ts` matching the currently deployed source.
- Added `[functions.owner-bind] verify_jwt = true` to `supabase/config.toml`.
- No Edge Function was deployed or changed in Supabase. The wildcard CORS setting is preserved to match live behavior and remains a hardening item.


## 13. Fresh authoritative catalog snapshot — 2026-12-27

This section records a second read-only inspection against the active project `jibcjtvvzkixdcxzpzkm` (PostgreSQL 17.12.0.012, region `eu-west-1`). It does not change production.

### Source recovery result

- Live migration registry: exactly 26 applied version/name records. The exact registry is retained in section 1 above.
- Git tree at the current repair head: no `supabase/migrations/` directory and no original 26 SQL migration files.
- The only files under `backend/database/migrations/` are:
  - `202612270001_enable_rls_gold_plan_price_history.sql` (blob `cec3e393b4e3b13a34814040316f4cae36f2f3f5`)
  - `202612270002_protect_owner_identity.sql` (blob `f185b3e63ce2046524ad22ba5340b963b5223cd8`)
- Both are branch-only files whose versions are not among the 26 live registry versions. They are not historical substitutes.
- `backend/database/schema.sql` is a legacy schema using `users` and `rooms`; the current live application schema uses `profiles`, `groups`, and a substantially different model. It must not be used as the current Supabase baseline.
- The Supabase MCP migration listing returns registry metadata (version/name), not original SQL text. No available connected action in this session retrieves the historical migration bodies. Exact recovery therefore still requires the original source archive, prior deployment checkout, or project-owner backup.

### Current live application catalog

| Object | Verified count |
|---|---:|
| Public application tables | 33 |
| Private application tables | 2 |
| Total application tables | 35 |
| RLS policies in public/private | 76 |
| Functions in public/private | 67 |
| Non-internal triggers in public/private | 22 |
| Indexes in public/private | 109 |
| Constraints in public/private | 223 |
| Views in public/private | 0 |

All 33 public application tables and `private.app_owner` have RLS enabled. The one exception is `private.gold_plan_price_history`. A full non-system-schema table listing returned 77 tables across application and Supabase-managed schemas; the advisory identified this one application-table RLS exception.

### Gold price history: exact access finding

Read-only privilege inspection confirmed:
- `anon` and `authenticated` have no direct SELECT/INSERT/UPDATE/DELETE privilege on `private.gold_plan_price_history`.
- `service_role` also has no direct table CRUD privilege in the inspected grants.
- The only discovered application routine referencing the table is `private.admin_set_gold_plan_price(p_plan_key text, p_new_price_minor_units bigint, p_change_reason text)`, SECURITY DEFINER, owned by `postgres`.
- The existing branch migration `backend/database/migrations/202612270001_enable_rls_gold_plan_price_history.sql` enables RLS and adds a table comment; it does not add client policies and is explicitly marked NOT applied.

This is a critical Supabase RLS advisory / defense-in-depth defect, but the catalog evidence does **not** establish direct anon/authenticated table access. Do not create broad policies. The narrow candidate statement already present in the branch is:

```sql
ALTER TABLE "private"."gold_plan_price_history" ENABLE ROW LEVEL SECURITY;
```

It has not been executed. Keep it pending explicit live-change approval and a final review of the owner-only SECURITY DEFINER path.

### Additional production findings

- Supabase Auth reports `auth_leaked_password_protection`: leaked-password protection is disabled. If password authentication is offered, enable and verify this before launch; do not treat OTP delivery as proof this setting is irrelevant without checking enabled auth methods.
- All four Storage buckets are private: `avatars` (5 MiB), `chat-attachments` (20 MiB), `post-media` (15 MiB), and `story-media` (15 MiB). Bucket metadata allows more media types than the current Flutter uploader supports; do not advertise unsupported upload formats.
- The `supabase_realtime` publication currently contains 11 public tables: blocks, conversation_members, conversations, follows, group_members, groups, messages, notifications, posts, profiles, stories. Publication membership does not replace RLS/Realtime authorization tests.
- Current branch tree still lacks `android/`, `pubspec.lock`, and Gradle wrapper/build files. Android release packaging cannot be certified from this tree.

### Required recovery sequence

1. Obtain the original SQL source archive or the exact deployment checkout for the 26 recorded migration versions; preserve the registry version/name pairs exactly, including their differing embedded timestamps.
2. Verify each source file against the deployed order and object definitions; do not fabricate 26 files from current state.
3. Generate a separately labelled current-state baseline only after the original history is either recovered or formally declared unavailable; compare tables, grants, policies, functions, triggers, extensions and publication membership.
4. Review the existing RLS-enable candidate and owner-only function path; obtain explicit approval before applying it live.
5. Restore the authoritative Flutter Android platform project and lockfile before any dependency or build decisions.

**Evidence boundary:** all catalog reads above were read-only. No migration, SQL write, policy change, Auth setting change, build, test, CI run, deployment, PR merge or store submission occurred.


## 14. Historical migration recovery sweep and direct-message RPC correction — 2026-12-27

- Inspected recursive Git trees across all 29 repository branches. No branch contains the 26 deployed migration SQL bodies or a matching historical `supabase/migrations/` directory.
- Other branches contain legacy `backend/database/migrations/001_*` through selected `011_*` files. Their names and purpose do not match the 26 live registry pairs; they are not valid substitutes and must not be copied into the live migration history.
- The 26 registry entries are already present in the live Supabase migration registry. The blocker is missing source history, not an unperformed deployment.
- Direct PostgreSQL inspection confirmed that public RPC `public.get_or_create_direct_conversation(uuid)` delegates to `private.get_or_create_direct_conversation(uuid)`. Flutter calls the correct public RPC name. The actual server-side gap is that the private implementation checks profile existence but not public visibility/username discoverability, and it checks the block pair before acquiring the pair advisory lock.
- The existing proposal correctly targets the private implementation and retains the public wrapper. Its message trigger was corrected to run on INSERT only, avoiding unintended coupling of message edits to the new-message block guard.

No live DDL was applied. The proposal remains unexecuted pending a narrowly scoped live-change approval and final SQL review.



## 15. Applied live changes and corrected source record — 2026-12-27

The live migration registry now contains 38 records. The following 12 migrations were applied after the original 26 and their source files have been added under `backend/database/migrations/`:

- `20261227122419_direct_message_privacy_block_guard_20261227`
- `20261227122430_enable_rls_gold_plan_price_history_20261227`
- `20261227122735_moderation_report_review_rpc_audit_20261227`
- `20261227123053_move_moderation_definer_logic_to_private_20261227`
- `20261227123142_media_cleanup_claims_and_reference_guards_20261227`
- `20261227123159_owner_authorized_media_cleanup_gate_20261227`
- `20261227123357_account_deletion_request_queue_20261227`
- `20261227123600_verified_payment_receipts_refunds_and_subscription_fulfillment_20261227`
- `20261227123809_moderator_refund_request_queue_view_20261227`
- `20261227123944_harden_media_claims_and_refund_recipient_20261227`
- `20261227124004_secure_support_ticket_and_reply_workflow_20261227`
- `20261227124621_storage_upload_claim_lock_and_chat_upsert_20261227`

Post-apply catalog verification confirmed the direct-message guard is BEFORE INSERT, private media cleanup claims have RLS enabled, account deletion/payment/support/audit tables have RLS enabled, and privileged moderation logic is private with invoker public wrappers.

The `media-orphan-cleanup` Edge Function is deployed with `verify_jwt=true` and an owner authorization RPC. Its default mode is dry-run and deletion flags are off. The `create-checkout-order` Edge Function is deployed with JWT verification; it only creates a pending order and does not initiate payment.

No account deletion, storage-object deletion, payment charge, refund transfer, CI build or store release has been executed. Provider-specific webhook verification is still pending provider selection and credentials.


The final storage migration makes avatar/chat/post/story uploads consult the media cleanup claim lock and adds a narrowly scoped chat-attachment UPDATE policy for stable-path upsert retries. The private cleanup-claim table has RLS enabled and no direct client grants.


The read-only security regression suite `supabase/tests/20261227_security_regression_assertions.sql` was executed against the live project; all 9 assertions passed. It is catalog/privilege verification only and does not claim full penetration testing.
