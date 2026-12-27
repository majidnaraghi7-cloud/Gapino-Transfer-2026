# Gapino Authentication Bridge — Architecture and Trust-Boundary Record

Date: 2026-12-27  
Status: proposed future integration; not deployed.

## Current-source correction

The older text in this document incorrectly stated that the active Flutter client signs in through PHP OTP and stores a PHP HS256 token. That statement is superseded by the current source baseline:

- Flutter initializes Supabase in `lib/main.dart`.
- `AuthGate` listens to Supabase auth state.
- `ApiService` uses Supabase Auth phone OTP request, verification, and sign-out.
- Supabase session persistence is configured through `GapinoSecureAuthStorage` and `FlutterSecureStorage`.

Therefore, **Supabase Auth is the current Flutter authentication path**. This does not prove that phone SMS delivery or production Auth configuration is operational.

The PHP backend remains a separate API/authentication system with its own users table and HS256 bearer token. Current source inspection does not prove that Flutter's active login path uses PHP. Do not remove PHP until all client call sites and external consumers are inventoried.

## Non-negotiable credential boundaries

- A PHP HS256 token is not a Supabase Auth access token.
- Never send PHP tokens to Supabase Storage, Realtime, or RLS-protected APIs.
- PHP routes must not accept Supabase tokens unless a dedicated server-side verifier is implemented and reviewed.
- Never use permissive global middleware that accepts either token type.
- Phone-number equality alone is not proof that two accounts belong to the same person.
- Never place Supabase service-role credentials or PHP signing secrets in Flutter or source control.

## Future PHP/Supabase linking — only if required

Before linking accounts:
1. Confirm whether the PHP database is deployed, populated, and still used.
2. Identify authoritative records and preserve existing PHP user IDs.
3. Require fresh independent proof of control of the Supabase identity and the PHP account.
4. Enforce unique mapping in both directions in one transaction.
5. Define conflict, recovery, unlink, audit, and rollback policies.
6. Verify Supabase JWTs server-side using trusted issuer, audience, signature/key, expiry, and subject checks.
7. Keep each route's accepted credential explicit.

Do not bulk-create, delete, rewrite, or link accounts until both systems have verified backups and an approved migration plan.

## Current readiness questions

- Is Supabase phone authentication enabled with a supported SMS provider?
- What are the OTP expiry, resend, abuse-protection, and session-refresh settings?
- Is MFA enrollment/recovery ready for privileged accounts?
- Which PHP endpoints are called by Flutter or any external client?
- Is the PHP API deployed and does it contain real users?
- What is the approved data ownership and recovery model?

These questions require read-only configuration/source review; source files alone cannot answer deployment facts.

## Explicit non-actions

This record does not change Auth settings, SMS providers, users, account mappings, PHP routes, database schema/data, secrets, or deployments. No tests, Flutter analysis, app execution, PHP/Composer commands, migrations, CI runs, or APK/AAB builds were performed.
