# Gapino — Android Secure Credential Storage and Session Migration Plan

> **Status correction — 2026-12-27:** This document's PHP-token/SharedPreferences migration scenario is historical and does not describe the current Flutter source. The active app uses Supabase Auth and `GapinoSecureAuthStorage` backed by `FlutterSecureStorage`. Do not implement this PHP-token migration as written. Use the current-source baseline and gates in `AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md` and `WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md`. The current adapter still requires platform/backup/error-path review; this notice does not claim that review is complete.

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only plan. No Flutter source, dependency, Android manifest, platform configuration, server, database, or runtime change is authorized by this document.

## 1. Purpose

Define a safe migration from the current SharedPreferences bearer-token storage to Android-backed secure credential storage, while preserving the user's ability to recover an existing session and preventing cached identity from being mistaken for a server-authenticated session.

This plan is based on static inspection of:
- `lib/api_service.dart`
- `lib/main.dart`
- `pubspec.yaml`
- `docs/FLUTTER_AUTH_SCREENS_AND_SESSION_BOOTSTRAP_CONTRACT.md`
- `docs/PHP_AUTH_API_CONTRACT_FOR_FLUTTER.md`
- `docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md`

No tests, Flutter analysis, app execution, dependency installation, Android build, PHP/Composer command, database operation, or deployment was performed.

## 2. Current baseline confirmed in source

- `pubspec.yaml` currently lists `http` and `shared_preferences`; no secure-storage package is declared.
- `ApiService.verifyOtp()` stores `gapino_token` and `gapino_user` in SharedPreferences.
- `ApiService.restore()` reads that pair and treats it as a logged-in identity without a server request.
- `ApiService.logout()` clears the local pair but does not call a server revocation endpoint.
- `main()` initializes SharedPreferences for appearance preferences and starts `GapinoApp`; no authentication bootstrap is wired at app start.
- `API_BASE_URL` is compile-time configuration and defaults to an empty string.
- The current PHP API has `GET /v1/me`, but the inspected Flutter API service has no current-user method.
- The current API has no confirmed server-side logout/revocation route or per-device session registry.

These are source-level observations, not claims about a running or deployed app.

## 3. Storage separation

### 3.1 Secure credential store

Use a maintained Flutter secure-storage package backed by Android Keystore-protected encryption (for example, evaluate `flutter_secure_storage` at implementation time). The package is not currently installed or declared in the inspected manifest.

Store only the minimum credential material:
- PHP bearer access token;
- optional opaque session metadata only if a later server contract requires it.

Do not store:
- OTP code;
- SMS provider token or API secret;
- database password or service-role key;
- a second copy of the bearer token in preferences;
- unnecessary device fingerprint or detailed device identifiers.

The secure-storage adapter should expose a narrow interface (read token, write token, delete token) so the application does not depend directly on plugin APIs throughout the codebase.

### 3.2 Ordinary preferences

Keep non-sensitive preferences in SharedPreferences, including:
- theme/accent choice;
- motion/reduced-motion preference;
- other non-secret display settings.

A cached user profile may be retained only as non-authoritative display data if product policy requires it. It must never establish authentication or authorize a protected request. Do not cache sensitive profile fields merely for convenience.

### 3.3 Android platform and backup review

Before selecting plugin options, review the actual Android minimum SDK, manifest, backup rules, and supported Android versions. The current manifest/platform configuration must be inspected during implementation rather than assumed.

The implementation must:
- use the plugin's currently recommended Android Keystore-backed configuration;
- avoid exporting credential material through Android backup/restore;
- ensure encrypted preference restoration cannot create unrecoverable-key crashes;
- handle key invalidation, app reinstall, device restore, secure-storage read/write failures and plugin exceptions as recoverable sign-in states;
- never silently fall back to plaintext SharedPreferences when secure storage fails.

Do not invent or add Android manifest backup exclusions until the platform files and plugin version are reviewed.

## 4. Safe one-time migration from legacy preferences

Migration must be idempotent and loss-averse.

Suggested sequence:

1. Read the legacy `gapino_token` value from SharedPreferences without deleting it.
2. If secure storage already contains a token, treat secure storage as the new source of truth; do not overwrite it with a legacy value.
3. If secure storage is empty and a non-empty legacy token exists, write it to secure storage.
4. Read the token back from secure storage and compare exact values in memory.
5. Only after a successful secure write and read-back, remove the legacy token key from SharedPreferences.
6. Keep the legacy cached user JSON separate and non-authoritative; it may be retained as display cache only under an explicit retention policy.
7. Validate the migrated token with `GET /v1/me` before entering the authenticated shell.
8. If the server is unreachable, keep the credential in secure storage and show an unverified/offline recovery state. Do not delete a potentially valid token merely because of a timeout.
9. If the server definitively returns 401 for the current token, clear that token from secure storage and request sign-in.
10. If secure storage cannot be read or written, fail closed and show a recoverable message; never copy the token back into plaintext preferences.

Migration must be safe if the process is interrupted after any step. Re-running it must not create duplicate credentials or erase a valid secure token.

Do not log token values, even in debug mode. Migration diagnostics may record only coarse outcome codes such as `legacy_found`, `secure_write_failed`, `readback_failed`, `server_unreachable`, or `server_rejected`.

## 5. Authentication state and request gate

Use a single auth coordinator with explicit states:

- `bootstrapping`
- `service_unconfigured`
- `signed_out`
- `migrating_legacy_credential`
- `validating_session`
- `authenticated`
- `offline_unverified`
- `session_invalid`
- `secure_storage_unavailable`
- `service_unavailable`

Rules:
- Only `authenticated` may initiate protected server requests.
- `offline_unverified` is not authenticated and must not send messages, flush outbox, fetch private data or perform account mutations.
- Load appearance preferences independently so a server outage does not reset the user's theme.
- Do not show cached private profile or messages before the account identity has been confirmed.
- Prevent duplicate bootstrap calls; use a generation/version value so late results from an older login cannot overwrite a newer account state.
- If the base URL is absent or invalid, show service configuration unavailable; do not create a fake signed-in state.
- Do not decode JWT claims locally as a replacement for server validation.

## 6. Session validation and expiry behavior

After secure token read:
1. Send `GET /v1/me` with the bearer token over HTTPS.
2. Require a valid 2xx response and a structurally valid `user.id`.
3. Bind the confirmed user ID to the current auth generation.
4. Only then transition to `authenticated`.
5. Only after that transition may account-scoped caches be opened and the message outbox considered for delivery.

Response handling:
- 200: accept the server-confirmed identity.
- 401: clear only the token that was used by this validation request, provided it is still the active token/generation; transition to `session_invalid`.
- 403: transition to an access-unavailable state; do not repeatedly retry or expose server internals.
- timeout/no response: preserve secure token and transition to `offline_unverified` or `service_unavailable`; never call it authenticated.
- malformed 2xx: fail closed; preserve credential for controlled retry unless the server explicitly rejects it.
- 5xx: preserve credential and offer retry; do not clear it.

A stale 401 from a request started before a new login must never erase the newer login's token.

## 7. Logout and account switching

Client-side logout sequence:
1. Increment auth generation and synchronously stop starting protected operations for the old account.
2. Stop/cancel outbox flush work where possible; every in-flight continuation must re-check account ID and generation before writing or sending.
3. Clear in-memory token and current user.
4. Delete the secure token.
5. Clear or quarantine account-scoped in-memory private data according to retention policy; never expose it to the next account.
6. Attempt remote revocation only after a server logout route is implemented and documented. If offline, local sign-out still completes; report that remote revocation could not be confirmed.
7. Preserve non-sensitive preferences such as theme and motion settings.

Account switch:
- treat it as a full logout boundary followed by a new authentication flow;
- never reuse the previous account's outbox, profile, conversation cache or pending upload;
- do not automatically send queued content from a prior account after another account signs in;
- define whether old account queues are retained encrypted and isolated or deleted only after an explicit product/data-retention decision.

The current backend has no confirmed revocation route, so the client must not pretend local logout revokes a copied token. Server-side revocation remains a prerequisite for production-grade logout.

## 8. Outbox and cache safety

The current API service has owner-scoped message queues/caches, but the new auth gate must be integrated before any queue flush is triggered.

Requirements:
- remove automatic `flushOutbox()` from credential restoration before server validation;
- bind every queued item to the immutable owner ID captured at enqueue time;
- require the same authenticated owner ID and auth generation at send time;
- check owner/generation again after every awaited network operation before updating local state;
- a logout or account switch invalidates the old generation immediately;
- never reassign owner IDs on queued messages to the currently signed-in account;
- do not send queued messages while `offline_unverified`;
- define explicit retention and deletion controls for plaintext local message caches in a separate privacy decision.

## 9. API and dependency rollout

1. Confirm the PHP API contract and deploy `GET /v1/me` behavior and session lifecycle required by the client.
2. Review the selected secure-storage package's current maintenance, version compatibility, Android setup, backup guidance and licensing.
3. Add the dependency only under a separate explicit source-change authorization.
4. Implement a small credential-store adapter and idempotent legacy migration.
5. Add a single auth coordinator and app-start route gate without changing the approved navigation placements.
6. Add `GET /v1/me` validation and ensure no protected feature or outbox starts before success.
7. Add logout generation invalidation and account-isolation checks.
8. Only after server revocation exists, connect the remote logout request.
9. Perform migration, interruption, device-restore, key-invalidation, offline, stale-response, account-switch and logout tests after the owner explicitly lifts the QA hold.

## 10. Acceptance evidence required later

- A token is never written to SharedPreferences after migration.
- Legacy migration is idempotent and interruption-safe.
- A secure-storage write/read failure never triggers plaintext fallback.
- App startup never treats cached user JSON as authenticated.
- The authenticated shell appears only after server-confirmed `/v1/me`.
- Network timeouts preserve a potentially valid credential without granting authenticated access.
- A stale response cannot erase a newer token.
- Logout stops old-account operations and clears in-memory identity immediately.
- Outbox sends only for the authenticated owner and current auth generation.
- Account switching cannot expose or transmit another account's private data.
- Android backup/restore and Keystore invalidation behavior follow the selected plugin's supported configuration.
- Logs contain no token, OTP, authorization header or unnecessary personal data.

## 11. Explicit hold

This is a design document only. No Flutter source, `pubspec.yaml`, dependency lockfile, Android manifest, backup rule, PHP route, database schema, migration, Supabase setting, SMS provider, production setting, test, app execution, Flutter analysis, Composer command, workflow dispatch or APK build was changed or run.
