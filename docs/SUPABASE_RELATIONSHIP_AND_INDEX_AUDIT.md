# Supabase Relationship and Index Audit

**Project:** Gapino (`jibcjtvvzkixdcxzpzkm`)  
**Branch:** `design/no-ci-completion`  
**Review type:** Read-only PostgreSQL catalog inspection  
**Review date:** 2026-12-26

## Scope and safety boundary

This review inspected PostgreSQL foreign-key constraints, primary/unique/check constraints, index definitions, function execute ACLs, and non-internal triggers. It did not insert, update, or delete data; execute DDL; change grants or policies; apply migrations; run application tests; or build an APK.

The inspected public tables currently report zero rows. Consequently, this is a structural review, not a workload benchmark. No index should be removed or added solely from this empty-database snapshot.

## Relationship and foreign-key summary

The catalog reports **39 foreign-key constraints** in the public schema. **38** have a valid index whose leading key columns match the referencing foreign-key columns. One foreign key has no such index:

| Table | Foreign key | Referenced table | Finding |
|---|---|---|---|
| `reward_claims` | `(reward_id)` | `reward_definitions(id)` | No index begins with `reward_id`. The existing unique index `(user_id, reward_id, period_key)` cannot efficiently serve a lookup by `reward_id` alone. |

### Recommendation

Before production traffic, evaluate a non-unique B-tree index on `reward_claims(reward_id)`. It can help joins and parent-row delete/update checks for the `ON DELETE RESTRICT` foreign key. Confirm with representative query plans and write-volume measurements after data exists. **No index has been created.**

The remaining foreign keys have matching leading-column indexes, including the messaging, group/channel membership, social, wallet, subscription, purchase, and user-item relationships.

## Important relational constraints confirmed

### Messaging

- `conversation_members` primary key: `(conversation_id, user_id)`; reverse lookup index: `(user_id, conversation_id)`.
- `messages` has foreign keys to conversations, sender profiles, and optional reply-to messages.
- Message history index: `(conversation_id, created_at DESC)`.
- Sender history index: `(sender_id, created_at DESC)`.
- Reply lookup uses a partial index on `reply_to_id` where it is not null.
- Conversation kind is constrained to `direct` or `group`; a separate check enforces that group conversations have a group id and direct conversations do not.
- `conversations_group_id` is unique, preventing more than one conversation row from pointing to the same non-null group.

### Wallet, Gold, rewards, and store

- `wallet_accounts` uses `user_id` as its primary key and enforces non-negative balance.
- `gold_transactions` has a per-user idempotency unique key and a user/time history index. Checks reject zero amounts and negative resulting balances; a trigger prevents update/delete of ledger rows.
- `reward_claims` enforces uniqueness of `(user_id, reward_id, period_key)`, supporting one claim per user/reward/period. Its user/time index supports claim history.
- `store_items.sku` is unique.
- `user_items` primary key `(user_id, item_id)` prevents duplicate ownership; a reverse `(item_id, user_id)` index supports item-side lookups.
- Gold subscription lookup has an index on `(user_id, status, ends_at DESC)`; plan/status and date-range checks are present.

## Index observations

- Messaging has dedicated indexes for conversation timelines, sender timelines, and reply references.
- Notifications have a user/time index and a partial unread index on `(user_id, created_at DESC)` where `read_at IS NULL`. These serve different query shapes; retain both pending real workload evidence.
- Membership join tables generally have a composite primary key in one access direction and a reverse index for the other direction.
- The previously observed advisor note about a missing covering index on `reward_claims.reward_id` is consistent with this relationship audit. The separate foreign-key audit confirms it is the only public FK without a matching leading-column index.
- The database has many indexes relative to its current zero-row state. Do not remove the previously identified unused indexes until production-like traffic and query statistics exist.

## Trigger inventory notes

Catalog inspection confirms triggers for:
- Auth user creation to profile bootstrap.
- Profile wallet creation.
- Conversation creator membership bootstrap and direct-conversation member-limit enforcement.
- Message preparation and message-to-notification fan-out.
- Group/channel owner membership and role guards.
- Follow-status normalization.
- Gold transaction immutability.
- Updated-at maintenance on relevant entities.

These trigger paths are security- and correctness-sensitive. Their function bodies, execution ownership, `search_path`, and grants should be included in a future reviewed baseline. This document does not change or certify their runtime behavior.

## Function execution privileges

The inspected function ACLs show the internal `private` helper functions are not executable by `anon`; only selected membership/authorization helpers and the reward/purchase wrappers are executable by `authenticated`. The public `claim_reward` and `purchase_store_item` wrappers are `SECURITY INVOKER` and are granted to `authenticated`, not `anon`. The `private` implementations are `SECURITY DEFINER` and have explicit restricted ACLs. This is a catalog-level observation, not a penetration test.

## Follow-up sequence (design only)

1. Capture a reproducible schema baseline because the migration history previously returned zero recorded migrations.
2. Review complete definitions and ownership of all trigger functions, especially message notification fan-out, membership bootstrap, and role guards.
3. Review query plans after representative data and real query patterns are available.
4. Consider the `reward_claims(reward_id)` index through a reviewed migration only after approval and backup.
5. Keep all live DDL, grants, policy changes, and migrations blocked until explicitly authorized.

## Verification limits

This review used read-only catalog queries and the Supabase table metadata tool. No SQL write or DDL was issued. No application execution, Flutter analysis/test, CI workflow, or APK build was run.
