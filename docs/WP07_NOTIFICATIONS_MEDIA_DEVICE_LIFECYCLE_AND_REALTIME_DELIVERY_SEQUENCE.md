# Gapino — WP-07 Notifications, Media, Device Lifecycle and Realtime Delivery Sequence

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only. No provider, device, media object, database, source or production service is activated or changed.

## 1. Purpose and fixed boundaries

This plan turns the existing notification/device/presence contract, media review, offline outbox review and integration blueprints into an ordered delivery sequence.

The owner's hold remains active: no tests, Flutter analysis, app execution, PHP/Composer commands, SQL, database migrations, provider setup, device-token registration, workflow dispatch, APK/AAB build, deployment or store submission.

Preserve the approved Messaging and YOU & ME destinations and their current navigation positions. This work connects services to existing product surfaces; it does not move, remove or rename them.

## 2. Current repository evidence

The existing contracts and static reviews establish the following source-level limits:

- `gapino_notifications` is a local SharedPreferences preference, defaulting to true when absent. It is not Android OS permission or server push consent.
- Settings text indicates online notification services are not connected.
- Inspected API routes do not establish device-token registration, push preferences, notification inbox, delivery/read receipts, typing, realtime or presence.
- No push provider account, credentials, webhook, delivery telemetry or deployed realtime service is evidenced.
- The active message flow has local cache/outbox behavior and text messaging foundations; the app shell and separate ApiService integration remain incomplete.
- Media attachment sending is rejected in the inspected PHP route; no complete authenticated media upload/download grant lifecycle is established.
- The PHP JWT is not a Supabase Auth token. It must not be used as a Supabase Realtime or private Storage credential.
- Group/channel membership and moderation authorization are prerequisites for private notifications and media.
- Local caches and pending events must be isolated by account; account switching and session revocation must stop old subscriptions and queued work.

These are repository findings, not claims about any external provider or separately deployed service.

## 3. Entry gates

### G0 — Identity, session and account isolation
- WP-00/WP-01 identity authority and verified-session boundaries accepted.
- Secure credential storage, remote session validation and revocation behavior accepted.
- Account-generation guards prevent stale requests, queued writes and cached private data crossing account switches.
- PHP and Supabase credentials remain distinct.

### G1 — Messaging and social authorization
- WP-02 message/conversation authorization, idempotency and offline outbox contract accepted.
- WP-03 profile/privacy/block and discovery rules accepted.
- WP-04 group/channel membership, roles, visibility and moderation gates accepted.
- Private content authorization is rechecked at event delivery and deep-link open time.

### G2 — Media and data governance
- Canonical metadata owner and object-storage provider selected.
- Private/public media policy, retention, deletion, moderation and access grants approved.
- Upload size/type limits, malware/content scanning, abuse reporting and recovery are defined.
- No public bucket or permanent public URL is assumed safe for private content.

### G3 — Notification and realtime provider readiness
- Provider and transport chosen only after current SDK/platform support and data-processing terms are reviewed.
- Server-side secrets, callback verification, retry/outbox worker and operational telemetry available.
- Android OS permission and app/category/object preferences remain separate.
- Realtime transport has a reviewed PHP identity integration; no PHP-token-to-Supabase shortcut.

## 4. File-by-file delivery sequence (future authorized implementation)

Re-fetch the branch tree and exact files before any future edit. New modules below are proposed targets, not claims that they already exist.

| Order | File / area | Future responsibility | Stop condition |
|---|---|---|---|
| 1 | WP-00 data ownership and WP-01 session contracts | Assign one owner for device registrations, notification preferences, media metadata and realtime authorization | Stop if identity/owner unresolved |
| 2 | `backend/public/index.php` and shared middleware | Authenticated routes, server-derived subject, rate limits and stable errors | Depends on WP-01 |
| 3 | PHP device-registration service (new after tree review) | Register/rotate/revoke installation token bound to current account | No provider or consent = no registration |
| 4 | PHP notification-preference/inbox service (new) | Category/object mute, quiet hours, inbox/read state | No local boolean treated as remote consent |
| 5 | PHP transactional outbox/worker (new) | Durable event fan-out, leases, deduplication, retries and dead-letter handling | No external call inside DB transaction |
| 6 | PHP media metadata/upload-grant service (new) | Authenticated upload initiation, finalize, read grants, revoke and retention | No storage provider/security review = no upload |
| 7 | `backend/database/schema.sql` plus separate migration proposal | Conceptual device, notification, outbox, media metadata and audit schema | No SQL or migration without explicit authorization |
| 8 | `lib/api_service.dart` | Typed device, preference, inbox and media API methods using one transport | No second client or guessed endpoint |
| 9 | Flutter notification/media repositories and controllers (new after tree review) | OS permission, token lifecycle, inbox, upload/download state and cache isolation | No provider SDK chosen without approval |
| 10 | Existing settings, messaging and social surfaces | Honest permission, offline, upload, notification and presence states | Preserve Messaging and YOU & ME positions |
| 11 | Realtime gateway/adapter (new, transport-dependent) | Short-lived scoped connection auth, subscriptions, cursor sync and revocation | No PHP/Supabase credential confusion |
| 12 | Operations and release evidence | Provider health, invalid tokens, failed jobs, media abuse and retention evidence | No release gate passed without evidence |

## 5. Notification preference and permission model

Keep independent:
1. Android OS notification permission (OS authoritative).
2. App-wide device or account preference, with scope clearly disclosed.
3. Event-category preference (messages, groups/channels, social, security, support, rewards).
4. Per-conversation/object mute and optional mute expiry.
5. Quiet hours and timezone semantics.
6. Device-local sound/vibration.
7. Lock-screen privacy level.

Rules:
- Existing default-true SharedPreferences setting is not push consent.
- Explain the benefit before requesting Android permission, in context of an enabled feature.
- If permission is denied, show a truthful limited state; do not repeatedly prompt.
- Do not let device-local sound/motion preferences overwrite account-level settings.
- Only server-confirmed saves are shown as synchronized.
- On account switch, load the new account's preferences; keep OS permission device-scoped.
- Security-critical notifications require a separately disclosed policy; do not silently override user settings.

Stable Android notification channel IDs should be chosen and versioned before release. Android channel settings may be changed by the user or OS; app UI must not claim to override them.

## 6. Device registration and token lifecycle

A registration represents one app installation bound to one authenticated account; it is not an identity or fingerprint.

Proposed fields: opaque registration ID, canonical subject, provider/platform, protected provider token, token fingerprint for rotation lookup, coarse app/platform version, timestamps, state, last observed permission snapshot and revocation reason.

Lifecycle:
1. Request OS permission only when appropriate and after explaining the feature.
2. Obtain a real provider token from the selected supported SDK; never fabricate one.
3. Submit over HTTPS to an authenticated endpoint; derive subject from verified session.
4. Upsert idempotently and rotate changed tokens.
5. Handle token refresh.
6. On logout, revoke that account-device binding and clear local registration metadata.
7. On account switch, never leave the old account bound to the current installation.
8. On account deletion, remove/de-identify registration according to approved retention policy.
9. Stop retrying provider-invalid tokens and mark them revoked.
10. Never expose raw tokens, hardware IDs or stable device fingerprints to the client or ordinary support staff.

Provider secrets stay server-side, outside Flutter, assets, repository and client configuration.

## 7. Event creation, fan-out and durable delivery

The authoritative business transaction creates a durable notification outbox event in the same transaction. A worker then:
- claims records with bounded leases;
- rechecks recipient account status, membership, block, visibility, category preference, object mute and quiet hours immediately before sending;
- resolves active registrations and sends minimal payloads;
- records provider response, attempt count, retry time, terminal error and provider message ID;
- deduplicates by event/recipient/device;
- retries transient failures with bounded exponential backoff and jitter;
- marks invalid tokens and dead-letters permanent failures for review;
- maintains a separate in-app notification record where inbox history is required.

Do not call a provider while holding a database transaction. Do not send before the underlying message/post/membership event commits. A provider acceptance is not proof of device display, delivery to a human or read.

Suggested states: queued, eligible, submitted, provider_accepted, provider_rejected, retry_scheduled, invalid_token, expired, suppressed_by_preference, suppressed_by_privacy, permanently_failed.

Never include bearer tokens, OTPs, invitation secrets, full private message bodies, phone numbers or sensitive personal data in push payloads. Prefer opaque IDs and fetch authorized content after opening.

## 8. Authorization, privacy and deep links

Before fan-out and again when a deep link opens:
- verify active account and platform restrictions;
- re-evaluate conversation/group/channel/page membership and visibility;
- apply block rules and shared-space policy;
- verify recipient has not left, been removed or suspended;
- honor category/object mute, quiet hours and lock-screen privacy;
- suppress stale, deleted, hidden or moderation-restricted content.

Do not disclose private object existence, names, member lists, sender identity, reporter identity, staff notes or appeal evidence to unauthorized recipients. A notification payload/deep link is never an access token. The app fetches current authorized details after navigation.

## 9. In-app notification center

If enabled, it is a server-backed, account-scoped inbox:
- cursor-paginated event list;
- unread/read state and idempotent mark-one/read-all;
- category filters;
- archive/delete semantics and retention;
- stable event IDs;
- cross-device synchronization;
- unread count from authoritative records or a safely maintained aggregate.

Push alone is not durable history. Do not represent a local counter as an authoritative account unread count.

## 10. Media lifecycle and access model

Media work is separate from messaging text delivery. Proposed lifecycle:

`draft → upload_authorized → uploading → uploaded_quarantined → processing → available/rejected → revoked/deleted_pending_retention`

Required behavior:
- Authenticated upload intent with server-derived owner and object scope.
- Short-lived, narrowly scoped upload grant; size, MIME, extension and content-signature checks.
- Random opaque object keys; never trust a client-supplied path or owner ID.
- Quarantine until scanning/transcoding/moderation checks complete.
- Server-owned metadata: media ID, owner, object scope, MIME, byte size, dimensions/duration, checksum, processing state, moderation state, retention and timestamps.
- Private read via authorized API/proxy or short-lived signed grant, with current membership/block checks.
- Public media is an explicit product decision, not a default bucket setting.
- Remove/revoke access on message deletion, membership removal, block, moderation action or account deletion according to policy.
- Derivatives/thumbnails inherit source privacy and retention.
- Strip unnecessary EXIF/location metadata; do not expose exact location through media.
- Limit file size, duration, dimensions and upload rate; defend against decompression bombs and malformed media.
- Malware/content safety scanning and reporting workflow precede broad availability.
- Avoid logging signed URLs, raw tokens, file contents or sensitive metadata.
- Retention, legal hold, backup expiry and deletion behavior must be documented before launch.

Never embed service-role keys or permanent private-file URLs in Flutter. Never infer authorization from a media ID, message ID, room ID or cached URL.

## 11. Realtime versus push versus history synchronization

These are distinct:
- Realtime updates an active app session.
- Push alerts an inactive/backgrounded device.
- History synchronization recovers missed events after disconnect/offline.

Do not use push as the message store or a socket as durable history.

Before implementation, select one transport:
- a provider-managed realtime service compatible with the canonical identity and authorization; or
- authenticated WebSocket/SSE operated by the backend; or
- bounded cursor polling as a documented interim strategy.

The PHP JWT is not a Supabase Auth token. Do not pass it directly to Supabase Realtime or private Storage. Any identity bridge requires separate design, review and authorization. No Supabase service-role credential belongs in Android.

For WebSocket/SSE:
- authenticate with short-lived scoped credentials or a reviewed secure handshake;
- bind connection to server-validated subject;
- recheck membership, block, restriction and session revocation on subscription and sensitive events;
- limit connections, subscriptions, payloads and idle lifetime;
- close/re-authorize on logout, revocation, account switch or membership removal;
- never put long-lived bearer tokens in URLs/query strings;
- require TLS and redact secrets from logs.

Realtime events are hints to fetch authoritative entities. Use stable event IDs, schema version, server timestamp, object/entity revision and cursor. Duplicates and out-of-order events must be harmless.

## 12. Presence, typing and read receipts

Presence is approximate, ephemeral and privacy-sensitive. Suggested states: online, recently_active, offline, hidden. It must:
- be governed by an explicit privacy preference;
- avoid exact location, device identity and activity details;
- use bounded authenticated heartbeat and server TTL;
- tolerate Android background limits, sleep, force-stop and network loss;
- be consistent across profiles, search, conversation lists and member views;
- yield to block, private-account and account-restriction rules;
- never grant access.

Typing indicators are transient, rate-limited and expire automatically; do not persist keystrokes. Read receipts are optional and privacy-controlled; socket delivery, push acceptance or opening a notification shade is not proof of reading. Define the read event semantics before exposing it.

## 13. Offline, reconnect and account-switch behavior

- Keep per-account, per-stream server cursors.
- On reconnect, authenticate and synchronize missed history before claiming realtime is current.
- Reconcile events by stable IDs and server cursors; tolerate duplicates and ordering gaps.
- Keep outbox, drafts, notification cache, media upload queue and unread state account-scoped.
- Pending work from account A must never be sent or displayed under account B.
- On logout, stop subscriptions, clear in-memory presence and private cache, revoke device binding and stop old-account retries.
- Use capped exponential reconnect backoff with jitter and respect battery/network constraints.
- Local uploads/messages remain visibly pending until server confirmation.
- A timeout is an unknown outcome; reconcile with the same idempotency key before retrying.

## 14. Proposed API surface (not implemented)

Illustrative PHP-first routes, to reconcile with WP-00 endpoint conventions:
- `POST /v1/devices/push-registration` — register/rotate current installation.
- `DELETE /v1/devices/push-registration/{id}` — revoke current account binding.
- `GET/PUT /v1/notification-preferences` — read/update explicit preferences.
- `GET /v1/notifications?cursor=...` — cursor-paginated inbox.
- `POST /v1/notifications/{id}/read`, `POST /v1/notifications/read-all` — idempotent read state.
- `POST /v1/media/upload-intents` — authorize upload.
- `POST /v1/media/{id}/complete` — finalize and queue processing.
- `GET /v1/media/{id}` — authorized metadata/read grant.
- `DELETE /v1/media/{id}` — request revocation/deletion under retention rules.
- Realtime connection authorization endpoint only after transport selection.
- Provider webhooks are separate server-to-server endpoints with signature verification and replay protection.

These routes are proposals, not existing or deployed endpoints. Every route must derive actor from verified session, enforce owner/object capability, validate bounded input, use idempotency for retryable writes, rate-limit abuse and return stable error envelopes.

## 15. Conceptual data model (not executable SQL)

Potential logical entities:
- `device_registrations`;
- `notification_preferences`, `object_notification_preferences`;
- `notification_events`, `notification_outbox`;
- `media_objects`, `media_upload_sessions`, `media_derivatives`, `media_access_grants`;
- `realtime_connection_leases` (ephemeral or provider-managed);
- `delivery_attempts`, `security_audit_events`.

Reconcile exact existing schema, PHP/Supabase ownership, grants/RLS, keys and retention before any DDL. Do not duplicate objects or assume PHP IDs equal Supabase Auth subjects. This is a conceptual model only.

## 16. Required later acceptance evidence (not performed)

After separate explicit authorization:
- OS permission denial and app preference off suppress notifications correctly;
- category/object mute and quiet hours are honored;
- account switch/logout revokes prior device binding and old queued work;
- invalid/rotated tokens are handled without retry storms;
- outbox survives worker crash and deduplicates retries;
- provider acceptance is never labelled read or guaranteed delivered;
- unauthorized/non-member/blocked recipients receive no private event;
- deep links re-check current access and fail closed;
- inbox pagination/read state synchronize across devices;
- private media cannot be read with guessed IDs, expired grants or stale membership;
- uploads reject invalid type/size and remain quarantined until approved processing;
- deletion/revocation applies to originals and derivatives under retention rules;
- PHP credentials cannot authenticate to Supabase Realtime/Storage;
- duplicate/out-of-order realtime events reconcile safely with history cursors;
- presence expires after disconnect and obeys privacy/block rules;
- typing/read receipts remain optional and non-authoritative for access;
- reconnect does not cross account boundaries or lose pending outbox work;
- existing Messaging and YOU & ME navigation placements remain unchanged.

These are criteria only; none is marked passed and no tests have been run.

## 17. Stop/go checklist

- [ ] WP-00/WP-01 identity, session and revocation gates accepted.
- [ ] WP-02 messaging and WP-03 privacy/block rules accepted.
- [ ] WP-04 membership/role/visibility rules accepted.
- [ ] Canonical owner for device, notification and media metadata selected.
- [ ] Storage provider, privacy, scanning, retention and deletion policy approved.
- [ ] Push provider, SDK, consent and server secret handling approved.
- [ ] Realtime transport and PHP identity integration reviewed.
- [ ] Notification event taxonomy and user preference defaults approved.
- [ ] Operations, retry, monitoring and incident procedures approved.
- [ ] Schema/migration plan receives separate explicit authorization.
- [ ] Owner separately authorizes source changes and later verification.

If any item is unresolved, do not activate provider, push, media or realtime features; continue documentation/review only.

## 18. Source documents reconciled

- `docs/NOTIFICATIONS_DEVICE_REGISTRATION_AND_REALTIME_PRESENCE_CONTRACT.md`
- `docs/MEDIA_ATTACHMENTS_AND_GROUPS_STATIC_REVIEW.md`
- `docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md`
- `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/WP02_MESSAGING_IMPLEMENTATION_SEQUENCE_AND_INTEGRATION_GATES.md`
- `docs/WP04_GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_DELIVERY_SEQUENCE.md`

## 19. Explicit non-actions

Documentation-only. No Flutter/PHP source, dependency, Android permission, device registration, provider token, push provider, media object, storage bucket, upload, notification preference, notification, realtime connection, presence record, database schema/data, migration, Auth, RLS, Storage, Realtime, secret, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
