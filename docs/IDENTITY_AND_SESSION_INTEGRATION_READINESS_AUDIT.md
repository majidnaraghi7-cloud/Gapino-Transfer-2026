# Gapino Identity and Session Integration Readiness Audit

Date: 2026-12-27  
Branch baseline: `design/no-ci-completion`  
Method: read-only static source review and read-only Supabase migration/configuration inspection. This is not a penetration test or runtime verification.

## 1. Corrected current architecture

The current Flutter app uses **Supabase Auth**:
- `main.dart` initializes Supabase and configures `GapinoSecureAuthStorage`.
- `AuthGate` listens to Supabase auth-state changes and gates the authenticated app.
- `ApiService` requests and verifies phone OTP through Supabase Auth, signs out through Supabase, and reads/creates the current user's `profiles` row.
- `supabase_secure_storage.dart` persists the Supabase session through `FlutterSecureStorage`.

The earlier PHP-first audit text was stale and has been superseded. The current client does not use the older PHP bearer-token/SharedPreferences authentication path as its active login flow.

## 2. PHP backend boundary

The PHP backend remains a separate implementation with its own HS256 JWT and PostgreSQL `users` table. Current source inspection does not prove that Flutter calls PHP auth routes. Do not infer the PHP service is unused by every possible client, and do not delete it without deployment/consumer inventory.

PHP and Supabase tokens are separate credentials. PHP JWTs are not accepted by Supabase RLS/Storage. Supabase JWTs must not be accepted by PHP unless a dedicated server-side verifier is implemented and reviewed.

## 3. Confirmed findings and risks

### AUTH-01 — Supabase phone OTP is wired in Flutter source
The source calls Supabase `signInWithOtp` and `verifyOTP`. Provider configuration and real SMS delivery are not proven by this source inspection.

### AUTH-02 — Authentication gate is active in source
`AuthGate` listens to Supabase auth state and presents the phone-auth page without a session. Runtime navigation and race behavior remain untested.

### AUTH-03 — Supabase session storage uses FlutterSecureStorage
The custom `LocalStorage` adapter uses a dedicated storage key. Android backup/restore, Keystore behavior, device migration, and failure recovery require review.

### AUTH-04 — Profile bootstrap is coupled to session restoration
The API service reads the authenticated user's profile and creates one when absent. Error handling must distinguish an authenticated session from a profile retrieval/provisioning failure.

### AUTH-05 — PHP authentication is a separate trust domain
PHP issues its own HS256 token. No evidence in the inspected Flutter auth path shows that token is used for current login. Any future PHP route use needs an explicit credential matrix.

### AUTH-06 — PHP checkout is not ready
Repository documentation states the checkout endpoint returns HTTP 501 until a real payment gateway is configured. Do not present paid checkout as operational.

### AUTH-07 — MFA readiness needs attention
The latest read-only check previously returned zero verified MFA factors. Recheck current state before any owner-security conclusion; do not expose owner identifiers.

### AUTH-08 — Supabase migration history is not reproducible from the repo
The live project reports 26 migration records while `supabase/migrations/README.md` lists only seven and the executable SQL bodies are not mirrored there. This is a release/recovery blocker. Never fabricate missing SQL or replay migrations into a populated project.

### AUTH-09 — Documentation previously contradicted active source
Several auth documents described PHP-first login, SharedPreferences token storage, and no active Supabase SDK path. They are being reconciled to current source by the associated documentation patch.

## 4. Required next steps

1. Read-only inspect Supabase phone provider, OTP limits, MFA configuration, and session settings.
2. Review AuthGate/profile restoration race and failure behavior.
3. Review secure-storage Android backup/restore and account-switch cleanup.
4. Search every Flutter PHP base URL and `/v1/` call site; identify any external PHP consumers before disposition.
5. Audit owner authorization and Gold/wallet SQL functions, especially idempotency and locking.
6. Reconcile all 26 remote migration records with exact SQL bodies and repository history.
7. Continue messaging/media, push, marketplace, and payment lifecycle audits.
8. Keep runtime tests/builds on hold until separately authorized.

## 5. Scope limitations and non-actions

No source runtime was executed. No PHP/Composer commands, Flutter analysis, tests, CI workflow, APK/AAB build, migration, live schema/data mutation, Auth provider change, account linking, or deployment was performed. Findings are static/read-only and must not be represented as production verification.


## 6. Fresh read-only Supabase checks — 2026-12-27

- Project status returned `ACTIVE_HEALTHY`; PostgreSQL version returned `17.12`.
- Remote migration history returned 26 records (captured in `supabase/migrations/README.md`).
- Current Supabase issue/advisor scan returned one warning: **Leaked Password Protection Disabled**. This should be enabled if password-based sign-in is enabled or planned; do not treat it as an OTP-delivery issue or change Auth settings without checking enabled providers and the project's approved policy.
- Aggregate read-only query of `auth.mfa_factors` returned no rows. This means no MFA factors were enrolled in the queried project at that time; it does not prove which users should be enrolled or establish account ownership.
- Edge Function inventory returned only `owner-bind` (ACTIVE, JWT verification enabled). No push-delivery Edge Function was listed.
- Table-name inventory found `public.notifications` but no table named for push tokens, device tokens, or FCM registration.

No Auth settings, MFA factors, Edge Functions, database objects, or user records were changed.


## 7. Full-schema RLS follow-up — 2026-12-27

A second table inventory across all non-system schemas found one custom application table with RLS disabled: `private.gold_plan_price_history`. Other RLS-disabled entries returned by the inventory belong to Supabase-managed/internal schemas such as `auth`, `vault`, `realtime`, and `supabase_migrations`; they should not be changed as part of this app remediation.

A separate read-only privilege check for `private.gold_plan_price_history` found:
- `anon` does not have USAGE on the `private` schema.
- `authenticated` has schema USAGE but does not have SELECT, INSERT, or UPDATE privileges on this table.
- `anon` has no SELECT, INSERT, or UPDATE privileges on this table.

This narrows the immediate exposure indicated by the advisor: RLS is disabled and the security advisor classifies it as critical, but the inspected direct client grants do not currently permit anon/authenticated table access. The table still needs RLS enabled before any future client grant or schema exposure, with access remaining behind the reviewed owner-only SECURITY DEFINER boundary or an explicitly designed owner policy.

**Remediation SQL for owner review only — not executed:**

```sql
ALTER TABLE private.gold_plan_price_history ENABLE ROW LEVEL SECURITY;
```

Do not run this blindly. First confirm whether any legitimate client path needs direct table access. If none does, keep direct client privileges revoked and route owner operations through the server-side owner-authorized function. If direct owner reads are later required, add a narrowly scoped owner-only policy and grant only the required operation. Do not create broad authenticated policies.

The Supabase security advisor also returned `Leaked Password Protection Disabled`; applicability depends on whether password-based Auth is enabled/planned. No Auth setting was changed.
