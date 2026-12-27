# Durable Message Outbox — State Machine and Storage Contract

Status: design contract only; not implemented, tested, deployed, or applied to live Supabase.
Date: 2026-12-27
Scope: text and image message delivery, offline recovery, account isolation, and ambiguous network outcomes.

## 1. Non-negotiable invariants

1. A client operation UUID is created once, before any network or Storage request, and is retained until the operation reaches a terminal state.
2. The same operation UUID is used for local outbox identity, message `client_message_id`, upload metadata/path derivation, retry, and reconciliation.
3. Reusing an operation UUID with a different owner, conversation, message type, text digest, or media digest is a conflict, never a new message.
4. A timeout is an unknown outcome, not proof of failure. Never delete uploaded media or create a new operation identity solely because a request timed out.
5. The server is authoritative for message existence, membership, sender identity, media references, and delivery acceptance. Client timestamps/status are advisory.
6. Outbox records are scoped to the authenticated owner. On account change, stop workers, hide the prior account's rows, and never submit them under the new account.
7. No message is silently discarded. User cancellation is a distinct, explicit terminal transition.
8. Retry is bounded with exponential backoff and jitter; authentication, permission, validation, and payload-conflict errors are not blindly retried.

## 2. State machine

- `draft`: local composition exists; no operation submitted.
- `queued`: immutable payload and operation ID durably stored; awaiting network.
- `uploading_media`: image bytes are being uploaded under the deterministic operation path.
- `media_uploaded`: upload is confirmed; message insert/reconciliation is pending.
- `submitting`: message insert or authenticated idempotent RPC is in flight.
- `outcome_unknown`: request may have committed but response was not received; reconcile before retry or cleanup.
- `accepted`: server confirms exactly one message for the operation ID and matching payload.
- `retry_wait`: retryable transport/server failure; next attempt scheduled.
- `needs_auth`: session missing/expired; retain encrypted row and pause.
- `blocked`: membership/permission/payload conflict or permanent validation failure; show actionable error and retain record.
- `cancelled`: explicit user cancellation, subject to safe media cleanup.
- `failed_permanent`: confirmed non-retryable failure; retain diagnostic metadata without retaining unnecessary message body/media bytes indefinitely.

Allowed transitions:
`draft -> queued -> (uploading_media -> media_uploaded) -> submitting -> accepted`.
Ambiguous request transitions to `outcome_unknown`; it must first query/reconcile by owner + operation ID. A confirmed matching row transitions to `accepted`; confirmed absence permits retry with the same operation ID; conflicting payload transitions to `blocked`. Retryable failures transition through `retry_wait`. Account switch pauses processing and does not change ownership.

## 3. Durable local record

The encrypted local record should contain:
- schema_version;
- owner_id (scope key, not an authorization credential);
- operation_id (UUID);
- conversation_id;
- kind (text/image);
- immutable payload or encrypted local media reference;
- payload_digest and, for images, media_digest + byte_length + validated MIME/extension;
- deterministic storage_path (image only);
- state, attempt_count, next_attempt_at;
- created_at, updated_at, last_error_class;
- server_message_id when accepted.

Do not store access tokens, refresh tokens, passwords, OTPs, signed media URLs, or service credentials in the outbox. Minimize retained media bytes and clear them only after authoritative acceptance or explicit cancellation with safe cleanup.

## 4. Idempotent server contract

The server must enforce a unique key on (authenticated sender, client_message_id) or an equivalent globally unique operation key, and bind it to immutable conversation/type/payload/media metadata. Insert/replay must be transactional:
- first request creates one message and returns its canonical row;
- same key + same immutable payload returns the existing canonical row;
- same key + different payload returns a conflict;
- caller-supplied sender ID is ignored; derive sender from auth context;
- membership, blocks, limits, and media-path ownership are checked server-side.

A client-side preflight SELECT is not an idempotency guarantee. The unique constraint and trusted transactional RPC are mandatory. Their existence/signature/grants must be reconciled against authoritative migration history before implementation.

## 5. Image upload protocol

1. Create operation ID and persist the outbox row before upload.
2. Derive a safe path from validated conversation ID, authenticated owner ID, operation ID, and validated extension. Never use user-provided path fragments.
3. Upload with no overwrite. If the upload response is ambiguous, inspect the exact deterministic path and verify metadata/digest; do not generate a second path.
4. Submit/reconcile the message using the same operation ID and path.
5. If message insertion outcome is ambiguous, preserve media and reconcile by operation ID. Never perform client-side compensating deletion based only on an exception.
6. Cleanup may delete only after a trusted server-side claim proves no message references the object and the retention threshold is met. A failed claim means no deletion.

## 6. Worker and retry policy

- One worker per authenticated owner/session generation.
- Serialize attempts per operation ID; bounded concurrency across different operations.
- Exponential backoff with jitter and a maximum delay; persist next_attempt_at.
- Retry transport errors, timeouts, and selected transient server errors only.
- Pause for offline state, expired auth, account switch, and app lifecycle suspension.
- On resume/reconnect, reconcile all `outcome_unknown` operations before submitting queued retries.
- Never infer acceptance from a local optimistic bubble or a successful Storage upload.

## 7. Privacy and lifecycle

- Encrypt records and local media at rest using a maintained storage solution selected only after dependency/Android compatibility review.
- Keep owner partitioning in every query and transaction; local encryption does not replace server authorization.
- Logout/account switch pauses the old queue and clears in-memory plaintext; retention/deletion policy must be explicit and user-visible.
- Avoid exposing message text or media paths in logs, analytics, crash reports, or notifications.
- Define data export and account deletion behavior for queued and accepted messages separately.

## 8. Required acceptance tests (not run)

- Process death after queue persistence, after upload, during insert, and after server commit before response.
- Reconnect with duplicate worker triggers; exactly one server message remains.
- Same operation ID/same payload replays canonical row; same ID/different payload is rejected.
- Account switch while upload/insert is in flight; no cross-account submission or stale UI update.
- Membership revoked between upload and insert; no message is accepted and media is retained for safe cleanup.
- Cleanup race with concurrent message insert; referenced media is never deleted.
- Offline queue survives restart and resumes only under the matching authenticated owner.
- Retry budget exhaustion produces a visible actionable state without silent data loss.

## 9. Explicit blockers

- No authoritative migration chain in the reviewed branch to prove unique constraints, RPC semantics, RLS, or grants.
- No selected/verified encrypted local database dependency in the current snapshot; lockfile is absent.
- No durable outbox implementation or worker exists in the reviewed client.
- Image operation identity is currently not created by the caller before upload.
- No runtime tests, static scanner, Flutter analysis, CI, build, deployment, or live database changes are authorized or performed by this document.




## Implementation status — 2026-12-27

The app now persists text messages in encrypted platform secure storage, partitioned by authenticated user. Each record contains a stable client message ID, conversation ID, body, creation time, retry count, next-attempt time and last error class. The service persists before network I/O, replays due messages on app resume and every 30 seconds while the message page is active, uses exponential backoff and reconciles retries against the server's unique `(sender_id, client_message_id)` index.

The UI informs the user when a text message is safely queued. Account changes are checked before replay. The UI informs the user when a text or image message is safely queued. Image bytes are AES-256-GCM encrypted into account-specific application-support files; the key and metadata are stored in platform secure storage, with a SHA-256 integrity check after decryption. Image uploads use stable numeric client IDs as object names and upsert so retries reuse the same path. The app replays both queues on resume and while messaging is active. Arbitrary documents/video are not supported in chat uploads. The media queue still requires fresh workflow and real-device process-death/network-transition verification.


A root-level lifecycle coordinator now retries both encrypted queues on authenticated session changes, app resume and a 30-second timer even when the user is not currently on the Messages page. Account-switch checks leave the original account's queued media intact rather than reassigning or discarding it. The Messages page retains an immediate flush on entry and resume for prompt delivery.
