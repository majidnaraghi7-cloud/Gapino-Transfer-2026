# Gapino — WP-26 Production Environment, Provider and Operations Readiness Register

## 1. Purpose

WP-26 consolidates the external facts required before Gapino can operate for real users. It converts the infrastructure, security, payments, messaging, media, support and privacy contracts into a decision/evidence register. It does not configure or purchase services.

The backend README explicitly describes the current PHP API as a development foundation, not production-approved. The repository does not establish a production host, domain, TLS termination, live PHP database, SMS provider, payment gateway, push provider, object storage, monitoring stack or verified backup/restore process.

## 2. Readiness register

| Area | Evidence required from owner/provider | Safe state until evidence exists | Dependent packages |
|---|---|---|---|
| Product ownership | Named operational owner, escalation contacts, change approval and incident authority | No production activation | All |
| API/domain | Registered domain, DNS owner, approved API hostname, environment separation | Client remains unconfigured; HTTPS only | A0, all remote features |
| Hosting/runtime | PHP runtime version/extensions, process model, deployment owner, capacity and isolation | Development foundation only | A0, B–I |
| TLS/ingress | Certificate lifecycle, HTTPS redirect, HSTS policy, proxy chain and trusted client-IP handling | Do not trust arbitrary forwarded headers | A0, rate limits, all endpoints |
| Secrets | Secret manager, access policy, rotation, backup and incident rotation process | No secrets in Git/client/logs | A0, providers |
| PostgreSQL | Deployment status, owner, version, network boundary, backup, migration and rollback authority | Treat production DB as unknown; no migrations | A0, all server domains |
| SMS/OTP | Provider contract, sender registration, delivery geography, templates, cost controls, webhook authenticity and support | No real OTP sign-in claim | A0 |
| Push notifications | Provider/project, Android app identity, token ownership, consent, rotation and revocation | No push-delivery claim | E |
| Object storage | Provider, private bucket/container, encryption, lifecycle, quarantine, signed grants, malware/media review | No media upload or public URL | E, B, C, D |
| Realtime/calls | Provider, signaling, short-lived credentials, region/cost, abuse controls and emergency shutdown | No online presence/call claim | E |
| Payments | Bazaar/Myket/Google Play policy, gateway/provider, signed callback verification, refunds and reconciliation owner | Checkout remains disabled; HTTP 501 is not a purchasable flow | F |
| Advertising | Ad provider, age/consent policy, placement review, reward callback verification and advertiser support | Local drafts only; no paid delivery claim | F |
| Monitoring | Error/latency/availability metrics, privacy-safe logs, alert routing, on-call ownership | No production SLO claim | J |
| Background jobs | Durable queue, retry/dead-letter policy, idempotency, operator replay controls | No asynchronous delivery guarantee | B, E, F, I |
| Backups | Scope, encryption, frequency, retention, access separation, immutable/offsite copy | No recovery guarantee | J |
| Restore/DR | Restore runbook, RPO/RTO, isolated restore evidence, failover authority | No disaster-recovery readiness claim | J, K |
| Support/moderation | Staffing, language coverage, severity matrix, response times, appeals independence and escalation | No staffed support/moderation claim | D, I |
| Privacy/legal | Controller/processor roles, jurisdiction, notices, retention, data-subject request handling and cross-border transfer review | Do not collect additional optional data | C, E, I, K |
| Release/signing | Package ID, signing-key custody, store accounts, release approvers, artifact provenance and rollback | No store release | K |

## 3. Environment separation

Required logical environments:
- Local development: disposable/test data; debug OTP allowed only here; no production secrets.
- Staging: provider sandbox or explicitly approved limited test service; no real user data unless separately approved and protected.
- Production: HTTPS, managed secrets, production database, monitoring, backups and staffed incident response.

Configuration values must be injected through environment/secret management. Flutter may contain only public endpoint/configuration and public publishable keys where approved. Private signing keys, service-role keys, SMS/payment secrets, database credentials and JWT signing secrets must remain server-side.

## 4. Deployment gates

### J0 — Ownership
Named owner for application, database, infrastructure, security, privacy, finance, support and release.

### J1 — Network and runtime
Approved domain, DNS, TLS, ingress, runtime, firewall and trusted-proxy model.

### J2 — Data and secrets
Database inventory, backup/restore authority, secret manager, rotation and least privilege.

### J3 — Provider integration
SMS, push, media, realtime, payments and ads individually contracted, sandboxed and verified.

### J4 — Observability and operations
Structured redacted logs, metrics, alerts, durable jobs, runbooks, incident process and support staffing.

### J5 — Recovery
Documented RPO/RTO, encrypted backup, isolated restore rehearsal and disaster decision authority.

### J6 — Release authorization
Security/privacy/legal review, evidence register, signed go/no-go, staged rollout and rollback.

No gate is passed by this document.

## 5. Cost and capacity decision sheet

Before selecting infrastructure, owner must supply:
- Expected active users and concurrency assumptions.
- Message volume, media storage and egress estimates.
- OTP volume and destination countries.
- Push/realtime fan-out assumptions.
- Marketplace/payment transaction assumptions.
- Backup retention and recovery targets.
- Monthly budget ceiling and contingency.

Do not choose a vendor or claim capacity from a guessed user count or an old budget estimate. Produce a comparable total-cost model only after current usage assumptions and provider quotations are available.

## 6. Provider verification requirements

- SMS: authenticated delivery status, retry semantics, anti-enumeration, rate limits and regional deliverability.
- Payments: signed callbacks, idempotency, order reconciliation, refunds and provider sandbox evidence.
- Push: app identity, token rotation, user consent, revocation and delivery observability.
- Storage: private-by-default access, scoped grants, retention and deletion.
- Realtime/calls: short-lived credentials, per-room authorization, disconnect cleanup, cost and abuse controls.
- Ads: age-appropriate inventory, consent, verified rewarded callbacks and no client-trusted reward.

A provider logo, SDK dependency or dashboard screenshot alone is not proof of end-to-end operation.

## 7. Operational runbooks required

- Deploy and rollback.
- Secret rotation and compromise response.
- Database backup and restore.
- OTP provider outage and abuse spike.
- Message queue backlog and duplicate delivery.
- Media quarantine and takedown.
- Payment callback mismatch and refund.
- Push token invalidation.
- Account takeover and session revocation.
- Data export/deletion request.
- Moderation escalation and appeal.
- Incident communications and post-incident review.

## 8. Relationship to implementation packages

- A0 needs domain, TLS, secrets, SMS and database ownership.
- B–D need authenticated API, DB migrations, moderation/support and message/media policies.
- E needs push/storage/realtime providers and device consent.
- F needs ledger ownership, finance controls, payment/advertising providers and reconciliation.
- G online competition needs trusted server operations and anti-abuse monitoring.
- I needs staffed support, staff RBAC and privacy/legal process.
- K depends on every relevant operational gate.

## 9. Evidence acceptance

Evidence must be current, attributable and safe to share. Redact secrets, tokens, phone numbers, customer data and internal credentials. Record provider/service, environment, date, responsible owner, exact scope and limitations. Do not store secret values in repository documentation.

## 10. Explicit non-actions

This register is planning-only. It does not create accounts, purchase services, configure DNS/TLS, provision secrets, connect providers, deploy infrastructure, inspect or mutate production databases, run tests, build artifacts or submit the app. No production readiness gate is marked passed.
