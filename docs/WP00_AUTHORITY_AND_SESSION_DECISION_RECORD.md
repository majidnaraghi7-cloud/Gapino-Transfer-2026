# Gapino — WP-00 Identity Authority and Session Decision Record

Date: 2026-12-26
Branch: design/no-ci-completion
Status: Phase 1 sequencing accepted by owner in conversation; this record is a documentation consolidation only. It authorizes no implementation.

## 1. Decision summary

**Phase 1 direction: PHP-first.** Complete and harden the repository's existing PHP phone-OTP authentication path as the first authentication milestone, then integrate Flutter with that path after the required security and deployment gates are satisfied.

This is a sequencing decision, not a declaration that PHP is the permanent identity authority for every Gapino service. The long-term canonical identity across PHP and Supabase remains open and must be decided after deployment, account inventory, provider and ownership facts are confirmed.

**Supabase remains a separate, later integration gate.** The PHP bearer token must never be treated as a Supabase Auth access token or forwarded to Supabase Storage, Realtime or RLS-protected APIs.

**No implementation is authorized.** The existing hold on tests, Flutter analysis, app execution, PHP/Composer commands, database changes, provider configuration, workflow dispatch and APK/AAB builds remains active.

## 2. Source baseline and evidence reconciliation

The following source facts are recorded by the current-branch static audits and phase specifications; they are not claims about production runtime:

- `lib/main.dart` does not currently initialize or wire `ApiService` into an authentication gate. The app opens its main shell without a server-validated sign-in bootstrap.
- `lib/api_service.dart` contains PHP OTP request/verification and `GET /v1/me` client methods, but the API base URL defaults to an empty value.
- The dormant API client stores `gapino_token` and `gapino_user` in ordinary SharedPreferences. Its restore path trusts the local pair rather than validating it with `GET /v1/me`; logout clears local values only.
- `backend/public/index.php` issues a seven-day HS256 JWT with `sub`, `iat` and `exp`. Its current protected-route middleware validates that PHP token and reloads the PHP user, but has no server-side per-session record or revocation lookup.
- OTP verification currently commits challenge consumption before user upsert and token issuance, leaving a reliability boundary if later provisioning/session issuance fails.
- The PHP API is explicitly described by `backend/README.md` as a development foundation, not production-approved. A real production SMS provider and deployment readiness are not established by repository documentation.
- The repository contains a separate Supabase identity-mapping migration artifact, but its presence is not proof that it was applied to any deployed PHP database.
- Supabase Auth access tokens and PHP HS256 tokens belong to separate trust domains. The inspected PHP API does not currently verify Supabase JWTs.

### Evidence correction

An earlier version of `docs/ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION_DESIGN.md` described the current Flutter token-storage path as not confirmed. The later source-grounded `docs/IDENTITY_AND_SESSION_INTEGRATION_READINESS_AUDIT.md` and `docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md` confirm SharedPreferences storage in `lib/api_service.dart`. The latter, more specific source inspection is the controlling current evidence.

Likewise, `docs/AUTH_BRIDGE_DECISION.md` originally recommended Supabase Auth as the first canonical sign-in path. That recommendation is superseded for Phase 1 sequencing by `docs/AUTH_PHASE1_PHP_FIRST_DECISION.md`; its safeguards concerning distinct credentials, verified identity mapping, private Storage and no phone-string-only linking remain applicable to the later Supabase bridge.

## 3. Identity and credential boundaries

| Concern | Phase 1 authority / contract | Explicit boundary |
|---|---|---|
| First sign-in path | Existing PHP phone-OTP API, only after deployment and security gates | Not yet activated by the current app shell |
| Phase 1 application account record | PHP `users` record and its existing internal ID | Do not assume its database is deployed or populated |
| PHP API credential | PHP-issued HS256 bearer token | PHP API only; not a Supabase credential |
| Supabase identity | Separate Supabase Auth subject, future bridge | No current assumption that every PHP account has a Supabase subject |
| Supabase credential | Supabase-issued access/refresh session managed by supported SDK | Never substitute the PHP JWT |
| Account linking | Future dual-proof, one-to-one mapping | Matching phone strings or client-supplied UUIDs are insufficient |
| Data ownership | Per-domain ownership matrix in the integration contract | Do not duplicate or silently move authoritative records |

Every protected API route must declare exactly which credential it accepts. Do not add a permissive “try PHP token, otherwise Supabase token” global middleware. During any future bridge, verify each credential independently with its own issuer, audience, algorithm, key and subject rules.

## 4. Phase 1 work order

### Gate A0 — Environment and owner facts

Before source implementation, confirm through authorized, protected operational procedures:

1. Whether the PHP API and PostgreSQL database are deployed and reachable.
2. Actual database/schema version, account inventory and data owner.
3. Backup, restore and rollback owner and evidence.
4. HTTPS, trusted-proxy behavior, secret storage and log-redaction configuration.
5. SMS provider, delivery contract, rate limits and credential owner.
6. Approved account/session recovery and support process.

Do not put personal account inventories, phone numbers, OTP values, token values or secrets in this repository.

### Gate A1 — PHP OTP and session hardening

Use the existing PHP session/OTP contracts as design inputs. Before activation, the implementation must address:

- atomic OTP verification, account provisioning and session issuance;
- server-side session identifier and revocation lookup for newly issued tokens;
- strict issuer, audience, algorithm, expiry and claim validation;
- current-session logout with honest local-versus-remote status;
- compatibility treatment for already-issued seven-day tokens;
- blocked-account enforcement and fail-closed behavior;
- rate limiting, secret management and token/OTP log redaction.

The exact session schema, token lifetime, refresh/re-authentication policy, retention and compatibility window require review before code or migration.

### Gate A2 — Flutter integration

Only after A0/A1 and separate approval:

- add an explicit auth bootstrap and route gate;
- wire OTP UI to the approved PHP API base URL;
- restore only after server validation through `GET /v1/me` or the approved session endpoint;
- migrate credentials from SharedPreferences to reviewed platform-backed secure storage without exposing values;
- implement local logout and server revocation states honestly;
- isolate account-scoped caches and pending outbox work during account switching;
- never treat a cached user JSON object as proof of authentication.

### Gate A3 — Supabase bridge, separately approved

After deployment and ownership facts are known:

- decide the long-term canonical identity;
- configure a supported Supabase Auth provider if selected;
- verify Supabase JWTs server-side using trusted issuer/JWKS, audience, algorithm, expiry and subject checks;
- establish a unique, explicit PHP-account-to-Supabase-subject mapping;
- require independent proof of control of both identities for linking and recovery;
- keep Storage private and use Supabase credentials only for Supabase services;
- preserve route-specific credential acceptance and rollback behavior.

No account should be linked merely because two records contain the same phone string.

## 5. No-go conditions

Do not activate the PHP login path if any of these remain unresolved:

- no confirmed reachable HTTPS API deployment or correct non-empty API base URL;
- unknown database ownership/schema/account inventory;
- no verified backup and rollback owner;
- no production SMS provider and verified delivery behavior;
- unresolved OTP transaction boundary;
- no server-side session revocation strategy;
- no secure credential storage and server-validated restore;
- inadequate monitoring, abuse limits or credential redaction.

Do not begin Supabase linking if trusted issuer/JWKS/audience verification, dual-proof challenge flow, uniqueness in both directions, recovery/conflict policy or backup/rollback is missing.

## 6. Related documents and precedence

This record consolidates the following current-branch contracts:

- `docs/AUTH_PHASE1_PHP_FIRST_DECISION.md` — accepted Phase 1 PHP-first sequencing decision.
- `docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md` — A0–A4 implementation gates and client/server state contracts.
- `docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md` — PHP token/session and OTP transaction requirements.
- `docs/ANDROID_SECURE_CREDENTIAL_STORAGE_AND_SESSION_MIGRATION.md` — secure-storage migration.
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md` — trust boundaries and domain ownership.
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md` — domain-by-domain single-writer ownership, local/cache boundaries and unresolved owner decisions.
- `docs/IDENTITY_AND_SESSION_INTEGRATION_READINESS_AUDIT.md` — source-grounded current findings.
- `docs/AUTH_BRIDGE_DECISION.md` — Supabase bridge safeguards; its Supabase-first Phase 1 recommendation is superseded by the accepted PHP-first sequencing decision.

If these documents appear to conflict, use this precedence:
1. This record for the consolidated WP-00 Phase 1 sequencing and boundaries.
2. The PHP-first decision and phased implementation specification for the Phase 1 plan.
3. The detailed session, secure-storage and integration contracts for technical requirements.
4. The older Supabase-first wording only as historical context, not as the active Phase 1 direction.

## 7. Explicit non-actions

This record changes no Flutter/PHP source, dependency, Android configuration, database schema/data, Supabase Auth setting, RLS policy, Storage object, SMS/provider setting, secret, account mapping, deployment or workflow. It does not activate login or any online feature.

No tests, Flutter analysis, app execution, PHP/Composer commands, SQL operations, migration, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's execution hold remains active. Work remains on `design/no-ci-completion`; `main` remains untouched.
