# Gapino — PHP, Supabase and Flutter Integration & Data Ownership Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: architecture and interface contract only; no source, database, Auth or provider change

## 1. Purpose

This contract defines how the Android Flutter client, PHP REST API/PostgreSQL and Supabase services are intended to cooperate without creating two competing identities, duplicate sources of truth or incompatible credentials.

It consolidates and clarifies:
- `AUTH_BRIDGE_DECISION.md`;
- `PHP_SUPABASE_JWT_VERIFICATION.md`;
- `LEGACY_ACCOUNT_LINKING_PLAN.md`;
- `AUTH_API_LINKING_ENDPOINT_CONTRACT.md`;
- `ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION_DESIGN.md`;
- `STORAGE_INTEGRATION.md`;
- `PHP_AUTH_API_CONTRACT_FOR_FLUTTER.md`;
- `IDENTITY_AND_SESSION_INTEGRATION_READINESS_AUDIT.md`;
- `CLIENT_BACKEND_STATIC_REVIEW.md`;
- the final execution blueprint and infrastructure operations contract.

The contract preserves the current owner hold. It authorizes no implementation, migration, configuration, test, execution or deployment.

## 2. Current evidence and boundaries

Repository evidence records:
- Flutter currently authenticates through PHP `/v1/auth/request-otp` and `/v1/auth/verify-otp`.
- PHP issues a private seven-day HS256 JWT. This credential is for the PHP API and is not a Supabase Auth access token.
- Flutter stores the PHP token in SharedPreferences under `gapino_token`; a platform-backed secure-storage migration remains outstanding.
- PHP has its own PostgreSQL `users` table. The repository does not establish that this database is deployed or populated.
- The base PHP schema does not contain the Supabase identity mapping; a separate migration file exists but is unapplied according to the readiness documents.
- Supabase `profiles.id` references `auth.users(id)`; the bridge decision records zero rows in Supabase Auth and profiles at the time of its inspection. This does not establish that the separate PHP database is empty.
- Supabase Storage buckets are private and expect a verified Supabase-compatible user JWT.
- The PHP API currently accepts its own HS256 token and does not verify Supabase access tokens.
- The PHP API is explicitly a development foundation, not production-approved.
- Current PHP routes include health, OTP request/verification, current-user lookup, rooms, conversations, message history, message send and subscription lookup. The checkout route deliberately returns HTTP 501.
- The current client/API integration is incomplete; local state and server state must not be described as synchronized merely because API routes exist.

These are repository/static findings, not proof of deployed service state or runtime behavior.

## 3. Core architecture principles

1. **One verified human/account identity:** each Gapino account has one stable internal account identity and at most one active mapping to a Supabase Auth subject, subject to approved recovery rules.
2. **Credentials are not interchangeable:** PHP legacy HS256 token, Supabase access token, refresh token, publishable key and service-role secret have distinct purposes. Never forward one as another.
3. **Server decides authority:** client-supplied IDs, roles, balances, ownership, membership, block state and provider outcomes are untrusted.
4. **One writer per domain:** every mutable entity has one authoritative write service. A cache or projection is not a second authority.
5. **Explicit contracts:** request, response, error, pagination, idempotency, ownership, retention and deletion behavior are versioned.
6. **Fail closed for private data and money:** if identity, membership, block state, provider verification or ownership cannot be established, deny the sensitive action.
7. **Offline is a queue, not a second server:** local pending data is owner-scoped, bounded and reconciled with server acknowledgements.
8. **Incremental compatibility:** preserve legacy accounts and routes during a reviewed migration; do not globally replace the PHP auth gate in one step.
9. **No production migration by assumption:** source schema, migration file and dashboard snapshot do not prove live schema state.

## 4. Target logical topology

- **Flutter Android:** presentation, local cache, secure credential storage, bounded offline outbox, platform notification permission and client-side input validation.
- **PHP API:** application use cases, authorization policy, domain validation, business transactions, moderation workflows, payment/reward orchestration and integration adapters.
- **PHP PostgreSQL:** authoritative application account mapping, legacy account records, conversations/messages and PHP-owned domain records as approved by the ownership matrix.
- **Supabase Auth:** proposed canonical authentication identity for the target architecture, once provider, issuer/JWKS trust, migration and rollback gates are satisfied.
- **Supabase Database:** only the explicitly assigned Supabase-owned domains, protected by reviewed RLS and function privileges. Do not duplicate PHP-owned records here without an explicit projection contract.
- **Supabase Storage:** private object storage for media only after a trusted Supabase session and authorization policy are available.
- **External providers:** SMS, payment, push, advertising, realtime and other processors are adapters, not sources of account identity or entitlement authority.

The exact deployed topology, provider set, region and network placement remain undecided/unverified.

## 5. Identity and credential model

### 5.1 Stable identifiers

Use distinct typed identifiers:
- `gapino_account_id`: stable application account identifier; canonical internal reference for PHP-owned domain records.
- `supabase_user_id`: verified UUID subject from Supabase Auth, unique when linked.
- `php_session_id`: opaque server-side PHP session identifier, if the legacy session path is retained.
- `supabase_session`: SDK-managed Supabase session; do not copy refresh tokens into application logs or custom storage.
- `device_id`: installation-scoped opaque identifier, not a user identity.
- `conversation_id`, `message_id`, `group_id`, `media_id`: domain identifiers with server-side ownership checks.

Never use phone number as a primary foreign key. Phone numbers can change, normalize differently or be recycled. Never accept a client-supplied `supabase_user_id` as proof of identity.

### 5.2 Authentication transition decision

Existing architecture records a PHP-first current login route and a proposed target in which Supabase Auth becomes canonical for new sign-ins, with PHP retaining application-specific operations. These are staged states, not interchangeable runtime modes.

Before implementation, the owner/architecture review must explicitly approve:
- whether Supabase Auth is the long-term canonical identity provider;
- the cutover entry point and coexistence duration;
- whether new accounts are provisioned in Supabase first and then mapped to PHP;
- the treatment of existing PHP-only accounts;
- whether PHP legacy login remains temporarily enabled and the exact retirement gate.

Until that decision is approved and prerequisites exist, do not add a client-side switch that silently changes the login authority. Continue to treat the current PHP flow as the only repository-evidenced client flow, not as a production-ready identity service.

### 5.3 Token separation

- Legacy PHP token: accepted only by explicitly legacy PHP routes while that compatibility window is approved.
- Supabase access token: accepted only after PHP validates signature, trusted issuer, audience, expiry, not-before where present, subject UUID, expected role and allowed algorithm using the configured trusted JWKS/signing-key source.
- Refresh token: handled by the Supabase SDK; never sent to PHP domain routes as a bearer access token.
- Supabase publishable key: client configuration identifier, not a secret and not an identity credential.
- Supabase service-role/secret key: server-side only; never included in Flutter, APK assets, repository, public logs or client configuration.

Do not put the PHP HS256 secret into Supabase or the mobile app. Do not use the PHP token in Supabase Storage, Realtime or RLS requests.

### 5.4 Route-level authentication policy

During coexistence, each protected PHP route must declare an explicit accepted principal type and authorization policy. Avoid a global auth middleware replacement that accidentally changes all protected endpoints.

A route must not accept either token opportunistically without a defined principal-resolution and conflict policy. If both credential types are supplied, reject ambiguity unless a specific dual-proof linking route explicitly requires and independently verifies both.

## 6. Account linking and recovery

Linking is a high-risk identity operation, not a profile edit.

Required flow:
1. Authenticate the existing PHP account through its valid legacy session.
2. Authenticate the Supabase identity through a separate verified Supabase session.
3. Create a short-lived, single-use, purpose-bound linking challenge on the server.
4. Bind the challenge to both authenticated subjects, expected action, expiry and nonce; do not trust IDs supplied only in the request body.
5. Require fresh proof of control where policy requires it (including phone re-verification when the identity cannot otherwise be established).
6. In one database transaction, enforce uniqueness in both directions and record an auditable link event.
7. Return a stable result and invalidate the challenge regardless of replay.
8. Define explicit outcomes for already-linked same account, Supabase subject linked elsewhere, PHP account linked elsewhere, expired challenge, blocked account, conflicting phone and recovery review.

Never auto-merge accounts solely because phone strings match. Never reassign a mapping automatically. Recovery must preserve existing PHP user IDs and dependent records unless a separately approved migration plan proves otherwise. Admin-assisted recovery requires strong authorization, audit evidence and user notification where safe.

## 7. Data ownership and source-of-truth matrix

The following is the proposed default allocation. Each row must be approved against existing live schema before implementation.

| Domain | Proposed write authority | Read/replica rule |
|---|---|---|
| Authentication credentials and Supabase identity | Supabase Auth after approved cutover | PHP stores verified subject mapping, not passwords or refresh tokens |
| Gapino account mapping and legacy account continuity | PHP/PostgreSQL | Flutter receives minimal account DTO |
| Private account/session lifecycle | PHP session service during legacy coexistence; Supabase SDK for Supabase session | No token or session authority inferred from local cache |
| Public profile projection | One explicitly selected service per field set; do not split ownership ambiguously | Other system may hold read-only projection with version/update event |
| Privacy, block and enforcement decisions | One approved application policy authority; proposed PHP domain service | All social, search, message and media routes consult same effective policy |
| Conversations and messages | PHP/PostgreSQL under current API foundation unless architecture review deliberately moves them | Supabase Realtime may be transport only; it is not a second message writer |
| Group/channel/community membership and moderation | PHP domain API unless separately reassigned | UI reads server-authorized views |
| Media binary objects | Supabase Storage after bridge activation | PHP or Supabase metadata owner must be explicitly chosen; object path is stable reference, not public URL |
| Gold ledger, purchases and entitlements | Server-authoritative financial service; ownership between PHP and Supabase must be decided before implementation | Flutter balance is display/cache only |
| Game progress and scores | Local-first for offline play; server authority only for competitive/paid rewards | Sync events are versioned; client scores alone do not mint value |
| Notifications and device registrations | Server-managed account/device registry | Provider delivery receipts are events, not account truth |
| Ads and campaigns | Server-side campaign/billing service after provider and moderation approval | Client only renders approved campaign data |
| Operational logs and audit events | Dedicated restricted operational/audit stores | Never expose secrets or private message content to client |

No domain may be written by both PHP and Supabase merely to simplify UI queries. Any read replica/projection must define owner, event/version, lag behavior, deletion propagation and reconciliation.

## 8. Flutter client integration boundary

Flutter responsibilities:
- use a single typed API client with environment-specific base URL supplied by safe configuration;
- store credentials only through a platform-backed secure storage abstraction after migration approval;
- keep PHP and Supabase sessions separate during coexistence;
- bootstrap authenticated state by validating the relevant session with its authority before enabling private outbox replay;
- scope local caches and queued writes by `gapino_account_id`;
- stop queue processing during logout, account switch, block-state uncertainty or revoked session;
- clear or quarantine account-scoped private cache on logout/account removal according to retention rules;
- use repository interfaces so UI pages do not directly own HTTP, SQL or provider logic;
- expose explicit loading, empty, offline, retryable-error, permission-denied and terminal-error states;
- avoid displaying local preview/sample data as server-confirmed content.

The approved menu placement for Messaging and YOU & ME remains unchanged. This integration contract does not move, remove or rename navigation items.

## 9. PHP API contract conventions

### 9.1 Versioning and transport

- Public API uses HTTPS only.
- Existing `/v1` routes remain stable during a compatibility window.
- Breaking changes require a new version or explicitly negotiated response evolution.
- JSON content type and UTF-8 are required for JSON routes.
- Enforce request size, field length, enum, pagination and upload constraints server-side.
- Do not expose SQL, stack traces, filesystem paths, provider bodies, OTP values or secrets in responses.

### 9.2 Response envelope

Target convention for newly versioned endpoints:
- success: `{ "data": ..., "meta": { "request_id": "...", ... } }`
- error: `{ "error": { "code": "stable_machine_code", "message": "safe localized message", "request_id": "..." } }`

This is a target convention, not a claim that current routes already implement it. Legacy responses must be documented and adapted in one client boundary rather than silently reinterpreted by individual screens.

### 9.3 Error semantics

Define stable machine codes for unauthenticated, expired/revoked session, forbidden, not found, validation failure, conflict, rate limited, unavailable dependency, retryable provider failure and internal error. Do not leak whether a private account or resource exists where that would enable enumeration.

HTTP semantics should distinguish:
- 400 malformed request;
- 401 missing/invalid/expired credential;
- 403 authenticated but not permitted;
- 404 resource not visible or absent according to privacy policy;
- 409 idempotency/resource-state conflict;
- 422 field/domain validation;
- 429 rate limit with safe retry guidance;
- 5xx service/dependency failure with request ID.

The exact mapping must be reconciled with existing route behavior before client changes.

### 9.4 Idempotency and concurrency

Mutating requests that can be retried after timeout must accept an idempotency key bound server-side to:
- authenticated account;
- operation/route;
- normalized request payload hash;
- stable result and retention period.

Reusing a key with a different payload is a conflict. Concurrent duplicates must serialize or converge on one result. Client-generated IDs are correlation aids, not authorization.

### 9.5 Pagination

Message and feed histories must use opaque cursor pagination with deterministic ordering and a unique tie-breaker. Specify:
- sort order;
- cursor fields and integrity;
- page-size bounds;
- behavior when new records arrive during paging;
- deletion/block/visibility changes between pages;
- duplicate and missing item handling.

Offset pagination is not the preferred contract for high-volume, changing timelines.

## 10. Domain API contracts and ownership

The API surface below is a target map. It distinguishes existing repository routes from proposed routes.

### Existing source routes

- `GET /health`
- `POST /v1/auth/request-otp`
- `POST /v1/auth/verify-otp`
- `GET /v1/me`
- `GET/POST /v1/rooms`
- `POST /v1/conversations`
- `GET /v1/conversations/{id}/messages`
- `GET /v1/rooms/{id}/messages`
- `POST /v1/messages`
- `GET /v1/subscription`

Their presence does not establish production deployment, complete client integration or production readiness.

### Proposed route families

- Identity/session: `/v1/auth/session`, `/v1/auth/logout`, `/v1/auth/logout-all`, `/v1/auth/link/challenge`, `/v1/auth/link/confirm`, recovery endpoints.
- Profile/privacy: `/v1/me/profile`, `/v1/me/privacy`, `/v1/users/search`, `/v1/users/{id}`, block/unblock and account export/deletion.
- Messaging: conversation list/detail, message cursor history, message send with idempotency, delivery state and attachment metadata.
- Media: authorized upload intent, upload completion, download grant, delete request and orphan cleanup.
- Groups/social: group/channel/community discovery, create/update, membership, invitations, posts, comments and reactions.
- Moderation: report create/status, authorized moderator queue, decision, appeal and audit event.
- Notifications: device registration/revocation, category preferences, notification inbox and delivery state.
- Gold/commerce: catalogue, order create/status, verified provider webhook, ledger view, reward claim and entitlement lookup.
- Operations: restricted readiness/diagnostics endpoints, never public debug detail.

Do not create all routes at once. Each route family depends on identity, ownership, privacy and moderation contracts.

## 11. Messaging, media and offline synchronization

- Server message ID is canonical after acknowledgement.
- Client outbox item has a stable client operation ID/idempotency key, owner account ID, conversation ID, creation time, payload version and retry state.
- Server validates active membership, block state, conversation visibility and payload size before accepting a message.
- Message retries return the original result rather than creating duplicate messages.
- Attachment upload and message delivery have separate states; message must not reference an unverified or unauthorized object.
- Private media uses private object paths and short-lived authorized grants; do not persist permanent public URLs.
- Cursor pagination has deterministic ordering and dedupe.
- On account switch/logout/revocation, stop replay and isolate or clear the previous account's queue.
- Conflict resolution must not overwrite newer server data with stale local cache.
- Offline pending does not mean delivered; UI must distinguish pending, sent, delivered/read only when those states are genuinely implemented.

Supabase Realtime, if selected, is a notification/transport channel and must not bypass PHP authorization or create a second writer for PHP-owned messages.

## 12. Storage and Supabase security boundary

Before Flutter uses private Supabase Storage:
- Supabase Auth session must be valid and bound to the intended Gapino account mapping.
- PHP token must never be accepted as Storage bearer.
- Bucket privacy and object-level policies must be reviewed against conversation/group membership, block state and media visibility.
- Upload grants must constrain bucket, path, size, content type, expiry and intended owner.
- File metadata must store object path and ownership reference, not a permanent public URL.
- Download must re-check current authorization and use short-lived signed access where appropriate.
- Deletion, orphan cleanup, moderation removal, account deletion and backup retention must be coordinated.
- Never put service-role credentials in Flutter or public repository configuration.

The storage identity bridge remains blocked until the identity authority and linking flow are approved and implemented.

## 13. Privacy, security and abuse controls

- Enforce authorization server-side on every object ID and route; UUID opacity is not access control.
- Apply block and visibility checks consistently to search, profile, messaging, groups, feed, media and notifications.
- Minimize public DTOs; separate private phone/contact, moderation and administrative fields.
- Rate-limit OTP, account lookup, messaging, uploads, reports, invitations and provider callbacks.
- Verify webhooks cryptographically and deduplicate provider event IDs.
- Use audit logs for identity linking, role changes, moderator actions, financial adjustments and account recovery.
- Do not log OTPs, tokens, private messages, signed URLs or full provider payloads.
- Define export, correction, deletion, retention, legal hold and backup-expiry behavior before launch.
- Apply accessibility and age-appropriate safety policy without relying on client-side controls.

## 14. Observability and reconciliation

Every request and async event should carry a correlation/request ID across Flutter-safe error reporting, PHP, database transaction, queue and provider adapter. Client-visible IDs must not contain secrets.

Monitor:
- auth success/failure, OTP delivery and session revocation;
- account-link conflict/replay and mapping uniqueness violations;
- API latency/error rate and dependency availability;
- message outbox age, retries, duplicates and dead letters;
- media upload/download failures and orphan objects;
- notification delivery and invalid device tokens;
- order, payment callback, ledger and entitlement reconciliation;
- schema version drift and failed migrations.

Reconciliation jobs must be read-only by default and produce an operator-reviewed discrepancy report. Financial corrections require a separately authorized, auditable compensating ledger event; never silently overwrite balances.

## 15. Staged implementation and cutover sequence

1. **Decision gate:** approve canonical identity provider, account ID strategy, PHP/Supabase data ownership and legacy coexistence policy.
2. **Deployment facts:** identify PHP host/database and Supabase project configuration without sharing secrets; verify backups and recovery owner.
3. **Contract freeze:** approve route-level auth matrix, account linking, session lifecycle, DTOs, error envelope and migration compatibility.
4. **Server identity foundation:** implement isolated Supabase JWT verification, mapping lookup, route-level auth policy and server-side session/revocation design in a non-production branch only after authorization.
5. **Account linking:** implement purpose-bound challenge, dual proof, uniqueness, audit and recovery.
6. **Flutter credentials:** migrate PHP credential storage to platform secure storage and build explicit session bootstrap/account-switch behavior.
7. **Supabase client:** configure only approved project URL and publishable key; use SDK session for Supabase services.
8. **Storage:** activate private upload/download only after mapping and policies are reviewed.
9. **Domain-by-domain integration:** profile/privacy, messaging, media, groups, notifications, then financial/reward/advertising services according to dependencies.
10. **Staging verification:** after explicit release of the current hold, test expiry, replay, account conflicts, session revocation, offline retry, privacy, RLS, storage and financial idempotency.
11. **Controlled rollout:** gradual migration with monitoring, rollback and user-support plan.
12. **Legacy retirement:** only after evidence shows all active accounts are mapped, recovery works and no required client depends on legacy-only behavior.

Each stage has a stop/go decision and rollback plan. Do not skip from documentation to production activation.

## 16. Open decisions requiring owner approval

- Is Supabase Auth definitively the canonical identity provider for all new and migrated accounts?
- What is the approved coexistence/retirement period for PHP HS256 login?
- Is `gapino_account_id` the permanent internal identifier, with Supabase UUID only as an external identity mapping?
- Which service owns public profile fields, privacy settings and block state?
- Which system owns group/social records and financial ledger writes?
- Which Supabase project, region, SMS provider and storage policy are intended?
- What are the required data residency, retention and account-deletion rules?
- Which client platforms besides Android are in scope, affecting CORS and dual-token linking?
- Who owns production hosting, database backup, key rotation, incident response and provider accounts?

No answer is inferred where the repository has no evidence.

## 17. Acceptance criteria

- One Gapino account maps to at most one verified Supabase subject and vice versa.
- No PHP HS256 token is accepted by Supabase Storage, Realtime or RLS.
- Supabase JWTs are rejected unless signature, issuer, audience, expiry, subject and allowed role/algorithm validate.
- Route-level authentication policies preserve legacy compatibility without ambiguous token acceptance.
- Logout/revocation behavior is server-verifiable and account-switch safe.
- Client caches/outbox are isolated by account and cannot replay under another account.
- Each domain has one declared write authority and documented projection semantics.
- Every mutation has server-side authorization, validation and retry/idempotency behavior.
- Private media cannot be accessed through guessed IDs or permanent public URLs.
- API errors and pagination are stable, privacy-safe and versioned.
- Account linking, recovery, deletion and moderation actions are auditable.
- Reconciliation reports discrepancies without silently mutating money or identity.
- Staging and production are isolated and secrets are never embedded in Flutter.
- Runtime/security/integration/device evidence is collected only in an explicitly authorized verification phase.

## 18. Explicit non-actions and limitations

- No Flutter, PHP, SQL, schema, migration, API route, dependency, configuration, Auth setting, RLS policy, Storage bucket or provider code was changed.
- No user/account records were queried, linked, created, modified, deleted or migrated.
- No Supabase Auth, SMS, payment, push, ad, storage or realtime provider was configured or contacted.
- No secret, token, phone number, production hostname or credential was requested or recorded.
- No database connection, SQL mutation, migration, PHP/Composer command, Flutter analysis, test, app execution, workflow dispatch, APK/AAB build or deployment was performed.
- No claim is made that the PHP API, Supabase bridge, messaging, storage, notifications or financial integration is live or tested.
- This is a design contract only; implementation requires separate explicit authorization and confirmed deployment facts.

