# Gapino — Zibal payment integration

## Current implementation

- Checkout Edge Function: `zibal-checkout` (JWT required).
- Return/callback Edge Function: `zibal-callback` (public endpoint; it independently verifies with Zibal).
- Callback URL: `https://jibcjtvvzkixdcxzpzkm.supabase.co/functions/v1/zibal-callback`.
- Gold purchase service calls `zibal-checkout`; payment page opens in the external browser.
- The server obtains the amount from the existing `create-checkout-order` database workflow. The app does not send an authoritative amount.
- The callback only grants the purchased entitlement after Zibal verify returns success and the verified Rial amount equals the order amount. If a repeated verify returns the already-verified code, the callback reconciles the payment through Zibal inquiry and accepts only the confirmed paid-and-verified state and matching Rial amount. It uses the existing idempotent `record_verified_payment` function.

## Required server secret

After Zibal completes verification and provides the merchant code:

1. Open the Supabase project **Gapino**.
2. Open **Edge Functions → Secrets**.
3. Add a secret named exactly `ZIBAL_MERCHANT`.
4. Paste the merchant code as the secret value and save it.

Do not put the merchant code in Flutter, GitHub source, README files, screenshots, or chat messages. The callback URL is generated automatically; only set `ZIBAL_CALLBACK_URL` if Zibal explicitly requires a different HTTPS callback URL.

## Verification gates

1. Confirm the Zibal merchant is active.
2. Set `ZIBAL_MERCHANT` in Supabase Edge Function secrets.
3. Run a low-value authorized test payment (using Zibal's supported test setup if available).
4. Confirm the order changes to `paid`, the receipt is recorded, and the entitlement is granted exactly once.
5. Test cancellation, failed payment, callback replay, amount mismatch, and app return/refresh.
6. Run `flutter pub get`, Flutter analysis/tests, Android release build, and physical-device validation.

The callback's browser parameters are untrusted. A successful browser redirect is not proof of payment; only the server-side verify response is accepted.
