# Gapino — WP-00 Identity Authority and Session Decision Record

Date: 2026-12-27  
Status: corrected against current source; static record only.

## 1. Current implementation authority

**The current Flutter app uses Supabase Auth as its active authentication/session authority.** The previous PHP-first sequencing statement in this record was based on an outdated source snapshot and is superseded.

Current source evidence:
- `lib/main.dart` initializes Supabase and configures `GapinoSecureAuthStorage`.
- `lib/features/auth_gate.dart` listens to Supabase auth-state changes and gates the authenticated app.
- `lib/api_service.dart` uses Supabase Auth `signInWithOtp`, `verifyOTP`, and `signOut`; it reads/creates the authenticated user's `profiles` record.
- `lib/supabase_secure_storage.dart` persists the Supabase session through `FlutterSecureStorage`.

This confirms the source integration path, not successful SMS delivery or a tested production login.

## 2. Separate PHP trust domain

The PHP backend remains a separate API implementation with its own users table and HS256 bearer tokens. Current inspected Flutter auth flow does not establish that it calls PHP OTP endpoints. Treat PHP authentication as legacy/separate until route-by-route call-site review proves otherwise.

Rules:
- Never pass a PHP HS256 token to Supabase services.
- Never accept a Supabase token on PHP routes unless that route has a dedicated, server-side verifier with strict issuer, audience, signature, expiry, and subject checks.
- Do not use a global "accept either token" middleware.
- Do not auto-link identities using phone-number equality alone.
- Preserve distinct account ownership and recovery policies.

## 3. Source and documentation precedence

1. Current executable source on the authoritative branch is the baseline for describing current behavior.
2. Current Supabase configuration and database state may confirm deployed settings, but must not be inferred from source.
3. Architecture documents describe intended future behavior only when clearly labeled as proposed.
4. Older PHP-first and Supabase-first planning notes are historical if they conflict with the current source; neither independently authorizes a migration.

## 4. Required work order

### A. Verify active Supabase Auth configuration (read-only)
- Phone provider enablement and supported SMS provider.
- OTP expiry, resend/verification limits, abuse protection, and CAPTCHA/rate limits where available.
- Session refresh/expiry behavior and verified phone claim semantics.
- MFA enrollment and recovery readiness.
- Leaked-password protection status where relevant to enabled password flows.

### B. Review client session lifecycle
- AuthGate initialization and auth-state callback ordering.
- Restore behavior when profile fetch/create fails.
- Secure-storage initialization, Android backup policy, and platform-specific protection.
- Logout and account-switch cleanup, including cached private data and pending outbox work.
- Stale asynchronous requests and session-generation handling.

### C. Establish PHP service role
- Search all Flutter call sites and configuration for PHP base URLs and `/v1/` routes.
- Identify any production clients or integrations outside Flutter before decommissioning anything.
- If PHP remains, define route-specific credentials and server verification.
- Keep payment checkout marked unavailable until a real gateway and signed callback lifecycle are implemented.

### D. Reconcile schema and migration history
- Compare all remote migration records with repository SQL files.
- Preserve exact remote versions and names.
- Reconstruct missing SQL only from verified source/history/schema evidence; do not invent migration bodies or replay against live data.
- Produce a clean baseline and rollback/recovery plan before any environment rebuild.

## 5. Explicit no-go boundaries

No live schema/data changes, Auth provider changes, account linking, secret rotation, production deployment, or destructive cleanup is included in this documentation correction. No tests, Flutter analysis, app execution, PHP/Composer commands, CI runs, or APK/AAB builds were performed. These remain separately gated.

## 6. Related records

- `docs/AUTH_PHASE1_PHP_FIRST_DECISION.md`: corrected status of earlier PHP-first proposal.
- `docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md`: current client baseline and future review gates.
- `docs/IDENTITY_AND_SESSION_INTEGRATION_READINESS_AUDIT.md`: updated source-grounded audit.
- `docs/AUTH_BRIDGE_DECISION.md`: PHP/Supabase credential separation and dual-proof linking safeguards; any older sequencing recommendation is historical.
