# Gapino — Owner Binding and Privileged Authorization Readiness Audit

Date: 2026-12-27
Project: `jibcjtvvzkixdcxzpzkm`
Method: read-only inspection of the deployed `owner-bind` Edge Function and PostgreSQL function definitions/ACL metadata. No owner UUID, email address, or personal account data is reproduced here.

## Current owner-binding path

The active Edge Function `owner-bind` is ACTIVE and has JWT verification enabled. It accepts POST, requires a Bearer authorization header, forwards that same user session to the Supabase RPC, and uses the project's publishable/anon API key. It does not use a service-role key.

The public `bind_gapino_owner_once()` wrapper is SECURITY INVOKER, has an empty search_path, and has EXECUTE grants to authenticated and postgres. It delegates to `private.bind_gapino_owner_once_internal()`.

The internal function is SECURITY DEFINER with a restricted `pg_catalog, pg_temp` search_path. It:
- derives the caller from `auth.uid()`;
- requires a matching Auth user with `email_confirmed_at IS NOT NULL`;
- compares the verified Auth email against the owner email stored in the singleton owner row;
- requires the fixed owner display identity to match;
- binds only when the owner slot is empty, while returning true for the already-bound same user;
- refuses binding when another user is already bound;
- uses a conditional UPDATE requiring the owner slot still be empty, preventing two concurrent callers from both claiming the singleton row.

The owner predicate `private.is_gapino_owner()` is SECURITY DEFINER with a restricted search_path, checks the bound Auth UUID against `auth.uid()`, and is executable by authenticated users and postgres. The predicate returns a boolean; it does not expose the owner UUID.

## Positive controls observed

- Owner identity is not inferred from a client-supplied UUID.
- Email must be confirmed by Supabase Auth before first binding.
- Binding is one-time and race-resistant through a conditional update.
- The Edge Function has JWT verification enabled.
- The Edge Function forwards the caller's access token and uses only the publishable/anon key, not service-role credentials.
- Owner helper functions use restricted search paths and explicit schema-qualified object references.

## Remaining privileged-account gaps

1. **Email proof is not MFA.** The current one-time binding predicate requires a verified email but does not require an MFA-enrolled factor or an AAL2 session. The prior aggregate read-only query found no enrolled MFA factors at the time of inspection. Do not equate email verification with strong step-up authentication.
2. **Privileged RPC step-up is not established.** The existence of `private.is_gapino_owner()` proves owner identity, not recent re-authentication, MFA assurance, device approval, or session revocation. Review each privileged owner RPC and require an appropriate server-enforced assurance level for sensitive actions.
3. **Account recovery is a critical dependency.** If the verified owner email or Auth account is compromised, email-only first binding is insufficient protection. Define recovery, identity-proofing, emergency lockout and audit procedures before enabling commercial/administrative powers.
4. **CORS is permissive.** The Edge Function currently returns `Access-Control-Allow-Origin: *`. JWT verification and server authorization remain the security boundary, so wildcard CORS is not by itself proof of an authorization bypass; nevertheless, restrict browser origins if the function is intended to be called only by known web origins. Native Android clients do not rely on browser CORS.
5. **Session revocation and owner-device inventory are not proven.** A stable owner binding does not provide active-session inventory, per-device revocation, or protection against a stolen valid session.

## Recommended sequence

1. Keep the existing one-time binding logic and do not reset or rebind the owner slot casually.
2. Enroll and verify at least one strong MFA factor through the approved owner account recovery process; never store factor secrets in source control.
3. Enforce server-side step-up assurance for sensitive owner operations, using current Supabase-supported Auth claims and session semantics; do not rely on a Flutter-only check.
4. Inventory every owner-only RPC, its EXECUTE ACL, SECURITY DEFINER status, search_path, actor derivation and audit behavior.
5. Define recovery, emergency suspension, session revocation, device inventory and privileged-action audit procedures.
6. Review CORS against actual browser origins and keep JWT verification enabled.
7. Only after the explicit hold is lifted, perform controlled positive/negative authorization tests for unbound, bound, wrong-email, unverified-email, low-assurance and revoked-session cases.

## Non-actions and limitations

No owner slot, Auth user, MFA factor, Auth configuration, Edge Function, SQL function, ACL, policy, secret or production data was changed. No owner identity values were exported. No RPC was invoked. No tests, deployment, app execution, Flutter analysis, CI workflow, or APK/AAB build was run.

This is a point-in-time catalog/source review, not a penetration test or proof of end-to-end privileged security.


## Privileged RPC inventory addendum — 2026-12-27

A further read-only catalog inspection enumerated six private SECURITY DEFINER administrative functions: owner-only Gold plan price changes, and moderator/owner dashboard, coin-package, discount-campaign, discount-code, and store-item operations. All deny anon EXECUTE and grant authenticated EXECUTE; each checks the bound owner or moderator predicate and uses restricted `pg_catalog, pg_temp` search_path. The moderator predicate reads server-controlled JWT `app_metadata.role` (`admin` or `moderator`) and recognizes the bound owner; it does not read user-editable `user_metadata`.

None of the six privileged function definitions checks an AAL/MFA assurance claim. The plan-price function writes a price-history row, but the inspected moderator upsert functions do not create equivalent append-only audit records; the dashboard returns sensitive order, provider-reference, gift, and wallet transaction details. This is a concrete gap between role authorization and production-grade privileged-operation assurance. See `docs/PRIVILEGED_RPC_INVENTORY_AND_STEP_UP_READINESS.md` for the function-by-function inventory and remediation sequence. No live changes or RPC calls were made.
