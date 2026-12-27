# Gapino — Read-only Live Supabase RPC Catalog Review

Date: 2026-12-27
Project: jibcjtvvzkixdcxzpzkm
Status: read-only catalog/configuration review; no function was invoked and no database object was changed.

## 1. Scope and evidence boundary

Reviewed live PostgreSQL catalog definitions, function ACLs, schema USAGE privileges, selected table privileges, and the Supabase security issue report. This was not a penetration test, runtime test, or exhaustive review of every function body. No test RPC, DML, DDL, grant, policy, Auth configuration, secret, or deployment was performed.

The connected catalog showed application SECURITY DEFINER functions in the private schema using a pinned search_path of pg_catalog, pg_temp. The private schema has USAGE for authenticated and not for anon. However, the PostgREST exposed-schema configuration was not available from the database catalog query; therefore this review does not claim that private RPCs are or are not reachable over the Data API. Confirm the exposed-schema allowlist in the Supabase API settings before treating schema USAGE as an API exposure finding.

## 2. Confirmed observations

### 2.1 Privileged role source and step-up gap
- private.is_gapino_moderator() returns true for the owner or when the JWT app_metadata role is admin/moderator.
- This uses app_metadata, not user-editable user_metadata, which is the correct trust class for a JWT role claim. However, JWT claims can remain stale until refresh; revocation/role downgrade must account for token freshness or sensitive actions must also consult a current server-side role record.
- The inspected owner-binding and admin functions do not enforce an AAL2/MFA step-up condition in their own definitions. This is a confirmed absence in the inspected function bodies, not a claim about every external application layer.
- private.bind_gapino_owner_once_internal() binds only the singleton owner row when the authenticated user has a confirmed email matching the configured primary owner email; it refuses a different existing binding. It is one-time and identity-bound, but the function itself has no AAL/step-up gate.

### 2.2 Admin dashboard data minimization
- private.admin_store_dashboard() requires authenticated identity and private.is_gapino_moderator().
- Its result includes up to 50 recent orders with purchaser/recipient IDs and provider_reference; up to 50 gifts with sender/recipient IDs; and up to 50 wallet transactions with user IDs, amounts, balance_after and descriptions, plus catalog/campaign/code data.
- This is broader than a summary dashboard needs. A moderator role may therefore receive financial and user-linkable information unrelated to a specific moderation case.
- Recommended redesign: separate aggregate metrics from privileged order support; restrict detailed order lookup to a narrower finance/support permission and a specific order; omit or mask provider_reference unless required; paginate; record an audit event for detail access; and avoid returning wallet balance_after or descriptions to general moderators.

### 2.3 Gold/reward and idempotency
- private.claim_reward() inserts the reward_claims row before calling private.grant_gold(). The grant function treats an existing (user_id, idempotency_key) transaction as already processed and returns the old balance, but it does not verify that the repeated key matches the original amount, type, reference, or reward payload.
- Therefore reusing a request UUID for a different reward can create a new claim row while the Gold grant is deduplicated against an earlier transaction. The claim can be consumed without the expected credit. Bind idempotency keys to a canonical request fingerprint and enforce the claim/grant pair as one atomic, payload-consistent operation.
- private.purchase_store_item() checks idempotency before locking the wallet and does not repeat the check after the lock. It also does not bind a request UUID to the item ID. Recheck under the lock and store/compare the canonical item/request fingerprint. Do not rely on a unique constraint alone as the user-facing replay contract.
- private.transfer_wallet_coins() does recheck idempotency after deterministic wallet locks, which is a stronger concurrency pattern. However, the repeated request key is not compared with the original recipient and amount. Store and compare a payload fingerprint; a reused key with a different payload should return a conflict, not a generic already_processed result.
- private.transfer_store_item() checks for a prior request ID before transferring, but the replay result likewise does not prove that the request's recipient/item match the original payload. Bind the key to sender, recipient, item and operation.

### 2.4 Checkout boundary
- public.create_checkout_order() is SECURITY DEFINER and its explicit ACL in the inspected catalog lists postgres and service_role, not authenticated or anon. Its body also checks service_role before proceeding. This is a useful server-only boundary; keep the service credential out of clients and preserve webhook/payment verification on the server.
- The function uses auth.role() for the service-role check. Review against the current Supabase guidance and prefer an explicit role grant/contract and supported JWT claim check rather than relying on deprecated helpers where applicable. Do not change it without validating the deployed PostgREST/service context.

### 2.5 RLS advisor findings and table grants
The security issue report returned:
- leaked-password protection disabled (warning);
- RLS enabled with no policies on private.app_owner and public.discount_campaigns, public.discount_codes, public.discount_redemptions.

For the three public discount tables, a separate privilege check found no direct anon/authenticated SELECT, INSERT, or UPDATE table privileges, and RLS is enabled. The linter result is therefore not proof of direct client data exposure. Keep those tables inaccessible directly unless a deliberate policy is designed; functions that need them must enforce their own narrow authorization.

private.app_owner has no RLS policies; this is consistent with a private owner-binding table accessed by narrowly scoped server functions, but remains defense-in-depth sensitive. Do not add a broad client policy.

## 3. Prioritized remediation backlog

P0 — before enabling privileged management in production:
1. Add server-enforced step-up assurance for owner binding, role/permission changes, price changes, moderator-sensitive actions and irreversible operations.
2. Reconcile moderator role claims with a current server-side authorization source or a defined token-revocation/freshness strategy.
3. Split admin_store_dashboard into aggregate and narrowly scoped detail endpoints; minimize financial identifiers and provider references.
4. Bind every wallet/reward/purchase/gift idempotency key to a canonical payload fingerprint and reject mismatched replays.
5. Confirm the API exposed-schema allowlist. Keep private excluded unless a documented need exists; if exposed, review every callable function and schema grant.

P1 — before commerce scale-up:
6. Add append-only audit coverage for campaign/catalog changes, price changes, owner binding, reward/purchase/gift events, and privileged detail reads.
7. Verify concurrency and failure semantics with approved staging tests, including reused request IDs with different payloads and simultaneous purchase/reward requests.
8. Review the leaked-password protection warning and enable it if password-based Auth is used or planned, after considering user sign-in impact.
9. Reconcile every live function with its exact migration body; current repository migration folder has only an inventory README and does not contain replayable SQL bodies for the 26 remote migration records.

## 4. Explicit non-actions

No RPC was invoked. No SQL write, DDL, DML, GRANT, REVOKE, RLS policy, Auth setting, secret, payment provider, Edge Function, or deployment was changed. All findings are based on read-only catalog/configuration output and must be validated in an approved staging environment before remediation.
