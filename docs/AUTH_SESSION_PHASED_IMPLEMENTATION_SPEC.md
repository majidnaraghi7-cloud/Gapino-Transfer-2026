# Gapino — Authentication and Session Phased Implementation Specification

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design specification only; no code, database, provider or runtime changes.

## 1. Current source baseline (read-only)

The following facts were re-confirmed from the current branch:

- The active app entry point in lib/main.dart does not import or initialize lib/api_service.dart. The app currently opens HomePage without an authentication gate.
- lib/api_service.dart contains OTP request/verification, local restore/logout and GET /v1/me methods, but the default API base URL is empty.
- The API client stores the PHP bearer token and serialized user record in ordinary SharedPreferences keys gapino_token and gapino_user.
- restore() reads the local pair but does not call GET /v1/me to confirm the server session.
- logout() clears local values only; it does not call a server revocation endpoint.
- backend/public/index.php issues an HS256 JWT with sub, iat and exp (seven-day expiry). Its auth() path validates the signature/expiry and reloads the user but does not check a server-side session record.
- OTP verification consumes and commits the OTP before the user upsert and token issuance, creating a failure boundary.
- backend/README.md explicitly labels the API a development foundation, not production-approved, and says a real SMS provider is not configured in repository documentation.
- The PHP token and a Supabase Auth access token are different trust-domain credentials. No Supabase JWT verifier or active Flutter Supabase SDK integration is evidenced in the inspected files.

These are repository source observations only. They do not establish deployed server configuration or runtime behavior.

## 2. Architecture boundary: do not combine two unfinished migrations

Two separate decisions must be made explicitly:

A. Which identity is authoritative for Gapino accounts?
- PHP legacy account identity;
- Supabase Auth identity; or
- a staged bridge with a defined canonical subject and dual-proof linking.

B. Which credential does each API accept?
- The existing PHP API currently accepts only its own HS256 bearer token.
- Supabase Storage/RLS services require a provider-issued Supabase credential and must not receive the PHP token.
- During any transition, every route must document exactly one accepted credential type. Do not implement a permissive "try either token" middleware.

Recommended safe rollout principle: first make the existing PHP sign-in path internally coherent and revocable without claiming that it is already the final cross-service identity architecture. Keep Supabase token verification/linking as a separate gated phase. This reduces simultaneous changes, but requires explicit owner approval and does not authorize implementation now.

## 3. Proposed client authentication state machine

The Flutter app should eventually have explicit states:

1. bootstrapping — load configuration and inspect secure local credential storage;
2. signed_out — no usable credential exists;
3. restoring — call the appropriate server session-validation endpoint;
4. authenticated — only after server validation succeeds;
5. offline_unverified — optionally display permitted cached content, but do not enable new authenticated server actions;
6. reauthentication_required — expired, revoked, invalid, blocked, or otherwise rejected session;
7. signing_out — request server revocation, then clear local credentials;
8. signed_out_with_remote_revoke_pending — local credential cleared, but remote revocation could not be confirmed; show honest status and retry/recovery policy.

No transition to authenticated may be based only on a locally cached user JSON object or unverified JWT claims.

## 4. Proposed PHP API contract (target, not implemented)

### Existing endpoints

- POST /v1/auth/request-otp
- POST /v1/auth/verify-otp
- GET /v1/me

### Required target changes

1. OTP request:
   - generic response that does not disclose account existence;
   - server-controlled expiry and bounded attempt count;
   - provider delivery state and retry/outbox policy;
   - no OTP in response outside isolated local development;
   - do not leave an ambiguous active challenge after provider failure.

2. OTP verification:
   - lock one eligible challenge;
   - increment failed attempts safely;
   - perform user provisioning, challenge consumption and session creation atomically where possible;
   - never return a token without a committed active session record;
   - reject blocked accounts without issuing a session.

3. Session issuance:
   - include configured iss, aud and a cryptographically random jti in newly issued tokens;
   - store a hash of the session identifier, never the raw bearer token;
   - use matching server-calculated iat/exp values;
   - preserve compatibility with existing seven-day tokens during a deliberately designed transition; do not silently invalidate all current credentials.

4. Protected route authentication:
   - verify signature, exact algorithm, issuer, audience, expiry and required claim types;
   - validate sub and jti;
   - look up the session record and require it to be active, unexpired and owned by sub;
   - reload account status and fail closed if the session store is unavailable;
   - perform route authorization separately.

5. Logout:
   - POST /v1/auth/logout revokes only the current session and is idempotent;
   - local credentials are cleared even if offline, but UI must distinguish local sign-out from confirmed server revocation;
   - logout-all is a later, step-up-authenticated operation and must not accept an arbitrary user ID.

The exact token lifetime, refresh policy, session schema and compatibility window remain owner/security decisions.

## 5. Flutter secure-storage migration requirements

Before activating ApiService:

- Select a maintained Android Keystore-backed secure storage mechanism after inspecting the actual dependency/platform requirements.
- Migrate existing SharedPreferences credentials without printing, exporting or logging their values.
- If migration fails, fail closed and require fresh authentication rather than silently trusting a partial token/user pair.
- Ensure backup/restore behavior does not copy bearer credentials into insecure backups.
- Bind in-memory session state to one account/session generation so stale requests cannot clear or overwrite a newer account.
- Clear sensitive caches and pending private data according to an explicit account-switch/logout policy.
- Redact Authorization headers from app, proxy, hosting and crash logs.

No package addition or storage migration is authorized by this document.

## 6. Proposed implementation phases and gates

### A0 — Owner decisions and environment confirmation
Required:
- canonical identity choice and route credential matrix;
- confirmed deployed PHP database/schema and backup/restore owner;
- real SMS provider, delivery contract and secrets ownership;
- token lifetime and compatibility window;
- secure storage package/platform policy;
- session retention, incident response and operational monitoring.

Exit: signed architecture decision and verified deployment inventory. No code change before this gate.

### A1 — Server session design and OTP atomicity
Files expected:
- backend/public/index.php
- backend/database/schema.sql
- a separately approved new migration (name not assigned yet)
- docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md

Tasks:
- implement the approved session persistence strategy;
- make OTP provisioning/session issuance atomic;
- implement exact claim validation and server-side session lookup;
- add current-session logout;
- retain explicit compatibility behavior for legacy tokens.

Exit: reviewed source diff, migration/rollback plan, logging review and threat model. Database execution remains separately gated.

### A2 — Flutter auth integration
Files expected:
- lib/main.dart
- lib/api_service.dart
- pubspec.yaml (only if a secure-storage dependency is approved)
- a new focused auth/session module if the architecture warrants it.

Tasks:
- add auth bootstrap and route gating;
- wire OTP request/verify UI to the client;
- restore through server validation;
- migrate credential storage;
- implement local/remote logout states;
- isolate account-scoped caches and cancel or ignore stale requests.

Exit: source-level state/route contract and approved test plan. Do not claim runtime behavior until tests/device verification are separately authorized.

### A3 — Supabase identity bridge (separate decision gate)
Files expected:
- backend/public/index.php
- backend/database/migrations/001_add_supabase_identity_mapping.sql (source artifact; application requires separate approval)
- a new verifier module and challenge storage design, if approved
- docs/AUTH_API_LINKING_ENDPOINT_CONTRACT.md
- docs/PHP_SUPABASE_JWT_VERIFICATION.md

Tasks:
- verify Supabase JWT using trusted issuer/JWKS and exact audience/algorithm;
- require dual proof of control of the existing PHP account and Supabase identity;
- enforce unique mapping in both directions;
- handle same-pair idempotency and conflicting mapping without reassignment;
- audit link events without logging credentials or OTP data;
- keep route credential types explicit.

Exit: verifier/security review, recovery policy, database backup/rollback and provider readiness. Do not link accounts merely because phone strings match.

### A4 — Controlled verification and release
Only after explicit owner approval lifts the hold:
- tests for OTP expiry/replay/rate limits, transaction rollback, token claims, revocation, concurrent sessions, account switching and offline states;
- security review for logging, brute force, replay and session fixation;
- device-level Android secure-storage and backup behavior;
- staged pilot with controlled accounts;
- release build only under a separately authorized workflow.

## 7. Critical failure cases that must have defined outcomes

- SMS provider unavailable after an OTP challenge is created;
- database unavailable during verification or session creation;
- OTP valid but user provisioning/session persistence fails;
- token signature valid but session row missing/revoked/expired;
- account blocked while a token remains unexpired;
- phone/account already linked to a different Supabase subject;
- client loses network during logout;
- secure-storage migration partially succeeds;
- account switches while an old request or outbox flush is in flight;
- app is restored from Android backup on another device.

For each case, preserve account ownership, avoid duplicate issuance, fail closed for protected actions, and provide a neutral user-facing message with a correlation ID where useful.

## 8. Decisions still open

1. Canonical identity for the first commercial release: PHP, Supabase, or a staged bridge.
2. Whether PHP session revocation and session inventory are both in the first authentication release.
3. Access-token lifetime and refresh/re-authentication policy.
4. Whether account linking is required before the first release or can be postponed.
5. Which SMS provider and deployed environment are actually available.
6. Which secure-storage package and Android backup policy are approved.
7. Whether logout-all and per-device session revocation are first-release features.

## 9. Explicit non-actions and hold

This specification changes no PHP/Flutter source, dependency, database object/data, Supabase setting, Auth/SMS provider configuration, account mapping, workflow, or deployment. No tests, app execution, Flutter analysis, PHP/Composer commands, migrations, RPCs or APK/AAB builds were run. All such actions remain paused pending explicit approval. The main branch remains untouched.
