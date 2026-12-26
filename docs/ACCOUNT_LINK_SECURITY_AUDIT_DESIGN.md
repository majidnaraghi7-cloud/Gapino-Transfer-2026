# Gapino account-link security audit design

## Status

Design-only. This document is based on static review of the current PHP schema and the account-linking design documents. It does not create tables, modify application code, write to a database, configure Supabase, or enable account linking.

## Goals

The audit trail should answer:
- which internal PHP account was involved;
- which verified Supabase subject was involved, if verification reached that stage;
- what high-level outcome occurred;
- when it occurred and which request/correlation ID ties together server logs;
- whether the event was a success, conflict, failed proof, rate limit, or operational failure.

It must not become a second credential store or a source of sensitive authentication material.

## Proposed event model

Illustrative SQL for review only:

```sql
CREATE TABLE account_link_security_events (
    id BIGSERIAL PRIMARY KEY,
    php_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    supabase_subject UUID,
    event_type VARCHAR(40) NOT NULL,
    outcome VARCHAR(32) NOT NULL,
    correlation_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT account_link_security_events_event_type_check
        CHECK (event_type IN (
            'challenge_requested',
            'challenge_delivery_failed',
            'challenge_rejected',
            'link_attempted',
            'link_completed',
            'link_conflict',
            'link_rejected'
        )),
    CONSTRAINT account_link_security_events_outcome_check
        CHECK (outcome IN (
            'accepted',
            'rejected',
            'rate_limited',
            'provider_failed',
            'conflict',
            'internal_error'
        ))
);

CREATE INDEX account_link_security_events_user_created_idx
    ON account_link_security_events(php_user_id, created_at DESC);

CREATE INDEX account_link_security_events_correlation_idx
    ON account_link_security_events(correlation_id);
```

This schema is intentionally narrow. A nullable Supabase subject allows recording early failures before a Supabase identity has been successfully verified. A correlation ID should be generated server-side for each request or logical operation.

## What must never be recorded

- OTP plaintext or OTP hashes;
- PHP or Supabase bearer tokens;
- JWT payloads or raw claims;
- signing keys, JWKS responses, or provider secrets;
- full phone numbers or raw SMS request/response bodies;
- request bodies, authorization headers, cookies, or unfiltered exception traces;
- client-supplied identity values that have not been independently verified.

Do not put secrets in exception messages or attach raw provider payloads to audit events.

## Event semantics

- `challenge_requested`: write only after a challenge record is successfully created. It does not contain the destination phone.
- `challenge_delivery_failed`: record a generic provider failure code. If provider delivery outcome is ambiguous, invalidate the challenge and record the uncertainty without exposing provider payload.
- `challenge_rejected`: use a generic outcome for invalid, expired, consumed, or exhausted challenges. Do not distinguish these in client-facing responses.
- `link_attempted`: record only after both token verifiers have succeeded and the Supabase subject is trusted.
- `link_completed`: write in the same database transaction as the identity mapping and challenge consumption. If the transaction rolls back, this event must roll back too.
- `link_conflict`: record a mapping conflict without changing either mapping. The verified identities may be included only if both are trusted and retention is approved.
- `link_rejected`: generic rejection for phone-proof or policy failure.

For invalid OTP attempts, update the challenge attempt counter under row lock. Avoid writing one permanent audit row per guessed code if that creates a storage-amplification risk; aggregate counts or apply bounded event retention.

## Transaction and consistency rules

1. Generate a server-side correlation ID before processing.
2. Validate credentials independently before beginning the mapping transaction.
3. In the transaction, lock records in a consistent order: PHP user, challenge, then any mapping rows needed for conflict checks. Keep the order identical across all code paths to reduce deadlock risk.
4. Write successful mapping, challenge consumption, and `link_completed` audit event in one transaction.
5. For failed OTP attempts, commit the attempt counter update separately without consuming the challenge.
6. For a mapping conflict, do not modify the existing mapping. Record a conflict event in a separate short transaction after rolling back the attempted mapping transaction, or use a savepoint with carefully reviewed semantics.
7. Never claim success to the client before the database commit succeeds.

## Access and retention

- The runtime API database role should be allowed to insert audit events but not update or delete them.
- Administrative read access should be narrowly scoped and audited separately.
- Do not expose these events through normal profile, support, or user-facing API endpoints.
- Define a retention window before launch. Purge by a scheduled, controlled process; do not rely on an index to delete old rows.
- If legal or operational requirements need longer retention, document the reason and restrict access accordingly.
- Consider partitioning only if measured event volume justifies the additional operational complexity.

## Operational safeguards

- Use generic client-facing errors; preserve useful but redacted server-side error categories.
- Rate-limit challenge creation by account and source IP.
- Rate-limit challenge verification and bound the number of retained failure events.
- Monitor spikes in conflict, provider failure, invalid challenge, and internal error outcomes.
- Never include the correlation ID in a way that grants access; it is diagnostic metadata only.
- Ensure proxy and application logs redact both Authorization headers and the custom Supabase authorization header.

## Open decisions

- Final retention period and deletion process.
- Whether to store source IP at all; if required, prefer short retention and documented access restrictions.
- Whether a trusted Supabase subject may be retained for rejected linking attempts.
- The deployed PHP database role and how insert-only audit permissions will be enforced.
- Whether a dedicated audit schema is warranted in the deployed environment.

## Explicit hold

This is a design document only. It authorizes no table creation, migration, PHP implementation, logging configuration, Supabase changes, SMS configuration, account linking, Flutter integration, tests, PHP execution, Flutter analysis, or APK build. All remain paused pending explicit approval.
