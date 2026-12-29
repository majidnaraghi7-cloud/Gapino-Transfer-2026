# Gapino — authoritative Supabase schema and migration recovery snapshot

**Assessment date:** 2026-12-27  
**Project:** `jibcjtvvzkixdcxzpzkm` (Gapino, `eu-west-1`)  
**Database:** PostgreSQL 17.12.0.012  
**Git repository:** `majidnaraghi7-cloud/Gapino-Transfer-2026`  
**Branch inspected:** `unified-repair/2026-12`  
**Method:** read-only Supabase registry/catalog inspection and Git tree inspection. No live mutation.

## Executive result

The deployed migration registry contains 26 version/name records, but the repair branch does not contain their original SQL source. The branch has no `supabase/migrations/` directory. It has only two new branch-only SQL migration candidates under `backend/database/migrations/`; neither is part of the 26 deployed records. The legacy `backend/database/schema.sql` is a different older schema and is not a valid current baseline.

The current live catalog has 35 application tables, 76 policies, 67 functions, 22 non-internal triggers, 109 indexes and 223 constraints. One application table has RLS disabled: `private.gold_plan_price_history`. The direct CRUD grants for anon/authenticated/service_role are absent, and its only discovered application routine is the owner-guarded SECURITY DEFINER function `private.admin_set_gold_plan_price`.

**Do not reconstruct the 26 historical migrations by guessing.** Recover the original archive/deployment checkout, or explicitly create a separately labelled current-state baseline after review.

## 1. Exact deployed migration registry

The following is the exact read-only registry response, ordered by the stored version. Preserve both columns exactly; do not infer or normalize the timestamp embedded in the recorded name.

| Stored version | Recorded name |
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

The embedded timestamps in several recorded names differ from the authoritative stored versions (for example, version `20261226140245` has recorded name `20261226160000_social_block_enforcement`). Treat the stored version and recorded name as separate registry fields. Resolve this only from the original deployed source/history; do not rename files by assumption.

## 2. Git source inventory

At the inspected repair head, the tree contains:

- No `supabase/migrations/` directory.
- `backend/database/migrations/202612270001_enable_rls_gold_plan_price_history.sql` — branch-only; blob SHA `cec3e393b4e3b13a34814040316f4cae36f2f3f5`.
- `backend/database/migrations/202612270002_protect_owner_identity.sql` — branch-only; blob SHA `f185b3e63ce2046524ad22ba5340b963b5223cd8`.
- `backend/database/schema.sql` — legacy schema using `users` and `rooms`, unlike the live `profiles` / `groups` model.
- `supabase/proposals/` contains un-applied media-cleanup and direct-conversation security proposals.

The two 2026-12-27 SQL candidates are not part of the 26 live migration registry. Neither should be represented as recovered historical source. The Supabase migration-list action exposes only stored version/name metadata, not the original SQL bodies.

## 3. Live application catalog counts

| Catalog item | Count |
|---|---:|
| Public application tables | 33 |
| Private application tables | 2 |
| Total application tables | 35 |
| Policies in public/private | 76 |
| Functions in public/private | 67 (18 public, 49 private) |
| Non-internal triggers in public/private | 22 |
| Indexes in public/private | 109 |
| Constraints in public/private | 223 |
| Views in public/private | 0 |
| All tables returned across non-system schemas | 77 |

The 35 application tables are:

**Public:** `profiles`, `follows`, `blocks`, `reports`, `pages`, `page_members`, `posts`, `stories`, `post_likes`, `groups`, `group_members`, `channels`, `channel_members`, `channel_posts`, `conversations`, `conversation_members`, `messages`, `notifications`, `wallet_accounts`, `gold_transactions`, `store_items`, `user_items`, `reward_definitions`, `reward_claims`, `gold_subscriptions`, `moderation_audit`, `gold_plans`, `coin_packages`, `discount_campaigns`, `discount_codes`, `store_orders`, `store_gifts`, `discount_redemptions`.

**Private:** `app_owner`, `gold_plan_price_history`.

All 33 public tables and `private.app_owner` have RLS enabled. The only application-table exception is `private.gold_plan_price_history`.

## 4. RLS exception and verified grants

The Supabase linter classifies the disabled RLS setting as a critical advisory. A separate catalog privilege check returned:

| Role | SELECT | INSERT | UPDATE | DELETE |
|---|---:|---:|---:|---:|
| anon | No | No | No | No |
| authenticated | No | No | No | No |
| service_role | No | No | No | No |
| postgres | Yes | Yes | Yes | Yes |

The only discovered application routine referencing this table is:

- `private.admin_set_gold_plan_price(p_plan_key text, p_new_price_minor_units bigint, p_change_reason text)`
- SECURITY DEFINER; owner `postgres`.

The branch already contains a narrow candidate migration that enables RLS and adds a comment. It is explicitly marked not applied and adds no client policies. Candidate SQL:

```sql
ALTER TABLE "private"."gold_plan_price_history" ENABLE ROW LEVEL SECURITY;
```

Do not auto-apply it. Preserve the owner-only RPC access model and obtain explicit approval for any live DDL. No broad client policy should be added merely to silence the advisory.

## 5. Other live configuration findings

### Auth

Supabase Auth currently reports `auth_leaked_password_protection`: leaked-password protection is disabled. If password-based authentication is enabled for Gapino, enable and verify this control before release. The setting should be evaluated against the actual enabled sign-in methods.

### Storage

All four application buckets are private:

| Bucket | Limit | Bucket metadata MIME types |
|---|---:|---|
| avatars | 5 MiB | JPEG, PNG, WebP |
| chat-attachments | 20 MiB | JPEG, PNG, WebP, MP4, PDF |
| post-media | 15 MiB | JPEG, PNG, WebP, MP4 |
| story-media | 15 MiB | JPEG, PNG, WebP, MP4 |

Bucket metadata does not prove the Flutter client supports all formats. Current client upload behavior must remain the source of product claims.

### Realtime publication

The `supabase_realtime` publication contains 11 public tables: `blocks`, `conversation_members`, `conversations`, `follows`, `group_members`, `groups`, `messages`, `notifications`, `posts`, `profiles`, `stories`. Publication membership alone does not prove row authorization; RLS and Realtime behavior still require authorized tests.

## 6. Remaining work to Android release

| Priority | Remaining work | Release condition |
|---|---|---|
| P0 | Recover original SQL bodies for all 26 live migrations | Original source archive/checkout, exact version/name mapping and source review |
| P0 | Reconcile the current schema baseline | Reviewed current-state export covering tables, constraints, indexes, grants, RLS, policies, functions, triggers, extensions and publications |
| P0 | Direct-message creation/privacy | Replace client multi-step creation with the existing transactional RPC; enforce profile eligibility and block rules server-side |
| P0 | Android project recovery | Restore authoritative `android/`, Gradle wrapper/build files and `pubspec.lock`; do not synthesize versions |
| P1 | Durable offline outbox | Encrypted persistence, stable operation IDs, account isolation, retry/backoff and process-death replay |
| P1 | Authentication lifecycle | Secure session storage, recovery/contact change, cooldown/rate limits, deletion/export and provider configuration |
| P1 | Media safety | Reconcile media-reference proposal, cleanup claim transaction, dry-run and operator authorization |
| P1 | Moderation | User-facing block/report flows, moderator operations, audit and abuse-response process |
| P1 | Wallet/commerce | Durable idempotency, provider receipts, refund/revocation, subscription lifecycle and ownership confirmation |
| P1 | Legal/operations | Privacy/terms, support, retention/deletion, incident response and store declarations |
| P0 | QA and release evidence | Authorized tests, Flutter analysis, reproducible signed APK/AAB, device checks and store submission |

## 7. Evidence and authorization boundary

Completed in this step:
- Read live project status, migration registry, application table definitions and full non-system table inventory.
- Inspected catalog counts, RLS posture, direct table grants, relevant SECURITY DEFINER routine, Storage bucket metadata and Realtime publication membership.
- Inspected the Git tree and exact branch-only SQL files.
- Recorded the findings in the release handoff.

Not performed:
- No migration source files were fabricated.
- No SQL was applied; no live DDL, RLS, grant, Auth or Storage setting was changed.
- No function was deployed.
- No CI/workflow, test, Flutter analysis, app execution or APK/AAB build was run.
- No PR was merged and no store release was submitted.

**Current release status remains BLOCKED.**


## 8. Cross-branch historical SQL recovery sweep — 2026-12-27

A recursive Git tree inspection was performed across all 29 repository branches. No branch contained a SQL file set matching the 26 deployed registry version/name pairs, and no historical `supabase/migrations/` directory containing those 26 bodies was found. Other branches do contain older `backend/database/migrations/` files (legacy series such as `001_add_supabase_identity_mapping.sql`, `002_private_groups.sql` through `009_gold_group_benefit.sql`, and branch-specific `010_*` / `011_*` files). Those older files do not map to the current 26 registry entries and must not be imported as if they were the deployed history. The only SQL files matching the current repair branch's recent work remain the two 2026-12-27 candidates listed above.

The live RPC source was also read directly from PostgreSQL:
- `public.get_or_create_direct_conversation(uuid)` is a SQL wrapper that delegates to `private.get_or_create_direct_conversation(uuid)`.
- Flutter's `SupabaseMessagingService.createDirectConversation` calls the public wrapper by its correct RPC name. The issue is therefore **not a client/RPC name mismatch**.
- The current private implementation checks only that a profile exists and that the pair is not blocked; it does not enforce `visibility = 'public'` and `discoverable_by_username = true`, and its block check occurs before the advisory lock.
- The proposal replaces the private implementation, preserving the public wrapper contract. Its message guard has been narrowed to `BEFORE INSERT` only so existing message edits are not coupled to the new-message block check.

**Recovery conclusion:** the 26 migrations are already recorded as deployed in the live database. The missing item is their original source history in Git. Re-applying the 26 migrations is not the next step; recovering the exact archive/deployment checkout is. Until that source appears, maintain a separately labelled current-state baseline and do not manufacture historical files.



## 9. Production hardening migrations applied — 2026-12-27

The live registry now contains **38 migrations**: the original 26 plus 12 new, separately versioned migrations applied during this work. New versions and source files are recorded under `backend/database/migrations/`.

New live changes include:
- Direct-message creation now rechecks public visibility, username discoverability and block state under the pair lock; the message guard runs before INSERT only.
- `private.gold_plan_price_history` and `private.media_cleanup_claims` now have RLS enabled, with no client table grants/policies.
- Moderator report review uses private SECURITY DEFINER functions, public SECURITY INVOKER wrappers and an audit table; direct client UPDATE on reports was revoked.
- Media object references are guarded against missing/claimed paths. The `media-orphan-cleanup` Edge Function is deployed with JWT verification and owner-only authorization. It defaults to dry-run; deletion flags remain disabled until an operator enables them.
- Account deletion requests are stored in a private queue with owner-scoped request/status/cancel RPCs. No deletion worker has been deployed; no account was deleted.
- Payment receipt/event/refund tables and server-only idempotent payment/refund RPCs are present. Gold subscription fulfillment now links subscriptions to orders and supports lifetime plan purchases. The authenticated checkout-order Edge Function is deployed. No payment provider webhook/merchant integration is configured; no real payment has been processed.
- Support tickets, replies, moderator queue and status audit are implemented in private tables with server-side authorization.

All new application-private tables are RLS-enabled except where the live catalog query explicitly reports otherwise. The media claim table's initial RLS omission was corrected by a follow-up migration and verified enabled.

**Remaining external gates:** the original 26 historical SQL bodies are still absent from all 29 repository branches; leaked-password protection remains disabled in Supabase Auth and cannot be toggled through the available project tools; provider-specific payment signature verification and refund API require a selected provider and merchant credentials; account-deletion worker and legal retention periods require final policy approval.


### Storage upload/cleanup race guard — 2026-12-27

A further live migration (12th new migration) added the cleanup-claim lock to Storage INSERT policies for avatars, chat attachments, post media and story media, and added a tightly scoped UPDATE policy for idempotent chat-image upserts. This closes the race where a cleanup claim could be acquired while a client upload was reusing the same object path. The chat-image client now uses stable numeric message IDs as object names and upsert, so retries after a lost upload response reuse the same object path.


### Read-only security regression assertions — 2026-12-27

A nine-check SQL regression suite was added at `supabase/tests/20261227_security_regression_assertions.sql` and executed against the live project. **9/9 checks passed**: private-table RLS and no direct SELECT grants, service-role-only verified payment/refund RPCs, invoker-only moderator wrappers, INSERT-only direct-message block trigger, direct-message discoverability/pair-lock guard, Storage cleanup-claim policies, and revoked client UPDATE on reports. This is catalog/privilege verification, not a substitute for authenticated multi-user runtime/penetration testing.
