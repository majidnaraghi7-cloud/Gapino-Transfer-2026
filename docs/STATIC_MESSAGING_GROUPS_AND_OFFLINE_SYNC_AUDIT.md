# Gapino — Messaging, Groups and Offline Synchronization Static Audit

Date: 2026-12-26
Branch: `design/no-ci-completion`

## Scope and evidence boundary

Read-only inspection of:
- `lib/api_service.dart`
- `lib/main.dart` (including the complete `MessagesPage` implementation)
- `backend/public/index.php`
- `backend/database/schema.sql`
- Existing messaging, session/outbox, media/storage, moderation and project inventory documents
- Current GitHub Actions workflow definitions and path/branch triggers

This is a static source audit. It does not establish production deployment state, runtime behavior, delivery guarantees under real network conditions, or exploitability. No app, tests, Flutter analysis, PHP/Composer, HTTP endpoint, workflow, build, database query/write, migration, RPC, or deployment was run.

## Executive result

The repository has a useful but dormant text-message API client and a basic PHP text-message API. They are not connected to the active Flutter messaging UI. The visible `MessagesPage` is explicitly device-local; its private conversation panel writes a single local list in SharedPreferences, while group cards and group creation are UI samples/notices. The server-side message path supports public rooms and membership-checked direct conversations, with a useful sender/client-message idempotency constraint. However, the product is not yet an online messenger or complete group system.

The offline outbox has account ownership guards and retains unsent items, but its persistence result is not checked, a single failing item blocks later queue entries, retry scheduling is opportunistic rather than a managed backoff worker, and local message/outbox content is plaintext SharedPreferences data.

## Findings

### MSG-01 — Active messaging UI does not call the API client

**Evidence**
- `lib/main.dart` does not import or reference `ApiService`.
- `MessagesPage.initState()` calls `_loadMessages()`, which reads `gapino_local_messages` from SharedPreferences.
- `send()` appends text to that local list and reports the number of locally stored messages.
- The UI labels the conversation local and describes its content as stored on this device.
- No private conversation list, user selection, conversation ID, or call to `conversationMessages()` / `sendPrivateMessage()` is wired into this page.

**Impact**
The visible private tab is a local note-like conversation, not server-backed one-to-one chat. The existence of API methods does not mean the active app sends or receives online messages.

**Required direction**
Build an explicit authenticated messaging flow (conversation discovery/list, participant identity, thread loading, send states, retry, and logout/account switching) and wire it to the API only after the identity/session gate is implemented. Keep the current local-only label until then.

### MSG-02 — Group UI is a sample; group APIs and membership model are incomplete

**Evidence**
- The group tab displays two hard-coded sample cards with explanatory dialogs stating that real groups and member lists do not exist.
- The create-group action only opens an explanatory notice.
- `ApiService` has `rooms()` (GET) but no room-creation method, group join/leave/member management, roles, invitations, or private-group operations.
- PHP has `POST /v1/rooms` and `GET /v1/rooms`; the GET returns up to 100 public rooms. The POST creates a room but no membership row or owner/admin role model exists in the PHP schema.
- PHP message send/read for rooms requires the room to exist and be public, not membership in a private group.
- The PHP schema has `rooms`, `conversations`, and `conversation_members`, but no room-members table, group roles, invites, or group moderation state.

**Impact**
The current room primitive is a public text-room mechanism, not a full group/channel implementation. The UI does not display live rooms from the server.

**Required direction**
Define group visibility and membership semantics first. Add server-authoritative owner/admin/member roles, join/invite/leave and moderation rules, and enforce membership for every private-room read/write. Do not treat public room existence as proof of group membership.

### MSG-03 — Direct-message authorization has membership checks but no user-to-user block enforcement

**Evidence**
- `POST /v1/conversations` validates that the target user exists and is not platform-suspended, then creates or reuses a conversation. It does not consult a user-to-user block relationship.
- `POST /v1/messages` verifies the sender belongs to the conversation, but does not check whether either participant has blocked the other.
- Conversation history GET verifies membership, but no block-aware history rule appears.
- The PHP schema has no directed user-block relationship table; `users.is_blocked` is a platform account suspension flag, not a user-to-user block.
- The existing moderation audit already records this as an open server-side gap.

**Impact**
Conversation membership alone does not implement the intended block semantics. Hiding a user in the client would not enforce a security boundary.

**Required direction**
Define one-way/mutual block behavior, treatment of existing conversations and historical messages, and enforce it transactionally in conversation creation, message send, and history reads. Add rate/abuse controls and privacy-aware user discovery.

### MSG-04 — Outbox has useful idempotency and account isolation, but weak persistence/retry semantics

**Positive evidence**
- Queue records include `owner_id`, `kind`, destination, body, `client_message_id`, and creation time.
- Flush captures the active account and token and refuses to send entries belonging to another account. Legacy entries without owner identity are retained, not auto-sent.
- The server schema has a partial unique index on `(sender_id, client_message_id)`.
- The PHP message insert uses an `ON CONFLICT` path that returns the existing row only when destination and body match; a reused ID with a different payload returns no row and becomes HTTP 409.
- On a successful 2xx send, the current queue item is omitted from the remaining queue; failed current and later items are retained.

**Open issues**
- `_enqueue()` ignores the boolean result from `SharedPreferences.setString`; the caller can proceed without proving the message was persisted.
- Client IDs are timestamp plus current queue length rather than a random UUID.
- The client does not validate empty/oversized body, destination shape, or queue capacity before enqueue. The server later rejects empty text and messages over 1,000 characters.
- Any send error, including permanent validation/authorization errors, retains the current item and stops the flush loop. This can block unrelated later messages.
- There is no bounded exponential backoff, next-attempt timestamp, attempt count, dead-letter state, expiry/retention policy, or explicit user action for a permanently rejected queued message.
- The global `_flushingOutbox` flag can suppress a new account's flush while an old account's request is still in flight. Existing token/owner guards reduce cross-account send risk, but there is no guaranteed follow-up worker run for the newly active account.
- Logout clears token/user only; it leaves plaintext outbox entries and owner-scoped message caches on the device.

**Required direction**
Use durable encrypted local storage with verified transactional persistence; use UUID/random stable IDs; model queued/sending/sent/retryable/permanent-failure states; classify HTTP/network failures; implement bounded backoff, queue caps and retention; schedule a follow-up flush after account transitions; and provide a clear account-scoped retention/deletion policy. Preserve the server's same-key/same-payload idempotency contract.

### MSG-05 — Message refresh is bounded but not paginated or real-time

**Evidence**
- PHP GET routes return the latest 100 messages ordered by `created_at DESC`.
- There is no cursor/older-message parameter or stable compound ordering contract.
- The Flutter API client returns cached messages immediately and starts a remote refresh asynchronously; it merges owner-scoped pending outbox messages with cached/server messages.
- No websocket, realtime subscription, polling scheduler, push-delivery integration, or read/delivery receipt path is present in the inspected API client/router.
- The API client has no endpoint to list the current user's conversations, so it cannot populate an inbox from the inspected PHP API.

**Impact**
Long histories cannot be fully traversed, newly arrived messages are not delivered in real time, and a complete inbox cannot be built from the current route set.

**Required direction**
Define stable cursor pagination (created_at plus unique ID tie-breaker), a conversation-list endpoint, deterministic de-duplication and ordering, and a deliberate realtime/push strategy. Treat push as a notification signal, not the message source of truth.

### MSG-06 — Message payload is text-only; media is explicitly rejected

**Evidence**
- Flutter enqueue/flush carries only a text body and client message ID.
- PHP `POST /v1/messages` rejects a payload containing `attachment_url` with HTTP 422 and states that only text messages are supported.
- The database has an `attachment_url` column, but no upload route or authorization-aware media reference contract exists in this PHP API.
- Supabase Storage has a separate identity boundary; the custom PHP bearer token is not a Supabase Auth token. The four Storage buckets are private.

**Impact**
Image/video/document chat attachments are not supported by the active messaging path. The database column alone does not enable upload or safe delivery.

**Required direction**
Resolve the trusted identity bridge before Flutter Storage access. Use private bucket/object-path references, MIME/size limits, conversation-aware upload/read authorization, short-lived signed URLs, and a separate retryable attachment-upload state. Never accept arbitrary client URLs or expose a service-role key.

### MSG-07 — Server response and data contract should be narrowed

**Evidence**
- Message history routes use `SELECT *` and return raw database rows.
- The message endpoint returns a raw inserted/replayed row.
- The PHP route currently checks body length and destination membership, but no explicit message response DTO/version contract or pagination metadata is present.

**Impact**
Future internal columns could be exposed unintentionally, and client/server contract evolution is harder to control.

**Required direction**
Return explicit fields via versioned DTOs, validate destination identifiers and body normalization consistently, define created/accepted timestamps and sender identity, and include cursor metadata. Keep authorization checks server-side.

## Recommended dependency order

1. Complete the authentication/session trust boundary and connect an explicit authenticated UI; do not use locally cached identity as proof of a valid server session.
2. Define user-to-user block rules and apply them to conversation creation, send, and history.
3. Implement the conversation inbox/list and stable cursor pagination.
4. Harden the encrypted offline outbox: verified persistence, UUID idempotency, retry classification/backoff, queue limits, retention, account-switch scheduling, and user-visible failure states.
5. Define full groups/channels and membership/role/moderation contracts; distinguish public rooms from private groups.
6. Implement media only after the PHP/Supabase identity bridge and private Storage authorization are established.
7. Add realtime/push and delivery/read states with server-authoritative message history.
8. Only after the owner lifts the hold, perform controlled integration, concurrency, authorization, offline/reconnect, and device verification.

## Workflow and non-action check

The current `build-apk.yml` push trigger is limited to `main` and `feature/premium-gapino-redesign` and source-code paths; it does not include `design/no-ci-completion` or `docs/**`. The APK-only workflow is manual `workflow_dispatch` only. The ZIP extraction workflow is also manual and explicitly checks out/pushes `main`; it was not run. The diagnostics workflow listens to named workflow runs on a separate spike branch. Therefore a documentation-only commit to `design/no-ci-completion` does not match the inspected APK build triggers.

No workflow was dispatched. No source implementation, database, Supabase object, Auth/SMS configuration, or production data was changed. No tests, app execution, Flutter analysis, PHP/Composer, migration, RPC, APK/AAB build, or deployment was performed. `main` remains untouched.
