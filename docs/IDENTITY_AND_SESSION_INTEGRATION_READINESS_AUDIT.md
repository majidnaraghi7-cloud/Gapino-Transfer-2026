# Gapino Identity and Session Integration Readiness Audit

Date: 2026-12-26
Branch: design/no-ci-completion

## Scope and method

Read-only static review of the PHP authentication entry point, PostgreSQL schema, Flutter ApiService, Composer requirements, and existing identity-bridge/account-linking design documents.

No PHP execution, Composer install/check, database connection, Supabase configuration change, migration, OTP delivery, account linking, Flutter source edit, test, Flutter analysis, app execution, profiling, or APK build was performed.

This is a static integration-readiness audit, not a penetration test or runtime verification.

## Confirmed current architecture

1. Flutter authenticates through the PHP API using phone OTP.
2. PHP issues a private seven-day HS256 JWT using JWT_SECRET.
3. Flutter stores that token in SharedPreferences under gapino_token.
4. The PHP API database has its own users table with UUID primary keys and unique phone values.
5. The base schema does not include supabase_auth_user_id; that mapping exists only in a separate unapplied migration file.
6. Supabase Auth and Storage use a distinct identity/session model. The existing PHP JWT is not a Supabase Auth access token.
7. The repository's architecture decision recommends Supabase Auth as canonical identity for a staged migration, but the required SMS provider, verifier, mapping flow, and Flutter integration are not deployed.

## Findings

### ID-01 — The two identity systems remain disconnected

**Evidence**
- Flutter calls /v1/auth/request-otp and /v1/auth/verify-otp on the PHP API.
- PHP creates its own HS256 JWT.
- The Supabase bridge decision explicitly says the PHP token is not a Supabase token and the mapping is not deployed.
- The mapping migration is present as source only and is not part of the base schema.

**Impact**
A logged-in Gapino account does not automatically possess a Supabase Auth session. Private Supabase Storage and RLS-protected access cannot safely rely on the PHP token.

### ID-02 — The proposed mapping is not yet a deployed database capability

**Evidence**
- backend/database/schema.sql defines users without supabase_auth_user_id.
- backend/database/migrations/001_add_supabase_identity_mapping.sql adds the nullable unique column, but the repository documents it as unapplied.
- A unique mapping column alone does not prove ownership or authorize linking.

**Impact**
Do not enable linking or Storage integration until the deployed PHP database, backup, migration state, and trusted linking flow are confirmed.

### ID-03 — PHP application sessions are stateless and have no visible per-session revocation

**Evidence**
- tokenFor() emits sub, iat, and exp, with a seven-day expiry.
- auth() verifies the HS256 signature and expiry, then loads the account and checks is_blocked.
- No jti/session identifier, session table lookup, token version, or revocation check is present in the inspected auth path.
- logout() in Flutter removes local token/user values only; it does not call a server-side revoke endpoint.

**Impact**
A copied, unexpired token may remain valid until expiry or account blocking. Local logout does not invalidate a token already copied elsewhere.

### ID-04 — Bearer token is stored in ordinary SharedPreferences

**Evidence**
- lib/api_service.dart reads and writes gapino_token using SharedPreferences.
- The user payload is stored alongside it.
- No platform secure-storage abstraction is used in this service.

**Impact**
The session credential should move to a platform-backed secure storage mechanism as part of a reviewed session migration. This change must preserve account-switch and offline-queue safeguards.

### ID-05 — Proposed dual-token linking header is not allowed by current CORS configuration

**Evidence**
- backend/public/index.php currently allows only Authorization and Content-Type in Access-Control-Allow-Headers.
- The proposed account-link endpoint contract uses X-Supabase-Authorization as a distinct credential header.

**Impact**
If browser-based clients or a webview are in scope, preflight requests will fail until the header policy is deliberately updated. Do not collapse the two credentials into one header. For native Android requests CORS is not the authorization boundary, but the server must still parse and verify both credentials independently.

### ID-06 — A global legacy-auth gate blocks a straightforward staged route addition

**Evidence**
- The inspected PHP entry point calls auth() before dispatching protected routes.
- auth() accepts only the existing PHP HS256 token.
- The existing PHP Auth static review already warns that replacing this gate globally could break all protected routes.

**Impact**
A future Supabase-token migration needs explicit route-level authentication policies or a carefully isolated verifier path. A global verifier swap is unsafe.

### ID-07 — OTP consumption commits before account provisioning and token issuance

**Evidence**
- In /v1/auth/verify-otp, the OTP is marked consumed and its transaction is committed.
- The subsequent users upsert and token creation occur after that commit.

**Impact**
If user provisioning or token issuance fails after OTP consumption, the user may need to request another OTP. This is not necessarily an authorization bypass, but it is a reliability boundary that should be intentionally handled and observed.

### ID-08 — Supabase phone OTP and server verification prerequisites are not configured in source

**Evidence**
- The architecture decision lists a supported Supabase SMS provider, issuer/JWKS configuration, verified account mapping, and server verifier as prerequisites.
- backend/.env.example contains PHP JWT and SMS provider placeholders, but no trusted Supabase issuer/JWKS/audience configuration is documented there.
- Composer currently includes firebase/php-jwt for the legacy HS256 flow; presence of this package does not itself implement Supabase JWKS verification.

**Impact**
Do not add a client-side Supabase login switch before the provider, issuer trust, key rotation behavior, verifier, account-link transaction, and rollback process are ready.

## Required implementation order

1. Confirm the deployed PHP database host, ownership, schema version, backup state, and protected account inventory.
2. Confirm Supabase Auth phone OTP provider, verified phone claim behavior, issuer, audience, JWKS/signing-key format, and rotation process.
3. Implement an isolated Supabase JWT verifier with strict issuer/audience/expiry/subject/algorithm checks and trusted JWKS refresh behavior.
4. Add a purpose-bound, short-lived account-link challenge store and dual-proof link transaction. Enforce uniqueness in both directions and never auto-reassign.
5. Add explicit route-level auth policy while preserving the legacy PHP token path during staged rollout.
6. Add server-side session identifiers/revocation for PHP sessions and define cutover/recovery behavior.
7. Move Flutter session credentials to platform secure storage; keep PHP and Supabase sessions distinct until a controlled cutover.
8. Resolve CORS header policy for X-Supabase-Authorization where applicable.
9. Only after the owner lifts the hold, run verifier, replay, expiry, conflict, concurrency, logout/revocation, and integration tests.

## Stop conditions

Do not proceed to production identity migration if:
- The PHP database deployment or account inventory is unknown.
- There is no verified backup and rollback plan.
- Supabase phone verification cannot provide trustworthy evidence.
- The Supabase issuer/JWKS/audience configuration is not independently trusted.
- The linking transaction cannot enforce both uniqueness directions atomically.
- The server cannot preserve distinct verification of the PHP and Supabase credentials.

## Status

- Identity/session readiness findings documented.
- No source code or production configuration changed.
- No database migration or account mapping was applied.
- No tests, PHP execution, Composer checks, Flutter analysis, app execution, profiling, or APK build ran.
- This audit does not increase the weighted product-completion estimate.


### ID-09 — Required Flutter identity/session packages are not present in the declared dependencies

**Evidence**
- The inspected `pubspec.yaml` declares `shared_preferences` and `http` for the current API client.
- No `flutter_secure_storage` or `supabase_flutter` dependency is declared.

**Impact**
The current source does not yet contain the package-level foundations for platform-backed credential storage or a Supabase Auth client. Adding dependencies should be part of an approved implementation change, not silently mixed into the current audit-only phase.
