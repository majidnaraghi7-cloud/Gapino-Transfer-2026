# Gapino — WP-24 Identity/Session Architecture Decisions and A0 Preflight

## 1. Purpose and boundary

WP-24 consolidates the current identity/session decisions and turns WP-00/WP-01/WP-21 into a gated preflight for the first implementation package (A0). It is a design and static-evidence document only.

The active owner hold remains in force: no source implementation, tests, Flutter analysis, app execution, PHP/Composer execution, SQL, database mutation, workflow dispatch, APK/AAB build, deployment or store submission. No production credentials, OTPs, tokens, user records or device records are requested or read.

## 2. Current source evidence (static snapshot)

| File | SHA at preflight | Confirmed boundary |
|---|---|---|
| `lib/api_service.dart` | `1fd34cf1bf53495d2a2ec219c4ff7646662469b5` | Existing PHP OTP and bearer-token client; legacy token persistence and session/cache/outbox helpers need careful separation. |
| `lib/main.dart` | `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109` | App composition and login/bootstrap touchpoints must be located from a fresh file snapshot before editing. |
| `backend/public/index.php` | `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad` | PHP OTP endpoints issue a private seven-day HS256 JWT; auth decodes that token and looks up the PHP `users` row. No per-device server session registry/revocation is established by the reviewed baseline. |
| `backend/README.md` | `09e7f8e8246a83cc777a6c687f7421e69d1c6ea0` | API is explicitly a development foundation, not production-approved; no live SMS provider or production deployment is established. |
| `pubspec.yaml` | `daa477db8c2f9e27d86c9ab8279d274e425277b3` | Declares `http` and `shared_preferences`; no secure-storage dependency appears in this snapshot. |

These hashes are static audit anchors. They must be refreshed immediately before any separately authorized source edit.

## 3. Decisions already accepted (do not reopen without new evidence)

1. **Phase 1 is PHP-first.** Keep the existing PHP OTP path as the first, lower-change milestone. This does not make PHP the permanent cross-service identity authority.
2. **Token types remain separate.** The private PHP HS256 bearer token is not a Supabase Auth access token and must never be passed as one.
3. **Supabase bridge is separately gated.** Do not activate Supabase Auth, Storage, Realtime, JWT trust, account linking or data migration as an incidental part of A0.
4. **No unverified account mapping.** A client-provided UUID, phone number or display name alone is not proof to link PHP and Supabase identities.
5. **No service-role secret in Flutter or repository.**
6. **Flutter credentials require secure storage.** The current SharedPreferences bearer-token key is legacy state, not an acceptable production credential vault.
7. **Server authority is required for revocation.** Client-side logout or token clearing alone does not establish server-side session revocation.
8. **No real-user migration before deployment inventory and protected backups.**

## 4. Decision register — unresolved owner/environment inputs

| ID | Decision/input | Current state | Safe default until resolved | Blocks |
|---|---|---|---|---|
| D-01 | Permanent identity authority after Phase 1 | Open | Keep PHP-first Phase 1; no silent Supabase migration | Cross-service identity and account linking |
| D-02 | Is the PHP PostgreSQL database deployed and populated? | Not established by repository | Treat as unknown; do not infer empty | Any migration, mapping or production cutover |
| D-03 | Production API base URL and domain | Not supplied/verified | Explicit unconfigured client state; HTTPS only | Remote production login |
| D-04 | SMS provider, sender, delivery templates and contract | Not established | OTP delivery unavailable; never expose debug code outside local development | Real OTP sign-in |
| D-05 | Secret provisioning and rotation owner | Not established | Environment/secret manager only; never commit secrets | Production JWT and provider configuration |
| D-06 | PHP token lifetime and revocation policy | Existing baseline is seven days; target policy not approved | Preserve current compatibility only in a controlled migration plan; do not extend lifetime | Session hardening |
| D-07 | Device/session inventory requirements | Design exists; implementation absent | Server-issued opaque session ID, minimum metadata and revoke endpoints, after schema approval | Security Center and revoke controls |
| D-08 | Secure-storage package and platform support | Dependency not declared | Select maintained package after compatibility review; no package change in this phase | Flutter credential migration |
| D-09 | Account recovery and lost-device policy | Contract exists; owner/service operations not finalized | Require verified recovery and invalidate affected sessions; no weak phone-only bypass | Recovery and revoke-all |
| D-10 | Long-term PHP/Supabase user mapping key | Open | Explicit unique server-side mapping; preserve existing PHP IDs | Supabase bridge |
| D-11 | Hosting, TLS termination and trusted-proxy model | Not established | No production trust in forwarded IP headers until proxy chain is specified | Rate limiting and deployment |
| D-12 | Privacy retention and security-event retention | Contract exists; legal/operational owner unresolved | Data minimization and documented retention before production collection | Session history and security timeline |

No values are fabricated or filled by assumption. D-01/D-02/D-10 are product/architecture decisions; D-03 through D-09 and D-11/D-12 require environment, provider, security or operations confirmation.

## 5. A0 preflight — ordered work packages

### A0.1 — Configuration and trust boundary (planning complete; implementation blocked)

**Target paths to re-fetch before implementation:**
- Existing: `lib/api_service.dart`, `lib/main.dart`, `pubspec.yaml`, `backend/public/index.php`, backend environment examples and deployment configuration.
- Proposed: `lib/core/config/api_config.dart`, `lib/core/config/app_environment.dart`, PHP configuration validation/bootstrap service.

**Requirements:**
- Require explicit HTTPS API base URL for non-local environments.
- Reject blank, malformed, non-HTTPS and unexpected host configuration before authenticated requests.
- Distinguish local development from staging/production; no debug OTP in non-local environments.
- Keep secrets out of client configuration, Git, logs and error messages.
- Surface a clear unconfigured/offline state instead of silently pointing to localhost or a guessed host.

**Gate:** owner supplies approved environment and API endpoint; operations confirms TLS and secret injection design.

### A0.2 — PHP session authority and revocation (design ready; implementation blocked)

**Target paths to re-fetch before implementation:**
- Existing: `backend/public/index.php`, PHP auth-related services if present, actual schema/migration directory after fresh tree inspection.
- Proposed: PHP session repository/service, migration for opaque server-side session records, authenticated session-management routes.

**Requirements:**
- Introduce server-issued session identifiers and server-side session state only after schema and migration review.
- Bind session to user, creation/expiry/revocation timestamps and minimal device metadata.
- Enforce revocation during authenticated request authorization; do not trust a client-only revoked flag.
- Define revoke-current, revoke-one, revoke-others and revoke-all semantics.
- Rotate or invalidate session state on recovery and material credential/security events.
- Use transaction-safe session creation/revocation and auditable security events.
- Preserve compatibility for existing tokens only through an explicitly designed transition; never silently invalidate all existing users.

**Gate:** deployed-database status and backup ownership known; migration/rollback plan approved; no production DB action in this phase.

### A0.3 — Flutter secure credential store and bootstrap (design ready; implementation blocked)

**Target paths to re-fetch before implementation:**
- Existing: `lib/api_service.dart`, `lib/main.dart`, `pubspec.yaml`.
- Proposed: `lib/core/storage/secure_token_store.dart`, `lib/core/auth/session.dart`, `lib/core/auth/session_repository.dart`, `lib/core/auth/auth_state.dart`.

**Requirements:**
- Keep bearer credentials out of SharedPreferences after controlled migration.
- Store non-secret display cache separately and never treat it as authenticated authority.
- Implement explicit states: unconfigured, signedOut, restoring, authenticated, expired/revoked, offline/unknown.
- Validate restored session through the server before opening account-bound repositories.
- Fence requests, cache and outbox by account/session generation; reject stale responses after account switch/logout.
- Logout clears local credentials and account-scoped caches; server revocation is separately confirmed and reported honestly.
- Migrate the legacy `gapino_token` key safely: read once, validate remotely, write secure store, verify presence, then remove legacy copy only after successful migration; define rollback and failure behavior before coding.
- Never log tokens or OTPs.

**Gate:** package/platform compatibility selected; A0.2 session contract and API response semantics fixed.

### A0.4 — Acceptance evidence design (not execution)

Required evidence after later authorization:
- API configuration matrix (local/staging/production) and negative configuration cases.
- OTP request/verify error semantics, rate-limit and provider-failure handling.
- Token separation tests proving PHP JWT is not accepted as Supabase credential.
- Secure-store migration cases: fresh install, legacy token, expired token, invalid token, interrupted migration, offline restore and account switch.
- Session revocation cases: current, one other, all, expiry and recovery.
- Logs/telemetry redaction review and no-token exposure evidence.
- Device-level Android verification and rollback record.

These are future acceptance criteria only. None are run or marked passed here.

## 6. Shared-file and migration safety

- `lib/main.dart`, `lib/api_service.dart` and `backend/public/index.php` are shared high-impact files. Do not edit them concurrently across work packages.
- Re-fetch and record blob SHA before every source edit; after a narrowly scoped edit, re-fetch and verify.
- Inspect actual repository tree and schema migration conventions before proposing a concrete migration filename.
- No destructive token-key cleanup, user-ID rewrite, JWT secret rotation, mass logout or database migration without a separately approved rollback plan.
- Never use the PHP JWT as a Supabase Storage/Realtime credential.
- Never place Supabase service-role credentials or PHP signing secrets in Flutter.

## 7. A0 go/no-go checklist

A0 implementation may begin only when:
- [ ] Product owner confirms the Phase 1 PHP-first scope remains accepted.
- [ ] API base URL/domain and environment model are supplied.
- [ ] SMS provider and operational owner are confirmed for real OTP delivery.
- [ ] Production PHP database deployment/population status is known without exposing user secrets.
- [ ] Session expiry, revocation and recovery policy is approved.
- [ ] Secure-storage dependency/platform approach is selected.
- [ ] Secret management, TLS and trusted-proxy model are documented.
- [ ] Migration, compatibility and rollback plan is approved.
- [ ] User explicitly authorizes source implementation as a separate step.

Until then, A0 remains **preflight documented; implementation not authorized**.

## 8. Relationship to authoritative documents

This preflight reconciles:
- `docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/WP21_PERSONAL_SECURITY_CENTER_DEVICE_AND_SESSION_MANAGEMENT_CONTRACT.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/AUTH_BRIDGE_DECISION.md`
- `docs/WP23_FINAL_SOURCE_TO_CONTRACT_GAP_AUDIT_AND_FILE_LEVEL_EXECUTION_BACKLOG.md`

Where older documents recommend Supabase-first for the first milestone, the later WP-00 PHP-first Phase 1 decision supersedes that sequence. Supabase remains a separately gated integration.

## 9. Explicit non-actions

WP-24 adds only this planning document and its inventory registration. No Flutter/PHP source, dependency manifest, schema, database, user/device/session data, secret, provider, production setting, workflow or store asset is changed. No tests, analysis, app execution, PHP/Composer, SQL, profiling, workflow dispatch, APK/AAB, deployment or store submission is performed.
