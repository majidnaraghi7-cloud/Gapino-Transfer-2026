# Gapino — legacy account linking and cutover plan

## Status and scope
This is an implementation contract, not a deployed feature. It does not alter accounts, issue tokens, send OTPs, or change Supabase Auth configuration.

## Identity model
- Keep the PHP `users.id` UUID as the stable primary key for existing PHP records and all existing foreign keys.
- Use `users.supabase_auth_user_id` as the nullable, unique external identity mapping.
- A Supabase Auth UUID is accepted only after the PHP server independently verifies its Supabase access token.
- Never accept a user ID, phone number, mapping, or account-link decision as trusted merely because the Flutter client supplied it.

## Existing-account linking flow
1. The person first completes the existing PHP phone-OTP login. The server resolves the authenticated PHP account from its existing PHP-issued session.
2. The person separately completes Supabase Auth phone-OTP sign-in. The app obtains a Supabase access token from the official SDK; it does not send a PHP token to Supabase.
3. The app calls a dedicated link endpoint over HTTPS, presenting the existing PHP bearer token and the Supabase bearer token in separately defined authorization fields. Do not overload one token field or accept either token in the request body.
4. The server validates the PHP session using the existing PHP verifier, and independently validates the Supabase JWT using the verifier contract in `PHP_SUPABASE_JWT_VERIFICATION.md`.
5. The server checks that the two verified identities are eligible to link. For phone-based linking, require both providers to attest the same normalized, verified phone number, and require a fresh verification step for the legacy account. If either provider does not provide trustworthy phone-verification evidence, require a separate recovery/manual review process rather than linking by a plain phone string.
6. In one database transaction, lock the PHP user row and enforce both uniqueness directions: one Supabase UUID per PHP account and one PHP account per Supabase UUID. If already linked to the same pair, return an idempotent success. If either side is linked differently, reject and require account recovery; never overwrite a mapping.
7. Record a minimal audit event (actor PHP user ID, Supabase subject, outcome, timestamp, correlation ID). Do not store bearer tokens, OTP codes, OTP hashes, or full phone numbers in the audit event.
8. Return success only after the transaction commits. The Flutter app then keeps the PHP session and Supabase session distinct until the API cutover is complete.

## New-account provisioning
- After a valid Supabase token is verified, create or resolve the PHP user record server-side.
- Store the verified Supabase subject in `supabase_auth_user_id`; do not use a client-provided UUID.
- Do not silently attach an existing legacy user based only on phone-number equality. Route potential matches through the explicit linking flow.
- Preserve the existing unique phone constraint and define a documented conflict/recovery path before enabling provisioning.

## Cutover stages
### Stage A — preparation
- Confirm deployed PHP database location, ownership, backups, schema version, and account inventory.
- Confirm Supabase Auth SMS provider, phone verification behavior, issuer, audience, JWKS format, and key rotation.
- Deploy and review the nullable unique mapping migration only after a verified backup and a maintenance/rollback plan.

### Stage B — dual-session pilot
- Implement server-side validation for both independent sessions and the explicit linking transaction.
- Pilot with newly created test accounts only after the project owner lifts the current no-test hold.
- Monitor link conflicts and authentication failures without logging secrets.

### Stage C — API migration
- Add Supabase-token authentication to selected PHP routes behind an explicit feature flag.
- Resolve the PHP account only through the verified mapping.
- Keep legacy PHP-token support during a defined compatibility period; do not silently change token meaning.
- Migrate routes in small groups and retain a rollback switch.

### Stage D — retirement
- Retire PHP-issued sessions only after client adoption, account recovery, monitoring, and rollback windows are complete.
- Revoke old sessions deliberately; do not assume deleting or linking a user automatically invalidates every already-issued JWT.

## Failure and recovery rules
- Missing or invalid proof: reject without changing either account.
- Mapping already belongs to another account: reject; never reassign automatically.
- Database error: roll back the entire link transaction.
- Duplicate retry of the same verified pair: return the existing mapping without creating another link.
- Account blocked in PHP: do not link or issue an application session.
- Phone mismatch or unverified phone claim: stop and use a separate recovery path.

## Explicit operational hold
No production database migration, account linking, Auth configuration, SMS provider setup, PHP endpoint change, or Flutter integration is authorized by this document alone. The existing hold on tests, app execution, Flutter analysis, and APK builds remains in effect.