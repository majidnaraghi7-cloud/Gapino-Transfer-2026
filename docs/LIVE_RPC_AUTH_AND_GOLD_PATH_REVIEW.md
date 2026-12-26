# Gapino — Live RPC, Identity Context and Gold Transaction Path Review

**Review date:** 2026-12-26  
**Supabase project:** `jibcjtvvzkixdcxzpzkm`  
**Branch:** `design/no-ci-completion`  
**Method:** read-only inspection of live public/private function definitions, function security modes, configured search paths, and previously captured effective EXECUTE privileges. No function was invoked and no database object was changed.

## 1. Executive findings

- The public RPCs `public.claim_reward(text, uuid)` and `public.purchase_store_item(uuid, uuid)` are SQL `SECURITY INVOKER` wrappers. Each calls its corresponding implementation in the `private` schema using a schema-qualified function name.
- The private implementations are `SECURITY DEFINER`, owned by the database owner in the reviewed catalog, and use the restricted function search path `pg_catalog, pg_temp`.
- The reviewed private function bodies call `auth.uid()` with the schema explicitly qualified. Therefore, the earlier concern that these calls cannot resolve because `auth` is absent from the function search path was incorrect and has been withdrawn in `docs/SUPABASE_TRIGGER_FUNCTION_STATIC_REVIEW.md`.
- `authenticated` has EXECUTE on the two public RPCs and selected internal functions according to the prior effective privilege matrix; `anon` does not have EXECUTE on the reviewed application functions. The public wrappers are not SECURITY DEFINER; the private implementation boundary is.
- The Gold grant and store purchase implementations have a remaining idempotency race: they check the transaction idempotency key before acquiring the wallet row lock and do not repeat that check after the lock is obtained.

## 2. RPC call boundary

### `public.claim_reward(p_reward_key text, p_request_id uuid)`

- Language: SQL.
- Security mode: SECURITY INVOKER.
- Function search path: `pg_catalog, public, private`.
- Body delegates to `private.claim_reward(p_reward_key,p_request_id)`.
- The call is explicitly schema-qualified; it does not depend on an implicit search-path lookup for the private function.

### `public.purchase_store_item(p_item_id uuid, p_request_id uuid)`

- Language: SQL.
- Security mode: SECURITY INVOKER.
- Function search path: `pg_catalog, public, private`.
- Body delegates to `private.purchase_store_item(p_item_id,p_request_id)`.
- The call is explicitly schema-qualified.

The wrappers do not themselves establish a trusted user identity. The private implementations derive the user from `auth.uid()` rather than accepting a caller-supplied user UUID. This is the correct identity-boundary direction, subject to authenticated request context being valid and the function ACLs remaining restricted.

## 3. Private implementation details

### Reward claim

`private.claim_reward`:
1. Derives `v_user` from `auth.uid()`.
2. Rejects a null user or null request ID.
3. Loads an active reward definition by reward key.
4. Derives a daily/weekly/lifetime period key.
5. Inserts a claim row with `ON CONFLICT(user_id,reward_id,period_key) DO NOTHING`.
6. Returns `already_claimed` when the period claim already exists.
7. Otherwise delegates the Gold credit to `private.grant_gold` with the claim ID as reference and request ID as idempotency key.

The unique claim key is a useful guard against repeat claims for the same user/reward/period. The reward-claim table also has a foreign key to the reward definition; its missing standalone supporting index is separately recorded in the relationship/index audit.

### Gold credit

`private.grant_gold` validates positive amount, a non-null user and idempotency key, and a limited transaction-type set. It checks for an existing `(user_id,idempotency_key)` transaction, ensures/locks the wallet, updates the balance, inserts the ledger transaction, and returns the new balance.

**Concurrency issue:** the idempotency lookup occurs before the wallet lock. A concurrent duplicate can pass that lookup, wait for the wallet lock, and then continue without re-checking. The unique transaction key prevents duplicate ledger rows, but the losing request may receive a uniqueness error rather than the original successful result. Recommended design: re-check the idempotency key after obtaining the wallet lock and return the recorded result if it exists. Keep the wallet and ledger mutation in one database transaction.

### Store purchase

`private.purchase_store_item`:
1. Derives the user from `auth.uid()` and requires a request ID.
2. Checks for an existing transaction idempotency key.
3. Loads an active catalogue item.
4. Ensures and locks the user's wallet.
5. Checks existing ownership and available balance.
6. Updates the wallet, inserts ownership, and inserts the purchase ledger row in the function transaction.

**Concurrency/retry issue:** as with Gold credit, the request-key lookup precedes the wallet lock and is not repeated after lock acquisition. A concurrent retry can reach the unique ledger constraint instead of receiving the original result. A retry after a successful purchase currently returns `already_processed`, not the original purchase result. The API contract should explicitly define whether that response is sufficient or whether the stored original outcome should be returned.

The ownership uniqueness constraint and wallet transaction provide useful safeguards, but the function should also define the behavior for a duplicate request ID used with a different item. The idempotency key should be bound to a canonical request payload (or the stored transaction should be checked against the requested item) so a reused key cannot ambiguously represent two different operations.

## 4. Identity and privilege boundary

- The private reward/purchase implementations are SECURITY DEFINER; their owner and restricted search path are security-sensitive and should remain controlled.
- The public wrappers are SECURITY INVOKER and have limited EXECUTE grants in the inspected ACL snapshot.
- `anon` was not granted EXECUTE on the reviewed application RPCs.
- `authenticated` can execute the public reward and purchase RPCs; the implementations derive the actor from `auth.uid()`.
- Never expose a Supabase `service_role` key or database-owner credential in Flutter. Server-only privileged access must remain server-side.
- The PHP API's legacy HS256 bearer token is a separate trust domain and is not a Supabase JWT. The documented identity bridge remains unimplemented; do not forward the PHP token to Supabase RPC or Storage.

## 5. Required design decisions before implementation

1. For a repeated reward request, should the RPC return the exact original balance/result or only `already_claimed`?
2. For a repeated purchase request, should it return the original purchase result, and how should a request ID reused with a different item be rejected?
3. Should the idempotency key be scoped to user + operation + canonical request hash, rather than user + UUID alone?
4. What should happen if an item becomes inactive after the original purchase but before a retry?
5. What are the intended refund and administrative adjustment pathways, and which trusted server identity may invoke them?
6. How will reward definitions and store catalogues be administered without granting mobile clients write access?

## 6. Recommended remediation order — not applied

1. Keep `auth.uid()` schema-qualified and retain the restricted search path for SECURITY DEFINER functions. The withdrawn search-path finding does not justify changing these settings.
2. Re-check idempotency after acquiring the per-user wallet lock in both Gold credit and purchase flows.
3. Bind each idempotency key to its operation and request payload; define deterministic replay responses.
4. Preserve atomicity across wallet balance, transaction ledger and item ownership.
5. Review RPC EXECUTE grants and ensure no helper intended only for policy/trigger use becomes publicly executable.
6. Create a reproducible Supabase migration baseline before any live DDL; the current repository does not contain a reproducible Supabase schema/migration source.
7. Only after explicit owner approval and release of the hold, validate in staging with authenticated contexts, duplicate retries, same-key/different-payload requests, concurrent credits, concurrent purchases and insufficient-balance cases.

## 7. Verification boundary

This is a catalog/source-definition review only. No RPC was executed. No database grants, functions, triggers, policies, schema, data, Storage settings or Auth configuration were changed. No migration, test, app execution, Flutter analysis, PHP/Composer command, workflow or APK build was run. The owner’s no-write/no-test/no-build hold remains active.
