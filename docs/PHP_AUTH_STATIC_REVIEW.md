# Gapino PHP API — authentication static review

## Review scope

Static inspection of `backend/public/index.php`, `backend/composer.json`, and the account-linking and Supabase JWT design contracts on branch `design/no-ci-completion`.

This review did not execute PHP, install dependencies, connect to a database, send OTPs, modify runtime code, or run tests.

## Current implementation observed

- The API is a single procedural entry point in `backend/public/index.php`.
- `POST /v1/auth/request-otp` creates a six-digit OTP, stores a password hash, applies phone/IP request limits, and delegates delivery to an HTTPS SMS endpoint.
- `POST /v1/auth/verify-otp` checks the OTP hash and attempt counters, consumes the OTP, upserts the PHP `users` row by phone, and issues a seven-day application token.
- `tokenFor()` signs the PHP application token with the configured shared `JWT_SECRET` using HS256.
- `auth()` verifies that legacy token with the same shared secret, then loads the PHP user and checks the blocked flag.
- Protected routes currently call `auth()` before route dispatch. There is no Supabase-token verification path in this entry point.
- `composer.json` currently requires PHP 8.2+, PDO, JSON, firebase/php-jwt ^6.11, and vlucas/phpdotenv ^5.6. It declares a PSR-4 namespace for `Gapino\\` mapped to `src/`.

## Findings and implementation implications

### 1. Keep the two token trust domains separate

The existing HS256 token is an application session token, not a Supabase access token. It must not be passed to Supabase or accepted by a future Supabase verifier. The legacy verifier and any future Supabase verifier must have separate entry points and explicit token-purpose boundaries.

### 2. Do not change the global authentication gate yet

The current `$u=auth()` gate runs before the protected-route dispatch. Replacing it globally would risk breaking every existing PHP-authenticated route. A staged migration should introduce an explicit route-level authentication policy only after the new verifier, account mapping, and rollback path are reviewed. Existing routes should continue to use the legacy verifier until a separately approved cutover.

### 3. The current OTP table is not yet an account-link challenge store

The existing OTP flow is purpose-specific to phone sign-in. The linking contract requires a separate purpose-bound challenge with an opaque identifier, account binding, expiry, attempt limits, single-use semantics, and atomic consumption with the mapping transaction. Do not reuse the sign-in OTP rows for account linking without a separate schema and concurrency review.

### 4. Account mapping must fail closed

The future Supabase path must resolve the verified Supabase subject only through the unique `users.supabase_auth_user_id` mapping. It must not fall back to phone matching, accept a client-selected PHP user ID, or overwrite a conflicting mapping. The existing nullable mapping migration remains a source file only until the deployed PHP database is identified, backed up, and explicitly approved for migration.

### 5. Avoid mixing identity migration with routine endpoint refactoring

The current entry point contains unrelated room, lookup, conversation, message, and subscription routes. Authentication migration should be isolated from unrelated behavior. A future refactor should preserve request/response contracts and be split into small, reviewable changes.

### 6. Operational prerequisites remain unresolved

Before implementation or activation, the project still needs confirmation of:
- the actual deployed PHP database, schema version, account inventory, backup, and rollback procedure;
- a supported and configured SMS provider for Supabase phone authentication;
- the exact Supabase issuer, JWKS source, audience, and accepted signing algorithms;
- trustworthy verified-phone evidence from the Supabase token/provider;
- reverse-proxy handling for the separate Supabase authorization header;
- challenge-table design, retention, rate limits, monitoring, and recovery procedures.

## Recommended implementation sequence

1. Confirm deployment and database facts without changing production state.
2. Review the Supabase project's current signing-key configuration and official verification guidance.
3. Design a small PSR-4 authentication module boundary under `backend/src/`, keeping legacy HS256 verification unchanged.
4. Implement the Supabase verifier only after its issuer, audience, key format, and algorithm are confirmed.
5. Design and review a dedicated account-link challenge migration and transactional service.
6. Add linking routes behind a disabled server-side feature flag.
7. Obtain explicit approval to lift the test hold before running focused security and integration tests.
8. Pilot only after backup, provider configuration, and rollback readiness are confirmed.

## Explicit hold

This document is a static review only. It does not authorize PHP source changes, Composer changes, database migrations, Supabase Auth configuration, SMS setup, account linking, Flutter integration, tests, app execution, Flutter analysis, or APK builds. Those remain paused until separately approved.
