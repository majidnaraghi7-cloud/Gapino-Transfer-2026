# Gapino — Phase 1 Authentication Architecture Decision: PHP First

Date: 2026-12-26
Branch: design/no-ci-completion
Decision status: owner accepted the lower-change implementation direction in conversation; this is a planning decision only. No implementation is authorized.

## Decision

For the first authentication implementation milestone, complete and harden the existing PHP phone-OTP path before attempting a Supabase Auth migration.

This decision is intentionally narrow:
- PHP is the first sign-in path to be completed because the repository already contains a PHP OTP API and a partially written Flutter API client.
- This does **not** declare PHP the permanent canonical identity provider for every future Gapino service.
- This does **not** authorize new account creation, OTP delivery, source changes, migrations, production configuration, or activation of the dormant Flutter client.
- Supabase remains a separate integration phase for Storage, Realtime, RLS and any future identity bridge.

## Why this is the lower-change first step

1. The repository already contains `POST /v1/auth/request-otp` and `POST /v1/auth/verify-otp` in `backend/public/index.php`.
2. `lib/api_service.dart` already contains PHP OTP request/verification methods and a `GET /v1/me` client method.
3. The current app startup in `lib/main.dart` does not wire that client into an authentication gate, so integration work is still required; the existing methods are not a finished login feature.
4. The current PHP token/session model has important security gaps that must be addressed before activation: seven-day HS256 token without server-side per-session revocation, SharedPreferences token persistence in the dormant client, local-only restore/logout, and an OTP transaction boundary before user provisioning/token issuance.
5. A Supabase-first route would additionally require confirmed Auth SMS-provider configuration, Flutter SDK integration, server-side Supabase JWT verification in PHP, identity mapping, recovery semantics and a staged compatibility plan.

The choice is therefore based on reducing simultaneous moving parts, not on claiming the PHP foundation is production-ready.

## Required order

### Phase 1A — Confirm deployment facts
- Establish whether the PHP API and its PostgreSQL database are actually deployed.
- Confirm schema version, account inventory, backups, restore owner, HTTPS, trusted proxy behavior and secrets ownership.
- Confirm which SMS provider is available and who controls its credentials.
- Do not export personal account data into the repository.

### Phase 1B — Harden PHP OTP and session lifecycle
- Repair OTP delivery/challenge state and the consume/provision/session transaction boundary.
- Define server-side session identifiers and revocation checks.
- Add exact token claim validation and current-session logout.
- Preserve a deliberate compatibility window for existing tokens.
- Define session expiry, refresh/re-authentication, retention and incident handling.

### Phase 1C — Integrate Flutter
- Add an explicit auth bootstrap and route gate.
- Connect OTP UI to the approved PHP API configuration.
- Restore only after server validation.
- Migrate credentials to reviewed platform-backed secure storage.
- Implement honest local-versus-remote logout states and account-scoped cache cleanup.

### Phase 1D — Supabase bridge, separately gated
- Decide the long-term canonical identity after deployment facts are known.
- Keep PHP and Supabase credentials separate.
- Verify Supabase tokens server-side before accepting them on PHP routes.
- Link existing accounts only with independent proof of both identities.
- Never infer ownership from matching phone strings alone.
- Keep Storage private and never place service-role credentials in Flutter.

### Phase 1E — Verification and release
- Only after explicit approval lifts the current hold, perform focused security tests, device verification and a separately approved release build.

## Hard dependencies / no-go conditions

Do not activate PHP login until all of the following are confirmed:
- a real, reachable HTTPS API deployment and correct API base URL;
- production SMS provider configured and delivery behavior verified;
- server secrets stored outside source control;
- database backup/restore and rollback ownership;
- OTP transaction and session-revocation design implemented and reviewed;
- secure token storage and server-validated restore implemented;
- abuse limits, monitoring, log redaction and blocked-account enforcement reviewed.

If the PHP API is not actually deployed or the database cannot be safely identified, stop and reassess rather than assuming repository files describe production.

## Relationship to existing architecture documents

This decision narrows the first milestone and supersedes the Supabase-first recommendation in `docs/AUTH_BRIDGE_DECISION.md` for **Phase 1 sequencing only**. It does not erase that document's Supabase trust-boundary and account-mapping safeguards. The final long-term identity authority remains open until deployment and ownership facts are confirmed.

The detailed A0–A4 technical plan remains in `docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md`.

## Explicit hold

No PHP/Flutter source, dependency, database schema/data, Supabase Auth setting, SMS provider, account mapping, secret, deployment or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer commands, migrations, RPCs or APK/AAB builds were run. The owner’s hold remains active. Work stays on `design/no-ci-completion`; `main` must remain untouched.
