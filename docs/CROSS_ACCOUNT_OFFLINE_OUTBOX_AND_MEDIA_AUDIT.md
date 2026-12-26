# Gapino — Cross-account, Offline Outbox and Media Delivery Static Audit

Date: 2026-12-27
Branch: `fix/gapino-update-story-duplicate-2026-12-27`
Method: static review of current Flutter source only. No runtime, test, database, or provider operation.

## 1. Profile update session race

`ApiService.me()` now snapshots the Supabase user ID and checks it after profile reads/upserts. The same guard was missing in `updateProfile()`: it captured the initiating user ID for the database filter, but read the current Supabase user only after the asynchronous update and then assigned the returned row to the global `currentUser`. An account switch during the request could therefore make the in-memory profile cache combine the previous account's row with the newly active account's phone metadata.

The review branch now snapshots the user before the update, rejects a mismatch before issuing the update, and calls `_ensureSameAuthUser(userId)` after the response before updating `currentUser`. This is a client-side stale-state guard; database RLS remains the authority for row ownership.

## 2. Text outbox — current behavior and remaining risks

- Text messages are queued in encrypted Flutter secure storage under one device-wide key, `gapino_outbox`.
- Each queued item carries an `owner_id`; flush skips entries for other accounts and retains them.
- Queue writes use an in-process write lock, cap the queue at 100, and attach a client message ID.
- Flush uses an upsert conflict key of `sender_id,client_message_id` and ignores duplicates.
- The outbox is not partitioned by account at the storage-key level. This is not currently an authorization bypass because each item is tagged and filtered, but it increases cross-account data-retention and shared-device privacy complexity.
- Logout currently signs out and clears `currentUser` only; it does not explicitly clear, partition, or present the prior account's pending outbox/cache state. Do not silently delete pending messages: define a user-visible retention/discard policy first.
- The flush loop snapshots the owner once. A session switch during a long flush should be handled explicitly and tested before production release. The current row-level policies and sender ownership checks remain essential.

## 3. Image delivery is online-only

Private and group image send currently:
1. Uploads bytes directly to the private `chat-attachments` bucket.
2. Inserts a message row referencing the uploaded path.
3. Removes the uploaded object if message insertion fails.

Unlike text, image bytes and retry metadata are not placed in the offline outbox. The UI catches the failure and shows an error. Therefore offline image send/retry is not implemented. A safe implementation requires a bounded, account-scoped durable media queue, stable client message IDs, upload state, retry/backoff, cancellation, local-file lifecycle, cleanup of orphaned uploads, and reconciliation after account switching. The design must not persist unbounded image bytes in secure key-value storage; use app-private file storage with encryption/retention decisions and keep only metadata in secure storage.

## 4. Image-send uncertain-commit hazard

The current image flow deletes the uploaded Storage object whenever the subsequent message-row insert throws. A transport timeout can occur after Postgres has committed the message but before the client receives confirmation. In that case the catch path may delete an object that a committed message row already references, leaving a broken attachment. This is a classic uncertain-outcome case; it is not safe to treat every client-side insert exception as proof of server rollback.

Before changing this path, use a stable client-generated message ID and a server-enforced unique idempotency key. On an uncertain insert result, query/reconcile the message by the same sender and client ID before deciding whether the uploaded object is orphaned. Cleanup must be ownership-checked and delayed until the message outcome is known. Add a bounded orphan-cleanup process for uploads that are confirmed unreferenced; do not delete on ambiguous transport errors.

## 4. Message cache and notification boundaries

- Conversation message caches use account-scoped key names and are bounded to 200 messages per conversation.
- In-app notifications are fetched from the server and refreshed through a user-filtered Postgres Changes subscription.
- This is not OS push delivery. Device token registration, notification permission lifecycle, provider delivery worker, retries and invalid-token cleanup remain separate implementation work.
- Realtime subscriptions are removed when the page is disposed. Account-switch behavior while a page remains mounted should be covered in the eventual test plan.

## 5. Older-message pagination cursor mismatch — fixed in this branch

The shared API page loader returns its continuation cursor with keys `before_created_at` and `before_id`. Both conversation and room pages previously read `created_at` and `id`, so their older-message loaders treated a valid cursor as empty and disabled pagination. Both UI readers now consume the exact returned keys. This is a source-level correction only; runtime behavior remains untested under the owner's hold.

## 5. Priority remediation sequence

1. Preserve the profile update stale-session guard and the older-message cursor-key fix added in this branch.
2. Design a per-account outbox namespace and safe legacy-key migration; preserve existing pending items and never reassign one account's items to another.
3. Make flush session-aware between each network operation and serialize queue reconciliation against concurrent enqueues.
4. Implement image retry with app-private durable files, bounded storage, stable idempotency IDs, uncertain-commit reconciliation and safe orphan cleanup.
5. Define logout/account-switch behavior for pending messages and local caches, including explicit user messaging where data may be discarded.
6. Implement OS push only after device registration, consent, server-side fan-out and privacy/block re-checks are ready.
7. Test duplicate retries, session switching, offline-to-online transitions, upload interruption, orphan cleanup and queue corruption only after the owner lifts the testing hold.

## 6. Non-actions

No Supabase SQL, RLS, grants, Auth settings, Storage policies, buckets, Edge Functions, provider credentials, or live data were changed. No tests, Flutter analysis, app execution, PHP/Composer commands, CI workflows, or APK/AAB builds were run. This document records static source findings and proposed work only.


## 7. Offline outbox account-switch reconciliation — hardened in this branch

A further static review found that queue reconciliation tracked completed items by client_message_id alone and did not stop the flush loop when the authenticated account changed during asynchronous work. Since the outbox is device-wide, the completion identity now combines owner_id and client_message_id, and the flush loop stops processing the original account's remaining items after detecting a session switch. It preserves unprocessed items and only removes an item after its upsert is confirmed, using the composite identity during merge.

A failed/ambiguous upsert still leaves the item queued so the existing server-side unique key can reconcile a retry. This is a source-level mitigation, not proof of correct runtime behavior; the queue remains device-wide and the legacy logout-retention policy is unchanged. Account-switch, concurrent enqueue, uncertain-commit and duplicate-retry tests remain required after the verification hold is lifted.
