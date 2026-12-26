# Gapino — WP-21 Personal Security Center, Device Management and Suspicious Sign-in Protection

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only security and product contract. No implementation authorized.

## 1. Purpose

Define a user-facing Security Center for Gapino covering active sessions, signed-in devices, recent security events, suspicious sign-in notifications, account protection controls, session revocation, privacy settings and security guidance.

The goal is to give account owners meaningful visibility and control without exposing authentication secrets, internal fraud rules or another person's data. The Security Center complements WP-00/WP-01 identity and session decisions, WP-16 device/notification lifecycle, WP-20 support/recovery and the cross-cutting security contract.

This document is a target design, not a claim that device inventory, session management, sign-in history, risk detection or remote revocation currently work.

## 2. Current baseline and evidence boundaries

Fresh read-only snapshots:
- `backend/public/index.php`: SHA `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad`, 138 lines.
- `lib/api_service.dart`: SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5`, 314 lines.

Observed in these snapshots:
- PHP issues a seven-day HS256 JWT with subject and standard issue/expiry timestamps; the inspected token payload does not establish a per-device session identifier or server-side session registry.
- The PHP auth helper validates JWT signature/expiry and loads the user record. The inspected router exposes `GET /v1/me`, OTP request/verification, logout only as a client-side token/cache clear in Flutter, and messaging routes; a server-side session revoke/list API was not established.
- Flutter persists `gapino_token` and `gapino_user` in SharedPreferences in the inspected ApiService. This is not equivalent to platform-backed secure credential storage.
- Flutter tracks account/token identity to prevent stale asynchronous requests from clearing a newer session; this is a useful client-side race guard, not remote session control.
- WP-16 separately records that authenticated device registration/token rotation/revocation and push infrastructure are not established in the inspected baseline.
- Existing OTP throttling in the PHP router is visible in source, but this alone is not a comprehensive suspicious-login detection or user-facing security-event system.

These observations are limited to the exact repository snapshots above. They do not prove the absence of external infrastructure or uninspected code.

## 3. Product principles

1. **User control:** account owners can review and revoke sessions through authenticated, authorized actions.
2. **Truthful inventory:** show only devices/sessions the server can actually identify; never fabricate device names, locations or “last active” times.
3. **Privacy by default:** avoid precise location collection; coarse location is optional and may be unavailable or inaccurate.
4. **No secret display:** never reveal OTPs, access tokens, refresh tokens, signing secrets or recovery codes.
5. **Safe notifications:** security alerts contain minimal information and link to an authenticated in-app view.
6. **Session isolation:** account switching and stale requests cannot affect a different account's state.
7. **Server authority:** remote revocation and security decisions are enforced server-side, not by hiding local UI.
8. **Proportional risk handling:** suspicious activity can trigger step-up verification or temporary protective action, with a recovery and appeal route.
9. **No false assurance:** a “protected” label is shown only when the required controls are actually active.
10. **Accessibility:** Persian-first, RTL, readable event explanations and reduced-motion support.

## 4. Security Center information architecture

Expose the Security Center through existing approved Settings/Profile entry points; do not add or rearrange primary navigation. Suggested sections:
- Security overview and current protection state;
- Active sessions;
- Devices and installations;
- Recent security activity;
- Sign-in and verification preferences;
- Notification preferences for security events;
- Account recovery and compromised-account help;
- Privacy and data controls;
- Security FAQ and support case entry.

Each section must distinguish enabled, unavailable, not configured, permission denied and temporarily degraded states. Do not show a control as active if the backend cannot enforce it.

## 5. Device and session terminology

A **device installation** is an app installation instance with a revocable installation identifier. It is not necessarily a physical device identity.

A **session** is an authenticated server-recognized login context with its own identifier, creation time, expiry and revocation state.

A **push endpoint** is a notification delivery token associated with an installation and consent state. It is not an authentication credential.

A **device label** is a best-effort client-provided description (platform/app version/model family) and must be treated as untrusted display metadata.

A **security event** is an auditable event such as successful sign-in, failed verification threshold, session revocation or account security change. It is not a raw authentication log dump.

Do not equate IP address with person, device, city or identity. VPNs, carrier NAT, roaming and shared networks make location inference unreliable.

## 6. Active sessions and device inventory

### 6.1 User-visible fields

For each server-registered session, display only the minimum useful metadata:
- opaque session label/ID;
- app/platform family, if reliably supplied;
- optional user-editable device nickname;
- approximate first-seen time;
- last activity bucket or timestamp, only if reliably recorded;
- current session indicator;
- session status: active, expired, revoked or unknown;
- optional broad region only if privacy-approved and sufficiently reliable;
- action to revoke a non-current session.

Do not display raw IP addresses, user-agent strings, internal risk scores, infrastructure identifiers or exact geolocation by default.

### 6.2 Device metadata integrity

- Treat all client-reported fields as untrusted.
- Allow users to rename an installation locally/server-side without treating the nickname as proof of device identity.
- Do not use invasive fingerprinting, hidden tracking or hardware serial collection.
- Avoid persistent identifiers that cannot be reset or revoked.
- App reinstall creates a new installation identity unless a separately approved account recovery process links it.
- A session list must be explicit about incomplete coverage if legacy tokens or older app versions cannot be represented.

### 6.3 Current session safety

- Clearly identify the session currently in use.
- Revoking the current session must require confirmation and return the user to a signed-out state.
- “Sign out all other devices” must preserve the current session only when the backend can atomically guarantee that behavior.
- “Sign out everywhere” revokes all sessions and requires re-authentication.
- The user must not be able to accidentally revoke a different account's sessions due to stale client state.

## 7. Session lifecycle and server authority

Recommended conceptual lifecycle:

```mermaid
stateDiagram-v2
  [*] --> Created
  Created --> Active: authentication accepted
  Active --> StepUpRequired: risk policy
  StepUpRequired --> Active: verification accepted
  StepUpRequired --> Restricted: verification failed/expired
  Active --> Expired: expiry reached
  Active --> Revoked: user or security action
  Active --> Compromised: confirmed incident
  Compromised --> Revoked
  Restricted --> Revoked
  Expired --> [*]
  Revoked --> [*]
```

A future implementation must choose and document one coherent revocation strategy:
- server-side session registry with opaque session IDs and revocation timestamps;
- token version/session epoch checked against authoritative account/session state;
- short-lived access token plus rotating, revocable refresh credential;
- or another reviewed equivalent.

Do not combine partially implemented strategies. The chosen design must address replay, concurrent requests, account-wide revocation, signing-key rotation, clock skew and cache invalidation.

The accepted Phase 1 identity direction remains PHP-first. Do not silently replace it with Supabase Auth or treat a PHP JWT as a Supabase access token. Any later cross-service identity change requires a new owner-approved decision record.

## 8. Sign-in history and security event timeline

Candidate event types:
- successful sign-in;
- failed or rate-limited verification (aggregate, privacy-safe);
- new installation/session registered;
- session revoked by account owner;
- all-sessions revocation;
- account phone/credential/security setting change;
- recovery case opened or completed;
- suspicious activity protective action;
- notification destination or consent change;
- staff-assisted security action, disclosed safely where appropriate.

Event record requirements:
- stable event ID;
- account ID and related session/installation reference;
- event type and outcome;
- server timestamp;
- source classification (app, web, staff, system) where appropriate;
- safe user-facing summary;
- correlation ID for internal investigation, never exposed as a secret;
- retention class and audit integrity controls.

Never expose raw OTP attempts, credentials, internal detection rules, full IP addresses or sensitive staff notes in the user timeline. Failed attempts should be grouped or summarized to avoid creating a detailed attack playbook.

## 9. Suspicious sign-in protection

### 9.1 Risk signals

A future risk engine may consider combinations of:
- unusual session creation patterns;
- repeated failed verification attempts;
- sudden device/session churn;
- known compromised credentials or infrastructure signals;
- unexpected account recovery or phone-change activity;
- impossible or highly anomalous travel only when reliable, privacy-approved signals exist.

No single IP, country, device model or network change should automatically prove compromise.

### 9.2 Protective responses

Depending on approved risk policy:
- notify the account owner through an already verified, consented channel;
- require step-up verification;
- temporarily restrict high-risk security changes;
- revoke a confirmed compromised session;
- route to specialist recovery via WP-20;
- provide a safe appeal/review path for false positives.

Do not disclose precise thresholds, detection features or bypassable decision rules. Avoid irreversible account lockout based solely on a weak signal.

### 9.3 User alert design

Example safe message:
“ورود جدیدی برای حساب شما ثبت شده است. اگر این فعالیت متعلق به شما نیست، از بخش امنیت حساب، نشست‌های ناشناس را بررسی و در صورت نیاز لغو کنید.”

The alert must not contain a token, OTP, full phone number, exact location or direct one-click action that changes account security without authentication.

## 10. Security settings and account protection

Potential user controls, each gated by real backend support:
- review and revoke sessions;
- sign out other devices;
- sign out everywhere;
- manage security notification preferences;
- review verified contact methods;
- change phone number through dedicated verified workflow;
- review account recovery options;
- optional app-level biometric unlock (local convenience only, not server identity proof);
- review third-party/app permissions if such integrations are later introduced;
- download a privacy-safe security activity summary.

Important distinctions:
- local biometric unlock does not replace server authentication or prove account ownership to support staff;
- device lock settings are controlled by the operating system;
- push permission is separate from in-app security alert preference and server device registration;
- no SMS/email address should be called “verified” unless the verification event is stored and validated by the authoritative backend.

## 11. Credential and local storage protection

- Move authentication credentials from ordinary preferences to an approved platform-backed secure storage mechanism only through a separately approved, migration-safe implementation.
- Do not log tokens or include them in crash reports, analytics, support tickets or clipboard content.
- Avoid serializing secrets in user profile/cache envelopes.
- Clear or isolate credentials and account-owned caches on logout/account switch according to WP-14.
- Treat cached user metadata as untrusted until remote session validation succeeds.
- Prevent backups from unintentionally exporting authentication secrets where platform policy permits.
- Handle secure-storage unavailability honestly; do not silently fall back to plaintext preferences and claim protection.
- Use TLS with certificate/hostname validation; any pinning proposal requires rotation and recovery planning.
- Keep PHP JWT signing keys and provider credentials in server secret management, never in the app.

## 12. Device lifecycle and push endpoint separation

Align with WP-16:
- installation registration occurs only after authenticated consent and server authorization;
- push token rotation updates the installation endpoint safely;
- notification permission denial does not invalidate account access;
- logout revokes or detaches the installation's authenticated session and notification association according to approved policy;
- account switch cannot leave the previous account's notification endpoint associated with the new account;
- reinstall/revoke invalidates old installation references;
- push delivery failure does not imply session invalidity;
- security-critical account actions remain visible in the in-app Security Center even when push is unavailable.

Do not store push tokens in the session table as if they were credentials.

## 13. Account recovery and support handoff

The Security Center must link to WP-20 for:
- lost/stolen device;
- loss of registered phone access;
- suspected compromise;
- unexpected session;
- account phone change;
- inability to revoke a session;
- false-positive protective restriction.

Recovery is a distinct security workflow:
- never ask for passwords or OTPs in tickets;
- do not reveal whether an unverified phone maps to an account;
- require approved proofing and conflict resolution;
- apply session revocation only after authorized decision;
- record sensitive actions in restricted audit;
- notify verified channels where safe;
- offer an appeal/review route for denied recovery.

## 14. Privacy and data minimization

- No precise location collection for ordinary session display.
- If approximate region is offered, disclose source, uncertainty and retention; provide a way to hide it where feasible.
- Define retention for session metadata and security events by purpose and law.
- Separate user-visible history from restricted security telemetry.
- Do not use security events for advertising, engagement ranking or unrelated personalization.
- Provide access/export/deletion explanation consistent with legal retention and fraud/security exceptions.
- Restrict staff visibility and record every privileged read/export.
- Do not expose one account's device/session inventory to another account, even through support or admin search.

## 15. Staff access and incident response

- Support agents cannot browse all sessions by default.
- Account recovery specialists receive narrowly scoped, time-limited access to the relevant case.
- Security responders may use audited break-glass access with reason and post-incident review.
- Staff cannot mint arbitrary sessions or suppress audit records.
- Revocation, phone change, recovery completion and staff override require reason-coded audit events.
- High-impact actions use dual control where risk warrants.
- Incident response must include containment, evidence preservation, affected-user communication, recovery and post-incident review.
- Do not expose raw detection signals to ordinary support roles.

## 16. Proposed conceptual data model

Illustrative entities only:
- `auth_sessions`: opaque session ID, account, issued/expiry/revocation state, token/session version, created/last-seen timestamps.
- `device_installations`: opaque installation ID, account association, platform/app version, user nickname, lifecycle state.
- `session_installation_links`: relation between session and installation with lifecycle timestamps.
- `security_events`: event type, outcome, timestamp, safe summary key, retention class and correlation reference.
- `security_notification_preferences`: account choices and consent/version.
- `risk_review_cases`: restricted case reference, reason category, decision and review metadata (not raw model internals).
- `session_revocation_events`: actor, target session, reason, timestamp and audit linkage.
- `credential_rotation_events`: key/token version changes and outcome, without storing secret material.

Account ownership must follow WP-00 canonical data ownership. These names do not authorize DDL or imply that such tables currently exist.

## 17. Proposed API domains (not existing endpoint claims)

User-facing candidate routes:
- `GET /v1/security/overview`
- `GET /v1/security/sessions`
- `POST /v1/security/sessions/{sessionId}/revoke`
- `POST /v1/security/sessions/revoke-others`
- `POST /v1/security/sessions/revoke-all`
- `GET /v1/security/events`
- `GET /v1/security/devices`
- `PATCH /v1/security/devices/{installationId}` (safe nickname/preferences only)
- `GET /v1/security/preferences`
- `PATCH /v1/security/preferences`
- `POST /v1/security/step-up/challenges` (challenge design requires separate approval)
- `GET /v1/security/step-up/challenges/{challengeId}`

Staff-only candidate routes:
- restricted risk-review queue;
- session compromise/revocation action;
- security incident case linkage;
- privileged audit review.

All endpoints require object-level authorization, current-session checks, rate limits, CSRF protections where relevant, idempotency, audit, schema validation and generic error responses that do not leak account existence.

## 18. UX states and accessibility

- Overview states: protected, action needed, partially configured, unavailable, degraded.
- Session list: loading, empty, current only, multiple sessions, stale, offline, error.
- Revocation: confirm, submitting, success, failure, already expired/revoked.
- Security events: no events, events available, partial history, retention-limited.
- Use plain language, Persian RTL and readable mixed-script device labels.
- Do not use color alone for suspicious/current/revoked state.
- TalkBack labels must explain actions and consequences.
- Reduced-motion preference must be respected.
- Never display fake location, fake device certainty or a false “all secure” badge.
- For offline state, clearly state that remote revocation cannot be confirmed until server acknowledgement.

## 19. Delivery order and dependencies

| Order | Work package | Dependency |
|---|---|---|
| SEC-0 | Confirm identity/session authority and token strategy | WP-00 |
| SEC-1 | Approve secure credential storage and migration | WP-01/WP-14 |
| SEC-2 | Define installation identity and privacy policy | WP-16 |
| SEC-3 | Implement server-authoritative session registry/revocation design | SEC-0 |
| SEC-4 | Add authenticated session/device listing and account isolation | SEC-2/3 |
| SEC-5 | Add security event taxonomy, retention and audit | Security operations |
| SEC-6 | Add notification consent and safe alert delivery | WP-16 |
| SEC-7 | Add risk response and specialist escalation | WP-20 |
| SEC-8 | Build Security Center UX and accessibility | WP-08 |
| SEC-9 | Threat model, abuse tests and operational runbooks | All prior gates |

Do not build the session list UI against invented local device data. First establish authoritative server-side session records.

## 20. Future verification matrix

No tests are run in this WP. After separate authorization, verify:
- session list contains only the authenticated account's sessions;
- device metadata is clearly marked as best-effort;
- revoke-one prevents future use of that session;
- revoke-others preserves only the current session atomically;
- revoke-all invalidates all sessions and requires re-authentication;
- expired and revoked sessions are handled consistently;
- stale concurrent requests cannot clear or mutate another account's session;
- token replay after revocation is rejected;
- refresh/rotation races cannot resurrect revoked sessions;
- signing-key rotation and clock-skew behavior are documented and tested;
- local credential migration is atomic and recoverable;
- no plaintext token fallback is silently presented as secure storage;
- security alerts contain no secret or sensitive location;
- notification denial does not break login;
- account switching detaches old device associations;
- support staff cannot browse sessions without authorized case scope;
- privileged actions are audited and cannot be silently edited;
- recovery and appeals hand off to WP-20;
- offline UI never claims remote revocation succeeded;
- RTL, accessibility and reduced-motion criteria pass.

No criterion is marked passed.

## 21. Stop/go gates

- **S0:** PHP-first authority and cross-service credential boundary reaffirmed.
- **S1:** token/session revocation strategy selected and threat-reviewed.
- **S2:** secure storage mechanism, migration and rollback approved.
- **S3:** installation identifier and device metadata privacy approved.
- **S4:** authoritative session registry and account isolation designed.
- **S5:** session revocation semantics and concurrency behavior approved.
- **S6:** security-event retention and user-visible disclosure approved.
- **S7:** notification consent, channel verification and safe payloads ready.
- **S8:** suspicious activity policy, false-positive review and recovery path ready.
- **S9:** staff RBAC, audit and incident response ready.
- **S10:** UX, accessibility and localization reviewed.
- **S11:** independent security/privacy review and release evidence complete.
- **S12:** implementation, test/runtime and deployment separately authorized.

Until all relevant gates are approved, Security Center capabilities must remain design-only or be explicitly labeled unavailable.

## 22. Related contracts

- `docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION_DESIGN.md`
- `docs/WP14_LOCAL_DATA_ACCOUNT_ISOLATION_AND_MIGRATION_PLAN.md`
- `docs/WP16_NOTIFICATIONS_REALTIME_DEVICE_AND_CALL_ARCHITECTURE.md`
- `docs/WP20_SUPPORT_CENTER_TICKETS_APPEALS_AND_ACCOUNT_RECOVERY_CONTRACT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`

## 23. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, Auth, RLS, Storage, session, token, device registration, push endpoint, security preference, support case, recovery case, staff role, provider, workflow or production setting was modified. No user/account/device/session/token/security-event data was read. No session was listed or revoked; no notification was sent; no account security setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
