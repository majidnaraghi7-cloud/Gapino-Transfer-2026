# Gapino Advertising Checkout Contract

Status: repository-only implementation specification. This document does not enable checkout or authorize a live database change.

## Goal

Allow an authenticated business owner to pay for an approved advertising campaign through the central Gapino order ledger. The client must never determine the payable amount, campaign duration, placement, payment state, or delivery window.

## Required invariants

1. A campaign can have at most one unsettled checkout order at a time. Enforce this transactionally, not with a client-side check.
2. The order amount and currency are derived on the server from the currently active package row while the relevant rows are locked.
3. The advertisement must belong to the authenticated owner and be approved before an order is created.
4. The campaign must belong to the same owner and reference the selected advertisement and active package. Snapshot fields must match the package at order creation.
5. The client supplies opaque identifiers and an idempotency key only. Ignore or reject client-supplied amount, duration, placement, owner ID, status, and schedule.
6. A browser/app redirect is never proof of payment. Only a successful server-to-server provider verification can trigger fulfillment.
7. A provider event, receipt, order transition, and campaign activation must be idempotent and transactionally consistent.
8. Keep the provider name and provider reference bound to the order. A callback for another provider or another order must not fulfill this campaign.

## Proposed order lifecycle

- `draft`: campaign is being prepared; no payment order exists.
- `awaiting_payment`: checkout order has been created and a provider session may be requested.
- `scheduled`: verified payment succeeded, but campaign delivery is scheduled for a future start.
- `active`: verified payment succeeded and the campaign is within its delivery window.
- `paused`, `completed`, `cancelled`, `refunded`: operational states controlled by authorized server-side actions.

Do not let ordinary owner update policies write payment or fulfillment states. Those transitions belong to privileged server-side functions.

## Checkout creation transaction

Implement a dedicated database RPC (or a carefully extended central checkout RPC) with these responsibilities:

1. Require an authenticated owner context and validate the idempotency key.
2. Lock the campaign, advertisement, and package rows in a consistent order.
3. Confirm ownership across all linked rows, advertisement approval, campaign eligibility, package activation, and immutable snapshot equality.
4. Reject an existing pending/unsettled order for the campaign; return the existing order only when the same idempotency request is being retried.
5. Read the amount from the active package row. Never accept a client price.
6. Create a central `store_orders` record using the established order schema and a typed advertisement order discriminator.
7. Link the campaign to that order and move it to `awaiting_payment` in the same transaction.
8. Return only the opaque order ID, normalized amount/currency, and the minimal data required by the checkout Edge Function.

Before implementation, inspect the canonical `store_orders` constraints, `create_checkout_order` definition, existing order types, and idempotency indexes. Do not guess column names or retrofit a JSON field without schema review.

## Provider session

The Edge Function must:
- Authenticate the caller and prove that the order belongs to that caller.
- Load amount/currency/order type from the stored order, not request JSON.
- Accept only an explicitly configured provider adapter.
- Persist provider session/reference data against the order before returning.
- Return only a validated HTTPS redirect URL and opaque order ID.
- Keep provider credentials in server-side function secrets.

A provider-neutral interface should expose create-session, verify-callback, normalized event identity, and refund capability. Do not advertise multi-provider support until at least one additional real adapter is implemented and independently configured.

## Verified fulfillment

The callback handler must:
1. Validate callback status and provider reference format.
2. Locate the exact pending order using provider + provider reference.
3. Verify with the provider server-to-server using the stored amount and currency.
4. Reject amount, currency, merchant, authority, provider, or order mismatches.
5. Persist the normalized provider event and receipt under unique constraints.
6. Transition the order to paid and activate/schedule the campaign in one database transaction.
7. Derive `starts_at` and `ends_at` from the package duration snapshot. Define whether delivery begins immediately after moderation/payment or at a reserved start time; do not infer this from client input.
8. Return an idempotent success result for a duplicate verified callback without extending the campaign or granting delivery twice.

The current implementation of `record_verified_payment` must be read in full before extending it. Confirm its locking, event deduplication, receipt insertion, order transition, and product fulfillment semantics. Do not assume it is atomic merely because it is an RPC.

## Refund and cancellation policy

- A pending checkout may be cancelled only after the provider session is confirmed unpaid/expired or otherwise safely voided.
- A campaign that has started delivery must not be automatically refunded without a documented prorating and impression policy.
- Refund requests must be reviewed by an authorized operator; provider refund confirmation must be recorded before marking the order/campaign refunded.
- Never automatically retry a non-idempotent provider refund.
- Preserve the original order, provider event, receipt, moderation history, and refund audit records.

## UI requirements

Advertiser UI:
- Create/edit advertisement draft.
- Submit for moderation and display review outcome/reason.
- Select an active package and show server-confirmed price/duration/placement.
- Start checkout, resume pending payment, and display verified order state.
- Show campaign schedule, pause eligibility, and privacy-safe performance totals.

Moderator/admin UI:
- Review queue with owner/ad details and audit history.
- Approve/reject with mandatory rejection reason.
- Manage packages and placements with explicit price/duration changes.
- Review refund requests and campaign delivery state.

The UI must never mark an order paid based on a redirect query parameter.

## Required pre-implementation inspection

- Canonical migration history and current live schema, read-only.
- Full definitions and grants for `create_checkout_order` and `record_verified_payment`.
- `store_orders`, provider event, receipt, refund, and campaign constraints/indexes.
- Existing RLS helper and moderator authorization patterns.
- Existing Edge Function request/response contracts and Flutter pending-payment lifecycle.

## Release gates

- Migration reviewed against canonical history; no live application without explicit authorization.
- SQL transaction and concurrency behavior reviewed.
- Provider sandbox callback/verification exercised only after explicit authorization.
- Duplicate callback, mismatched amount, cross-owner, stale package, campaign race, cancellation, and refund cases covered.
- Client UI shows only server-confirmed payment and campaign states.
- No secrets in source control or Flutter.
- Flutter analyze, tests, and APK/AAB remain prohibited until the user explicitly lifts the current restriction.

## Current boundary

This specification is not executable code. Advertising checkout remains disabled. No live database migration, Edge Function deployment, payment credential configuration, test, build, or merge is performed by adding this document.
