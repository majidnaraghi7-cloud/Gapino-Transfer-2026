# Supabase RLS and Trigger Cross-Review

**Project:** Gapino  
**Project ID:** `jibcjtvvzkixdcxzpzkm`  
**Review date:** 2026-12-26  
**Branch:** `design/no-ci-completion`  
**Method:** Read-only inspection of `pg_policies`, table/column privileges, constraints, trigger attachments, and previously inspected function definitions.

## Executive summary

This review compares row-level security (RLS) policies with the trigger/function behavior for groups, channels, conversations, messages, profiles, follows, and wallet-related records.

The most important confirmed issue remains the previously documented function-resolution concern: several private SECURITY DEFINER helpers and business functions call `auth.uid()` without schema qualification even though their function-level search path is restricted to `pg_catalog, pg_temp`. RLS policies for groups, channels, and messaging call these helpers, so the issue can affect normal access checks and owner bootstrap flows.

A potentially risky UPDATE policy on `conversation_members` was also examined. It allows a user to update their own membership row while checking only that `user_id` remains their own ID. However, the effective privilege check shows that `authenticated` currently has **no table-level UPDATE privilege** on `conversation_members`. Therefore, this policy is not currently reachable through ordinary authenticated SQL/Data API access. It remains a latent policy-design weakness if UPDATE is granted later.

The same privilege check found no table-level UPDATE privilege for `authenticated` on `group_members`, `channel_members`, or `messages`. Corresponding UPDATE policies exist but cannot currently be used by that role through normal table UPDATE statements. This may be intentional hardening, but it also means direct client-side edit/update features require a separately reviewed server-side/RPC design or an explicit future privilege decision.

## Confirmed findings

### 1. High priority: helper functions used by RLS inherit the auth.uid() resolution concern

RLS policies call the following private helpers:

- `private.is_group_member(uuid)`
- `private.can_manage_group(uuid)`
- `private.is_channel_member(uuid)`
- `private.can_manage_channel(uuid)`
- `private.is_conversation_member(uuid)`

These helper definitions call `auth.uid()` without schema qualification while the configured function search path is `pg_catalog, pg_temp`. The same issue exists in role-guard and financial functions documented in `SUPABASE_TRIGGER_FUNCTION_STATIC_REVIEW.md`.

**Impact:** group/channel visibility and management checks, conversation membership checks, message SELECT/INSERT checks, and group/channel role validation may fail during function execution. Group/channel creation also invokes an AFTER INSERT owner-membership trigger, which inserts a membership row and invokes the corresponding BEFORE INSERT role guard.

**Recommendation (not applied):** schema-qualify the identity function as `auth.uid()` in every affected private function while preserving the restricted search path. Validate in staging with authenticated and unauthenticated sessions before production rollout.

### 2. Latent policy weakness: conversation_members self-update

The policy `conversation_members_update_self_read` is defined as:

- `USING (user_id = auth.uid())`
- `WITH CHECK (user_id = auth.uid())`

It does not constrain `conversation_id` or `role`. The table allows the role values `owner` and `member`. If authenticated UPDATE privilege were later granted, a user could potentially move their own membership row to another conversation or change their role while retaining their own `user_id`. There is no BEFORE UPDATE trigger on `conversation_members` in the inspected trigger catalog; the direct-conversation member-limit trigger is BEFORE INSERT only.

**Current effective exposure:** the privilege check returned `authenticated_can_update_conversation_members = false`. Therefore this policy is not currently usable by the authenticated role through ordinary table UPDATE. Treat it as a latent unsafe policy that must be corrected before any future UPDATE grant.

**Recommendation (not applied):** if self-service mute/archive/read-state updates are required, use column-level grants or a narrowly scoped RPC that permits only those fields. Do not grant broad UPDATE on the membership table. If role or membership reassignment is ever supported, make it a separate manager-authorized operation with explicit old/new conversation and role checks.

### 3. UPDATE policies exist but authenticated lacks table UPDATE privilege

Effective privilege checks returned:

| Table | Authenticated UPDATE privilege |
|---|---:|
| `conversation_members` | No |
| `group_members` | No |
| `channel_members` | No |
| `messages` | No |

This means the corresponding RLS UPDATE policies are not sufficient to make these operations available. RLS is row filtering, not a substitute for SQL privileges.

**Recommendation:** decide the intended product behavior before changing grants. For message edits, membership settings, and moderation actions, prefer narrowly scoped RPCs or carefully limited column privileges. Do not broaden table-level UPDATE solely to make an interface work.

### 4. Group and channel owner bootstrap depends on role guards

The catalog shows:

- `groups` AFTER INSERT `private.add_group_owner()`
- `channels` AFTER INSERT `private.add_channel_owner()`
- `group_members` and `channel_members` BEFORE INSERT OR UPDATE role guards

The owner-creation functions insert an `owner` membership row. The guards permit assignment of owner/admin roles only when `auth.uid()` matches the parent group's/channel's owner ID. The parent insert RLS policies require `owner_id = auth.uid()`.

This is a coherent authorization design in principle, but the unqualified `auth.uid()` issue above can disrupt the trigger chain. Ownership transfer and owner replacement behavior should be explicitly designed and staged before any such feature is enabled.

### 5. Conversation and message access model

- Conversation creation requires `created_by = auth.uid()`; direct conversations require `group_id IS NULL`, and group conversations require membership in the referenced group.
- An AFTER INSERT trigger adds the creator as conversation owner.
- Direct-conversation member insertion is limited to two members by a BEFORE INSERT trigger that locks the parent conversation row. The trigger also checks block relationships.
- Message INSERT policy requires `sender_id = auth.uid()` and `private.is_conversation_member(conversation_id)`.
- Message SELECT policy requires conversation membership.
- The message preparation trigger blocks client-created system messages, prevents changes to selected identity fields, validates reply targets against the same conversation, and sets `edited_at` on update.
- Notification fan-out is an AFTER INSERT trigger and excludes the sender, muted recipients, and inactive group members.

The membership helper dependency means message policies are affected by the auth.uid() resolution issue. Also, because authenticated has no UPDATE privilege on `messages`, the current sender UPDATE policy does not enable direct client-side edits.

### 6. Follow request consistency

The INSERT policy requires the follower to be the current user, computes the expected pending/accepted state from target profile visibility, and rejects existing block relationships. A BEFORE INSERT trigger independently sets the follow status based on profile visibility.

This is useful defense in depth for insertion. The separate UPDATE policy permits the followed user to update a follow row while checking only that `followed_id` remains the current user. Review whether fields such as `follower_id` should be immutable on UPDATE before granting or relying on additional UPDATE privileges. This review did not establish the effective UPDATE privilege for `follows`.

## Financial data cross-check

- Wallet SELECT is restricted to the authenticated user's own `user_id`.
- Gold transaction SELECT is restricted to the authenticated user's own records.
- Reward claim SELECT and owned-item SELECT are similarly self-scoped.
- No direct client INSERT/UPDATE policies were observed for wallet balances or gold transaction history in the reviewed policy set.
- The gold transaction immutable trigger rejects UPDATE and DELETE.
- Reward claim and store purchase mutations are exposed through authenticated public SECURITY INVOKER wrappers that call private SECURITY DEFINER implementations.

The previously documented idempotency race and unqualified `auth.uid()` concern remain open; no changes were made.

## Recommended remediation order

1. Fix schema qualification of `auth.uid()` in all affected private helpers, guards, and business functions.
2. In staging, verify group/channel creation and owner membership bootstrap, role assignment, group/channel visibility, conversation membership, and message read/send behavior.
3. Replace or tighten `conversation_members_update_self_read` before any future UPDATE privilege is granted; prefer narrowly scoped self-service fields.
4. Decide whether message edits and membership updates should be supported directly or only through dedicated RPCs. Do not grant broad table UPDATE without a field-level threat review.
5. Review `follows_update_recipient` for immutable identity fields and determine the actual effective UPDATE privilege before enabling recipient-side status changes.
6. Add concurrency tests for direct conversation membership and financial idempotency in a staging project.
7. Reconcile live schema and policies with a reproducible migration baseline before any production DDL.

## Limitations and change status

This is a static catalog and policy-definition review only. It is not a runtime test, penetration test, proof of exploitability, or complete authorization certification. Effective privileges were checked for the named tables, but no authenticated API request or SQL mutation was executed. No SQL mutation, DDL, migration, GRANT, REVOKE, policy change, trigger change, or function change was performed. No app execution, Flutter analysis/test, or APK build was performed.
