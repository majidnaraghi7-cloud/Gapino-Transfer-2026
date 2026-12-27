# Gapino Advertising Checkout and Fulfillment

Status: implementation deployed to the connected Supabase project; PR integration and final Flutter quality verification remain in progress.

## What is now implemented

### Database and security
- The live marketplace schema contains business advertisements, advertising packages, campaigns, and a private moderation audit table.
- Owner RLS protects advertiser drafts and campaign records. Approved ads are visible only within their configured window.
- Moderation and package-management actions use protected private functions with authenticated public wrappers.
- The central `store_orders` ledger supports `advertisement_campaign` orders and links each order to one campaign.
- The new 8-argument checkout RPC validates ownership, ad approval, active package status, package price/duration/placement snapshots, and the payment minimum. It accepts no client-supplied amount.
- The advertisement checkout RPC is restricted to `service_role`; the Edge Function authenticates the user before calling it.
- Pending campaign checkout recovery returns the existing pending order if local app state was lost.
- Verified payment fulfillment records the receipt and provider event, marks the order paid, and activates the campaign in one transaction. Duplicate verified callbacks do not activate or extend the campaign twice.

### Edge Functions
- `create-checkout-order` is deployed and active at version 3.
- `zarinpal-checkout` is deployed and active at version 2.
- Both forward the opaque campaign identifier; server-side code derives amount and currency from the stored order.
- Zarinpal is the only implemented provider. No additional payment provider is enabled.

### Flutter experience in PR15 branch
- Advertisers can submit HTTPS image/destination links, optional contact details, and an ad for moderation.
- Owners can create and activate advertising packages with an explicit IRR price and duration.
- Approved ads can be paired with active packages and sent to Zarinpal checkout.
- Pending campaign orders are retained locally and reconciled when the app resumes.
- Moderators have a dedicated pending-ad queue with approve/reject actions and a required rejection reason.
- The home feed queries only campaigns whose paid delivery window is currently active.

## Production migration record

The live database migration history includes:
- `20261227180336_secure_checkout_order_idempotency_serialization`
- `20261227180439_gapino_marketplace_advertising_foundation`
- `20261227180947_advertisement_checkout_fulfillment_and_admin`
- `20261227181026_expose_owner_status_for_ad_management_ui`
- `20261227181727_resume_pending_advertisement_campaign_checkout`
- `20261227181800_expose_current_paid_advertisement_campaigns`
- `20261227182019_restrict_ad_campaign_checkout_rpc_to_service_role`

The corresponding SQL files are checked into the PR15 feature branch. The marketplace migration was cleaned to a single transaction after duplicated SQL blocks were discovered in its earlier repository copy.

## Verification performed

- Checkout idempotency was tested in a transaction and rolled back: a same-key/same-product retry returned the same order, while a changed product payload was rejected.
- Advertisement order creation, same-campaign retry, synthetic verified-payment fulfillment, campaign activation, and duplicate-callback handling were tested in a rollback-only transaction.
- Owner package-management and moderator review RPCs were exercised in a rollback-only transaction.
- Supabase confirms the two updated Edge Functions are active.
- No real or sandbox Zarinpal payment was initiated. Edge Function deployment does not prove that the merchant ID, callback URL, or payment secrets are configured correctly.
- Flutter quality checks are being run separately. Do not call the app tested until the current GitHub Actions run succeeds.

## Current limitations and release gates

1. The live advertisement package table currently has zero packages. The owner must create and activate real packages and prices before advertiser checkout can be offered.
2. Zarinpal merchant/callback configuration and an end-to-end sandbox payment remain to be verified. Keep secrets in Supabase Edge Function settings only.
3. Campaign pause/renewal, refund-specific campaign handling, and impression/click analytics are not implemented yet.
4. Supabase Auth leaked-password protection remains disabled; enable it in the Auth password-security settings.
5. PR14/15/19/20 still require dependency-aware integration and merge.

## Non-negotiable payment rules

- A client redirect is never proof of payment.
- The amount, currency, owner, campaign, package, duration, and placement are server-validated.
- Only server-to-server provider verification can trigger the verified-payment function.
- Provider event identity and receipt uniqueness remain the duplicate-callback boundary.
- Never put service-role keys, merchant secrets, or signing keys in Flutter or source control.

## Additional operational safeguards
- Paid placements are currently restricted to the home feed because no other delivery surfaces are active. The owner package RPC rejects discovery, profile, and business-directory placements until those surfaces are implemented.
- Marketplace foreign-key and hot-path indexes were added for moderation and active-feed queries.
- The security advisor flags `private.advertisement_moderation_audit` for disabled RLS. Direct privilege checks found no `anon` schema access and no table privileges for `authenticated`; only `service_role` and the database owner can access the table. RLS was not enabled automatically because a policy decision is required to preserve the protected audit write path. Baseline advisor SQL: `ALTER TABLE "private"."advertisement_moderation_audit" ENABLE ROW LEVEL SECURITY;`.
