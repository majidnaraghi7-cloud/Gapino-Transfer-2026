# Gapino — Messaging v1 API and Offline Outbox Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: proposed interface contract; not implemented. Depends on WP-00 PHP-first Phase 1 authority, session gates and separate approval for source/database changes.

## 1. Purpose and fixed product boundaries

This document turns the existing messaging integration blueprint into a concrete, versioned API and client behavior contract for direct text conversations and the reliable offline outbox.

The existing Messaging navigation destination and its approved location are preserved. This contract does not move, rename, remove or redesign Messaging or YOU & ME.

Scope in this version:
- authenticated conversation listing and direct conversation creation/retrieval;
- cursor-paginated text history;
- idempotent text send and authoritative message state;
- account-scoped offline drafts/outbox, retry and account-switch isolation;
- privacy, block, membership and session checks.

Out of scope until separate contracts and gates pass:
- attachments/media upload and download;
- group/channel publishing and membership lifecycle;
- push delivery, read receipts, typing, presence and realtime;
- message editing/deletion/retention policy beyond the current approved baseline;
- end-to-end encryption claims or key management.

## 2. Evidence and compatibility boundary

Current repository reviews establish a PHP text messaging foundation and Flutter API-client methods for conversations, history, send and local outbox. The inspected history endpoint returns a fixed latest-100 result rather than cursor pagination. The message send route rejects attachment_url. The active main app shell is not yet wired to ApiService; local MessagesPage state must not be described as synchronized.

The server schema has a sender/client-message idempotency foundation, but it does not prove complete delivery, retry, read receipt, attachment or multi-device semantics. The PHP backend remains a development foundation, not production-approved.

The API paths and JSON structures below are proposed target contracts. They must not be called by the app until the matching server implementation is separately authorized, deployed and advertised as supported.

## 3. Authentication and request envelope

- All endpoints require HTTPS and a valid PHP Phase 1 bearer session.
- The server derives actor/account identity from the verified PHP session. Ignore or reject client-supplied sender IDs, owner IDs, roles and privilege flags.
- PHP HS256 credentials are not Supabase Auth credentials. Do not send them to Supabase Auth, private Storage, RLS or Realtime.
- Require a stable request ID for diagnostics. Never log message bodies, bearer tokens, phone numbers or private content in general application logs.
- JSON uses UTF-8. Timestamps are RFC 3339 UTC. IDs are opaque strings; clients must not infer authorization from their shape.
- Mutations accept an Idempotency-Key header (or the explicitly versioned equivalent). The key is generated once per logical user action and persisted with the outbox item.

Common successful response envelope (target):
```json
{
  "data": {},
  "meta": {
    "request_id": "opaque-request-id"
  }
}
```

Common error envelope (target):
```json
{
  "error": {
    "code": "MESSAGE_NOT_ALLOWED",
    "message": "This action is not available.",
    "retry_after_seconds": null,
    "request_id": "opaque-request-id"
  }
}
```

The client must also tolerate the existing legacy flat error response during a controlled compatibility period. It must branch on stable codes/status, never English message text.

## 4. Resource model

### 4.1 Conversation

Minimum public representation:
- id: opaque conversation ID;
- kind: direct (future group kinds are separate);
- participant summaries filtered by profile privacy;
- last_message: optional summary, not private content beyond current authorization;
- unread_count: optional server-derived value only if read state is implemented;
- updated_at: RFC 3339 UTC;
- state: active or a documented unavailable/closed state.

The server determines whether the requesting account is a participant. A conversation ID is not a bearer capability.

### 4.2 Message

Minimum public representation:
- id: opaque server message ID;
- conversation_id;
- sender: privacy-filtered account summary;
- client_message_id: sender-generated stable idempotency reference;
- kind: text in v1;
- text: normalized UTF-8 content;
- created_at: server timestamp;
- state: server_accepted or rejected_permanent where exposed;
- edited_at/deleted_at only if a later approved lifecycle contract implements them.

Do not expose internal database keys, moderation evidence, private account attributes or other participants' hidden metadata.

### 4.3 Local message states

The Flutter presentation layer may represent:
- local_draft;
- queued_offline;
- submitting;
- server_accepted;
- retry_scheduled;
- delivery_unknown;
- rejected_permanent;
- blocked.

A 2xx send response means server acceptance only. It does not prove recipient device delivery or reading. Do not label accepted as delivered/read.

## 5. Proposed API endpoints

### 5.1 List conversations

`GET /v1/conversations?limit=30&cursor=<opaque>`

Rules:
- Default limit 30; server maximum 100.
- Stable ordering by last activity descending, with an immutable tie-breaker.
- Cursor is opaque, scoped to the authenticated account and query shape.
- Return only conversations the authenticated account may currently access.
- A stale/invalid cursor returns a stable 400 code; it must not fall back to an unbounded list.

Target response:
```json
{
  "data": {
    "items": [
      {
        "id": "conv_opaque",
        "kind": "direct",
        "participants": [],
        "last_message": null,
        "updated_at": "2026-12-26T10:00:00Z"
      }
    ],
    "next_cursor": null
  },
  "meta": { "request_id": "opaque-request-id" }
}
```

### 5.2 Create or retrieve a direct conversation

`POST /v1/conversations`

Request:
```json
{
  "kind": "direct",
  "peer_account_id": "opaque-account-id"
}
```

Rules:
- Actor is always derived from the session; client cannot submit actor_id.
- Enforce account availability, bilateral block policy, discoverability/privacy and anti-enumeration behavior.
- Prevent self-conversation unless a separately approved product rule explicitly supports it.
- Repeated requests for the same permitted pair return the canonical conversation rather than creating duplicates.
- The server must not reveal whether an unavailable peer exists when policy requires a generic response.

### 5.3 Fetch message history

`GET /v1/conversations/{conversation_id}/messages?limit=50&before=<opaque>`

Rules:
- Default limit 50; maximum 100.
- Stable chronological order in the returned page; cursor pagination must be deterministic.
- Cursor is opaque and bound to account, conversation and direction.
- Verify current session, conversation membership, bilateral block policy and message visibility on every request.
- Do not use a client-supplied participant ID to establish access.
- Return next_before_cursor; no fixed latest-100 truncation as the only history contract.

Target response:
```json
{
  "data": {
    "items": [
      {
        "id": "msg_opaque",
        "conversation_id": "conv_opaque",
        "sender": { "id": "account_opaque", "display_name": "Example" },
        "client_message_id": "local-uuid",
        "kind": "text",
        "text": "Hello",
        "created_at": "2026-12-26T10:01:00Z",
        "state": "server_accepted"
      }
    ],
    "next_before_cursor": null
  },
  "meta": { "request_id": "opaque-request-id" }
}
```

### 5.4 Send a text message

`POST /v1/conversations/{conversation_id}/messages`

Headers:
```
Authorization: Bearer <PHP-session-token>
Idempotency-Key: <stable-random-key>
Content-Type: application/json
```

Request:
```json
{
  "client_message_id": "stable-client-uuid",
  "kind": "text",
  "text": "Hello"
}
```

Validation:
- Trim according to one documented Unicode normalization policy; reject empty or whitespace-only text.
- Enforce the agreed maximum length and UTF-8 validity server-side. The current legacy route has a 1,000-character limit; any change must be versioned and consistent across client/server.
- Reject attachment_url and unknown message kinds in v1.
- Apply per-account and per-conversation rate limits.
- Enforce current account status, membership, bilateral block and moderation rules immediately before commit.
- Persist the idempotency key and canonical request fingerprint atomically with the message.
- Same key + same normalized payload returns the original accepted message.
- Same key + different payload returns 409 IDEMPOTENCY_CONFLICT.
- A database failure must not return success.

Target accepted response:
```json
{
  "data": {
    "message": {
      "id": "msg_opaque",
      "conversation_id": "conv_opaque",
      "client_message_id": "stable-client-uuid",
      "kind": "text",
      "text": "Hello",
      "created_at": "2026-12-26T10:01:00Z",
      "state": "server_accepted"
    },
    "replayed": false
  },
  "meta": { "request_id": "opaque-request-id" }
}
```

A replay of the same logical request returns the same message identity and sets replayed=true. Do not create a second message.

### 5.5 Fetch one message

`GET /v1/messages/{message_id}`

This optional reconciliation endpoint returns the authoritative state only if the caller remains authorized to view the message. It is useful when the client timed out after submission and cannot determine whether the server committed the request.

### 5.6 Read cursor

`POST /v1/conversations/{conversation_id}/read-cursor`

This endpoint is deferred until read-receipt semantics, consent, privacy and multi-device behavior are approved. Do not infer read state from opening a screen or receiving a push notification.

## 6. Standard errors and client behavior

| HTTP | Stable target code | Client behavior |
|---|---|---|
| 400 | BAD_REQUEST / CURSOR_INVALID | Do not retry unchanged request; restart pagination if cursor invalid |
| 401 | SESSION_INVALID | Stop queue worker; invalidate only the matching active session generation |
| 403 | MESSAGE_NOT_ALLOWED / ACCOUNT_UNAVAILABLE | Mark permanent; do not retry automatically |
| 404 | CONVERSATION_NOT_FOUND / MESSAGE_NOT_FOUND | Reconcile local item; do not expose existence of inaccessible resources |
| 409 | IDEMPOTENCY_CONFLICT / MEMBERSHIP_CHANGED | Stop automatic retry; surface a safe conflict state |
| 413 | MESSAGE_TOO_LARGE | Permanent local validation failure |
| 422 | VALIDATION_FAILED | Permanent until user edits the draft |
| 429 | RATE_LIMITED | Respect retry_after_seconds; bounded retry |
| 5xx | SERVICE_UNAVAILABLE | Retry with capped exponential backoff and jitter |
| network timeout | no response | Mark delivery_unknown; retry with the exact same idempotency key and payload |

No response after a POST is ambiguous: the server may have committed the message. Never create a fresh idempotency key merely because the client timed out.

## 7. Offline outbox contract

Each queued item must contain:
- owner_account_id captured from the verified session;
- installation-scoped local item ID;
- stable client_message_id and idempotency key;
- conversation_id;
- normalized text payload;
- created_at and last_attempt_at;
- attempt_count and next_retry_at;
- state and last safe error category;
- payload version.

Storage and lifecycle:
1. Persist the item before showing “queued offline”. Check and handle the persistence result.
2. Bound item count, total bytes, message age and retry attempts.
3. Encrypt sensitive local message content according to the approved device threat model; ordinary SharedPreferences is not a secure credential vault.
4. Keep credentials in approved secure storage, separate from the outbox.
5. On each send, confirm the active account matches owner_account_id and the session generation is still current.
6. Re-check server authorization at send time. Offline queueing never reserves membership or permission.
7. Retry transient errors with capped exponential backoff and jitter. Do not loop on 4xx permanent errors.
8. Keep the same idempotency key and payload across restart/retry.
9. On account switch/logout, stop the worker and isolate entries by owner. Never replay another account's messages.
10. If an item is delivery_unknown, reconcile with the same idempotency key or fetch by client_message_id before offering a duplicate manual send.
11. Provide clear edit/discard actions for permanent failures; never silently drop queued user text.
12. Define retention and deletion behavior for old drafts/outbox records before release.

## 8. Flutter integration boundaries

Proposed feature files:
- `lib/features/messaging/domain/message.dart`
- `lib/features/messaging/domain/message_status.dart`
- `lib/features/messaging/data/message_repository.dart`
- `lib/features/messaging/data/outbox_store.dart`
- `lib/features/messaging/presentation/messages_controller.dart`

Responsibilities:
- Repository: typed API methods, pagination, response decoding and error mapping.
- Outbox store: durable per-account persistence, bounded queue and idempotency.
- Controller: conversation selection, optimistic pending state, retry and lifecycle cancellation.
- UI: distinguish drafts, queued, sending, accepted and failed; do not claim delivery/read without evidence.

The existing MessagesPage remains at its current navigation destination. The main app shell must be wired through the approved session/dependency boundary; do not create a second independent API client or session store.

## 9. Security, privacy and abuse requirements

- Every request is authorized from the PHP session and current server records.
- Block, mute, platform suspension, group removal and report are separate states.
- Block checks apply to conversation creation, history, send, lookup, notifications and future realtime fan-out according to the approved shared-group policy.
- Rate-limit conversation creation and message send; protect against enumeration and spam.
- Do not include private message content in push payloads by default.
- Do not log message body, bearer token, OTP, phone or raw authorization header.
- Message deletion, retention, legal hold, export and account erasure must follow a separately approved lifecycle contract.
- No end-to-end encryption claim is made by this API contract.

## 10. Dependency and rollout gates

1. WP-00 identity/session and canonical ownership decisions remain prerequisites.
2. A0 deployment, HTTPS, database ownership, backup, SMS and operational readiness must be evidenced.
3. A1 PHP session hardening and A2 Flutter secure session/bootstrap must be completed before protected messaging integration.
4. Confirm PHP endpoint/schema capability and backward compatibility before enabling any new client path.
5. Implement cursor pagination and idempotent send on the server before switching the UI's authoritative history.
6. Approve block/privacy semantics and enforce them server-side before enabling direct conversations.
7. Implement and review durable account-scoped outbox behavior before promising reliable offline sending.
8. Keep media, push, read receipts and realtime disabled until their own providers and authorization gates pass.
9. Integration/security tests and staged rollout require the owner to explicitly lift the existing hold.

## 11. Acceptance evidence required later

- Authenticated user can list only their conversations.
- Non-member, blocked or restricted actor cannot fetch or send into a conversation.
- Cursor pages have stable order, no duplicates and no skipped records under concurrent new messages.
- Same idempotency key and payload create one server message; changed payload conflicts.
- Timeout after server commit reconciles to the original message without duplication.
- Persistence failure never appears as “queued offline”.
- Offline retry survives restart and uses the same key/payload.
- Account switching cannot send or reveal another account's queued messages.
- Permanent errors do not retry forever; transient errors back off within configured bounds.
- 2xx is shown as server accepted, never device delivered/read.
- Error responses reveal no inaccessible account or conversation existence.
- Attachment, push, read receipt and realtime features remain unavailable until separately approved.

## 12. Explicit non-actions

This is a documentation-only contract. No Flutter/PHP source, dependency, schema, migration, database row, RLS policy, Auth, Storage, Realtime, provider, secret, account, conversation, message or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
