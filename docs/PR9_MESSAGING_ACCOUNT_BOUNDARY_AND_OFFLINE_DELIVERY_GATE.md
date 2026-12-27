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


## 6. Account-boundary source hardening committed

Commits:
- `71ba3c99587817fa62457de0430282566d1c8166`
- `a61da6a8054fca8495e7f7a860c9062a1541a540`
- `2b9467cc8134c49524fe94f96f8b76045d7d9d93`
- `fe433e343de48f4f219cf7156ee7667bcca11aad`

Files changed:
- `lib/main.dart`
- `lib/services/supabase_messaging_service.dart`

Source changes:
1. `MessagesPage` captures the authenticated owner UUID when mounted and subscribes to Supabase Auth state changes.
2. On logout/account change, the page invalidates its session generation, clears the active conversation selection, and replaces the message UI with an account-change notice instead of continuing to render the previous account's screen.
3. Sending a message requires the page's captured owner UUID. The service rejects a mismatch before insertion and refuses to return a successful row if the authenticated UUID changed while the request was in flight.
4. New direct-conversation creation requires the captured creator UUID and re-checks it after each awaited database operation before proceeding.
5. The conversation initialization cleanup is limited to a failed membership insert; it does not attempt a delete after a completed insert merely because the active account changed.

These are client-side stale-session protections only. Supabase RLS and server authorization remain authoritative.

## 7. Remaining limitations after this commit

- This does not add a durable outbox, background reconnect worker, offline queue, or automatic retry.
- Client message IDs are still generated anew per send attempt. Without the exact live Supabase uniqueness constraint and same-payload replay contract verified, changing this behavior would create an unproven idempotency promise.
- The current service can still encounter an uncertain server outcome if the server commits a message but the client loses the response. A user retry may create a second logical message.
- The direct-conversation create flow can leave an orphan conversation if account switching occurs after the conversation row is created but before membership initialization; a safe server-side transactional RPC is the preferred fix. No cleanup is attempted under a different user's session.
- The page-level account-change behavior, send race handling, conversation creation rollback, and stream disposal still require runtime regression testing after the owner lifts the hold.

## 8. Verification

The source changes above were committed to the PR branch only. A static read-back confirmed the new expected-owner call sites and that the current Dart tree has one caller for each changed service signature. No Flutter analysis, tests, app execution, CI dispatch, build, live database operation, deployment, merge or release was performed.


### Additional read-side guards

Commit: `671fe659219862e2f494d7b5396515ff499ecfa2`

- `listMyConversations()` now captures the owner UUID and rejects a result if the authenticated UUID changed before the read completed.
- `loadMessages()` applies the same captured-owner check after history retrieval.
- `watchMessages()` captures the owner at subscription creation and emits a stream error rather than publishing rows after the active account changes.

These guards reduce stale result publication in addition to the page-level auth listener. They do not replace RLS, nor do they constitute runtime proof.


## Current branch re-read correction — 2026-12-27

A fresh source read after the earlier audit shows that several account-boundary gaps listed above have since been addressed in the current branch; this addendum supersedes those earlier statements where they conflict:

- `MessagesPage` captures the signed-in owner UUID and a session generation, listens for Auth transitions, invalidates the selected conversation, and refuses to render the old page after an account switch.
- `_sendImage`, `_send`, and `_startConversation` check the captured page/account generation around awaited picker, lookup, upload, insert, and UI-update steps.
- `listMyConversations`, `loadMessages`, and `watchMessages` capture the owner and reject stale read/stream results.
- `sendTextMessage` now checks that the same sender remains active after the insert; `sendImageMessage` does likewise and only attempts compensating deletion after an insert failure while the original sender session remains active.

Remaining correctness/reliability gates:
1. Offline text outbox, reconnect delivery, retry/backoff, and stable same-payload idempotency are still absent. A lost response after a committed insert can still lead to a duplicate if the user retries.
2. Direct-conversation creation still consists of a conversation INSERT followed by a separate membership INSERT. A session switch or partial failure can leave an orphan conversation. The durable fix is a server-side transactional RPC, not a client-side best-effort delete.
3. If an image upload commits and the session changes before the client can insert the message or compensate, the object can remain orphaned. The branch-only server reconciler is not deployed; cleanup is not yet reliable in production.
4. None of these behaviors has been runtime-tested under the current no-test/no-build authorization hold.

This addendum is a source-review correction only; no database, Storage, function, or deployment changes were made.


## Current implementation plan links — 2026-12-27

The remaining server/client reliability work is now specified in separate contracts:

- `docs/PR9_TRANSACTIONAL_DIRECT_CONVERSATION_RPC_CONTRACT.md`: one server transaction for conversation + both memberships, authenticated caller derivation, concurrency uniqueness, and idempotent retry.
- `docs/PR9_DURABLE_MESSAGE_OUTBOX_CONTRACT.md`: owner-partitioned durable queue, stable message UUID, server idempotency prerequisite, bounded retry/backoff, truthful delivery states, and no offline attachment queue until reconciliation exists.

These are design-only documents. The exact live table/index/policy definitions and full migration history are still required before authoring SQL or enabling retry behavior. No runtime tests, live changes, or deployment were performed.
