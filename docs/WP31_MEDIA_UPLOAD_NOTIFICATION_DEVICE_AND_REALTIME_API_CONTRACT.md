# Gapino — WP-31 Media, Upload, Notifications, Device and Realtime API Contract

## 1. Boundary

Reconciles WP-07, WP-16, WP-22, WP-27 and WP-26. Current source does not establish a production media, push, realtime or call provider. Existing text-only messaging must not be described as supporting attachments. This document is design-only.

## 2. Media lifecycle

Proposed states: requested → upload-authorized → uploading → quarantined → scanning/review → available or rejected → expired/revoked/deleted. Private by default. A successful byte upload does not imply publication or access authorization.

Required controls:
- Authenticated, resource-scoped upload intent.
- Size, type and content validation; server-side inspection.
- Quarantine before availability; malware and policy review.
- Short-lived, audience-scoped download grants.
- Revocation, retention, takedown and deletion.
- No permanent public object URLs for private content.
- Audit of privileged access and moderation evidence.

## 3. Proposed API surface

Not existing-endpoint claims:
- `POST /v1/media/upload-intents`
- `POST /v1/media/{id}/complete`
- `GET /v1/media/{id}`
- `POST /v1/media/{id}/revoke`
- `POST /v1/devices`, `PATCH /v1/devices/{id}`, `DELETE /v1/devices/{id}`
- `GET /v1/notifications`, `PATCH /v1/notifications/preferences`
- `POST /v1/notifications/{id}/read`
- Realtime credential issuance endpoint only after provider selection and short-lived scoped authorization.

All use WP-27 envelopes, idempotency and authorization.

## 4. Notification state separation

Keep four separate facts:
1. User's in-app preference.
2. Android OS notification permission.
3. Server-side consent and registered installation.
4. Provider delivery/acknowledgement state.

A local boolean is not OS permission, push consent or proof of delivery. Register devices only after consent. Token rotation updates the installation; logout/account switch revokes or detaches account association without assuming the physical installation is deleted.

## 5. Event and inbox architecture

Create notification events from authorized domain transactions through a durable outbox. Fan-out must be deduplicated and retryable. In-app inbox is canonical user-visible history; push is a best-effort alert, not the record of truth. Deep links re-check current authorization when opened.

## 6. Realtime, presence and calls

Realtime events accelerate updates but do not replace durable history/cursors. Credentials are short-lived and scoped to user, device, room and permitted actions. Presence must be privacy-controlled and minimized. Typing/read indicators are optional and require explicit semantics. Voice/video calls need a separate provider, invitation/accept/join/end state machine, abuse controls and emergency disconnect.

## 7. Offline and account switching

Persist notification read state safely; reconcile on reconnect. Fence subscriptions and callbacks by account/session generation. Clear account-scoped realtime channels on logout. Never route a deep link into private content before server authorization. Expired media grants must be renewed through authenticated policy checks.

## 8. Provider and operations gates

No SDK or provider selection until WP-26 owner, cost, region, retention, data-processing, incident and exit requirements are resolved. Provider callbacks must be authenticated. Include quotas, backpressure, retry/dead-letter handling, observability and kill switches.

## 9. Flutter delivery order

1. Device/OS permission explanation and consent UX.
2. Device registry repository.
3. Notification preferences and inbox.
4. Durable server event delivery.
5. Media intent/quarantine/grant integration.
6. Realtime updates and reconnect recovery.
7. Optional calls after independent provider and safety review.

## 10. Acceptance evidence — future only

Verify private media cannot be fetched without grant, expired/revoked grant denial, quarantine blocking, device token rotation/revocation, consent withdrawal, duplicate event suppression, deep-link authorization, account-switch cleanup, cursor recovery and provider outage behavior. No tests are run here.

## 11. Explicit non-actions

No media uploaded, push token registered, notification sent, realtime connection opened, call initiated, provider selected, source/schema modified, test/build/deploy performed.