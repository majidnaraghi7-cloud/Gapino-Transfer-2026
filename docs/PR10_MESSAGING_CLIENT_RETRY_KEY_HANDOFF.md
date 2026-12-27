# Messaging client retry-key handoff

**Status: branch-only client improvement; server-side deduplication and durable offline delivery remain unverified.**

## Change

- `SupabaseMessagingService` exposes `createClientMessageId()`.
- `sendTextMessage` accepts an optional caller-provided `clientMessageId`, validates its format, and writes the resolved key to `messages.client_message_id`.
- `MessagesPage` retains a pending key in memory, scoped to the exact conversation and trimmed message body. If the network response is ambiguous, retrying the same text in the same still-open page reuses the same key.
- After a successful response, the key is cleared.
- The composer is cleared only if its current trimmed text still equals the submitted text. A newer draft typed while the request was in flight is preserved.

## Limits and safety boundary

- Keys are in memory only. They do not survive app termination, process restart, page recreation, or navigation away.
- This is not a durable offline outbox: no message is queued for later delivery and no automatic reconnect retry was added.
- This client change alone does not prevent duplicate rows. The deployed database must enforce a suitable unique constraint for the authenticated sender/conversation/client key and define exact-replay behavior. The full authoritative migration history and RLS/constraint definitions still require reconciliation.
- Image upload/send remains a separate multi-step operation and is not covered by this text-message retry-key handoff.
- No SQL, RPC, RLS policy, live data, or Supabase configuration changed.
- No tests, analyzer, app execution, CI workflow, or build was run.

## Required server acceptance

1. Same sender + conversation + client key + same payload must resolve to one logical message.
2. Reuse of that key with a different payload must be rejected.
3. Another sender must not be able to reserve or replay the key.
4. Membership and authorization must be rechecked server-side.
5. Tests must cover response loss after commit, concurrent duplicate requests, account switch, and key collision behavior.


## Source repair correction — 2026-12-27
A subsequent full-file read-back found that the first retry-key implementation had left a malformed/duplicated fragment in `sendTextMessage`. The service method has now been replaced as one complete tail section: it validates the optional client key, generates one when absent, and inserts that exact resolved key into `client_message_id`. The UI continues to retain the key for the same conversation/text while a request is unresolved and clears it only after a successful response. This is a source-level repair and fetch-back check only. No Dart analysis, tests, build, database constraint inspection, or server-side idempotency verification was performed. Therefore retry keys are stable at the client handoff, but duplicate prevention is not guaranteed until the Supabase schema/RPC contract is confirmed.


## Retry recovery lookup — 2026-12-27
The text-send method now performs a best-effort lookup by conversation, authenticated sender, and client message key before inserting. If one matching row exists with the same body and text type, it returns that row; reusing the key with a different body/type is rejected. This can recover a sequential retry after a committed insert whose response was lost. It does **not** close the race between concurrent requests: only a verified server-side unique constraint plus atomic replay semantics can guarantee exactly-once behavior. Query/RLS compatibility has not been runtime-tested.
