# Gapino — Live Effective Table Privilege Audit

**Review date:** 2026-12-26  
**Supabase project:** `jibcjtvvzkixdcxzpzkm`  
**Branch:** `design/no-ci-completion`  
**Method:** read-only PostgreSQL privilege catalog checks (`has_table_privilege`, `aclexplode`, schema privileges and function EXECUTE checks). No grants, revokes, DDL, DML, migrations, tests or builds were performed.

## 1. Executive finding

The live catalog confirms that several application-facing roles have effective table privileges that are broader than ordinary row-level application operations require. Most importantly, `authenticated` has effective `TRUNCATE`, `TRIGGER` and `REFERENCES` privileges on 18 of the 25 public application tables. `anon` has the same three privileges on four public tables. These are not row-level privileges and are not constrained by RLS in the same way as SELECT/INSERT/UPDATE/DELETE.

The ACL expansion query identifies `postgres` as the grantor for the surfaced TRUNCATE/TRIGGER/REFERENCES ACL entries. This is therefore not merely an inherited role-membership artifact in the inspected ACL. The role-level `has_table_privilege` checks independently confirm the effective privileges.

**Severity:** high-priority least-privilege configuration concern. This is not proof that an unauthenticated or authenticated user can execute arbitrary SQL through the Supabase Data API. PostgREST does not expose arbitrary SQL statements as a normal table API. The risk is that if any SQL-capable path, exposed privileged function, compromised credential, or future integration executes as these roles, these grants exceed the intended application permissions. RLS does not neutralize TRUNCATE.

## 2. Effective privilege counts

Counts are across the 25 public base tables. A positive count means `has_table_privilege(role, table, privilege)` returned true.

| Role | SELECT | INSERT | UPDATE | DELETE | TRUNCATE | TRIGGER | REFERENCES |
|---|---:|---:|---:|---:|---:|---:|---:|
| anon | 0 | 0 | 0 | 0 | 4 | 4 | 4 |
| authenticated | 25 | 16 | 5 | 14 | 18 | 18 | 18 |
| service_role | 0 | 0 | 0 | 0 | 25 | 25 | 25 |

The service-role results reflect explicit/effective object grants in this catalog snapshot; `service_role` also has the platform role attribute `BYPASSRLS`. It must remain server-only and must never be placed in a mobile client.

## 3. Exact public tables with TRUNCATE

### anon — 4 tables

- `blocks`
- `follows`
- `profiles`
- `reports`

### authenticated — 18 tables

- `blocks`
- `channel_members`
- `channel_posts`
- `channels`
- `conversation_members`
- `conversations`
- `follows`
- `group_members`
- `groups`
- `messages`
- `notifications`
- `page_members`
- `pages`
- `post_likes`
- `posts`
- `profiles`
- `reports`
- `stories`

### service_role — all 25 public tables

All public application tables returned effective TRUNCATE for `service_role`, including the Gold wallet, transaction, reward and store tables. This role is expected to be highly privileged for backend use; protect its secret and restrict it to trusted server-side workloads.

## 4. Why RLS does not solve this

PostgreSQL's TRUNCATE privilege is a table-level privilege and TRUNCATE is not governed by row-level security policies. Therefore, a role that can execute SQL as `authenticated` or `anon` and holds TRUNCATE on a table is not limited to its own rows by the table's RLS policy for that operation.

The same principle applies to table-level TRIGGER and REFERENCES privileges: they are separate from row predicates. In the current application model, these privileges are not needed by ordinary end users to read their own records, create their own posts/messages, or manage their own membership rows through normal DML.

The live `anon`, `authenticated`, and `service_role` roles have no CREATE privilege on the inspected `public`, `private`, or `storage` schemas. The `authenticated` role has USAGE on `private`, but no CREATE there. This reduces some DDL paths but does not make the table-level grants appropriate by default.

## 5. Function execution review

The read-only `has_function_privilege` matrix showed:

- `anon` cannot EXECUTE the reviewed public/private application functions.
- `authenticated` can EXECUTE the two public RPCs `public.claim_reward(...)` and `public.purchase_store_item(...)`.
- `authenticated` can EXECUTE selected private membership/management helpers and the private reward/purchase routines used by policies/RPCs.
- Trigger-only/private implementation functions are not directly executable by the application roles in the inspected matrix.
- `service_role` does not have EXECUTE on these particular application functions in the inspected ACL snapshot; this does not remove its broad table-level privilege or BYPASSRLS role attribute.

The previously documented function search-path concern remains separate: several SECURITY DEFINER private functions call `auth.uid()` without qualification while their configured search path excludes `auth`.

## 6. Storage privilege boundary

The `storage` schema has provider-managed tables and grants. The catalog surfaced broad `anon` and `authenticated` table privileges on some Storage metadata tables, including `storage.objects`, while object access is also mediated by Storage APIs and RLS policies. Do not apply blanket revokes to provider-managed Storage objects based only on this application-table audit. Review the current Supabase Storage documentation and provider-managed ACL expectations before any Storage privilege change.

## 7. Recommended remediation plan — not applied

1. Confirm the intended client access contract table-by-table: which roles need SELECT, INSERT, UPDATE and DELETE through the Data API.
2. For application tables, remove end-user `TRUNCATE`, `TRIGGER` and `REFERENCES` unless a documented feature has a compelling requirement. In particular, remove `TRUNCATE` from `anon` and `authenticated` after checking dependencies and current Data API behavior.
3. Keep table DDL and trigger-management privileges exclusively with trusted migration/owner roles.
4. Retain only the minimum row-level DML grants needed by RLS policies; do not replace RLS with broad grants.
5. Keep `service_role` secrets server-side only; review its use by deployed workers and edge functions.
6. Treat Storage separately as provider-managed infrastructure; verify Supabase-supported grants before changing Storage ACLs.
7. Prepare a reviewed, reversible migration only after a canonical baseline, backup/restore plan and staging environment exist.
8. Once the owner lifts the current hold, verify effective privileges again using `has_table_privilege` and test role-specific access in staging. Do not use production destructive statements as a verification technique.

## 8. Current hold and limitations

This is a catalog-only security audit. No `GRANT`, `REVOKE`, policy, function, trigger, schema, bucket or data change was made. No migration was generated or applied. No SQL mutation, test, app execution, Flutter analysis, PHP/Composer command, workflow or APK build was run. The project remains under the owner's explicit no-write/no-test/no-build hold.

This audit does not prove an arbitrary SQL execution path is remotely reachable. It does establish that the listed roles have the effective privileges in the live PostgreSQL catalog and that RLS does not scope TRUNCATE to individual rows.
