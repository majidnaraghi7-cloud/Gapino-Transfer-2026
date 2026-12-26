# Gapino — Account Session Lifecycle and Revocation Design

## Status and scope

Design only. This document does not change PHP, Flutter, Supabase, database state, provider configuration, or session behavior. It is a security contract for a future, separately approved implementation.

The current project hold remains active: do not run tests, PHP, Composer, Flutter analysis, the app, migrations, or APK/build workflows.

## 1. Separate session trust domains

Gapino currently has two distinct authentication trust domains:

- **Legacy PHP session:** an application JWT signed with the server-only `JWT_SECRET` using HS256. The current PHP API issues it with a seven-day lifetime and validates it in its own `auth()` path.
- **Supabase Auth session:** a provider-issued session consisting of a short-lived access token and a refresh token, managed by the Supabase client SDK and accepted by Supabase services after verification.

These credentials are not interchangeable. Never send the PHP HS256 token to Supabase Storage, Realtime, or RLS-protected database APIs. Never pass a Supabase access token to the legacy PHP verifier. Do not copy either token into logs, analytics, crash reports, URLs, or support messages.

During migration, every API route must have an explicit, documented accepted credential type. Avoid ambiguous “accept either token” middleware.

## 2. Session lifecycle

A session should move through these conceptual states:

1. **Unauthenticated** — no valid session is available.
2. **Authenticated** — a credential has been verified and the account is not blocked.
3. **Refresh due** — the Supabase SDK may refresh using its refresh token; the application must not implement custom token parsing or refresh logic.
4. **Re-authentication required** — refresh is rejected, the credential expires, the account is blocked, or the provider reports a security event.
5. **Locally signed out** — local credentials have been cleared and authenticated screens are inaccessible.
6. **Server-side revoked** — the server/provider has invalidated the relevant session or refresh capability. This is distinct from merely clearing local storage.

A client-side “logged out” screen is not proof that a stolen or copied credential has been revoked.

## 3. Expiration and refresh

### Legacy PHP HS256 session

- Preserve the current seven-day expiry until a separately reviewed implementation changes it.
- Because the token is self-contained, expiry alone does not provide immediate revocation.
- Immediate revocation requires a server-side control such as a per-session identifier recorded by the server, a per-user session/version counter, or a denylist with bounded retention. Each option has storage, lookup, concurrency, and operational consequences and must be selected before implementation.
- Do not claim that deleting the token on the phone revokes a copied token.
- Do not extend the token lifetime silently or refresh it indefinitely without re-authentication policy.

### Supabase Auth session

- Let the supported Supabase SDK manage refresh-token rotation and persistence.
- Treat access-token expiry and refresh-token revocation as different events. A previously issued access token may remain usable until expiry unless the receiving service performs an additional revocation/session check.
- Do not assume that signing out one device instantly invalidates every already-issued access token on every service.
- On refresh failure or revoked refresh credentials, clear the local session and require a fresh sign-in.
- Never implement a custom refresh-token exchange in Flutter or expose an administrative key to the client.

## 4. Logout semantics

The UI and API contract must distinguish these operations:

### Sign out on this device

- Clear the current device's locally persisted session through the relevant SDK/API.
- Clear any legacy PHP token from the device's secure credential store.
- Reset in-memory authenticated state and navigate to a signed-out screen.
- Ensure cached private screens and pending authenticated requests are not exposed after logout.
- Explain that local sign-out alone does not guarantee revocation of a copied legacy token.

### Sign out from all devices

- Requires a server-side inventory or revocation mechanism for legacy PHP sessions; the current stateless seven-day token design does not provide reliable per-device session management.
- For Supabase sessions, use only the provider-supported sign-out/revocation scope and documented administrative controls. A global sign-out must be an authenticated, server-authorized action where administrative privileges are required.
- Never place Supabase secret/service-role keys in Flutter or in the repository.
- Report partial failure honestly: if one trust domain could not be revoked, do not display an unconditional “all devices signed out” success state.

### Revoke one other device

- Requires stable server-side session records with opaque session IDs, device labels that do not expose sensitive device data, creation/last-seen timestamps, and revocation status.
- The client must not be allowed to revoke an arbitrary session by supplying another user's ID.
- This feature is unavailable until both PHP and Supabase session semantics are mapped and an authorization design is approved.

## 5. Security events requiring session review

The future policy should define whether and how sessions are invalidated after:

- account blocked or suspended;
- suspected account compromise;
- verified phone number or authentication factor change;
- recovery of a lost phone number;
- password or credential reset, if password authentication is later introduced;
- account unlinking or identity-provider changes;
- administrator-initiated security action.

A blocked-account check must be enforced server-side on protected requests; hiding UI controls is not sufficient. Recovery and linking must not silently preserve sessions that belong to an account whose ownership is disputed.

## 6. Android credential storage and offline behavior

- Do not store bearer tokens, refresh tokens, or signing secrets in plain SharedPreferences, ordinary files, logs, or clipboard history.
- Use a maintained secure-storage mechanism backed by Android Keystore where supported, after checking the actual Flutter dependency set, Android minimum SDK, backup behavior, and migration path.
- The current repository path for the Flutter API service could not be confirmed during this document's preparation; therefore this document makes no claim about the present token-storage implementation.
- Before changing storage, inspect the actual auth service and all read/write/clear call sites. Plan migration from any legacy plaintext preference without printing or exporting token values.
- Offline mode may continue to display explicitly cached public or permitted local content. It must not invent a valid authenticated session, authorize new server actions, or replay sensitive writes using an expired/revoked token.
- Queue eligible user actions only under a separately reviewed policy. On reconnect, require a valid session before sending; handle authorization failure without data loss or duplicate submission.
- Never include token values in diagnostic events. Redact Authorization and any custom auth headers at the application, reverse-proxy, and hosting log layers.

## 7. API and proxy header boundaries

If a transition temporarily uses separate headers for separate trust domains, the contract must specify which route accepts which header. Reverse proxies must preserve the intended header only where required and redact it from logs. CORS allow-lists, if browser clients are supported, must be explicit and limited to required origins and headers.

A route must reject:
- both credential types supplied when the route expects exactly one;
- missing, malformed, expired, or wrong-issuer credentials;
- a token valid for the other trust domain;
- a valid token whose mapped account is blocked or unresolved.

## 8. Session inventory data model — future design only

If multi-device session controls are approved, evaluate a server-side session table with fields such as:

- opaque session ID;
- internal user ID;
- credential domain/provider;
- created-at, last-seen-at, and expires-at timestamps;
- revoked-at and revocation reason code;
- non-sensitive device label/platform metadata.

Do not store raw bearer tokens or refresh tokens in this inventory. Define retention, access controls, audit requirements, concurrent-session limits, and cleanup before creating a migration. Device fingerprinting should not be treated as proof of identity.

For legacy PHP JWTs, a session identifier or version claim is useful only if every protected request checks the corresponding server-side state. Merely adding a claim without server enforcement does not enable revocation.

## 9. Required implementation sequence

1. Locate and statically inspect the actual Flutter auth service, token persistence, logout handlers, and all authenticated API call sites.
2. Confirm the deployed PHP API and database state; back up before any schema or session-state change.
3. Choose a legacy PHP revocation strategy and define migration/expiry behavior for already-issued seven-day tokens.
4. Confirm the Supabase project's current Auth session settings and use official SDK/provider-supported session operations.
5. Define route-by-route credential policy and proxy/header redaction.
6. Review session inventory, device logout, global logout, blocked-account, and recovery authorization requirements.
7. Obtain explicit approval for code/database/provider changes.
8. Only after the project owner lifts the current hold, run focused security tests and then the approved integration/build process.

## 10. Explicit non-actions

This design does not implement logout, session listing, token refresh, token revocation, a session table, a JWT change, secure-storage migration, proxy configuration, Supabase settings, or Flutter integration. No test, app execution, PHP/Composer execution, Flutter analysis, database migration, or APK build was performed.
