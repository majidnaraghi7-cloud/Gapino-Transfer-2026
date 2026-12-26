# Supabase RLS and Privilege Review Matrix

**Project:** Gapino  
**Project ref:** `jibcjtvvzkixdcxzpzkm`  
**Review date:** 2026-12-26  
**Scope:** Read-only inspection of live PostgreSQL catalogs. No schema, policy, grant, function, trigger, or data changes were made.

## 1. Executive summary

The live `public` schema has RLS enabled on the 25 application tables observed in the database readiness review. Existing policies generally target `authenticated` and use `auth.uid()` plus ownership, membership, visibility, or manager checks.

The main finding from this pass is not a missing RLS flag. It is **excessive table-level privileges** granted to client roles:

- `anon` has `REFERENCES`, `TRIGGER`, and `TRUNCATE` on 4 tables: `blocks`, `follows`, `profiles`, and `reports`.
- `authenticated` has those same three privileges on 18 tables: `blocks`, `channel_members`, `channel_posts`, `channels`, `conversation_members`, `conversations`, `follows`, `group_members`, `groups`, `messages`, `notifications`, `page_members`, `pages`, `post_likes`, `posts`, `profiles`, `reports`, and `stories`.

RLS does not replace SQL grants. In particular, table-level `TRUNCATE` is not filtered by row-level policies. These grants should be treated as unnecessary until a documented application requirement proves otherwise. This catalog finding does not by itself prove that a public API route exposes a truncate operation; it identifies excessive database-role authority that should be reduced before production exposure.

## 2. Review matrix

| Area | Observed state | Assessment | Follow-up |
|---|---|---|---|
| RLS enablement | All 25 public application tables were reported RLS-enabled in the readiness audit. | Positive baseline; policy behavior still requires tests. | Preserve RLS on every exposed table and include assertions in migration tests. |
| Policy roles | Policies observed in `pg_policies` target `authenticated`; no `anon` policy was present in the returned policy inventory. | Consistent with a sign-in-required social app, subject to intended public-read requirements. | Confirm whether signed-out visitors should ever read public profiles/content; if yes, define narrowly scoped `anon` policies and grants. |
| Ownership | Profiles, posts, stories, pages, channels, groups, follows, blocks and reports use owner/participant checks. | Directionally sound. | Verify every update policy prevents changing ownership or protected role/status columns. |
| Membership | Messaging, group and channel policies use membership and manager helper predicates. | Stronger than role-only authorization. | Test non-member denial, removed-member denial, manager transitions, and cross-conversation access. |
| UPDATE checks | Many update policies include both `USING` and `WITH CHECK`. | Positive pattern. | Specifically test mutable foreign keys, author IDs, owner IDs, role and status columns. |
| Client grants | Excess `TRUNCATE`, `TRIGGER`, and `REFERENCES` grants exist as listed above. | **High-priority least-privilege cleanup.** RLS does not constrain TRUNCATE. | Prepare a reviewed grant matrix; revoke unnecessary privileges in a future migration only after confirming app requirements and backup. |
| Private schema | `anon` has no USAGE on `private`; `authenticated` has USAGE. | Appropriate separation for client-facing helpers. | Keep private schema unexposed and review every callable helper's EXECUTE grant. |
| SECURITY DEFINER helpers | Private SECURITY DEFINER functions inspected in the catalog use `search_path = pg_catalog, pg_temp`; function ACLs do not show PUBLIC execution. | Good hardening signals. | Review each function body and callers; retain explicit EXECUTE grants only where policies or client operations require them. |
| Event trigger | Enabled `ensure_rls` event trigger invokes `public.rls_auto_enable()` for table-creation DDL tags. | Useful guardrail, not a substitute for grants/policies. | Preserve and include in schema baseline; confirm future partition/table creation behavior. |

## 3. Function and schema findings

The following functions were identified as SECURITY DEFINER in the private schema. The inspected catalog records show owner `postgres` and `search_path = pg_catalog, pg_temp`:

- Internal trigger functions: `add_channel_owner`, `add_group_owner`, `bootstrap_conversation`, `create_profile_wallet`, `enforce_conversation_member_limit`, `guard_channel_roles`, `guard_group_roles`, `handle_new_auth_user`, `notify_conversation_message`, and `set_follow_status`.
- Privileged helper functions granted to `authenticated`: `can_manage_channel`, `can_manage_group`, `can_manage_page`, `is_channel_member`, `is_conversation_member`, `is_group_member`, `is_page_member`, and `is_profile_public`.
- Gold/reward functions granted to `authenticated`: `claim_reward` and `purchase_store_item`.
- Internal wallet functions `ensure_wallet` and `grant_gold` have catalog ACLs limited to `postgres`.

The `anon` role has no USAGE on the `private` schema; `authenticated` does. The public wrappers `public.claim_reward` and `public.purchase_store_item` are SECURITY INVOKER wrappers; their inspected routine grants include `authenticated` and `postgres`, not `anon`.

The event trigger `ensure_rls` is enabled and owned by `postgres`. Its event tags cover `CREATE TABLE`, `CREATE TABLE AS`, and `SELECT INTO`; the associated function is SECURITY DEFINER with a restricted search path.

These are catalog-level observations. The complete behavioral safety of each function still depends on its full body, input validation, transaction behavior, and the policies on every table it touches.

## 4. Priority remediation plan (design only)

1. **P0 — Privilege minimization:** produce an explicit per-table matrix of required operations for `anon`, `authenticated`, and server-only roles. Remove `TRUNCATE`, `TRIGGER`, and `REFERENCES` from client roles unless a documented requirement exists.
2. **P1 — RLS behavior tests:** add database tests for owner, unrelated authenticated user, group/channel/conversation member, removed member, manager, and unauthenticated caller. Include both allowed and denied cases.
3. **P1 — Sensitive-field integrity:** test attempts to reassign `user_id`, `owner_id`, `author_id`, role, membership status, wallet balance, transaction amount, and moderation state.
4. **P1 — SECURITY DEFINER review:** inspect every function body, effective EXECUTE grants, schema USAGE, and trigger invocation path. Ensure user identity comes from trusted `auth.uid()`, not caller-supplied user IDs.
5. **P2 — Public content decision:** explicitly decide which content, if any, is readable without login; do not add broad `anon` policies by default.
6. **P2 — Reproducibility:** capture the complete schema, grants, policies, triggers, functions, indexes, publication and Storage policies into a reviewed migration baseline before making live changes.

## 5. Important limits

- This was a read-only catalog review, not a penetration test.
- No RLS test suite was run. The user's standing instruction to defer tests and execution remains in force.
- No SQL grants, policies, functions, triggers, tables, or data were changed.
- The previous readiness review found zero recorded migrations. A reproducible baseline is still a prerequisite for safe future schema changes.
- Do not apply the proposed privilege cleanup until the full access matrix is reviewed, backup status is confirmed, and the user explicitly authorizes the live change.

## 6. Documentation basis

The review follows the current Supabase Row Level Security guidance: table grants and RLS policies are separate controls; policies do not revoke grants; UPDATE needs a matching SELECT policy; UPDATE policies should protect both existing and resulting rows; and exposed-schema tables should be secured with least-privilege grants and operation-specific policies.

- https://supabase.com/docs/guides/database/postgres/row-level-security
