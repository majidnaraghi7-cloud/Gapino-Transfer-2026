# Gapino — WP-28 Messaging API, Delivery and Offline Sync Execution Contract

## 1. Boundary and evidence

This is a target execution contract reconciled with WP-02, WP-15 and WP-27. Current Flutter cache/outbox foundations and PHP text-message routes do not establish complete UI integration or production delivery. No route described as proposed below is claimed to exist beyond the repository baseline. Design-only; no source, database, test, build or runtime action.

## 2. Product invariants

- Preserve the approved Messaging navigation position.
- A locally queued message is not server accepted, delivered or read.
- A server message ID and client-generated idempotency ID are separate.
- Only server-confirmed membership grants room-history access; private conversations require membership.
- Block, suspension, deletion and moderation rules override cached UI state.
- Offline text composition may continue, but remote delivery status must remain honest.

## 3. Message resource

Canonical fields: server message ID, conversation/room ID, sender ID, client message ID, content type, text payload, created-at server timestamp, edited/deleted state, moderation state and optional reply reference. Client-only fields include local draft ID, enqueue time, retry count and outbox state. Never trust client-supplied sender identity or authoritative timestamps.

## 4. API surface

Existing repository route families include conversation list/create and room/private message history/send foundations. Exact current request DTOs must be re-fetched before source changes.

Target contract:
- `GET /v1/conversations?cursor=...`
- `POST /v1/conversations` with idempotency key and participant intent.
- `GET /v1/conversations/{id}/messages?cursor=...`
- `GET /v1/rooms/{id}/messages?cursor=...`
- `POST /v1/messages` with conversation/room target, text, client_message_id and idempotency key.
- Future edit/delete/reaction/read-receipt endpoints require separately defined policy and are not implied by v1.

Every route follows WP-27 envelope, stable error codes, server-derived actor identity and bounded pagination.

## 5. Outbox state machine

`draft → queued → submitting → accepted`; retryable failure returns to queued with bounded backoff; permanent rejection becomes failed; timeout after submission becomes unknown until reconciled by idempotency key. A process restart must preserve enough metadata to recover safely. Do not retry indefinitely or silently discard failed messages.

## 6. Synchronization and ordering

Use opaque server cursors, deterministic ordering with unique tie-breaker, deduplication by server ID and client ID, and server timestamps for canonical order. Merge pending local messages without pretending they are remote history. Cursor invalidation triggers safe resynchronization, not data deletion.

## 7. Offline and account boundaries

- Outbox records are bound to account ID and session generation.
- Account switch fences all in-flight callbacks and prevents cross-account cache writes.
- Logout policy must explicitly retain or purge queued drafts; no silent reassignment to another account.
- If session is expired while offline, keep drafts local and pause transmission pending re-authentication.
- Message deletion, retention and export follow WP-22.

## 8. Security and abuse

Validate conversation membership, room visibility, block state, account status, rate limits, text length and content policy on server. Avoid exposing private conversation existence. Apply anti-spam limits and report/block pathways. No attachments in the text-only v1 route; media requires WP-31 grants and quarantine.

## 9. Flutter file sequence

After explicit implementation authorization and fresh fetch:
1. Introduce typed message DTOs and API result mapping.
2. Refactor ApiService behind MessagingRepository without breaking current screens.
3. Add bounded durable outbox and migration version.
4. Add account/session generation fencing.
5. Connect active Messaging UI while preserving its location and existing user flow.
6. Add honest queued/sending/unknown/sent/failed states.
7. Add cursor pagination and reconnect reconciliation.

Shared files `lib/main.dart` and `lib/api_service.dart` require serialized edits and SHA re-fetch.

## 10. Acceptance evidence — future only

Contract tests for membership authorization, duplicate sends, same-key/different-payload conflict, timeout reconciliation, cursor stability, offline restart, account switch, logout and block precedence. Device evidence must distinguish queued from accepted. No acceptance test is run or passed here.

## 11. Stop/go and rollback

Stop if identity authority, room membership semantics, DB ownership, idempotency persistence or deletion policy is unresolved. Use additive client migration; preserve old cache until new records are verified. Rollback must not replay accepted messages or leak messages across accounts.

## 12. Explicit non-actions

No code, schema, user messages, credentials, workflow, provider or production setting changed. No tests, app execution, PHP/Composer, SQL, build, deployment or store submission.