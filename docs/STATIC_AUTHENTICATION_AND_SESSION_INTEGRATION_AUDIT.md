# Static Authentication, Login and Session Integration Audit

Date: 2026-12-26
Branch: `design/no-ci-completion`
Scope: read-only inspection of all current `lib/` files, `backend/public/index.php`, backend dependencies/configuration examples, the PHP schema and identity-mapping source migration, and existing authentication architecture contracts.

## 1. Executive conclusion

The repository contains a partial PHP phone-OTP authentication API and a separate Flutter `ApiService` client, but the current Flutter application entry point does not initialize or use that client. There is no dedicated login, registration, OTP-entry, account-session or logout screen in the current `lib/` tree. The app launches directly into `HomePage`.

This is an integration boundary, not a completed sign-in flow. The API client methods must not be described as an active user-facing authentication feature, and the existence of the PHP API must not be treated as evidence that the app currently authenticates users or that the API is deployed.

The existing PHP API accepts only its own seven-day HS256 JWT. It does not validate Supabase access tokens, has no server-side session inventory/revocation check, and has no implemented account-linking endpoints. The Supabase identity mapping migration and linking specifications remain source/design artifacts only.

## 2. Flutter application wiring

### 2.1 Startup and route entry
- `lib/main.dart` imports Flutter, SharedPreferences, game/social modules and the visual background; it does not import `api_service.dart`.
- `main()` initializes Flutter, restores the local theme and motion preference, then calls `runApp(const GapinoApp())`.
- `GapinoApp` sets `home: const HomePage()`. No authentication gate or session restoration step is present in this startup path.
- The current `lib/` tree contains only `main.dart`, `api_service.dart`, `features/you_and_me_page.dart`, `games/mind_arena.dart`, and the visual background widget. No separate login/register/auth screen module was found.
- A source-wide textual check of `main.dart` found no `ApiService` reference. The API class is therefore not shown as wired into the active UI.

### 2.2 API client exists but is dormant from the visible app
`lib/api_service.dart` contains methods for:
- HTTPS base URL validation through compile-time `API_BASE_URL`;
- OTP request and OTP verification;
- local token/user restore and local logout;
- current-user lookup;
- room and conversation APIs;
- message cache and offline outbox.

However:
- `API_BASE_URL` defaults to an empty string, making `configured` false unless supplied at build time.
- `requestOtp()` expects the trusted SMS delivery path and returns null; it does not expose an OTP to the UI.
- No UI flow in the inspected `lib/` tree calls `requestOtp()` or `verifyOtp()`.
- No startup path calls `ApiService.restore()`.
- No app-level authentication state provider, route guard, login state listener, or logout UI integration was found.
- No `supabase_flutter` dependency is present in `pubspec.yaml`.

## 3. Current PHP authentication behavior

Static source evidence in `backend/public/index.php`:

### 3.1 OTP request
- `POST /v1/auth/request-otp` validates a phone-number string, applies rolling phone/IP request limits, generates a six-digit code, and stores a password hash and expiry.
- In `APP_ENV=local`, the route returns a debug code. The repository README warns never to use local mode in production.
- Outside local mode, SMS delivery requires an HTTPS provider URL and configured provider token.
- The API inserts the OTP row before attempting SMS delivery. If provider configuration or delivery fails, the route returns an error but the already-created OTP row remains and contributes to request-rate counts. This should be explicitly handled in a future provider/outbox design.
- The README describes this backend as a development foundation and says no production SMS provider is configured in the repository.

### 3.2 OTP verification and account provisioning
- `POST /v1/auth/verify-otp` validates phone/code formats, applies aggregate attempt limits, locks the latest eligible OTP row, verifies its password hash and consumes it.
- The OTP transaction is committed before the PHP `users` upsert and JWT issuance.
- If user provisioning or token issuance fails after that commit, the OTP may already be consumed without a usable session. The existing `PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md` correctly records this transaction boundary and specifies an atomic target design.
- The endpoint returns the PHP API's own token and user record, not a Supabase session.

### 3.3 Token creation and validation
- `tokenFor()` signs an HS256 token with `JWT_SECRET`; the claims observed are `sub`, `iat`, and `exp`, with a seven-day expiry.
- `auth()` validates the token with the same shared secret and HS256 algorithm, then reloads the PHP user and rejects blocked/unavailable accounts.
- The inspected token does not include `iss`, `aud`, or `jti`.
- The protected-route gate has no server-side session lookup, so there is no per-device token revocation or server-confirmed logout in the current code.
- No Supabase JWT/JWKS verification path exists in this entry point. A PHP HS256 token is not a Supabase access token.

## 4. Session storage and logout boundary in Flutter API client

The dormant `ApiService` currently:
- stores `gapino_token` and serialized `gapino_user` in SharedPreferences;
- restores them locally if both parse and a user ID exists;
- does not call `GET /v1/me` during restore to confirm server-side validity;
- clears those local preferences in `logout()`, without a server-side revoke request;
- treats a 401 response as a reason to clear the matching local session, which is useful stale-session cleanup but not remote revocation.

SharedPreferences is ordinary application preference storage, not a platform-backed secure credential store. If this client is activated, bearer-token storage must be replaced or migrated through a reviewed Android secure-storage design. Do not simply add a package or move tokens without planning safe migration, backup behavior, account switching, and rollback.

Because `ApiService` is not currently wired into the app, these are latent client implementation properties rather than proof that the running app currently persists or uses a PHP session.

## 5. Supabase identity integration boundary

- `pubspec.yaml` does not include `supabase_flutter`.
- `backend/composer.json` includes `firebase/php-jwt` and dotenv, but no separately implemented Supabase token verifier or JWKS client is evidenced in the inspected backend entry point.
- `backend/public/index.php` authenticates protected routes using only the PHP HS256 token.
- `backend/database/migrations/001_add_supabase_identity_mapping.sql` adds a nullable unique `users.supabase_auth_user_id` mapping slot. It does not create Auth users or link any accounts and is documented as a source migration requiring separate approval.
- The proposed challenge/link endpoints in `docs/AUTH_API_LINKING_ENDPOINT_CONTRACT.md` are not implemented in the PHP router.
- The PHP legacy token and a future Supabase access token must remain distinct credentials until a deliberately staged, tested migration is approved. Do not forward a PHP JWT to Supabase Storage, Realtime or RLS-protected APIs.

### Documentation discrepancy to correct in future planning
`docs/AUTH_BRIDGE_DECISION.md` describes the Flutter `ApiService` as signing in through the PHP OTP endpoints. Current source inspection shows the class has those methods, but `main.dart` neither imports nor calls it and no login UI exists in the `lib/` tree. Interpret the older wording as describing client capability/design intent, not an active app integration. This audit records the current source state without rewriting prior decisions.

## 6. Prioritized gaps and risks

| Priority | Gap | Why it matters | Required future action |
|---|---|---|---|
| P0 | No active login/OTP UI or auth gate | The app opens directly to Home without an authenticated identity flow | Decide canonical identity provider and add a deliberate startup/auth state machine |
| P0 | Dormant API client and empty default base URL | The implemented API methods are not reachable from the current visible app | Configure endpoint safely and integrate only after API/deployment/security readiness |
| P0 | PHP token accepted as only API credential | Current API cannot accept Supabase sessions | Keep legacy verifier isolated; implement Supabase verifier only after issuer/JWKS/audience/algorithm are confirmed |
| P0 | OTP consumption committed before user/session creation | A failure can consume the OTP without issuing a usable session | Redesign provisioning and session issuance as one atomic transaction |
| P1 | Bearer token stored in SharedPreferences | Ordinary preference storage is not a secure credential vault | Design secure platform storage and migration/rollback before activating login |
| P1 | No server-side session registry or revoke endpoint | Local logout cannot invalidate a copied token | Add server-managed session IDs, revocation and device-session lifecycle under a reviewed rollout |
| P1 | Restore trusts local cached user/token pair until API rejects it | UI may show stale identity before remote confirmation | Add explicit session validation and loading/expired/offline states |
| P1 | OTP delivery failure leaves an inserted challenge row | Failed delivery can consume rate-limit capacity and leave a stale challenge | Define provider delivery/outbox state and invalidation semantics |
| P1 | Account linking is design-only | No safe legacy-to-Supabase mapping can currently be completed | Implement a purpose-bound challenge and dual-token verification only after prerequisites |
| P2 | No account recovery/session inventory UI | Users cannot manage lost devices or inspect sessions | Decide minimum account-security controls for release |
| P2 | No visible auth error/blocked-account states | Product cannot clearly explain rejected or expired sessions | Define privacy-safe error and recovery UX |

## 7. Recommended implementation sequence (no changes authorized by this audit)

1. **Identity decision:** confirm whether Supabase Auth is canonical for new accounts and PHP remains a transitional application API, as proposed in the existing architecture decision.
2. **Deployment facts:** identify whether the PHP API/database is deployed, where it runs, current schema version, trusted proxy, TLS, backups and rollback. Do not infer production state from repository files.
3. **Provider readiness:** select and configure a real supported SMS provider for the chosen OTP authority; define rate limits, delivery retries, templates and monitoring.
4. **Server auth boundary:** preserve the legacy PHP HS256 verifier; design a separate Supabase verifier using trusted issuer/JWKS, accepted algorithm, audience, expiry, subject and role validation.
5. **Account linking:** review the dedicated challenge schema and dual-session contract; never link by matching unverified phone strings or client-provided IDs.
6. **Session lifecycle:** choose token lifetime, server-side session record, revocation semantics, logout behavior, secure storage and existing-token migration.
7. **Flutter integration:** add an explicit auth state machine, OTP UI, startup restoration, account profile binding, logout and error/recovery states. Keep PHP and Supabase tokens separate during transition.
8. **Feature integration:** only after identity is authoritative, connect messaging, profile, groups, storage and Gold to their approved backend contracts.
9. **Authorized verification:** tests, PHP execution, Flutter analysis, app execution and builds remain prohibited until the owner explicitly lifts the hold.

## 8. Scope, evidence and hold

This is a static repository review. It does not prove that the PHP API is deployed, that SMS delivery works, that a database is reachable, that the app builds, or that any account can sign in. No secrets were read from a live environment. No HTTP request was sent to the PHP API or Supabase. No PHP/Composer command, Flutter analysis, test, app execution, workflow dispatch, APK/AAB build, database query/write, migration, RPC, Auth configuration or deployment was performed.

The existing owner hold remains unchanged:
- no tests, analysis, app execution or builds until explicit approval;
- no database writes, migrations, RLS/policy/grant/function/trigger changes, or production data operations;
- no Supabase Auth or SMS provider configuration changes;
- keep `main` untouched and work only on `design/no-ci-completion`;
- no percentage progress reporting.

## 9. Workflow trigger review

The documentation-only branch `design/no-ci-completion` is not included in the inspected `.github/workflows/build-apk.yml` push branch list; the APK-only workflow is manual-dispatch only. This report is documentation-only. No workflow was dispatched.
