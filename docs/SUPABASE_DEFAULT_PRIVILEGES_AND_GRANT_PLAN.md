# Supabase Default Privileges and Grant Remediation Plan

**Project:** Gapino  
**Project ref:** `jibcjtvvzkixdcxzpzkm`  
**Review date:** 2026-12-26  
**Branch:** `design/no-ci-completion`  
**Mode:** Read-only inspection and design only. No SQL changes were applied.

## 1. New finding: default privileges

A read-only query of `pg_default_acl` for objects created by `postgres` in schema `public` returned:

| Object type | Role | Default privileges observed |
|---|---|---|
| Tables | `anon` | `MAINTAIN, REFERENCES, TRIGGER, TRUNCATE` |
| Tables | `authenticated` | `MAINTAIN, REFERENCES, TRIGGER, TRUNCATE` |
| Tables | `service_role` | `MAINTAIN, REFERENCES, TRIGGER, TRUNCATE` |

No matching default-ACL rows were returned for sequences or functions in this query. This does not establish the effective global default for function EXECUTE: PostgreSQL's built-in default grants EXECUTE to `PUBLIC` unless revoked, and this must be inspected separately.

The `MAINTAIN` privilege is especially relevant on PostgreSQL 17. The four table privileges listed above are not needed for normal PostgREST CRUD access. Supabase's current Data API security guide explicitly distinguishes Data API privileges from additional SQL-level privileges, and warns that these privileges can still be exercised by SQL running as the API roles (for example, inside database functions).

## 2. Existing-table privilege inventory

The previous read-only grant inventory found:

- `anon`: `REFERENCES`, `TRIGGER`, and `TRUNCATE` on `blocks`, `follows`, `profiles`, and `reports`.
- `authenticated`: `REFERENCES`, `TRIGGER`, and `TRUNCATE` on 18 application tables: `blocks`, `channel_members`, `channel_posts`, `channels`, `conversation_members`, `conversations`, `follows`, `group_members`, `groups`, `messages`, `notifications`, `page_members`, `pages`, `post_likes`, `posts`, `profiles`, `reports`, and `stories`.

A separate summary confirmed these three privilege types across those same counts. The inventory did not establish that a client can directly issue arbitrary SQL through the Data API; it establishes excessive grants on application roles and should be treated as a least-privilege issue.

## 3. Recommended target model

Do not blindly revoke all privileges from existing tables. Build a table-by-table access matrix first, then apply the narrowest grants required by the actual client architecture.

| Role | Intended purpose | Target principle |
|---|---|---|
| `anon` | Signed-out app visitor | No table access by default. Add narrowly scoped SELECT only if public browsing is a product requirement. |
| `authenticated` | Signed-in end user | Only required CRUD operations on explicitly exposed application tables; RLS policies must authorize each row and protect ownership/role fields. |
| `service_role` | Trusted server-side service | Server-only; never ship its key in the mobile app. Keep elevated access limited to backend workflows that require it. |
| `postgres` | Administrative/migration owner | Use for controlled schema maintenance, not app runtime. |

For tables that are intentionally exposed to the Data API, the expected baseline is generally operation-specific CRUD grants, with RLS providing row-level authorization. Avoid granting `TRUNCATE`, `TRIGGER`, `REFERENCES`, or PostgreSQL 17 `MAINTAIN` to `anon` or `authenticated` unless a documented requirement is proven.

## 4. Default-privilege remediation design

The following is a design proposal, **not an instruction to execute now**:

1. Capture all current default ACLs for every object owner and schema, including global function EXECUTE defaults.
2. Decide whether newly created `public` tables should be inaccessible until explicit grants are added. For Gapino, opt-in exposure is the safer default.
3. Revoke non-Data-API table privileges from client roles in default privileges, including PostgreSQL 17 `MAINTAIN`, `REFERENCES`, `TRIGGER`, and `TRUNCATE`.
4. If automatic CRUD grants are also removed, explicitly grant only the operations each new exposed table needs. Do not remove `service_role` access without a documented server-side replacement.
5. Review global function EXECUTE defaults separately. If revoking EXECUTE from `PUBLIC`, explicitly grant EXECUTE to roles that must call specific functions, including RLS helper functions. A blanket revoke can silently break policies and RPC operations.
6. Treat existing objects separately: default-privilege changes affect future objects only. Existing tables and functions need their own reviewed grant plan.
7. Add catalog assertions to the eventual migration review and runtime security test suite.

## 5. Gold and reward function review

Read-only inspection of the private SECURITY DEFINER function bodies found several positive controls:

- `private.claim_reward` derives the user from `auth.uid()`, rejects a null user and request ID, checks the reward is active, and uses a unique claim period with `ON CONFLICT DO NOTHING` to prevent repeated claims in the same period.
- `private.purchase_store_item` derives the user from `auth.uid()`, rejects a null user and request ID, verifies the item is active, locks the user's wallet row, checks existing ownership and sufficient balance, and writes the purchase and ledger transaction within one function transaction.
- `private.grant_gold` is not executable by `anon` or `authenticated` according to its inspected ACL; it validates positive amounts and an allowed transaction type, and uses an idempotency key.
- These functions use `search_path = pg_catalog, pg_temp`, reducing search-path substitution risk.

Remaining review items:
- Confirm unique constraints behind the idempotency checks and wallet/claim invariants.
- Inspect all trigger paths that can invoke privileged helpers.
- Verify the public wrapper functions remain SECURITY INVOKER and have only intended EXECUTE grants.
- Add adversarial tests for forged user IDs, replayed request IDs, concurrent purchases, inactive items, duplicate ownership, and reward period boundaries before production.

## 6. Policy coverage observations

The policy inventory returned policies only for `authenticated` on the reviewed public application tables. For every observed UPDATE policy, the catalog summary showed both a `USING` expression and a `WITH CHECK` expression. This is a positive structural signal, but does not prove the expressions enforce every protected column correctly.

Some tables are intentionally read-only for users through the Data API (for example, `wallet_accounts`, `gold_transactions`, `reward_definitions`, `store_items`, `user_items`, and `gold_subscriptions` in the observed table grants). Gold balance changes should remain in trusted database functions, not direct client UPDATE grants.

## 7. Work required before any live change

- [ ] Confirm the intended Data API exposure model and whether signed-out public content is required.
- [ ] Inventory all current table, sequence, function, schema, and default privileges.
- [ ] Produce an approved per-table CRUD matrix.
- [ ] Verify all relevant foreign keys, unique constraints, and idempotency constraints.
- [ ] Capture a reproducible schema baseline; the prior readiness review found no recorded migrations.
- [ ] Take and verify a backup/restore point.
- [ ] Obtain explicit authorization before any live DDL, GRANT, or REVOKE.
- [ ] After authorization, apply a reviewed migration, inspect advisors, and run the security test suite. These actions remain deferred under the user's current instruction.

## 8. Official references

- Supabase, Securing your API: https://supabase.com/docs/guides/api/securing-your-api
- Supabase, Row Level Security: https://supabase.com/docs/guides/database/postgres/row-level-security
- Supabase, Postgres Roles: https://supabase.com/docs/guides/database/postgres/roles
- PostgreSQL, Privileges: https://www.postgresql.org/docs/current/ddl-priv.html
- PostgreSQL, ALTER DEFAULT PRIVILEGES: https://www.postgresql.org/docs/current/sql-alterdefaultprivileges.html

## 9. Safety and execution status

- All database queries in this review were SELECT/catalog reads.
- No data was inserted, updated, or deleted.
- No GRANT, REVOKE, DDL, migration, Auth, Storage, or Realtime setting was changed.
- No tests, app execution, Flutter analysis, or APK build were run.
