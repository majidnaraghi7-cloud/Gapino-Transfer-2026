# Gapino — Marketplace, Gold, Payments, Rewards and Advertising Delivery Blueprint

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only reconciliation and delivery map. No commercial feature is activated by this document.

## 1. Purpose and non-negotiable boundaries

This blueprint converts the existing Gold/commerce contract, ledger consistency review and advertising/payment readiness audit into dependency-ordered delivery packages. It is not a replacement for the detailed domain contract and does not claim that a payment provider, merchant account, campaign service or wallet is operational.

The existing Gold/rewards and advertising surfaces retain their approved navigation positions. Messaging and YOU & ME destinations are outside this scope and must not be moved or removed.

The current owner hold remains active: no tests, Flutter analysis, app execution, PHP/Composer commands, database writes/migrations, RPC calls, workflow dispatch, APK/AAB build or deployment. This step is documentation-only.

## 2. Current state: three separate domains

Repository evidence must remain accurately described:
1. Flutter Gold balance, cosmetics, rewards and ad drafts use device-local SharedPreferences state. The local Gold activity list is capped at 100 items; it is not a complete account statement.
2. PHP/PostgreSQL contains users, subscriptions and payment_orders foundations. Subscription checkout deliberately returns HTTP 501 pending provider integration and merchant credentials.
3. The separately audited Supabase model contains wallet_accounts, gold_transactions, reward_claims, reward_definitions, store_items and user_items. Its existence does not prove Flutter integration, PHP identity mapping or production use.

These domains must not be silently merged. A local coin balance is not a verified wallet balance; a PHP payment order is not a Supabase Gold transaction; a Supabase reward claim is not automatically a game entitlement.

## 3. Product rules and trust model

- Server authority is required for account Gold, purchases, paid entitlements, subscription status, reward credits, campaign billing and advertiser publication.
- Client-side values are display caches or untrusted commands. The client cannot mint Gold, confirm payment, verify an ad view, approve a campaign or grant ownership.
- Gold is a non-cash, non-withdrawable, non-transferable in-app unit under the current product contract.
- Ordinary app access and core game progression remain available without purchases or forced advertising.
- Do not sell competitive score, ranked placement or unfair gameplay advantage.
- No paid random-reward/loot-box mechanic is introduced.
- Show price, currency, renewal, duration, eligibility, expiry and refund policy before confirmation.
- Ads must be clearly labeled, reviewed, age/content appropriate and privacy-conscious. No disguised ads, forced viewing, false scarcity, obstructive cancellation or deceptive recurring billing.
- Do not treat repository schema or a local UI state as evidence of merchant/provider approval.

## 4. Canonical identity and domain ownership gate

Before wallet, purchases, subscriptions, ad billing or account-owned campaigns are enabled:
1. Complete the approved PHP-first session and account-linking foundation.
2. Select a canonical account subject for each domain and document immutable mapping identifiers.
3. Explicitly decide whether PHP or Supabase owns wallet, catalogue, order, subscription, reward and campaign state. A dedicated billing service is also a possible future decision, not an assumed current system.
4. Define trusted server-to-server boundaries for marketplace verification, payment callbacks, refunds and ad reward callbacks.
5. Keep service-role, payment, webhook and ad-verification secrets server-side.
6. Do not equate PHP users.id, Supabase auth.uid(), marketplace purchase token, wallet owner or advertiser identity without a verified mapping.

No dual-write and no local-balance migration by default. Any migration of local balances requires explicit approval, evidence, fraud review and auditable opening entries.

## 5. Financial correctness requirements

### 5.1 Ledger and balance

Use an append-only server-owned ledger. Monetary and Gold amounts use integer minor units, never floating point. Each transaction includes immutable ID, account subject, signed amount, unit/currency, reason, source object, idempotency key, canonical payload hash, status, timestamps, actor/service, correlation ID and optional reversal reference.

For financial flows requiring counterpart accounting, use balanced journal entries; each journal must balance within its unit. If a materialized balance is retained, update it atomically with the ledger in one transaction. Posted history is never edited/deleted; corrections use linked compensating entries.

### 5.2 Idempotency and concurrency

For every credit, debit, claim, purchase, refund and fulfillment:
- require a stable high-entropy idempotency key;
- bind it to actor, operation, object and canonical semantic payload hash;
- acquire the wallet/order transaction lock before checking and inserting the key;
- re-check after acquiring the lock;
- same key + same payload returns the original stable result;
- same key + different payload returns conflict;
- atomically persist ledger, balance projection, claim/order state and entitlement;
- enforce nonnegative available balance unless an explicitly approved credit model exists.

This directly addresses the recorded gaps: idempotency not bound to payload, cross-reward UUID reuse, check-before-lock races, non-deterministic purchase retry and non-atomic local compensating writes.

### 5.3 Zero-price products

Choose one explicit semantic before implementation:
- free catalogue grant: issue an entitlement/grant event with no zero-value ledger row; or
- paid product: positive price and normal purchase transaction.

Do not attempt to insert a zero-amount transaction where the ledger requires nonzero amounts. Keep free grants distinguishable from paid orders in reporting and audit.

### 5.4 Reconciliation

Reconcile ledger totals against materialized balances, orders against marketplace settlement, reward claims against credits, and purchases against entitlements. Mismatches create an alert and review case; never auto-correct by trusting the client. Preserve original evidence and every manual adjustment.

## 6. Catalogue, store and purchase lifecycle

### 6.1 Catalogue

Server owns SKU, item type, localized content, price, currency, version, availability window, platform eligibility, quantity, fulfillment, entitlement duration and refund policy. Flutter receives read-only catalogue projections. At checkout, server re-resolves all fields; client price, discount, SKU metadata and ownership are not authoritative.

### 6.2 Order lifecycle

Proposed states:
- created
- awaiting_provider
- provider_pending
- paid
- fulfilled
- cancelled / expired / failed
- refund_pending / partially_refunded / refunded
- chargeback / manual_review

Only a verified trusted provider event can transition an order to paid. Verify signature/authenticity, merchant account, provider order reference, amount, currency, SKU, status, timestamp and replay window. Deduplicate provider event IDs. Conflicting callbacks enter manual review, never grant twice.

### 6.3 Marketplace-specific policy

Before implementation, select Bazaar, Myket, Google Play or other marketplace route separately. Verify current official policy and receipt-verification requirements for each distribution channel. Implement pending/cancelled/refunded/revoked/renewed/restored states. A client success screen or return deep link is never payment proof. Do not assume one marketplace's policy or token format applies to another.

### 6.4 Fulfillment and refunds

Grant ownership once after verified payment or approved reward. Entitlement records bind account, SKU/version, source order/claim, grant time, expiry and state. Restore purchases from provider-verified entitlement state, not SharedPreferences. Refunds use compensating ledger events and explicit entitlement transitions; never delete the original transaction.

## 7. Game rewards and Gold separation

Keep five distinct data concepts:
1. gameplay progress/checkpoints;
2. score and performance metrics;
3. XP/level progression;
4. spendable Gold;
5. achievements and paid entitlements.

A score is not a wallet credit. A client animation is not proof of reward. Each eligible reward requires a stable server-recognized game/session/event ID, authenticated account, bounded metrics, game/mode/version, challenge/session context, server-defined eligibility, reward cap and unique claim key.

Prefer server-issued challenge parameters and server-calculated fixed awards. If full authoritative game simulation is impractical, use conservative caps, anomaly detection and manual review; do not label client-only results as verified competitive rankings.

Enforce per-account, per-game, per-day and per-period caps; detect replay, impossible score/timing, repeated event IDs, account farming and device/account anomalies proportionately. Avoid collecting invasive device fingerprints. Reward decisions and reversals are auditable.

## 8. Advertising and sponsored campaign lifecycle

### 8.1 Draft ownership decision

Current drafts are slot-indexed local preferences, not account-bound campaign records. Choose either:
- explicitly local disposable drafts, isolated/cleared on logout or account switch; or
- authenticated server-owned advertiser drafts after identity and ownership checks.

Do not silently migrate local drafts into advertiser accounts.

### 8.2 Campaign model

Server-owned campaign fields include advertiser account, campaign ID/version, objective, placement, creative assets, destination URL, targeting constraints, schedule/timezone, budget/currency, frequency cap, status, moderation decision/reason, reviewer, billing state, event totals, appeal and audit metadata.

Lifecycle:
draft → submitted → under_review → approved/rejected → scheduled → active → paused/completed/expired.
Appeal and resubmission are explicit transitions. Only authorized reviewers can approve/reject; advertiser cannot approve their own campaign.

### 8.3 Creative and advertiser safety

Validate ownership/rights of creative and destination, URL safety, prohibited categories, misleading claims, privacy disclosure, age-appropriate inventory and clear sponsored labeling. Provide report controls and reviewer audit trails. Minimize personal data and avoid sensitive-trait targeting.

### 8.4 Impression, click and billing integrity

Client-reported impressions/clicks are untrusted signals. Define server-issued event/session tokens, deduplication, rate limits, invalid-traffic filters and reconciliation. Billable events require a documented measurement rule and auditable server validation. Never charge advertiser or credit user solely from an unverified client callback.

### 8.5 Rewarded advertising

If rewarded ads are later enabled, require provider-side server verification, signed callback validation, event dedupe, user/session binding, placement and reward-rule validation, caps and replay protection. A client SDK callback alone cannot mint Gold. Rewarded ads remain optional and cannot gate core play or essential account functions.

## 9. Proposed API domains (not implemented)

All commands authenticate server-side, derive actor from session, validate ownership/eligibility and support stable idempotency where mutating.

### Wallet and catalogue
- `GET /v1/wallet`
- `GET /v1/wallet/transactions?cursor=...`
- `GET /v1/store/catalog?platform=...`
- `POST /v1/store/orders`
- `GET /v1/store/orders/{order_id}`
- `POST /v1/store/orders/{order_id}/restore` (provider-backed reconciliation, not client assertion)

### Rewards
- `POST /v1/rewards/claims`
- `GET /v1/rewards/claims?cursor=...`
- `GET /v1/rewards/definitions`

### Subscriptions
- `GET /v1/subscription`
- `POST /v1/subscription/orders`
- `GET /v1/subscription/orders/{order_id}`
- Provider callbacks are private server endpoints, not public client mutation routes.

### Advertising
- `POST /v1/advertiser/campaigns`
- `PATCH /v1/advertiser/campaigns/{id}` (draft-only editable fields)
- `POST /v1/advertiser/campaigns/{id}/submit`
- `GET /v1/advertiser/campaigns?cursor=...`
- `GET /v1/ads/feed` (only approved, eligible, scheduled/active inventory)
- `POST /v1/ads/events` (untrusted measurement signal; server validation required)

These are target contracts only. Do not create routes or migrations until the owner authorizes implementation and identity/ownership choices are settled.

## 10. Flutter integration map

Known touchpoints:
- `lib/main.dart`: local GameScore balance, reward history and cosmetic purchase paths; must become a presentation/cache layer only after server contract approval.
- Existing Gold/reward/store pages: display server-confirmed wallet snapshot, pending states, paginated statement, catalogue and entitlement state.
- Existing ad center: currently slot-indexed local drafts; must clearly distinguish local draft from submitted campaign and moderation state.
- `lib/api_service.dart`: currently no established Gold/store/campaign API integration in the reviewed audit; future typed repositories belong behind this boundary.
- Account/session bootstrap and secure-storage work must precede any account-owned financial request.

Use typed repositories and explicit loading/offline/pending/rejected/reconciliation states. On account switch, isolate wallet cache, purchase state, campaign drafts and pending requests by account. Never replay a financial command under a different account. Display server timestamps and stable transaction/order IDs; label the existing 100-entry local list as recent local activity until replaced.

## 11. Work packages and dependency order

### C0 — Identity and ownership decision
Approve canonical account identity, PHP/Supabase mapping, domain owner for wallet/orders/subscriptions/rewards/campaigns, and server secret boundary.
Acceptance: each account-owned record has one authoritative subject; cross-domain mapping is verified; no client or ambiguous token can read/write another account's records.

### C1 — Ledger correctness
Resolve idempotency payload binding, lock/recheck ordering, deterministic retries, zero-price semantics, atomic ledger/balance/claim/ownership and reconciliation.
Acceptance: concurrent same-key requests create one outcome; changed payload conflicts; ledger and projection reconcile; free grants create no invalid zero ledger rows.

### C2 — Catalogue and entitlement
Define SKU/version, platform eligibility, purchase, fulfillment, restore, expiry and refund policy.
Acceptance: no client-supplied price is trusted; entitlement grants once; restore is provider-backed; refunds preserve original history.

### C3 — Payment provider and subscription
Select marketplace/provider and implement signed verification, event dedupe, order lifecycle, renewals, refunds and reconciliation.
Acceptance: forged, stale, wrong-amount, wrong-currency, wrong-merchant and duplicate callbacks never grant twice; checkout remains disabled until this gate passes.

### C4 — Game reward integrity
Define per-game server reward rules, event identity, anti-replay, caps and anomaly review.
Acceptance: repeated claims cannot credit twice; score/progress/XP/Gold remain separate; client-only callback cannot mint Gold.

### C5 — Advertising operations
Choose draft ownership, advertiser onboarding, campaign moderation, placement, billing and event integrity.
Acceptance: unapproved campaigns never enter ad feed; all ads labeled; unsafe creatives/destinations blocked; advertiser and reviewer actions audited.

### C6 — Flutter account integration
Connect wallet/catalogue/orders/rewards/campaigns to approved APIs; remove authority from local preference values without destroying user-visible local history unexpectedly.
Acceptance: UI distinguishes local cache from confirmed state; account switch cannot leak or replay; network timeout resolves by querying idempotent server state.

### C7 — Operations and release gate
Set secrets, monitoring, callback alerts, reconciliation jobs, support runbooks, retention, backup/restore and incident procedures.
Acceptance: provider outage, duplicate callback, ledger mismatch, refund, compromised credential and restore scenarios have evidence-backed recovery paths.

No package may skip its dependency gate. Payment checkout and campaign publication stay disabled until their respective server and operational acceptance criteria pass.

## 12. Cross-domain acceptance scenarios

| Scenario | Expected result |
|---|---|
| Same reward claim retried | Same stable result; no duplicate Gold |
| Same idempotency key, different reward payload | Conflict; no second credit |
| Two concurrent purchases spend same balance | Wallet lock/transaction prevents overspend |
| App closes between debit and entitlement | Atomic server transaction leaves either both committed or neither |
| Free catalogue item claimed | Entitlement grant; no invalid zero ledger entry |
| Provider callback repeated | Event deduplicated; no duplicate fulfillment |
| Callback has wrong amount/currency/SKU | Manual review or rejection; no entitlement |
| Purchase refunded | Compensating ledger entry and defined entitlement transition |
| Client says rewarded ad completed | No credit without trusted server verification |
| User changes account on shared device | No wallet/campaign/order cache or pending action crosses accounts |
| Advertiser submits unsafe creative | Rejected with reason and auditable review |
| Client reports inflated ad impressions | Server validation and reconciliation prevent automatic billing |
| Provider unavailable | Order remains pending/unknown; UI does not claim paid |
| Local legacy Gold exists | Not silently imported as server balance |

## 13. Owner decisions required before implementation

1. Canonical identity and PHP/Supabase financial-domain ownership.
2. Gold unit scale and exact display semantics.
3. Whether Gold remains strictly non-transferable and non-cash (current contract says yes).
4. Free-item grant semantics and catalogue versioning.
5. Marketplace/payment routes for each distribution channel.
6. Subscription products, renewal, grace period, cancellation and refund policy.
7. Reward rules and caps for each game/mode.
8. Advertiser eligibility, prohibited categories, moderation staffing and appeals.
9. Ad inventory, measurement and billing model.
10. Local ad-draft retention and account-switch behavior.
11. Financial/support record retention and reconciliation ownership.

Do not guess these decisions in source code or production configuration.

## 14. Risk register

| Risk | Impact | Control |
|---|---|---|
| PHP/Supabase identity mismatch | Wrong-account wallet or entitlement | Canonical subject + verified mapping |
| Check-before-lock idempotency | Duplicate credits/debits | Lock then re-check unique key |
| Payload-unbound idempotency | Replay key reused for different reward | Canonical payload hash |
| Zero-price ledger mismatch | Failed or inconsistent free purchase | Separate free grant event |
| Local balance treated as real | Fraud, user disputes, cross-device mismatch | Server-authoritative wallet |
| Unsigned payment callback | Unauthorized paid state | Signature/provider verification |
| Duplicate provider event | Double fulfillment | Unique provider event + idempotency |
| Client-only ad verification | Unbacked Gold credit | Provider server verification |
| Unmoderated campaign | Unsafe/deceptive ad delivery | Review, appeals and audit |
| Ad event manipulation | Incorrect billing | Server validation and reconciliation |
| Hidden recurring charge | Consumer harm | Clear terms, confirmation and cancellation |
| Premature activation | Financial and reputational loss | Separate package gates and explicit release approval |

## 15. Non-actions and evidence boundary

This document does not authorize implementation. No Flutter/PHP source, dependency, database schema/data, RPC, RLS, grant, function, trigger, Storage bucket, Auth identity, payment provider, marketplace account, advertiser account, campaign, ad event, secret, workflow or deployment was changed.

No tests, Flutter analysis, app execution, PHP/Composer command, Supabase RPC, SQL migration, workflow dispatch or APK/AAB build was run. Existing local balances and ad drafts were not migrated or altered. Main remains untouched.

When implementation is later authorized, provide reviewed source diffs, migration plans, provider policy checks, threat/privacy review and acceptance evidence. Runtime QA and release build remain a separate explicit authorization gate.

## 16. Related contracts

- `docs/GOLD_WALLET_PURCHASES_REWARDS_ADVERTISING_AND_MONETIZATION_CONTRACT.md`
- `docs/GOLD_LEDGER_AND_PURCHASE_CONSISTENCY_REVIEW.md`
- `docs/ADVERTISING_STORE_GOLD_AND_PAYMENT_READINESS_AUDIT.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/INFRASTRUCTURE_DEPLOYMENT_OBSERVABILITY_BACKUP_AND_RECOVERY_CONTRACT.md`

---
End of design-only blueprint.
