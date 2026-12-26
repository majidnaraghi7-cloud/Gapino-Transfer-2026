# Gapino — Notifications, Device Registration and Realtime Presence Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only. No Flutter/PHP source, database object/data, RLS policy, provider account, device token, Android permission, production setting or deployment is changed.

## 1. Purpose and fixed product boundaries

This contract defines how Gapino should deliver user-visible notifications, register Android devices, synchronize notification preferences, support quiet hours, and provide realtime messaging/presence without confusing local UI preferences with a working push service.

The approved placement of Messaging, YOU & ME and related destinations is preserved. This document does not rearrange navigation.

The current settings switch is a local SharedPreferences preference. The inspected API has no device-token registration, push-preference, notification inbox, delivery receipt, realtime or presence endpoint. No push provider or deployed realtime service is established by repository evidence. Therefore, current notification controls must continue to be described as local preferences until a complete provider-backed service is implemented and verified.

## 2. Current source findings

Read-only review of `docs/SETTINGS_NOTIFICATIONS_AND_AD_DRAFTS_REVIEW.md`, `docs/MESSAGING_OFFLINE_MEDIA_AND_MULTI_DEVICE_SYNC_CONTRACT.md`, `lib/main.dart`, `lib/api_service.dart`, `backend/public/index.php` and the inventory establishes:

- `gapino_notifications` is stored locally and defaults to true when absent. It is not evidence of OS permission or server-side push consent.
- Sound and motion settings are device-local. The motion preference controls in-app motion; neither setting configures remote notification delivery.
- The settings UI explains that online notification services are not connected.
- The reviewed API exposes no device registration, push-token, notification-preference, notification inbox, delivery/read receipt, typing or presence route.
- Messaging currently has text-message endpoints and local outbox/cache behavior, but no production realtime transport or push integration was established.
- No provider account, credentials, webhook, delivery telemetry, or deployment evidence is present in the reviewed repository.

These findings describe repository source only; they do not establish the state of an external or separately deployed system.

## 3. Notification event taxonomy

Use stable server-defined event types. The initial catalog should include:

### Messaging
- `direct_message`
- `group_message`
- `message_mention`
- `message_reply`
- `message_delivery_update` (only if product-approved and useful; avoid noisy notifications)

### Social and community
- `follow_request`
- `follow_accepted`
- `group_invitation`
- `group_join_request`
- `group_membership_update`
- `channel_publication`
- `community_post`
- `page_post`
- `comment_or_reply`
- `mention`

### Account and safety
- `security_session_event`
- `account_recovery_update`
- `moderation_action`
- `appeal_update`
- `support_case_update`

### Product and rewards
- `gold_transaction_receipt`
- `reward_available`
- `purchase_status`

Only activate categories that have a real authoritative backend event and a documented user benefit. Do not emit placeholder notifications for sample users, local stories, simulated game opponents or local-only rewards.

Every event needs a stable event ID, event type, recipient subject, source object reference, server timestamp, privacy classification, deduplication key, delivery policy and optional safe deep-link reference. Never put a bearer token, invitation secret, OTP, full private message body or sensitive personal data into the event payload.

## 4. Consent and preference layers

These are separate controls and must not be collapsed into one boolean:

1. **Android OS permission:** whether Android currently allows the app to post notifications. The OS remains authoritative; app preferences cannot override a denial.
2. **App-wide notification setting:** an explicit user choice to pause/resume eligible app notifications on this device or, if clearly described, across the account.
3. **Category preference:** whether a user wants messages, social events, channels, safety events, rewards and other supported categories.
4. **Per-object preference:** mute a conversation, group, channel, community or page; optionally mute until a chosen time.
5. **Quiet hours:** time window and timezone behavior. Safety-critical account/security events may require a separately disclosed exception policy.
6. **Sound and vibration:** device-local presentation settings, subject to Android channel and OS settings.
7. **Lock-screen privacy:** whether to show full content, sender only, or a generic “new notification” message.

Rules:
- Do not interpret the existing default-true local setting as push consent.
- Before requesting Android permission, explain the benefit in context and ask only when a feature that uses notifications is being enabled.
- If OS permission is denied, show a truthful disabled/limited state and provide a system-settings path; do not repeatedly prompt.
- If a category is disabled, suppress its push and in-app alert according to the chosen policy, but retain safety/account records in the authenticated notification center where required.
- A device-local sound or motion setting must not silently overwrite account-wide settings.
- Store account preferences server-side only after explicit user action and successful authenticated save. Clearly distinguish unsaved/local changes from server-confirmed preferences.
- On account switch, load the new account's server preferences and keep device-specific OS permission separate.

## 5. Android notification channels and presentation

Create stable Android notification channels by meaningful category, for example:
- Messages
- Groups and channels
- Social activity
- Account and security
- Rewards and purchases

Channel IDs are persistent compatibility identifiers; do not rename them casually after release. Users may independently change channel importance/sound in Android settings, so app UI must not claim to override those settings.

For each notification:
- use a stable event ID/tag for update or deduplication;
- choose a safe icon and concise title;
- honor lock-screen privacy;
- avoid flashing/high-priority behavior for ordinary social activity;
- use high priority only for genuinely time-sensitive, user-expected events;
- avoid waking the device or creating notification storms for every event in a busy room;
- ensure TalkBack labels and RTL/Persian text layout remain meaningful;
- deep links must re-check authentication, current object membership, block state and content visibility before opening.

Android version-specific runtime permission and notification-channel behavior must be implemented using the supported SDK/plugin versions chosen at implementation time. This contract does not prescribe a package version or claim the app currently requests permission.

## 6. Device registration and token lifecycle

A device registration represents one app installation on one device and one authenticated account binding. It is not a user identity and must not be used as a fingerprint.

Proposed record fields:
- opaque device-registration ID;
- authenticated subject ID;
- provider and platform;
- provider token stored encrypted or otherwise protected server-side;
- token fingerprint/hash for lookup and rotation comparison where appropriate;
- app version and platform version (coarse operational metadata only);
- created, last-seen, token-updated and revoked timestamps;
- notification permission status as last observed by the app, explicitly marked as a client-reported snapshot;
- registration state and revocation reason.

Lifecycle:
1. Obtain OS permission when appropriate and register only after explicit app/category consent.
2. Obtain the provider token through the selected supported SDK; never generate a fake token.
3. Send the token over HTTPS to an authenticated API. Derive the account subject from the validated session, not from a client-supplied user ID.
4. Upsert idempotently for the same installation/provider token and account; rotate changed tokens.
5. Handle provider token-refresh callbacks and re-register safely.
6. On logout, revoke the account-device binding and remove local registration metadata. A device shared by accounts must not retain the prior account's association.
7. On account deletion, remove or irreversibly de-identify all device registrations and provider tokens according to the approved retention policy.
8. On provider “unregistered/invalid token” responses, mark the token invalid and stop retrying it.
9. Provide an account security view of active devices only if device/session inventory is implemented; do not expose raw provider tokens or stable hardware identifiers.

A push provider may require credentials or service configuration. Such secrets belong in a protected server-side secret store, never in Flutter, GitHub source, a mobile asset, or a client environment variable.

## 7. Notification generation, fan-out and delivery

The application database is the source of truth for whether an event exists and who is eligible to receive it. Provider acceptance is not proof that a person saw the notification.

Recommended flow:
1. Commit the business event and an outbox event atomically in the same database transaction.
2. A background worker claims pending outbox records with bounded leases and retry policy.
3. Re-evaluate recipient eligibility, account status, block rules, membership, object visibility, category preference, per-object mute and quiet hours immediately before fan-out.
4. Resolve active device registrations and submit minimal payloads to the selected provider.
5. Record provider response, attempt count, next retry, terminal error and provider message ID without storing unnecessary payload content.
6. Mark invalid tokens revoked; retry transient failures with exponential backoff and jitter; dead-letter repeated permanent failures for operator review.
7. Deduplicate by stable event/recipient/device key so retries do not create repeated notifications.
8. Keep an in-app notification record independently of push delivery where the product requires an inbox/history.

Do not send a push before the underlying message/post/membership change is committed. Do not lose a notification if the worker crashes between database commit and provider call. Do not keep a database transaction open while making provider network calls.

Provider delivery states should be distinct:
- queued;
- eligible;
- submitted;
- provider_accepted;
- provider_rejected;
- retry_scheduled;
- invalid_token;
- expired;
- suppressed_by_preference;
- suppressed_by_privacy;
- permanently_failed.

Avoid calling provider_accepted “delivered” or “read”. Mobile operating systems and push providers cannot prove that a person read a notification.

## 8. Privacy, blocks and authorization at send time

Before notification fan-out and again before opening its deep link:
- verify the recipient account is active and not platform-restricted;
- verify current conversation/group/channel/page membership and visibility;
- apply bilateral block policy and group-specific shared-space behavior;
- ensure the recipient has not left, been removed or suspended;
- honor object mute, category opt-out, quiet hours and account/device settings;
- ensure the event is not stale, deleted, hidden or under restricted moderation review.

Do not reveal:
- private group or channel names to non-members;
- private sender identity or message content on a lock screen against the recipient's privacy choice;
- reporter identity, moderator-only notes or appeal evidence;
- private profile phone number, contact data or internal account flags;
- an object's existence where even its existence is private.

Use opaque IDs in payloads. The app must fetch authorized details after opening a deep link. A deep link or notification payload is never an access token.

## 9. In-app notification center

If a notification center is introduced, it should be server-backed and account-scoped, with:
- cursor-paginated listing;
- unread/read state;
- mark-one-read and mark-all-read operations;
- deletion/archive behavior with defined retention;
- category filters;
- stable event IDs and idempotent state changes;
- unread counts derived from authoritative records or a safely maintained aggregate;
- device sync across the user's authenticated sessions.

A push-only architecture is insufficient for durable notification history. The app should still show notifications received while another device was active, subject to retention and privacy policy. Do not use a local counter as authoritative account unread count.

## 10. Realtime messaging and presence architecture

Push and realtime transport solve different problems:
- **Realtime transport** updates an active app session quickly (new message, membership change, typing, presence).
- **Push** alerts an inactive/backgrounded device.
- **History synchronization** recovers events missed while offline or disconnected.

Do not treat push delivery as the message store or realtime socket as durable history.

### 10.1 Transport choice

Before implementation, select and document one supported transport strategy:
- provider-managed realtime service compatible with the chosen canonical identity and authorization model; or
- authenticated WebSocket/SSE service operated by the backend; or
- bounded polling as an interim strategy with cursor-based synchronization and explicit battery/network limits.

The current PHP JWT is not a Supabase Auth token. Do not connect a PHP bearer token directly to Supabase Realtime or private Storage unless a separately reviewed identity bridge issues and validates the correct provider credential. Do not place Supabase service-role keys in the Android app.

For any WebSocket/SSE transport:
- authenticate at connection establishment using a short-lived, narrowly scoped credential or a documented secure handshake;
- bind connection identity to the server-validated subject;
- re-check membership, blocks, account restrictions and session revocation on subscription and sensitive events;
- limit concurrent connections, subscriptions, payload size and idle lifetime;
- close or reauthorize connections on logout, token revocation, account switch or membership removal;
- never put long-lived bearer tokens in query strings or URLs;
- enforce TLS and redact credentials from logs.

### 10.2 Event model and ordering

Realtime events should include:
- stable event ID;
- event type and schema version;
- canonical server timestamp;
- conversation/object ID;
- actor subject where visible to the recipient;
- entity ID and revision/version;
- minimal payload or a signal to fetch the authorized entity.

Clients must treat events as hints to synchronize authoritative records. Use cursor checkpoints and deterministic ordering; do not rely on device clocks. Duplicate and out-of-order events are expected and must be harmless.

### 10.3 Presence

Presence is ephemeral, approximate and privacy-sensitive. It must never be treated as proof that a person is actively reading or available.

Recommended states:
- online (recent authenticated heartbeat);
- recently_active (bounded last-seen window);
- offline;
- hidden (user opted out, subject to product policy).

Requirements:
- presence visibility is an explicit profile/privacy preference;
- default behavior should be conservative and clearly disclosed;
- presence updates must not expose exact location, device identity or activity details;
- heartbeat cadence and expiry must balance freshness, battery and server load;
- background restrictions, force-stop, network loss and device sleep can produce stale state; label presence as approximate;
- users must be able to hide their own presence, and the same rule must apply across search, profiles, conversation lists and group member views;
- block and private-account rules override presence visibility;
- no typing/presence signal may grant message, profile or group access.

Do not use aggressive continuous GPS, background polling or battery-intensive loops for presence. A bounded heartbeat tied to an active authenticated session is preferred; use platform lifecycle/network signals and allow the server TTL to expire stale presence.

### 10.4 Typing and read receipts

Typing indicators are transient, rate-limited and automatically expire. They should be sent only while a conversation is active and visible; do not persist every keystroke.

Read receipts are optional and privacy-controlled. Define whether read state is per conversation or per message, when a read action is emitted, and whether a user may disable sending receipts. Do not infer “read” from push receipt, socket delivery or opening a notification shade. Apply participant and block checks before returning receipts.

## 11. Offline, multi-device and account switching

- Persist the last synchronized server cursor per account and stream.
- On reconnect, authenticate and fetch missed history before presenting the realtime stream as current.
- Subscribe after obtaining a valid session; do not use cached presence or push payloads to authorize access.
- Reconcile missed notifications/events using stable IDs and server cursors.
- Keep local drafts, message outbox, notification cache and unread state account-scoped.
- A pending event for account A must never be sent or displayed as account B after a device switch.
- On logout, stop subscriptions, clear in-memory presence, unregister/revoke the device binding and isolate or clear private cached records according to the session/cache contract.
- Handle reconnect loops with capped exponential backoff and jitter; pause or reduce background work under constrained battery/network conditions.
- Use server timestamps for event order and explicit local “pending/syncing” labels when offline.

## 12. Proposed data model and API surface (design only)

Conceptual tables/records may include:
- `device_registrations`: registration_id, subject_id, provider, platform, protected_token, token_fingerprint, app_version, permission_snapshot, created_at, last_seen_at, token_updated_at, revoked_at, state.
- `notification_preferences`: subject_id, category, enabled, updated_at, source/consent timestamp.
- `object_notification_preferences`: subject_id, object_id, category, muted_until, updated_at.
- `notification_events`: event_id, recipient_subject, event_type, source_type, source_id, privacy_class, created_at, read_at, archived_at, dedupe_key.
- `notification_outbox`: outbox_id, event_id, state, attempt_count, next_attempt_at, lease_until, provider_message_id, last_error_code, created_at, updated_at.
- `realtime_connections` or ephemeral provider presence: opaque connection, subject, last_heartbeat, expiry; avoid durable device fingerprints.

Illustrative PHP-first routes (not implemented):
- `POST /v1/devices/push-registration` — register or rotate the current authenticated device token.
- `DELETE /v1/devices/push-registration/{id}` — revoke only the current account's binding.
- `GET /v1/notification-preferences` and `PUT /v1/notification-preferences` — retrieve/update explicit account preferences.
- `GET /v1/notifications` — cursor-paginated inbox.
- `POST /v1/notifications/{id}/read` and `POST /v1/notifications/read-all` — idempotent read state.
- `DELETE /v1/notifications/{id}` — archive/delete under retention policy.
- `POST /v1/realtime/session` — issue a short-lived realtime credential only if the selected transport requires it.
- Realtime subscriptions for conversation/group events and presence, with server-enforced topic authorization.

All routes must derive the subject from the validated session, use stable error envelopes, validate bounded payloads, apply rate limits and be idempotent where retries are expected. These names and data shapes are proposals only. Do not create migrations or endpoints based on this document without separate approval.

## 13. Operational controls and observability

Before production activation define:
- provider ownership, project/app identity, credentials and rotation;
- data processing, retention, regional routing and privacy review;
- queue worker ownership, retries, dead-letter handling and alert thresholds;
- metrics for queued, accepted, rejected, invalid-token, suppressed, delayed and failed events;
- realtime connection counts, reconnect rate, authorization failures, stale presence and message lag;
- redacted logs and correlation IDs without tokens, OTPs, message bodies or full provider payloads;
- incident procedures for provider outage, credential compromise, notification storm and stale device registrations;
- backup/recovery for durable notification history and outbox records.

Do not claim an external provider, webhook, worker, monitoring system or realtime service is active until configuration and end-to-end evidence are supplied.

## 14. Acceptance criteria for future implementation

1. Local preference, Android permission, category consent and server preference are represented separately.
2. No push is sent without a valid account/device registration and explicit applicable consent.
3. Token registration, rotation, logout, account switch and account deletion have defined, server-enforced lifecycle.
4. Events are generated from committed server-side actions through a durable, idempotent outbox.
5. Provider acceptance is not mislabeled as delivery or read.
6. Privacy, block, membership, moderation and mute rules are checked at fan-out and deep-link resolution.
7. Notification payloads contain no secrets or unnecessary private content.
8. In-app notification history is durable, paginated and account-scoped if offered.
9. Realtime reconnect resumes from a server cursor and handles duplicates/out-of-order events safely.
10. Presence is approximate, opt-out capable, TTL-based and does not reveal sensitive activity.
11. Typing and read receipts follow explicit per-user privacy controls.
12. Android channels, permission prompts, RTL, accessibility, lock-screen privacy and battery behavior are reviewed.
13. Provider outages and invalid tokens do not block message persistence or durable history.
14. Tests, app execution, integration checks and builds are performed only after the owner explicitly lifts the current hold.

## 15. Implementation sequence and dependencies

1. Close identity/session and deployment gates (Package A); confirm canonical PHP identity, server session revocation, HTTPS, secrets and operational owner.
2. Approve privacy defaults, presence visibility, read-receipt policy, lock-screen disclosure and category consent.
3. Select the push provider and realtime transport based on verified deployment, region, cost, SDK compatibility and identity integration.
4. Define device registration and server-side notification preference contracts.
5. Implement durable event/outbox processing and notification history.
6. Integrate Android runtime permission and stable notification channels.
7. Implement realtime message events and cursor-based catch-up; keep durable message history authoritative.
8. Add presence and typing only after transport authorization, lifecycle and battery behavior are ready.
9. Add observability, provider failure handling, token cleanup and incident playbooks.
10. Run authorized tests/device/build verification only after the current hold is explicitly lifted.

## 16. Explicit non-actions and status

- No Flutter/PHP source code, dependency, API route or workflow was changed.
- No database schema, migration, table, index, RLS policy, grant, trigger, function or production data was changed.
- No push provider, Firebase project, credential, webhook, notification token, Android permission or deployment setting was configured.
- No realtime service, WebSocket, worker, queue, presence service or notification center was implemented.
- No tests, app execution, Flutter analysis, PHP/Composer command, workflow dispatch or APK/AAB build was run.
- The approved Messaging and YOU & ME placements remain unchanged.
- The main branch remains outside this work.

This is a design contract only; it is not evidence that push notifications, realtime messaging or online presence currently work.
