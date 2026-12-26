# Gapino — Gold, Wallet, Purchases, Rewards, Advertising and Monetization Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Type: product, API and data contract; design-only

## 1. Purpose and current evidence boundary

This contract defines the target commercial and reward architecture without activating it. It covers spendable Gold, wallet statements, virtual goods, subscriptions, payment orders, game rewards, advertising and sponsored campaigns.

Current evidence distinguishes three separate domains:
- Flutter Gold balance, cosmetics, reward history and several game reward paths are device-local SharedPreferences state. The local activity list is capped at 100 entries.
- The PHP/PostgreSQL repository schema has users, subscriptions and payment_orders; the PHP subscription checkout endpoint deliberately returns HTTP 501 until a provider and merchant credentials exist.
- The separately audited Supabase model has wallet_accounts, gold_transactions, reward_claims, reward_definitions, store_items and user_items, with owner-only reads and restricted client DML/RPC access. It is not proven to be connected to the PHP identity or active Flutter screens.

These are not one integrated wallet. No existing client balance, local history item, PHP payment order or Supabase account is silently treated as another domain's authoritative record. Repository presence is not evidence of deployment, merchant approval, provider configuration or settlement.

## 2. Product and trust principles

1. The server is authoritative for Gold, entitlements, paid orders, reward eligibility and campaign state.
2. The client may cache a server-confirmed snapshot and queue non-authoritative gameplay events; it may never mint Gold, mark an order paid, grant ownership or certify an ad view.
3. Gold is a virtual in-app unit, not cash, not withdrawable, not transferable between users and not a promise of monetary value unless a separately reviewed legal/business model explicitly changes that policy.
4. Core play and ordinary progression remain free. Do not sell ranked score, competitive advantage, paid contest entry or sponsor influence over results.
5. No purchase, ad view or subscription is required for essential safety, account access, support or ordinary use.
6. Prices, currency, taxes/fees where applicable, renewal terms, refund limitations and item expiry are visible before confirmation.
7. No dark patterns: no disguised ads, false scarcity, forced ad views, deceptive close controls, hidden recurring charges or obstructive cancellation.
8. Preserve Messaging, YOU & ME and other approved destinations in their established locations; this contract does not authorize navigation changes.

## 3. Identity and financial system boundary

Before any account-owned commercial feature is enabled:
- Complete the approved PHP-first identity/session foundation and prove a stable mapping between PHP user identity and the chosen financial service identity.
- Define one canonical account subject and explicit immutable mapping identifiers. Never infer that PHP users.id equals Supabase auth.uid().
- Use a server-to-server trust boundary for payment callbacks, provider verification, administrative adjustments and ad reward verification.
- Keep database service-role keys, payment secrets, webhook secrets and ad verification credentials on trusted servers only.
- Reject requests whose authenticated subject, wallet owner, order owner, item owner or reward claimant do not match.
- Do not merge existing local balances into real wallets automatically. Any future migration requires a separately approved, evidence-based policy with fraud review and an auditable opening-balance event.

## 4. Gold ledger and wallet contract

### 4.1 Authoritative ledger

Use an append-only, server-owned transaction ledger. Each financial event has an immutable transaction ID, wallet/account subject, transaction type and reason code, signed integer amount in the smallest Gold unit, currency/unit definition and schema version, balance-after snapshot, stable source type and source ID, idempotency key and canonical request-payload hash, status and timestamps, actor/service identity, correlation ID and optional reversal reference.

For multi-party or revenue accounting, use balanced double-entry journal lines grouped under one immutable journal transaction. Every journal must sum to zero within its accounting unit. The user's spendable Gold balance is derived from posted entries, not independently editable. If a materialized wallet balance is retained for efficient reads, update it in the same database transaction as journal lines and reconcile it against ledger totals.

Never UPDATE or DELETE posted ledger rows to correct history. Correct errors through a new compensating reversal/adjustment entry linked to the original. Posted rows remain immutable.

### 4.2 Amounts, rounding and concurrency

- Store amounts as integer minor units; never use floating-point values for Gold, fiat prices, tax or provider settlement.
- Define the Gold unit scale once and never change it silently.
- Store fiat currency as an explicit ISO currency code and amount in that currency's minor units. Document marketplace-specific currency representation; do not assume toman/rial display conversion.
- Define rounding mode and calculation order for discounts, taxes, FX and platform fees. Persist the final server-calculated price snapshot on the order.
- Reject negative prices and ambiguous zero-price semantics. Free catalogue grants use a distinct grant/entitlement event, not a zero-amount ledger row where the ledger constraint forbids zero.
- Lock the wallet row or use an equivalent serializable per-wallet transaction boundary before checking idempotency and available funds. Re-check idempotency after acquiring the lock.
- Atomically write debit/credit journal, balance projection, claim/order state and entitlement. Any failure rolls back all related writes.
- Enforce nonnegative spendable balance unless a separately approved credit facility exists. Never accept client-supplied balance-after values.

### 4.3 Idempotency and replay

Every mutating command requires a high-entropy idempotency key scoped to actor and operation. Persist a canonical hash of all semantically relevant request fields. Same key plus same payload returns the original stable result; same key plus different payload is rejected as a conflict. Lookup and insert occur under the wallet/order transaction lock. Retried network requests must not double-credit, double-debit, double-claim or double-deliver an item.

### 4.4 Statements and reconciliation

The wallet UI displays confirmed available balance, pending items separately, and paginated immutable activity with server timestamps and transaction IDs. Clearly label reward, purchase, refund, expiry and administrative correction.

Provide periodic reconciliation between ledger totals and balance projections, payment-provider settlement and order state, reward claims and reward journal entries, and store entitlements and successful purchases. Mismatches create an operational alert and review case; they are never silently repaired by trusting the client. Preserve an audit trail for every reconciliation action.

## 5. Catalogue, orders, purchases and entitlements

### 5.1 Catalogue and SKU model

A server-owned catalogue item has stable SKU, item type/category, localized title/description, price and currency, active/availability state, platform eligibility, inventory/quantity rules, start/end time, version, fulfillment type, entitlement duration and refund policy. The client receives a read-only catalogue projection. The server re-resolves SKU and eligibility at checkout; it does not trust client price, discount, currency, item metadata or ownership claims.

### 5.2 Order lifecycle

Recommended state machine:
created → awaiting_provider → provider_pending → paid → fulfilled
Alternate states: cancelled, expired, failed, refund_pending, partially_refunded, refunded, chargeback and manual_review.

Transitions are server-validated. A provider callback cannot move an order to paid until authenticity, merchant account, order reference, amount, currency, product, status, timestamp and replay window have been verified. Duplicate provider events are stored/deduplicated and return the original outcome. Conflicting callbacks move the order to review rather than granting twice.

Snapshot price, currency, SKU/version, quantity, tax/fees and user identity at order creation. Store provider event IDs under unique constraints. Retain raw callback payloads only as needed, encrypted/restricted and with defined retention; keep a redacted verification/audit record for support.

### 5.3 Marketplace and store billing

Select and document actual distribution and billing routes before implementation. For Google Play, Bazaar, Myket or any other marketplace:
- follow the marketplace's current developer/payment policies and product eligibility rules;
- distinguish marketplace-managed digital goods/subscriptions from permitted external payment flows;
- validate purchase tokens/receipts with the relevant trusted provider API or approved server verification method;
- acknowledge/consume/restore purchases as required by that marketplace;
- handle pending, cancelled, refunded, revoked, upgraded/downgraded and renewed subscriptions;
- never treat a client success screen or deep-link return as proof of payment;
- do not assume one marketplace's receipt format or policy applies to another.

Marketplace policy must be checked against current official documentation at implementation time. This contract does not assert merchant approval or working billing credentials.

### 5.4 Fulfillment, ownership and refunds

Grant a digital entitlement exactly once after verified payment or an approved reward. Ownership is keyed by account plus SKU/entitlement and records source order/claim, grant time, expiry, status and version. Restore purchases by querying provider-backed entitlements, not by trusting local preferences. Temporary items expire server-side. Permanent cosmetic ownership remains account-bound unless policy explicitly states otherwise.

Refund/revocation rules are defined per SKU. A refund creates a compensating ledger event and entitlement state transition. If an item has already been consumed or is non-revocable, disclose the policy before purchase and review marketplace/legal compliance. Never delete the original transaction to make a refund appear as if the purchase never occurred.

## 6. Reward issuance and game integrity

### 6.1 Separate progress, score, XP and Gold

Maintain distinct concepts: gameplay progress/checkpoints; raw score and performance metrics; XP/level progression; spendable Gold; cosmetic achievements/badges; paid entitlements. A score is not a wallet credit. A leaderboard result is not a reward claim. A client-side achievement animation is not an entitlement.

### 6.2 Eligible reward event

Every reward is linked to a server-recognized event containing account subject, game/mode/version, stable round/session ID and one-time event ID, challenge/seed or server-issued session token where applicable, submitted score/statistics and bounded metadata, server-calculated eligibility and award, claim period/cap and risk decision, and resulting immutable ledger transaction ID.

Server rules define allowed score ranges, question counts, timing constraints, round completion, stage eligibility and reward schedule. Prefer server-generated challenge parameters and server-calculated fixed/limited rewards over trusting arbitrary client score totals. Where full authoritative simulation is impractical, use conservative reward ceilings and anomaly review; never advertise client-only scores as verified competitive rankings.

### 6.3 Anti-replay, caps and abuse controls

- Unique event IDs and idempotent claim keys prevent repeat/replay.
- Enforce per-user, per-game, per-day and per-period caps server-side.
- Use rate limits, velocity/anomaly detection and manual review for exceptional patterns, with privacy minimization.
- Do not penalize users solely for unreliable network conditions or accessibility-related play patterns.
- Offline rounds may be saved as pending local events; they do not create spendable Gold until the server accepts them. Reconcile once online, reject duplicates deterministically and explain rejected claims without exposing fraud-detection internals.
- Maintain versioned reward definitions so a balance change cannot retroactively rewrite past claims.
- Separate administrative grants from game rewards; require reason, operator identity, approval and immutable audit.

### 6.4 Checkpoints and progression

Keep checkpoint snapshots versioned and account-bound after identity integration. Server validates monotonic progress and rejects impossible stage jumps or duplicate completion IDs. Recovery must not reset valid progress because of a client retry. Do not add Gold costs to ordinary stage unlocks; keep core progression free. Competitive mode, if introduced, requires authoritative matchmaking/session/result infrastructure and remains separate from local practice simulation.

## 7. Advertising and sponsored campaigns

### 7.1 Placement and formats

Use explicit stable placement IDs and a centrally managed allowlist: low-density banner in suitable non-interaction surfaces; interstitial only at natural transitions and under conservative frequency caps; opt-in rewarded placement for a clearly stated non-competitive cosmetic/convenience reward; sponsor card or sponsored season with persistent disclosure.

Never place ads over navigation, controls, message composition, active questions, match play, safety/report flows or essential account tasks. No forced ad view to continue ordinary play. A no-fill response leaves the app usable.

### 7.2 Consent, audience and privacy

Before selecting a provider, determine intended audience/age rating, target markets and applicable privacy obligations. Use age-appropriate inventory and consent flows. Disable personalized targeting where required and offer meaningful preference controls where legally required. Do not use sensitive attributes, private messages, contact lists, precise location or inferred vulnerabilities for targeting. Prefer contextual placement and aggregate reporting. Define data minimization, retention and deletion obligations.

Exclude unsuitable categories, including gambling, alcohol, tobacco/nicotine, adult content, deceptive financial products and other categories prohibited by policy or audience rating. Provide a report route for unsuitable or misleading promotions. Never present sponsored content as independent editorial/game content.

### 7.3 Rewarded ad verification

Rewarded ads are voluntary and disclose the exact reward and any cap before viewing. A client callback is only a signal to the server, never proof. Verify completion using the provider's signed server-side verification mechanism where supported; validate provider, app/placement, event ID, user binding, timestamp, signature and replay uniqueness. If a provider cannot supply trustworthy verification, do not grant spendable Gold from its client callback. Prefer cosmetic or non-ranked rewards with strict caps. Show pending until verification completes; handle timeout/no-fill without charging the user or falsely awarding a reward.

### 7.4 Advertiser campaign lifecycle

Recommended lifecycle:
draft → submitted → under_review → approved/rejected → scheduled → active → paused/completed/expired
with appeal and withdrawn states.

Each campaign includes verified advertiser owner, creative/destination, category, disclosure, target placement, schedule/time zone, budget/bid model, spend cap, frequency cap, audience/privacy configuration, moderation result, reviewer identity/reason, billing state and reporting window. Validate destinations and creatives, screen prohibited content, provide reviewer audit history and appeals, and support immediate pause/takedown. Advertisers never influence scores, question answers, rankings, moderation outcomes or private user data.

Impressions/clicks must be provider/server measured or integrity-protected, deduplicated and rate-limited. Never accept arbitrary client counters as billable truth. Define invalid-traffic handling, refunds/credits, advertiser invoices and aggregate reporting before selling campaigns. The current local ad-center draft remains visibly a local draft until this lifecycle exists.

## 8. Subscriptions and recurring entitlements

A subscription record is a projection of verified provider events, not a client-controlled boolean. Store provider, external subscription ID, product/base-plan, purchase-token reference, start/renewal/expiry times, grace/hold/cancel state, last verified event and linked order. Process renewals, retries, pauses, cancellation, upgrade/downgrade, refunds and revocation idempotently. Cancellation stops future renewal according to provider rules; it does not erase already-paid access. Clearly disclose price, billing period, renewal, trial conversion and cancellation path. Subscription benefits must not create unfair ranked advantage or gate essential safety/account functions.

## 9. Proposed data model (design only)

Logical entities; final physical placement depends on the approved identity/backend decision:
- wallet_accounts: one per canonical account, unit version, cached posted balance and updated_at.
- ledger_journals: immutable transaction envelope, operation, idempotency key, payload hash, source, actor and timestamps.
- ledger_entries: immutable balanced debit/credit lines, account, integer amount, currency/unit and references.
- reward_definitions: versioned rule, eligibility, period, caps and active window.
- reward_events: server-recognized round/session/event, game version, metrics, validation and risk status.
- reward_claims: unique account plus reward plus period/event, linked journal/ledger transaction.
- catalog_items: SKU, type, version, localized content, price/currency, availability, fulfillment and refund policy.
- orders and order_lines: immutable price/catalog snapshots, user, state, provider and settlement references.
- provider_events: unique provider event ID, verification outcome, payload hash and order/subscription linkage.
- entitlements/user_items: account ownership, source, state, quantity and expiry.
- subscriptions: provider-backed state projection and verified lifecycle.
- ad_campaigns, ad_creatives, ad_placements, ad_reviews, ad_events and advertiser_billing: ownership, moderation, delivery, caps, spend and audit.
- audit_events and reconciliation_runs: immutable operator/system actions, discrepancies and resolution evidence.

All account-owned rows require owner-scoped access. Client-facing roles receive only necessary SELECT and narrowly scoped RPC execution. Financial writes occur in trusted transaction functions/services with pinned search paths, strict EXECUTE ACLs and explicit authorization. Broad service-role credentials never enter the app; any service-role use is server-only and least-privilege by operational boundary. Review indexes against real query patterns before DDL.

## 10. API contract outline (proposed, not implemented)

Authenticated reads:
- GET /v1/wallet — confirmed balance, unit version and pending summary.
- GET /v1/wallet/transactions?cursor=... — stable cursor-paginated activity.
- GET /v1/store/catalog — active catalogue projection.
- GET /v1/store/entitlements — account-owned items and expiry.
- GET /v1/orders/{id} — owner-only order status.
- GET /v1/subscription — verified subscription projection.
- GET /v1/ads/preferences — consent and eligible placement settings.

Idempotent commands:
- POST /v1/rewards/events — submit a round/event for server validation.
- POST /v1/rewards/{reward_key}/claim — claim an eligible server-defined reward.
- POST /v1/store/orders — create order from server SKU and price snapshot.
- POST /v1/store/orders/{id}/confirm — request server-side provider verification; client proof is never final.
- POST /v1/ads/rewarded/verification — provider/server verification ingress, not an open client mint endpoint.
- POST /v1/ads/campaigns and POST /v1/ads/campaigns/{id}/submit — advertiser-owned draft and submission after advertiser identity/authorization exists.

Provider webhooks are separate authenticated ingress routes with signature verification, replay protection, event dedupe and rate limiting. Moderator and finance operations use separate staff authorization, step-up authentication where appropriate, and immutable audit records.

## 11. Observability, support and operational controls

Track aggregate, privacy-minimized metrics for ledger reconciliation, idempotency conflicts, failed fulfilment, refund latency, provider callback failures, reward acceptance/rejection, ad verification/no-fill, campaign review backlog and suspicious velocity. Never log OTPs, raw payment secrets, full card data, ad identifiers or sensitive targeting profiles.

Define runbooks for stuck orders, duplicate callbacks, ledger mismatch, lost entitlements, provider outage, refund, campaign takedown, reward abuse and account deletion. Support agents see only minimum transaction evidence; high-impact manual adjustments require dual approval and a reason code.

## 12. Acceptance criteria

1. Canonical identity mapping and session authorization are complete and reviewed.
2. Wallet balance equals the posted ledger projection; ledger entries are append-only and corrections are compensating entries.
3. Every mutating operation is idempotent and rejects same-key/different-payload replay.
4. Wallet locking and re-check prevent concurrent duplicate grants/purchases.
5. Zero-price/free-item semantics are explicit and compatible with ledger constraints.
6. Orders verify provider, signature, amount, currency, product, user and event uniqueness before fulfillment.
7. Refund, revocation, renewal, cancellation and restore paths are defined and auditable.
8. Entitlements are delivered once and are account-restorable.
9. Game rewards are server-eligible, bounded, capped and linked to a unique accepted event; score, XP and Gold remain distinct.
10. Offline submissions remain pending until server acceptance and cannot mint spendable Gold.
11. Ads are disclosed, age/privacy appropriate, frequency-capped and never block essential use.
12. Rewarded ad credit requires trusted provider verification and replay protection.
13. Advertiser ownership, moderation, budget, schedule, billing, takedown and reporting are operational before campaigns are sold.
14. Reconciliation and support runbooks detect and explain mismatches.
15. No client, anonymous role or untrusted staff path can directly mutate financial state.

## 13. Implementation sequence and dependencies

1. Confirm target markets, audience rating, business model and marketplace billing constraints.
2. Complete canonical identity/session foundation; settle PHP/Supabase ownership and financial source of truth.
3. Review existing live Supabase constraints/RPC contracts and decide whether to repair that domain or consolidate into a single approved backend. Do not create a third wallet.
4. Design final ledger, idempotency, locking and reconciliation; resolve recorded zero-price, payload-binding, claim/credit-key and concurrency gaps.
5. Implement account-bound game progress and validated reward events before spendable game rewards.
6. Implement catalogue, orders, provider verification, entitlements, refunds and subscription lifecycle.
7. Implement ad consent/provider selection and one verified opt-in rewarded placement before other ad formats.
8. Implement advertiser submission, review, scheduling, billing and reporting before accepting live campaigns.
9. Integrate read-only client projections and explicit pending/confirmed UI states.
10. Perform security, accounting, marketplace-policy and device verification only after the owner explicitly lifts the current verification hold.

Dependencies are sequential where identity, authorization or financial consistency is involved. Independent policy/documentation work may proceed in parallel; production data and money flows may not.

## 14. Explicit non-actions and limitations

- No Flutter, PHP or backend source code was changed.
- No database schema, migration, SQL, RLS policy, grant, function, trigger, RPC, production row or Supabase setting was changed.
- No payment, marketplace, ad-network or other provider was selected, configured or contacted.
- No campaign, order, wallet, reward, purchase or entitlement was created.
- No tests, Flutter analysis, app execution, PHP/Composer command, workflow dispatch, APK/AAB build or deployment was run.
- No claim is made that any commercial feature is live, integrated, compliant or production-ready.
- This contract is a design specification; implementation requires separate authorization and current provider-policy review.
