# Reward claims and Gold transfers: security and idempotency contract

**Status:** source audit and design contract only. No live wallet, reward, transfer, database, or account state was changed.

## 1. Confirmed branch baseline

- `SupabaseWalletService.claimReward(rewardKey, requestId)` calls `claim_reward` and forwards a resolved request UUID.
- `SupabaseWalletService.transferCoins(recipientId, amount, requestId)` validates a positive amount, rejects an empty or self recipient ID, calls `transfer_wallet_coins` and forwards a resolved request UUID.
- Both methods capture the authenticated owner and verify that the same account remains active after the RPC returns.
- If a caller omits its request ID, the service generates a new one. Safe retries therefore require the caller to persist and reuse the same ID and immutable payload.
- No `claimReward(` or `transferCoins(` call site was found in the reviewed `lib/main.dart`. No reward-claim or Gold-transfer UI integration was evidenced in the inspected Dart files.
- GitHub code searches in the branch found no SQL definitions or schema declarations for `claim_reward`, `transfer_wallet_coins`, reward claims, or transfer records. The repository's current Supabase SQL files are not a complete authoritative deployed migration history.
- Therefore the exact server behavior, eligibility rules, request-key uniqueness, ledger atomicity, RLS, recipient authorization and abuse controls remain unverified. Absence in this branch does not prove absence in a legacy or external backend.

## 2. Reward campaign and claim model

Every reward must be a server-defined campaign with immutable or versioned rules:
- stable reward key and campaign/version ID;
- eligibility window and server-time boundaries;
- eligible audience and account status;
- claim limit per account and global inventory/stock limit if applicable;
- reward type and exact amount/item grant;
- source, funding/issuance budget and expiration;
- fraud/rate-limit policy and revocation/refund treatment.

The client may display eligibility hints but cannot decide eligibility, amount, claim count, campaign state or remaining stock. The server derives the claimant from `auth.uid()`, validates the campaign and computes the grant.

For one-time claims, enforce a database unique key such as (authenticated user, campaign/version, reward key) or the canonical business key selected after schema review. For limited global supply, use atomic conditional allocation/row locking. Never implement “check if claimed, then insert” as two independent client requests.

## 3. Atomic reward claim

A claim transaction must:
1. derive the user from authenticated server context;
2. load and lock the active campaign/version;
3. validate account status, eligibility, time window, per-user limits and global stock;
4. enforce actor + request ID + canonical payload idempotency;
5. insert the unique claim record;
6. append the exact wallet ledger credit or create the corresponding item entitlement;
7. update/derive balance and stock atomically;
8. record audit/source references and return a canonical claim result.

A replay with the same request ID and same payload returns the original result. Same request ID with a different reward/campaign payload conflicts. A fresh request ID must not bypass one-time or campaign claim limits. Failure at any step must not leave a partial claim, credit or stock decrement.

## 4. Gold transfer model

- The sender is always derived from `auth.uid()`; the client cannot nominate a different sender.
- Recipient identity must resolve to an eligible, active account. Define whether transfers to blocked, suspended, deleted, private, minor, or otherwise restricted accounts are forbidden according to product policy and applicable rules.
- Reject self-transfer, zero/negative amount, amount above server limits, unsupported currency, insufficient available balance and prohibited recipient.
- Apply server-side daily/weekly limits, velocity limits, new-account restrictions, anti-abuse review and risk holds.
- Do not reveal whether an arbitrary account ID exists through detailed error differences. Use a privacy-safe recipient resolution flow.
- Never accept client-provided sender ID, sender balance, recipient balance, ledger balance-after, fee, transfer status or privilege flag as authority.

## 5. Atomic double-entry transfer

In one database transaction:
1. authenticate and derive sender;
2. validate recipient and transfer eligibility;
3. lock or atomically conditionally debit sender's available balance;
4. append immutable sender debit ledger entry;
5. append matching recipient credit ledger entry;
6. record one canonical transfer with sender, recipient, amount, currency, fee and request identity;
7. bind both ledger entries to the transfer ID;
8. update/derive both balances and record audit metadata;
9. commit all or none.

The debit and credit must balance, including any explicitly defined fee account. A transfer must never create value, debit only one side, credit twice or be partially visible. The recipient's credit and sender's debit should become visible consistently after commit.

## 6. Idempotency and durable retry

For both reward claims and transfers, use a durable owner-scoped pending-operation record containing:
- stable request UUID;
- authenticated owner ID;
- operation type and immutable canonical payload;
- created/updated time and operation state;
- server operation/claim/transfer ID once resolved.

The server enforces uniqueness for actor + operation + request ID and binds the key to a canonical payload hash. Same key/same payload returns the original canonical result; same key/different payload is rejected. Keep the pending intent after timeout/ambiguous response and query or replay with the same key. Do not silently generate a new key after a network error.

The current service accepts IDs but does not persist them. It is not a durable retry system. Account switching must isolate pending operations and must never replay a previous user's claim or transfer under a new session.

## 7. Ledger, audit and reversals

- Every reward credit and transfer debit/credit must have immutable source-linked ledger rows.
- Do not update or delete financial history to “fix” mistakes. Use explicit compensating entries and reason-coded audit events.
- Reward reversal must follow a documented campaign correction policy; transfer reversal requires an explicit authorized workflow and must account for already-spent recipient value.
- Support/admin manual adjustments require least privilege, strong re-authentication, reason codes, audit and dual approval for material amounts.
- Never permit client-side RPC access to administrative credit, debit, reversal or campaign-management functions.
- Ensure wallet transaction history is private to its owner and recipient, with any support access separately audited.

## 8. UI and privacy requirements

- Add explicit reward claim and transfer screens only after server contracts are proven.
- Show campaign terms, amount, eligibility and expiry from trusted server data.
- Confirm recipient identity safely before transfer; avoid exposing private profile fields.
- Distinguish pending, confirmed, rejected, expired and review-required states. Do not display success based only on an RPC returning a map or a client callback.
- On account switch/sign-out, clear visible wallet state and isolate pending operations.
- Rate-limit UI actions for usability, but treat server-side rate limiting as the security boundary.
- Notifications must not leak sender/recipient balances or sensitive reward eligibility.

## 9. Acceptance scenarios (not run)

- Same reward request replay credits once and returns the same claim.
- Fresh request ID cannot bypass one-time reward eligibility.
- Concurrent claims for a limited campaign never exceed supply.
- Ineligible, expired, suspended or blocked claimants receive no grant.
- Same request ID with changed reward or payload is rejected.
- Same transfer request replay produces one debit and one credit.
- Concurrent transfers cannot overdraw the sender.
- Sender debit and recipient credit commit together or neither commits.
- Self-transfer, negative amount, zero amount and prohibited recipient are rejected.
- Cross-account replay cannot claim or transfer for the prior account.
- Client cannot alter amount, fee, sender, balance-after or ledger references.
- Refund/reversal is append-only and cannot reverse more value than the original event.
- Reconciliation detects unmatched transfer debit/credit and duplicate reward credits.
- Ambiguous network outcome is recoverable using the original durable request ID.

## 10. Explicit non-claims

No reward or transfer UI, service callsite, SQL schema, RPC body, RLS policy, ledger row, campaign, balance or live account was changed. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.
