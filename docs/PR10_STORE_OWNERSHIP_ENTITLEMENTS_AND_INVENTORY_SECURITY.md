# Store ownership, entitlements and inventory security

**Status:** branch source audit and design contract only. No live schema, RPC, balance, entitlement, item ownership, or user data was changed.

## 1. Confirmed branch baseline

- `SupabaseWalletService.activeStoreItems()` reads active catalog fields: item ID, SKU, title, description, category, Gold price and metadata.
- `purchaseStoreItem()` calls `purchase_store_item(p_item_id, p_request_id)` and returns a server response map.
- `GoldStorePage` displays active catalog items and their Gold price, asks for confirmation, invokes the RPC and shows a success notification if the RPC call returns without throwing.
- The reviewed store page does not read a user-owned inventory, entitlement list, purchase history or item-use state. No dedicated inventory service/UI or call site for owned-item data was found in the inspected branch.
- The client currently ignores the returned purchase result map and assumes a non-throwing RPC means the purchase succeeded. This is only safe if the server RPC contract guarantees a canonical successful result or raises on every unsuccessful outcome; that guarantee is not established by the available source.
- The branch snapshot does not include an authoritative full Supabase migration history or the exact deployed `purchase_store_item` function body. Therefore the actual existence and security of ownership tables, uniqueness constraints, RLS policies, grants and transactional purchase behavior cannot be asserted.
- These findings are limited to the inspected repository branch; they do not prove that no legacy or external inventory implementation exists.

## 2. Item classes and ownership semantics

Every store SKU must declare a server-controlled type and delivery policy:

- **Permanent entitlement:** a one-time unlock, badge, theme or feature. Ownership is durable and duplicate purchase is rejected or returns the existing entitlement without a second debit.
- **Consumable:** a quantity-based item. Each successful purchase grants a specific quantity; consumption is an atomic server-authorized decrement. A consumed item is not restored merely by replaying an old purchase.
- **Time-limited entitlement:** access is granted for a server-defined period. Start/end timestamps and renewal rules are server-owned.
- **Account-bound cosmetic:** an appearance/theme asset usable only by the purchasing account. It cannot be transferred unless a documented server feature explicitly supports it.
- **Gift/transferable item:** disabled unless a separate atomic gift workflow exists with recipient eligibility, ownership transfer, audit and anti-abuse checks.
- **Limited stock / one-per-account:** availability and purchase limits are enforced at transaction commit, not by catalog display or client checks.

Never infer item semantics from client-editable `metadata`. SKU type, grant quantity, duration, stackability, repeatability, transferability and refund policy must be trusted server catalog fields with constrained values.

## 3. Atomic purchase and grant contract

A successful internal Gold purchase must, in one database transaction:

1. Derive buyer identity from `auth.uid()`; reject missing or unauthorized callers.
2. Load and lock the authoritative active SKU and current Gold price.
3. Validate stock, account restrictions, purchase limits, item type and eligibility.
4. Enforce idempotency for actor + operation + request ID + canonical payload.
5. Debit the wallet and append the matching immutable ledger entry.
6. Create the purchase record and grant the entitlement or inventory quantity.
7. Enforce one-time/limited rules with database uniqueness or locking, not a prior client read.
8. Return a canonical result containing purchase ID, SKU, item type, grant reference, resulting ownership/quantity and ledger reference.
9. Commit all mutations together or none of them.

A replay with the same request ID and identical payload returns the original purchase/grant result without a second debit or grant. Reuse of the same request ID with a different SKU or payload must conflict. A new request ID must not bypass one-per-account or one-time SKU constraints.

## 4. Inventory and entitlement reads

- Add a dedicated authenticated read path for the current user's inventory and entitlements.
- Derive owner identity from the authenticated session/server context; never accept an arbitrary user ID as authorization.
- Return only fields needed by the UI: item/SKU, type, quantity, status, grant time, expiry and safe display metadata.
- Keep catalog visibility separate from ownership. An active catalog row does not mean the current user owns the item.
- Distinguish owned, available, equipped/active, consumed, expired, revoked, refunded and pending states.
- All ownership reads must be account-scoped and protected by RLS or a reviewed server function. A user must not read or modify another account's inventory.
- UI cache must be invalidated after purchase, consumption, refund, expiry, sign-out or account switch. Old account inventory must never render for a newly active account.
- For pagination, use stable server ordering and bounded page sizes. Do not trust client-provided quantities or balance snapshots.

## 5. Use, equip and consume

- Permanent entitlements: server confirms ownership before granting access to protected server features.
- Cosmetics: equip state is a separate owner-scoped preference referencing an entitlement the user owns. The client cannot equip an unowned SKU by submitting its ID.
- Consumables: server validates ownership and decrements quantity atomically with the protected action. A timeout/retry uses a stable action request ID so the same unit cannot be consumed twice.
- Time-limited entitlements: validity is computed from server timestamps and canonical subscription/entitlement state, not device clock.
- Repeated use requests must be idempotent where a retry could otherwise consume multiple units or duplicate a reward.
- Offline display may use a clearly marked cached snapshot, but offline clients must not mint, transfer, consume or extend server-owned entitlements.

## 6. Refunds, revocation and support

- Link every grant to its source purchase and immutable ledger/payment references.
- Internal Gold purchase reversal must use a documented compensating ledger entry and an explicit entitlement policy; never delete purchase or ledger history.
- If an item was already consumed, transferred or used, route the refund through explicit policy and review rather than silently recreating value.
- Revocation must be server-authorized, reason-coded, auditable and limited to the affected grant; never revoke unrelated purchases.
- Support/admin adjustments require least privilege, dual approval for high-impact actions, immutable audit records and user notification where appropriate.
- Payment-provider refunds/chargebacks are distinct from internal Gold store refunds and must follow the trusted payment contract.

## 7. Abuse and concurrency controls

- Enforce database uniqueness for permanent one-time ownership and source grant references.
- Lock stock and wallet rows, or use equivalent atomic conditional updates, to prevent overselling and overspending under concurrent requests.
- Rate-limit purchase, gift, equip, consume and support actions server-side.
- Reject negative/zero quantities, invalid SKU types, inactive items, expired offers and inconsistent price/grant values.
- Never trust a client-supplied price, amount, quantity, owner ID, grant source, role, stock count or success flag.
- Maintain security events for repeated conflicts, duplicate claims, cross-account access attempts and unusual transfer patterns.
- Ensure Realtime broadcasts and notifications reveal only the recipient's own inventory changes and safe item metadata.

## 8. Required evidence before implementation

Before writing SQL or wiring inventory UI, reconcile the deployed schema and migration history for store catalog, wallet account, ledger, purchase records, inventory/entitlement tables, SKU constraints, stock rules, RLS, grants, exact RPC bodies and refund behavior. Also identify every current store SKU and classify it as permanent, consumable, timed, cosmetic or transferable. Do not guess table names, columns or function signatures based on Flutter code.

## 9. Acceptance scenarios (not run)

- Two concurrent requests for a one-time SKU produce one debit and one entitlement.
- Same request ID/same payload replay returns the original purchase; same ID/different SKU conflicts.
- A new request ID cannot bypass a one-per-account rule.
- An inactive, expired, sold-out or unauthorized SKU cannot be purchased.
- Client price/quantity tampering cannot change the server debit or grant.
- A failed grant rolls back the debit and ledger mutation.
- A permanent entitlement remains owned after app restart and device change.
- Consumable use decrements exactly once under retry/concurrency.
- A user cannot read, equip, consume or transfer another user's item.
- Account switching clears old inventory and pending actions.
- Refund/revocation creates a traceable compensating event and affects only the intended grant.
- Client UI never reports success for a server result explicitly marked failed or pending.
- No stale cache or Realtime event leaks inventory across accounts.

## 10. Explicit non-claims

No inventory service, UI, schema, SQL, RPC, ownership row, purchase, grant, refund, balance or live Supabase configuration was changed. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.

## UI and schema cross-check — 2026-12-27

- Re-read the complete `GoldStorePage` purchase handler and the checked-in wallet service. The page loads only `activeStoreItems()`, which selects the public active catalog; no owner inventory or entitlement read is performed before or after purchase.
- The purchase handler awaits `purchaseStoreItem` but discards the returned result map. On a non-throwing return it clears the in-memory request key, reloads the catalog, and displays “درخواست خرید با موفقیت ثبت شد.” This wording reports that the request returned without a client exception; it does not verify that the expected entitlement or quantity was granted. An ambiguous server result represented as a non-throwing map would also be treated as success by this UI.
- The only current retry key map is `_pendingPurchaseRequestIds`, keyed by authenticated owner ID and item ID, and exists only in the live page state. It is not persisted across navigation, process death, or app restart. A confirmed non-throwing RPC clears the key before any independent ownership verification.
- `SupabaseWalletService` exposes catalog reads, wallet balance/history, subscription read, and mutation RPC wrappers. It has no method to query current user's owned store items, entitlements, item quantities, or purchase history. The checked branch therefore lacks a client read contract for confirming delivery and rendering owned/consumed/expired/revoked states.
- The checked legacy `backend/database/schema.sql` defines users, OTP, rooms, conversations, memberships, messages, subscriptions, payment orders and reports; it does not define the current wallet account, Gold ledger, store catalog, purchase, inventory, entitlement, reward-claim or transfer tables. Its messaging schema is also not a valid replacement for the current Flutter/Supabase model. The only other tracked SQL files in the checked branch concern Gold price-history RLS and owner identity; neither supplies wallet inventory or purchase RPC definitions.
- No complete current Supabase migration chain, deployed `purchase_store_item` body, purchase-result schema, inventory/entitlement relation, owner-scoped read policy, or source-purchase uniqueness constraint was found in the repository snapshot. Do not invent table/function names or add speculative client queries before reconciling the live catalog and RPC contracts under an explicitly authorized read-only review.
- **Release decision:** keep store purchase/ownership as a P0 release gate. Do not advertise durable item ownership or report confirmed item delivery until the server returns a canonical operation result and the app can independently read the resulting owner-scoped entitlement/inventory record. If the first release does not need digital purchases, the safer MVP scope is to hide/disable purchase actions rather than present unverified delivery.
- This cross-check was limited to branch source and tracked SQL. No live Supabase catalog/RPC/RLS was inspected or modified; no SQL, RPC, test, analyzer, app execution, CI, build, deployment or merge was performed.

## Branch-only purchase confirmation correction — 2026-12-27

The wallet service now exposes `ownsStoreItem(itemId, expectedUserId)`, which reads the caller's canonical `user_items` row and rechecks the same authenticated account after the request. The store UI now:
- inspects the RPC result status and accepts only `success` or `already_processed`;
- verifies the authenticated account has not changed;
- confirms the requested item is present in the server-owned inventory before displaying a success message;
- retains the in-memory request key when the RPC response or ownership confirmation is ambiguous.

This closes the prior UI behavior that treated any non-throwing RPC response as successful delivery. It does **not** solve durable idempotency across page/process death, concurrent purchase replay normalization, payment-provider receipt verification, or broader store entitlement lifecycle. It is branch-source work only; no tests/build/runtime or live purchase was performed.

### Live inventory-read policy confirmation — 2026-12-27

A read-only Supabase policy inspection confirms `public.user_items` has an authenticated SELECT policy restricted to `user_id = auth.uid()`. This supports the new client ownership verification query without exposing another user's inventory. The query still requires authorized runtime verification; no inventory rows were read or changed as part of this policy check.
