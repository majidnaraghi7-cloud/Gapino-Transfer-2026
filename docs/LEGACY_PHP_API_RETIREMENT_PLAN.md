# Legacy PHP API: containment and retirement plan

**Status:** documentation only. No runtime behavior, database, deployment, DNS, or credentials were changed.

## Current repository findings

- The Flutter entry point initializes Supabase and routes sign-in through `SupabaseAuthService`.
- The current Flutter source imports the Supabase services; the former local JWT client adapter is not part of the current entry-point flow.
- `backend/public/index.php` still implements a separate PostgreSQL-backed identity and API using `users`, `otp_codes`, and seven-day HS256 JWTs.
- `backend/database/schema.sql` defines a separate legacy data model for users, rooms, conversations, messages, subscriptions, payment orders, and reports.
- The PHP OTP endpoint can return a debug code only when `APP_ENV=local`; production delivery depends on external SMS provider settings.
- The legacy API has a wildcard CORS fallback when `CORS_ORIGIN` is unset. Production must use an explicit allowlist.
- The PHP API and its database are not proven unused outside this repository. Do not delete or disable them based only on the Flutter source review.

## Main migration risks

1. **Split identity:** a legacy `users.id` is not automatically the same identity as a Supabase Auth user UUID. Never join or migrate accounts by phone number alone without verified ownership and collision handling.
2. **Independent authorization:** legacy JWT claims and PHP database flags do not inherit Supabase RLS or owner authorization.
3. **Data divergence:** messages, rooms, reports, subscriptions, and payment records may exist in the legacy database and may not exist in Supabase.
4. **Payment integrity:** legacy subscription rows are not proof of a verified payment. Do not migrate paid status without provider-side reconciliation and signed transaction evidence.
5. **OTP continuity:** changing providers or disabling the legacy OTP path can lock out users if any deployed client still depends on it.

## Safe retirement sequence

### Phase A — inventory (read-only)
- Identify every deployed PHP host, domain, DNS record, reverse proxy, scheduled job, and client version that calls this API.
- Review access logs and infrastructure configuration without exposing secrets.
- Establish whether any real users or data exist in the legacy PostgreSQL database.
- Record backup ownership, retention, restore procedure, and a verified recovery point.
- Confirm the current production Supabase Auth SMS configuration and account-recovery path.

### Phase B — containment
- Keep the legacy service available only while dependency inventory is incomplete.
- Set an explicit production CORS allowlist; remove wildcard fallback in a separately reviewed change after confirming legitimate origins.
- Ensure local/debug OTP behavior cannot be enabled in production configuration.
- Restrict network access to the legacy database and API to the minimum required.
- Add monitoring for legacy authentication and API traffic; do not log OTPs, JWTs, passwords, or authorization headers.

### Phase C — migration and parity
- Define a reviewed mapping from legacy user IDs to Supabase Auth user IDs using verified account ownership.
- Migrate only required data with idempotent scripts, integrity checks, and a rollback plan.
- Reconcile messages, memberships, reports, and subscription/payment records independently.
- Verify authorization and RLS behavior against the migrated data before directing traffic to Supabase.
- Use a controlled compatibility window for old app versions if telemetry shows they remain active.

### Phase D — retirement (explicit approval required)
- Announce a migration deadline and provide account-recovery support.
- Stop legacy writes only after traffic and data checks meet agreed exit criteria.
- Preserve an encrypted, access-controlled archival backup according to retention obligations.
- Disable the old API and revoke its credentials only after the owner approves the exact cutover.
- Remove PHP code and schema in a later change after production verification and the rollback window.

## Release blockers

- Legacy API consumer inventory is not yet established.
- Legacy database contents and production usage are not verified.
- No account-ID mapping or migration/rollback scripts have been approved.
- Production CORS, SMS, hosting, and secret configuration have not been verified.
- Supabase session persistence and recovery behavior still require a version-specific review.
- No test, Flutter analyze, build, APK generation, deployment, or live database mutation was performed as part of this review.

## Change control

This plan does not authorize a production cutover. Keep the API and database intact until inventory, migration validation, rollback readiness, and explicit owner approval are complete.
