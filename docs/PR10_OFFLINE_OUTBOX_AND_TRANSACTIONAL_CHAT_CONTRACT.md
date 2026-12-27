# Offline messaging outbox and transactional direct-chat contract

**Status: design contract only — no client outbox, SQL migration, RPC, or live database change has been implemented.**

## 1. Current source evidence

- Text messages accept a caller-retained `clientMessageId` and perform a best-effort lookup before insert.
- The current chat page retains unresolved text keys in an in-memory map keyed by conversation and message body. This does not survive process termination and is not a durable outbox.
- Image sends currently generate their message key inside the service and upload the object separately from inserting the message row. A retry can therefore create a second object/message unless a stable operation identity and server-side idempotency are added.
- Direct conversation creation currently inserts a conversation row, then inserts two membership rows in a separate request. Client-side compensating deletion is best-effort and cannot provide transaction atomicity.
- The repository snapshot has no `pubspec.lock`, no Android platform directory, and no established encrypted local database dependency. Do not treat SharedPreferences as a secure message-body store.

## 2. Required outbox properties

A future outbox must be account-scoped and durable, but it must not write message bodies or attachment bytes to plaintext preferences.

Minimum record contract:
- `local_operation_id`: cryptographically random stable UUID, unique locally.
- `owner_user_id`: authenticated account UUID captured at enqueue time.
- `conversation_id`: target conversation.
- `client_message_id`: stable server idempotency key, reused unchanged for every retry.
- `message_kind`: text or image.
- `payload_ciphertext` / encrypted attachment reference: encrypted at rest using a key protected by platform secure storage.
- `created_at`, `attempt_count`, `next_attempt_at`, `last_error_code`.
- `state`: pending, sending, retry_wait, delivered, needs_user_action, cancelled.
- Unique local constraint on `(owner_user_id, client_message_id)`.

Do not store access tokens, refresh tokens, passwords, or service credentials in the outbox. Never replay an item when the current authenticated user differs from its captured owner. Account logout/switch must pause the prior account's queue; it must not migrate records to the newly active account.

## 3. Delivery state machine

1. Enqueue atomically before showing the message as safely queued.
2. On reconnect, claim one pending item for the current owner and conversation.
3. Recheck authenticated owner and conversation membership immediately before sending.
4. Send with the same `client_message_id` and exact immutable payload.
5. On acknowledged server replay/insert, mark delivered and remove or compact the encrypted payload.
6. On transient network failure, retain the exact key and payload; retry with bounded exponential backoff and jitter.
7. On authorization, membership, validation, or payload-key conflict, stop automatic retries and mark `needs_user_action`.
8. Never create a new key merely because a response was lost.

A client-side preflight lookup is only a recovery aid. Concurrent requests require a server-enforced unique constraint and atomic replay contract.

## 4. Server idempotency contract

The authoritative database/RPC must bind each key to:
- authenticated actor from `auth.uid()`;
- conversation ID;
- message kind and canonical payload hash;
- one committed message row.

Same actor + same key + same payload returns the original committed message. Same key with a different actor or payload is rejected. Concurrent requests must serialize through a unique constraint or equivalent atomic mechanism. The full migration history, table constraints, RLS, and grants must be reconciled before writing SQL.

## 5. Image-message workflow

Image upload and message insertion are separate operations today. A future design must:
- create and persist one stable operation key before upload;
- use a deterministic, owner-scoped object path derived from that operation identity;
- make upload retries idempotent and verify an existing object belongs to the same owner and operation;
- atomically reserve/commit the message reference server-side;
- clean up abandoned uploads only through the reviewed orphan-cleanup claim protocol.

Do not delete an image after an ambiguous message-insert response: the message may already have committed. Resolve by idempotency lookup first.

## 6. Transactional direct conversation RPC

Replace the two-step client sequence with one server-side transaction. Proposed behavior (not a guessed deployed signature):
- derive creator from `auth.uid()`, never from a client-supplied creator ID;
- validate recipient exists, is discoverable, and is not the creator;
- enforce block/privacy rules inside the same transaction;
- find or create the canonical direct conversation under a unique participant-pair identity;
- insert both memberships atomically;
- return the conversation ID only after commit;
- concurrent attempts for the same pair converge on one conversation;
- apply rate limits and audit events server-side.

RPC name, parameters, constraints, and SQL must wait for the full deployed schema and migration history.

## 7. Implementation prerequisites and acceptance evidence

Before coding the durable client:
- restore the exact Flutter/Dart dependency lock and Android platform project;
- select and pin an encrypted local database implementation;
- define encryption-key lifecycle, Android backup exclusions, app reinstall behavior, logout semantics, and key-loss recovery;
- verify compatibility with the current Supabase session lifecycle without moving auth tokens into the message outbox.

Acceptance scenarios must cover airplane-mode enqueue, process death/restart, reconnect, lost response after server commit, concurrent duplicate send, changed-payload key reuse, account switch, revoked membership, encrypted storage inspection, and orphan image cleanup. These tests are future gates and have not been run.

## 8. Explicit non-claims

This document does not implement offline delivery, exactly-once delivery, transactional conversation creation, encrypted persistence, or server idempotency. No tests, Flutter analysis, app execution, CI dispatch, build, SQL execution, Supabase operation, deployment, merge, or release was performed.
