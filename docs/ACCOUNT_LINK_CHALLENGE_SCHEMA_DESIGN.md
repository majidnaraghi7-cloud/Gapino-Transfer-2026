# Gapino account-link challenge storage design

## Status and scope

Design-only proposal based on a static review of `backend/database/schema.sql`, `backend/public/index.php`, the identity-mapping migration, and the account-linking endpoint contract.

No migration is included for execution. No database was queried or modified. No OTP was sent, no account was linked, and no tests or application builds were run.

## Why a separate challenge table is required

The existing `otp_codes` table is designed for phone sign-in and is keyed operationally by phone. Account linking is a different security purpose: it must be bound to the already authenticated PHP account, be single-use, resist replay, and be consumed atomically with the identity mapping. Reusing general sign-in OTP rows would blur those trust boundaries.

## Proposed table shape

The following is illustrative SQL for review only, not an approved migration:

```sql
CREATE TABLE account_link_challenges (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    code_hash TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    attempts SMALLINT NOT NULL DEFAULT 0,
    consumed_at TIMESTAMPTZ,
    request_ip INET,
    CONSTRAINT account_link_challenges_attempts_nonnegative
        CHECK (attempts >= 0),
    CONSTRAINT account_link_challenges_expiry_after_creation
        CHECK (expires_at > created_at)
);

CREATE INDEX account_link_challenges_user_created_idx
    ON account_link_challenges(user_id, created_at DESC);

CREATE INDEX account_link_challenges_expiry_idx
    ON account_link_challenges(expires_at)
    WHERE consumed_at IS NULL;
```

### Field rules

- `id`: opaque random challenge identifier; it is not an authentication credential.
- `user_id`: derived only from the verified legacy PHP session, never from request JSON.
- `code_hash`: password hash of the six-digit code; never store plaintext OTP.
- `created_at` and `expires_at`: server-generated timestamps; proposed lifetime is five minutes.
- `attempts`: incremented under row lock for every invalid attempt; proposed maximum is five.
- `consumed_at`: set only when a successful link transaction commits.
- `request_ip`: minimal rate-limit/audit metadata; apply retention and privacy policy.

The table intentionally does not store the Supabase bearer token, Supabase signing data, full phone number, OTP plaintext, or a client-selected Supabase subject.

## Challenge creation sequence

1. Authenticate using the existing PHP token and derive the PHP user ID from the database.
2. Reject blocked accounts.
3. Apply account/IP rate limits before issuing another code.
4. Generate a cryptographically secure six-digit code and a challenge UUID on the server.
5. Insert a short-lived challenge containing only the password hash.
6. Send the code to the phone already attached to that PHP account through the configured HTTPS SMS provider.
7. If delivery fails, invalidate/delete that newly created challenge and return a generic provider error; do not leave a usable challenge whose code was not delivered.
8. Return only the opaque challenge ID and expiry duration. Never return the OTP.

Because SMS delivery is an external side effect, the implementation must define failure handling and idempotency carefully. A provider timeout can be ambiguous; a retry must not accidentally create multiple simultaneously valid challenges for the same account. A future implementation should serialize challenge issuance per user and invalidate prior unconsumed challenges in the same database transaction.

## Verification and consumption sequence

1. Independently verify the PHP bearer token and Supabase bearer token before entering the mapping transaction.
2. Begin a database transaction.
3. Lock the PHP user row and the challenge row with `SELECT ... FOR UPDATE`; ensure the challenge belongs to that user.
4. Check expiry, purpose-by-table, unused state, and attempt limit.
5. On an invalid OTP, increment attempts while holding the row lock and commit that failed-attempt update. Return a generic verification error.
6. On a valid OTP, require verified phone evidence from the verified Supabase token/provider and compare normalized values server-side.
7. Enforce both identity uniqueness directions. Treat an already-existing identical pair as idempotent success; reject all conflicting pairs without reassignment.
8. Set `consumed_at` and write the mapping plus minimal audit data in the same transaction.
9. Commit once. Any failure before commit must roll back both challenge consumption and mapping changes.

Never consume the challenge before all identity and conflict checks succeed. Never return access tokens from the linking endpoint.

## Supporting audit record

A separate audit table may be introduced after retention and access requirements are decided. If approved, it should contain only:
- internal PHP user UUID;
- verified Supabase subject UUID;
- outcome code (for example linked, rejected_conflict, rejected_phone_proof);
- timestamp and correlation ID.

It must not contain OTP values or hashes, bearer tokens, signing keys, full phone numbers, or raw provider payloads. Audit writes for successful linking must share the mapping transaction.

## Static integration finding: CORS preflight

The reviewed `backend/public/index.php` currently allows only `Authorization, Content-Type` in `Access-Control-Allow-Headers`. The proposed endpoint contract uses a separate `X-Supabase-Authorization` header. If browser-based clients or a webview call the API cross-origin, preflight will fail unless the header is explicitly allowed. Any future change must also validate the configured origin and must not reflect arbitrary origins. Android native HTTP clients may not use browser CORS, but this does not remove the need to configure the deployed proxy/header forwarding correctly.

This is a finding for future implementation, not a request to widen CORS now.

## Retention and cleanup

Expired or consumed challenges should be removed by a scheduled retention process after the minimum security/audit window. Do not rely on a partial index as cleanup. The retention period must be selected with operational and privacy requirements; no cleanup job is configured by this proposal.

## Decisions required before migration

- Confirm the actual deployed PHP database and its current schema/version.
- Back up the database and document restore/rollback.
- Confirm whether challenge issuance should allow one or multiple active challenges per user; recommended default is one active challenge.
- Set account/IP issuance and verification rate limits.
- Confirm SMS provider delivery semantics and retry behavior.
- Decide audit retention and who can read audit events.
- Review index and lock behavior against the deployed PostgreSQL version and expected traffic.

## Explicit hold

This is a design note only. It does not authorize creating the table, applying the identity-mapping migration, modifying PHP routes or CORS, configuring Supabase Auth or SMS, linking accounts, changing Flutter, running tests, executing PHP, analyzing Flutter, or building an APK. All remain paused until explicit approval.
