# PR #9 — Gold wallet ledger and purchase idempotency contract

**Status:** design contract only — no SQL or payment integration changed  
**Date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`

## Current client behavior observed

`lib/services/supabase_wallet_service.dart` reads wallet balance, transaction history, store catalog, coin packages and subscription state. Mutations call:

- `purchase_store_item(p_item_id, p_request_id)`
- `claim_reward(p_reward_key, p_request_id)`
- `transfer_wallet_coins(p_recipient_id, p_amount, p_request_id)`

The client generates a fresh random UUID inside each method invocation. That protects uniqueness of an individual request, but it does **not** make a user retry idempotent: calling the method again after a timeout generates a different request ID. If the first operation committed but its response was lost, a retry may be treated as a second purchase, reward claim, or transfer unless the server has additional business uniqueness constraints.

The current client also checks account identity after each RPC. That prevents returning an old result into a newly active account's UI, but cannot undo a mutation already committed by the server.

## Required server-side ledger invariants

1. Gold balance is server-authoritative. Never accept a client-supplied resulting balance, transaction owner, grant source, price, or transaction type as authoritative.
2. Every balance mutation and matching ledger row must commit in one database transaction.
3. Enforce non-negative balance where product rules require it, with row-level locking or an equivalent concurrency-safe atomic update.
4. Every transaction records immutable owner, signed amount, transaction type, balance-after, server timestamp, source/reference, and request id.
5. The ledger must be append-only for ordinary clients. Corrections use explicit compensating transactions, never silent edits/deletes.
6. A user can read only their own wallet and ledger rows; server functions derive caller identity from `auth.uid()`.
7. Server code validates item availability, price, reward eligibility, transfer limits, recipient eligibility, self-transfer, and all business rules at commit time.
8. Concurrent spends/transfers cannot overspend or create inconsistent balance-after values.

## Idempotency contract

- The client creates one request UUID for one user intent and retains it until the outcome is resolved.
- All retries for that same intent reuse the same UUID and identical immutable payload.
- Server uniqueness is scoped to authenticated caller and operation/request UUID.
- Same request UUID + same payload returns the original canonical result without applying a second ledger mutation.
- Same request UUID + different payload returns a conflict.
- A lost response after commit can be reconciled by replaying the same request UUID.
- A new UUID is created only for a genuinely new user action, not because a previous response timed out.

Current `SupabaseWalletService` does not persist pending request IDs across invocations. Do not describe the current random-per-call implementation as retry-safe.

## Operation-specific requirements

### Store item purchase

- Lock or atomically debit the buyer's wallet.
- Read active SKU and authoritative price from the database inside the transaction.
- Record purchase ownership/entitlement and ledger debit atomically.
- Enforce one-time or repeat-purchase rules from server-side SKU configuration.
- Return the canonical purchase and ledger transaction on replay.

### Reward claim

- Validate reward definition, active period, eligibility and claim limits on the server.
- Enforce a unique claim key per user/reward/period as appropriate.
- Insert claim record, credit wallet and ledger row atomically.
- Replaying the same request returns the original claim; a second distinct request must still be rejected if the reward is one-time.

### Transfer

- Derive sender from `auth.uid()`; never trust a sender ID supplied by the client.
- Validate recipient and transfer limits on the server.
- Lock both wallet rows in deterministic order to avoid deadlocks.
- Debit sender, credit recipient and insert paired ledger entries in one transaction.
- Reject self-transfer, blocked/ineligible recipients and insufficient funds.
- Enforce idempotency across the complete transfer pair.

### Coin package / paid purchase

- A client-visible `price_irr` is catalog display data, not proof of payment.
- Never credit paid coins based solely on a client callback or client-supplied receipt status.
- Verify provider receipts/tokens server-side, bind provider transaction IDs uniquely, and credit exactly once.
- Keep payment reconciliation, refunds, chargebacks and audit evidence separate from ordinary Gold store-item purchase.
- Do not infer a subscription grant from a client-visible package row.

## Required evidence before implementation

The repository does not contain the complete live Supabase migration chain or exact definitions of the three wallet RPCs. Before changing client behavior or writing SQL, obtain and reconcile:

- wallet account constraints, ledger table, foreign keys, indexes and triggers;
- exact RPC bodies, ownership checks, grants and fixed search paths;
- request-id uniqueness and payload binding;
- store item purchase entitlement tables and repeat-purchase rules;
- reward definitions, claim history and period semantics;
- payment provider integration and verified receipt workflow;
- refund/reversal and reconciliation procedures.

Do not infer correctness from the Flutter method names or the legacy PHP wallet schema.

## Client follow-up after server contract is proven

- Persist a pending operation UUID and immutable payload for each intent until the server outcome is known.
- Partition pending actions by authenticated owner.
- Show a pending/uncertain state after timeouts; do not invite a second fresh purchase/transfer as if the first definitely failed.
- Reconcile using the same request ID and provide the canonical server result.
- Clear pending intent only after confirmed completion or explicit safe cancellation.

## Acceptance criteria

Test concurrent purchases/transfers, insufficient funds, duplicate same-payload replay, same-ID payload conflict, lost response after commit, account switch during RPC, reward double claim, provider receipt replay, refund/chargeback, and ledger reconciliation. Testing remains gated by explicit authorization.

## Non-actions

This contract adds no client code, SQL, RPC, payment provider, live schema, wallet balance, ledger row, test, build, deployment or release.


## Source reconciliation addendum — 2026-12-27

The current unified-repair branch supersedes the earlier per-call UUID description in this document: `SupabaseWalletService` now accepts optional caller-supplied request IDs for store purchase, reward claim and transfer, validates and forwards them to the corresponding RPCs. The Gold Store page retains a key scoped by authenticated owner and item only in page memory. It is not durable across app restart/page recreation; reward and transfer UI callers still need to retain their own IDs. Server uniqueness, payload binding, transaction atomicity and canonical replay remain unverified because the complete authoritative migration history and RPC bodies are not available in this branch snapshot.

The service reads active coin package catalog values including `price_irr` and reads a subscription row; the reviewed UI only displays subscription status. No coin package checkout, provider receipt verification, webhook, restore flow, refund/chargeback processing or payment reconciliation integration was evidenced in the inspected client/server source. Catalog price is not payment proof. Real-money checkout and automatic credit must remain disabled until the trusted payment contract in `docs/PR10_REAL_MONEY_PAYMENTS_RECEIPTS_REFUNDS_AND_RECONCILIATION.md` is implemented and verified.


## Store entitlement and ownership follow-up
The current branch proves catalog display and a client call to `purchase_store_item`, but does not prove a durable owner inventory, entitlement read path, atomic purchase grant or the deployed RPC's failure semantics. The store UI currently ignores the returned result map and shows success if the call returns without throwing. Do not interpret this as proof of item delivery. See `docs/PR10_STORE_OWNERSHIP_ENTITLEMENTS_AND_INVENTORY_SECURITY.md` for the required ownership, inventory, consumption and revocation contract.


## Reward claims and peer-to-peer transfer follow-up
The service wrappers for `claim_reward` and `transfer_wallet_coins` exist and accept request IDs, but no UI/caller integration was found in the reviewed Dart files. If omitted, the service creates a fresh ID, and no durable retry store is evidenced. Server RPC bodies, reward eligibility/uniqueness, transfer atomicity, paired ledger constraints and recipient policy are not established by the repository snapshot. See `docs/PR10_REWARD_CLAIMS_AND_GOLD_TRANSFERS_SECURITY.md`; do not enable either action until deployed migrations and server behavior are reconciled.
