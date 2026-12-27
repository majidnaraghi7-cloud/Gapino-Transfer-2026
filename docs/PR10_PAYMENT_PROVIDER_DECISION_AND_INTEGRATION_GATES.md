# Payment provider decision and client integration gates

**Status:** design decision record and branch-only audit extension. No provider was selected, no credentials were requested or stored, and no checkout, payment, subscription, wallet or live database operation was performed.

## 1. Current source evidence

- The wallet service reads active `coin_packages` catalog rows and the current user's latest `gold_subscriptions` projection.
- The reviewed app source calls `myGoldSubscription()` to display subscription status, but no call to `activeCoinPackages()` was found in `main.dart`.
- The reviewed `pubspec.yaml` has no identifiable in-app purchase or payment-provider package.
- No checkout initiation, order creation, provider SDK callback, purchase-token submission, restore-purchases flow, receipt validation client path or payment status polling path was found in the reviewed Dart source.
- No payment/receipt/billing/webhook server function path was found in the inspected branch snapshot.
- The existing payment contract already defines trusted server-side verification, immutable payment orders, unique provider transaction binding, refunds/chargebacks, subscription lifecycle and reconciliation.
- The repository snapshot does not establish which real-money provider is intended or which provider integration exists outside the inspected branch. No provider-specific implementation should be guessed.

## 2. Provider selection is a blocking product decision

Before implementation, document:
- target distribution channel(s) and their current billing/payment rules;
- supported customer countries and settlement countries;
- legal merchant entity, KYC/settlement eligibility, tax and consumer refund obligations;
- supported payment methods and currencies;
- provider server API, signed webhook model, transaction lookup, refund API and subscription support;
- sandbox/test environment and production onboarding requirements;
- fees, settlement schedule, dispute/chargeback process and support escalation;
- data residency, privacy terms, retention and processor agreement;
- policy for purchases made outside an app store and whether external checkout is permitted by each distribution channel.

Do not assume one provider can serve every marketplace or country. Do not hard-code a provider, endpoint, key, currency conversion or payment method until this decision is approved and documented.

## 3. Separate product types and billing paths

Keep the following concepts distinct:
- Gold currency packages: a provider-confirmed payment may cause a one-time Gold ledger credit.
- Gold subscription: a provider-confirmed subscription lifecycle controls a time-bounded or lifetime entitlement; renewals, grace, cancellation and refund events are separate.
- Store items bought with existing Gold: internal wallet purchase only; this is not a real-money checkout.
- Physical goods/services, if ever introduced: require a separate merchant/order/tax/refund model.
- Local game score or coins: never represent money, payment proof or wallet credit.

For digital goods, subscriptions and in-app currency, confirm the rules of every intended app distribution platform before selecting external checkout. Do not route around a platform's billing rules.

## 4. Required client integration contract

Once the provider and distribution policy are approved:
1. Read active package/plan catalog from the trusted server, including stable product ID, price, currency, display locale, availability and terms version.
2. Create an immutable server payment order using authenticated user identity and server-defined product/price. Client must not set the amount or currency as authority.
3. Receive only the minimum checkout/session reference needed by the supported provider SDK or hosted checkout.
4. Submit purchase token/reference to the trusted server or rely on authenticated signed provider events; never grant Gold from a client success callback.
5. Display PENDING/UNKNOWN until server verification and ledger credit/entitlement grant are confirmed.
6. Query the server order state after app restart, process death, network timeout and account switch.
7. Implement restore/recovery where the provider/platform supports it, using canonical original transaction lineage and authenticated ownership.
8. Prevent the same pending order or receipt from being rebound to another account.
9. Provide clear cancellation, pending, rejected, refunded and support states without leaking receipt secrets.
10. Keep provider SDK secrets out of the app. Any public SDK identifier must be distinguished from server credentials.

A client callback is a signal to refresh server state, never a trusted financial event.

## 5. Required server integration contract

- Authenticated order creation binds owner, server catalog SKU, price, currency, app/platform and immutable order ID.
- Provider API verification and signed webhook verification must both be implemented where required by the chosen provider.
- Verify package/application identity, product, transaction lineage, amount, currency, environment, purchase state, timestamp, expiry and refund/revocation state.
- Enforce uniqueness of provider transaction IDs and original transaction lineage; bind event to one internal order and one owner.
- Verify webhook signature, timestamp/replay window, key rotation and event authenticity; persist event IDs to deduplicate delivery.
- Credit Gold or grant subscription exactly once in the same transaction that records verified payment and ledger/entitlement effects.
- Treat mismatches, unknown products, duplicate ownership, stale events and uncertain provider responses as REVIEW_REQUIRED with no automatic credit.
- Use compensating ledger entries for verified refunds/chargebacks; never rewrite financial history.
- Keep test and production provider environments, keys and orders strictly separate.

## 6. Refunds, subscriptions and reconciliation

- Distinguish cancellation from expiration and refund. Cancellation may stop renewal without ending an already-paid period.
- Track initial purchase, renewal, grace, billing retry, pause, cancellation, expiry, refund, revocation and chargeback as separate events.
- Apply partial/full refunds according to a documented policy and record exact provider references and compensating ledger entries.
- Define what happens when Gold has already been spent before a refund; do not silently force a negative balance without a documented recovery policy.
- Reconciliation compares provider orders/events with internal payment records, wallet ledger, subscription entitlements and refunds.
- Detect missing webhook events, duplicate credits, orphan provider transactions, stale pending orders, mismatched amounts/currencies and unmatched ledger entries.
- Every manual adjustment requires reason code, least-privilege access, independent approval where material, and append-only audit.

## 7. Operational and privacy requirements

- Alert on provider API failures, webhook signature failures, reconciliation drift, duplicate transaction attempts, refund spikes and settlement discrepancies.
- Keep payment secrets in the approved secret manager; rotate and revoke them through a controlled process.
- Do not log raw purchase tokens, receipts, card data, access tokens or unnecessary personal data.
- Limit receipt access to the payment verification service and audited support roles.
- Provide a user-facing transaction reference and support/appeal process without exposing internal provider secrets or another user's financial data.
- Establish retention and deletion rules for payment records according to applicable legal/accounting requirements.

## 8. New branch audit gate

The static audit gate `payment-client-checkout-and-restore` must remain BLOCKED until the repository demonstrates:
- package/plan catalog presented to users from trusted data;
- authenticated payment order creation;
- checkout handoff for the approved provider/platform;
- receipt/token submission or trusted provider event linkage;
- server-confirmed status retrieval after uncertain outcomes;
- supported restore/recovery path;
- account-switch isolation and durable order/request identity.

This is a source-marker gate, not proof of provider correctness. A REVIEW result still requires human review of provider documentation, deployed secrets/configuration, server code, database constraints and end-to-end sandbox evidence.

## 9. Acceptance scenarios (not run)

- Editing displayed package price or Gold amount in the client cannot change the server order.
- A client success callback without provider verification cannot credit Gold.
- Duplicate checkout callbacks, webhook deliveries or receipt submissions credit once.
- A receipt for another app, product, environment, account or amount is rejected or quarantined.
- App restart and lost network response recover the same order without creating a second charge.
- Restore/recovery cannot transfer one purchase to an unrelated account.
- Cancellation, renewal, grace, expiration, refund and chargeback each update entitlement correctly.
- A partial refund produces the documented compensating ledger adjustment.
- Provider/internal reconciliation identifies missing, duplicate and mismatched transactions.
- No raw receipt token or payment secret appears in app logs.

## 10. Explicit non-claims

No payment provider was selected. No payment SDK/dependency, checkout UI, server function, database schema, provider credential, webhook, payment order, Gold balance, subscription, refund or live configuration was changed. No scanner, test, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.



## Provider-neutral backend implementation — 2026-12-27

The live database now contains private RLS-enabled payment event, receipt, refund request and refund audit tables. Service-role-only RPCs idempotently record verified payment/refund events, compare the paid amount and IRR currency to the order, create/extend Gold subscriptions (including lifetime purchases), credit coin packages, and reverse eligible refunds. Refund requests are user-owned, reviewed by moderators and tracked separately. The authenticated `create-checkout-order` Edge Function creates pending orders only.

**Not yet production payment processing:** no provider has been selected, no merchant credentials are configured, and no provider-specific signature verification or refund API adapter is deployed. The verified-payment RPC must only be called after a trusted provider webhook validates the signature and event. A screenshot, redirect or client callback is never sufficient evidence of payment. Coin-package refunds are rejected for automatic processing if the credited coins have already been spent and require manual review.
