# Gapino — Effective DML Grants vs RLS Policy Coverage

**Review date:** 2026-12-26  
**Supabase project:** `jibcjtvvzkixdcxzpzkm`  
**Branch:** `design/no-ci-completion`  
**Method:** read-only comparison of `has_table_privilege` results with `pg_policies`. No database or repository application code was changed.

## 1. Purpose

A PostgreSQL table grant and an RLS policy are separate gates. A role needs the table-level privilege for an operation and a matching RLS policy that permits the target row. A policy alone does not grant the operation. Conversely, a broad table grant does not bypass RLS for ordinary SELECT/INSERT/UPDATE/DELETE operations.

This audit compares effective table-level DML privileges for `authenticated` against the existence of corresponding public RLS policies. It identifies policy/privilege mismatches for product review; it does not assume every mismatch is a defect. Some operations may intentionally be reserved for database triggers, RPCs or trusted server processes.

## 2. Summary of effective authenticated table privileges

Across 25 public base tables, `authenticated` has effective:

| Operation | Tables with table privilege | Tables with matching RLS policy |
|---|---:|---:|
| SELECT | 25 | 25 |
| INSERT | 16 | 17 |
| UPDATE | 5 | 13 |
| DELETE | 14 | 14 |

The policy count may include policies on tables where the role lacks the table-level privilege. Those policies are not sufficient by themselves to make the operation available through the normal table API.

## 3. Policy exists, table privilege absent

### INSERT

| Table | Policy | Current table grant | Initial interpretation |
|---|---|---|---|
| profiles | profiles_insert_self | No INSERT | Likely deliberate if profile creation is exclusively trigger-driven; confirm before granting client INSERT. |

### UPDATE

| Table | Policy | Policy predicate (summary) | Current table grant | Initial interpretation |
|---|---|---|---|---|
| channel_members | channel_members_update_manager | channel manager | No UPDATE | Policy is dormant for authenticated table UPDATE; may be intentional if membership changes are performed through other controlled paths. |
| channel_posts | channel_posts_update_author_or_manager | author or channel manager | No UPDATE | Decide whether editing channel posts is intended through direct Data API. |
| conversation_members | conversation_members_update_self_read | own membership row | No UPDATE | Policy name/predicate suggests a narrow self-read-state update; currently not available through direct table UPDATE. Confirm intended read-receipt path. |
| follows | follows_update_recipient | followed user | No UPDATE | Follow-status acceptance may be intended, but current table grant prevents direct UPDATE. Confirm whether RPC/trigger is the intended mutation path. |
| group_members | group_members_update_manager | group manager | No UPDATE | Decide whether member role/status changes are intentionally RPC/server-only. |
| messages | messages_update_sender | sender and conversation membership | No UPDATE | Message edit behavior is not available through direct table UPDATE with current grants. Confirm whether edits are intentionally unsupported or RPC-only. |
| notifications | notifications_update_self_read | own notification | No UPDATE | Likely intended for read/seen state; current grant blocks direct client update. Confirm whether notification state is server-managed. |\n| profiles | profiles_update_self | own profile ID | No UPDATE | Profile editing may be intended through a trusted backend; confirm before granting table-wide UPDATE. |

The current role has UPDATE grants on only `channels`, `groups`, `page_members`, `pages` and `posts`. Each of those five tables has a matching UPDATE policy. The eight other UPDATE policies above do not have a matching table-level UPDATE grant for `authenticated`.

## 4. Existing grants with no corresponding policy

For the four standard DML operations, the comparison found no table where `authenticated` has a SELECT, INSERT, UPDATE or DELETE grant but no policy for that same operation. In other words, the DML grant matrix is aligned with policy command coverage, but some policies are currently dormant because the corresponding grant is absent.

This does not validate the safety of policy predicates. Ownership, block checks, audience visibility, immutable fields, and permitted state transitions still require the separate policy-by-policy review.

## 5. Role-specific high-privilege grants remain separate

The previous `docs/LIVE_EFFECTIVE_TABLE_PRIVILEGE_AUDIT.md` records the following effective TRUNCATE/TRIGGER/REFERENCES counts:

- `anon`: four public tables — `blocks`, `follows`, `profiles`, `reports`.
- `authenticated`: 18 public tables.
- `service_role`: all 25 public tables.

These privileges are not ordinary row-scoped DML and are not neutralized by RLS. Their removal should be a separate least-privilege change after a canonical baseline and explicit authorization. The `service_role` role also has `BYPASSRLS`; it must remain server-side. This audit did not infer that `service_role` has ordinary SELECT/INSERT/UPDATE/DELETE privileges: the effective table privilege query returned false for those four operations on the 25 public tables in this snapshot.

## 6. Product decisions required before any grant changes

1. Are profiles always created by the trusted `auth.users` trigger, or should a client be allowed to create its own profile row?
2. Should channel/group managers edit member roles/status through direct table UPDATE, a narrow RPC, or a trusted backend endpoint?
3. Should users be able to edit their own messages? If yes, which fields are mutable and what is the edit window/audit rule?
4. Should users update follow-request status directly? If yes, which transitions are valid?
5. Should users update conversation membership state (for example, read position) directly? If yes, restrict updates to explicitly approved columns.
6. Should notification read/seen state be directly client-writable, or exclusively server-managed?
7. Should channel-post editing be enabled through the Data API, or kept behind a server/RPC contract?

Prefer narrow RPCs or column-level controls for sensitive state transitions where whole-row UPDATE would allow changing ownership, role, status, or financial fields. Any such implementation requires a reviewed contract and later staging verification.

## 7. Recommended no-write remediation sequence

1. Record the intended client/server mutation contract for each of the eight policy/grant mismatches.
2. Keep intentionally server-only operations without client grants; remove dormant policies only if confirmed unnecessary, or retain them with a clear comment and owner.
3. For intended client operations, design narrow column permissions or RPCs with explicit immutable-field and state-transition checks rather than reflexively granting table-wide UPDATE.
4. Independently prepare the least-privilege revocation plan for TRUNCATE, TRIGGER and REFERENCES on application tables.
5. Review policy predicates for block enforcement, content visibility and ownership before considering any privilege expansion.
6. After explicit approval and only in a staging environment, apply reviewed changes and re-query effective privileges and policies. Do not test destructive privileges against production data.

## 8. Verification boundary

All observations are catalog-derived from the live database. No `GRANT`, `REVOKE`, policy, function, trigger, schema, data or bucket change was performed. No migration was generated/applied; no test, app execution, Flutter analysis, PHP/Composer command, workflow or APK build was run. The owner’s no-write/no-test/no-build hold remains active.
