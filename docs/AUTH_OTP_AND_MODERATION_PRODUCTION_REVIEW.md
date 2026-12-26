# Gapino authentication, OTP, CORS and moderation source review

Status: source review and planning only. No provider credentials, database changes, deployment, or runtime verification are performed here.

## Confirmed source behavior

### OTP and sessions
- OTP requests validate a phone format and enforce source-level limits of three requests per phone in 15 minutes and ten requests per source IP in 15 minutes.
- OTP verification applies per-code attempt limits and rolling phone/IP failure limits.
- OTP values are stored as password hashes and are single-use/expiry checked.
- The SMS provider is called over HTTPS and the source refuses to send when provider URL/token configuration is missing.
- Local environment may return a debug OTP; this must never be enabled in production.
- JWT signing requires a secret of at least 32 characters. Issued tokens currently have a seven-day expiry.
- The source does not establish a refresh-token rotation or server-side token revocation/session registry. Client logout alone cannot revoke an already issued stateless JWT.

### Rate-limit hardening still needed
- OTP request counters are checked and the new OTP row is inserted in separate statements without an explicit per-phone/per-IP transaction lock. Concurrent requests may race the count check.
- Before production, serialize OTP request rate checks and inserts by normalized phone and source IP, using a consistent lock order and a transaction. Ensure the SMS call happens after durable persistence and that provider failures have a defined resend/expiry policy.
- Confirm reverse-proxy trust rules before relying on REMOTE_ADDR for IP-based limits; do not trust arbitrary forwarded headers.

### CORS and admin moderation
- Admin report status updates use PATCH.
- The API CORS preflight allow-methods header previously omitted PATCH. The source declaration has now been updated to include PATCH; browser preflight behavior still requires staging verification after deployment.
- Admin report endpoints enforce is_admin server-side. Report creation validates target references and applies a per-reporter daily limit.
- Moderation operational readiness still requires reviewer roles/least privilege, audit history, reasoned status transitions, escalation/appeal policy, retention, and response-time targets.

## Required production closure

1. Add a server-side session registry or equivalent revocation mechanism, refresh-token rotation, device/session inventory, logout revocation, and suspicious-session controls.
2. Harden OTP request throttling against concurrency and distributed abuse; add provider delivery callbacks, status reconciliation, resend policy, fraud monitoring, and operational alerts.
3. Verify secret rotation, JWT algorithm/key configuration, expiry policy, clock synchronization, and incident response.
4. Deploy the PATCH CORS change and verify preflight only in an explicitly authorized staging verification phase.
5. Add moderation audit trails and reviewer governance before scaling user-generated content.
6. Keep local debug OTP strictly isolated from all production configurations.

## Acceptance criteria
- Concurrent OTP request bursts cannot exceed configured per-phone and per-IP limits.
- OTP delivery status is observable without exposing the OTP in logs.
- Expired, consumed, revoked, and wrong-account sessions are rejected consistently.
- Logout/revocation invalidates server-side sessions within the documented target.
- CORS preflight permits only the required methods and headers for the configured origin.
- Moderation actions are attributable, auditable, least-privileged, and recoverable.

## Current verification boundary
These findings come from source inspection. No OTP provider was contacted, no HTTP preflight was sent, no JWT was exercised, and no tests or deployment were performed.
