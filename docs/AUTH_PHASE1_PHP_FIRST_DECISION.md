# Gapino — Authentication Architecture Decision and Status

Date: 2026-12-27  
Status: **Current client implementation is Supabase Auth. PHP-first is not the active app flow.**  
Branch: `design/no-ci-completion` source baseline; documentation correction prepared on the duplicate-fix PR branch.

## Decision record correction

The earlier PHP-first Phase 1 note was based on an outdated source snapshot. It must not be interpreted as an accepted implementation direction for the current app. Current Flutter source now initializes `Supabase.instance.client`, uses `signInWithOtp` / `verifyOTP`, signs out through Supabase Auth, gates the home screen with `AuthGate`, and configures `GapinoSecureAuthStorage` using `flutter_secure_storage`.

Accordingly:
- The active Flutter sign-in/session authority is **Supabase Auth**.
- The PHP API's HS256 bearer-token authentication is a separate legacy/development API trust domain. Current source inspection does not establish that Flutter uses it.
- A PHP bearer token is never a Supabase access token and must not be sent to Supabase Storage, Realtime, or RLS-protected APIs.
- The existence of PHP OTP routes does not mean they are wired into the current mobile login flow.
- No long-term identity bridge between Supabase Auth and PHP users is assumed. Any bridge requires a separate reviewed decision and dual-proof account linking.

## Verified source observations

- `lib/main.dart` initializes Supabase with the project URL and a publishable client key, and supplies `GapinoSecureAuthStorage()` as local auth storage.
- `lib/features/auth_gate.dart` listens to Supabase auth state, invokes session restoration, and shows the phone-auth screen when there is no session.
- `lib/api_service.dart` calls Supabase Auth OTP request/verification/sign-out and reads/creates the signed-in user's `profiles` row.
- `lib/supabase_secure_storage.dart` implements Supabase `LocalStorage` using a single `FlutterSecureStorage` key.
- The PHP API still implements its own HS256 token and PHP database user model. Its deployment and production readiness are not established by repository source.
- The PHP checkout endpoint is documented as HTTP 501 until a payment gateway is configured.

These are static source/documentation observations, not proof of successful runtime authentication, SMS delivery, production deployment, or release readiness.

## Required follow-up

1. Reconcile all auth architecture documents to this source baseline.
2. Verify Supabase Auth phone-provider configuration, OTP limits, session expiry/refresh behavior, and verified phone claims through read-only configuration inspection.
3. Review secure-storage platform options, Android backup behavior, account switching, and stale-session handling.
4. Define the PHP API's role route by route: unused legacy service, separate service credential, or future Supabase-JWT-verified backend. Do not mix token types.
5. If PHP account linking is needed, require independent proof of both identities and unique mapping in both directions.
6. Only after a separately approved implementation plan, make code or live configuration changes.

## Hold and non-actions

This document correction does not change application source, database schema/data, Supabase Auth settings, SMS provider configuration, secrets, deployments, or account mappings. No tests, Flutter analysis, app execution, PHP/Composer commands, migrations, CI workflows, or APK/AAB builds were run. Those operations remain on hold until separately authorized.
