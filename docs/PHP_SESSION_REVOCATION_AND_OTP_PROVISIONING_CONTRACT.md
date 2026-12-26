# Gapino PHP Session Revocation and OTP Provisioning Contract

Date: 2026-12-26
Branch: design/no-ci-completion

## Status and scope

Design contract only. It defines the target behavior for server-managed PHP API sessions and the OTP-to-account provisioning boundary. It does not add routes, change JWT claims, create tables, change dependencies, alter Supabase settings, or modify Flutter.

No database mutation, PHP execution, Composer check, test, Flutter analysis, app execution, profiling, or APK build was performed.

## Current behavior confirmed by static review

- `tokenFor()` issues an HS256 JWT containing `sub`, `iat`, and `exp`, with a seven-day lifetime.
- The inspected `auth()` verifies signature/expiry and reloads the PHP user, but does not look up a server-side session record or a `jti`.
- Flutter stores the bearer token in SharedPreferences and local logout clears local token/user values only.
- There is no confirmed server-side session revoke endpoint or per-device session inventory.
- In `POST /v1/auth/verify-otp`, the OTP is consumed and its transaction committed before the user upsert and JWT issuance occur.

These are static observations from the inspected branch, not production runtime verification.

## Target session model

### Session identity

Each newly issued PHP API token should include:
- `iss`: exact configured PHP API issuer;
- `aud`: exact configured API audience;
- `sub`: PHP user UUID;
- `jti`: cryptographically random unique session identifier;
- `iat`: server-issued timestamp;
- `exp`: server-issued expiry;
- optional `auth_time` and a small version/purpose claim if required by the reviewed token policy.

Use a short, explicitly selected access-token lifetime appropriate to the app's refresh/re-authentication design. Do not silently change the existing seven-day token contract until client compatibility and rollout are planned.

The database should store a one-way hash of the session identifier (or another reviewed non-bearer lookup key), not the raw bearer token. A copied JWT must not be stored in a session table or logs.

### Proposed session record

Illustrative schema only; not an approved migration:

```sql
CREATE TABLE api_sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_id_hash TEXT NOT NULL UNIQUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    last_seen_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,
    revoke_reason TEXT,
    device_label TEXT,
    CONSTRAINT api_sessions_expiry_after_creation
        CHECK (expires_at > created_at)
);

CREATE INDEX api_sessions_user_active_idx
    ON api_sessions(user_id, expires_at DESC)
    WHERE revoked_at IS NULL;
```

The exact identifier type, retention, index, device metadata, and cleanup approach must be reviewed against the deployed database and privacy requirements before implementation. Do not store IP addresses or detailed device fingerprints by default; collect only what is justified for abuse prevention and support.

## Required token issuance sequence

1. Complete the OTP proof and resolve the PHP user.
2. Reject blocked or otherwise ineligible accounts.
3. Generate a cryptographically secure random `jti`.
4. Begin a database transaction.
5. Insert the session record with the hash of `jti` and the same server-calculated expiry used in the JWT.
6. Create the signed JWT with matching `sub`, `jti`, `iat`, `exp`, configured `iss`, and `aud`.
7. Commit the session record before returning the token.
8. If token creation or persistence fails, roll back and return a generic error. Never return a token whose session record was not committed.

The signing secret/key must be loaded from trusted server configuration, have adequate entropy, and never be committed or logged.

## Required request authentication sequence

For every route that requires a PHP API session:

1. Parse exactly one bearer credential from the expected Authorization header.
2. Verify signature and explicitly accepted algorithm; reject algorithm confusion and unsigned tokens.
3. Validate exact issuer, audience, expiry, not-before if present, and required claim types.
4. Validate `sub` as the expected PHP user identifier and `jti` as a valid session identifier.
5. Look up the hashed `jti` and require a matching session row for the same `sub`.
6. Require `revoked_at IS NULL` and `expires_at > NOW()`.
7. Reload the user and reject blocked/deleted accounts.
8. Apply route-specific authorization after authentication.

Fail closed if the session store is unavailable. Do not treat a valid signature alone as proof that the session remains active.

For high-traffic deployments, any cache of session status must have a short, explicitly bounded invalidation delay and must not defeat the promised revocation guarantee. The first implementation should prefer a direct database check until measured load justifies a reviewed cache.

## Logout and session-management contract

### Current-device logout

Proposed endpoint: `POST /v1/auth/logout`

- Authenticate the current PHP session using the full session lookup above.
- Set `revoked_at = NOW()` and a fixed reason code such as `user_logout` for that session.
- Make the operation idempotent.
- Return success only after the revocation update commits.
- Flutter clears its local token and user state after receiving success; if offline, it must clearly report that local credentials were cleared but server-side revocation could not be confirmed. The client must not claim remote revocation without server confirmation.

### Revoke all sessions

Proposed endpoint: `POST /v1/auth/logout-all`

- Require a fresh authentication step or another reviewed step-up proof.
- Revoke every active session for the authenticated PHP user in one transaction.
- Do not accept a user ID in the request body.
- Return only a generic completion result and optionally the count of sessions revoked if that does not expose sensitive information.

### Session inventory

A future account-security page may list the user's active sessions using minimal metadata such as created time, last-seen time, and a user-provided device label. Avoid exposing raw IP addresses, precise location, user-agent strings, or token identifiers unless a separately reviewed security need exists.

## OTP verification and account provisioning atomicity

The current route consumes the OTP and commits before the user upsert and token issuance. The target behavior should be:

1. Begin transaction and lock the selected eligible OTP row.
2. Check expiry, attempt limits, and password hash.
3. On invalid code, increment attempts and commit only that failed-attempt update.
4. On valid code, provision or load the PHP user within the same transaction.
5. Reject blocked accounts without issuing a session.
6. Create the server-side session record and signed token under the approved transaction sequence.
7. Consume the OTP and commit the user/session/OTP state consistently before returning the token.

If the signing or session persistence step fails, roll back user provisioning and OTP consumption together where the database operation permits. Avoid an externally visible state where an OTP is consumed but no usable authenticated session can be issued.

If any external side effect is introduced into this flow, such as SMS delivery, do not hold a database transaction open across a network call. Use a separate challenge/outbox state machine with explicit retry and idempotency semantics.

## Compatibility and rollout

1. Preserve existing legacy tokens during a defined transition window; do not require `jti` for old tokens and new tokens simultaneously without an explicit versioned validation rule.
2. Add server-side session records for newly issued tokens behind a disabled feature flag.
3. Decide how existing untracked tokens are expired or invalidated; do not pretend they can be individually revoked.
4. Update Flutter storage to platform-backed secure storage in a separate reviewed change, with safe migration and rollback of existing local sessions.
5. Add session revocation endpoints only after server-side lookup is deployed.
6. Pilot with controlled accounts after backup, observability, and rollback are confirmed.
7. Only after the owner lifts the hold, test logout, logout-all, expiry, replay, token tampering, database outage, account blocking, and multi-device behavior.

## Required safeguards

- Never log bearer tokens, signing keys, OTP values, OTP hashes, or full phone numbers.
- Never accept `user_id`, `sub`, `jti`, or session owner from request JSON for authorization.
- Do not expose admin/block flags as client-authoritative claims.
- Keep PHP API tokens and Supabase Auth tokens separate; do not forward one as the other.
- Do not use client metadata as trusted role or account ownership proof.
- Define session retention and cleanup without deleting records needed for incident investigation.
- Keep route-level authorization separate from authentication.

## Decisions required before implementation

- Confirm deployed PHP database, current schema, runtime database role, backup and restore procedure.
- Choose access-token lifetime and refresh/re-authentication policy.
- Choose session identifier storage/hash format and retention.
- Decide whether session inventory and remote logout are in the first release.
- Define secure-storage migration behavior on Android and other supported platforms.
- Define rollout treatment for already-issued seven-day tokens.
- Confirm rate limits, monitoring, and incident response ownership.

## Explicit hold

This document authorizes no PHP or Flutter code changes, dependency changes, database migration, Supabase configuration, OTP delivery, session revocation, account linking, tests, PHP execution, Composer checks, Flutter analysis, app execution, profiling, or APK build. All remain paused until separately approved.
