# Gapino — Live Supabase Object-to-Repository Source Manifest

**Snapshot:** 2026-12-26 | **Project:** jibcjtvvzkixdcxzpzkm | **Branch:** design/no-ci-completion

Read-only PostgreSQL catalog inspection and static repository inspection. No database writes, migrations, tests, app execution, or builds.

## 1. Executive result

| Live public object class | Count |
|---|---:|
| Base tables | 25 |
| Columns | 170 |
| Indexes | 61 |
| Foreign keys | 39 |
| RLS policies | 69 |
| Non-internal public table triggers | 17 |
| Functions in public | 3 |
| Functions in private | 25 |
| Public views/materialized views | 0 |
| Public tables with RLS enabled | 25/25 |

Project is ACTIVE_HEALTHY, PostgreSQL 17.12, region eu-west-1. Earlier migration-history inspection returned zero recorded migrations. All public tables have RLS enabled; FORCE RLS was not set on the observed tables.

## 2. Public tables and columns

| Table | Columns | Table | Columns |
|---|---:|---|---:|
| blocks | 3 | channel_members | 5 |
| channel_posts | 7 | channels | 9 |
| conversation_members | 6 | conversations | 5 |
| follows | 4 | gold_subscriptions | 9 |
| gold_transactions | 9 | group_members | 5 |
| groups | 8 | messages | 10 |
| notifications | 10 | page_members | 4 |
| pages | 9 | post_likes | 3 |
| posts | 9 | profiles | 8 |
| reports | 9 | reward_claims | 6 |
| reward_definitions | 8 | store_items | 10 |
| stories | 7 | user_items | 4 |
| wallet_accounts | 3 | **Total** | **170** |

Domains: identity/privacy (profiles, blocks, follows); messaging (conversations, conversation_members, messages, notifications); groups (groups, group_members); pages/channels (pages, page_members, channels, channel_members, channel_posts); content (posts, post_likes, stories); Gold/rewards/store (wallet_accounts, gold_transactions, gold_subscriptions, reward_definitions, reward_claims, store_items, user_items); moderation (reports).

## 3. Constraints and indexes

The live catalog contains 39 FKs and 61 public indexes. Observed checks include no self-block/follow, valid membership roles/statuses, conversation kind/group consistency, message type/body-media rules, non-zero Gold transaction amount, non-negative balance-after, valid transaction types, and unique (user_id,idempotency_key). Reward claims enforce a per-user/reward/period uniqueness key.

The report status check permits pending/reviewing/resolved/rejected, but current constraints do not enforce initial pending status or exactly one consistent target representation. The separate relationship/index audit found public.reward_claims.reward_id lacks a standalone covering index. Unused-index advisor notices are informational and are not a drop list without workload evidence.

## 4. RLS policy inventory

69 public policies were returned; all target authenticated. Existing detailed reviews: docs/LIVE_RLS_POLICY_BY_POLICY_AUDIT.md, docs/SUPABASE_RLS_POLICY_REVIEW_MATRIX.md, docs/SUPABASE_RLS_CROSS_REVIEW.md and docs/SUPABASE_CONTENT_AND_STORAGE_RLS_REVIEW.md.

Static review concerns (not proven exploits): block enforcement is inconsistent across follows/content/conversation creation; post-like policies do not visibly inherit all parent visibility/block predicates; direct-conversation creation/member insertion policies do not visibly check bilateral blocks; report INSERT does not constrain initial state or exactly-one-target shape; selected UPDATE policies need immutable-owner and state-transition review. Storage read rules for post/story/avatar objects remain narrower than a complete public/follower audience model.

## 5. Functions

Three public functions:
- public.claim_reward(text, uuid)
- public.purchase_store_item(uuid, uuid)
- public.rls_auto_enable() (event-trigger function; postgres-only)

Twenty-five private functions:
- add_channel_owner()
- add_group_owner()
- bootstrap_conversation()
- can_manage_channel(uuid)
- can_manage_group(uuid)
- can_manage_page(uuid)
- claim_reward(text, uuid)
- create_profile_wallet()
- enforce_conversation_member_limit()
- ensure_wallet(uuid)
- grant_gold(uuid, bigint, text, text, uuid, uuid)
- guard_channel_roles()
- guard_group_roles()
- handle_new_auth_user()
- is_channel_member(uuid)
- is_conversation_member(uuid)
- is_group_member(uuid)
- is_page_member(uuid)
- is_profile_public(uuid)
- notify_conversation_message()
- prepare_message()
- prevent_gold_transaction_mutation()
- purchase_store_item(uuid, uuid)
- set_follow_status()
- touch_profile_updated_at()

Inspected private SECURITY DEFINER functions use search_path=pg_catalog, pg_temp; inspected ACLs do not grant EXECUTE to PUBLIC or anon. Authenticated execution is limited to selected helpers and reward/purchase operations. docs/SUPABASE_TRIGGER_FUNCTION_STATIC_REVIEW.md records a high-priority function-resolution concern: several function bodies call auth.uid() unqualified while their function search_path excludes auth. It also records an idempotency race in gold grant and purchase paths. These findings require controlled validation after the hold is lifted.

## 6. Public trigger inventory

The 17 public non-internal triggers observed:

| Table | Trigger | Function |
|---|---|---|
| channel_members | channel_members_guard_roles | private.guard_channel_roles |
| channel_posts | channel_posts_touch_updated_at | private.touch_profile_updated_at |
| channels | channels_add_owner | private.add_channel_owner |
| channels | channels_touch_updated_at | private.touch_profile_updated_at |
| conversation_members | conversation_members_limit_direct | private.enforce_conversation_member_limit |
| conversations | conversations_add_creator | private.bootstrap_conversation |
| follows | follows_set_status_before_insert | private.set_follow_status |
| gold_transactions | gold_transactions_immutable | private.prevent_gold_transaction_mutation |
| group_members | group_members_guard_roles | private.guard_group_roles |
| groups | groups_add_owner | private.add_group_owner |
| groups | groups_touch_updated_at | private.touch_profile_updated_at |
| messages | messages_notify_members | private.notify_conversation_message |
| messages | messages_prepare_before_write | private.prepare_message |
| pages | pages_touch_updated_at | private.touch_profile_updated_at |
| posts | posts_touch_updated_at | private.touch_profile_updated_at |
| profiles | profiles_create_wallet | private.create_profile_wallet |
| profiles | profiles_touch_updated_at | private.touch_profile_updated_at |

The catalog also showed 10 non-internal Storage triggers. These are provider-managed Storage internals, not Gapino application triggers and should not be blindly copied into an application baseline.

## 7. Storage buckets

Four private buckets exist:

| Bucket | Public | Max size | Allowed MIME types |
|---|---|---:|---|
| avatars | no | 5 MiB | JPEG, PNG, WebP |
| chat-attachments | no | 20 MiB | JPEG, PNG, WebP, MP4, PDF |
| post-media | no | 15 MiB | JPEG, PNG, WebP, MP4 |
| story-media | no | 15 MiB | JPEG, PNG, WebP, MP4 |

Storage object policies observed: 12 total (four INSERT, four SELECT, four DELETE). No UPDATE object policy was surfaced. Detailed policy names and conditions are in the content/storage RLS review. Bucket configuration and application policies have no reproducible checked-in migration source identified.

## 8. Grants and default privileges

Read-only catalog inspection surfaced broad default privilege entries in public for postgres and supabase_admin owner entries, including table privileges for anon/authenticated/service_role in the supabase_admin entry. Existing object grants and RLS are distinct controls: grants determine object reachability; RLS filters rows. The exact per-object grants and ACL strings should be reviewed with docs/SUPABASE_DEFAULT_PRIVILEGES_AND_GRANT_PLAN.md. No GRANT, REVOKE or default-privilege change was made.

## 9. Repository source mapping

| Live object family | Checked-in SQL source | Evidence/source status |
|---|---|---|
| 25 public tables / 170 columns | None identified | Documentation/audits only; no reproducible SQL source |
| PK/FK/unique/check constraints | None identified | Relationship/readiness audits only |
| 61 public indexes | None identified | Relationship/index audit only |
| 69 RLS policies | None identified | Policy reviews/matrices only |
| 25 private + 3 public functions | None identified | Function/trigger review only |
| 17 public triggers | None identified | Function/trigger review only |
| Four Storage buckets and object policies | None identified | Storage integration and RLS documentation only |
| Legacy PHP database | backend/database/schema.sql | Separate PHP database; not Supabase |
| PHP identity mapping | backend/database/migrations/001_add_supabase_identity_mapping.sql | Alters PHP users table; not a Supabase migration |

Repository inspection found no root supabase/ directory and only one file in backend/database/migrations/. GitHub code searches on this branch for representative SQL definitions (CREATE TABLE profiles, CREATE POLICY, CREATE OR REPLACE FUNCTION, CREATE TRIGGER, storage.buckets) returned no matches. Search results are corroborative, not proof about every binary/generated artifact.

## 10. Baseline and next steps

1. Capture and review a schema-only live export before introducing incremental Supabase migrations.
2. Do not apply the PHP identity-mapping migration to Supabase.
3. Define Gapino-owned objects separately from provider-managed Auth/Storage internals.
4. Reconcile definitions, grants, policies, functions, triggers and Storage as one authorization system.
5. Resolve block, content audience, report target and moderation state-transition rules before preparing security migrations.
6. Keep the current no-write hold. Baseline generation, migrations, grants, policy/function/trigger changes and bucket changes require explicit owner authorization.

## 11. Verification boundary

This is a read-only catalog and static repository manifest, not a schema dump or migration. It does not prove runtime RPC behavior, effective end-user Storage access, concurrency behavior or production readiness. No database object changed; no tests, app execution, analysis, PHP/Composer command, workflow or APK build ran.
