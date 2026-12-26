# Gapino — WP-27 Cross-Domain API Consistency and Integration Standard

## 1. Purpose and boundary

WP-27 defines shared API conventions for PHP-backed product domains so Messaging, Profile/Social, Groups, Media, Gold/Marketplace, Games, Support and Privacy do not invent incompatible request, response, pagination, idempotency, authorization or error semantics.

This is a target standard, not a statement that these endpoints exist. It does not change PHP or Flutter source, database schema, providers or production settings. No tests, execution, SQL, build or deployment are performed.

## 2. Governing architecture

- PHP-first Phase 1 remains the accepted initial identity path.
- PHP JWT and Supabase Auth JWT remain distinct credentials.
- Each domain has one authoritative writer; clients may cache, queue and practice locally but cannot assert server-authoritative balances, memberships, moderation decisions, competitive results or entitlements.
- Authorization is evaluated on the server for every resource and action.
- Validate access before filtering, searching, ranking, returning metadata or issuing media grants.
- Domain ownership and cross-service writes must be explicit; no silent dual-writer arrangement.
- All remote operations require a configured HTTPS API endpoint and a server-confirmed authenticated session.

## 3. Response envelope

Proposed common success envelope:
```json
{
  "ok": true,
  "data": {},
  "meta": {
    "request_id": "<opaque-id>",
    "server_time": "<UTC timestamp>"
  },
  "error": null
}
```

Proposed error envelope:
```json
{
  "ok": false,
  "data": null,
  "meta": {
    "request_id": "<opaque-id>",
    "server_time": "<UTC timestamp>"
  },
  "error": {
    "code": "STABLE_MACHINE_CODE",
    "message_key": "localized.message.key",
    "retryable": false,
    "details": {}
  }
}
```

Rules:
- Never return stack traces, SQL errors, secrets, OTPs, bearer tokens or provider payloads.
- `message_key` is stable and clients localize it; human-readable server messages are not protocol identifiers.
- `details` contains only safe field-level validation hints, never private resource data.
- `request_id` is opaque and can be used for support correlation after sensitive-data redaction.
- Do not leak whether a private account, phone number, group or conversation exists when policy requires indistinguishable responses.

## 4. Error taxonomy

Shared codes (domain-specific additions must be registered):
- `CONFIGURATION_MISSING`
- `VALIDATION_FAILED`
- `UNAUTHENTICATED`
- `TOKEN_EXPIRED`
- `SESSION_REVOKED`
- `FORBIDDEN`
- `NOT_FOUND`
- `CONFLICT`
- `PRECONDITION_FAILED`
- `RATE_LIMITED`
- `IDEMPOTENCY_CONFLICT`
- `CURSOR_INVALID`
- `RESOURCE_STATE_INVALID`
- `POLICY_REJECTED`
- `DEPENDENCY_UNAVAILABLE`
- `NETWORK_UNAVAILABLE`
- `SERVER_UNAVAILABLE`
- `UNEXPECTED_RESPONSE`

Client behavior:
- Retry only errors explicitly classified as retryable and only where operation semantics permit.
- Never retry a non-idempotent create/payment/reward action without an idempotency key.
- Treat network timeout after a write as unknown outcome; query by operation ID/idempotency key before replay.
- Do not convert 403/404 into a client-side assumption that a resource is deleted.
- Keep raw error bodies out of logs if they may contain identifiers or user content.

## 5. Authentication and authorization

- Protected routes require a PHP-issued credential in Phase 1.
- The server derives actor identity from the verified credential; ignore client-supplied actor/user IDs for authorization.
- Resource access checks include ownership, membership, visibility, block state, role capability, lifecycle state and moderation restrictions as relevant.
- Admin/staff operations require separate server-side RBAC, scoped permissions and audit events; a generic `is_admin` flag is insufficient.
- Public endpoints still require rate limits, abuse protection and output minimization.
- Supabase Storage/Realtime policies require a separately verified Supabase-compatible identity; PHP token is never substituted.

## 6. Idempotency and concurrency

For retryable writes, proposed request header:
`Idempotency-Key: <opaque-client-generated-key>`

Server contract:
- Scope key by authenticated principal, operation and relevant resource.
- Persist request fingerprint, processing state, result reference and retention expiry.
- Same key + same semantic payload returns the original result.
- Same key + different semantic payload returns `IDEMPOTENCY_CONFLICT`.
- Concurrent duplicate submissions serialize or converge on one result.
- Financial, reward, membership-invite, message-send and other high-impact operations must not depend on client-only duplicate suppression.
- Idempotency records and domain state changes must commit atomically where they share one database.
- Cross-service operations require an explicit outbox/saga/reconciliation design; no distributed transaction is assumed.

## 7. Pagination and ordering

Proposed cursor envelope:
```json
{
  "items": [],
  "page": {
    "next_cursor": "<opaque-or-null>",
    "has_more": false
  }
}
```

Rules:
- Prefer opaque cursors bound to query, principal and sort version.
- Define deterministic ordering with a unique tie-breaker.
- Enforce page-size maximum server-side.
- Do not expose raw database offsets or internal SQL.
- Cursor invalidation after permission changes must not bypass fresh authorization.
- Messaging history, search results, moderation queues and marketplace listings each define their own stable sort semantics.
- Do not infer read/delivery order from client timestamps alone.

## 8. Versioning and compatibility

- Version public API paths under `/v1`; incompatible contract changes require a new version or a documented migration window.
- Additive optional fields may be introduced only when old clients safely ignore them.
- Clients must tolerate unknown optional response fields and reject malformed required fields.
- Never silently reinterpret existing field meaning (e.g. score vs XP vs Gold, seen vs delivered, member vs follower).
- Deprecation requires usage evidence, communication and rollback plan.
- Database migrations must be expand/contract, backward-compatible during rollout, backed up and separately approved.

## 9. Domain contract checklist

Every domain route specification must define:
1. Owner and authoritative data store.
2. Actor and resource authorization rules.
3. Request schema and validation.
4. Response schema and privacy classification.
5. Error codes and retryability.
6. Idempotency requirements.
7. Pagination/order semantics if collection.
8. Concurrency and state transition rules.
9. Audit/retention requirements.
10. Offline/cache behavior and conflict resolution.
11. Abuse/rate-limit controls.
12. Observability without sensitive payloads.
13. Rollback and migration compatibility.
14. Acceptance evidence and release gate.

## 10. Domain-specific invariants

- **Messaging:** accepted by server is distinct from queued locally, delivered, read or seen; message IDs and client IDs are distinct; history authorization is per conversation/room membership.
- **Profile/Social:** private fields never leak through public DTOs; block rules override follow/discovery; contact matching requires explicit consent.
- **Groups/Pages:** membership, role, owner and publication state are server-authoritative; ownership transfer and archive/delete are audited.
- **Media:** private by default; upload authorization, quarantine, scanning, short-lived grants, revoke and retention are explicit.
- **Gold/Commerce:** integer minor units, append-only ledger, server-authoritative balance, atomic order/entitlement, verified provider callbacks, refund/reconciliation; client never posts a balance.
- **Games:** practice score, competitive score, XP and Gold are separate; competitive session and reward result are server-validated.
- **Notifications:** user preference, OS permission, server consent, device token and provider delivery are distinct states.
- **Support/Moderation:** ticket/report lifecycle, staff notes, evidence visibility, appeal independence and audit are explicit.
- **Privacy:** consent records and data-rights requests are auditable; export/deletion jobs have verifiable completion state and legal-hold policy.

## 11. Flutter integration pattern

Proposed shared client boundaries:
- `ApiConfig`: validated base URL and environment.
- `ApiTransport`: request, timeout, headers, token attachment and safe decoding.
- `ApiResult<T>`: typed success/failure, retryability and request ID.
- `SessionRepository`: authenticated PHP session lifecycle.
- Domain repositories: domain DTOs and business operations; no direct SharedPreferences token reads.
- Local stores: account/session-generation scoped cache and outbox only.

Domain widgets must not duplicate token handling, parse arbitrary server error strings or invent local success for remote writes. Offline-only practice must be visibly distinguished from server-confirmed operations.

## 12. Delivery and integration order

1. A0 identity/config/session semantics.
2. Shared response/error/transport conventions.
3. Messaging and profile/social contracts.
4. Groups/moderation and media authorization.
5. Commerce ledger/order and marketplace.
6. Games competitive/reward APIs.
7. Notifications, support, privacy and staff operations.
8. Cross-domain integration and release evidence.

Work can be designed in parallel; shared PHP router/schema and Flutter transport edits must be serialized and reviewed for conflicts.

## 13. Decisions and exclusions

Open decisions remain: permanent identity authority, canonical data owner per domain, deployed DB status, API domain/TLS, provider choices, staff/service ownership and retention policy.

This document does not select vendors, invent live endpoints, define executable SQL or approve implementation. All routes and schemas require fresh source/schema inspection and owner authorization.

## 14. Explicit non-actions

No source, dependency, schema, database, user data, token, secret, provider, workflow or production setting is modified. No test, analysis, runtime, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB, deployment or store submission is performed.
