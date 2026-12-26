# PHP API — Supabase access-token verification contract

## Status
Design specification only. The PHP API is not yet configured to accept Supabase access tokens. No endpoint behavior or production authentication settings are changed by this document.

## Token acceptance rules
When implementation is approved, a Supabase-authenticated API route must:

1. Read the bearer token only from the Authorization header over HTTPS.
2. Obtain the project's issuer and JWKS endpoint from trusted server configuration, never from request parameters or token claims.
3. Retrieve the project's published JWKS over HTTPS with certificate validation, bounded connection/response timeouts, and a short cache. Refresh once when a previously unknown key ID is encountered to support key rotation.
4. Verify the signature using the key selected by the token's key ID and the algorithm declared by that trusted JWK. Do not accept none, algorithm downgrades, or the PHP API's existing shared-secret HS256 token as a Supabase token.
5. Validate issuer against the exact configured project issuer, audience against the expected authenticated audience, expiry, not-before when present, and a non-empty UUID subject. Require the expected authenticated role claim for user routes.
6. Treat all token claims as untrusted until signature and claim validation have succeeded. Do not authorize using user-editable metadata claims.
7. Resolve the verified subject only through users.supabase_auth_user_id. If no mapping exists, fail closed; do not silently fall back to phone-number matching or a client-provided user ID.
8. Check the mapped PHP account's blocked status on each authenticated request.

## Configuration boundary
The server deployment must supply, outside Git: the exact Supabase project issuer URL; the corresponding JWKS URL (or a fixed issuer-derived endpoint); expected audience and accepted signing algorithms; and a cache policy. Operational logging must never record bearer tokens.

Never put a Supabase secret key, service-role key, JWT signing secret, SMS token, or database password in Flutter, source control, or client-visible configuration.

## Migration and compatibility
- Keep the existing PHP HS256 session path separate during a deliberate transition; it is not interchangeable with Supabase Auth.
- Do not rewrite existing users.id values or foreign keys to match Supabase UUIDs.
- Link an existing account only after a trusted server-side flow has independently verified both the Supabase identity and control of the existing account. A matching phone string alone is not sufficient.
- The nullable unique users.supabase_auth_user_id column is only a mapping slot; adding it does not link any accounts.
- Do not enable Supabase login in Flutter until the SMS provider, issuer configuration, verifier implementation, mapping workflow, and rollback plan are ready.

## Required review before implementation
- Confirm the deployed PHP database is backed up and inspect its real account inventory.
- Confirm the deployed PHP runtime has the required cURL/OpenSSL capabilities and a pinned, reviewed JWT library version.
- Review the current Supabase signing-key format and official verification guidance before coding; do not assume a particular signing algorithm.
- Define key rotation, unknown-key refresh, issuer/audience validation, token expiry, blocked-account handling, and legacy-session retirement.
- After implementation is authorized, add focused verifier tests and integration tests. The project owner's current hold on tests, app execution, Flutter analysis, and APK builds remains in force; do not run them until explicitly authorized.