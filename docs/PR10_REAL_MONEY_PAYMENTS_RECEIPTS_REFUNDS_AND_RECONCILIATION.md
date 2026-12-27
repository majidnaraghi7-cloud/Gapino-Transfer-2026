# Real-money payments, receipt verification, refunds and wallet reconciliation

**Status: historical security contract updated by the 2026-12-27 implementation recheck below. The current branch and deployed Zarinpal checkout/callback flow are implemented for Gold, coin packages and paid advertising; live financial operations and deployments were not changed during the recheck.**

## 1. Confirmed source baseline

- `SupabaseWalletService` reads the server wallet balance, Gold transaction history, active store items, active coin package catalog and the current Gold subscription row.
- `activeCoinPackages()` selects `coin_amount`, `price_irr`, `currency_code` and display metadata. These are catalog values, not evidence that a customer paid.
- `myGoldSubscription()` reads subscription status and dates. The UI displays this row but does not itself prove that a provider verified a payment.
- The current `main.dart` reads Gold and coin package catalogs, starts Gold and coin checkout through `ZarinpalCheckoutService`, persists pending checkout identifiers locally, opens the validated Zarinpal URL, and refreshes order status from the server on app resume. Paid advertisement checkout is wired through `SupabaseAdvertisementService` and the advertisement management page. The current deployed Zarinpal checkout and callback functions are present and match the checked-in source. This is a Zarinpal redirect/callback flow, not a Google Play Billing or Apple Store purchase-token flow.
- The existing wallet client calls `purchase_store_item`, `claim_reward` and `transfer_wallet_coins`, passing a request UUID. Gold Store retains a purchase key only in page memory, scoped to account and item. It does not survive app restart/page recreation.
- Reward and transfer callers must explicitly retain and pass their own request IDs; the service creates a fresh UUID when a caller omits one.
- Exact RPC bodies, authoritative constraints, unique indexes, payment provider configuration, webhook deployment and the complete deployed migration history are not established by this repository snapshot.
- These are branch observations, not proof that no external/legacy payment integration exists elsewhere.

## 2. Keep three money-like systems separate

1. **Local game score/coins:** device or game state only; never cash, transferable Gold, purchase evidence or wallet credit.
2. **Gold wallet currency:** server-authoritative internal ledger used for store items/rewards/transfers. All changes must be atomic with ledger rows.
3. **Real-money purchase:** a provider-side financial transaction that must be independently verified by trusted server code before it can create Gold credit or a subscription entitlement.

Never convert a local score, client callback, visible package price, client-side success flag or editable metadata into wallet credit.

## 3. Trusted payment order and receipt lifecycle

Use a server-owned payment order state machine, for example:
- CREATED — server creates an immutable order for an authenticated actor and a server-defined package/plan.
- PENDING_PROVIDER — provider checkout is initiated and order is bound to the provider reference.
- PROVIDER_CONFIRMED — trusted server-to-server verification confirms the payment.
- CREDITED / ENTITLEMENT_GRANTED — wallet credit or subscription grant is committed exactly once with the payment record.
- REFUND_PENDING / REFUNDED — verified refund event is recorded and a compensating ledger entry or entitlement adjustment is applied according to policy.
- DISPUTED / CHARGEBACK — risk hold and documented reconciliation process.
- FAILED / EXPIRED — no wallet credit or entitlement.
- REVIEW_REQUIRED — ambiguous, mismatched, duplicated or unverifiable provider event; no automatic credit.

The client may request checkout and display status, but only the trusted backend may transition provider-confirmed states or grant financial value.

## 4. Receipt and webhook verification

- Verify purchase tokens/receipts against the provider's authenticated server API or signed webhook mechanism; never trust client-supplied receipt JSON, success flags or screenshots.
- Validate provider identity, application/package identifier, product/SKU, transaction/order ID, amount, currency, environment (test/live), purchase state, timestamp, expiry and revocation/refund status.
- Verify webhook signatures using the provider's documented algorithm and secret/key rotation process; reject invalid signatures and stale/replayed events.
- Fetch canonical provider transaction details server-side when webhook payloads are not sufficient.
- Bind each provider transaction ID and original transaction lineage to a unique internal payment record. Enforce database uniqueness to prevent replay across accounts, packages or webhook deliveries.
- Bind the internal order to the authenticated user and immutable server-side package price/coin amount. Reject mismatched actor, SKU, currency, amount, application ID or environment.
- Do not trust a client-supplied user ID, price, coin amount, subscription tier, expiry or grant source.
- A provider event must be safe under duplicate delivery and out-of-order arrival. Store event IDs and canonical transaction IDs; apply monotonic state transitions.
- Keep provider secrets only in server secret storage. Never put service-role keys, webhook secrets or private provider credentials in Flutter, public config, logs or repository files.

## 5. Atomic wallet credit and ledger

- In one database transaction, record the verified payment, enforce uniqueness, create the wallet credit ledger row, update/derive the balance and mark the payment credited.
- If any step fails, none of the financial mutation should partially commit.
- Use row locking or a safe atomic update for concurrent credits/spends. Never calculate balance in Flutter.
- Ledger entries are append-only for ordinary clients. Refunds and corrections use compensating entries, not edits to prior financial history.
- Store immutable source references linking payment, provider transaction, wallet ledger entry and entitlement.
- Same provider transaction replay returns the original canonical result without a second credit. A transaction already bound to another user/order is rejected and flagged.
- A duplicate event with changed amount, currency, SKU or actor is a security incident/review condition, not an update.

## 6. Subscription lifecycle

- Grant or renew a subscription only after trusted provider verification.
- Track original transaction lineage, renewal events, expiry, grace period, cancellation, refund, revocation and chargeback separately.
- A cancellation request usually stops future renewal; it does not by itself prove the current paid period has ended. Use provider-confirmed entitlement dates.
- Subscription state shown to the app is a read-only server projection; Flutter must not set `status`, `starts_at`, `ends_at`, `is_lifetime` or `grant_source`.
- Define one canonical entitlement calculation and reconcile it with provider state; avoid conflicting active rows.
- Lifetime grants must have an auditable server-side source and cannot be created from client metadata or an editable admin field.

## 7. Refunds, chargebacks and reversals

- Verify refunds and chargebacks through trusted provider events/API; do not accept a client claim as proof.
- Record refund/reversal as a separate immutable financial event and compensating ledger entry.
- Define whether already-spent Gold causes a negative balance, account hold, debt, or manual review; never silently rewrite history.
- For subscriptions, revoke or adjust entitlement according to provider-confirmed effective dates and policy.
- Ensure a refund event cannot be applied twice and cannot reverse more value than the original purchase.
- Preserve required audit evidence and restrict it to authorized finance/security operators.

## 8. Reconciliation and operational controls

- Reconcile provider settlement/transaction exports against internal payment orders, verified events, wallet credits, refunds and subscription entitlements.
- Detect paid-but-not-credited, credited-without-payment, duplicate transaction IDs, amount/currency mismatch, stale pending orders, orphan provider events and ledger/balance divergence.
- Use bounded, repeatable reconciliation jobs with durable cursors, audit events, alerts and a manual review queue.
- Separate test/sandbox from production provider environments and keys.
- Require least-privilege operator access, dual approval for manual credit/refund adjustments, reason codes and append-only audit.
- Do not expose sensitive receipt payloads, payment identifiers or user financial details in client logs or analytics.

## 9. Client retry and ambiguous outcomes

- Persist one operation UUID and immutable payload per user intent in owner-scoped durable storage. The current store page's in-memory map is not process-durable.
- On timeout or lost response, retain the same request ID and query/replay the same operation; do not create a fresh purchase intent automatically.
- Server idempotency must bind authenticated actor + operation + request ID + canonical payload. Same ID/same payload returns the original result; same ID/different payload conflicts.
- Show PENDING/UNKNOWN until the server reconciles. Do not tell the user that payment failed merely because the client did not receive a response.
- Account switching must isolate pending operations and prevent the previous account's receipt/order from appearing in the new account.
- Reward and transfer flows need the same durable operation-key lifecycle; method-level optional IDs alone do not provide it.

## 10. Required evidence before enabling checkout

Reconcile the complete deployed schema and exact wallet RPC bodies; payment provider and product registration; Android app identity/signing; provider server APIs and webhook signature scheme; provider transaction uniqueness; secrets and key rotation; refunds/chargebacks; subscription renewal and restore semantics; tax/currency rules; financial record retention; reconciliation ownership; and the applicable app-store/provider policies. Then produce reviewed migrations, server functions and client integration. Until this evidence exists, keep real-money checkout and automatic grants disabled.

## 11. Acceptance scenarios (not run)

- A fake or modified client success callback never credits Gold.
- An invalid, stale, wrong-app, wrong-SKU, wrong-amount, wrong-currency or wrong-environment receipt is rejected.
- Duplicate webhook delivery credits exactly once.
- Same provider transaction cannot credit two accounts or two packages.
- Lost client response can be reconciled without a second credit.
- Payment verification and ledger credit commit atomically.
- Concurrent valid purchases do not corrupt balance or balance-after values.
- Refund and chargeback events create one compensating entry and cannot over-reverse.
- Out-of-order subscription events cannot restore an expired/revoked entitlement.
- Sandbox transactions cannot create production value.
- Reconciliation detects paid-but-not-credited and credited-without-payment cases.
- Account switching never transfers pending payment state across users.
- No provider secret or service-role credential is present in client artifacts or logs.

## 12. Explicit non-claims

No provider, checkout flow, webhook, receipt verification, payment order, refund, subscription grant, reconciliation job, wallet RPC, SQL migration or live transaction was inspected or changed in this pass. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


## Provider selection and client integration recheck — 2026-12-27
The current branch still shows a coin-package catalog reader and read-only subscription status reader, but no `activeCoinPackages()` UI call, checkout/order creation, provider SDK handoff, receipt submission, payment status recovery or restore-purchases flow in reviewed Dart source. `pubspec.yaml` contains no identifiable payment SDK. No payment/receipt/billing/webhook server source path was found in the inspected branch snapshot. See `docs/PR10_PAYMENT_PROVIDER_DECISION_AND_INTEGRATION_GATES.md` for the provider decision record and staged integration requirements. No provider is selected; no payment integration or live financial state was changed.
