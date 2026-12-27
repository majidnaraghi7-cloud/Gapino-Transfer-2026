# Payment, Checkout and Refund Follow-up Audit

Date: 2026-12-27
Branch: unified-repair/2026-12
Scope: Read-only reconciliation of Flutter checkout services, GitHub Edge Function source, deployed Supabase Edge Function versions, and live payment/refund SQL routines. No live database, Auth setting, Edge Function deployment, payment, or user data was changed.

## Verified implementation that already exists

### Gold and coin checkout

- Flutter `ZarinpalCheckoutService` starts Gold-plan and coin-package checkout through `zarinpal-checkout`.
- The UI creates a UUID idempotency key and stores pending order/key state locally before launching the external browser.
- The checkout Edge Function authenticates the bearer token by calling Supabase Auth `getUser()`, calls `create-checkout-order`, reads the server-created order, and does not accept a client-supplied amount.
- It requests a Zarinpal v4 payment authority and stores the authority on the pending order. Concurrent retries attempt to reuse the already-persisted authority.
- Flutter validates the returned HTTPS host against the Zarinpal production/sandbox hosts before opening it.
- The callback verifies the authority and exact order amount with Zarinpal before calling the database receipt routine.
- The live deployed versions and the branch source were compared for all five deployed Edge Functions. All five matched byte-for-byte at the source file level at the time of this audit.

### Paid advertisement checkout

An earlier release-readiness note described paid advertising checkout as not included. That statement is outdated and should not be used as the current status.

The current branch and deployed `zarinpal-checkout` implementation accept `orderType=advertisement_campaign` and `advertisementCampaignId`. The current `SupabaseAdvertisementService` and advertisement management page call this flow, persist a pending idempotency key, launch the validated provider URL, and rely on the server callback for campaign activation. The live `create_checkout_order` SQL overload creates the campaign order only for the campaign owner, checks that the ad is approved, checks the package snapshot, and links the campaign to its pending order.

### Receipt fulfillment

The live `private.record_verified_payment` routine:
- Requires `auth.role() = service_role`.
- Locks the order and serializes processing.
- Uses a unique provider-event ledger and payload hash for replay protection.
- Checks the exact IRR amount and currency against the server order.
- Writes a receipt and marks the order paid in one transaction.
- Grants Gold, credits coin packages, or activates a paid advertisement campaign based on the immutable order snapshot and ownership checks.

## Important release blockers found

### 1. Refund request exists, but automated provider refund execution is not present

- Customers can submit a refund request for their own paid order.
- Moderators can approve or reject a request, and the decision is audited.
- `private.record_verified_refund` is designed to apply a provider-verified refund event and reverse eligible entitlements/coins.
- However, none of the five deployed Edge Functions is a refund processor, and the inspected source contains no server-to-server provider refund request/verification path.
- Therefore an approved refund is not, by itself, a completed cash refund. Do not display or report it as completed until an actual provider refund has been confirmed and recorded.
- The current automatic refund routine supports Gold subscriptions and coin packages; it rejects other order types, including paid advertisement campaigns.
- Coin refunds require the purchased coins to remain available in the wallet; if they have already been spent, the routine stops for manual review rather than silently making the wallet negative.

Required next work: implement a trusted, idempotent refund processor for Zarinpal (or a controlled manual reconciliation workflow), define partial/full refund policy, and handle advertisement campaign cancellation/remaining service fairly. Do not deploy or execute financial operations without explicit approval and a documented reconciliation plan.

### 2. Checkout idempotency state is stored in ordinary local preferences

The Gold page stores pending request keys and order IDs in SharedPreferences. This is not a payment secret, but it is not encrypted and is local to that app installation. The server-side purchaser/idempotency checks remain the actual financial safety boundary. The release should make the persistence account-scoped, bounded/cleaned up, and resilient to corrupt or stale records. The advertisement page has a separate local pending-state store; review it for the same lifecycle and account-switch guarantees.

### 3. Payment status is refreshed from the server, not from the redirect

This is correct: returning from the browser does not itself grant an entitlement. The app checks the server order status when resumed. Keep this rule.

### 4. Provider configuration remains a release gate

The current branch defaults the provider mode to sandbox. Production mode must not be enabled until the merchant account, callback URL, verified amount unit, provider minimum, reconciliation, refund route, and support process have been confirmed.

## Owner binding review

The live `owner-bind` Edge Function forwards the authenticated bearer token to `bind_gapino_owner_once`. The live internal routine binds only once when the caller's Auth email is confirmed and matches the preconfigured owner email, and refuses to replace an already-bound different Auth user. The helper also checks the fixed owner name. Keep the owner email and owner Auth UUID in private server-controlled records; never accept either from the mobile client.

## Next implementation order

1. Complete refund processor/reconciliation design and add missing advertisement refund policy.
2. Review pending-checkout local state for account switching, expiry/cleanup, and stale order recovery.
3. Reconcile all payment/refund UI statuses with the actual server state machine.
4. Review payment and discount RPC execute grants, constraints, and audit records.
5. Only after owner approval, deploy any changed Edge Function/migration and perform explicitly authorized sandbox payment verification.

## Change control

This is a repository and live-source audit document only. No live database migration, grants, Auth setting, Edge Function deployment, test, Flutter analyze, app execution, APK/AAB build, provider transaction, refund, merge, or store publication was performed.
