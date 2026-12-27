# PR #9 — Durable message outbox contract

**Status:** design contract only — no outbox implementation  
**Date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`

## Current product truth

PR #9 sends text messages online directly to Supabase. It does not currently provide a durable local outbox, reconnect worker, bounded retry/backoff, or verified same-message idempotency. A request can commit remotely while its response is lost; a user retry may create a second logical message.

Do not display “saved for later delivery” unless the message has first been durably committed to the local outbox.

## Local record contract

Each logical message needs:

- a stable UUID generated once at enqueue and reused for every retry;
- immutable authenticated owner UUID captured at enqueue;
- target conversation UUID;
- normalized text payload and creation timestamp;
- explicit state: `queued`, `sending`, `uncertain`, `accepted`, `permanent_failure`, or `discarded`;
- attempt count, next retry time, and last sanitized error category;
- schema version for future migrations.

Do not store access tokens, refresh tokens, OTPs, service keys, or credentials in message records.

## Storage and privacy

- Use an app-private transactional database, not SharedPreferences, for message bodies and queue state.
- Encrypt message content and sensitive metadata at rest with a reviewed key-management design.
- Keep encryption keys in platform secure storage; do not confuse encrypted database payloads with key storage.
- Partition every query and flush operation by the immutable owner UUID.
- Never reassign queued records to a different account after logout or account switching.
- Define explicit retention, maximum item count, maximum message length, disk quota, and user-visible deletion behavior.
- Do not silently drop queued messages when quota is reached; explain that the message was not queued.

## Server idempotency prerequisite

Before enabling retries, establish a server-side unique constraint on authenticated sender plus stable client message UUID, and a server contract:

- same key + same immutable payload returns the canonical existing message;
- same key + different payload returns conflict;
- duplicate requests never create duplicate logical messages;
- the server derives sender identity from the authenticated JWT, not a client-provided sender ID.

The exact live messages schema/index/policies are not mirrored in this repository. Do not implement client retry semantics until the live contract is verified and reconciled with migration history.

## Flush lifecycle

1. Persist the record before reporting it as queued.
2. Flush only when the exact owner UUID is authenticated and the network is usable.
3. Before each request, re-check owner UUID and session generation.
4. Send the same stable client UUID and exact same payload on every retry.
5. On confirmed server acceptance, atomically mark the local record accepted.
6. On timeout/connection loss, mark uncertain and reconcile with the same idempotency key; never generate a new key.
7. Apply bounded exponential backoff with jitter and a maximum retry window.
8. Pause on logout, token expiry, account switch, or authorization failure.
9. Do not run two flush workers concurrently for the same owner.
10. On permanent rejection, preserve the record for user review rather than silently deleting it.

## UI truth

- `queued`: safely stored on this device, not yet accepted by the server.
- `sending`: request in progress.
- `uncertain`: server outcome unknown; retry/reconciliation uses the same ID.
- `accepted`: server confirmed the canonical message.
- `permanent_failure`: server rejected it; user action may be required.
- `discarded`: user explicitly removed it.

Do not equate local queue persistence with server delivery.

## Attachments

Offline image queueing remains out of scope until encrypted app-private file staging, bounded storage, stable message IDs, upload state reconciliation, account ownership, and orphan cleanup are implemented. An upload timeout must not trigger blind deletion because the message row may already have committed.

## Acceptance criteria

Test process death/restart, offline enqueue, reconnect, concurrent flush, logout/account switch, token expiry, duplicate request, lost response after server commit, payload conflict, quota exhaustion, schema migration, and permanent server rejection. These tests remain gated by the owner's explicit test/build authorization.

## Non-actions

This is a design contract only. No queue package, database, encryption layer, code path, Supabase schema, migration, test, build, deployment, or live operation was changed.