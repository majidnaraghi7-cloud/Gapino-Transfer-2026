# Gapino — Privileged RPC Authorization and Audit Matrix

Date: 2026-12-27
Status: design checklist; no live RPC, grant, policy or database change performed.

## 1. Mandatory authorization invariants

- Derive the caller identity from the verified server-side auth context (auth.uid() in Supabase). Never trust client-supplied actor UUID, role, is_admin, owner UUID or AAL claims.
- Check authorization inside every privileged function and at the data boundary. Hiding a button or checking a client profile flag is not authorization.
- For SECURITY DEFINER functions, pin a safe search_path, schema-qualify referenced objects, minimize EXECUTE grants, and avoid dynamic SQL unless identifiers are safely constrained.
- Apply least privilege to anon, authenticated, service roles and function owners. A function should expose only the minimum operation and fields required.
- Require fresh step-up authentication (AAL2/MFA or an explicitly approved equivalent) for high-impact actions. A role claim alone does not satisfy step-up.
- Rate-limit sensitive actions and make state-changing operations idempotent.
- Emit append-only audit events for privileged state changes. Audit records should capture actor, target, action, timestamp, request ID, before/after state or a privacy-safe diff, reason and outcome.
- Minimize returned data; privileged functions should not return entire user rows, secrets, private message bodies or unrelated moderation evidence.

## 2. Operation matrix

| Operation family | Required identity/ownership check | Additional authorization | Step-up | Audit and abuse controls |
|---|---|---|---|---|
| Owner bootstrap/binding | Caller UUID equals the eligible unbound owner record; binding predicate checked server-side | One-time binding; no client-selected target owner | Require fresh MFA/AAL2 before binding and recovery | Immutable bind event, one-time idempotency, strict attempt limits |
| Admin/moderator role changes | Caller has server-stored role and scope; target is valid | Separate permission for grant/revoke; prevent self-escalation | MFA/AAL2 | Before/after role snapshot, approval where policy requires, alert on changes |
| Moderation report status | Authorized moderator assignment/scope; report state is transition-valid | Allowed state transition and reason code | MFA/AAL2 for severe/irreversible actions | Append-only decision, reason, evidence access log, per-moderator rate limits |
| User suspension/ban | Authorized moderation scope; target and current status checked | Duration, reason, appeal and escalation policy | MFA/AAL2 | Immutable action log, second-person approval for permanent/high-impact actions |
| Content removal/restoration | Object ownership and moderation scope checked | Object state/version and retention rules | MFA/AAL2 for bulk/permanent deletion | Record object ID/type and before/after status; avoid copying sensitive body into audit |
| Ad/campaign approval | Moderator scope and campaign state checked | Creative policy, slot eligibility and conflict-of-interest checks | MFA/AAL2 for approval/pause | Campaign version, decision reason, actor and review history |
| Marketplace refund/settlement | Server-owned order/payment relationship | Provider-confirmed captured/refundable amount; idempotent ledger | MFA/AAL2 for manual overrides | Provider event ID, amount/currency, reason, immutable ledger references |
| Group ownership/role change | Current owner/admin membership checked | Valid membership transition; bilateral block and safety rules | MFA/AAL2 for transfer or destructive changes | Actor, group, target, old/new role and event ID |
| Account deletion/export | Authenticated subject owns the account | Verify legal/retention exceptions and request lifecycle | Step-up appropriate to sensitivity | Request ID, completion state, minimal audit metadata |
| Wallet/reward/cosmetic purchase | Subject owns wallet; server loads authoritative catalog/price | Atomic balance/ownership/ledger update; stable idempotency key | Policy-defined; MFA for sensitive account recovery or manual adjustments | Immutable ledger, replay protection, rate limits and reconciliation |

This is an operation-family matrix, not a claim that every listed RPC currently exists. The repository's exact function inventory and deployed definitions must be reconciled before implementation.

## 3. Review checklist for each actual RPC

Record one row per deployed function with:
1. exact schema and function signature;
2. SECURITY INVOKER or DEFINER;
3. owner and pinned search_path;
4. EXECUTE grants by role;
5. auth identity derivation and ownership predicate;
6. server-side role/scope predicate;
7. AAL/step-up requirement and freshness window;
8. state transition and concurrency/locking behavior;
9. idempotency and replay behavior;
10. rate limits and abuse response;
11. audit event fields and append-only enforcement;
12. returned fields and data-minimization review;
13. test cases, rollback plan and deployment owner.

## 4. Known review priorities from existing audit notes

- Owner binding currently has a restricted SECURITY DEFINER predicate and one-time email binding, but first binding has not been demonstrated to require MFA/AAL2.
- Moderator actions need proof of server-side authorization, step-up, rate limits and immutable before/after audit.
- Client role presentation is not an authorization boundary.
- The custom private.gold_plan_price_history table had RLS disabled while the prior privilege audit found no direct anon/authenticated SELECT or DML grants; treat this as defense-in-depth review, not permission to change it.
- Existing Gold reward and purchase paths require idempotency and atomicity review before any client is allowed to treat local state as server wallet value.
- The PHP backend is a separate trust domain from the active Flutter Supabase Auth path; do not assume one domain's controls secure the other.

## 5. Non-actions and approval gates

No remote schema, function, grant, RLS policy, secret, Auth configuration or deployment was changed. Do not apply speculative SQL based on this matrix. Before any live change, reconcile the exact deployed function definitions and migration history, obtain explicit approval, prepare rollback, and verify in an approved staging environment.


## 6. Live catalog review — 2026-12-27

See docs/LIVE_SUPABASE_RPC_CATALOG_REVIEW_2026-12-27.md for the read-only evidence and prioritized findings.

Confirmed:
- private.is_gapino_moderator() trusts JWT app_metadata role claims. These are not user-editable user_metadata claims, but may be stale until token refresh; role revocation needs a freshness strategy.
- The inspected owner-binding and admin RPC bodies do not enforce AAL2/MFA step-up themselves.
- private.admin_store_dashboard() returns up to 50 orders, gifts and wallet transactions with user-linked IDs and provider_reference to any caller passing the broad moderator check. Split summary and narrow detail permissions; minimize and audit details.
- claim_reward + grant_gold can consume a claim without a new credit if a request UUID is reused for a different reward, because grant_gold's replay check does not bind the UUID to the original payload.
- purchase_store_item checks idempotency before wallet locking and does not recheck after lock or bind the request ID to item ID.
- transfer_wallet_coins rechecks after deterministic wallet locks, but does not bind replay to recipient/amount. transfer_store_item likewise lacks payload-bound replay semantics.
- public.create_checkout_order is SECURITY DEFINER with postgres/service_role ACL and a service-role body check; keep server-only.
- Supabase security issues include leaked-password protection disabled and RLS-without-policy notices. The three public discount tables have RLS enabled and no direct anon/authenticated SELECT/INSERT/UPDATE grants, so the linter notices alone do not establish direct client exposure.
- private schema USAGE is granted to authenticated but not anon. The API exposed-schema allowlist could not be established from the database query, so Data API reachability is unresolved and must be checked in API settings.

No RPC was invoked and no live database change was performed.
