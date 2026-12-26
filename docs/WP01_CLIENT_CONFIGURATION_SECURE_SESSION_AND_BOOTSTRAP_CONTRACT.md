# Gapino — WP-01 Client Configuration, Secure Session and Bootstrap Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only delivery contract aligned to the accepted PHP-first Phase 1 direction. No source, dependency, Android platform, server, database, provider or runtime change is authorized.

## 1. Purpose and scope

WP-01 defines the safe Flutter-side foundation required before authenticated features can be connected:
- validated API environment configuration;
- one app-level authentication state machine;
- secure credential storage and loss-aware migration from legacy preferences;
- server-validated session restoration;
- honest local versus remote logout outcomes;
- account-switch isolation and stale-request protection;
- explicit boundaries between session data, user display cache and non-sensitive preferences.

This work package depends on the WP-00 authority decision and the A0/A1 environment and PHP session-hardening gates. It does not activate Supabase Auth or implement the Supabase identity bridge.

## 2. Source baseline (static evidence, not runtime claims)

The current-branch contracts and source reviews record:
- `lib/main.dart` initializes preferences and opens the Home screen; an app-start authentication bootstrap/route gate is not wired.
- `lib/api_service.dart` has OTP methods and local restore/logout behavior, but the compile-time API base URL defaults to empty.
- The API client persists `gapino_token` and `gapino_user` in SharedPreferences. Restore trusts this local pair without a server check; logout clears local values only.
- The PHP API exposes `GET /v1/me`, but the inspected active Flutter client does not currently call it for restore.
- PHP issues a seven-day HS256 JWT with `sub`, `iat` and `exp`; the current middleware does not perform server-side per-session revocation lookup.
- There is no confirmed PHP server-side logout/revocation endpoint or per-device session inventory.
- The active Flutter dependency manifest does not declare a secure-storage package.
- PHP OTP consumption currently commits before user provisioning/token issuance; this is a server-side reliability gate, not something the Flutter client can repair.
- The PHP backend is documented as a development foundation, not production-approved; deployed API/database, production SMS and operational readiness are not established by repository artifacts.

These are repository observations only. They do not prove deployed service state or actual device behavior.

## 3. Preconditions and gate order

### Gate WP01-A0 — Environment and ownership facts

Before implementation, an authorized owner must confirm:
1. the real PHP API origin, environment and deployment owner;
2. HTTPS certificate, trusted proxy and host validation behavior;
3. deployed database/schema version, backup and rollback evidence;
4. production SMS provider and credential ownership;
5. log redaction, monitoring, incident response and support/recovery ownership;
6. approved API token compatibility, expiry and recovery policy.

No real hostname, API secret, SMS credential, account inventory, phone number or token belongs in source control or this document.

### Gate WP01-A1 — PHP session hardening

Before the Flutter client relies on durable sessions, the PHP service must provide:
- atomic OTP consumption, account provisioning and session issuance;
- strict issuer, audience, algorithm, signature, expiry and subject validation;
- a server-side session identifier/registry and revocation lookup for newly issued tokens;
- a current-session logout/revocation route;
- explicit treatment of already-issued seven-day legacy tokens;
- blocked-account enforcement and fail-closed behavior;
- stable error codes and safe rate-limit responses;
- redaction of OTPs, bearer credentials and signing secrets.

The exact session schema, access-token lifetime, refresh/re-authentication policy, retention and compatibility window remain subject to review. WP-01 does not invent or silently select them.

### Gate WP01-A2 — Flutter integration

Only after A0/A1 evidence and separate implementation authorization:
- implement the app bootstrap and route gate;
- configure the approved HTTPS PHP API origin;
- migrate credentials to reviewed platform-backed secure storage;
- validate saved credentials with the server before entering authenticated UI;
- implement local and remote logout states;
- isolate account-bound caches and queued operations.

## 4. API configuration contract

### 4.1 Configuration requirements

- One typed configuration object owns the API base URL and environment label.
- Production configuration must be an explicitly supplied HTTPS origin with a valid host; no empty, relative, HTTP, localhost or debug fallback is allowed in a production build.
- Do not silently substitute a guessed hostname or public demo endpoint.
- Unconfigured state must be visible and non-authenticated; it must not fall through to local fake authentication.
- Debug-only local endpoints and OTP debug fields must never be enabled or consumed by a production client.
- Requests must use a single transport layer with bounded connect/read timeouts, response-size limits and safe cancellation.
- Authorization headers and sensitive response bodies must be redacted from logs, analytics and crash reports.
- Redirects must not forward bearer credentials to a different origin.
- TLS validation must not be bypassed in production.

### 4.2 Typed transport outcomes

Every repository call should map transport results into explicit categories:
- `success`;
- `unconfigured`;
- `offline` / `timeout`;
- `unauthorized` (invalid, expired or revoked session);
- `forbidden` (authenticated but not permitted);
- `validation_error`;
- `conflict`;
- `rate_limited` with safe retry metadata;
- `server_error`;
- `protocol_error` for malformed or incompatible responses.

Do not convert every failure to an empty list, success, or generic sign-out. Retry only transient operations and only when their idempotency semantics permit it.

## 5. App-level authentication state machine

Use one authoritative state value, not independent booleans.

| State | Meaning | Allowed behavior |
|---|---|---|
| `bootstrapping` | Load non-sensitive preferences and inspect secure credential availability | Show neutral startup state; no protected request before generation is established |
| `service_unconfigured` | No approved API origin is available | Show configuration/service unavailable state; never pretend to be authenticated |
| `signed_out` | No usable credential exists | Show sign-in/OTP entry |
| `validating_session` | A saved credential is being checked with PHP | Show progress; do not expose private cached content as current account truth |
| `authenticated` | PHP has confirmed the session and returned current user-safe data | Permit protected repositories under the active account generation |
| `offline_unverified` | Server cannot be reached and a local credential exists but has not been validated | Only an explicitly approved restricted offline shell may be shown; never label session as verified |
| `session_expired` | Server rejected credential as expired/revoked/invalid | Clear credential and account-bound private state according to policy; return to sign-in |
| `signing_out` | Local isolation is underway and remote revocation may be pending | Stop new protected operations and invalidate old work |
| `signed_out_remote_unconfirmed` | Local credential is cleared but server revocation could not be confirmed | Tell the user local sign-out completed; do not claim remote session revocation |

The product owner must explicitly decide whether `offline_unverified` is permitted and which cached, non-sensitive screens it can expose. Until approved, default to fail-closed for private account content.

## 6. Credential and profile storage separation

### 6.1 Secure credential store

Use a maintained Android Keystore-backed secure-storage mechanism selected after dependency/platform review. Do not treat ordinary SharedPreferences as a bearer-token vault.

Store only the minimum credential material required by the approved session protocol:
- PHP bearer access token;
- opaque session metadata only if the server contract requires it.

Do not store OTP codes, signing keys, Supabase service-role credentials, provider secrets or unnecessary personal data in the client.

### 6.2 Non-secret display cache

The cached user object is a display/cache snapshot only:
- it is not proof of authentication;
- it must be refreshed from the server after session validation;
- privileged roles and block state are never trusted from cached client fields;
- it must be scoped to the matching account ID and cache schema version.

Theme, language, motion and other non-sensitive preferences may remain in ordinary preferences and should survive account logout.

## 7. Legacy SharedPreferences credential migration

Migration from `gapino_token` must be idempotent and loss-aware:

1. Read the legacy token in memory only; never print, export or log it.
2. If secure storage already contains a validly stored credential, it remains the source of truth; never overwrite it with an older preference value.
3. If secure storage is empty and a legacy token exists, attempt the secure write.
4. Read the secure value back and compare in memory.
5. Do not delete the legacy token until secure write and read-back both succeed.
6. If secure storage fails, fail closed for authentication; never silently fall back to plaintext preferences.
7. Validate the migrated credential with `GET /v1/me` or the subsequently approved current-session endpoint before entering the authenticated shell.
8. Only after secure migration and server validation may the legacy token key be removed. Keep `gapino_user` as a non-authoritative cache only under an explicit retention policy.
9. Define Android backup/restore exclusions after reviewing the actual platform files and chosen plugin behavior; do not invent manifest changes.
10. If migration or validation fails, preserve recoverability where safe, clear ambiguous auth state, and request fresh authentication rather than trusting a partial token/user pair.

## 8. Session bootstrap and request lifecycle

1. Load non-sensitive app preferences.
2. Read secure credential availability and establish a new monotonically increasing in-memory auth generation.
3. If no credential exists, transition to `signed_out`.
4. If API configuration is missing/invalid, transition to `service_unconfigured`.
5. Otherwise call the PHP current-session endpoint using only the PHP bearer credential.
6. On success, replace cached user data with the authoritative safe response, bind repositories to the account ID and current generation, then enter `authenticated`.
7. On 401/invalid/revoked session, clear the secure credential and account-private cache according to policy, then enter `session_expired`.
8. On network failure, enter `offline_unverified` only if that state and its restricted content policy have been approved.
9. On malformed or unexpected response, fail closed; do not infer identity from cached JSON.

Every authenticated request and asynchronous continuation captures the account ID and generation at start. Before mutating state, storing a response, retrying an outbox item or handling 401, it must confirm that the same account and generation are still active. A stale response from an earlier account must never erase or overwrite a newer session.

## 9. Logout and account switching

### 9.1 Logout

- Immediately stop starting new protected operations for the current account.
- Increment the auth generation so late responses and workers become stale.
- Stop or invalidate outbox flush work; do not send queued content after sign-out.
- Clear in-memory identity and delete the secure credential according to the reviewed local threat/UX policy.
- Clear or quarantine account-private cache; never expose it to another account.
- Call the server revocation endpoint only after it exists and is covered by the approved PHP contract.
- If remote revocation succeeds, report remote sign-out confirmed.
- If offline or server response is uncertain, report local sign-out completed and remote revocation unconfirmed; never claim both succeeded.
- Preserve non-sensitive appearance and accessibility preferences.

### 9.2 Account switching

Treat account switch as a full security boundary:
- invalidate old account generation;
- stop old account outbox, uploads and background jobs;
- isolate or clear conversations, profile, media references, notifications and pending drafts according to retention policy;
- require a fresh authenticated session for the new account;
- never auto-send old-account queued messages or uploads under the new account;
- reject stale callbacks, late 401 responses and cache writes from the previous account.

## 10. Credential trust boundary

- PHP API routes accept only the configured PHP credential format and policy.
- Supabase services accept only independently verified Supabase credentials issued for that trust domain.
- Never try one token type and fall back to the other.
- Never place Supabase service-role keys or provider secrets in Flutter.
- The WP-00 account mapping does not authorize Supabase linking; that remains a separate A3 dual-proof decision.
- Client-supplied `user_id`, `sub`, `jti`, role, owner or membership fields never establish authorization.

## 11. Proposed client module boundaries

Implementation may use the following focused responsibilities; names are proposals, not existing files:

- `AppConfig`: validated environment/API origin.
- `ApiTransport`: request construction, timeout, cancellation, redaction and typed transport outcomes.
- `CredentialStore`: secure token read/write/delete and migration state.
- `SessionRepository`: OTP, current-session validation and logout/revocation calls.
- `AuthController`: single state machine and auth-generation lifecycle.
- `AccountScope`: account/generation guard for repositories, cache and background workers.
- `UserSnapshotStore`: non-authoritative safe display cache.
- `OutboxCoordinator`: account-bound pending work, paused until authenticated and generation-checked.

Avoid growing `main.dart` or the existing API client into a monolithic session, transport, cache and feature layer.

## 12. Acceptance evidence required before this work package can be marked implemented

A future separately authorized verification plan must demonstrate:
- invalid/missing API origin never authenticates or silently falls back;
- HTTPS and host validation are enforced;
- secure credential write/read/delete and migration failure behavior;
- legacy preference token is not deleted before secure read-back;
- cached user data alone never enters authenticated state;
- bootstrap validates with the server and handles 401/offline/protocol errors distinctly;
- local logout and remote revocation are reported separately;
- stale request/401 from account A cannot mutate account B state;
- account A outbox/media jobs never execute under account B;
- non-sensitive preferences survive logout;
- no secrets or bearer credentials appear in logs;
- Messaging and YOU & ME navigation placements remain unchanged;
- Persian RTL, text scaling, keyboard, screen reader and reduced-motion behavior are reviewed.

These are acceptance requirements only. They have not been tested or passed.

## 13. Implementation dependencies and stop conditions

Stop before source changes if any of the following is unknown or unresolved:
- approved API origin/environment and deployment ownership;
- PHP A1 session/revocation and OTP atomicity design;
- legacy token compatibility and expiry behavior;
- selected secure-storage package/platform behavior and backup policy;
- offline-unverified shell policy;
- account-private cache/outbox retention and deletion policy;
- approved rollback and support process.

No client code should be wired to a guessed endpoint, and no server route should be treated as revocable until the server actually implements and verifies revocation.

## 14. Source documents reconciled

- `docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md`
- `docs/ANDROID_SECURE_CREDENTIAL_STORAGE_AND_SESSION_MIGRATION.md`
- `docs/FLUTTER_AUTH_SCREENS_AND_SESSION_BOOTSTRAP_CONTRACT.md`
- `docs/PHP_AUTH_API_CONTRACT_FOR_FLUTTER.md`
- `docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md`
- `docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md`
- `docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md`

## 15. Explicit non-actions

This is a documentation-only contract. No Flutter/PHP source, dependency, Android manifest, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, session, production configuration or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
