# Wallet client idempotency key handoff

**Status: branch-only client improvement; server semantics remain unverified.**

## Change

The wallet service now accepts an optional caller-supplied UUID request key for:

- `purchaseStoreItem`
- `claimReward`
- `transferCoins`

When supplied, the key is validated and forwarded unchanged as `p_request_id`. When omitted, the previous behavior remains: a new random UUID is generated for that call. The service exposes `createRequestId()` so a caller can create a key before the first request and retain it for retries.

The Gold Store page now keeps a purchase key in its in-memory state, scoped by authenticated user ID and item ID. If a request fails ambiguously (for example, the server may have committed but the response was lost), another attempt from the same still-open page reuses the same key. On a confirmed RPC success, the pending key is cleared.

## Important limits

- The key is held only in page memory. It does not survive process termination, app restart, or leaving/recreating the page.
- Existing reward and transfer callers must explicitly retain and pass a key to benefit from retry reuse.
- This change does **not** prove the deployed RPCs implement idempotency. The server must atomically bind actor + operation + payload to the request ID, return the original result for an exact replay, and reject reuse with a different payload.
- No SQL, RPC body, ledger, balance, payment flow, or live Supabase setting was changed.
- No tests, analyzer, app execution, CI workflow, or build was run.

## Next server prerequisites

Reconcile the authoritative wallet migration history and deployed definitions for `purchase_store_item`, `claim_reward`, and `transfer_wallet_coins`; confirm request-ID uniqueness scope, payload conflict behavior, transaction atomicity, authorization, and ledger constraints. Only then implement and verify server-side replay semantics.


## Source integrity correction — 2026-12-27
A full-file review found that the earlier wallet request-ID edits had left malformed and duplicated method fragments in the service file. The service tail has now been replaced as a complete section. The file contains exactly one resolver and one definition each for purchase, reward claim, and transfer; all three RPC calls pass the resolved request ID. The purchase UI continues to pass its retained per-account/per-item key. Reward and transfer callers must still retain and pass their own key explicitly. This is a fetch-back/source-text inspection only; no Dart analyzer, tests, build, RPC call, or live database verification was run. Server idempotency remains unproven.
