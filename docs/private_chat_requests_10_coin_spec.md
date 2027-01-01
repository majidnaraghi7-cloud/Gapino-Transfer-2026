# Private chat request gate — implementation notes

## Approved product rule
- Each account may send 6 new private-chat requests free per Tehran calendar day.
- From the 7th new request onward, each new request costs exactly 10 coins.
- The charge applies to the request itself, not to accepting it or continuing an existing conversation.
- An existing direct conversation is returned without a new request or charge.
- A pending request is not duplicated or charged again.
- A conversation is created only after the recipient accepts.

## Implementation in this branch
- `supabase/migrations/20270101030000_private_chat_requests_10_coin_gate.sql`
  - Adds an immutable, participant-readable request record.
  - Adds atomic send, accept and decline RPCs.
  - Notifies the recipient when a request arrives and the sender when it is accepted or declined, using the existing push-notification outbox.
  - Serializes sender quota and wallet operations.
  - Captures the quota timestamp with `clock_timestamp()` after the wallet lock is acquired, so a transaction waiting across Tehran midnight is counted in the correct day.
  - Revokes all direct table privileges from `PUBLIC`, `anon`, and `authenticated`, then grants authenticated users read-only access subject to participant RLS.
  - Requires explicit client confirmation before a paid request is recorded.
  - Uses a unique idempotency key and the existing wallet ledger trigger.
  - Adds the `chat_request` ledger transaction type and deducts bonus coins before purchased coins, matching the existing wallet spend order.
  - Removes client permission to create a direct conversation by adding the other user as a member. Group membership paths are preserved.
- `lib/services/chat_service.dart`
  - Routes private chat initiation through the request RPC.
  - Persists one idempotency key per signed-in account and recipient on-device; it retains the key on network errors and while charge confirmation is pending, then clears it only after a definitive server response. This makes retries recover the same request even if it was accepted or declined before the retry.
  - Exposes incoming-request, accept and decline operations.
- `lib/widgets/online_chat_page.dart`
  - Confirms the 10-coin charge before resubmitting a paid request.
  - Shows incoming requests and lets the recipient accept or decline.

## Important safety boundary
This is a source-branch implementation only. It has not been applied to the live Supabase project. The current GitHub source tree contains only one migration file while the live project reports a much larger migration ledger. Do not deploy this migration or run `supabase db push` until the complete migration history has been reconciled and a disposable/staging database has passed the migration and rollback tests.

## Required validation before production
1. Reconcile all migration files with the live migration ledger; verify the actual schema snapshot.
2. Apply the migration to a disposable database matching the live schema.
3. Test free requests 1–6, paid request 7, 10-coin deduction, insufficient balance, and bonus-before-purchased deduction.
4. Test concurrent sends from one account to different recipients; no more than six free requests may be granted in the daily window.
5. Test retry with the same idempotency key; exactly one request and at most one debit must exist.
6. Test that the recipient sees the pending request but cannot read messages or join the conversation before acceptance.
7. Test accept/decline races, blocked users, private/non-discoverable profiles, duplicate pending requests, and already-existing conversations.
8. Verify RLS prevents clients from inserting a second direct-conversation member or invoking the legacy direct-conversation RPC.
9. Run Flutter analysis/tests and validate the request/accept/decline flow on Android before any production rollout.

## Time window
The daily quota resets at 00:00 in the Asia/Tehran timezone. This avoids dependence on the database server's UTC date and aligns the daily counter with the app's primary locale.
