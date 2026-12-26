# Gapino — PHP Authentication API Contract for Flutter

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only API contract. No PHP, Flutter, database, dependency, provider, or deployment change is authorized by this document.

## 1. Purpose and compatibility boundary

This contract defines the request/response boundary between the Android Flutter client and the PHP-first authentication service. It is based on static inspection of:
- `backend/public/index.php`
- `backend/README.md`
- `lib/api_service.dart`
- `docs/OTP_CHALLENGE_DELIVERY_STATE_MACHINE.md`
- `docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md`
- `docs/FLUTTER_AUTH_SCREENS_AND_SESSION_BOOTSTRAP_CONTRACT.md`

The repository currently contains a legacy v1 OTP flow. The target contract below is a proposed compatibility-safe evolution, not an assertion that the target fields or routes already exist.

No tests, PHP/Composer execution, Flutter analysis, app execution, database operation, SMS provider call, or APK build was performed.

## 2. Current source behavior (legacy contract)

### 2.1 Request OTP

Current route: `POST /v1/auth/request-otp`

Current request:
```json
{ "phone": "+989121234567" }
```

Observed successful production-shaped response:
```json
{ "message": "Verification code sent" }
```

Observed local-mode response may include `debug_code` when `APP_ENV=local`. The mobile client must never display, log, or depend on this field. Local mode is not production mode.

Current errors are inconsistent flat objects such as `{"error":"Invalid phone number"}`; observed status families include 422, 429, 503 and 502. Current implementation does not return a challenge identifier, expiry timestamp, retry-after value, or stable machine-readable error code.

### 2.2 Verify OTP

Current route: `POST /v1/auth/verify-otp`

Current request:
```json
{ "phone": "+989121234567", "code": "123456" }
```

Current success shape:
```json
{
  "token": "<PHP-HS256-bearer-token>",
  "user": {
    "id": "<user-id>",
    "phone": "+989121234567",
    "display_name": null,
    "is_admin": false,
    "is_blocked": false
  }
}
```

The exact returned user fields follow the current PHP query. The client must not use `is_admin` or any client-side role field to authorize privileged actions. Authorization remains server-enforced.

Static source review found that the OTP row is consumed and its transaction committed before the user upsert and token issuance. This sequencing is a backend correctness issue to fix in a separately authorized implementation phase; the Flutter client cannot repair it.

### 2.3 Current-session lookup

Current route: `GET /v1/me`, bearer-authenticated.

Current response shape:
```json
{ "user": { "id": "...", "phone": "...", "display_name": "...", "is_admin": false, "is_blocked": false } }
```

The active Flutter `ApiService` currently has no `me()` method and `restore()` trusts its locally cached token/user pair without calling this endpoint.

### 2.4 Logout

No server-side per-session logout/revocation endpoint is implemented in the inspected PHP source. Flutter's current `logout()` clears local token/user values only. This is local sign-out, not server-side token revocation.

## 3. Target API contract (proposed; requires backend implementation)

Use additive fields and preserve the existing route paths for the first migration where practical. Deploy the server capability before enabling a client that requires the new fields. During a mixed-version rollout, the client must not pretend the legacy response contains a challenge ID or revocable session.

### 3.1 Request a challenge

`POST /v1/auth/request-otp`

Request:
```json
{ "phone": "+989121234567" }
```

Target success (202 Accepted):
```json
{
  "challenge_id": "<opaque-random-id>",
  "status": "sent",
  "expires_at": "2026-12-26T12:00:00Z",
  "retry_after_seconds": 45,
  "message": "If this number can receive a code, follow the instructions sent to it."
}
```

Rules:
- `challenge_id` is opaque, unpredictable and not a sequential database ID.
- Return `status: sent` only after the provider's documented acceptance outcome is recorded.
- For ambiguous delivery, return a distinct safe status such as `delivery_pending` only if the server can later reconcile it; do not tell the user the code was definitely sent.
- Never return `debug_code`, code hash, provider response, provider credentials, or account-existence information.
- Normalize the phone number on the server before rate limiting and challenge lookup.
- A resend must follow server-side cooldown and supersession policy. The client must use server-provided retry timing and must not invent its own shorter cooldown.
- Use generic acknowledgement text so responses do not disclose whether the number is already registered.

### 3.2 Verify a challenge

`POST /v1/auth/verify-otp`

Target request:
```json
{
  "challenge_id": "<opaque-random-id>",
  "phone": "+989121234567",
  "code": "123456"
}
```

The server must verify the exact challenge, normalized phone, state = `sent`, expiry, attempt budget and non-superseded status. It must atomically provision/load the account, check blocked status, create the server-side session and consume the challenge before returning success.

Target success:
```json
{
  "token_type": "Bearer",
  "access_token": "<opaque-to-client-PHP-HS256-token>",
  "expires_at": "2027-01-02T12:00:00Z",
  "user": {
    "id": "<user-id>",
    "display_name": null
  }
}
```

Compatibility note: the existing client expects `token`, not `access_token`. For a staged migration, the server may temporarily return both names with identical values, or the client may accept both during a defined transition. Do not keep duplicate fields indefinitely. The target client should persist only the bearer credential in approved secure storage and treat the returned user object as a display cache, not an authority.

The response must not include admin flags as a source of client authorization. If legacy fields are retained temporarily for compatibility, the client must ignore them for access control.

### 3.3 Validate the current session

`GET /v1/me` with `Authorization: Bearer <access_token>`.

Target success:
```json
{
  "user": {
    "id": "<user-id>",
    "display_name": null
  },
  "session": {
    "expires_at": "2027-01-02T12:00:00Z"
  }
}
```

The server derives identity from the validated token/session. The client must not send a user ID to select whose session is being checked. A 200 response is the only bootstrap success signal. A cached user object or locally decoded JWT is not proof of authentication.

### 3.4 Revoke the current session

Proposed route: `POST /v1/auth/logout`, bearer-authenticated.

Target success:
```json
{ "revoked": true }
```

The server revokes only the session identified by the validated token's `jti`/session record. Repeating the same request should be safe and idempotent. This route is not present in the inspected implementation and must not be called as though it exists.

Client behavior:
1. Immediately stop protected requests and outbox flushing for the current session generation.
2. Clear the local credential from secure storage.
3. Attempt server revocation when connectivity is available, without restoring authenticated UI if the request fails.
4. Preserve only non-sensitive appearance preferences.
5. Keep account-scoped queued messages isolated; never replay them after a different account signs in.

## 4. Standard error envelope (target)

The current backend emits flat `error` strings. The target should add stable machine-readable codes while keeping messages safe for direct display only when explicitly marked user-safe.

Example:
```json
{
  "error": {
    "code": "OTP_INVALID_OR_EXPIRED",
    "message": "The code is invalid or has expired.",
    "retry_after_seconds": null,
    "request_id": "<opaque-request-id>"
  }
}
```

Required semantics:

| HTTP | Stable code (target) | Flutter behavior |
|---|---|---|
| 400 | `BAD_REQUEST` | Show a generic correction message; do not retry automatically. |
| 401 | `SESSION_INVALID` | Clear only the matching active credential/session generation; return to sign-in. |
| 403 | `ACCOUNT_UNAVAILABLE` | Stop protected operations; show neutral access-unavailable guidance. |
| 404 | `CHALLENGE_NOT_FOUND` | Treat as invalid/expired challenge; do not disclose account existence. |
| 409 | `CHALLENGE_SUPERSEDED` | Ask for a fresh code; do not retry old challenge. |
| 422 | `VALIDATION_FAILED` or `OTP_INVALID_OR_EXPIRED` | Show safe field-level guidance; count server attempts only. |
| 429 | `RATE_LIMITED` | Respect `retry_after_seconds`; disable resend/verify until allowed. |
| 5xx | `SERVICE_UNAVAILABLE` | Keep form state, show retry; never claim success. |
| timeout/network | no HTTP response | Show connection uncertainty; do not auto-submit a second OTP request. |

Do not expose SQL errors, stack traces, provider responses, token claims, user enumeration signals, or raw exception messages to the user.

During transition, the Flutter decoder should accept both the legacy `{"error":"..."}` form and the target object form. It should map known HTTP statuses to internal error categories and avoid depending on English message text.

## 5. Client request and concurrency rules

- Every request uses the configured HTTPS base URL. An empty or non-HTTPS base URL is a configuration error, not a successful offline mode.
- Apply a bounded timeout; distinguish connection timeout, response timeout, malformed JSON and HTTP error.
- Do not automatically retry OTP request or verify POSTs unless a server idempotency contract exists. A timeout after sending is ambiguous.
- Prevent duplicate taps with one in-flight operation per challenge.
- Bind each async result to the active auth generation and challenge ID. Ignore late responses after logout, account switch, resend or a newer challenge.
- Keep challenge ID and phone transiently for the verification screen; do not store the OTP code.
- Do not log phone, OTP, bearer token, authorization header, provider payload or raw response body.
- Never use SharedPreferences for the bearer token after the secure-storage migration. SharedPreferences may continue to hold non-sensitive UI preferences.
- Do not decode a JWT on the client to decide whether it is valid. The server is authoritative.
- Only start authenticated feature requests and message outbox flush after `GET /v1/me` confirms the session.
- A session-invalid response from an old request must not clear a newer token.

## 6. Versioning and rollout order

1. Approve deployed PHP environment, HTTPS domain, SMS provider, secrets, backup and monitoring readiness.
2. Implement the OTP delivery state machine, challenge ID, atomic challenge consumption, server session registry and revocation in PHP/database under a separate explicit authorization.
3. Publish and document the stable error envelope and current-session response.
4. Deploy server support while preserving legacy client compatibility.
5. Add secure credential storage and the Flutter auth-state coordinator/screens.
6. Integrate bootstrap via `GET /v1/me`; keep protected requests and outbox disabled until confirmed.
7. Enable challenge-ID verification only after the server advertises support; do not silently send new fields to an old server and assume they were enforced.
8. Run authorized integration/security tests and a staged device rollout only after the owner explicitly lifts the current QA/build hold.

## 7. Acceptance evidence required later

- Contract tests prove each success/error status and JSON shape.
- OTP cannot be verified before confirmed delivery, after expiry, after supersession or after attempt exhaustion.
- A challenge is consumed once; concurrent valid submissions cannot create multiple sessions.
- A failed user/session write does not consume a valid challenge irrecoverably.
- Every access token maps to one active server session and revocation takes effect on subsequent requests.
- `/v1/me` rejects expired, revoked, malformed, wrong-audience and wrong-issuer tokens.
- Flutter never treats cached identity as authenticated without server confirmation.
- Late responses cannot overwrite a newer login or clear another session.
- Secure storage, logout, account switching and outbox isolation are verified on supported Android versions.
- Rate limits, generic responses, trusted proxy handling and provider ambiguity are tested.
- Logs contain no OTPs, bearer tokens, provider secrets or unnecessary personal data.

## 8. Explicit hold

This is a specification only. No source code, package manifest, PHP endpoint, database schema, migration, Supabase object, SMS provider, production setting, test, app execution, Flutter analysis, Composer command, workflow dispatch or APK build was changed or run.
