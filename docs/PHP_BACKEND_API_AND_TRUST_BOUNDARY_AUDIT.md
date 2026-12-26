# Gapino — PHP Backend API and Trust-Boundary Static Audit

Date: 2026-12-27
Branch: `fix/gapino-update-story-duplicate-2026-12-27`
Method: static review of `backend/public/index.php`, `backend/database/schema.sql`, the PHP identity mapping migration, and current Flutter integration boundaries. No PHP execution, Composer install, database connection, OTP send, or API request was performed.

## 1. Runtime boundary

The inspected Flutter application currently initializes Supabase Auth and uses Supabase-backed APIs for its active social features. The PHP API is a separate application with its own PostgreSQL `users` table and HS256 bearer tokens. The PHP token is not a Supabase JWT. The nullable `supabase_auth_user_id` mapping migration is only a source file; it does not prove that the PHP database is deployed or that any account mapping exists.

Do not:
- pass the PHP HS256 token to Supabase;
- treat `users.id`, `auth.uid()`, wallet owner IDs and provider customer IDs as interchangeable;
- replace the global PHP auth gate before a route-by-route migration and rollback plan;
- deploy the mapping migration without identifying and backing up the actual PHP database.

## 2. PHP routes inventoried

The single procedural entry point currently exposes:
- health check;
- phone OTP request and verification;
- current user and profile update;
- admin report listing/status update;
- report submission;
- public room creation/listing;
- conversation listing/creation;
- user lookup by phone;
- text message creation and conversation/room message pagination;
- subscription summary;
- checkout placeholder returning HTTP 501.

There is no observed campaign/advertiser lifecycle, seller marketplace, order/payment provider callback, refund/chargeback, push-device registration, or push-delivery route in this entry point. Checkout is explicitly disabled pending provider and merchant credentials. The API's message endpoint explicitly rejects attachment URLs and supports text only.

## 3. Positive controls observed

- Database access uses PDO prepared statements for the inspected dynamic values.
- OTP values are stored as password hashes, have expiry, per-phone/IP request limits and failed-attempt counters.
- OTP verification uses a transaction and locks the selected OTP row before consuming it.
- Room creation, user lookup and report submission use transactions and advisory locks for their implemented rate-limit/uniqueness boundaries.
- PHP JWTs are signed with HS256 and have a seven-day expiry.
- The API loads the current user record on each authenticated request and rejects missing/blocked accounts.
- CORS only emits an allow-origin header when a configured `CORS_ORIGIN` value exists; it does not reflect arbitrary Origin values.
- The database schema includes a unique partial index for the optional client message ID.

These are code-level observations, not proof of deployed configuration or runtime correctness.

## 4. Security and consistency risks

### PHP-01 — Legacy PHP session has no demonstrated revocation or step-up

The PHP token payload currently contains `sub`, `iat` and `exp`, but no issuer/audience contract, token identifier, session registry, refresh rotation, or per-device revocation path is visible in this entry point. A seven-day bearer token remains usable until expiry unless the account is blocked or the signing secret is rotated. There is no MFA/AAL claim or recent-authentication check in the legacy PHP token path.

**Required:** Keep this legacy trust domain isolated; before any production use, define issuer/audience validation, session inventory/revocation, refresh rotation, key rotation, strong step-up for privileged actions and recovery controls.

### PHP-02 — Phone OTP is the only visible PHP sign-in proof

The PHP sign-in path is based on possession of a phone number's SMS code. No second factor or account recovery workflow is visible. This may be acceptable as a staged low-assurance sign-in only if threat model and account value permit it; it must not be used as proof for owner/finance/admin privileges.

**Required:** Add a separate step-up policy for sensitive operations; do not infer owner/admin authority from phone verification alone.

### PHP-03 — OTP request rate-limit check is not serialized

The OTP request route counts recent requests by phone and source IP, then inserts a new OTP row without a transaction-scoped lock spanning the count and insert. Concurrent requests can observe the same pre-insert count and exceed the intended thresholds.

**Required:** Serialize by normalized phone and source IP (consistent lock order) or use a durable rate-limit primitive with atomic increments. Preserve the existing generic response and do not expose OTPs outside an explicitly isolated local development environment.

### PHP-04 — Conversation send path lacks block enforcement

The inspected PHP schema/route set has no block relationship table or block predicate in the conversation/message authorization path. Conversation creation checks that the target account exists and is not blocked by the platform; sending checks membership only. That does not enforce a user's bilateral block preference.

**Required:** Do not activate the PHP messaging path as an alternative to the Supabase social path until block/unblock semantics, race-safe enforcement, reporting, membership checks and account-switch behavior are implemented and reviewed. Do not copy Supabase policy assumptions into the separate PHP database.

### PHP-05 — User lookup exposes account discovery by phone

The lookup endpoint returns an account ID and display name for a supplied phone after rate limiting. This is a deliberate discoverability surface and may enable enumeration within the configured thresholds.

**Required:** Confirm user consent/discoverability settings, return the minimum necessary profile fields, apply privacy-preserving response behavior, monitor abuse and ensure block settings are honored.

### PHP-06 — OTP proxy IP trust is deployment-dependent

Rate limits use `REMOTE_ADDR`. This is safe only when the application is deployed behind a proxy that preserves a trusted source address or strips untrusted forwarding headers. Blindly trusting arbitrary forwarded IP headers would introduce a bypass.

**Required:** Document the trusted proxy chain and configure it at the web server; never trust client-supplied forwarding headers directly.

### PHP-07 — Client-message idempotency is scoped but not a full stable replay contract

The unique index scopes a client message ID to a sender. The upsert only returns an existing row when conversation/room/body match; a mismatched reuse yields no row and a conflict response. This is a useful safeguard, but there is no explicit operation type/payload hash or stable response contract for all message variants. Attachments are disabled in this PHP route.

**Required:** Keep client IDs bound to canonical payload and destination, return the original result for an exact retry, and reject mismatched reuse deterministically.

### PHP-08 — Generic exception handling needs operational observability

The API logs Throwable details server-side and returns a generic 500 response. This avoids returning stack traces to clients, but no structured request ID, redaction policy, security event taxonomy or monitoring contract is visible in this entry point.

**Required:** Add privacy-safe structured logs, correlation IDs, alerting and retention limits without logging OTPs, tokens, full message content or secret values.

## 5. Commerce and notification boundaries

- `GET /v1/subscription` is a basic subscription summary.
- `POST /v1/subscription/checkout` returns 501; no payment integration is active in this API.
- PHP `payment_orders` schema alone is not evidence of provider callback validation, settlement, refund or reconciliation.
- No campaign routes or advertiser moderation lifecycle are present.
- No device-token registration or push-delivery route is present.
- PHP message route currently supports text only and explicitly rejects attachment URLs.

The Flutter local ad drafts, local Gold/game-score screens, PHP payment tables and Supabase Gold ledger are separate domains; none should be represented as one operational marketplace/financial system.

## 6. Safe next implementation order

1. Confirm whether the PHP API is deployed or used by any external client. Inventory DNS, hosting, database, consumers and backup without changing them.
2. Keep it disabled from active Flutter sign-in until an explicit identity-boundary decision is approved.
3. If retained, implement PHP session revocation/step-up and OTP rate-limit serialization in an isolated reviewed branch.
4. Add block/discoverability semantics before exposing PHP conversation or lookup routes.
5. Define canonical Supabase↔PHP account linking with proof-of-control, challenge binding, conflict handling and recovery.
6. Only after the explicit test hold is lifted, run focused security tests and a staging pilot with rollback.

## 7. Non-actions

No PHP source, Composer manifest, database schema, migration, SMS provider, secret, deployment, or live database was changed. No OTP was sent. No PHP/Composer command, test, app execution, Flutter analysis, CI workflow or APK/AAB build was run.
