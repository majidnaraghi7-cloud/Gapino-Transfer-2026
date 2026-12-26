# Supabase Trigger and Function Static Review

**Project:** Gapino  
**Project ID:** `jibcjtvvzkixdcxzpzkm`  
**Review date:** 2026-12-26  
**Scope:** Read-only catalog inspection of function definitions, function ACLs, row-trigger attachments, and selected integrity constraints.  
**Branch:** `design/no-ci-completion`

## Executive summary

The reviewed database has a reasonably consistent separation between public RPC wrappers and internal functions in the non-exposed `private` schema. The inspected functions are owned by `postgres`; the SECURITY DEFINER functions in `private` use a restricted `search_path` of `pg_catalog, pg_temp`; and the inspected function ACLs do not grant EXECUTE to `PUBLIC` or `anon`. Authenticated execution is granted only to the intended membership helpers and the reward/purchase entry points.

However, the static review identified a high-priority function-resolution concern: multiple private functions call `auth.uid()` without schema qualification while their function-level `search_path` excludes the `auth` schema. This earlier interpretation has been withdrawn after re-reading the live definitions: the calls are schema-qualified, so the restricted search path does not cause this resolution problem.

A second issue is a concurrency/idempotency weakness in the gold grant and store purchase flows: both check for an existing idempotency key before acquiring the wallet row lock, and neither repeats that check after obtaining the lock. Concurrent retries with the same key can therefore reach the unique constraint and fail with a uniqueness error rather than returning the prior result.

## Positive findings

- Private SECURITY DEFINER functions are owned by `postgres` and have `search_path=pg_catalog, pg_temp`.
- Private functions are not executable by `anon` or `PUBLIC` according to the effective privilege checks. Authenticated users can execute only the intended helper functions and the two internal reward/purchase functions.
- Public RPC wrappers `public.claim_reward` and `public.purchase_store_item` are SECURITY INVOKER, and their effective EXECUTE privileges are limited to `authenticated` and `postgres`.
- `claim_reward` derives the user identity from the authentication context, requires a request ID, and uses the unique claim key `(user_id,reward_id,period_key)` to prevent duplicate period claims.
- `purchase_store_item` derives the user identity from the authentication context, locks the wallet row, checks the active catalogue item and available balance, and writes the ownership and transaction records in the same function transaction.
- Gold transaction history has a BEFORE UPDATE OR DELETE trigger that rejects mutation. Wallet balance and transaction constraints include non-negative balance checks, non-zero transaction amount, and a unique `(user_id,idempotency_key)` key.
- Message preparation is a BEFORE INSERT OR UPDATE trigger; notification fan-out is an AFTER INSERT trigger. The trigger catalog shows both enabled.
- Profile creation provisions a wallet through an AFTER INSERT trigger. Group and channel creation provision an owner membership through AFTER INSERT triggers. Conversation creation provisions the creator membership through an AFTER INSERT trigger.
- The inspected row triggers are enabled.

## Correction to the earlier search_path concern — not substantiated

A fresh read of the live definitions for the affected functions shows that the calls are schema-qualified as `auth.uid()` (for example, `(select auth.uid())` or `auth.uid()`). PostgreSQL resolves this through the explicitly named `auth` schema; the function-level `search_path=pg_catalog, pg_temp` does not prevent resolution of a schema-qualified call.

Accordingly, the earlier statement that these functions may fail because `auth` is absent from `search_path` was incorrect and is withdrawn. This is not a confirmed defect and should not be used as a reason to alter function search paths or rewrite these calls.

The restricted search path remains a positive SECURITY DEFINER hardening measure. Continue to review every object reference and dynamic SQL statement for explicit qualification, but do not change the current path merely to include `auth`.

The inspected public RPC wrappers `public.claim_reward(text, uuid)` and `public.purchase_store_item(uuid, uuid)` are SECURITY INVOKER SQL wrappers and call their corresponding `private` functions with schema-qualified names. The private implementation functions are SECURITY DEFINER and retain the restricted search path.

## Concurrency finding: idempotency check occurs before wallet lock

### `private.grant_gold(...)`

The function first checks whether `(user_id,idempotency_key)` already exists, then obtains the wallet row lock and later inserts the transaction. Two concurrent calls using the same user and key can both pass the initial existence check. The wallet lock serializes their later work, but the second call does not re-check the key after waiting; it may hit `gold_tx_user_idempotency_unique` and abort.

### `private.purchase_store_item(uuid, uuid)`

The purchase function has the same ordering: it checks the idempotency key before locking the wallet, then writes the transaction after the lock. Concurrent retries with the same key can similarly reach the unique constraint instead of returning the prior outcome.

**Recommended design correction (not applied):** after obtaining the per-user wallet lock, re-check the idempotency key and return the recorded result if present. Preserve atomicity between wallet changes, ownership writes, and transaction insertion. Consider explicitly defining the response for an already-owned item and for a retried request whose original outcome is unavailable.

## Trigger attachment review

The catalog showed the following important trigger relationships:

- `auth.users`: AFTER INSERT `private.handle_new_auth_user()` creates a profile using display-name metadata, with a fallback label.
- `profiles`: AFTER INSERT `private.create_profile_wallet()` provisions a zero-balance wallet; BEFORE UPDATE updates `updated_at`.
- `groups` / `channels`: AFTER INSERT owner-membership triggers; BEFORE INSERT OR UPDATE role guards on their membership tables.
- `conversations`: AFTER INSERT `private.bootstrap_conversation()` adds the creator as owner.
- `conversation_members`: BEFORE INSERT `private.enforce_conversation_member_limit()` locks the conversation row, enforces the direct-conversation member cap, and checks block relationships.
- `messages`: BEFORE INSERT OR UPDATE `private.prepare_message()` blocks client-created system messages, prevents edits to selected identity fields, sets `edited_at`, and checks that a reply target belongs to the same conversation. AFTER INSERT `private.notify_conversation_message()` fans out notifications to eligible non-sender members, excluding muted members and inactive group members.
- `follows`: BEFORE INSERT `private.set_follow_status()` selects accepted/pending status from the target profile visibility.
- `gold_transactions`: BEFORE UPDATE OR DELETE immutable-history guard.
- `posts`, `pages`, `groups`, `channels`, `channel_posts`, and `profiles`: BEFORE UPDATE timestamp trigger.

## Additional review notes

1. `private.handle_new_auth_user()` uses `raw_user_meta_data.display_name` only to populate a display label. It should remain presentation-only and must not become an authorization source.
2. `private.guard_group_roles()` and `private.guard_channel_roles()` compare role changes against the current owner ID. Review ownership-transfer and owner-membership reassignment cases explicitly in staging; this static pass did not prove every possible RLS/trigger interaction.
3. `private.enforce_conversation_member_limit()` locks the parent conversation row before counting direct-conversation members, which is a useful serialization measure for concurrent inserts.
4. The notification trigger checks group membership status and mute time, but it is not a push-delivery mechanism. External push delivery, retries, and deduplication require a separate worker/outbox design if push notifications are required.
5. `public.rls_auto_enable()` is a SECURITY DEFINER event-trigger function with a restricted search path and postgres-only effective execution. Its event-trigger behavior was previously observed in the catalog; this review did not exercise DDL events.

## Required follow-up sequence

1. Correct schema qualification of `auth.uid()` in the affected private functions in a reviewed migration.
2. Correct the idempotency race by checking the transaction key after acquiring the wallet lock, while retaining a single atomic transaction.
3. Review role-guard behavior for ownership transfer, reassignment, and creator authorization against the corresponding RLS policies.
4. In a staging project, test authenticated and unauthenticated calls, role changes, group/channel creation, concurrent duplicate reward claims, concurrent duplicate purchases, and concurrent wallet credits.
5. Capture a reproducible schema baseline and migration history before applying any production DDL; the earlier audit found no recorded migrations despite the existing live schema.

## Limitations

This document is based on static catalog and function-definition inspection only. It is **not** a runtime test, penetration test, RLS policy proof, concurrency test, or production-readiness certification. No function was executed for behavioral testing. No SQL mutation, DDL, migration, grant, revoke, or database configuration change was performed. No app execution, Flutter analysis/test, or APK build was performed.
