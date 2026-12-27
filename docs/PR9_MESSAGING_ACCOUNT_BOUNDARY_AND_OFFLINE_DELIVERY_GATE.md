# PR #9 — Messaging account-boundary and offline-delivery audit

**Date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`  
**Method:** static review of current PR #9 source and comparison with PR #8 design/audit documents.

## 1. Confirmed PR #9 behavior

Current files reviewed:
- `lib/services/supabase_messaging_service.dart`
- `lib/main.dart` (`MessagesPage`)
- `lib/services/supabase_auth_service.dart`
- PR #8 messaging/outbox audit and offline-delivery contracts.

Findings:
1. `sendTextMessage()` sends directly to Supabase. There is no durable local text outbox, no reconnect worker, and no retry/backoff state.
2. A fresh client message ID is generated for each call. If the server commits but the response is lost, a user retry creates a new ID and may create a duplicate logical message.
3. `MessagesPage` does not capture an immutable account UUID when it is created. Its conversation Future, selected conversation, send operation and stream are not explicitly invalidated on Auth identity transition.
4. `sendTextMessage()` snapshots the current user before insert, but does not re-check the same user after the asynchronous operation before returning the row.
5. The current conversation creation operation performs several awaited requests without a captured account/generation guard between them.
6. The current UI reports a generic send failure. It does not distinguish an offline-unsent message from an uncertain server outcome.
7. PR #9 repository contains only the two unrelated branch-only Gold/owner migrations; the exact Supabase migration body that enforces unique `(sender_id, client_message_id)` for the current messages table is not mirrored in this repository. The legacy PHP schema's unique index is not evidence that the Supabase table has the same constraint.

## 2. PR #8 findings are not a drop-in implementation

PR #8's text outbox belongs to its legacy PHP `ApiService` trust domain and uses its own request/flush behavior. Its secure-storage queue is device-wide with owner tags, not account-partitioned. Its source cannot be copied into PR #9 without replacing the Supabase request, identity, authorization and idempotency contracts.

The PR #8 static audit also records unresolved design issues: queue retention on logout, flush-loop account switching, concurrent enqueue/reconciliation, image uncertain-commit cleanup, and absence of an offline image queue. Those observations are useful requirements, not proof that PR #9 has those protections.

## 3. Safe implementation order for PR #9

### Gate A — establish server idempotency first
- Obtain the exact current Supabase table/index/policy definitions from trusted migration SQL or a controlled read-only schema export.
- Confirm a unique constraint/index scoped to authenticated sender and client message ID.
- Define behavior for same ID/same immutable payload (return original canonical message) and same ID/different payload (conflict).
- Do not infer this guarantee from the legacy PHP schema or from a client-generated ID alone.

### Gate B — account-bound message UI
- Capture immutable Supabase user UUID and a session generation when `MessagesPage` is created.
- Invalidate conversation futures, selected conversation, stream rendering, and pending UI actions on logout/account switch.
- Re-check the captured owner after every awaited profile lookup, conversation creation, send and refresh before updating UI state.
- Ensure an old page cannot display messages or clear a draft belonging to a newly active account.
- Keep RLS and server authorization authoritative; client guards are defense-in-depth only.

### Gate C — durable text outbox
- Persist each logical message before displaying a truthful “saved on this device” state.
- Use a stable UUID generated once at enqueue and reused for all retries.
- Partition local queue storage by authenticated owner; preserve old queue entries without reassigning them.
- Bound item count, message length, storage quota, retention and retry attempts.
- Use transactional/encrypted local storage appropriate for message bodies; do not put message bodies into a secure key-value credential store.
- Re-check owner and generation immediately before each send and after every awaited response.
- Pause on logout/session expiry; never flush while a different account is active.
- Distinguish queued, submitted/uncertain, server-accepted, permanently failed and discarded states.
- Resolve uncertain outcomes by querying/retrying with the same idempotency ID, not by generating a new ID.

### Gate D — attachments
- Keep offline image sending disabled until bounded app-private file storage, per-account ownership, stable message IDs, upload state, uncertain-insert reconciliation, and safe orphan cleanup exist.
- Never delete an uploaded object merely because a client insert call timed out; first reconcile whether the message row committed.

## 4. Current product truth

Until Gates A–C are implemented and verified:
- PR #9 supports online text messaging only.
- It does not provide durable offline message queueing or automatic retry.
- A failed send may have an uncertain outcome; the user-facing UI should not promise that the message was saved for later delivery.
- No offline image queue or offline attachment retry is implemented.

## 5. Verification boundary

This is a source-level audit and implementation contract. No code, Supabase SQL, migration, RLS, Auth, Storage, live data, credentials, tests, Flutter analysis, app execution, CI dispatch, APK build, deployment, merge or release was changed or run.
