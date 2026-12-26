# Gapino — Live RLS Helper Functions and Constraint Audit

**Date:** 2026-12-26  
**Project:** `jibcjtvvzkixdcxzpzkm`  
**Method:** Read-only inspection of live `pg_proc`, function definitions/ACLs, `information_schema.columns`, and `pg_constraint`. No database changes, tests, or application execution.

## Executive summary

Nine RLS-related helper/trigger functions were inspected: eight boolean authorization helpers and the follow-status trigger. Their catalog configuration has several positive hardening properties:

- The inspected functions are in the non-exposed `private` schema.
- They are SECURITY DEFINER, owned by `postgres`, and pin `search_path` to `pg_catalog, pg_temp`.
- Authorization helpers call `(select auth.uid())` and schema-qualify referenced public tables.
- The inspected helper ACLs grant EXECUTE to `authenticated` and `postgres`; no PUBLIC/anon execution was shown. The trigger function `set_follow_status()` is postgres-only.

The main semantic gap is that these helpers do **not** incorporate bilateral block checks. They answer membership/visibility/management questions, not whether the current relationship is permitted after a block. That is consistent with the earlier policy audit: block enforcement is explicit in profile SELECT and follow INSERT, but is not consistently present in content and messaging policies.

## Function-by-function observations

| Function | Behavior observed | Assessment |
|---|---|---|
| `private.is_profile_public(uuid)` | Returns true when the profile row exists and visibility is public. | Narrow helper; does not check blocks or viewer identity. Callers must add those predicates where required. |
| `private.is_conversation_member(uuid)` | Requires a conversation_members row for auth.uid(); for group conversations also requires active group membership. | Direct-conversation membership has no bilateral-block condition. Group path checks active group membership. |
| `private.is_group_member(uuid)` | Requires current user's group_members row with status active. | Good status-aware membership predicate; no block relationship check. |
| `private.can_manage_group(uuid)` | Requires active group_members row with owner/admin role. | Good active-status and role check; no block check. |
| `private.is_channel_member(uuid)` | Requires current user's channel_members row with status active. | Good status-aware membership predicate; no block check. |
| `private.can_manage_channel(uuid)` | Requires active channel_members row with owner/admin role. | Good active-status and role check; no block check. |
| `private.is_page_member(uuid)` | Requires a page_members row for current user or page ownership. | The live `page_members` table has no status column, so there is no status predicate to omit. No block check. |
| `private.can_manage_page(uuid)` | Requires page ownership or page_members role=admin. | The live `page_members` table has no status column. No block check. |
| `private.set_follow_status()` | Trigger sets status to accepted for public profiles and pending for non-public profiles. | Trigger does not check blocks; the follow INSERT RLS WITH CHECK does. Preserve that defense in depth and test the combined path later. |

## Relevant live constraint observations

### Blocks

- Primary key is `(blocker_id, blocked_id)`.
- Check constraint rejects self-blocks.
- Both endpoints reference profiles with ON DELETE CASCADE.

This is a sound relational baseline for a directed block relationship.

### Membership

- Group and channel membership tables constrain role and status to enumerated values.
- Their primary keys are `(group_id, user_id)` and `(channel_id, user_id)`.
- Both membership tables include active/invited/muted/banned states.
- `conversation_members` has role owner/member but no status column.
- `page_members` has role editor by default but no status column.

The helper functions correctly require active state for group/channel membership and manager checks. The absence of status in conversation/page membership is a product-model decision to confirm, not automatically a defect.

### Reports — correction and precision

The live reports table has:
- `status` default `pending`;
- a CHECK allowing `pending`, `reviewing`, `resolved`, and `rejected`;
- a CHECK restricting target_type to user/post/story/message/group/channel;
- reason length 3–80 and details length at most 1000;
- nullable `target_id` and nullable `target_user_id`.

However, the inspected constraints do **not** enforce that a new report starts as pending, nor that exactly one target field is populated consistently with target_type. Because the INSERT RLS policy only binds reporter_id to auth.uid(), an authenticated caller may be able to submit an allowed non-pending status or inconsistent target fields if table grants permit direct INSERT. The status CHECK restricts the vocabulary, but it is not a moderation authorization rule.

Recommended design: force initial status to pending at the database boundary (e.g. trigger or server-only insert path), and add a target-shape invariant mapping user reports to target_user_id and content/entity reports to target_id. Reserve all moderation status transitions for an explicitly authorized server-side workflow with audit history.

## Priority conclusions

1. **P0 — Block-aware authorization:** add a consistent relationship predicate or policy composition for posts, stories, likes, direct conversations and message interactions. Do not assume membership helpers imply no block.
2. **P0 — Reports write boundary:** force pending status for reporter submissions and enforce target-field consistency; moderator status changes must be server-authorized and auditable.
3. **P1 — Like visibility:** make post_likes SELECT/INSERT inherit effective parent-post access and block behavior.
4. **P1 — Direct-message initiation:** enforce bilateral blocks/privacy/rate controls at creation and participant insertion, not only at message read/send.
5. **P1 — Membership state model:** confirm whether conversation_members and page_members intentionally have no status field; if removals/bans are required, define the state model before implementation.
6. **P2 — Recheck function callers and grants:** inspect every policy/trigger caller, including public wrappers, and ensure no alternate route bypasses these checks.

## Limits and hold

This is static catalog/function-definition review, not a penetration test or RLS behavior test. The live public tables were previously reported empty, so no representative user data or workload exists for behavioral validation. Do not make live changes or run tests until the user's explicit hold is lifted. No schema, function, policy, trigger, grant, data, migration, app, or workflow was changed/run.
