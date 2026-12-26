# Gapino — Messaging, Groups, Notifications and Realtime Integration Blueprint

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only integration blueprint. It reconciles existing contracts; it does not implement source, database, provider, or deployment changes.

## 1. Purpose and fixed boundaries

This blueprint joins the existing messaging/offline, groups/channels, notification/realtime, moderation/blocking, profile/privacy, session lifecycle, media, and PHP/Supabase/Flutter ownership contracts into one dependency-aware delivery plan.

The approved Messaging and YOU & ME destinations and their current navigation placement are preserved. This document does not rename, move, remove, or redesign those navigation destinations.

The project owner's hold remains in force: no app execution, Flutter analysis, tests, PHP/Composer commands, database writes/migrations, workflow dispatch, APK/AAB build, or deployment. This is a documentation-only planning step.

## 2. Current evidence versus target behavior

### 2.1 Current repository evidence

- The Flutter API service and PHP routes provide a text-message foundation. The current message history endpoint returns a fixed latest-100 result rather than a cursor-paginated stream.
- The client has a local offline message outbox/cache. The existing review identifies SharedPreferences persistence, account-scoped ownership checks, and remaining durability, bounds, account-switch and cleanup concerns.
- A sender/client-message idempotency foundation exists in the server schema; it does not by itself provide complete retry, delivery, read, attachment or multi-device semantics.
- The PHP message send route rejects attachment_url; the presence of a database attachment column is not an implemented media service.
- Public-room primitives exist, but the inspected API does not establish a complete group/channel lifecycle with membership, roles, invitations, posting permissions, owner transfer and moderation.
- YOU & ME people/channel cards and follow behavior have been identified as sample/local preview behavior, not a live social service.
- Notification settings are local SharedPreferences values. The existing default-true value is not Android OS permission or server push consent.
- No push-token registration, server notification preferences/inbox, production push provider, realtime transport or presence endpoint is established by the reviewed repository evidence.
- PHP issues its own HS256 bearer token. It is not a Supabase Auth JWT; PHP credentials must not be passed to Supabase Realtime or private Storage as if they were interchangeable.
- PHP backend documentation describes a development foundation, not a production-approved deployed service.

These are repository findings only; they do not prove the state of an external deployment.

### 2.2 Target capabilities (not currently claimed as implemented)

- Durable text and attachment messaging with offline retry, cursor history and multi-device synchronization.
- Server-authoritative group/channel membership and role-based actions.
- Account-scoped notification inbox and provider-backed push delivery.
- Authenticated realtime updates with history catch-up after reconnect.
- Privacy-controlled approximate presence, typing indicators and optional read receipts.
- Consistent block, report, moderation, membership and privacy enforcement across every delivery path.

## 3. Ownership and trust boundaries

### 3.1 Proposed PHP-first phase

Follow the accepted Phase 1 sequencing decision: harden the existing PHP OTP/session path first, then integrate Flutter. Do not silently declare PHP the permanent identity authority. The long-term canonical identity and Supabase bridge remain a separately gated owner decision.

For the first integrated delivery phase:
- PHP validates the current PHP session and derives the subject from the bearer token/session registry.
- PHP owns the authoritative API decision for messages, conversations, memberships, group roles, notification preferences and notification inbox until an explicit ownership migration is approved.
- Flutter supplies object IDs and user actions, never authoritative actor IDs, role claims, recipient IDs, or permission decisions.
- Supabase Storage remains inaccessible to the PHP-token client until a reviewed identity bridge and content-aware storage authorization are implemented.
- Never put a Supabase service-role key or provider secret in the Android app.

### 3.2 Domain ownership matrix

| Domain | Proposed authority for PHP-first phase | Client responsibility | Boundary |
|---|---|---|---|
| Account/session | PHP auth/session service | Securely hold session; bootstrap; revoke on logout | PHP JWT != Supabase JWT |
| Conversations/messages | PHP API + its selected database | Render, draft, queue, synchronize | Server validates membership and blocks |
| Groups/channels | PHP API + authoritative membership records | Render authorized views/actions | Roles and membership are server-derived |
| Attachments | Authorized media service, selected only after identity decision | Upload state and local retry metadata | Private object access must be checked per request |
| Notification inbox/preferences | PHP API + durable event/outbox store | Display inbox and explicit preference changes | Local setting is not server consent |
| Push provider tokens | Protected server-side registration store | Obtain token from supported SDK and report OS permission snapshot | Token is installation binding, not identity |
| Realtime/presence | Selected authenticated transport/provider | Subscribe, reconnect, catch up | No long-lived token in URL |
| Moderation | Central server authorization and audit service | Submit report; render scoped decisions | Client role flags are never authorization |

If an owner later selects Supabase as authority for a domain, record a domain-specific migration plan, identity mapping, RLS policy, token validation and rollback path before changing ownership. Do not dual-write by default.

## 4. Unified authorization policy

Every read, write, event fan-out and deep-link open must re-evaluate current authorization.

Priority order:
1. Account/session valid and not revoked.
2. Account/platform restriction permits the action.
3. Actor and target are not blocked under the approved bilateral block policy.
4. Conversation/group/channel membership is current.
5. Object visibility and field-level privacy permit access.
6. Role capability permits the requested operation.
7. Content moderation state permits display or interaction.
8. Recipient's notification preferences and mute/quiet-hour rules permit alerting.

A cached permission, push payload, realtime event, deep link or local UI state is never an authorization grant. If policy data cannot be checked, fail closed for private content and privileged actions.

### 4.1 Block and moderation propagation

- Block precedence applies to discovery, profile details, new direct conversation creation, message send/read behavior, mentions, follow requests, presence, typing, read receipts and notification fan-out.
- Group shared-space behavior (e.g. whether both parties may continue seeing common group content) must be a documented product rule; do not infer it from direct-message policy.
- Platform restriction, user-to-user block, group removal, mute and report are separate states and must not be conflated.
- A report does not automatically prove a violation. Moderation action requires authorized review and an auditable decision.
- Recheck current policy when a queued offline message is submitted; never send an old queued message after account switch, revocation, block or membership removal.

## 5. Messaging contract integration

### 5.1 Message lifecycle

Represent distinct states:
- local_draft;
- queued_offline;
- submitting;
- server_accepted;
- rejected_permanent;
- retry_scheduled;
- delivery_unknown;
- device_delivered (only when supported evidence exists);
- read (only when an explicit authorized read receipt exists);
- deleted/hidden under a defined retention and moderation policy.

A successful HTTP response means server acceptance, not device delivery or reading. Push provider acceptance is not proof of reading.

### 5.2 API surface (proposed, not implemented)

- `GET /v1/conversations?cursor=...` — cursor-paginated conversation list.
- `POST /v1/conversations` — create or retrieve an allowed direct conversation; enforce bilateral block and anti-enumeration policy.
- `GET /v1/conversations/{id}/messages?before=...` — stable cursor history, deterministic order.
- `POST /v1/conversations/{id}/messages` — send with client-generated idempotency key and validated content.
- `GET /v1/messages/{id}` — fetch authoritative message state when needed.
- `POST /v1/conversations/{id}/read-cursor` — update an explicit read cursor if read receipts are enabled.
- `POST /v1/media/upload-intents` and `POST /v1/media/{id}/complete` — only after identity and storage authorization are approved.

All mutation endpoints derive the actor from the authenticated session. Idempotency keys are bound to actor, route/object and normalized request payload; replay with a different payload is rejected. Cursor tokens are opaque, scoped to the requesting user and query, and must not leak other users' object identifiers.

### 5.3 Offline outbox

- Keep drafts/outbox records isolated by authenticated account and installation.
- Use durable storage with encryption appropriate to the threat model; do not treat ordinary preferences as a secure credential vault.
- Bound item count, total bytes, age and retry attempts; provide a visible failed state and a safe discard/edit path.
- Use capped exponential backoff with jitter for transient failures; do not retry permanent authorization/content errors indefinitely.
- Before every send, verify the same account/session is active and let the server re-check current membership, block, restrictions and object policy.
- On logout/account switch, stop workers, revoke subscriptions, clear in-memory sensitive state and isolate retained drafts by owner. Never reassign queued work to the next account.
- Preserve idempotency across app restarts so retry cannot create duplicate messages.

## 6. Groups, channels, communities and public pages

Use the existing groups/channels contract as the domain model. This blueprint adds integration ordering, not a replacement model.

Required server-owned concepts:
- object type and visibility;
- owner and moderators;
- membership state and role;
- invitation/join-request state;
- role capability matrix;
- posting/comment/reaction permissions;
- archive/close/transfer/delete lifecycle;
- moderation state and audit history.

Every list, detail, post, comment, member roster, invitation and notification endpoint must filter by current membership, visibility, block policy and moderation state.

Do not convert sample cards into apparently live groups until backed by server records. Label unavailable or preview features truthfully. Group creation and owner transfer require explicit confirmation and audit records. Role changes must be atomic, idempotent and protected against removing the final owner.

## 7. Notifications and device registration

### 7.1 Consent layers

Keep these independent:
- Android OS notification permission;
- app-wide device/account notification preference;
- per-category preference;
- per-conversation/group/channel mute;
- quiet hours and timezone;
- sound/vibration device settings;
- lock-screen content privacy.

The existing local default-true setting must not be migrated as implicit push consent. Ask for OS permission in context, after explaining the benefit. A device-reported permission snapshot is informational and may be stale.

### 7.2 Proposed API surface

- `POST /v1/devices/push-registration` — register/rotate the authenticated installation's provider token.
- `DELETE /v1/devices/push-registration/{id}` — revoke only the current account's binding.
- `GET /v1/notification-preferences`
- `PUT /v1/notification-preferences`
- `GET /v1/notifications?cursor=...`
- `POST /v1/notifications/{id}/read`
- `POST /v1/notifications/read-all`

The server derives the subject from the session. Never accept a client-supplied recipient subject as authority. Provider tokens are protected server-side and excluded from logs and analytics.

### 7.3 Durable event pipeline

Commit the domain event and notification outbox record atomically. A worker then:
1. claims a bounded lease;
2. rechecks account, block, membership, visibility, moderation, mute, category preference and quiet hours;
3. resolves active installation registrations;
4. sends a minimal privacy-safe provider payload;
5. records attempt/result and retry state;
6. deduplicates by event/recipient/installation;
7. marks invalid tokens and dead-letters permanent failures.

The in-app inbox is durable independently of push delivery. Provider-accepted, device-delivered and read are distinct states. Do not put private message bodies, OTPs, invitation secrets or private object names into lock-screen payloads.

## 8. Realtime, presence, typing and read state

### 8.1 Transport decision gate

Before implementation, select exactly one initial strategy compatible with the approved identity:
- authenticated backend WebSocket/SSE;
- provider-managed realtime with a reviewed PHP identity bridge;
- bounded cursor polling as a temporary fallback.

Do not subscribe with the PHP HS256 token directly to Supabase Realtime. Do not place bearer credentials in query strings. The transport must support connection limits, scoped subscriptions, expiry, logout/revocation closure, membership rechecks and redacted telemetry.

### 8.2 Event envelope

Each event includes stable event ID, event type, schema version, server timestamp, object ID, entity ID/revision and minimal authorized metadata. Events are synchronization hints; clients fetch the authoritative entity. Duplicate and out-of-order events must be harmless.

### 8.3 Presence and typing

Presence is approximate, ephemeral and privacy-controlled. It must not imply that a user is reading or available. Use a bounded heartbeat while an authenticated app session is active, server-side TTL expiry and lifecycle-aware pause behavior. No continuous GPS or battery-intensive background loop.

Typing indicators are transient, rate-limited and expire automatically. They are emitted only while a conversation is active and visible. Read receipts are optional and privacy-controlled; do not infer them from push receipt or socket delivery. Block and membership policy override all these signals.

## 9. Flutter integration map

The paths below are integration touchpoints to verify during the later authorized source implementation phase; this document does not assert every proposed repository abstraction already exists.

| Area | Current known touchpoint | Target responsibility |
|---|---|---|
| API/session | `lib/api_service.dart`, app bootstrap in `lib/main.dart` | Typed authenticated client, stable errors, cursor and idempotency helpers |
| Messages | Existing messaging page/services and API service | Repository + state model for history, drafts, outbox, send state and read cursor |
| YOU & ME | Existing YOU & ME page/local follow surfaces | Replace sample/local data only after social API is ready; preserve destination |
| Groups/channels | Existing group/channel preview surfaces | Server-backed object, membership and role repositories |
| Notifications/settings | Settings and notification preference surfaces | Separate OS permission, local device preferences and server account/category preferences |
| Realtime | No established production transport in current evidence | Connection lifecycle manager, scoped subscriptions and cursor catch-up |
| Media | Existing media/storage integration touchpoints | Upload intent, private upload, authorization-aware retrieval and retry |
| Secure session | Current SharedPreferences token usage | Secure-storage migration and account-scoped cache/outbox isolation |

Avoid a broad widget rewrite. Keep navigation placement unchanged. Introduce typed repositories and view models incrementally behind existing screens; provide loading, empty, offline, retry, permission-denied and access-revoked states. Cache only data the user was authorized to see, with owner ID, object ID, schema version and expiry metadata.

## 10. Dependency-aware work packages

### Package M0 — Identity and session gate
- Complete PHP-first session hardening, secure token storage, current-session validation and revocation behavior.
- Resolve account identity and authorization middleware for every route.
- Acceptance: revoked/expired/wrong-account credentials cannot access any private conversation, group, notification or media endpoint.

### Package M1 — Messaging correctness
- Add cursor history, stable idempotency, durable outbox and explicit message state semantics.
- Enforce block, membership and account restrictions on create/send/read.
- Acceptance: retry/restart/account-switch scenarios do not duplicate or cross-send messages; authorization failures are terminal and visible.

### Package M2 — Groups and channel core
- Implement server-authoritative objects, membership transitions, invitations, roles and capability checks.
- Replace preview-only cards only when endpoints and moderation gates exist.
- Acceptance: non-members cannot enumerate or read private objects; removed members lose access immediately; owner transfer cannot leave an ownerless active object.

### Package M3 — Media authorization
- Resolve PHP/Supabase identity bridge or choose an alternative authorized media service.
- Add upload intent, size/type validation, private object access, signed retrieval and cleanup.
- Acceptance: guessed object paths and expired/foreign sessions cannot retrieve private media; offline upload retries remain account-bound.

### Package M4 — Notification center and push
- Implement event/outbox worker, preferences, device token lifecycle and durable inbox.
- Acceptance: duplicate worker retries create no duplicate inbox item; block/mute/leave/permission preferences are rechecked at send time; logout revokes device binding.

### Package M5 — Realtime and presence
- Approve transport and credentials, implement reconnect/catch-up and ephemeral presence.
- Acceptance: missed events recover from cursor; duplicate/out-of-order events are harmless; hidden presence and blocks are respected across every surface.

### Package M6 — Operational readiness
- Configure protected secrets, monitoring, queue lag/dead-letter alerts, retention, backup/restore and incident runbooks.
- Acceptance: provider outage, worker crash, token rotation, database restore and session compromise have documented and evidenced recovery procedures.

## 11. Cross-package acceptance matrix

| Scenario | Required outcome |
|---|---|
| User A blocks user B | No unauthorized discovery, direct conversation, message, presence or notification leakage |
| Member removed from private group | Subsequent API, realtime and deep-link access denied |
| Device offline during messages | Outbox remains owner-bound; reconnect syncs by cursor without duplicates |
| Push provider accepts event | UI does not claim message was read |
| OS notifications denied | In-app inbox remains usable; app does not claim push is enabled |
| User mutes a channel | Push fan-out is suppressed according to preference; membership remains unchanged |
| Account switches on shared phone | No previous-account cache, pending send, notification or realtime subscription leaks into new account |
| PHP token presented to Supabase | Rejected unless an explicit reviewed bridge validates and exchanges it |
| Realtime disconnects | Cursor catch-up restores authoritative state |
| Moderation hides content | Hidden content is excluded from list, search, push preview, realtime payload and deep link |
| Provider token rotates | Old token is retired; registration remains bound to the authenticated installation/account |
| Replayed mutation | Same idempotency key/payload returns stable outcome; changed payload is rejected |

## 12. Decisions requiring explicit owner approval

1. Final canonical identity and PHP/Supabase coexistence/cutover policy.
2. Initial realtime transport and its operational owner.
3. Push provider and secret-management/deployment owner.
4. Media storage identity bridge and content-aware access strategy.
5. Exact group shared-space behavior when two members block one another.
6. Read-receipt defaults and per-conversation controls.
7. Presence visibility defaults and “recently active” window.
8. Notification category defaults, quiet-hour exceptions and retention.
9. Message edit/delete and attachment size/type/retention policy.
10. Operational staffing and incident response ownership.

Do not guess these decisions in source code. Record approval and update the relevant domain contracts before implementation.

## 13. Risk register

| Risk | Impact | Required mitigation |
|---|---|---|
| PHP/Supabase token confusion | Private data exposure or broken authorization | Separate token types; reviewed bridge only |
| Client-trusted role/recipient IDs | Privilege escalation or data leakage | Derive actor and capabilities server-side |
| Non-durable outbox | Lost or duplicated sends | Durable owner-bound queue and idempotency |
| Missing block checks in fan-out | Harassment and privacy leakage | Central policy check at send/open time |
| Push payload oversharing | Lock-screen disclosure | Minimal opaque payload and fetch-after-auth |
| Sample UI presented as live | Misleading product behavior | Explicit preview state until server-backed |
| Worker retry without dedupe | Notification storms | Stable dedupe key, bounded lease and dead-letter |
| Presence overcollection | Privacy and battery harm | Ephemeral TTL and user-controlled visibility |
| Provider outage | Delayed messages/alerts | Durable queues, retry and operational alerts |
| Premature activation | Production instability | Phase gates and separately authorized QA/release |

## 14. Implementation and verification restrictions

This blueprint is not authorization to implement. Until the owner explicitly lifts the hold:
- do not change Flutter or PHP source;
- do not change dependencies or platform permissions;
- do not create or alter database tables, policies, grants, triggers, functions, buckets or user data;
- do not configure Auth, SMS, push, realtime, storage, DNS, secrets or production services;
- do not run tests, Flutter analysis, app execution, PHP/Composer commands or QA;
- do not dispatch GitHub Actions or build APK/AAB;
- do not deploy.

When implementation is later authorized, each package must have a reviewed source diff, database migration plan where applicable, threat/privacy review and acceptance evidence. Runtime verification and release build remain a separate explicit gate.

## 15. Related contracts

- `docs/MESSAGING_OFFLINE_MEDIA_AND_MULTI_DEVICE_SYNC_CONTRACT.md`
- `docs/GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_CONTRACT.md`
- `docs/NOTIFICATIONS_DEVICE_REGISTRATION_AND_REALTIME_PRESENCE_CONTRACT.md`
- `docs/REPORTING_BLOCKING_MODERATION_AND_APPEALS_CONTRACT.md`
- `docs/PROFILE_PRIVACY_DISCOVERABILITY_AND_DATA_LIFECYCLE_CONTRACT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/MULTI_DEVICE_SESSION_LIFECYCLE_AND_ACCOUNT_RECOVERY_CONTRACT.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/INFRASTRUCTURE_DEPLOYMENT_OBSERVABILITY_BACKUP_AND_RECOVERY_CONTRACT.md`

---
End of design-only blueprint.
