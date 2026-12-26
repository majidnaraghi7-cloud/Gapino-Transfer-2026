# Gapino PHP authentication module boundary

## Status

Architecture proposal only. The current API remains procedural and continues to use its existing PHP HS256 session flow. No PHP runtime code, routes, dependencies, database schema, Supabase settings, or Flutter code are changed by this document.

## Current repository observation

At the time of review, `backend/public/index.php` exists and contains the route dispatch, database helper, legacy token issuer, and legacy token verifier. The Composer PSR-4 mapping declares `Gapino\\` => `src/`, but a `backend/src/` directory is not currently present on the reviewed branch.

## Proposed boundaries

When implementation is separately approved, introduce small components under `backend/src/Auth/`:

- `LegacyPhpTokenVerifier`: validates only the existing PHP HS256 application token and resolves its PHP user. It must preserve the current token format and blocked-account behavior.
- `SupabaseAccessTokenVerifier`: independently verifies Supabase JWT signature and required claims against trusted server-side issuer/JWKS/audience configuration. It must never accept the legacy PHP token.
- `AuthenticatedIdentity`: immutable internal value carrying the verified identity type, subject, and trusted claims needed by the application. Do not populate it from client-supplied IDs or metadata.
- `AccountMappingRepository`: reads the unique `users.supabase_auth_user_id` mapping and performs conflict-safe mapping operations inside a caller-owned transaction.
- `AccountLinkChallengeRepository`: persists and locks purpose-bound account-link challenges; it must not reuse the general sign-in OTP rows.
- `AccountLinkService`: coordinates independent verification, phone-proof checks, challenge consumption, row locks, uniqueness checks, and audit writes in one transaction.
- `AuthPolicy` (or route-level middleware): selects the accepted identity mechanism explicitly per route during a staged migration. It must not silently change every route to Supabase authentication.

## Dependency direction

- Route dispatch depends on small verifier/service interfaces, not on JWT parsing details.
- Supabase verifier depends on trusted configuration and a reviewed JWT/JWKS implementation.
- Account-link service depends on verifier interfaces and repository interfaces.
- Repositories depend on PDO and explicit transaction ownership.
- No component logs bearer tokens, OTP values, OTP hashes, signing keys, or full phone numbers.

## Compatibility rules

1. Keep `tokenFor()` and the existing legacy `auth()` behavior intact during the first implementation stage.
2. Do not add a global Supabase-only authentication gate.
3. Do not issue Supabase tokens from PHP or exchange one token for the other in the linking flow.
4. Do not trust client-supplied PHP user IDs, Supabase subjects, phone numbers, or user metadata.
5. Fail closed when issuer configuration, JWKS verification, verified-phone evidence, or account mapping is unavailable.
6. Preserve existing API response contracts unless a separately reviewed versioned endpoint is introduced.

## Suggested implementation stages

A. Add interfaces and a legacy verifier adapter with no route behavior change.

B. Implement the Supabase verifier after confirming the project's actual signing-key format, issuer, JWKS endpoint, audience, and accepted algorithms.

C. Add the dedicated challenge schema and repository only after the deployed PHP database is identified, backed up, and migration approval is granted.

D. Implement account linking behind a disabled server-side feature flag; review transaction and concurrency behavior.

E. Add route-level identity policy only after explicit cutover and rollback plans are approved.

## Explicit hold

This architecture document does not authorize code changes, Composer dependency changes, database migration, Supabase Auth configuration, SMS-provider setup, account linking, Flutter integration, tests, PHP execution, Flutter analysis, or APK builds. The existing no-test/no-build hold remains active.
