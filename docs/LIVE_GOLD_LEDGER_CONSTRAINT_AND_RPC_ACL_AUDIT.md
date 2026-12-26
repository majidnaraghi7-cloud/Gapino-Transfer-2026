# Live Gold Ledger, Constraints and RPC ACL Audit

- Date: 2026-12-26
- Project: Gapino Supabase project `jibcjtvvzkixdcxzpzkm`
- Scope: read-only inspection of live PostgreSQL catalogs, RLS policies, effective table privileges, function ACLs, trigger definitions and function source.
- Branch context: repository documentation only on `design/no-ci-completion`.
- No RPC was invoked. No table data was read or changed. No DDL, DML, GRANT/REVOKE, migration, test, app execution, workflow or APK build was performed.

## 1. Executive findings

The live wallet and Gold model has a sensible server-authoritative outline: authenticated users can read only their own wallet/ledger/claims/items, while direct client DML on these financial tables is not granted. Gold credits and purchases are performed through narrowly exposed RPC entry points; internal wallet/credit helpers are not executable by authenticated users.

However, the source review identifies important correctness gaps that should be addressed before financial features are enabled:

1. **Zero-price store items cannot complete the current purchase RPC.** `store_items.price_gold` permits zero, but `gold_transactions.amount` rejects zero. The purchase function always inserts a purchase ledger row with `-price_gold`; a free item therefore attempts to insert amount zero and violates the ledger CHECK. Since the RPC call is transactional, preceding wallet/ownership changes in that call roll back when the insert fails. This is a deterministic schema/function contract mismatch, not a live test.
2. **Credit idempotency is not payload-bound.** `private.grant_gold` returns the previous balance for any existing (user_id, idempotency_key) without confirming that amount, transaction type, reference and canonical request match. A reused key for a different reward/credit can therefore be treated as an already-applied credit even though the new operation did not create its expected credit.
3. **Reward claim and credit idempotency are not the same key contract.** `claim_reward` first creates a unique claim by user/reward/period, then calls `grant_gold`. If the same request UUID is reused for a different reward for the same user, the second claim may be inserted but the Gold helper may return the earlier transaction balance for the reused key. The outer function can then return a success-shaped result without crediting the second reward. The exact failure depends on request sequence; no function was invoked.
4. **Concurrent duplicate credit/purchase requests have a race.** Both implementations perform an idempotency lookup before taking the wallet row lock and do not re-check after acquiring it. The unique ledger index prevents duplicate rows, but a concurrent same-key request may fail with a uniqueness error instead of returning the first successful result.
5. **Purchase replay is not a stable result replay.** A previously used purchase request key returns only `already_processed`; it does not verify that the retry has the same item payload or return the original purchase result.
6. **No standalone index exists on `reward_claims.reward_id`.** The composite unique index starts with `user_id`, so it does not provide a leading-key access path for reward_id-only lookups/FK maintenance. The platform performance advisor independently reported this unindexed FK. Evaluate workload and query plans before adding an index; do not make a database change during this audit.
7. **The ledger immutability trigger protects UPDATE/DELETE.** This is a positive safeguard. It does not by itself prove every privileged service path is append-only, and TRUNCATE is not a row-level UPDATE/DELETE event. Effective table privileges for service_role remain broad and must be restricted to trusted server-side use.

## 2. Live financial tables and constraints

### 2.1 `public.wallet_accounts`

- Columns: `user_id uuid NOT NULL`, `balance bigint NOT NULL DEFAULT 0`, `updated_at timestamptz NOT NULL DEFAULT now()`.
- Primary/unique key: `user_id`.
- Foreign key: `user_id → profiles(id) ON DELETE CASCADE`.
- Check: `balance >= 0`.
- RLS enabled; authenticated SELECT policy is `user_id = auth.uid()`.
- Effective table privileges: authenticated has SELECT only; no INSERT/UPDATE/DELETE/TRUNCATE/TRIGGER/REFERENCES. anon has no listed table privileges.
- A profile AFTER INSERT trigger `profiles_create_wallet` calls `private.create_profile_wallet()`, which inserts a zero-balance wallet with conflict-ignore. The helper is SECURITY DEFINER, owned by postgres, pinned search_path and EXECUTE restricted to postgres.

### 2.2 `public.gold_transactions`

- Columns include user, signed amount, balance_after, transaction_type, description, optional reference_id and optional idempotency_key.
- Checks: amount must be nonzero; balance_after must be nonnegative; description length ≤200; transaction_type is one of reward/purchase/refund/admin_adjustment.
- Unique index/constraint: `(user_id, idempotency_key)`. Because idempotency_key is nullable, the unique index permits multiple NULL keys; reviewed credit/purchase functions require a non-null request key.
- User/time index: `(user_id, created_at DESC)`.
- FK: user_id references profiles(id) ON DELETE CASCADE.
- RLS enabled; authenticated SELECT is owner-only. Authenticated has SELECT only, no direct DML.
- Trigger `gold_transactions_immutable` runs BEFORE UPDATE OR DELETE and calls a trigger function that raises an exception. This protects ordinary row mutation, but is not a substitute for controlling privileged table-level operations and server credentials.

### 2.3 `public.reward_claims`

- Columns: user_id, reward_id, period_key, gold_amount, created_at.
- Unique key: `(user_id, reward_id, period_key)`, preventing duplicate claims for the same reward period.
- Checks: gold_amount > 0.
- FKs: user_id → profiles(id) ON DELETE CASCADE; reward_id → reward_definitions(id) ON DELETE RESTRICT.
- Indexes: primary key; `(user_id, created_at DESC)`; composite unique key above.
- RLS enabled; authenticated SELECT owner-only; authenticated has no direct DML.
- The separate reward_id FK has no leading reward_id index. Confirm advisor/query workload before adding one.

### 2.4 `public.reward_definitions`

- Unique reward_key; gold_amount > 0; claim_period constrained to once/daily/weekly; title length 1–100; description length ≤300.
- RLS enabled; authenticated SELECT policy exposes active definitions only; authenticated has SELECT only.
- Catalog changes are not client-writable through the inspected table grants.

### 2.5 `public.store_items`

- Unique SKU; categories constrained to frame/badge/title/theme/cosmetic; price_gold >= 0; title length 1–80; description length ≤500.
- RLS enabled; authenticated SELECT policy exposes active items only; authenticated has SELECT only.
- **Mismatch:** zero is a permitted catalog price, but the ledger disallows a zero amount. The RPC currently records every purchase as a negative price amount, so zero-price purchase cannot satisfy the ledger constraint.

### 2.6 `public.user_items`

- Primary key `(user_id, item_id)`, so each user can own an item once.
- FK item_id → store_items(id) ON DELETE RESTRICT; user_id → profiles(id) ON DELETE CASCADE.
- source constrained to purchase/reward/admin.
- Supporting index `(item_id, user_id)`.
- RLS enabled; authenticated SELECT owner-only; authenticated has no direct DML.

## 3. Function ownership, security mode and EXECUTE ACL

The reviewed function definitions are owned by postgres and pin `search_path` to `pg_catalog, pg_temp` for private implementations.

| Function | Security mode | EXECUTE roles observed | Assessment |
|---|---|---|---|
| `public.claim_reward(text, uuid)` | SECURITY INVOKER | authenticated, postgres | Intended public RPC wrapper; delegates to private implementation |
| `public.purchase_store_item(uuid, uuid)` | SECURITY INVOKER | authenticated, postgres | Intended public RPC wrapper; delegates to private implementation |
| `private.claim_reward(text, uuid)` | SECURITY DEFINER | authenticated, postgres | Auth actor derived from auth.uid(); callable by authenticated |
| `private.purchase_store_item(uuid, uuid)` | SECURITY DEFINER | authenticated, postgres | Auth actor derived from auth.uid(); callable by authenticated |
| `private.grant_gold(...)` | SECURITY DEFINER | postgres only | Internal credit primitive; authenticated cannot directly invoke |
| `private.ensure_wallet(uuid)` | SECURITY DEFINER | postgres only | Internal wallet creation helper |
| `private.create_profile_wallet()` | SECURITY DEFINER trigger | postgres only | Trigger helper |
| `private.prevent_gold_transaction_mutation()` | SECURITY INVOKER trigger | postgres only | Trigger function; raises on update/delete |

No PUBLIC or anon EXECUTE grant appeared in the effective ACL expansion for these reviewed functions. The public wrappers are invoker functions; the privileged operations are implemented by private SECURITY DEFINER functions. The two private RPC implementations are directly executable by authenticated as well as reachable through the public wrappers, but they derive the actor from `auth.uid()` rather than accepting a user UUID from the caller. Do not broaden EXECUTE on the internal wallet/credit helpers.

The catalog inspection is limited to the listed financial functions. It is not a complete audit of every function in the project.

## 4. Transaction and idempotency review

### Credit path

`private.grant_gold` validates positive amount, non-null user and idempotency key, and permits only reward/refund/admin_adjustment credit types. It checks for an existing transaction by (user_id, idempotency_key), then ensures a wallet, locks the wallet row, updates the balance, and inserts the ledger row.

The unique ledger key is a valuable final guard, but the lookup occurs before the wallet lock and is not repeated after the lock. Under concurrent same-key calls, the later transaction can proceed based on a stale absence check and collide on the unique index. It may fail rather than return the first result.

The existing-key branch also returns the previous balance without verifying the new operation payload. Recommended contract: persist or derive a canonical operation fingerprint (operation kind, amount, reference, and relevant business object), reject same-key/different-payload reuse, and after serialization return the original transaction result for an exact replay.

### Reward claim path

`private.claim_reward` derives the user from auth.uid(), loads an active reward, computes a UTC period key, inserts the claim with ON CONFLICT DO NOTHING, and credits Gold only when a new claim row is inserted.

The user/reward/period unique key prevents repeated claims for the same period. However, the claim row does not store the request UUID, and the Gold transaction key is not visibly bound to the reward/claim payload. Same-request-key reuse across different rewards can therefore produce a claim/credit mismatch. The operation contract should persist request identity and canonical payload consistently across the claim and ledger, or use a deterministic key tied to the claim record with explicit replay semantics.

### Purchase path

`private.purchase_store_item` checks the request UUID against prior ledger rows before loading the item and locking the wallet. It then checks active item, ensures and locks wallet, checks ownership and funds, updates wallet, inserts ownership, inserts a negative purchase ledger row and returns success.

The request key is not bound to item_id. An exact replay returns `already_processed`, while a different item using the same key is also treated as already processed. The function should distinguish exact replay from conflicting key reuse and return the stored original result for exact replay.

The item ownership primary key protects duplicate ownership. It does not solve request-key payload binding or the pre-lock race.

## 5. Recommended remediation order (design only)

1. Define a canonical idempotency record/contract for credit, reward claim and purchase. Bind each key to actor, operation, canonical payload, result and final status.
2. Serialize by a stable per-user wallet lock, then re-check idempotency inside the serialized section before any balance or ownership mutation.
3. Make exact retries return the original result; reject same-key/different-payload reuse with a stable conflict response.
4. Resolve free-item semantics: either disallow zero prices in catalog and use a separate grant/reward path, or explicitly model a zero-cost acquisition without inserting a zero-amount financial ledger entry. Do not weaken the ledger amount check without a full accounting design.
5. Ensure reward claim and ledger writes share one coherent request/claim identity and transaction boundary.
6. Review the unindexed reward_id FK against real query plans and workload; add an index only after the hold is lifted and a reviewed migration is approved.
7. Keep direct client DML denied on wallet, ledger, claims, catalogue and ownership tables. Keep internal helper EXECUTE restricted. Review service_role use separately and never expose its key to mobile clients.
8. Add concurrency, replay, conflicting-payload, zero-price, insufficient-balance, already-owned, inactive-item, reward-period-boundary and rollback tests only after the owner explicitly lifts the verification hold.

## 6. Evidence limitations and safety boundary

- This audit reads catalog metadata and function definitions; it does not execute RPCs or inspect financial row contents.
- No live purchase, reward claim, balance mutation or test transaction was performed.
- Function source describes intended SQL behavior, but concurrency behavior has not been experimentally reproduced because execution/testing is prohibited.
- The zero-price failure is inferred directly from the function's unconditional ledger insert and the live CHECK constraint; it was not triggered in production.
- Table-level privileges and RLS were reviewed for the listed tables and roles; service_role remains a privileged server identity and must not be present in a public/mobile client.
- No migration, grant, policy, trigger, function, table, index, data, app, workflow or build was changed/run.

**Disposition:** record the correctness gaps as high-priority financial-path remediation items. Keep the current no-write/no-test/no-build hold in force.
