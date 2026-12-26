# Gapino notification and offline-delivery contract

Status: design-only. No provider, device table, push token, realtime channel, queue worker, or notification endpoint is enabled by this document.

## Goals
- Deliver messages reliably across offline periods and reconnects without duplicate visible messages.
- Keep push notifications privacy-preserving and avoid leaking message content on lock screens or to third-party providers.
- Bind all queued work to the authenticated account and current session.

## Device registration
- Require authenticated registration with platform, app/device instance identifier, push token, token version, created/last-seen timestamps, and revocation state.
- Encrypt provider tokens at rest or store a keyed token representation where lookup permits; never commit provider credentials or tokens to source control.
- Rotate tokens on provider refresh; revoke on logout, account removal, invalid-token response, or explicit device removal.
- Support multiple devices per account and prevent one account from revoking another account's registrations.
- Keep notification preferences explicit and independently configurable by category.

## Event and notification pipeline
1. Persist a domain event in the same database transaction as the authoritative message or state change (transactional outbox pattern).
2. Worker claims events with bounded leases, retries transient failures with exponential backoff and jitter, and moves poison events to a reviewable dead-letter state.
3. Deduplicate by stable event ID and recipient/device key; provider success alone is not proof that the client displayed the event.
4. Push payload contains only opaque event/conversation identifiers, event type, and minimal generic text. Never include message body, phone number, private profile data, or attachment URL.
5. Client receives a push as a wake-up hint, validates its session, fetches authorized state from the API, and deduplicates using server message IDs.
6. Respect current block, membership, privacy, notification preference, and account status at dispatch and fetch time. A stale queued event must not bypass a newly applied block.

## Realtime delivery
- Realtime is an optimization, not the source of truth. Persist messages first; clients recover by cursor-based API fetch after reconnect.
- Use server message IDs and client idempotency IDs for deduplication.
- Define reconnect backoff, heartbeat, token refresh, subscription authorization, event ordering expectations, and bounded catch-up windows.
- Never broadcast private conversation events to a room-wide or unauthenticated channel.
- Do not mark a message delivered/read merely because a socket accepted an event; define separate server-confirmed states if those indicators are introduced.

## Offline outbox
- Preserve the existing account-owner binding and idempotency key behavior.
- Move message bodies out of unencrypted general preferences into an encrypted local store before treating offline persistence as production-grade.
- Define queue expiry, maximum count/bytes, retry policy, user-visible pending/failed states, explicit cancellation, and behavior after logout/account switch.
- On logout, do not transmit queued content under another account. Offer a clear policy for retaining or deleting that account's unsent messages.
- The server must reject sends after membership loss, account suspension, or applicable personal block, even if a message was queued earlier.
- A successful HTTP response must be reconciled with the local queue by the idempotency key; network timeout after server commit must not create a second message.

## Operational requirements
- Secrets live only in managed deployment secret storage.
- Record provider latency, delivery attempts, invalid-token rate, queue age/depth, dead-letter count, and realtime reconnect health without logging message content or tokens.
- Add per-account/device quotas, abuse throttles, consent/preferences, retention rules, and deletion workflows.
- Verify backup/restore and incident response for notification metadata.

## Acceptance criteria
- Reconnect after offline delivery yields one canonical server message per client idempotency key.
- Account switching never sends another account's queued messages.
- A newly blocked or unauthorized recipient cannot retrieve content through stale push/realtime events.
- Push payload inspection reveals no private message content or long-lived credentials.
- Revoked device tokens stop receiving notifications.
- Realtime outage does not lose messages; cursor fetch recovers the authoritative history.
- Load, privacy, security, and failure-injection tests pass in staging before rollout.

## Current release truth
The current app has an owner-scoped local outbox and HTTP send path, but no production push provider or realtime service. The outbox currently uses SharedPreferences; its contents are not a substitute for encrypted production message storage.
