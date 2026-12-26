# Gapino — WP-01 Client Foundation and Session Integration Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: implementation-ready design contract, subject to owner approval and A0/A1 prerequisites. No source, dependency, platform, database, provider or runtime change is authorized.

## 1. Purpose and boundaries

This contract translates the accepted PHP-first Phase 1 decision into a safe Flutter client foundation. It defines configuration, transport, typed outcomes, authentication bootstrap, secure credential storage, session generation, account isolation and the hand-off to feature repositories.

It does not implement these capabilities or establish that a production PHP service exists. The backend README currently describes a development foundation, deployment details and SMS readiness remain unproven, and the active Flutter shell is not yet wired to ApiService.

Preserve the current approved navigation positions and visual identity of Messaging and YOU & ME. This contract does not move, rename, remove or redesign any destination.

The execution hold remains active: no tests, Flutter analysis, app execution, PHP/Composer commands, database operations/migrations, provider configuration, workflow dispatch, APK/AAB build or deployment.

## 2. Source-grounded current state

The current branch reviews and auth contracts record:
- `lib/main.dart` opens the main shell without an authentication bootstrap and does not initialize `ApiService`.
- `lib/api_service.dart` contains OTP, current-user lookup, conversations/messages and local outbox methods; its API base URL defaults to empty.
- PHP currently exposes OTP request/verification and `GET /v1/me`; the inspected client has no current-user validation method.
- PHP issues a seven-day HS256 token; the current authorization path does not use a server-side per-session revocation record.
- Flutter stores `gapino_token` and `gapino_user` in SharedPreferences; restore trusts the local pair and logout clears local values only.
- OTP consumption commits before account provisioning/token issuance, leaving a failure boundary.
- The active backend is documented as a development foundation, not production-approved.
- PHP HS256 credentials are not Supabase Auth access tokens. No fallback or token interchange is allowed.

These are repository findings, not claims about a live deployment or runtime.

## 3. Proposed client architecture

Keep the dependency direction one-way:

```text
Flutter screens
    ↓
Feature controllers / use cases
    ↓
Feature repositories
    ↓
Typed API client + session coordinator
    ↓
HTTPS PHP API (Phase 1)
    ↓
PHP-owned domain services and selected database
```

Suggested boundaries (names are proposed, not created):
- `lib/core/config/app_config.dart`: validated non-secret environment configuration.
- `lib/core/network/api_client.dart`: HTTP transport, timeout, headers, request IDs, response decoding and redaction.
- `lib/core/network/api_error.dart`: stable typed transport/API errors.
- `lib/core/result/app_result.dart`: explicit success/failure outcomes.
- `lib/core/session/credential_store.dart`: narrow secure token read/write/delete interface.
- `lib/core/session/session_controller.dart`: bootstrap, validation, sign-in/out and session generation.
- `lib/core/session/auth_state.dart`: exhaustive auth states.
- `lib/features/.../data/*_repository.dart`: feature-specific data access; screens do not call HTTP directly.

Do not create a second global singleton with a second copy of token or user state. One session coordinator owns the active session generation.

## 4. Environment configuration contract

The API base URL must be supplied by an explicitly selected build/environment configuration. No real hostname is inferred or hard-coded by this document.

Rules:
1. Parse and validate the base URL before constructing requests.
2. Require HTTPS outside an explicitly isolated local development environment.
3. Reject missing, malformed, credential-bearing, query-bearing or fragment-bearing base URLs.
4. Do not silently substitute localhost, a guessed domain or a public IP.
5. Expose a clear `service_unconfigured` state when configuration is absent.
6. Keep secrets out of client configuration. No database password, JWT signing key, SMS provider token, Supabase service-role key or private API secret belongs in Flutter.
7. Do not permit a user-controlled URL to become the authenticated API origin.
8. Do not log full URLs if they contain user data or query parameters.

A successful local configuration parse is not evidence that the remote service is reachable or production-ready.

## 5. Typed transport and API result contract

Every request returns a typed result, not a nullable map or success-shaped fallback.

Suggested error categories:
- `configuration_unavailable`
- `network_unavailable`
- `timeout`
- `unauthorized`
- `forbidden`
- `not_found`
- `validation_failed`
- `conflict`
- `rate_limited`
- `server_unavailable`
- `malformed_response`
- `cancelled`

Target error envelope (additive server evolution; not currently guaranteed):
```json
{
  "error": {
    "code": "SESSION_INVALID",
    "message": "Please sign in again.",
    "retry_after_seconds": null,
    "request_id": "opaque-request-id"
  }
}
```

Compatibility rules:
- Continue to parse the current legacy flat `{"error":"..."}` response during a defined transition.
- Branch on HTTP status and stable machine-readable code, never English message text.
- A malformed 2xx response is not success.
- A missing field must not be filled with fabricated user, role, balance or permission data.
- Preserve a request/correlation ID when provided; generate a local diagnostic ID only if safe and clearly local.
- Redact Authorization, OTP, phone, message body, payment evidence and secrets from logs and crash reports.

Timeouts and retry:
- GET requests may use bounded retry for transient network/5xx errors when safe.
- POST mutations require idempotency before automatic retry.
- Respect server `Retry-After` or `retry_after_seconds`; never shorten a server cooldown.
- Never retry 401/403/422 unchanged.
- A timeout after a mutation is an unknown outcome, not proof of failure; reconcile using the same idempotency key.
- Cancel or ignore stale responses from an older session generation.

## 6. Authentication state machine

The single coordinator exposes these explicit states:
- `bootstrapping`
- `service_unconfigured`
- `signed_out`
- `migrating_legacy_credential`
- `validating_session`
- `authenticated`
- `offline_unverified`
- `session_invalid`
- `access_unavailable`
- `secure_storage_unavailable`
- `service_unavailable`
- `signing_out`
- `signed_out_remote_revoke_pending`

Only `authenticated` enables protected API requests, private cached data and outbox delivery.

State rules:
1. Load non-sensitive appearance preferences independently of authentication.
2. Read the secure credential store; never infer authentication from cached profile JSON or locally decoded JWT claims.
3. If a credential exists, call `GET /v1/me`.
4. Require a valid 2xx response and structurally valid server user ID before entering `authenticated`.
5. On timeout/no response, preserve a potentially valid credential but enter `offline_unverified`; protected actions remain disabled.
6. On definitive 401, clear only the exact credential/session generation that was rejected.
7. On 403/account restriction, do not loop or reveal internal details; show a safe unavailable state.
8. On malformed 2xx, fail closed and retain the credential for controlled retry unless the server definitively rejects it.
9. A stale response from a previous generation cannot overwrite a newer sign-in or clear a newer credential.
10. The auth coordinator must be single-flight during bootstrap and account transitions.

## 7. PHP authentication endpoint contract

The current paths are retained for compatibility. Target behavior below is proposed and must be implemented/deployed server-side before the client depends on it.

### 7.1 Request OTP

`POST /v1/auth/request-otp`

Current legacy request: `{"phone":"+989121234567"}`.

Target behavior:
- normalize the phone on the server;
- generic acknowledgement that does not reveal account existence;
- server-controlled challenge expiry, attempt budget, resend cooldown and delivery state;
- challenge identifier and retry timing may be returned only after the server contract supports them;
- failed provider delivery must not leave a verifiable challenge;
- never return or log the OTP, code hash or provider credentials.

The client must not display or depend on a legacy local-only `debug_code`.

### 7.2 Verify OTP

Legacy path: `POST /v1/auth/verify-otp`.

Current client compatibility may expect `token`; the target contract may migrate to `access_token` with a finite compatibility period. Do not remove the legacy field until server and client rollout compatibility is explicitly defined.

Target success must contain:
- PHP bearer token (never a Supabase token);
- expiry metadata;
- minimal account display summary;
- no client-authoritative admin/role flags.

Server requirements before activation:
- challenge state, phone, expiry, attempt budget and supersession verified;
- OTP consumption, account provisioning and server session creation have a reviewed consistency/atomicity design;
- blocked accounts receive no session;
- no token is issued without a committed active server session.

### 7.3 Validate current session

`GET /v1/me`

- Accept only the PHP bearer credential for this Phase 1 route.
- Derive account identity from the verified session; never accept a client-selected user ID.
- Validate signature, exact algorithm, issuer/audience/expiry and session status according to the approved server design.
- Return the server-confirmed account ID and minimal permitted profile summary.
- Only a valid 2xx response permits the client to enter `authenticated`.

### 7.4 Revoke current session

Proposed route: `POST /v1/auth/logout`. It is not present in the inspected source and must not be called as if it exists.

Target semantics:
- revoke only the current session identified by the validated credential/session record;
- idempotent response;
- do not accept arbitrary account IDs;
- logout-all and per-device session management remain separately gated.

Client semantics:
1. Immediately increment/invalidate the active session generation and stop protected work/outbox workers.
2. Clear the local secure credential.
3. Attempt server revocation when online.
4. If remote revocation cannot be confirmed, remain locally signed out and report that remote revocation is pending; do not silently claim it succeeded.
5. Never restore authenticated UI because a revoke request failed.

## 8. Secure credential storage and legacy migration

The selected implementation must use a maintained Android Keystore-backed secure-storage solution after platform and package review. No package is selected or added by this contract.

Store only the minimum bearer credential in secure storage. Keep theme, reduced-motion and other non-sensitive settings in SharedPreferences.

One-time migration:
1. Read legacy token without deleting it.
2. If a secure token already exists, it wins; do not overwrite it.
3. Otherwise write the legacy token to secure storage.
4. Read it back and compare in memory.
5. Delete the legacy preference only after successful write/read-back.
6. Validate with `GET /v1/me` before authenticated UI.
7. If offline, preserve the credential but remain unverified.
8. If secure storage fails, fail closed; never fall back to plaintext preferences.
9. Migration is idempotent and safe to resume after process interruption.
10. Do not log or export credential values.

Android backup, minimum SDK, plugin options and Keystore invalidation behavior must be reviewed against actual platform files at implementation time. Do not invent manifest or backup-rule edits.

## 9. Session generation and account-data isolation

Each authenticated session has a monotonically changing in-memory generation. Every protected request, repository result, cache access and outbox worker captures the generation that created it.

- Ignore a result if its generation is no longer active.
- On logout/account switch, stop workers, cancel requests where possible and clear in-memory private state immediately.
- Partition local pending data by stable owner account ID.
- Never replay another account's outbox after a switch.
- Do not display private cached data until the current account has been server-validated.
- Define explicit cache retention/deletion policy before implementing cleanup; do not silently delete user content during an unapproved migration.

## 10. Feature integration gate

A feature repository may be connected only when all are true:
- base URL is valid and points to an owner-confirmed environment;
- session state is `authenticated`;
- endpoint is implemented and documented by the server;
- accepted credential type is explicit;
- request/response/error schema is versioned;
- ownership and authorization checks are server-side;
- mutation idempotency and offline behavior are defined;
- feature navigation remains unchanged unless the owner separately approves a redesign.

Messaging must follow `docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md`. Profile/social must follow a separate profile/privacy/block contract. No feature should bypass the shared API client or session coordinator.

## 11. A0/A1/A2 dependency and acceptance gates

### A0 — environment and owner evidence
- actual PHP API/database deployment and owner identified;
- HTTPS/reverse proxy/trusted IP model verified;
- real SMS provider, delivery contract and secret custody confirmed;
- backup/restore and rollback owner identified;
- token compatibility, retention and incident policy approved.

### A1 — server session and OTP readiness
- failed SMS delivery cannot produce a verifiable challenge;
- challenge consumption/account provisioning/session creation have reviewed consistency;
- server-side session registry, exact token claim validation and current-session revocation implemented;
- rate limits, log redaction and monitoring reviewed;
- legacy-token transition is explicit.

### A2 — Flutter client integration
- secure storage adapter and idempotent migration implemented;
- one auth coordinator controls startup and all protected features;
- `GET /v1/me` validation gates authenticated UI;
- account switch, stale responses, offline-unverified and logout states are handled;
- feature repositories use typed API outcomes and the shared session generation.

No gate is marked passed by this document. The backend deployment and production readiness remain unverified.

## 12. Implementation order after separate authorization

1. Confirm A0 facts without sharing secrets or personal account data in GitHub/chat.
2. Approve and implement server-side A1 session/OTP work with a migration/rollback plan.
3. Review secure-storage package and actual Android platform/backup configuration.
4. Implement credential-store adapter and interruption-safe legacy migration.
5. Implement shared transport, typed outcomes, config validation and session coordinator.
6. Wire app bootstrap without moving approved navigation destinations.
7. Connect feature repositories only to server-confirmed endpoints.
8. Execute security and device tests only after the owner explicitly lifts the current hold.

## 13. Source documents reconciled

- `docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md`
- `docs/PHP_AUTH_API_CONTRACT_FOR_FLUTTER.md`
- `docs/PHP_DEPLOYMENT_AND_OTP_READINESS_GATE.md`
- `docs/ANDROID_SECURE_CREDENTIAL_STORAGE_AND_SESSION_MIGRATION.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md`
- `docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md`

## 14. Explicit non-actions

This contract is documentation only. No Flutter/PHP source, dependency, Android manifest, backup rule, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, production configuration or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
