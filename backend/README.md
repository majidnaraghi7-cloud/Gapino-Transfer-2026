# Gapino API foundation

This folder adds a first REST API and PostgreSQL schema alongside the Flutter app.
It is a development foundation, **not yet production-approved**.

## Included endpoints
- `GET /health`
- `POST /v1/auth/request-otp` and `POST /v1/auth/verify-otp`
- `GET /v1/me`
- `GET/POST /v1/rooms`
- `POST /v1/conversations`
- `GET /v1/conversations/{id}/messages`
- `GET /v1/rooms/{id}/messages`
- `POST /v1/messages`
- `GET /v1/subscription`

## Local setup
1. Copy `.env.example` to `.env` and set strong unique secrets and DB password.
2. Run `composer install`.
3. Run PostgreSQL and apply `database/schema.sql`.
4. Run `composer serve`.

For Docker, set values in `.env`, then run `docker compose up --build`.

## Current integration boundary

**Authentication correction (2026-12-27):** The active Flutter app currently initializes and uses Supabase Auth through `AuthGate`; it does not use this PHP API's OTP routes as its active sign-in path in the inspected source. The PHP API's HS256 token and users table are a separate trust domain. Do not treat PHP tokens as Supabase credentials, and do not assume this backend is wired to the mobile app merely because the endpoints exist.

The Flutter client currently stores game progress, Gold balance, cosmetic ownership, theme, and basic preferences locally. The existence of these API routes does not mean the mobile client is connected to this backend. No production SMS provider, payment gateway, push provider, or object-storage provider is configured in this repository documentation. Treat the API as a development foundation until client integration, deployment, monitoring, and security review are complete.

## Before real users
A real SMS provider adapter, payment gateway callbacks/signature verification, file storage,
message pagination, push notifications, rate limiting, audit logs, abuse reporting workflow,
backup/restore, HTTPS, secrets management, security review and load testing remain required.
OTP requests are limited to three per phone number and ten per source IP in a rolling 15-minute window. The request source IP is stored with the OTP record for this purpose. Review these thresholds and trusted-proxy configuration before deployment. The local OTP response exposes a debug code only when `APP_ENV=local`; never use local mode in production. Failed OTP verification attempts are additionally limited by the rolling aggregate of recorded attempts: ten per phone number and thirty per source IP in 15 minutes. These controls are application-level safeguards and still require deployment review, monitoring, and trusted-proxy configuration. The messaging endpoint currently accepts text only and rejects requests containing `attachment_url`; media upload is not implemented. Text messages are limited to 1,000 characters, matching the mobile composer. Conversation creation serializes requests for the same user pair to avoid duplicate direct conversations. Private conversation history is restricted to its members, and room message history is returned only for rooms marked public.
The authenticated user lookup endpoint is limited to 20 searches per account and 60 per source IP in a rolling 15-minute window. Apply the updated schema before enabling this endpoint. Account and IP advisory transaction locks serialize concurrent lookup checks so simultaneous requests cannot simply pass the same pre-check.
The checkout endpoint deliberately returns HTTP 501 until a real gateway is configured.

## Authentication migration documents

The current PHP API still accepts only its own HS256 bearer token; it does not yet verify Supabase access tokens. The two token types must remain separate.

- `../../docs/AUTH_BRIDGE_DECISION.md` — architecture decision and staged migration direction.
- `../../docs/PHP_SUPABASE_JWT_VERIFICATION.md` — server-side token-verification contract.
- `../../docs/LEGACY_ACCOUNT_LINKING_PLAN.md` — legacy-account mapping and recovery plan.
- `../../docs/AUTH_API_LINKING_ENDPOINT_CONTRACT.md` — proposed dual-session account-linking endpoints and challenge flow.

These documents are design specifications only. No PHP route, database migration, Supabase Auth setting, SMS provider, account mapping, or Flutter authentication integration has been enabled by them. Do not treat the proposed endpoints as implemented.
