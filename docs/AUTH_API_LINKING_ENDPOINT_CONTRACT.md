# Gapino — PHP API account-linking endpoint contract

## Status

Design contract only. This file does not add routes, change authentication behavior, send OTPs, modify a database, or enable Supabase Auth. The current production-readiness hold remains in force.

## Current implementation boundary

- `backend/public/index.php` currently authenticates protected routes only with the PHP API's own HS256 token.
- `POST /v1/auth/verify-otp` issues that PHP token after the legacy phone-OTP flow.
- Flutter currently stores that token as `gapino_token` and sends it in the `Authorization` header.
- A PHP HS256 token is not a Supabase access token and must never be forwarded to Supabase as one.
- The PHP database migration adding nullable unique `users.supabase_auth_user_id` exists as source code only; it has not been applied to a deployed database.

## Endpoint 1 — create a legacy-account linking challenge

`POST /v1/auth/link-supabase/challenge`

Authentication:
- `Authorization: Bearer <existing PHP API access token>`
- HTTPS only.
- The PHP API resolves the account from the verified legacy token. The client cannot choose a target PHP user ID or phone number.

Request body:

```json
{}
```

Server behavior:
1. Require the account to be active and not blocked.
2. Send a fresh, short-lived OTP to the phone number already attached to that PHP account, using the configured trusted SMS provider.
3. Create a purpose-bound challenge record. Store only a password-hashed OTP, a random challenge identifier, account ID, expiry, attempt count, consumed timestamp, and minimal audit metadata.
4. Apply per-account, per-IP, and per-challenge rate limits. Do not reveal whether another account or phone number exists.
5. Never return the OTP in the response, logs, analytics, or debug output outside an isolated local-only environment.

Success response (illustrative):

```json
{
  "challenge_id": "opaque-random-id",
  "expires_in": 300
}
```

The challenge should expire after five minutes, be single-use, and have a small bounded number of verification attempts. The exact schema and rate limits must be reviewed before implementation.

## Endpoint 2 — verify both identities and link them

`POST /v1/auth/link-supabase`

Headers:
- `Authorization: Bearer <existing PHP API access token>`
- `X-Supabase-Authorization: Bearer <Supabase Auth access token>`
- HTTPS only.

The two credentials must remain separate. Do not put either bearer token in the JSON body, URL, query string, or logs. The reverse proxy must be explicitly configured to preserve the custom Supabase authorization header.

Request body:

```json
{
  "challenge_id": "opaque-random-id",
  "otp_code": "six-digit-code"
}
```

Required server sequence:
1. Validate the PHP bearer token using the existing PHP HS256 verifier and resolve its PHP user.
2. Independently validate the Supabase bearer token using the project's trusted issuer and published signing keys. Validate signature, allowed algorithm, issuer, audience, expiry, not-before when present, subject UUID, and authenticated role. Never accept the legacy PHP token as a Supabase token.
3. Resolve the Supabase subject and verified phone claim only from the verified token/provider data. Do not trust client-supplied IDs, phone numbers, or user metadata.
4. Lock and verify the outstanding account-link challenge for the PHP user. Check purpose, expiry, attempt limit, unused state, and OTP hash. Consume the challenge only in the same transaction that commits a successful link; failed attempts must be counted safely.
5. Require trustworthy phone-verification evidence from Supabase and a fresh OTP proof for the existing PHP account. Normalize both phone values on the server and require an exact match. If either provider cannot attest verified phone ownership, stop and route to a separate recovery/manual-review process. Never link based only on matching unverified strings.
6. Begin a database transaction and lock the PHP user row. Enforce both uniqueness directions: one Supabase UUID per PHP user and one PHP user per Supabase UUID.
7. If the exact same pair is already linked, return idempotent success without changing the mapping. If either identity is linked to a different account, reject without overwriting either mapping.
8. Mark the challenge consumed and write a minimal audit event in the same transaction. Audit fields may include PHP user ID, Supabase subject, outcome, timestamp, and correlation ID. Never record bearer tokens, OTP values, OTP hashes, or full phone numbers.
9. Commit before returning success. On any database failure, roll back the mapping and challenge consumption together.

Success response (illustrative):

```json
{
  "linked": true,
  "status": "linked"
}
```

Do not return either access token from this endpoint and do not silently exchange one session for the other. Flutter must continue to keep the PHP and Supabase sessions distinct during the staged migration.

## Error behavior

- Missing or invalid PHP session: `401`.
- Missing, invalid, expired, or incorrectly signed Supabase token: `401`.
- Invalid, expired, consumed, or exhausted challenge: generic `422` response.
- Conflicting existing mapping: `409`, with no automatic reassignment.
- Blocked account: reject linking and do not issue a new application session.
- Rate limit exceeded: `429` with a generic retry message.
- Provider unavailable or not configured: fail closed; do not create a partially linked account.
- Unexpected database or verification failure: generic server error; do not leak token, key, phone, or database details.

## Required data and configuration before implementation

- Confirm the actual deployed PHP database, schema version, account inventory, backup, and rollback procedure.
- Review and apply the existing nullable unique mapping migration only after the database is confirmed and backed up.
- Design a dedicated account-link challenge table or equivalent safe storage. Do not reuse general OTP rows without a purpose boundary and concurrency review.
- Confirm Supabase Auth phone OTP is configured with a real supported SMS provider and that verified phone claims are reliably available to the server.
- Configure the exact Supabase issuer, trusted JWKS source, expected audience, and accepted algorithms outside source control.
- Confirm the proxy preserves `X-Supabase-Authorization` and strips any client-supplied forwarding headers that could spoof identity.
- Define retention, rate limits, monitoring, recovery, and rollback before enabling the feature.
- Keep the endpoint disabled behind a server-side feature flag until the full flow is reviewed.

## Rollout boundary

1. Implement and review the Supabase JWT verifier as an isolated server component.
2. Add challenge storage and the two endpoints behind a disabled feature flag.
3. Review the transaction, unique constraints, logging, proxy behavior, and recovery paths.
4. Only after the owner lifts the no-test hold, run focused verifier, challenge-expiry, replay, concurrency, conflict, and integration tests.
5. Pilot with controlled accounts after database backup and SMS-provider confirmation.
6. Migrate selected API routes gradually; retain the legacy PHP token path until an explicit cutover and rollback plan is approved.

## Explicit hold

This contract authorizes no PHP code changes, database migration, Supabase Auth configuration, SMS-provider setup, account linking, Flutter integration, tests, app execution, Flutter analysis, or APK builds. Those remain on hold until separately approved.
