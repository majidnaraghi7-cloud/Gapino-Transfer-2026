# Gapino — WP-05 Gold, Wallet, Store, Purchases, Rewards and Advertising Delivery Sequence

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only delivery plan. No source, financial record, database or provider operation is authorized.

## 1. Purpose and non-negotiable boundaries

This plan turns the existing Gold/monetization contract and marketplace delivery blueprint into an ordered, file-aware implementation sequence.

The current execution hold remains active: no tests, app execution, Flutter analysis, PHP/Composer commands, SQL, database migrations, live financial changes, provider setup, workflow dispatch, APK/AAB build, deployment or store submission.

Preserve all approved navigation placements, including Messaging and YOU & ME. This plan does not move or redesign navigation.

## 2. Current evidence — three separate, unintegrated systems

Repository reviews distinguish three domains which must not be conflated:

1. **Flutter local state:** Gold balance, cosmetics, reward history and several reward flows are stored locally in SharedPreferences. Local activity is capped; local values are not proof of server-owned funds or entitlements.
2. **PHP/PostgreSQL foundation:** schema contains users, subscriptions and payment_orders. The inspected subscription checkout route returns HTTP 501 while provider/merchant configuration is absent.
3. **Separately audited Supabase model:** wallet_accounts, gold_transactions, reward_claims, reward_definitions, store_items and user_items exist in the inspected database model, with restricted client access. A live connection to PHP identity or active Flutter screens is not established.

These are not one wallet, and no existing local balance, PHP order or Supabase row may be assumed to be another system's authoritative record. Repository presence does not prove deployment, merchant approval, provider credentials, receipt verification or settlement.

## 3. Entry gates and owner decisions

### G0 — Identity and data ownership
- Complete WP-00/WP-01 identity/session foundation.
- Approve one canonical account subject and immutable mapping.
- Explicitly decide whether PHP or Supabase will own the commercial ledger before any financial write path is implemented.
- Do not infer PHP user IDs equal Supabase Auth subjects.
- Keep PHP and Supabase credentials distinct.

### G1 — Commercial policy
- Approve Gold unit scale, permitted sources/uses, expiry policy (if any), refunds, transferability (default: non-transferable), and whether balances are ever convertible to real value (default: no).
- Approve SKU catalogue, item types, pricing/currency display, taxes/fees, subscription benefits and refund/revocation policy.
- Keep essential account access, safety, support and ordinary play independent of purchases or ads.
- Do not sell competitive score, ranked advantage or contest access.

### G2 — Provider and marketplace readiness
- Identify actual distribution markets and marketplaces.
- Verify current official rules and product eligibility for each marketplace at implementation time.
- Obtain merchant approval, server credentials, webhook verification and settlement/reconciliation access.
- Keep checkout disabled until these are evidenced; current HTTP 501 is an intentional stop, not an invitation to bypass verification.

### G3 — Abuse, privacy and operations
- Approve server-side fraud/risk controls, support workflows, financial audit and reconciliation.
- Establish age-appropriate advertising, consent, prohibited-category policy and campaign review.
- Define incident response, refund handling, chargeback, backup and recovery controls.
- No ad provider or payment SDK may be selected by guesswork.

## 4. File-by-file delivery sequence (future authorized implementation)

All file names below are proposed targets or existing touchpoints. Re-fetch the live branch tree and exact files before any future edit; do not assume new files already exist.

| Order | File / area | Future responsibility | Required stop |
|---|---|---|---|
| 1 | `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md` and WP-00 decision record | Record one financial ledger owner and identity mapping | No implementation while PHP/Supabase ownership is unresolved |
| 2 | `backend/public/index.php` and PHP middleware | Authenticated commercial route boundary, server-derived actor, stable errors and rate limits | No financial routes without verified session/revocation gates |
| 3 | PHP commerce service/repository modules (new, after tree review) | Catalogue, order, entitlement, subscription and provider-event domain logic | No provider callback trust from client requests |
| 4 | `backend/database/schema.sql` plus migration proposal | Proposed ledger/order/entitlement/reconciliation model | No SQL or migration without separate explicit authorization |
| 5 | Server-only provider callback/verification modules | Receipt/token verification, callback signature, replay prevention and event deduplication | No merchant/provider credentials or approved callback endpoint = checkout remains disabled |
| 6 | Reward validation service | Validate game/session events and issue capped rewards through ledger authority | Client score/animation is never proof of reward |
| 7 | Advertising campaign/review service | Advertiser identity, campaign moderation, placement and verified delivery events | No billable client-only impression/click counters |
| 8 | `lib/api_service.dart` | Typed reads/commands for wallet, catalogue, orders, entitlements and claims | No hard-coded production URL or second transport |
| 9 | Flutter wallet/store/reward/ad repositories and models (new after tree review) | Server-confirmed snapshots, pending/error states and account isolation | Local preferences remain non-authoritative |
| 10 | Existing Gold, rewards, store and ad-center screens | Replace local-truth assumptions with server-confirmed states | Preserve approved app navigation; no false payment/reward success |
| 11 | Operations/support/finance console | Read-only reconciliation, scoped cases, dual-control adjustments and audit | No broad staff role or unaudited balance editing |
| 12 | Release evidence register | Provider, finance, privacy, security and marketplace evidence | No release gate marked passed without verifiable artifacts |

## 5. Canonical ledger and wallet invariants

The selected server owns an append-only ledger. Every posted transaction records:
- immutable transaction/journal ID and canonical account subject;
- event type/reason and signed integer amount in the smallest Gold unit;
- unit/schema version, source type/ID and idempotency key;
- canonical request hash, actor/service identity and timestamps;
- balance-after projection only as a derived, transactionally maintained cache;
- reversal reference where correcting a previous event.

Rules:
1. Posted ledger rows are never updated or deleted; corrections use linked compensating entries.
2. Use integer minor units, never floating point for Gold or fiat.
3. Define Gold scale and fiat currency/rounding once and version changes.
4. Lock the wallet/order transaction boundary before checking available funds and idempotency.
5. Debit/credit entries, balance projection, claim/order state and entitlement grant commit atomically.
6. Reject negative spendable balances unless an explicitly approved credit model exists.
7. Same idempotency key and same payload returns the original result; same key with changed payload returns conflict.
8. Client-supplied balance-after, price, owner, paid status or entitlement is ignored.
9. Wallet history is cursor-paginated and server-timestamped; pending entries are visibly separate from posted balance.
10. Reconciliation detects mismatches; it never silently repairs financial truth from local client data.

## 6. Catalogue, orders and entitlements

A server-owned SKU includes stable identifier/version, item category, localized copy, price/currency, platform eligibility, availability window, quantity/inventory rules, fulfillment, entitlement duration and refund policy.

Order lifecycle:
`created → awaiting_provider → provider_pending → paid → fulfilled`

Other states include cancelled, expired, failed, refund_pending, partially_refunded, refunded, chargeback and manual_review.

The server snapshots SKU/version, price, currency, quantity, fees/tax and account at order creation. A provider event can mark an order paid only after authenticity, merchant, order reference, amount, currency, SKU, status, timestamp and replay checks pass. Duplicate callbacks are deduplicated; conflicting events enter review.

Entitlements are granted exactly once after verified payment or approved reward. Restore uses provider-backed account entitlements, never local SharedPreferences claims. Refunds create compensating financial entries and explicit entitlement transitions; original history is retained.

## 7. Marketplace and subscription sequence

For every actual store/marketplace:
- check current official developer/payment rules and supported product types;
- distinguish marketplace-managed digital purchases from any permitted alternative flow;
- verify receipts/purchase tokens on the trusted server;
- implement acknowledge/consume/restore behavior required by that provider;
- process pending, cancelled, renewed, grace, paused, upgraded, downgraded, refunded and revoked states;
- treat client callbacks, screenshots, deep links and success pages as untrusted signals.

Subscription state is a projection of verified provider events, not a client boolean. Persist provider reference, SKU/base plan, start/renewal/expiry, grace/hold/cancel status and last verified event. Clearly disclose price, billing interval, renewal, trial conversion and cancellation route. Cancellation affects future renewal according to provider rules; it does not erase already-paid access.

## 8. Game rewards and competitive integrity

Keep separate:
- local practice progress/checkpoints;
- raw score/performance;
- XP/level progression;
- spendable Gold;
- badges/cosmetics;
- paid entitlements.

Offline rounds may queue pending events, but cannot mint spendable Gold. On reconnection, server validates a stable event/session ID, game/mode/version, challenge parameters, bounded statistics, eligibility, caps and replay status. Rewards are capped, versioned and issued through the canonical ledger. Client animations or local scores never establish competitive rank or valuable rewards.

Do not penalize ordinary players solely for network instability or accessibility-related play patterns. Use privacy-minimizing anomaly review, deterministic duplicate handling and clear explanations. Administrative grants require a reason, operator identity, approval and immutable audit. Keep ordinary progression free.

## 9. Advertising and advertiser marketplace

### 9.1 Placements and user experience
- Use explicit placement IDs and centrally controlled allowlists.
- Never overlay ads on navigation, message composition, active gameplay/questions, account access, safety/report flows or support.
- Interstitials, if approved, appear only at natural transitions with conservative frequency caps.
- Rewarded placements are voluntary and disclose the exact reward and limits beforehand.
- No-fill must leave the app usable. No forced ad views to continue ordinary use.
- Sponsored content remains clearly disclosed and visually distinguishable.

### 9.2 Privacy and age-appropriate safety
- Determine audience, markets and applicable privacy obligations before selecting a provider.
- Use age-appropriate inventory and required consent controls.
- Do not target using private messages, contact lists, sensitive attributes, precise location or inferred vulnerabilities.
- Exclude prohibited or unsuitable categories, including gambling, alcohol, tobacco/nicotine, adult content and deceptive financial products.
- Provide a report path for unsuitable promotions and a process for immediate campaign pause/takedown.

### 9.3 Rewarded-ad verification
A client callback is not proof of completion. Grant only after trusted provider-side verification where supported, checking signature, app/placement, event ID, user binding, timestamp and replay uniqueness. If reliable verification is unavailable, do not issue spendable Gold from the client callback. Pending/no-fill/timeout states must be honest and must not falsely show a reward.

### 9.4 Advertiser lifecycle
`draft → submitted → under_review → approved/rejected → scheduled → active → paused/completed/expired`

Include advertiser verification, creative/destination validation, category, disclosure, schedule/time zone, budget/caps, audience policy, moderation decision, reviewer audit, billing state, aggregate reporting and appeal. Advertisers cannot influence scores, rankings, game answers, moderation decisions or private user data. Client-only counters are not billable truth.

## 10. Proposed API surface (not implemented)

Illustrative routes, subject to the selected ledger authority and WP-00 endpoint conventions:

- `GET /v1/wallet` — confirmed balance, unit version and pending summary.
- `GET /v1/wallet/transactions?cursor=...` — cursor-paginated ledger activity.
- `GET /v1/store/catalog` — active catalogue projection.
- `GET /v1/store/entitlements` — account-owned items and expiry.
- `POST /v1/orders` — create order from server-resolved SKU and price.
- `GET /v1/orders/{id}` — owner-scoped order status.
- `POST /v1/orders/{id}/verify` — initiate server-side verification where provider flow requires it; never accept client proof as final.
- `POST /v1/purchases/restore` — request provider-backed restore.
- `GET /v1/subscriptions` — verified subscription projection.
- `POST /v1/rewards/claims` — submit eligible event for server validation.
- `GET /v1/rewards/history?cursor=...` — confirmed reward history.
- `POST /v1/ads/reward-events` — accept a verification reference, not a client assertion of completion.
- Advertiser campaign CRUD/review/billing routes only after staff RBAC and advertiser verification.

These are proposals, not existing or deployed endpoints. All mutations require authenticated actor derivation, owner checks, bounded input, idempotency, rate limits and stable error envelopes. Provider webhooks are separate server-to-server endpoints with signature and replay verification.

## 11. Conceptual data model (not executable SQL)

Possible logical entities:
- `wallet_accounts`, `ledger_journals`, `ledger_entries`;
- `catalog_items`, `orders`, `order_lines`, `provider_events`;
- `entitlements` / `user_items`, `subscriptions`;
- `reward_definitions`, `reward_events`, `reward_claims`;
- `ad_campaigns`, `ad_creatives`, `ad_placements`, `ad_reviews`, `ad_events`, `advertiser_billing`;
- `audit_events`, `reconciliation_runs`.

The inspected Supabase model already contains some wallet/reward/store names; PHP schema separately contains orders/subscriptions. Before any DDL, reconcile the exact deployed catalog, keys, constraints, RLS/grants and identity mapping. Do not duplicate existing tables or combine PHP/Supabase write authorities. This section is a logical design, not SQL.

## 12. Operations, support and reconciliation

Required operational views:
- aggregate balances and ledger reconciliation status;
- orders awaiting verification, provider callback failures and refund/chargeback queues;
- entitlement/order mismatches;
- reward anomalies and capped/rejected claims;
- ad campaign review, pause and billing exceptions.

Sensitive actions require scoped staff RBAC, case linkage, immutable audit and dual control for financial adjustments. Ordinary support agents receive no direct balance-edit capability. Reconciliation records input totals, discrepancy, reviewer, resolution and linked compensating transaction. No manual SQL balance repair.

## 13. Required later acceptance evidence (not performed)

After separate explicit authorization:
- duplicate requests/callbacks never double-credit, double-debit, double-fulfill or double-claim;
- conflicting idempotency payloads are rejected;
- ledger entries balance and posted history remains immutable;
- balance projection reconciles to ledger;
- unverified/forged/expired/replayed receipts do not grant paid entitlements;
- refunds and revocations produce auditable compensating events;
- restore works from provider truth, not local preferences;
- offline game events remain pending until accepted by server;
- score/XP/Gold/entitlement are not conflated;
- rewarded-ad client callbacks alone never mint Gold;
- no-fill, timeout, consent denial and campaign pause remain safe and usable;
- unsuitable ad categories and private-data targeting are blocked;
- advertiser metrics are deduplicated and not trusted solely from client counters;
- support and finance roles cannot bypass dual control;
- existing Messaging and YOU & ME placements remain unchanged.

These are criteria only; none is marked passed.

## 14. Stop/go checklist

- [ ] Canonical identity mapping and session/revocation gates accepted.
- [ ] Exactly one ledger authority selected and documented.
- [ ] Existing PHP and Supabase financial schemas reconciled.
- [ ] Gold unit, pricing, currency, refund and entitlement policies approved.
- [ ] Marketplace, merchant, receipt verification and webhook evidence available.
- [ ] Reward validation and anti-replay policy approved.
- [ ] Ad audience, consent, category and verification policy approved.
- [ ] Finance/support RBAC, reconciliation, incident and backup procedures approved.
- [ ] Schema/migration/rollback plan receives separate explicit authorization.
- [ ] Owner separately authorizes source changes and later verification.

If any item is unresolved, financial features remain disabled and work stays documentation/review-only.

## 15. Source documents reconciled

- `docs/GOLD_WALLET_PURCHASES_REWARDS_ADVERTISING_AND_MONETIZATION_CONTRACT.md`
- `docs/MARKETPLACE_GOLD_PAYMENTS_REWARDS_AND_ADVERTISING_DELIVERY_BLUEPRINT.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`
- `docs/RELEASE_CANDIDATE_EVIDENCE_REGISTER_AND_GO_NO_GO_GOVERNANCE.md`

## 16. Explicit non-actions

Documentation-only. No Flutter/PHP source, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, payment provider, marketplace, ad provider, merchant account, secret, wallet, balance, order, purchase, subscription, reward, campaign, advertiser, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
