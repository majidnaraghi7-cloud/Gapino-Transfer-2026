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


## Real-money purchase and ledger boundary — 2026-12-27

The wallet service's `activeCoinPackages()` is a read-only catalog query. It returns package amount and displayed price/currency; this is not a checkout or receipt verification path. The inspected UI reads and displays the subscription row but has no proven provider checkout/grant flow. No payment webhook/receipt verifier, refund handler, or reconciliation worker was evidenced in the inspected branch. Do not enable paid coin credit or subscription grants from client callbacks or catalog rows. See `docs/PR10_REAL_MONEY_PAYMENTS_RECEIPTS_REFUNDS_AND_RECONCILIATION.md`.

The client request-key handoff remains partial: store purchase keys are page-memory-only, while reward/transfer callers must supply and retain keys. Server-side uniqueness and payload binding are not established. The audit now separately blocks durable idempotency until owner-scoped persistence and authoritative migration uniqueness are evidenced.

## UI call-site and purchase-result reconciliation — 2026-12-27

- A fresh review of the complete checked `lib/main.dart` found one UI call site for `purchaseStoreItem`, in `GoldStorePage._purchase`. No UI call site for `claimReward` or `transferCoins` was found. The service wrappers are therefore not evidence that reward claiming or peer-to-peer Gold transfer is available to users.
- The purchase page retains its request UUID only in `_pendingPurchaseRequestIds`, an in-memory map scoped to authenticated owner ID and item ID. It is lost when the page is disposed, recreated, or the app process ends. A retry from the same still-alive page can reuse the key; a later fresh page cannot recover that pending intent.
- `GoldStorePage._purchase` awaits the RPC result but discards the returned map. It then displays a success message if the call returns without throwing. It does not verify a canonical purchase ID, ownership/entitlement record, granted item, ledger reference, or explicit server result state. A successful RPC transport response must not be presented as confirmed item delivery until the response contract and durable ownership read path are verified.
- The reviewed `GoldRewardsPage` displays wallet balance, local game score, subscription status, transaction history, store navigation, and a link to knowledge contests. The local game score is explicitly described as device-local and not purchasable wallet currency. No reward-claim or transfer action is exposed there in the inspected source.
- The current service validates a positive transfer amount and rejects empty/self recipient IDs on the client. These checks are usability guards only; recipient eligibility, blocked-user policy, amount ceilings, rate/velocity limits, balance sufficiency, sender derivation, paired ledger writes and atomicity must be enforced by the trusted server.
- No complete authoritative wallet migration chain or SQL definitions for `purchase_store_item`, `claim_reward`, or `transfer_wallet_coins` were found in the checked repository tree. The two tracked SQL migrations concern unrelated Gold price-history RLS and owner identity; the legacy `backend/database/schema.sql` is not a valid substitute for current wallet schema evidence.
- Do not add reward/transfer UI or treat store purchase as fully delivered until RPC semantics, canonical result shapes, ledger constraints, entitlement tables, RLS/grants and replay behavior are reconciled. The next safe implementation should first establish read-only evidence for current deployed definitions, then specify response contracts and durable owner-scoped pending-operation storage before changing callers.
- This was a branch-source and repository-tree review only. No RPC was invoked, no wallet data or schema was inspected live or changed, and no tests, analyzer, app execution, CI, build, deployment or merge was performed.

## Live RPC cross-check — 2026-12-27

The live Supabase catalog confirms authenticated-only public wrappers and private SECURITY DEFINER implementations for `purchase_store_item`, `claim_reward`, `transfer_wallet_coins`, and `transfer_store_item`. The earlier repository-only note that no reward RPC definition was found is not accurate for the live project: `public.claim_reward(p_reward_key, p_request_id)` exists and the Flutter wallet service exposes `claimReward()`. The reviewed main UI still has no confirmed reward/transfer callsite, so user-facing delivery remains unverified.

Live purchase has a unique `(user_id,idempotency_key)` ledger index and performs wallet debit, inventory grant and ledger insert in one transaction. It checks idempotency before wallet locking; concurrent identical first-time requests cannot double-apply because of the unique index, but the losing request may surface a uniqueness error instead of a normalized replay response. Live coin transfer locks both wallets in deterministic order and rechecks idempotency after locking, then atomically writes paired ledger entries. Store-item gifts have a sender/idempotency unique index.

These are catalog/function-definition observations only. No RPC was invoked and no purchase/reward/transfer was performed.

## Branch-only store purchase confirmation update — 2026-12-27

- Added `SupabaseWalletService.ownsStoreItem(itemId, expectedUserId)` to read canonical `user_items` ownership under the current account and recheck the account after the query.
- Updated `GoldStorePage._purchase` to inspect the RPC `status`, accept only `success`/`already_processed`, confirm the same account, and verify that the purchased item exists in the server inventory before showing success.
- The pending request ID is removed only after ownership is confirmed; ambiguous failures retain it while the page remains alive.
- This is not durable across process death, and the server's concurrent first-request replay may still surface a unique-key error. Payment provider, receipts/refunds, and subscription entitlement lifecycle remain separate gates.
- Branch-only source change. No tests, Flutter analysis, app execution, CI, build or live purchase was run.
