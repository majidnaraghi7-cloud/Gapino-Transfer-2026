# Gapino — PHP Deployment and OTP Readiness Gate

Date: 2026-12-26
Branch: design/no-ci-completion
Status: read-only deployment-readiness specification. No deployment, environment inspection, network probe, database connection, code execution, or configuration change was performed.

## 1. Decision

The PHP OTP path is the lower-change first implementation route, but the repository does not establish that a production PHP API or its PostgreSQL database currently exists. The backend README explicitly labels this API a development foundation and not production-approved.

**Current decision: NO-GO for real-user authentication or production activation.**

The next permitted work is to obtain deployment facts and close the gates below. Do not infer production readiness from a Dockerfile, environment example, schema file, endpoint implementation, or a successful future health response alone.

## 2. Evidence classification

| Area | Repository evidence | What remains unverified |
|---|---|---|
| API deployment | PHP API source, Dockerfile and Compose definition exist. | Host/provider, deployed URL, running version, TLS termination, reverse proxy and actual reachability. |
| PHP runtime | Composer requires PHP 8.2+, PDO and JSON; Dockerfile uses PHP 8.3 CLI and installs PDO_PGSQL, cURL and mbstring. | Actual deployed PHP version/extensions, dependency lock state, runtime user, patching and process supervision. |
| PostgreSQL | Schema and Compose-managed PostgreSQL 16 volume are defined. | Whether a live database exists, its host/version/schema state, actual data, DB role privileges, backup and restore ownership. |
| Secrets | Environment example contains placeholder DB and JWT secrets. | Whether real secrets exist, entropy/rotation, secret manager, access control, exposure history and whether any placeholder was deployed. |
| HTTPS | SMS provider URL is required to use HTTPS. | API-wide HTTPS, certificate renewal, redirect policy, HSTS, trusted proxy configuration and secure client base URL. |
| SMS | OTP route calls a configurable HTTPS provider URL with bearer token. | Provider identity, account ownership, contract, sender approval, delivery template, country coverage, rate limits, webhook/retry behavior and credential custody. |
| OTP state | OTP hash, expiry, attempts and request IP are stored. | Provider failure cleanup, resend invalidation, concurrency behavior under load, operational alerting and retention cleanup. |
| Session lifecycle | PHP issues a seven-day HS256 JWT. | Server-side session registry/revocation, key rotation, access-token policy, secure client storage and incident response. |
| Monitoring | A minimal health endpoint exists. | Centralized redacted logs, metrics, alerts, uptime monitoring, error tracking and audit retention. |
| Backups | Compose defines a persistent named volume. | Automated encrypted backups, off-host copies, retention, restore drills, RPO/RTO and named operational owner. |
| Deployment security | Docker image and Compose configuration exist. | Image scanning, least privilege, network segmentation, firewall, deployment pipeline, rollback and vulnerability patching. |

## 3. Specific source-level blockers

### P0 — Deployment facts and secrets are unknown
- The backend README says the API is not production-approved.
- The environment example uses localhost and placeholder values such as replace-with-at-least-32-random-bytes and change-this-password.
- These values are examples, not deployable production configuration.
- No evidence in the inspected repository proves a production URL, managed secret store, real database, or backup system.

**Gate:** identify the actual deployment owner and environment without placing credentials or personal data into GitHub or chat.

### P0 — OTP delivery failure leaves a challenge row
The current request route inserts an OTP record before calling the external SMS provider. If provider configuration is missing or delivery fails, the route returns an error after the row has already been stored. The stored row remains part of the phone/IP rolling request counts and may remain eligible for verification until expiry.

**Required design before activation:**
- represent challenge delivery states explicitly (for example pending, sent, failed, expired, consumed);
- make a failed delivery ineligible for verification;
- define safe retry and idempotency behavior;
- avoid holding a database transaction open during the provider network request;
- avoid exposing provider response bodies, OTP values or phone numbers in logs;
- ensure resend behavior cannot leave multiple confusing valid challenges.

### P0 — OTP consumption and session issuance are separate commits
The current verification path commits OTP consumption before provisioning/loading the user and issuing the JWT. A later failure can consume the challenge without producing a usable session.

**Gate:** approve and implement a transaction/outbox design that makes challenge consumption, account provisioning and server-session creation consistent. Do not assume an external SMS side effect can be part of the same PostgreSQL transaction.

### P0 — No server-side session revocation
The current token has sub, iat, and exp with a seven-day expiry. The inspected authorization path does not look up a per-session record or jti. Client-side clearing alone cannot revoke a copied bearer token.

**Gate:** implement and review server-side session persistence, revocation, exact claim validation and a deliberate legacy-token transition before enabling the client.

### P0 — API transport and serving model need production architecture
The Dockerfile runs PHP's built-in CLI web server on port 8080, and Compose publishes that port. The repository does not define a production reverse proxy or TLS termination layer.

**Gate:** document the production serving topology, ensure every public API request uses HTTPS, restrict direct access to the application port where appropriate, and configure trusted proxy handling so client IP rate limits cannot be spoofed through arbitrary forwarded headers.

### P1 — Database durability and least privilege are unproven
Compose defines a named PostgreSQL volume, but a persistent volume is not a backup. The schema also contains application tables and seed inserts; it does not prove the deployed database matches the repository schema.

**Gate:** confirm schema/version drift, separate runtime and migration roles, least-privilege grants, encrypted backups, off-host retention, restore procedure and accountable operators. Never apply schema.sql or a migration to an unidentified existing database.

### P1 — Abuse controls require operational validation
The code includes rolling phone/IP request and verification limits. Their effectiveness depends on correct source-IP handling, concurrency, data retention and monitoring. A trusted proxy misconfiguration can undermine IP-based controls.

**Gate:** document proxy topology, rate-limit semantics, challenge cleanup, alert thresholds and privacy-aware retention. Review enumeration behavior and generic responses before release.

### P1 — Operational controls are not evidenced
A minimal health endpoint is not a monitoring or incident-response system.

**Gate:** define redacted structured logs, correlation IDs, uptime/latency/error alerts, dependency monitoring, key rotation, incident contacts, rollback and restore drills.

## 4. Required evidence to collect from the deployment owner

The following is an evidence request, not a request to paste secrets into ChatGPT or GitHub:

1. **Environment identity:** hosting provider, environment name (staging/production), API hostname and deployment owner.
2. **Runtime:** PHP version, required extensions, Composer deployment method and process/web-server topology.
3. **Transport:** TLS certificate management, reverse proxy, firewall rules and trusted-proxy configuration.
4. **Database:** provider, PostgreSQL version, database/schema identity, migration history, runtime DB role and confirmation whether real user data exists.
5. **Recovery:** latest successful encrypted backup timestamp, off-host location, retention, restore operator and last restore drill result. Do not share backup files or personal records.
6. **Secrets:** confirmation that unique production secrets are stored outside source control and access/rotation owners are assigned. Share only presence/status, never values.
7. **SMS:** provider name, approved sender, supported destinations, delivery contract, rate limits, failure callbacks/retry semantics and credential owner. Never share the token.
8. **Operations:** log redaction, alert destinations, incident contact, maintenance window and rollback owner.

If the deployment does not yet exist, record that explicitly. Do not create one under the current hold.

## 5. Go/no-go checklist

Production OTP activation remains NO-GO until all P0 gates are supported by evidence and reviewed:

- [ ] Actual API deployment and owner identified.
- [ ] Public API uses HTTPS with a reviewed reverse-proxy/trusted-IP model.
- [ ] Production secrets are unique, strong, external to Git and access-controlled.
- [ ] Actual PHP runtime and required extensions are confirmed.
- [ ] Actual PostgreSQL database and schema state are identified without modifying them.
- [ ] Backup and restore procedure is documented and a restore drill is evidenced.
- [ ] SMS provider ownership, sender approval, destination coverage and delivery contract are confirmed.
- [ ] Failed-delivery challenges cannot be verified and retry behavior is defined.
- [ ] OTP consumption, account provisioning and session issuance have a reviewed consistency design.
- [ ] Server-side session lookup/revocation and legacy-token compatibility are implemented and reviewed.
- [ ] Flutter stores credentials securely and validates the server session at startup.
- [ ] Rate limits, monitoring, log redaction and incident ownership are reviewed.
- [ ] A separately approved test and staged-pilot plan exists.

P1 operational controls must also be completed before broad commercial release.

## 6. Relationship to the PHP-first decision

This gate supports the decision to sequence PHP OTP first because the existing route and client methods reduce initial integration scope. It also makes explicit that repository presence is not deployment evidence. If no usable PHP deployment/database/SMS arrangement exists, stop and revisit the architecture choice rather than inventing infrastructure facts.

The Supabase bridge remains separate. Do not send PHP HS256 tokens to Supabase Storage or treat a nullable mapping column as proof of linked identity.

## 7. Explicit non-actions and owner hold

This document records static source evidence and outstanding questions only. No environment, host, domain, network endpoint, secret, SMS provider, database, user record, PHP/Flutter source, dependency, Supabase setting, workflow, or deployment was changed or probed. No PHP/Composer command, test, Flutter analysis, app execution, migration, RPC, backup/restore, or APK/AAB build was run. The owner's hold remains active and the main branch remains untouched.
