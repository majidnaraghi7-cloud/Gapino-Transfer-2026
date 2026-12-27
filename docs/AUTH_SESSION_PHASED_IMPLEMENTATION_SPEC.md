# Gapino — Authentication and Session Implementation Specification

Date: 2026-12-27  
Status: current-source baseline plus gated review plan; no runtime validation.

## 1. Current Flutter source baseline

The current Flutter application is integrated with Supabase Auth, not the PHP OTP API:

- `lib/main.dart` initializes Supabase using the project URL and publishable client key.
- Supabase is configured with `GapinoSecureAuthStorage()`.
- `lib/features/auth_gate.dart` listens to `onAuthStateChange`, restores the API service's profile context, and shows the phone-auth page when no Supabase session exists.
- `lib/api_service.dart` calls Supabase `signInWithOtp`, `verifyOTP`, and `signOut`; profile lookup/creation is keyed to the authenticated Supabase user.
- `lib/supabase_secure_storage.dart` implements Supabase `LocalStorage` using `FlutterSecureStorage`.
- SharedPreferences remains used elsewhere for preferences; the current auth session is not the older PHP token/user pair stored there.

These findings are static source observations. They do not prove provider configuration, successful OTP delivery, end-to-end sign-in, session recovery on devices, or production readiness.

## 2. Separate PHP backend

The repository also contains a PHP API with its own OTP endpoints, users table, and HS256 bearer tokens. The current Flutter authentication path inspected does not demonstrate calls to those PHP auth endpoints. PHP should be treated as a separate/legacy API until every Flutter call site and external consumer is mapped.

Credential boundary:
- Supabase access/refresh sessions are for Supabase Auth and services protected by Supabase RLS.
- PHP HS256 bearer tokens belong only to PHP routes that explicitly validate them.
- PHP must not accept Supabase tokens without a dedicated server-side verifier.
- Never forward PHP tokens to Supabase Storage, Realtime, or PostgREST.
- Never implement a global "try PHP then Supabase" token fallback.

## 3. Client session state contract

The app should handle these states explicitly:
1. bootstrapping — initialize Supabase and secure local storage;
2. signed_out — no Supabase session;
3. restoring — refresh/validate the persisted Supabase session;
4. authenticated — valid session and required profile context available;
5. profile_unavailable — authenticated session exists but profile retrieval/creation failed; do not silently misrepresent this as signed out;
6. offline_limited — cached public/permitted content only; protected server actions require a valid session;
7. reauthentication_required — expired, revoked, invalid, or blocked session;
8. signing_out — invoke Supabase sign-out and clear account-scoped state;
9. signed_out_cleanup_pending — local private cache/outbox cleanup could not be completed; surface an honest state and retry.

Review AuthGate callback ordering and ensure concurrent auth-state/profile requests cannot overwrite a newer session. Authentication must be based on the SDK's verified session, not a locally cached profile object.

## 4. Secure storage review

The current adapter stores the Supabase session string under a dedicated key in `FlutterSecureStorage`. Before release, review:
- Android Keystore-backed behavior and package/platform versions;
- backup/restore behavior and whether encrypted session material is excluded or safely invalidated on restore;
- device migration and reinstall semantics;
- secure-storage read/write failures and recovery;
- logout cleanup and account switching;
- whether initialization requirements differ across supported platforms;
- logging and crash-report redaction.

Do not migrate the old PHP SharedPreferences token into Supabase storage. They are different credentials and must never be treated as interchangeable.

## 5. Supabase Auth configuration review

Read-only verification required:
- phone provider enabled and supported SMS provider configured;
- OTP expiry, resend limits, verification attempt limits, and abuse controls;
- phone verification claim semantics and normalization;
- refresh-token/session lifetime and revocation behavior;
- MFA enrollment/recovery policy for privileged accounts;
- leaked-password protection if password auth is enabled;
- redirect/deep-link configuration and allowed app schemes.

A source-level phone OTP call does not prove that the provider is configured or that SMS delivery works.

## 6. PHP service disposition review

Before removing or changing PHP:
- enumerate all Flutter references to API base URLs, HTTP clients, and `/v1/` paths;
- inspect deployment/hosting and external consumers where accessible;
- classify each endpoint as active, unused, or externally consumed;
- preserve financial/accounting data and audit history;
- if retained, document route-specific authentication and verify its own token securely;
- keep checkout unavailable until gateway initiation, signed callbacks, idempotency, refunds, and reconciliation are implemented.

No PHP endpoint or database should be deleted based only on absence of a Flutter call site.

## 7. Phased work gates

### S0 — Static reconciliation
Update source-linked documentation and inventory all Flutter-to-PHP references. This documentation phase is independent of runtime testing.

### S1 — Read-only configuration/security audit
Verify Supabase Auth settings, RLS boundaries, MFA status, and session policies. Record only non-sensitive findings.

### S2 — Client lifecycle review
Review AuthGate race conditions, profile error handling, secure storage, account switching, offline outbox ownership, and logout cleanup.

### S3 — PHP integration/disposition
Establish whether PHP is used by Flutter, another client, or production operations. Do not decommission before evidence.

### S4 — Migration reproducibility
Reconcile remote Supabase migration versions with checked-in SQL. Reconstruct only from exact verified bodies and schema state; do not invent or replay.

### S5 — Controlled verification and release
Tests, Flutter analysis, app execution, PHP/Composer commands, CI dispatch, and APK/AAB builds remain prohibited until the owner separately lifts that hold. A documentation approval does not lift it.

## 8. Non-actions

This specification does not authorize or perform changes to live Auth settings, provider credentials, database schema/data, account mappings, PHP deployment, secrets, or production infrastructure. No tests, app execution, Flutter analysis, PHP/Composer commands, migrations, CI runs, or APK/AAB builds were performed.
