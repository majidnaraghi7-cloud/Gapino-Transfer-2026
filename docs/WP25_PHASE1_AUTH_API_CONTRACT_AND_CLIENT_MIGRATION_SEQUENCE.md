# Gapino — WP-25 Phase 1 Auth API Contract and Client Migration Sequence

## 1. Scope and safety

This document specifies the PHP-first Phase 1 authentication interface and the Flutter migration sequence. It is design-only. Existing source routes are distinguished from proposed routes. No source, schema, user/session data, provider, secret, test, workflow, build or deployment is changed or executed.

The owner hold remains active. All route names and response shapes marked proposed require review against the live PHP implementation and actual schema before coding.

## 2. Current baseline

Static source anchors at the time of this document:
- `lib/api_service.dart`: `1fd34cf1bf53495d2a2ec219c4ff7646662469b5`
- `lib/main.dart`: `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109`
- `backend/public/index.php`: `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad`
- `backend/README.md`: `09e7f8e8246a83cc777a6c687f7421e69d1c6ea0`

Existing PHP endpoints documented in the repository:
- `POST /v1/auth/request-otp`
- `POST /v1/auth/verify-otp`
- `GET /v1/me`

The PHP API currently issues its own seven-day HS256 JWT. It is not a Supabase JWT. Real SMS provider and production deployment are not established. The backend README calls the API a development foundation, not production-approved.

## 3. Contract rules

- API base URL must be explicit, HTTPS outside local development and validated before use.
- All authenticated requests use only the PHP bearer token until a separately approved bridge changes that contract.
- Never send the PHP token to Supabase Auth, Storage, Realtime or RLS.
- Never place JWT secrets, SMS credentials, service-role keys or provider secrets in Flutter or Git.
- OTP and bearer tokens must be excluded from logs, analytics, crash reports and support tickets.
- The server is authoritative for account identity, token validity, expiry and revocation.
- Client caches and local profile display values are not proof of authentication.
- Errors must be typed; do not treat network timeout as invalid credentials or a successful logout.

## 4. Request/response contract

The following is a target contract, not a claim that the current routes already implement it.

### 4.1 Request OTP

**Existing route:** `POST /v1/auth/request-otp`

Proposed normalized request:
```json
{
  "phone": "+<country-code><national-number>",
  "purpose": "sign_in",
  "client_request_id": "<opaque-id>"
}
```

Proposed response:
```json
{
  "ok": true,
  "data": {
    "challenge_id": "<opaque-id>",
    "expires_in": 300,
    "resend_after": 60,
    "delivery_state": "accepted"
  },
  "error": null
}
```

Rules:
- Normalize and validate phone numbers server-side.
- Apply account, phone, IP and device abuse limits; do not rely solely on client throttling.
- Do not reveal whether an account exists.
- A debug OTP may exist only in local development and must never be returned in staging/production.
- The response must not include the OTP, token, secret or full internal provider response.
- The exact challenge storage/consumption mechanism must be reconciled with current PHP schema before implementation.

### 4.2 Verify OTP

**Existing route:** `POST /v1/auth/verify-otp`

Proposed normalized request:
```json
{
  "challenge_id": "<opaque-id>",
  "phone": "+<country-code><national-number>",
  "code": "<one-time-code>",
  "client_request_id": "<opaque-id>"
}
```

Proposed response:
```json
{
  "ok": true,
  "data": {
    "access_token": "<php-api-token>",
    "token_type": "Bearer",
    "expires_at": "<UTC timestamp>",
    "user": {
      "id": "<stable-php-user-id>",
      "display_name": null
    },
    "session": {
      "id": "<opaque-session-id>",
      "created_at": "<UTC timestamp>"
    }
  },
  "error": null
}
```

Rules:
- Consume each OTP challenge once, with bounded attempts and expiry.
- Verification and session creation must be atomic from the server's perspective.
- Token is a PHP API credential only.
- Proposed session object is available only after server-side session registry is implemented; do not fabricate it from client metadata.
- Preserve existing user identifiers unless an approved migration explicitly says otherwise.

### 4.3 Restore current session

**Existing route:** `GET /v1/me`

Target semantics:
- Validate signature, issuer/audience if introduced, expiry and server-side session status.
- Return a minimal authenticated account DTO.
- Distinguish invalid, expired and revoked sessions.
- Return no secret or OTP metadata.
- If server-side session registry is not yet implemented, the endpoint cannot claim authoritative device-session revocation.

### 4.4 Logout and session management

Proposed routes (not present/confirmed in current source):
- `POST /v1/auth/logout` — revoke current server session.
- `GET /v1/auth/sessions` — list the caller's active sessions.
- `DELETE /v1/auth/sessions/{session_id}` — revoke one other session after ownership check.
- `POST /v1/auth/sessions/revoke-others` — revoke all except current.
- `POST /v1/auth/sessions/revoke-all` — revoke all sessions, with re-authentication/step-up where policy requires.

Every route must authorize the target session against the authenticated user. Never accept a user ID supplied by the client as the authorization boundary.

## 5. Error taxonomy

Use stable machine-readable codes and localized client messages. Proposed codes:
- `CONFIGURATION_MISSING`
- `VALIDATION_FAILED`
- `RATE_LIMITED`
- `CHALLENGE_EXPIRED`
- `CHALLENGE_INVALID`
- `CHALLENGE_ATTEMPTS_EXHAUSTED`
- `DELIVERY_UNAVAILABLE`
- `UNAUTHENTICATED`
- `TOKEN_EXPIRED`
- `SESSION_REVOKED`
- `FORBIDDEN`
- `NETWORK_UNAVAILABLE`
- `SERVER_UNAVAILABLE`
- `UNEXPECTED_RESPONSE`

Rules:
- A timeout after OTP verify is an ambiguous outcome; client must attempt session restore rather than blindly creating duplicate account state.
- A timeout after logout does not prove revocation succeeded; show pending/unknown until server response or subsequent restore confirms.
- Rate-limit responses must include safe retry guidance without exposing internal thresholds that enable abuse.
- Never display raw server stack traces or provider payloads.

## 6. Flutter state machine

Target auth states:
1. `unconfigured`
2. `signedOut`
3. `requestingOtp`
4. `awaitingOtp`
5. `verifyingOtp`
6. `restoringSession`
7. `authenticated`
8. `expired`
9. `revoked`
10. `offlineUnknown`

Only `authenticated` with a server-confirmed current session may open account-bound remote repositories. Offline local practice may remain available under its own local state, but it must not be presented as a verified remote session.

## 7. Secure-storage migration sequence

Proposed target files:
- `lib/core/storage/secure_token_store.dart`
- `lib/core/auth/session.dart`
- `lib/core/auth/session_repository.dart`
- `lib/core/auth/auth_state.dart`
- `lib/core/config/api_config.dart`

Migration sequence:
1. Add and review a maintained platform secure-storage dependency only after explicit source-change authorization.
2. On startup, detect legacy `gapino_token` presence without logging or exposing its value.
3. Validate legacy token against `GET /v1/me` using approved HTTPS configuration.
4. If valid, write token to secure storage and verify write success.
5. Only after successful secure write, remove legacy token from SharedPreferences.
6. If offline, expired, malformed or write fails, preserve a safe recovery path; never silently delete the only credential.
7. Keep non-secret profile cache separate and owner-scoped.
8. Fence pending requests and caches by session generation during logout/account switch.

No destructive cleanup occurs before migration success. A rollback plan must cover interrupted migration and app restart.

## 8. Server-side session hardening sequence

1. Confirm actual deployed PHP database status and migration conventions.
2. Design session table and indexes against actual schema; do not assume table names.
3. Review token claims and backward compatibility.
4. Add server-side session creation and authorization lookup.
5. Add revocation operations with ownership enforcement and audit events.
6. Add expiry/cleanup policy and bounded metadata retention.
7. Only then expose Security Center session controls.

No SQL is included here because actual deployment/schema ownership is unresolved.

## 9. Integration sequence and dependencies

- A0.1 environment/configuration precedes all remote auth.
- A0.2 PHP session authority precedes trustworthy revoke controls.
- A0.3 Flutter secure store/bootstrap follows stable API semantics.
- Messaging, YOU & ME, groups, Gold and support must depend on the shared authenticated session abstraction rather than implementing independent token logic.
- Supabase integration remains separate; no token exchange or linking until WP-00 owner decisions and proof requirements are approved.

## 10. Required owner decisions

- Approved API hostname and environment list.
- SMS provider and operational owner.
- Session lifetime, idle timeout, revoke policy and recovery rules.
- Whether PHP DB is deployed/populated and who owns backup/rollback.
- Secure-storage dependency/platform support.
- Security event retention and support escalation.
- Whether/when a Supabase bridge is funded and authorized.

## 11. Acceptance evidence (future only)

- Contract tests for OTP challenge single-use, expiry, attempt limits and rate limits.
- Token issuer/type separation checks.
- Session revoke current/one/others/all tests.
- Flutter secure-store migration tests including interrupted write, offline restore and account switch.
- HTTPS/configuration negative tests.
- Redaction inspection proving OTPs/tokens never enter logs.
- Device verification and rollback evidence.

No acceptance item is run or marked passed in WP-25.

## 12. Explicit non-actions

Design-only. No source, dependency, schema, database, account, session, OTP, token, secret, provider, workflow or production setting is changed. No tests, analysis, runtime, PHP/Composer, SQL, build, deployment or store submission is performed.
