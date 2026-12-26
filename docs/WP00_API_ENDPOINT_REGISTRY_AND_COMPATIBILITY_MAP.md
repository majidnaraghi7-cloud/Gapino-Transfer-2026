# Gapino — API Endpoint Registry and Compatibility Map

Date: 2026-12-26
Branch: design/no-ci-completion
Status: documentation-only API inventory and proposed contract registry. Existing routes are distinguished from target routes; no endpoint is implemented or activated by this document.

## 1. Purpose and constraints

This registry turns the accepted PHP-first Phase 1 and canonical data ownership matrix into a single API boundary map. It prevents Flutter, PHP and Supabase from independently inventing route semantics or accepting incompatible credentials.

It is not evidence that the PHP service is deployed, production-ready or reachable. The repository's PHP README describes a development foundation. The existing Flutter shell is not yet wired to ApiService. All target routes below remain proposals unless explicitly marked as currently present in repository source.

Hard rules:
- Preserve existing Messaging and YOU & ME navigation locations.
- PHP bearer credentials authenticate only PHP routes. They are never Supabase Auth, Storage, RLS or Realtime credentials.
- Every protected route derives the actor from the verified PHP session; never trust client-supplied actor, owner, sender, role, admin or recipient authority.
- Each domain has one write authority as defined in WP00 canonical data ownership matrix.
- Do not silently break or repurpose legacy routes. Additive evolution or explicit versioned migration only.
- Private data and money fail closed when identity, permission, ownership or provider verification is uncertain.
- No implementation, schema, provider, test, build or deployment is authorized.

## 2. Common HTTP and transport contract

### 2.1 Origin and transport

- One explicit environment configuration supplies the API origin.
- HTTPS is mandatory outside isolated local development.
- Reject missing, malformed, credential-bearing, query-bearing, fragment-bearing or user-controlled API origins.
- Never silently fall back to localhost, a guessed domain or a public demo endpoint.
- Redirects must not forward Authorization credentials to a different origin.
- Use bounded connect/read timeouts, response-size limits, cancellation and safe retry policy.
- Never disable TLS verification in production.
- Redact Authorization, OTP, phone, message content, private profile fields and provider credentials from logs and analytics.

### 2.2 Headers

| Header | Contract |
|---|---|
| Authorization | Bearer PHP session token on protected PHP routes only |
| Accept | application/json |
| Content-Type | application/json; charset=utf-8 for JSON bodies |
| X-Request-ID | Opaque client-generated diagnostic ID; server validates length/format and returns its effective request ID |
| Idempotency-Key | Required on retryable create/send/claim/payment mutations; same key and payload across retries |
| If-Match | Optional future optimistic concurrency token for mutable resources; only where endpoint contract explicitly defines it |

No client-supplied user/account/role header is accepted as authority. The server derives the principal from the token.

### 2.3 Success and error envelopes

Target success envelope:

```json
{
  "data": {},
  "meta": {
    "request_id": "opaque-request-id"
  }
}
```

Target error envelope:

```json
{
  "error": {
    "code": "STABLE_MACHINE_CODE",
    "message": "Safe user-facing summary",
    "details": {},
    "request_id": "opaque-request-id"
  }
}
```

Rules:
- Keep HTTP status meaningful; never return HTTP 200 for a failed operation.
- Error codes are stable API identifiers, not localized display strings.
- Details must be safe and must not reveal whether a private account/resource exists.
- Validation details may identify field names and allowed constraints but must not echo secrets or private submitted values.
- Legacy flat {"error":"..."} responses remain a compatibility concern until the server is explicitly upgraded; the client adapter must handle known legacy shapes without treating malformed payloads as success.
- A malformed/empty success body is malformed_response, not an empty success object.

### 2.4 Status mapping

| HTTP | Stable code family | Client interpretation |
|---|---|---|
| 400 | BAD_REQUEST, CURSOR_INVALID | Correct request or restart pagination; no blind retry |
| 401 | SESSION_INVALID | Stop protected work; invalidate only the matching auth generation |
| 403 | FORBIDDEN, ACTION_NOT_ALLOWED | Authenticated but not authorized; no automatic retry |
| 404 | RESOURCE_NOT_FOUND | Resource unavailable or intentionally concealed |
| 409 | CONFLICT, IDEMPOTENCY_CONFLICT, STATE_CHANGED | Reconcile authoritative state; do not generate a new key automatically |
| 413 | PAYLOAD_TOO_LARGE | Permanent until user changes content |
| 422 | VALIDATION_FAILED | Show field-safe error; retry only after edit |
| 429 | RATE_LIMITED | Respect Retry-After or retry_after_seconds; bounded backoff |
| 5xx | SERVICE_UNAVAILABLE, INTERNAL_ERROR | Bounded exponential backoff with jitter for safe idempotent operations |
| no response | DELIVERY_UNKNOWN | Preserve original idempotency key and payload; reconcile before creating a new operation |

## 3. Resource, identifier and time conventions

- IDs are opaque strings. Clients must not infer ownership, privilege or resource existence from prefixes or shape.
- JSON uses UTF-8. Field names are snake_case.
- Timestamps use RFC 3339 UTC; clients display local time without rewriting server timestamps.
- Money and Gold amounts use integer minor units or integer Gold units, never floating point.
- Phone numbers are normalized and verified server-side; never expose full phone numbers in general logs or discovery responses.
- Pagination uses opaque cursor tokens scoped to the authenticated principal, endpoint and query shape. No client-generated offsets for private feeds.
- List responses include items, optional next_cursor, and bounded page size. Invalid/stale cursors return a stable error.
- Mutation responses return the authoritative resource representation and server timestamps.

## 4. Current repository routes versus target route registry

“Current” means observed in repository source/static contracts, not deployed production behavior. “Proposed” means design only.

| Domain | Method and path | Status in repository | Auth / owner | Purpose and compatibility rule |
|---|---|---|---|---|
| Health | GET /health | Current | Public, PHP service | Liveness only; do not expose secrets, configuration or database internals |
| OTP request | POST /v1/auth/request-otp | Current legacy | Public rate-limited; PHP auth | Retain path; evolve response additively to challenge/expiry/retry contract after server hardening |
| OTP verify | POST /v1/auth/verify-otp | Current legacy | Public rate-limited; PHP auth | Retain path; issue PHP token only after atomic OTP/account/session transaction |
| Current account | GET /v1/me | Current | PHP bearer; PHP account | Validate session server-side and return safe current-user projection |
| Logout/revoke | POST /v1/auth/logout | Proposed | PHP bearer; PHP session | Revoke current server-side session; local sign-out and remote revoke result must be distinct |
| Conversations list | GET /v1/conversations | Current foundation; pagination target | PHP bearer; PHP messaging | Preserve path; add bounded cursor pagination without changing actor identity |
| Conversation create | POST /v1/conversations | Current foundation | PHP bearer; PHP messaging | Idempotent create; derive initiating account from session |
| Conversation detail | GET /v1/conversations/{id} | Current foundation / contract target | PHP bearer; PHP messaging | Return only if caller is authorized participant |
| Message history | GET /v1/conversations/{id}/messages | Current foundation; latest-100 limitation | PHP bearer; PHP messaging | Add opaque cursor and stable ordering; preserve existing default compatibility during migration |
| Send text message | POST /v1/conversations/{id}/messages | Current foundation | PHP bearer; PHP messaging | Require stable client_message_id/Idempotency-Key; server validates membership/block state |
| Message state | GET /v1/messages/{id} | Proposed | PHP bearer; PHP messaging | Reconcile pending/unknown delivery state without leaking inaccessible message existence |
| Read cursor | POST /v1/conversations/{id}/read-cursor | Proposed | PHP bearer; PHP messaging | Update explicit read position only if read state is enabled |
| Rooms list | GET /v1/rooms | Current | PHP bearer or current route policy; PHP rooms | Legacy public-room primitive only; not a full group/channel API |
| Room messages | GET/POST /v1/rooms/{id}/messages | Current | PHP bearer; PHP rooms | Preserve as legacy public-room behavior; do not reinterpret as private group membership |
| Profile | GET /v1/me/profile | Proposed | PHP bearer; PHP profile | Return privacy-filtered self profile and version |
| Profile update | PATCH /v1/me/profile | Proposed | PHP bearer; PHP profile | Allowlisted fields, validation, revision/If-Match conflict behavior |
| Privacy settings | GET/PATCH /v1/me/privacy | Proposed | PHP bearer; PHP profile/privacy | Server-owned privacy policy; no client-only enforcement |
| Block list | GET /v1/me/blocks | Proposed | PHP bearer; PHP safety/social | Return only caller's block relationships |
| Block / unblock | PUT/DELETE /v1/me/blocks/{account_id} | Proposed | PHP bearer; PHP safety/social | Idempotent and server-enforced across messages, discovery, groups, stories and notifications |
| User discovery | GET /v1/people | Proposed | PHP bearer; PHP social | Consent/discoverability and privacy-filtered search; no phone enumeration |
| Follow / unfollow | PUT/DELETE /v1/people/{account_id}/follow | Proposed | PHP bearer; PHP social | Idempotent relationship mutation; block rules take precedence |
| Groups list/detail | GET /v1/groups[/{id}] | Proposed | PHP bearer; PHP groups | Membership and visibility checked server-side |
| Group membership | POST/DELETE /v1/groups/{id}/memberships | Proposed | PHP bearer; PHP groups | Join/leave/request semantics explicit; actor and role never client asserted |
| Group invitations | POST /v1/groups/{id}/invitations | Proposed | PHP bearer; PHP groups | Role-gated; short-lived, revocable and single-use as policy requires |
| Channel list/detail | GET /v1/channels[/{id}] | Proposed | PHP bearer; PHP publishing | Separate publisher-led model from group chat |
| Channel follow | PUT/DELETE /v1/channels/{id}/followers/me | Proposed | PHP bearer; PHP publishing | Subscription does not confer publishing rights |
| Notification preferences | GET/PATCH /v1/me/notification-preferences | Proposed | PHP bearer; PHP notifications | Separate product preferences from Android OS permission |
| Device registration | POST/DELETE /v1/me/devices | Proposed | PHP bearer; PHP notifications | Register/rotate/revoke device token; provider is delivery adapter only |
| Media upload intent | POST /v1/media/upload-intents | Proposed, gated | PHP bearer + approved media service | Not available until identity bridge, private object store and content authorization are approved |
| Media completion | POST /v1/media/{id}/complete | Proposed, gated | PHP bearer + approved media service | Verify object, ownership, size/type and moderation before attachment use |
| Wallet balance | GET /v1/me/wallet | Proposed, blocked by owner decision | PHP or Supabase ledger, exactly one | No real balance until canonical ledger owner is selected |
| Wallet history | GET /v1/me/wallet/transactions | Proposed, blocked by owner decision | Single selected ledger | Cursor-paginated immutable ledger view |
| Store catalogue | GET /v1/store/items | Proposed | Single selected commerce authority | Read-only catalogue; no client-side entitlement creation |
| Purchase create/status | POST /v1/purchases; GET /v1/purchases/{id} | Proposed, checkout currently 501 | Single selected commerce authority | Server receipt verification; disabled until provider and ledger owner gates pass |
| Reward claim | POST /v1/rewards/claims | Proposed, blocked | Single selected reward/ledger authority | Idempotent and server-verified; client cannot mint Gold |
| Game progress sync | POST /v1/games/progress-events | Proposed, optional | PHP game service if approved | Practice sync optional; versioned and distinct from ranked score |
| Competitive score submit | POST /v1/games/{game_id}/sessions/{session_id}/score | Proposed, gated | PHP game service | Server validates session, ruleset and result; client score is untrusted input |
| Reports | POST /v1/reports | Proposed / basic schema evidence only | PHP moderation | Target type, evidence, rate limits and abuse prevention required |
| Support tickets | POST/GET /v1/support/tickets | Proposed | PHP support | Account-scoped; staff actions audited and access-controlled |

The exact legacy room path syntax and current conversation route shape must be checked against the current router before any implementation. The table intentionally avoids claiming all “current foundation” routes are complete production APIs.

## 5. Authentication and authorization policy

1. Public routes are limited to health and rate-limited OTP initiation/verification.
2. Every other route requires a valid PHP session unless a future explicit public-read contract is approved.
3. Validate issuer, audience, algorithm allowlist, signature, expiry, subject and server-side session/revocation state.
4. Derive account ID exclusively from the validated session.
5. Apply authorization on every object request; an opaque ID is not a capability.
6. Apply block, privacy, membership, moderation and entitlement checks at the server boundary.
7. Do not rely on Flutter route guards, cached roles, is_admin, hidden buttons or locally stored relationship state.
8. Supabase APIs require their own separately verified Supabase credentials; never pass PHP tokens through.
9. Staff operations require explicit server-side RBAC, scope checks, audit and dual control where defined.
10. On 401, stop the affected account generation's requests/outbox; never let stale requests mutate a newly signed-in account.

## 6. Mutation, idempotency and concurrency rules

- Every retryable mutation receives one stable idempotency key per logical action.
- Bind key to authenticated actor, route/resource, normalized payload and retention window.
- Same key + same payload returns the original authoritative outcome; same key + different payload returns conflict.
- Persist key and payload with an offline outbox item before showing queued state.
- A timeout after POST is delivery-unknown, not proof of failure. Retry with same key or query authoritative state.
- Use optimistic concurrency/version preconditions for profile/settings and other mutable resources where concurrent edits matter.
- Financial operations additionally require a single ledger, transactional consistency, immutable entries, receipt verification, refund handling and reconciliation; generic API idempotency is not enough.
- Never automatically retry 4xx validation, authorization or state conflicts.

## 7. Compatibility and deprecation strategy

1. Inventory and freeze exact current route behavior before editing PHP.
2. Add stable response envelopes and machine codes without silently removing legacy fields/routes.
3. Introduce cursor pagination with a documented default and maximum; preserve a bounded compatibility path for older clients.
4. Add new session revocation behavior without pretending already-issued legacy seven-day tokens are revocable unless server state supports it.
5. Version any breaking field or semantic change explicitly; avoid changing the meaning of an existing route.
6. Keep adapters in Flutter that normalize legacy and target response shapes into one typed internal result.
7. Publish deprecation windows and minimum supported client versions before removing old fields/routes.
8. Any migration needs backups, observability, rollback and separately authorized tests/builds.

## 8. Delivery dependencies and no-go gates

- WP-00 identity/session decision and canonical data ownership matrix must remain approved.
- WP01-A0: confirm actual API origin, deployment owner, TLS/proxy, database/schema, backups, SMS provider, logging and recovery operations.
- WP01-A1: harden OTP atomicity, session registry/revocation, token validation and protected route policy.
- WP01-A2: approve secure credential storage, auth bootstrap, generation isolation and offline-unverified policy.
- WP02: connect Messaging using the existing v1 message contract; preserve navigation placement.
- Profile/privacy/block, groups, media, wallet, rewards, notifications and moderation APIs are separate work packages and remain unavailable until their owner/provider/security prerequisites are satisfied.
- Do not expose a route as connected merely because a client model or endpoint name has been documented.

## 9. Source documents reconciled

- docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md
- docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md
- docs/PHP_AUTH_API_CONTRACT_FOR_FLUTTER.md
- docs/WP01_CLIENT_FOUNDATION_AND_SESSION_INTEGRATION_CONTRACT.md
- docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md
- docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md
- docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md
- docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md

## 10. Explicit non-actions

This registry is documentation only. No PHP/Flutter source, route, dependency, schema, migration, database row, Auth, RLS, Storage, Realtime, provider, secret, account, message, wallet, production setting or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The execution hold remains active; main remains untouched.
