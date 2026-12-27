# Gold Ledger and Purchase Consistency Review

Date: 2026-12-26
Branch: design/no-ci-completion
Source: lib/main.dart
Method: read-only static inspection of GameScore reward, persistence, history and purchase paths.

## Confirmed findings

### GOLD-01 — Reward balance and history are persisted independently
`GameScore.add()` increments the in-memory coin balance, updates the notifier, starts `_recordGoldTransaction()` without awaiting or checking its boolean result, and separately calls `_saveProgress()`. The history writer uses its own `_goldHistoryQueue`; the balance/progress writer uses `_progressSaveQueue`.
- Impact: a reward can be reflected in the displayed/in-memory balance and persist to `gapino_coins` while its corresponding history entry fails to persist, or vice versa. The history warning is separate from the general progress-save warning.
- Recommendation: represent each reward as one durable transaction with a unique idempotency key and derive or atomically update balance and ledger on the trusted server. For local-only fallback, expose partial-save state and provide a reconciliation routine; do not imply the history is a complete authoritative ledger.
- Status: CONFIRMED CROSS-STORE CONSISTENCY GAP.

### GOLD-02 — Reward path has no transaction identity or duplicate guard
`GameScore.add(int points)` accepts only a points value and has no session/event identifier. Each invocation increments total, played and coins, then records a new history item. The per-widget `_saved` flags protect the inspected Mind Room and Brain Arena completion callbacks, but they do not make the shared reward boundary idempotent for other callers or retries.
- Impact: repeated invocation of the same logical reward event can increment balance and counters more than once. This is a boundary-level robustness gap; the inspected UI guards reduce accidental repeats for those two game flows.
- Recommendation: require a stable event/session ID, reject already-processed IDs, and separate session completion from reward issuance.
- Status: CONFIRMED API DESIGN GAP; no exploit through the guarded two game callbacks established.

### GOLD-03 — Purchase uses compensating writes rather than an atomic transaction
`purchaseCosmetic()` validates the catalog ID and price, then persists the reduced coin balance, persists ownership, and persists the history entry sequentially. If a later step fails it attempts to restore prior values. Those rollback writes are themselves fallible and only set `purchaseRecoveryWarning` when they fail.
- Impact: a crash or rollback failure between writes can leave balance, ownership and history inconsistent. The code does attempt recovery, so this is not an absence of safeguards; it is a limitation of multi-key local persistence.
- Recommendation: move purchases to a server-side database transaction with ownership uniqueness and an idempotency key. Until then, retain recovery warnings and reconcile stored ownership/balance/history on next load.
- Status: CONFIRMED NON-ATOMIC LOCAL PURCHASE FLOW.

### GOLD-04 — History is intentionally capped at 100 entries
`_recordGoldTransaction()` prepends new entries and keeps only the latest 100. `loadCoins()` also cleans malformed entries and caps the restored list at 100.
- Impact: this is a bounded recent-activity list, not a complete financial/audit ledger. Older records are discarded by design.
- Recommendation: label it as recent activity in the UI; retain a durable server-side ledger if Gold has commercial or transferable value.
- Status: CONFIRMED PRODUCT SEMANTICS.

## Safeguards observed
- Purchase checks `coinsLoaded`, duplicate local ownership, catalog ID/price equality, positive price, and sufficient local balance.
- A local `_purchasingCosmetics` guard blocks overlapping cosmetic purchase attempts.
- Purchase attempts rollback balance/ownership when later writes fail and surface `purchaseRecoveryWarning` if rollback itself fails.
- `_recordGoldTransaction()` checks the `setStringList` result and surfaces `goldHistoryWarning`.
- `loadCoins()` clamps loaded coin and score values to the range 0..1,000,000,000 and attempts to persist repaired values.

## Recommended remediation order
1. Define a server-owned Gold ledger and authoritative balance before enabling purchases or transferable rewards.
2. Add idempotency keys to reward and purchase commands.
3. Make balance, ledger entry, and cosmetic ownership changes one database transaction.
4. Provide a reconciliation/read model for client display; treat local preferences as cache only.
5. Clarify in the UI that the current 100-entry history is recent activity, not a complete account statement.

## Non-actions
- No source code was modified.
- No tests, Flutter analysis, app execution, APK build, GitHub Actions workflow, or database mutation was performed.

## Live Supabase RPC review — 2026-12-27 (read-only)

The following functions and constraints were inspected from the active Supabase project using catalog reads only:
- `private.grant_gold(...)`
- `private.purchase_store_item(p_item_id, p_request_id)`
- `private.ensure_wallet(p_user_id)`
- `public.purchase_store_item(...)` wrapper
- constraints on `wallet_accounts`, `gold_transactions`, `store_items`, and `user_items`.

### LIVE-GOLD-01 — Free catalogue purchase cannot complete

`store_items.price_gold` permits zero (`CHECK price_gold >= 0`), while `gold_transactions.amount` rejects zero (`CHECK amount <> 0`). The current purchase RPC always inserts a purchase ledger row with amount `-price_gold`. Therefore, a zero-price item reaches a zero-amount ledger insert and violates the ledger constraint; the transaction rolls back, so free catalogue items cannot be acquired through this RPC.

**Required design:** branch explicitly for a zero-price item. Grant ownership atomically, but do not insert a zero-amount financial ledger entry. Record the free acquisition in a separate non-financial ownership/audit event if product reporting requires it. Do not weaken the ledger's nonzero constraint merely to accommodate free items.

### LIVE-GOLD-02 — Idempotency lookup occurs before wallet lock and is not repeated

Both `private.grant_gold` and `private.purchase_store_item` check for an existing idempotency key before locking the wallet. Neither repeats the lookup after acquiring the per-user wallet row lock.

**Grant behavior under a concurrent retry:** the wallet lock serializes balance updates, and the unique `(user_id, idempotency_key)` constraint prevents duplicate ledger rows. However, the second concurrent call can proceed using its stale pre-lock result and fail at the unique constraint rather than return the original result. This is a retry/reliability defect; the unique constraint is an important safeguard against duplicate ledger rows.

**Purchase behavior under a concurrent retry:** after the first request commits ownership, the second request may continue with its stale pre-lock idempotency result and fail with `Item already owned` rather than return the original stable success. This is not a second successful charge, but it breaks deterministic retry semantics.

**Required design:** validate request identity and payload, lock the wallet row, re-check the idempotency key after the lock, and return the stored canonical result when the same operation has already committed. Reject reuse of a key with a different operation/payload. Preserve the unique constraint as the final race-safety barrier.

### LIVE-GOLD-03 — Purchase replay does not bind request ID to item payload

The purchase function's idempotency lookup checks only `user_id` and `idempotency_key`, then returns a generic `already_processed` status. It does not confirm that the original request used the same `item_id`, nor return the original stable purchase result.

**Required design:** persist operation type, canonical request payload/hash, and the original response fields with the idempotency record (or an equivalent immutable order/command record). Same key + same payload returns the original outcome; same key + different payload is rejected.

### LIVE-GOLD-04 — Security boundary observed

The inspected internal helpers are SECURITY DEFINER with a restricted search_path. `private.grant_gold` and `private.ensure_wallet` have postgres-only execute ACLs in the inspected catalog result; `private.purchase_store_item` has authenticated execute and derives the actor from `auth.uid()`. Preserve the actor-derived identity and keep privileged grant paths inaccessible to clients.

### LIVE-GOLD-05 — Reward request ID can mark a reward claimed without crediting it

A further read-only inspection retrieved the exact definition of `private.claim_reward(p_reward_key, p_request_id)` and `private.grant_gold(...)`.

The reward function inserts a `reward_claims` row for the current user/reward/period, then calls `private.grant_gold` using the supplied request ID as the ledger idempotency key. The claim table does not store that request ID or bind it to the reward key. The grant helper checks only whether a ledger row already exists for the same user and request ID; on a hit, it returns the old `balance_after` without comparing amount, transaction type, or reference.

Consequently, if a client reuses one request ID for a different reward key in the same account, the second reward claim can be inserted successfully, while `grant_gold` treats the request as already processed and returns the earlier balance. The second claim remains recorded but receives no corresponding Gold credit. This is a confirmed logic path from the current function definitions; it was not invoked or reproduced against live data.

**Required design:** bind each idempotency key to a canonical operation and payload before creating the reward claim. The claim, idempotency record, wallet update and ledger entry must commit or roll back together. A repeated key with the same reward returns the original stable result; a repeated key with a different reward is rejected before a claim row is created. Existing legacy keys need a conservative compatibility policy because the current schema does not retain the original request payload.

### Recommended correction sequence

1. Design one transaction contract for wallet lock, idempotency re-check and payload binding, ledger, reward claim, and ownership.
2. Define a durable idempotency record bound to operation + canonical payload + stable response.
3. Add a free-item branch that grants ownership without creating a zero-value financial ledger row.
4. Review lock ordering for wallet, reward claim, and ownership rows to avoid deadlocks.
5. Produce a reviewed migration and rollback plan; inspect it against the live schema before any application.
6. Only after the separate runtime-verification hold is lifted, test concurrent same-key retries, different-payload key reuse, free-item purchase, insufficient balance, and rollback.

No SQL mutation, RPC invocation, grant change, migration, or transaction test was performed.


## Exact-function revalidation addendum — 2026-12-27

The full live definitions of `private.grant_gold`, `private.purchase_store_item`, `private.claim_reward`, and `private.ensure_wallet` were retrieved again, together with the exact table constraints. This confirms and sharpens the prior findings:

- `gold_transactions` has `UNIQUE (user_id, idempotency_key)`, `CHECK (amount <> 0)`, and nonnegative `balance_after`; `wallet_accounts` has one row per user and nonnegative balance; `user_items` has `PRIMARY KEY (user_id,item_id)`; `reward_claims` has `UNIQUE (user_id,reward_id,period_key)` and requires positive `gold_amount`; `store_items.price_gold` allows zero.
- `private.grant_gold` checks only the user/key pair before `ensure_wallet` and `SELECT ... FOR UPDATE`; on a hit it returns the old `balance_after` without comparing `p_amount`, transaction type, description, or reference. A reused key with a different credit payload is therefore silently treated as the earlier grant. Under concurrent same-key requests the unique ledger constraint prevents duplicate rows, but the losing request can raise a unique violation instead of returning the canonical result.
- `private.purchase_store_item` checks the key before loading the item or locking the wallet, then checks ownership after the wallet lock. It does not bind the key to `p_item_id` and does not re-check after locking. Its zero-price branch is incompatible with the nonzero ledger constraint as already described.
- `private.claim_reward` creates the unique period claim before calling `grant_gold`. Because the claim does not store the request ID, a reused ID that already exists in the user's ledger can cause the helper to return an unrelated earlier balance without raising; the new reward claim then commits without its credit. This differs from an exception path, where PostgreSQL transaction rollback would undo the claim.

### Migration-design requirements (proposal only; not applied)

1. Introduce a durable idempotency record keyed by `(user_id, request_id)` with operation name, canonical payload (or collision-resistant payload hash plus canonical fields), completion status, and stable response. A duplicate key with a different operation or payload must raise a clear conflict.
2. Acquire the wallet row lock before the final idempotency decision, then re-check under the lock. Keep the unique constraint as the final guard. For operations that can exist before a wallet, establish and document a single lock order.
3. Make reward claim + ledger credit + wallet balance update one atomic transaction, with the request ID bound to the reward key and amount before the claim insert.
4. For a zero-cost item, grant `user_items` ownership without a zero-amount row in `gold_transactions`; if needed, record a separate non-financial acquisition event.
5. Return the original stable result for same-key/same-payload retries; reject same-key/different-payload requests. Define a safe migration policy for old ledger keys that lack payload metadata.
6. Before applying anything, capture exact live definitions, grants, constraints, indexes, dependencies, and a backup/rollback plan. The repository still lacks the exact historical migration SQL stream, so do not claim a replayable migration baseline or invent migration versions.

No DDL, DML, RPC invocation, transaction simulation, or production mutation was performed during this revalidation.


## Flutter-to-server Gold integration boundary — 2026-12-27

A fresh static read of the active review-branch `lib/main.dart` confirms that the game-facing Gold balance is still local-only:

- `GameScore.loadCoins()` reads `gapino_coins`, history, owned cosmetics, and equipped styles from `SharedPreferences`.
- `GameScore.add(int points)` increments the local coin count and immediately updates the UI, then starts a local history write and local progress save. The public reward boundary accepts no stable event/session ID and does not call the Supabase reward RPC.
- `GameScore.purchaseCosmetic()` deducts the local balance and persists ownership/history through separate `SharedPreferences` writes with compensating rollback. It does not call the live `private.purchase_store_item`/public wrapper and does not create server-side `user_items` ownership.
- `GameScore._saveProgress()` also writes the local `gapino_coins` and `gapino_owned_cosmetics` cache. This can overwrite or diverge from any future server-synced state unless migration ownership is clearly defined.

**Release implication:** the live Supabase wallet/ledger and the current in-app game currency are separate systems. Do not describe the current local coin balance as server-authoritative, transferable, secure against device-local modification, or commercially redeemable. Before connecting the two, define a migration policy for existing local balances and ownership, decide whether old local balances are reset/converted/kept as non-monetary progress, and make the server ledger authoritative for every reward and purchase. Avoid a partial hybrid where both local and server balances can independently grant spendable value.

No local currency behavior was changed in this pass because replacing it safely requires a complete account migration, offline policy, reward idempotency contract, and UX decision. No runtime tests or database writes were performed.
