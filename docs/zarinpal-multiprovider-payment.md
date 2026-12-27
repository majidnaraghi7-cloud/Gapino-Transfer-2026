# Zarinpal payment adapter

The default provider is `zarinpal`; the checkout endpoint accepts a provider selector so future adapters can be added without changing the order ledger. Unsupported providers are rejected until their server adapters are implemented.

## Flow

1. Flutter calls `zarinpal-checkout` with a stable UUID idempotency key.
2. The function calls the existing authenticated `create-checkout-order` endpoint. Price and discount are calculated server-side; client-supplied amounts are never accepted.
3. The server requests a Zarinpal v4 authority and persists it in `store_orders.provider_reference` with `payment_provider=zarinpal`.
4. Flutter opens the allow-listed HTTPS redirect in the external browser.
5. Zarinpal returns to `zarinpal-callback`; the callback verifies the authority and exact IRR amount directly with Zarinpal.
6. Only the existing `record_verified_payment` database function can mark the order paid and grant Gold/coins.

The callback retains the Zarinpal Authority in `store_orders.provider_reference` to support repeat callbacks. The Zarinpal `ref_id` is passed as the payment event identifier to the existing receipt ledger.

## Secrets (Supabase Edge Function secrets only)

- `ZARINPAL_MERCHANT_ID`
- `ZARINPAL_MODE=sandbox` initially
- `ZARINPAL_CALLBACK_URL=https://jibcjtvvzkixdcxzpzkm.supabase.co/functions/v1/zarinpal-callback`

Supabase injects `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEYS`, and `SUPABASE_SECRET_KEYS`. Never place merchant IDs that are secret, secret API keys, or Supabase secret keys in Flutter or source control.

## Provider compatibility notes

- Current production API host: `https://payment.zarinpal.com/pg/v4` (do not use the legacy `api.zarinpal.com` host).
- The current minimum accepted amount is treated as 10,000 IRR; validate again against the merchant account and provider response before enabling production.

## Current limitations

- This commit adds the first adapter and wires Gold-plan checkout UI only.
- Other providers are architecturally supported but not enabled until their own adapter exists.
- Production mode must remain off until a valid merchant account, approved callback URL, verified amount unit, and refund/reconciliation process are in place.
- Paid advertising checkout is intentionally not included until its order and fulfillment model is added.
- No deploy, database migration, test, Flutter analyze, or APK/AAB build is performed by this change.
