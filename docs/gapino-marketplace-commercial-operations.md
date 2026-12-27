# Gapino Marketplace and Commercial Operations

Owner: Majid Naraghizadeh  
Status: implementation plan; no live schema change is implied by this document.

## Existing verified foundation

The live Supabase project already contains the central `store_orders` ledger, Gold plans and subscriptions, coin packages and wallets, discount campaigns/codes/redemptions, payment receipts and provider-event ledger, refund requests/audit, social pages/channels/groups, reports, support requests, and moderation audit.

The existing checkout RPC currently accepts only `gold_subscription` and `coin_package`. The current checkout Edge Function enforces the same restriction. Therefore advertisement billing must not be presented as operational until the central order RPC, Edge Function, verified-payment fulfillment, refund behavior, and client UI all support it.

## Marketplace foundation migration

`supabase/migrations/20261227190000_marketplace_advertising_foundation.sql` adds:
- Owner-managed business advertisements with draft/review/approved lifecycle.
- Admin-managed advertising packages with duration, placement, and IRR price.
- Campaign records with immutable package price/duration/placement snapshots and an optional unique link to a central store order.
- Owner-scoped RLS, public visibility only for approved in-window advertisements, and service-role operational access.

The migration is additive and intentionally not applied to the live database. Review it against the repository's migration history and current schema before deployment.

## Required next implementation sequence

1. Reconcile this migration with the canonical migration history; add moderator review RPCs and audit rows before exposing moderation actions.
2. Extend `create_checkout_order` with an advertisement order type. Derive price and duration only from an active package on the server; never accept client-supplied amount.
3. Extend `create-checkout-order` and provider selection to accept a strict provider allowlist. Keep each provider adapter isolated.
4. Extend verified payment fulfillment so a paid advertisement order atomically moves its campaign to scheduled/active and records the payment receipt/event exactly once.
5. Define safe refund semantics for advertising: no automatic reversal after impressions/delivery without a policy decision; use moderator approval and provider refund confirmation.
6. Add impression/click event ingestion with deduplication, abuse controls, and privacy-safe aggregation.
7. Add advertiser UI for draft, review, payment, campaign status, performance, pause, and renewal.
8. Add admin UI for package pricing, placement inventory, review queue, fraud flags, refunds, and audit history.

## Multi-provider payment contract

Each provider adapter must implement: create payment session, verify callback server-to-server, normalize provider event ID/reference, support idempotent verification, and expose refund capability explicitly. Provider secrets stay in Edge Function secrets. Client apps receive only a validated HTTPS redirect URL and opaque order identifiers.

## Operational safeguards

- No payment is considered paid from a browser redirect alone.
- Amount and currency are read from the locked server-side order.
- Verify provider, amount, order, authority/reference, and event id before fulfillment.
- Persist provider event and receipt under unique constraints.
- Do not retry a non-idempotent provider refund automatically.
- Never put service-role keys, merchant secrets, or signing keys in Flutter or Git.
- Keep Sandbox and Production credentials separate.
- Keep checkout disabled for a provider until its merchant account, callback, secrets, and end-to-end verification are confirmed.

## Not yet completed

This branch does not enable advertisement checkout, does not change the live database, does not deploy Edge Functions, and does not claim successful tests/builds. The Flutter analyze/test/APK/AAB restrictions remain in force unless explicitly lifted later.
