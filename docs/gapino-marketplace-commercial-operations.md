# Gapino Marketplace and Commercial Operations

Owner: Majid Naraghizadeh  
Status: advertising schema, secure checkout backend, moderation RPCs, and advertiser/moderator UI are implemented and deployed to the connected Supabase project. Payment provider credentials and end-to-end provider transactions remain unverified.

## Live database foundation

The following migrations are present in production migration history and are mirrored in `supabase/migrations`:

- `20261227180336_secure_checkout_order_idempotency_serialization.sql`
- `20261227180439_gapino_marketplace_advertising_foundation.sql`
- `20261227180947_advertisement_checkout_fulfillment_and_admin.sql`
- `20261227181026_expose_owner_status_for_ad_management_ui.sql`
- `20261227181727_resume_pending_advertisement_campaign_checkout.sql`
- `20261227181800_expose_current_paid_advertisement_campaigns.sql`
- `20261227182019_restrict_ad_campaign_checkout_rpc_to_service_role.sql`
- `20261227182445_index_advertising_moderation_and_delivery_queries.sql`
- `20261227182637_limit_paid_advertising_to_live_feed_placement.sql`

The paid package manager currently permits only the home-feed placement because other display surfaces are not yet wired. The production package catalog is empty until the owner creates and activates real IRR-priced packages.

The marketplace migration creates owner-scoped business advertisements, packages, campaigns, moderation audit, and their RLS policies. The migration file was reduced to one clean transaction after a duplicate-block corruption was found in the repository copy.

## Secure checkout and fulfillment

- Checkout creation is serialized per purchaser and idempotency key with a transaction-scoped advisory lock.
- A retry with the same key and same product returns the original order; reuse of that key for a different product/recipient/discount is rejected.
- The central order ledger now has an advertisement campaign order type and campaign reference.
- The server reads price, duration, and placement from the active package and checks the approved advertisement and campaign ownership before creating the order.
- A pending campaign checkout can be resumed after local app state is lost; it reuses the existing pending order rather than creating a duplicate.
- The verified payment function records the receipt/event and activates the campaign in the same database transaction. Duplicate verified callbacks are idempotent.
- The new campaign checkout RPC is executable only by `service_role`; the Edge Function authenticates the user before invoking it.
- The Zarinpal checkout and order-creation Edge Functions were deployed as active versions 2 and 3. Zarinpal remains the only implemented provider.

## Advertiser and moderator experience

The PR15 branch now contains:
- Advertiser submission with HTTPS image/destination links and optional contact details.
- Owner view of ad review status and campaign status.
- Package selection and Zarinpal checkout for approved advertisements.
- Owner-only package pricing and activation controls.
- Moderator queue with approve/reject decisions and mandatory rejection reason.
- Home-feed placement for campaigns only while their paid delivery window is active.

The public moderation and package-management RPC wrappers delegate to protected private functions. RLS allows advertisers to manage only their own drafts/campaigns and allows signed-in users to read only currently active paid campaign placements.

## Verification performed

- Live database migration history confirms all listed migrations.
- The checkout idempotency behavior was exercised inside a transaction that was rolled back: same-key retry reused one order and a changed product payload was rejected.
- Advertisement checkout and fulfillment were exercised inside a rollback-only transaction using a synthetic provider event: order creation, same-campaign retry, campaign activation, and duplicate-callback handling succeeded. No real payment was sent.
- Owner package-management and moderator review RPCs were exercised inside a rollback-only transaction.
- Edge Function deployments were confirmed active. Their deployment is not proof that the merchant credentials are configured or that a real provider payment succeeds.
- Flutter quality checks are being run separately; do not describe the app as tested until the workflow reports success.

## Remaining operational gates

1. No advertisement packages are currently configured. The owner must create and activate real packages with approved IRR prices in the advertiser page before advertisers can buy.
2. Zarinpal merchant/callback secrets and the sandbox payment round trip still need verification. No secret values should be copied into source control or chat.
3. Refund handling for advertisement campaigns, campaign pause/renewal controls, and click/impression reporting remain future work.
4. Supabase Auth leaked-password protection remains disabled and should be enabled in the Auth password-security settings.
5. The PRs are still draft/open until their dependency-aware merge sequence is completed.

Never mark an advertisement paid from the client redirect. The server callback and verified-payment function remain the only payment authority.

## Security review notes

- `private.advertisement_moderation_audit` has RLS disabled. Read-only privilege inspection confirmed that `anon` has no `private` schema usage, and `authenticated` has no SELECT/INSERT/UPDATE/DELETE privilege on this table; `service_role` and the database owner are the only roles with table privileges. No direct client access was observed.
- RLS was not enabled automatically because enabling it without a deliberate policy can block the protected moderation function's intended audit write path. The SQL to enable it is `ALTER TABLE "private"."advertisement_moderation_audit" ENABLE ROW LEVEL SECURITY;`; decide on the appropriate policy before applying it.
- The remaining Supabase security warning is Auth leaked-password protection disabled. This account-level setting was not changed.
- Marketplace foreign-key indexing warnings were addressed by the 20261227182445 migration, and multiple permissive marketplace SELECT policies were consolidated by the 20261227182919 migration.
