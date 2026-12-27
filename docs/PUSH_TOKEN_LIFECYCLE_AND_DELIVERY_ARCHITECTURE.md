# Gapino — Push Token Lifecycle and Delivery Architecture

Date: 2026-12-27
Status: architecture specification only; no provider or deployment configured.

## 1. Scope boundary

The current notification page reads notification records and uses Supabase Realtime. This is in-app delivery behavior, not proof of Android/iOS operating-system push delivery. The local notification preference is not a device-token registration record and must not be presented as such.

## 2. Data ownership model

A future design should use a server-owned installation/device registration record with at least:
- opaque installation identifier generated for the app installation (not an advertising ID);
- authenticated user_id derived from the verified session, never accepted as client authority;
- provider and platform (FCM/Android, APNs/iOS, or an explicitly supported provider);
- token stored with restricted access and never exposed in ordinary profile or admin responses;
- created, last-seen, updated, revoked timestamps and token status;
- app version and platform metadata only where operationally necessary.

A single user may have multiple active installations. A token must not be assumed to identify a person or be globally reusable across accounts.

## 3. Registration and lifecycle

1. Client obtains a provider token through the platform SDK only after notification permission and platform requirements are satisfied.
2. Client submits the token over the authenticated channel to a narrowly scoped server endpoint/RPC.
3. Server derives the user UUID from the verified JWT, validates token/platform shape and binds it to the current installation.
4. Re-registering the same token is idempotent; token rotation updates the installation record without creating duplicate active rows.
5. On logout or account switch, client requests revocation of the installation's association with the old user. Server authorization must ensure the caller can revoke only its own installation binding.
6. Invalid/unregistered provider responses mark the token invalid and stop retries until a fresh token is registered.
7. Multiple accounts on one device must never inherit each other's token association or notification history.

## 4. Event-to-delivery architecture

- Business events create an outbox row transactionally with the underlying state change where feasible.
- A server worker claims outbox rows with bounded leases and retries; client code never holds provider credentials.
- Delivery attempts have stable event IDs, installation IDs, provider response classification, attempt count, next-attempt time and terminal state.
- Deduplicate by (event_id, installation_id, channel) and make worker retries safe.
- Realtime and push may both deliver the same logical event; client UI deduplicates by notification/event ID.
- Push is a hint, not the source of truth. On open, fetch authorized notification content from the server.
- Avoid sensitive message bodies, contact details, private group names or moderation evidence in lock-screen payloads. Prefer a generic notification plus an opaque authorized lookup identifier.

## 5. Security and privacy controls

- Store provider credentials only in server-side secret management.
- Restrict token read access; do not expose raw tokens to moderators or ordinary clients.
- Validate installation ownership and current auth identity for register, refresh and revoke.
- Apply per-user and per-installation rate limits, payload size limits and abuse monitoring.
- Define consent, permission revocation, retention, account deletion and data export behavior.
- Treat provider tokens as sensitive identifiers; never log full token values.
- Keep message authorization and block rules authoritative on the server. Push must not bypass recipient eligibility.

## 6. Operational behavior

- Retry transient provider errors with bounded exponential backoff and jitter.
- Stop retrying permanent invalid-token errors and mark the token invalid.
- Quarantine malformed or repeatedly failing events for operator review.
- Monitor queue age, delivery latency, invalid-token rate, retry exhaustion, duplicate suppression and provider availability.
- Provide a kill switch by provider/channel without disabling in-app notifications.
- Test account switch, logout, token rotation, multiple devices, duplicate events, provider outage, revoked permission and account deletion in an approved staging environment.

## 7. Non-actions and acceptance gates

No FCM/APNs token was registered, no provider secret was requested or stored, no edge function/worker was deployed, and no database schema or policy was changed. Implementation requires an approved schema/API design, provider choice, secret-management plan, staging setup, privacy review and explicit authorization for backend changes.
