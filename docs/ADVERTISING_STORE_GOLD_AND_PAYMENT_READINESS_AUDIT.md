# Gapino — Advertising, Store, Gold and Payment Readiness Audit

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: read-only source review of Flutter ad/store flows, PHP API/schema, and previously recorded live Supabase Gold/RPC audits.

## Scope and system boundary

Gapino currently contains two distinct backend/data domains that must not be conflated:
1. The PHP/PostgreSQL backend described by `backend/database/schema.sql`, which contains users, OTP, messaging, subscriptions, payment_orders and reports.
2. The Supabase project financial model, which contains wallet_accounts, gold_transactions, reward_claims, reward_definitions, store_items and user_items.

The reviewed Flutter Gold/store screens currently use local `GameScore`/SharedPreferences state. The presence of PHP subscription tables or Supabase financial RPCs does not mean the Flutter client is connected to either domain. The API client has no Gold/store/campaign methods in the reviewed source, and `lib/main.dart` does not wire the app to the API client.

## Findings

### COM-01 — Advertising has no server campaign lifecycle

The five-slot ad center stores title, description, contact and duration under local SharedPreferences keys `gapino_ad_<index>_...`. The UI explicitly describes these as device-local drafts and says submission, scheduling and publication require an advertising service and management panel. The reviewed PHP route list contains no campaign create/list/submit/review/publish endpoints; the API client contains no ad campaign methods.

**Impact:** No actual advertiser submission, account ownership, moderation, scheduling, inventory allocation, campaign billing, impression/click reporting or publication status is established by the current client/backend.

**Required direction:** Define a server-owned campaign model and lifecycle: draft → submitted → under_review → approved/rejected → scheduled → active → paused/completed/expired. Include advertiser ownership, validated creative and destination, prohibited-content checks, reviewer identity, reason codes, appeal, campaign budget, billing state, placement, schedule, frequency cap, impression/click event integrity, audit log and retention. Never accept client-reported impressions or payment completion as authoritative.

### COM-02 — Ad draft state is not account-bound

Drafts are loaded and saved by numeric slot index in SharedPreferences. The inspected flow does not scope drafts to a signed-in account or isolate them when account context changes.

**Impact:** Drafts can persist on a shared device and may be visible after an account switch. The current design is explicitly local, not a cloud campaign draft.

**Required direction:** Decide whether drafts are disposable device-local drafts or account-owned server records. If local, label them and clear/isolate on logout/account switch according to the privacy policy. If account-owned, persist only after authenticated identity/session integration and server-side ownership checks.

### COM-03 — PHP subscription checkout is deliberately unavailable

The PHP API exposes `GET /v1/subscription` for the current user's subscription summary. `POST /v1/subscription/checkout` returns HTTP 501 with an explicit message that payment-provider integration and merchant credentials are required. The PHP schema has `subscriptions` and `payment_orders`; payment_orders require positive amount and default currency IRR, but the reviewed schema does not itself provide a verified provider callback/signature flow, reconciliation state machine, refund path or unique provider-event/idempotency contract.

**Impact:** Subscription display has a basic backend read path, but purchase/renewal is not operational. A table definition is not a payment integration.

**Required direction:** Select the actual payment provider and marketplace policy first. Define order creation, immutable price/currency snapshot, provider redirect/token, signed callback verification, event deduplication, amount/currency/order matching, state transitions, expiry, refund/chargeback, reconciliation and support evidence. Never activate a subscription from a client callback or an unsigned provider payload.

### COM-04 — Local Gold balance and cosmetic purchases are not account-authoritative

The active Flutter screen explicitly says the Gold balance and purchases are stored on the device and not synchronized with an account/server wallet. Cosmetic ownership, balance and history are local SharedPreferences-backed state. The local history is capped at 100 records and is described as local recent activity.

**Impact:** Local balance and ownership are not transferable account assets, cannot safely support cross-device use, and should not be presented as a server-confirmed financial statement. Local rollback is compensating persistence, not a database transaction.

**Required direction:** Treat local values as a temporary UI cache only. Once identity integration is complete, load wallet balance and ownership from the authenticated authoritative service; perform purchases/rewards as idempotent server transactions; reconcile after timeouts and account changes. Do not migrate local client balances into real wallets without a separately approved, abuse-resistant migration policy.

### COM-05 — Supabase financial model has a sound authorization outline but important correctness gaps

The existing live catalog audit records owner-only authenticated SELECT for wallet/ledger/claims/items, no direct authenticated DML on the reviewed financial tables, and restricted EXECUTE on the internal Gold helper. Public reward/purchase wrappers derive the actor through authenticated context. These are positive foundations.

The same audit records the following blockers:
- zero-price catalogue items are allowed, while ledger rows require nonzero amounts; the current purchase implementation attempts a zero-amount ledger entry for a free item;
- Gold credit idempotency keys are not bound to a canonical payload;
- a reused request UUID across different rewards can produce a claim/credit mismatch;
- credit and purchase flows check for an existing key before taking the wallet lock and do not re-check after locking, leaving a concurrency race;
- purchase retries do not verify the same item payload or replay the original stable result;
- reward_claims.reward_id lacks a standalone leading-key index, pending workload/query-plan review;
- service_role has broad effective privileges and must remain strictly server-side.

No RPC was called as part of this audit; these are findings from previously recorded read-only function/catalog review, not runtime reproductions.

**Required direction:** Decide free-item semantics; bind idempotency to operation + canonical request payload; acquire per-user wallet lock then re-check the key; atomically update wallet, ledger, claim and ownership; return deterministic original outcomes for retries; reject same-key/different-payload requests; retain strict RPC ACLs and server-only privileged credentials. Review the FK index against real query plans before any DDL.

### COM-06 — PHP and Supabase payment/Gold systems are not yet one identity or transaction domain

The PHP API uses its own bearer-token/session model. The reviewed integration audit records that the PHP token is not a Supabase JWT and the identity bridge is not implemented. The PHP schema's payment_orders/subscriptions are separate from the Supabase Gold ledger and wallet tables.

**Impact:** The app cannot safely treat a PHP user ID, Supabase auth.uid(), wallet owner, payment customer and store owner as interchangeable identifiers until the account-link/session contract is implemented and verified.

**Required direction:** Choose a canonical identity and linking flow; explicitly bind PHP user ↔ Supabase Auth user with proof-of-control and conflict/recovery handling. Keep provider secrets and service-role credentials server-side. Define whether subscriptions are PHP-owned, Supabase-owned or handled by a dedicated billing service, then document one authoritative source of truth.

### COM-07 — Reward source and monetization are not yet separated by trust level

Game rewards currently update local balance and history through local game callbacks. The Supabase model offers reward definitions and claim RPCs, but the active Flutter app is not connected to those RPCs. The source audit also records that a local score entry point lacks bounds/idempotency at the shared reward boundary.

**Impact:** Local gameplay rewards cannot be treated as secure server-approved credits, and any future rewarded-ad credit must not be granted based only on a client callback.

**Required direction:** Separate non-economic local score display from server-approved reward issuance. Use server-owned event IDs, per-game rules, bounded score metrics, anti-replay checks and verified ad-provider callbacks. Make free progression available without requiring purchases or rewarded ads.

## Recommended implementation order

1. Finalize canonical identity/session and account-linking contract across PHP and Supabase.
2. Decide the authoritative ownership boundary for subscriptions, wallet, store catalogue and purchase ledger.
3. Remediate Gold RPC idempotency, locking, payload binding, zero-price semantics and deterministic replay in a reviewed migration plan.
4. Design payment-provider order/callback/refund/reconciliation flow; keep checkout disabled until credentials and signature verification are in place.
5. Design advertiser ownership, campaign moderation, inventory, billing and event measurement; keep campaign submission/publication disabled.
6. Integrate Flutter reads and commands only after server contracts and authorization are approved.
7. Define account-switch/logout cleanup, local draft treatment and wallet reconciliation.
8. Only after the owner explicitly lifts the hold, stage-test concurrency, duplicate retries, callback forgery/replay, payment reconciliation, account isolation, rollback and recovery.

## Product and safety safeguards to retain

- Keep the current clear disclosure that ad drafts and Gold state are local until real services are connected.
- Do not imply that a local toggle, purchase receipt, draft status or client event is a server-confirmed outcome.
- Keep free game progression available; do not make purchases necessary to access core gameplay.
- No paid random-reward/loot-box mechanic is introduced by this design.
- Ads require moderation, clear sponsorship labeling, privacy controls and appropriate age/content restrictions before public delivery.
- Do not collect unnecessary advertiser contact or end-user tracking data.

## Non-actions and verification boundary

This was a read-only source/catalog-document reconciliation. No payment, subscription checkout, ad submission, campaign event, Gold RPC, Supabase mutation, SQL migration, DDL, DML, grant, policy, function, trigger, Storage or Auth change was performed. No real user data was read or changed. No PHP/Composer command, test, Flutter analysis, app execution, workflow dispatch or APK/AAB build was run.

The current APK workflow was re-read before this docs-only update. Push builds target `main` and `feature/premium-gapino-redesign`; pull-request builds target `main` and filter app/test/dependency/workflow paths, not `docs/**`. The current work remains confined to `design/no-ci-completion`; `main` remains untouched.
