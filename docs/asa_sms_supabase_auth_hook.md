# ASA SMS provider for Supabase Auth

## Purpose

This Edge Function is a **prepared adapter**, not an activated production SMS integration. The current Flutter application uses Supabase Auth directly through `AuthService.sendOtp()` and `AuthService.verifyOtp()`. The correct integration point is Supabase Auth's **Send SMS Hook**, not the unused PHP REST scaffold and not a client-side SMS request.

The function accepts only authenticated Supabase Auth hook events, verifies the Standard Webhooks signature, then forwards the OTP to ASA's REST v3 API. It deliberately fails closed if credentials or hook configuration are missing.

## Current status

- Function source is present at `supabase/functions/send-sms/index.ts`.
- No ASA credentials are committed to Git.
- No Supabase Auth Hook has been enabled by this code change.
- No SMS has been sent or delivered by this code change.
- ASA must first confirm that the `gapino` account has REST API permission, that sender `21700072` is authorized for API use, and what service/pattern approval is required for OTP.
- The current ASA lines were reported as non-service lines. Do not assume ordinary SMS reaches recipients who have blocked promotional messages.
- An ASA API success response means accepted/queued, not confirmed delivery to a handset.

## Required server-side secrets

Set these only in the Supabase Edge Function secret store:

- `SEND_SMS_HOOK_SECRET`: the exact Standard Webhooks signing secret generated/configured for the Supabase Auth Send SMS Hook (format starts with `v1,whsec_`).
- `ASA_SMS_USERNAME`: ASA panel username.
- `ASA_SMS_PASSWORD`: ASA panel password or API credential accepted by ASA.
- `ASA_SMS_SENDER`: approved sender ID, only after ASA confirms it is valid for API use.

Never place these values in Flutter, source control, a client-visible environment file, issue comments, or chat messages.

## Deploying the function (do not do this until ASA grants API access)

Deploy with JWT verification disabled because Supabase Auth calls the function before a user JWT exists. The function independently verifies the Standard Webhooks signature.

```sh
supabase functions deploy send-sms --no-verify-jwt
supabase secrets set SEND_SMS_HOOK_SECRET='v1,whsec_...' ASA_SMS_USERNAME='...' ASA_SMS_PASSWORD='...' ASA_SMS_SENDER='...'
```

Then, in Supabase Dashboard:

1. Open Authentication → Hooks.
2. Add an HTTP **Send SMS Hook**.
3. Set the function URL to `https://jibcjtvvzkixdcxzpzkm.supabase.co/functions/v1/send-sms`.
4. Configure the matching signing secret.
5. Keep phone OTP enabled and automatic phone confirmation disabled.
6. Save only after the ASA API permission and sender authorization are confirmed.

Do not configure the hook while credentials/API permission are unavailable: doing so would make OTP login fail closed.

## Provider request

The adapter uses ASA REST v3:

- `POST https://api-payamak.com/api/v3/rest/sms/send`
- Headers: `Username`, `Password`, `Content-Type: application/json`, `Accept: application/json`
- JSON: `from`, `recipients` (array), `message`, `type: 0`

The function validates Iranian mobile numbers in E.164 form and converts them to ASA's national `09xxxxxxxxx` recipient format, limits the outbound request to 4.3 seconds to fit the Supabase Auth HTTP hook's short timeout, and does not log the phone number, OTP, or credentials.

## Acceptance checklist before enabling

- [ ] ASA confirms API access for account `gapino`.
- [ ] ASA confirms sender `21700072` can be used through REST v3.
- [ ] ASA confirms whether a service/pattern sender or separate approval is required for OTP.
- [ ] Required secrets are entered in Supabase's secret store.
- [ ] Supabase Send SMS Hook is configured with the matching Standard Webhooks secret.
- [ ] A test OTP is received on an owner-controlled device.
- [ ] A second test confirms a failed provider request does not authenticate a user.
- [ ] Login, retry, rate-limit, and session restoration flows are checked end-to-end.

## References

- Supabase Send SMS Hook: https://supabase.com/docs/guides/auth/auth-hooks/send-sms-hook
- Supabase Auth Hooks: https://supabase.com/docs/guides/auth/auth-hooks
- ASA REST v3 reference: https://api-payamak.com/help/restV3.php
