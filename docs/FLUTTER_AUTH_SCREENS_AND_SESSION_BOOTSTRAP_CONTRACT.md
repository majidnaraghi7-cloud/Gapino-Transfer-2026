# Gapino — Flutter Authentication Screens and Session Bootstrap Contract

> **Status correction — 2026-12-27:** This PHP-first flow and its SharedPreferences token assumptions are superseded. Current Flutter source initializes Supabase, uses Supabase phone OTP and `AuthGate`, and stores the Supabase session through `FlutterSecureAuthStorage` backed by `FlutterSecureStorage`. Do not implement the PHP-first screens/bootstrap described below as the active app flow. See `AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md` for the current source baseline. Runtime/provider behavior remains unverified.

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only contract based on static source inspection. No Flutter source, API, dependency, server, or runtime change is authorized.

## 1. Purpose

Define the user-visible authentication flow and app-start routing contract for the PHP-first Phase 1. This document connects:
- docs/AUTH_PHASE1_PHP_FIRST_DECISION.md
- docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md
- docs/OTP_CHALLENGE_DELIVERY_STATE_MACHINE.md
- docs/PHP_DEPLOYMENT_AND_OTP_READINESS_GATE.md

It preserves the existing approved navigation and page placement. It does not authorize moving Messaging, YOU & ME, or other destinations.

## 2. Current Flutter source baseline

Static inspection of `lib/main.dart` and `lib/api_service.dart` confirms:

- `main()` initializes Flutter and SharedPreferences, loads theme/motion preferences, then directly calls `runApp(const GapinoApp())`.
- `GapinoApp` currently sets `home: const HomePage()`; no authentication bootstrap or route gate is wired there.
- `ApiService.baseUrl` is a compile-time `API_BASE_URL` value and defaults to an empty string.
- `ApiService.configured` accepts only an HTTPS URL with a host.
- `requestOtp(phone)` calls `POST /v1/auth/request-otp` and intentionally does not return an OTP to the client.
- `verifyOtp(phone, code)` calls `POST /v1/auth/verify-otp`, expects a token and user object, then writes both to SharedPreferences.
- `restore()` currently reads the token and user from SharedPreferences and trusts that pair locally; it does not call a server-side current-session endpoint.
- `logout()` currently clears local token/user only; no remote session revocation request is made.
- No current-session `/v1/me` method was found in the inspected active `api_service.dart`.
- No dedicated active login/register/OTP screen or auth route gate was found in the inspected `lib/main.dart` entry flow.

These are source-level observations only. They do not prove how a deployed app behaves at runtime.

## 3. Required app-start state machine

Use one explicit app-level auth state, not several unrelated booleans.

Suggested states:

- `bootstrapping`: preferences/theme are loading and any saved credential is being checked.
- `service_unconfigured`: no approved HTTPS API base URL is configured.
- `signed_out`: no usable local credential exists.
- `validating_session`: a saved credential is being checked with the PHP API.
- `authenticated`: the server has confirmed the current session and returned the current user-safe profile.
- `offline_unverified`: the device cannot reach the server; a previously saved identity may be shown only as a restricted offline shell if the owner explicitly approves this product behavior. It must not be treated as authenticated for protected server operations.
- `session_expired`: the server rejected or revoked the saved session.
- `service_unavailable`: server error or malformed response prevents a reliable decision.

The default fail-closed behavior is:
- only `authenticated` may enter protected server-backed features;
- `offline_unverified` must not enqueue or send private operations under an unverified identity;
- `service_unavailable` must not silently fall back to trusting a cached token/user pair;
- invalid, revoked, expired or malformed credentials are cleared according to the approved migration/logout policy.

If the owner chooses not to support an offline restricted shell in Phase 1, map offline bootstrap to the signed-out/retry screen and preserve non-sensitive local preferences.

## 4. Route and screen map

### A. Bootstrap / splash
Purpose: load local appearance preferences and determine authentication state before selecting the app's home route.

Requirements:
- keep the splash neutral and branded; do not display cached private profile data before session validation;
- do not start message outbox flush, room fetches or other authenticated requests until server validation succeeds;
- apply a bounded network timeout and expose retry;
- avoid a navigation flash from HomePage to LoginPage after startup;
- make the state transition idempotent so duplicate startup events do not launch concurrent restore calls.

### B. Sign-in / create-account entry
Purpose: collect a phone number and request a one-time code.

Requirements:
- one shared phone-entry flow for sign-in and account creation unless backend policy requires a distinct path;
- normalize and validate phone input according to the approved supported-region policy;
- show the service's generic acknowledgement without confirming whether the number already has an account;
- do not reveal OTP values, provider details, account existence or raw backend errors;
- disable repeated submit while the request is pending and respect server-provided retry timing;
- explain that delivery can be delayed and provide a safe retry path;
- if API_BASE_URL is not configured, show a clear unavailable-service message rather than a fake successful request.

### C. OTP verification
Purpose: verify the code for the exact pending challenge.

Requirements:
- bind verification to the server-issued opaque challenge ID once the API contract adopts one; do not rely on a phone/code pair alone as the long-term contract;
- keep the code entry numeric and bounded to the server's specified length;
- prevent concurrent verify submissions;
- provide neutral messages for wrong, expired, pending, superseded, unknown-delivery and rate-limited challenges;
- support a deliberate resend flow that respects server retry-after and supersession rules;
- never display or log the code;
- on success, transition only after token and server session response are validated and securely persisted;
- do not navigate to the home page if credential persistence fails.

### D. Authenticated shell
Purpose: expose the existing app navigation after server confirmation.

Requirements:
- preserve current approved page locations and menu labels;
- keep Messaging and YOU & ME exactly in their approved newer placement;
- pass the server-confirmed current user to profile surfaces; do not treat cached user JSON as authority;
- do not launch protected API calls before the authenticated state is established;
- bind asynchronous operations and caches to a session generation/account ID to prevent old responses from contaminating a newly signed-in account.

### E. Session expired / access denied
Purpose: explain that the server no longer accepts the current session.

Requirements:
- distinguish expired/revoked session from temporary connectivity failure;
- clear the rejected local credential pair only when the response belongs to the currently active token/session generation;
- preserve non-sensitive preferences;
- do not repeatedly retry an invalid token in the background;
- provide a direct return to phone sign-in.

### F. Offline / server unavailable
Purpose: report connectivity or service status honestly.

Requirements:
- do not label the user authenticated based solely on local cache;
- do not show a fake OTP-sent confirmation when the API call did not succeed;
- retain the phone input only as transient form state, not as a long-term account credential;
- allow retry without creating duplicate challenge requests;
- any optional read-only offline shell must be separately approved and must not expose another account's cached private data.

### G. Logout and account switching
Purpose: terminate the current server session and isolate local account data.

Requirements:
- send the authenticated current-session revocation request before reporting remote logout success;
- clear local credentials immediately or after server result according to a reviewed threat/UX policy, but distinguish `local credentials cleared` from `server revocation confirmed`;
- if offline, clear local credentials and record that remote revocation could not be confirmed; the server session must still expire/revoke through its own policy;
- cancel or invalidate old authenticated requests and outbox workers;
- never flush one account's pending outbox after another account signs in;
- define whether account switching keeps encrypted account-scoped cache or clears it; default to clearing sensitive private caches until a retention design is approved.

## 5. API contract required by the UI

The active PHP API currently exposes request-OTP and verify-OTP routes. The following contracts are required before the UI can be safely activated.

| Operation | Proposed route | Purpose | Required behavior |
|---|---|---|---|
| Request code | `POST /v1/auth/request-otp` | Create and deliver a challenge | Generic acknowledgement; opaque challenge ID; retry-after; no code returned. |
| Verify code | `POST /v1/auth/verify-otp` | Verify challenge and create session | Challenge ID + code; returns access token, expiry/session metadata and user-safe profile only after atomic commit. |
| Current session | `GET /v1/me` | Validate saved token and obtain authoritative profile | Checks signature, claims, session row, revocation, expiry and account status. |
| Revoke current session | `POST /v1/auth/logout` | Revoke only the token's session | Idempotent; derives session/user from verified token, never client-supplied user ID. |
| Revoke all sessions (optional) | `POST /v1/auth/logout-all` | Revoke all sessions for current account | Step-up authentication or fresh OTP; separate approval if not in Phase 1. |

The route names above are target contract names, not claims that all routes already exist. The inspected current `api_service.dart` does not contain a `/v1/me` method, and the current local logout method does not call a remote logout route.

### Response and error semantics

- All endpoints use HTTPS and JSON with stable machine-readable error codes.
- Never return OTP, password hash, provider token, JWT internals beyond necessary expiry/session metadata, private account fields or provider response bodies.
- Use generic auth errors where revealing account/challenge existence would enable enumeration.
- Include retry-after only when it is safe and server-authoritative.
- Distinguish invalid credentials, expired/revoked session, rate limit, temporary service outage and malformed response internally; expose privacy-safe client messages.
- The server remains authoritative for role, account status, profile privacy, session owner and expiry.

## 6. Secure credential storage and migration

Before activation:
- select and review a maintained Android Keystore-backed storage solution;
- stop writing new bearer tokens to ordinary SharedPreferences;
- migrate old `gapino_token` / `gapino_user` values only under an approved migration policy;
- never print, export or log existing token values;
- if migration or server validation fails, fail closed and require fresh authentication;
- consider Android backup/restore so credentials are not copied to an untrusted device;
- clear credentials and account-scoped sensitive caches on logout/account switch;
- ensure crash reporting and HTTP diagnostics redact Authorization headers.

No package choice or dependency addition is made by this contract.

## 7. Session and request race protections

The implementation should use a monotonically increasing in-memory session generation or equivalent immutable session identity:
- every authenticated request captures the generation/token it started with;
- response handlers may mutate auth state only if that generation remains active;
- account switch increments the generation before old requests/outbox workers can continue;
- old 401 responses must not clear a newer session;
- outbox flush begins only after successful current-session validation;
- logout invalidates the generation and cancels/blocks new protected operations;
- a successful verify response must not overwrite a newer login initiated elsewhere.

## 8. Accessibility, Persian UX and error copy

- Persian RTL layout, readable phone/code fields and clear focus order.
- Numeric keypad for phone and OTP fields; paste support should be considered without weakening server validation.
- Labels must remain available to screen readers; do not use placeholder-only labels.
- Large text and Android display scaling must not clip the primary action or error message.
- Use concise, non-technical Persian copy; do not blame the user for provider or network failure.
- Error messages must not reveal whether a phone number is registered.
- Preserve reduced-motion preferences in splash and route transitions.

## 9. Acceptance criteria before activation

- [ ] Startup waits for a single auth bootstrap result before showing protected HomePage.
- [ ] No local cached token/user pair is considered authenticated without server validation.
- [ ] API base URL missing/invalid produces a clear unavailable-service state.
- [ ] OTP request has a real server challenge ID and generic acknowledgement.
- [ ] Verification is bound to the correct challenge and cannot race duplicate submissions.
- [ ] Failed/unknown delivery challenges cannot be verified.
- [ ] Token persistence uses approved secure storage and fails closed.
- [ ] Current-session endpoint validates server-side session and returns authoritative user data.
- [ ] Logout revokes the server session and accurately reports offline uncertainty.
- [ ] Account switch prevents stale requests and outbox work from crossing accounts.
- [ ] Approved Messaging and YOU & ME placements remain unchanged.
- [ ] Persian RTL, text scaling, keyboard, screen-reader and reduced-motion requirements are reviewed.
- [ ] A separate test/device plan is approved before any runtime verification.

## 10. Decisions still requiring owner approval

1. Whether Phase 1 offers a restricted offline read-only shell or requires online validation before entering the app.
2. Supported phone regions and canonical normalization policy.
3. Whether sign-in and registration are one shared OTP flow or separate account-policy flows.
4. OTP challenge identifier and retry-after response shape.
5. Exact session expiry/refresh policy and whether logout-all is in first release.
6. Secure-storage package and Android backup policy.
7. Whether private offline caches are retained encrypted per account or cleared on logout.
8. Exact Persian copy and visual placement of auth screens within the current branded app.

## 11. Explicit hold

This is a documentation-only contract based on static source inspection. No Flutter/PHP source, API route, dependency, SQL schema, migration, database record, SMS provider, secret, Supabase setting, workflow, deployment or app navigation was changed. No tests, Flutter analysis, app execution, PHP/Composer commands, database operation, RPC, backup/restore or APK/AAB build was run. The implementation hold remains active and the main branch remains untouched.
