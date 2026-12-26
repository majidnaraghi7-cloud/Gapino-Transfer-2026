# Gapino — WP-32 Commerce, Gold, Marketplace, Advertising and Financial Control Contract

## 1. Boundary

Reconciles WP-05, WP-17, WP-19, WP-26 and WP-27. Flutter local Gold/reward drafts, PHP payment order foundations and separate Supabase wallet/store objects are not one integrated financial system. Checkout remains disabled until verified provider and ledger readiness. Design-only.

## 2. Domain separation

Keep separate: fiat money, Gold, XP, game score, ad credit, seller proceeds, subscription entitlement and promotional credit. No conversion or transfer is implied between these domains. All amounts use integer minor units with explicit currency; Gold uses integer units and a documented scale.

## 3. Canonical ledger decision

Before implementation, select exactly one authoritative ledger owner and identity mapping. Ledger is append-only; corrections use compensating entries, never silent balance edits. Every entry links to an idempotent business event. Balance is derived or transactionally maintained with reconciliation. Client cannot post balance, price, reward amount or payment status.

## 4. Commerce API surface

Proposed only:
- `GET /v1/store/catalog`
- `POST /v1/orders`
- `GET /v1/orders/{id}`
- `POST /v1/payments/provider-callback/{provider}` (authenticated signature validation)
- `POST /v1/orders/{id}/refund-requests`
- `GET /v1/me/entitlements`
- `GET /v1/me/wallet`
- `GET /v1/me/ledger?cursor=...`
- Marketplace listing/seller/order routes defined separately by WP-17.
- Advertiser campaign routes require staff/advertiser RBAC and review.

All money-affecting writes require idempotency, concurrency protection, audit and reconciliation.

## 5. Order state machine

Created → awaiting payment → provider pending → paid/failed/cancelled → fulfilled/refund pending/refunded/disputed. Provider callback signature, order identity, amount, currency, merchant reference and replay status must be verified server-side. A client success screen is never proof of payment. Entitlement grant and ledger posting must be atomic or reconciled through a durable outbox.

## 6. Gold and rewards

Gold grants/spends are server-authoritative once online economy is enabled. Game practice scores and XP are not Gold. Competitive rewards require server-validated session result and WP-06 integrity rules. Reward claims need one-time eligibility checks, idempotency and immutable audit. Avoid paid chance-based rewards and deceptive urgency.

## 7. Marketplace

Separate classifieds listings from platform-mediated orders. Define seller eligibility, identity checks where legally required, listing moderation, buyer enquiry, fulfilment evidence, cancellation, refunds, disputes, fees, payout and tax responsibility. Do not imply escrow or buyer protection until an actual provider and legal operator exist.

## 8. Advertising

Separate ad display preference, consent, provider delivery, advertiser campaign billing and rewarded-ad grant. Rewarded ads require server-verifiable provider callbacks and duplicate prevention. Ad inventory must be age-appropriate and privacy-minimized. Advertiser campaigns require review, budget caps, spend reporting and fraud controls. Local ad drafts are not live campaigns.

## 9. Finance operations

Require least-privilege finance roles, dual control for exceptional adjustments, immutable audit, daily reconciliation, refund and chargeback queues, anomaly alerts and documented close process. Support staff must not alter balances. Staff dashboards should default to aggregate data.

## 10. Delivery sequence

1. Confirm ledger owner and legal/commercial model.
2. Confirm identity mapping and data store.
3. Select provider and obtain sandbox evidence.
4. Design schema/migrations and idempotency.
5. Implement catalogue/order state machine.
6. Implement callback verification and reconciliation.
7. Implement entitlements and Gold ledger.
8. Add marketplace settlement and ad campaigns only after independent approvals.
9. Connect Flutter UI; preserve existing navigation.

## 11. Acceptance evidence — future only

Test duplicate callbacks, invalid signatures, amount/currency mismatch, concurrent purchase, refund/chargeback, idempotent reward, ledger reconciliation, negative/zero edge cases, entitlement revocation and role separation. No tests run.

## 12. Stop/go and non-actions

Stop if ledger owner, legal seller/operator, provider, callback verification, refund policy or finance staffing is unresolved. No purchase, payment, balance, provider, source/schema, test, build or deployment is performed.