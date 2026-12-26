# Gapino — Supabase Database Readiness Audit

## Scope and safety boundary

This is a read-only snapshot of the connected Supabase project taken during planning. No SQL schema changes, migrations, data writes, Auth configuration changes, Storage policy changes, or deployments were performed.

Project: `Gapino`  
Project ref: `jibcjtvvzkixdcxzpzkm`  
Region: `eu-west-1`  
Observed database: PostgreSQL 17.12  
Observed project status: `ACTIVE_HEALTHY`

The project owner's existing hold remains in force: no migration or other database mutation, no tests, no app execution, no Flutter analysis, no PHP/Composer execution, and no APK/build workflows until explicitly authorized.

## 1. Current database inventory

The live `public` schema contains 25 tables. The table-listing tool reported RLS enabled and zero rows for every listed table at the time of inspection.

| Area | Tables |
|---|---|
| Identity and social graph | `profiles`, `follows`, `blocks`, `reports` |
| Pages and content | `pages`, `page_members`, `posts`, `stories`, `post_likes` |
| Groups and channels | `groups`, `group_members`, `channels`, `channel_members`, `channel_posts` |
| Messaging and notifications | `conversations`, `conversation_members`, `messages`, `notifications` |
| Gold and rewards | `wallet_accounts`, `gold_transactions`, `store_items`, `user_items`, `reward_definitions`, `reward_claims`, `gold_subscriptions` |

Important distinctions:

- The live Supabase schema is not the same as the legacy PHP database schema in `backend/database/schema.sql`. They use different identity and table structures and must not be treated as one interchangeable database.
- The current live table inventory does not prove that the Flutter app is connected to these tables.
- Zero rows means there are no production user/content records in these listed tables at this snapshot; it does not prove that every other Supabase subsystem is empty.

## 2. Migration history — highest-priority database process gap

The Supabase migration-listing tool returned **zero recorded migrations**.

This means the live schema currently exists without a recorded migration history visible to that tool. Before future schema changes, the team must establish a reviewed, reproducible baseline that accurately represents the existing live schema.

Required sequence before any DDL is approved:

1. Capture and inspect the existing schema, constraints, indexes, functions, triggers, policies, publications, and Storage policies.
2. Compare the live Supabase schema with repository SQL and prior design documents.
3. Generate a baseline only through the supported Supabase migration workflow, after checking the current CLI/tooling guidance.
4. Review the baseline carefully so it does not attempt to recreate or destructively alter existing objects when applied elsewhere.
5. Preserve a backup and agree on the target environment before applying any migration.
6. Keep the PHP database and Supabase migration histories separate.

Do not run `apply_migration`, `execute_sql` DDL, schema diff, or any migration workflow as part of this audit.

## 3. RLS and policy inventory

The live table listing reports RLS enabled on all 25 public tables.

A read-only catalog inspection found policies covering profile visibility, follow/block relationships, pages, posts, stories, likes, groups, channels, conversations, messages, notifications, wallet, rewards and subscriptions.

This is a positive structural baseline, not proof that every policy is correct. Before production, each policy must be reviewed against its exact business rule and tested with at least:
- unauthenticated access;
- the record owner;
- an unrelated authenticated user;
- an authorized group/page/conversation member;
- a blocked user;
- a manager/moderator where applicable.

Special review items:

- Verify every `UPDATE` policy has both a restrictive `USING` condition and a matching `WITH CHECK` condition.
- Verify membership policies cannot be used to self-assign elevated roles or join private spaces.
- Verify visibility policies consistently account for blocks, private accounts, accepted follows, and private group/channel membership.
- Verify report status and moderation actions are not writable by ordinary users.
- Never treat `TO authenticated` by itself as sufficient row authorization.
- Keep authorization decisions out of user-editable profile metadata.
- Any `SECURITY DEFINER` function needs a separate review of owner, search path, grants, body authorization, and exposed-schema reachability.

The current catalog contains three public functions observed in this snapshot:
- `claim_reward(p_reward_key text, p_request_id uuid)` — SECURITY INVOKER.
- `purchase_store_item(p_item_id uuid, p_request_id uuid)` — SECURITY INVOKER.
- `rls_auto_enable()` — SECURITY DEFINER; inspect its trigger context and privileges before modifying it.

## 4. Realtime and Storage

### Realtime

The current publication inspection lists:
- `public.messages`
- `public.notifications`

No other public tables were listed in `supabase_realtime` in this snapshot. Confirm whether other product areas need Realtime before adding publication membership. Realtime does not replace authorization or server-side message membership checks.

### Storage

Four buckets were found and all are private:
- `avatars`
- `post-media`
- `story-media`
- `chat-attachments`

Private buckets are the correct default. The previously identified media-access gap remains important: post/story media access must reflect the actual post/story visibility and viewer authorization. Do not make these buckets public as a shortcut. Prefer short-lived signed URLs only after server-side or policy-backed authorization has been established.

## 5. Advisor snapshot

The current project issue scan completed its security, performance, and health checks.

- No security findings were returned by this scan.
- One performance informational finding reports a missing covering index for the foreign key `reward_claims.reward_id`.
- Twenty-eight indexes were reported as unused.

Interpretation:
- The missing foreign-key index should be assessed and included in a future reviewed migration if appropriate.
- The 28 unused-index notices are not a reason to delete indexes now. The tables currently contain zero rows and may not have representative traffic; retain them until query workload and index purpose are understood.
- A clean security issue scan is not a penetration test, RLS test suite, or production certification.

## 6. Recommended order of database work

1. **Baseline and drift control:** establish the migration-history/baseline plan without applying it yet.
2. **Policy review:** inspect RLS policy definitions and grants table by table, especially membership, private content, blocks and moderation.
3. **Media authorization:** resolve viewer-aware post/story access and signed URL lifecycle.
4. **Messaging readiness:** confirm conversation membership, group conversation semantics, message pagination, attachment metadata, and delivery/read state.
5. **Gold ledger:** review transaction immutability, idempotency, atomic purchase/reward operations, server-only balance mutation, and payment callback trust.
6. **Auth identity bridge:** keep PHP JWT and Supabase Auth separate; implement identity mapping only after verified proof and explicit approval.
7. **Operational readiness:** backup/restore plan, monitoring, rate limits, retention, data export/deletion, and incident response.

## 7. Tomorrow's recommended focus

Prioritize database design and static review over further game feature expansion for the next work session. The two approved games already have substantial source implementation, while the online product depends on a reliable database/auth foundation.

A safe next session can complete:
- schema-to-feature mapping;
- migration-baseline plan;
- RLS policy review checklist;
- media authorization contract;
- messaging and Gold data-flow diagrams.

Do not mutate the live database until the project owner explicitly lifts the hold and approves the exact change set. The games can continue with non-runtime source review after the database foundation plan is clear.

## 8. Non-actions

This audit performed read-only metadata/catalog queries only. It did not insert, update, or delete rows; create or alter tables, indexes, policies, functions, buckets, or publications; apply migrations; configure Auth; deploy Edge Functions; or run tests/builds.
