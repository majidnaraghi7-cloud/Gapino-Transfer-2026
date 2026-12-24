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

## Before real users
A real SMS provider adapter, payment gateway callbacks/signature verification, file storage,
message pagination, push notifications, rate limiting, audit logs, abuse reporting workflow,
backup/restore, HTTPS, secrets management, security review and load testing remain required.
The local OTP response exposes a debug code only when `APP_ENV=local`; never use local mode in production.
The checkout endpoint deliberately returns HTTP 501 until a real gateway is configured.

## Revenue modules (development foundation)
The API also provides:
- `GET/POST /v1/ads` — public active ads and authenticated ad submissions (image URL, 12/24/36-hour duration).
- `GET/POST /v1/services` — public approved service listings and authenticated submissions.
- `GET /v1/revenue/plans` — Gold plan catalogue.
- `GET /v1/game-stages` and `POST /v1/game-stages/{game}/{stage}/unlock` — server-priced stage catalogue and transactional, idempotent coin spending for Speed Race and Mystery Case.
- `POST /v1/wallet/daily-bonus` — one fixed 10-coin bonus per UTC day, issued and deduplicated by the server.
- `POST /v1/revenue/checkout` — intentionally returns HTTP 501 until a real payment gateway is integrated.
- `GET /v1/admin/revenue` and `POST /v1/admin/revenue/prices` — admin-only revenue overview and configurable ad/Gold prices.
- `POST /v1/admin/revenue/ads/{id}/status` and `POST /v1/admin/revenue/services/{id}/status` — admin moderation.

Apply the updated `database/schema.sql` to PostgreSQL before deploying these endpoints. On an existing installation that already has the coin wallet tables, also apply `database/migrations/010_game_stage_unlocks.sql` before exposing game-stage endpoints. Stage costs are currently configured in the API catalog (100, 250, and 500 coins for stages 2–4); change them only with a reviewed server deployment. New ad prices and Gold plan prices default to zero and must be set by an authorized administrator. Ad submissions create pending orders and are not published until payment is verified outside the app and an administrator moves the ad through review to active. Do not treat the current flow as live billing.

Still required before launch: image upload/storage (the current form accepts an image URL), real payment provider integration with signed callbacks and idempotent reconciliation, refund handling, admin bootstrap/role provisioning, audit logs, rate limits, and security/privacy review. Coin package selection and order confirmation are visible in the app, but purchase remains disabled until the same gateway is integrated. The daily bonus is server-issued and limited to once per UTC day; it is not a substitute for purchase checkout.

## One-time owner/admin bootstrap
1. Register the owner's phone number through OTP in the app after the real SMS provider is configured.
2. On the server, set `ADMIN_PHONE` in `.env` to that exact verified phone number.
3. From the backend directory run `php bin/promote-admin.php` once.
4. Remove `ADMIN_PHONE` from `.env` immediately after the script succeeds.
The script is CLI-only, updates an existing registered user, and exposes no public admin-promotion API. Never grant admin status based on a client-supplied field.


## Gold group benefit evaluator

The Gold group benefit requires an active Gold subscription for the group owner and at least 100
members who each sent at least one message in the rolling 30-day window. When qualification is
lost, the persisted 14-day grace period is started by the scheduled evaluator, not by a user
request. Install a server cron entry that runs every five minutes:

```cron
*/5 * * * * cd /path/to/backend && /usr/bin/php bin/evaluate-group-benefits.php >> /var/log/gapino-group-benefits.log 2>&1
```

Replace `/path/to/backend` with the deployed backend directory and verify the log and database
after installation. The CLI script uses the same `.env` and database connection settings as the
API. It is safe to run repeatedly and takes a PostgreSQL advisory lock to prevent overlapping
runs. The API reports benefit eligibility only; **no group fee or payment exemption is currently
implemented**, so do not describe this as a live monetary waiver until group pricing and billing
are built and tested. A deployment without this cron job does not provide a reliable 14-day grace
clock.
