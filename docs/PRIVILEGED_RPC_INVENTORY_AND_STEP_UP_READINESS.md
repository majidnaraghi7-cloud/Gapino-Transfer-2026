# Gapino — Privileged RPC Inventory and Step-up Readiness

Date: 2026-12-27
Project: `jibcjtvvzkixdcxzpzkm`
Method: read-only PostgreSQL function-definition and ACL inspection.

## Executive finding

The live database has a small, identifiable set of SECURITY DEFINER administrative functions. All inspected administrative entry points require an authenticated caller and check either the bound owner predicate or the moderator predicate. However, none of the inspected privileged function bodies references an Auth AAL/MFA assurance claim. The current controls establish role authorization, not a fresh MFA step-up.

## Function inventory

| Function | Required role | SECURITY DEFINER | anon EXECUTE | authenticated EXECUTE |
|---|---|---:|---:|---:|
| `private.admin_set_gold_plan_price(text,bigint,text)` | Bound owner | Yes | No | Yes |
| `private.admin_store_dashboard()` | Owner or moderator | Yes | No | Yes |
| `private.admin_upsert_coin_package(uuid,text,bigint,bigint,boolean,jsonb)` | Owner or moderator | Yes | No | Yes |
| `private.admin_upsert_discount_campaign(...)` | Owner or moderator | Yes | No | Yes |
| `private.admin_upsert_discount_code(uuid,uuid,text,bigint,integer,boolean)` | Owner or moderator | Yes | No | Yes |
| `private.admin_upsert_store_item(uuid,text,text,text,text,bigint,boolean,jsonb)` | Owner or moderator | Yes | No | Yes |

All six inspected functions use a restricted `pg_catalog, pg_temp` search_path. Their bodies derive the caller from `auth.uid()` and invoke the relevant server-side role predicate. The moderator predicate accepts the bound owner or a role claim in JWT `app_metadata.role` equal to `admin` or `moderator`; it does not read user-editable `user_metadata`.

## Specific risks and missing controls

1. **No MFA/AAL2 step-up in the inspected functions.** A long-lived authenticated session with the appropriate app_metadata role can call these RPCs; the function definitions do not require recent reauthentication or an AAL2 claim. Apply server-enforced step-up to sensitive price, campaign, package, item, and financial-dashboard operations before enabling them for production staff.
2. **Role assignment governance is external to these functions.** The JWT app_metadata role is server-controlled, which is positive, but the inspected database functions do not define the process for granting/revoking those claims, reviewing staff, or promptly invalidating existing sessions. Document a restricted role-provisioning workflow and emergency revocation process.
3. **Admin dashboard exposes sensitive operational data.** Its result includes recent purchaser/recipient IDs, order/provider references, gifts, wallet transaction identities and balances. Limit access to a narrowly defined finance/operations role, minimize fields, and audit every read.
4. **Mutation audit coverage is incomplete.** The owner plan-price function writes to `private.gold_plan_price_history`; the inspected moderator upsert functions do not write a corresponding append-only actor/action/before-after audit record in their function bodies. Add immutable audit records in the same transaction as each privileged mutation.
5. **No rate limiting or approval workflow was evident in the inspected function bodies.** Consider approval/dual-control for high-impact price changes, campaign activation, and role changes.
6. **EXECUTE grants are present for authenticated on private functions.** This is acceptable only when schema exposure, grants, function authorization, and RLS are all correctly configured. Keep anon EXECUTE denied and do not expose service-only operations to client roles.

## Recommended implementation order

1. Establish staff-role lifecycle, MFA enrollment, recovery, device/session revocation and emergency lockout.
2. Add a reusable server-side AAL2/step-up predicate appropriate to the current Supabase Auth claim model; do not assume a Flutter UI check is sufficient.
3. Add append-only audit rows transactionally to every privileged mutation and to sensitive dashboard reads.
4. Restrict dashboard data by role and return only fields each role needs.
5. Add dual approval for high-risk pricing and financial configuration changes.
6. After the verification hold is explicitly lifted, test no-role, moderator, owner, expired-session, low-AAL, AAL2, revoked-session and cross-account cases.

## Non-actions and limitations

This was a catalog/function-definition/ACL review only. No RPC was invoked; no role claim, grant, policy, function, Auth factor, session, table, or production row was changed. No test, deployment, Flutter analysis, app execution, CI, or build was run. The findings do not constitute a penetration test.
