# Gapino — Messaging, Offline Delivery, Media and Multi-Device Sync Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only contract. No messaging source, schema, endpoint, storage object, notification provider or production service is changed by this document.

## 1. Purpose and fixed product boundaries

Define the target behavior for private and room messaging, message lifecycle, offline queueing, multi-device synchronization, attachments, history pagination, notifications, privacy and moderation integration.

**Preserve the approved placement of Messaging, YOU & ME and related destinations.** This contract does not rearrange navigation, remove features or redefine the approved screen hierarchy.

The current repository provides a limited text-message foundation. It must not be described as a complete real-time messenger until server delivery, synchronization, media, notification, privacy and operational requirements are implemented and verified.

## 2. Current repository evidence

Read-only inspection of `lib/api_service.dart`, `backend/public/index.php`, `backend/database/schema.sql` and existing static reviews found:

- PHP exposes authenticated text-message creation at `POST /v1/messages`; exactly one conversation or room destination is required, text is limited to 1,000 characters, and attachment payloads are explicitly rejected.
- Private-message writes and reads check conversation membership. Public-room reads/writes check that the room exists and is public; a full private group membership/role system is not present in the inspected route.
- Message history returns at most the latest 100 rows ordered by `created_at DESC`; there is no cursor pagination contract.
- A partial unique index on `(sender_id, client_message_id)` and server conflict behavior provide a useful retry/idempotency foundation when the same ID is reused with the same destination and body.
- Flutter stores text-only pending messages in a SharedPreferences JSON outbox and message caches in SharedPreferences. The queue is owner-bound, but persistence results are not checked, queue bounds/expiry are absent, and local message content is not encrypted by that mechanism.
- Client message IDs are currently built from a timestamp and queue length rather than a UUID-grade random identifier.
- The client merges server and pending messages, but there is no formal delivery/read state model or stable cursor merge contract.
- No active attachment upload/retrieval path, push-notification integration, delivery/read receipt endpoint, typing/presence service or production real-time transport was established in the inspected files.
- Supabase Storage buckets are private and use Supabase Auth identity; the current PHP bearer token is not a Supabase Auth token. The two trust domains must not be conflated.

These are repository observations, not claims about a deployed service or runtime behavior.

## 3. Conversation and participant authorization

### 3.1 Conversation identity and access

Every private conversation must have a server-owned identifier and participant set. The authenticated account identity is derived from the validated server session, never from a client-supplied sender ID.

Before every read, send, attachment access, receipt update or notification fan-out:
- verify the requester is an active participant;
- verify neither participant is platform-restricted;
- apply block rules in both directions;
- apply any conversation-level restrictions;
- reject stale or revoked sessions;
- prevent access after participant removal or account-state changes according to the approved retention policy.

A conversation ID is not a bearer credential. Knowledge of an ID must not grant access.

### 3.2 Room and future group conversations

The existing public-room route is only a basic text-room primitive. Before private groups/channels are enabled, define:
- room visibility and join/leave/invite lifecycle;
- owner, moderator and member roles;
- who may post, pin, delete, attach media or invite;
- member removal and appeal/audit rules;
- block behavior in shared rooms;
- membership checks for history, media, notifications and search.

Do not treat a public room as equivalent to a private group. Do not expose private-room history through public-room endpoints.

## 4. Message model and lifecycle

A message should have a stable server ID, conversation/room ID, authenticated sender ID, client idempotency ID, server-created timestamp, content type, body or attachment references, edit/deletion metadata where supported, and server state.

Recommended lifecycle states are separate dimensions rather than one overloaded status:

- **Local composition:** draft not yet queued.
- **Queued locally:** durably persisted on the device but not accepted by the server.
- **Submitted:** request sent; outcome may be unknown until response/reconciliation.
- **Accepted:** server committed the message and returned its canonical ID.
- **Delivered to device:** a recipient device acknowledged receipt, if that feature is enabled.
- **Read:** a recipient explicitly generated a read receipt, if enabled and permitted.
- **Failed permanently:** invalid or unauthorized; retry requires correction.
- **Expired/cancelled:** local or server policy ended the pending operation.

Do not display a check mark or the word “delivered” merely because the local queue accepted a message. Distinguish “saved on this device”, “sent to server”, “delivered” and “read” in UI and accessibility labels.

A server acceptance response is the authoritative boundary for a sent message. Delivery and read are separate optional acknowledgements, not synonyms for acceptance.

## 5. Idempotency, ordering and retry behavior

### 5.1 Stable client IDs

Generate a high-entropy UUID (or equivalent collision-resistant identifier) once when a message is first queued. Reuse the exact ID for every retry of that logical message.

The server must:
- enforce uniqueness scoped to authenticated sender;
- return the original canonical message when the same ID and same immutable payload are retried;
- return a conflict for the same ID with a different destination or payload;
- avoid creating duplicate messages after timeout/reconnect;
- document idempotency retention and behavior after account deletion.

Never generate a new ID merely because a request timed out.

### 5.2 Ordering

Use server-assigned timestamps plus a stable tie-breaker (server message ID or monotonic sequence) for deterministic history ordering. Device clocks are untrusted and must not define authoritative order.

The client must merge:
- server-confirmed messages by server ID;
- pending messages by client ID;
- accepted responses by their client ID and canonical server ID.

On reconciliation, replace the pending representation rather than showing both copies. Keep a pending message visible if a response is lost until the client resolves the outcome using the same idempotency key.

### 5.3 Retry classes

Classify outcomes:
- transient network/timeout/5xx: retry with bounded exponential backoff and jitter;
- authentication/session failure: pause queue pending session revalidation or sign-in;
- permission/block/restriction failure: stop retrying and surface a safe actionable status;
- validation failure: mark the item failed and allow later independent messages to proceed;
- idempotency conflict: quarantine the item for explicit resolution; do not mutate its ID or silently resend.

One permanently invalid item must not block every later valid queue item. Bound attempts and preserve an auditable local failure reason without storing secrets.

## 6. Offline-first outbox contract

The outbox is account-scoped and must be durable before the UI reports “saved to send”.

Each record should include:
- immutable account owner ID;
- conversation/room destination and destination kind;
- stable client message ID;
- content type and encrypted local payload reference;
- creation time and expiry;
- independent upload/send state where attachments exist;
- retry metadata and last safe error category.

Requirements:
- verify durable write success; surface failure if the queue cannot be persisted;
- use encrypted local storage/database for private message bodies and attachment metadata;
- enforce per-message size, text length, queue item count, total storage quota and retention;
- never enqueue blank/invalid messages;
- isolate queues by account and device;
- do not flush while session is provisional, expired, revoked or offline-unverified;
- re-check owner and captured session immediately before each network send;
- pause safely on logout/account switch; never transfer queue items to another account;
- after an old worker exits, schedule a new flush for the currently active valid account;
- define explicit user controls for retry, discard and clear local data;
- distinguish drafts from messages already accepted by the server.

A failed local persistence operation must not be shown as an offline-safe send.

## 7. Multi-device synchronization

Every signed-in device must synchronize against the same server-authoritative conversation history.

Target behavior:
- message accepted on one device becomes available to the user's other authorized devices;
- each device has an independent session identity and revocation state;
- a revoked or logged-out device cannot continue fetching history or receiving future notifications;
- local pending messages remain associated with the originating account/device and reconcile by stable client ID;
- read state, reactions, edits and deletion state (if introduced) have explicit cross-device conflict rules;
- account switch never renders another account's cached messages;
- server state wins over stale local cache, subject to explicit local-draft retention.

Do not use shared preferences as a cross-device synchronization mechanism. The server is the source of truth; push is a wake-up signal, not the message database.

## 8. History pagination and synchronization cursor

Replace fixed latest-100-only history with cursor pagination.

Proposed routes (not implemented):
- `GET /v1/conversations/{id}/messages?before={cursor}&limit={n}`
- `GET /v1/rooms/{id}/messages?before={cursor}&limit={n}`
- optional `GET /v1/sync?cursor={opaque_cursor}` for incremental account-scoped synchronization.

Cursor requirements:
- opaque and validated server-side;
- deterministic tie-breaker (timestamp plus ID/sequence);
- bounded page size and maximum lookback;
- authorization and block/restriction checks on every page;
- no client control over sender or owner scope;
- stable behavior when new messages arrive during pagination;
- dedupe by server ID and client ID;
- explicit deleted/edited tombstone semantics so old caches converge.

The API must define whether ordering is oldest-first or newest-first and keep it consistent across pages and client rendering.

## 9. Attachments and media pipeline

Attachments are a separate upload lifecycle, not an arbitrary URL field.

### 9.1 Upload flow

Proposed sequence:
1. Client requests an upload authorization for a specific conversation and intended file metadata.
2. Server validates session, conversation membership, block/restriction state, type, byte limit, quota and rate limit.
3. Server creates a pending upload record and a short-lived, narrowly scoped upload authorization.
4. Client uploads to a private bucket using a verified identity bridge or narrowly scoped server-issued authorization.
5. Server verifies object existence, size, actual content signature/MIME, ownership and malware/safety scanning policy where available.
6. Client submits a message referencing the server-owned attachment ID, not an arbitrary URL.
7. Server binds attachment to exactly one message/conversation and marks it committed.
8. Abandoned uploads expire and are cleaned up under a documented lifecycle.

### 9.2 Retrieval

- Keep chat attachments in private Storage.
- Authorize every read against current conversation membership, blocks, restrictions and message visibility.
- Issue short-lived signed URLs only after authorization; avoid long-lived public links.
- Do not expose service-role keys or trust a client-supplied bucket/object path.
- Revoke future access when membership or permission is revoked; document that previously downloaded copies cannot be remotely erased.

### 9.3 Media limits and safety

Before implementation, approve file type allowlists, per-file and per-message byte limits, image/video dimensions and duration limits, quotas, retention, thumbnail generation, content scanning and abuse-report evidence handling. Reject disguised executable content and mismatched MIME/signature. Keep original filename as untrusted display metadata; never use it as a storage path.

## 10. Delivery and read receipts

Receipts are optional product features and must have privacy settings consistent with the profile/privacy contract.

If enabled:
- define device-level versus account-level delivery;
- define read receipt generation (for example, explicit opening of a conversation) and whether previews count;
- apply user privacy preferences and reciprocal behavior consistently;
- do not expose precise reading time unless the product explicitly needs it;
- prevent one blocked party from learning the other's presence or reading activity;
- make receipt updates idempotent and monotonic;
- do not let the sender forge recipient acknowledgements.

Do not implement “delivered” as merely “push notification sent”. Push-provider acceptance is not proof that a recipient device received or read the message.

## 11. Real-time transport, typing and presence

The current inspected code uses request/response HTTP calls and does not establish a real-time channel.

Choose a transport only after the PHP/Supabase identity boundary and hosting capability are settled. Whether WebSocket, server-sent events or controlled polling is selected, require:
- authenticated connection establishment and periodic authorization;
- session revocation handling;
- per-conversation authorization and block checks;
- bounded connection/message rates;
- reconnect/backoff and cursor-based catch-up;
- no private content broadcast to unauthorized subscribers.

Typing and presence are ephemeral signals, not durable message records. Make them opt-in, coarse, rate-limited and automatically expiring. Do not infer online status solely from an old socket or cached client flag.

## 12. Push notifications

Push is a notification channel, not the source of truth for message delivery.

Proposed device-token lifecycle:
- register token only for an authenticated active device;
- associate it with user, device/session and provider;
- rotate and invalidate tokens safely;
- remove tokens on logout/revocation and handle provider invalid-token responses;
- deduplicate notification events by server event ID;
- never send message bodies by default in lock-screen payloads;
- honor OS permission and in-app category preferences separately;
- suppress or minimize notifications for blocked conversations, muted threads and revoked sessions;
- deep links must re-authorize before opening message content.

Do not claim push notifications are active until a provider, credentials, server fan-out, Android configuration, privacy settings and device delivery have been verified.

## 13. Search, edit, delete, reactions and conversation controls

These are separate features and should not be implied by a basic text send route.

Before adding them, define:
- conversation list, archive, mute, pin and unread-count semantics;
- message edit window, edit history and recipient-visible marker;
- delete-for-self versus delete-for-everyone, tombstone and retention rules;
- reactions and per-user uniqueness;
- search indexing, visibility filtering and deletion propagation;
- attachment download/share controls;
- conversation leave/close and retention behavior.

Every operation must be authenticated, authorized, idempotent where retried and audited when it changes other users' experience. A local hide is not server deletion.

## 14. Blocking, reports and moderation integration

The messaging service must consume the shared block/moderation policy:
- either-direction user block prevents new direct conversations and message sends;
- existing conversation history visibility follows the approved privacy policy and must not bypass a block;
- blocked users receive no signal revealing who blocked them;
- report-from-message captures only the minimum server-resolved evidence;
- moderation removals/restrictions propagate to message retrieval, attachment access, search and notifications;
- moderators access private message evidence only case-scoped and audited;
- group shared-room behavior is separately defined and does not silently override personal blocks.

A message report does not automatically sanction the sender. A user block is not a platform suspension.

## 15. PHP and Supabase trust boundary

The accepted architecture sequence is PHP-first for current OTP/auth integration, with Supabase remaining a separate trust domain until the identity bridge is approved.

- PHP bearer JWT is not a Supabase Auth JWT.
- Never send the PHP token to Supabase Storage as if it were a Supabase session.
- Never put a service-role key in Flutter.
- Every API/storage operation must resolve a verified account identity and enforce authorization in its own trust domain.
- If Supabase Storage is retained, design and verify a narrowly scoped identity bridge before enabling uploads/downloads.
- Define reconciliation for attachment metadata, deletion, block changes and account deletion across PHP, Supabase and object storage.
- No RLS, grant, trigger, function, bucket or Auth change is authorized here.

## 16. Proposed API surface (design only)

Potential endpoints, subject to final versioning and identity decisions:
- `POST /v1/messages` — idempotent text or committed-attachment message creation;
- `GET /v1/conversations/{id}/messages` and `GET /v1/rooms/{id}/messages` — cursor-paginated history;
- `GET /v1/sync` — incremental synchronization cursor;
- `POST /v1/attachments/authorizations` — scoped upload authorization;
- `POST /v1/attachments/{id}/complete` — verify and commit upload;
- `GET /v1/attachments/{id}/access` — authorized short-lived retrieval;
- `POST /v1/messages/{id}/delivery-receipts` and `POST /v1/messages/{id}/read-receipts` — only if receipts are approved;
- `POST /v1/devices/push-tokens` and `DELETE /v1/devices/push-tokens/{id}` — device notification registration;
- conversation controls and real-time subscription endpoints only after their own authorization contracts are approved.

These are proposals, not existing routes.

## 17. Acceptance evidence before production activation

- Private reads/writes require current participant membership and valid server session.
- Room access matches its actual visibility and membership model.
- Either-direction block and platform restrictions are enforced on every message/media path.
- Stable client IDs make retries duplicate-safe; payload mismatch returns conflict.
- Queue persistence is verified, encrypted, bounded, expiring and account-isolated.
- Invalid queue entries do not block unrelated valid messages.
- Session expiry/revocation pauses outbox and prevents further private reads.
- Multi-device sync converges without duplicate or cross-account messages.
- History pagination is stable under concurrent inserts and deduplicates correctly.
- Attachment upload/retrieval is private, content-validated, scoped and revocable for future reads.
- Push events are private, deduplicated and never misrepresented as delivery/read proof.
- Read receipts obey privacy settings and cannot be forged by senders.
- Logout, account switch and deletion apply the approved local-cache/outbox policy.
- All acceptance criteria receive integration, security, privacy and offline/reconnect testing only after the owner lifts the current hold.

## 18. Dependencies and implementation order

1. Complete PHP session validation/revocation and secure client credential storage.
2. Confirm account identity authority and the PHP/Supabase boundary.
3. Implement durable encrypted outbox, stable UUIDs, verified writes, queue limits and retry classification.
4. Implement cursor pagination and deterministic merge/reconciliation.
5. Enforce blocks, restrictions and membership consistently before broadening message access.
6. Add attachment authorization/upload/retrieval with private Storage and cleanup.
7. Add multi-device incremental sync and real-time transport.
8. Add push notifications and optional receipts with privacy controls.
9. Add conversation controls, search, edits, deletion and reactions under separate contracts.
10. Run authorized QA, offline, multi-device, security and Android-device validation only after explicit owner approval.

## 19. Explicit hold and non-actions

This is a design contract only. It does not modify Flutter/PHP source, database schema, migration, RLS/policy, grants, triggers, functions, Storage buckets, credentials, push provider, user data, message data or production services. It does not move Messaging or YOU & ME.

No tests, Flutter analysis, app execution, PHP/Composer execution, SQL mutation, migration, RPC, production probe, deployment, workflow dispatch, APK/AAB build or account operation was performed. The owner's hold remains active; `main` remains outside the work scope.
