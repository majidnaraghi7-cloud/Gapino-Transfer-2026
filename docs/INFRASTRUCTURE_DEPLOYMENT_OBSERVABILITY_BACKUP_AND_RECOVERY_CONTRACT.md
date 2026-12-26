# Gapino — Infrastructure, Deployment, Observability, Backup and Recovery Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only operational contract; no environment was inspected or changed

## 1. Purpose and governing constraints

This contract defines the infrastructure and service-operations baseline required before Gapino can serve real users reliably. It covers hosting topology, environments, deployment controls, TLS/DNS, secrets, database operations, monitoring, capacity, backups, disaster recovery and cost governance.

It complements:
- `INFRASTRUCTURE_REMEDIATION_ROADMAP.md`;
- `PHP_DEPLOYMENT_AND_OTP_READINESS_GATE.md`;
- `SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`;
- `NOTIFICATIONS_DEVICE_REGISTRATION_AND_REALTIME_PRESENCE_CONTRACT.md`;
- `GOLD_WALLET_PURCHASES_REWARDS_ADVERTISING_AND_MONETIZATION_CONTRACT.md`;
- identity/session, media, messaging and moderation contracts.

Specialized contracts remain authoritative for their domain. This document does not override the owner's hold on tests, execution, builds, migrations, production configuration or deployment.

## 2. Current repository evidence and explicit unknowns

The inspected repository contains a PHP API foundation, Dockerfile/Compose configuration, PostgreSQL schema, a minimal health route and GitHub Actions workflows. The backend README explicitly states that this is a development foundation and is not production-approved.

The PHP deployment readiness gate records that the repository does not establish:
- a real hosting provider, deployed API hostname, running release or production database;
- production TLS termination, reverse-proxy topology, firewall rules or trusted proxy configuration;
- actual runtime versions/extensions and process supervision;
- production secrets or managed secret storage;
- a configured/approved SMS provider;
- encrypted off-host backups, restore ownership, RPO/RTO or a completed restore drill;
- centralized logs, metrics, uptime monitoring, alert routing or incident staffing.

A Dockerfile, Compose file, environment example, schema, health endpoint or CI workflow is not proof of a running or production-ready service. No hosting vendor, region, plan, domain, database provider or third-party observability tool is selected by this contract.

## 3. Service topology and trust boundaries

### 3.1 Logical production topology

The target architecture is logical, not a deployment instruction:

1. Android client communicates only with a public HTTPS API hostname.
2. DNS points to a controlled edge/reverse proxy or managed ingress with TLS termination, request-size/time limits and basic abuse protection.
3. The PHP application runs in a private application network, behind the ingress; its application port is not directly exposed to the public internet.
4. PostgreSQL accepts connections only from authorized application/migration networks and identities.
5. Object storage, if introduced, remains private and issues short-lived, audience/owner-bound access grants.
6. External SMS, payment, push, ad and media providers are called from server-side adapters with scoped credentials.
7. Logs, metrics, traces and alerts flow to an access-controlled operations plane, with secrets and personal content redacted.
8. Backup copies are encrypted and stored separately from the primary failure domain.

The actual topology must document every network hop, trust boundary, public port, service identity, data class and external processor. Do not expose PostgreSQL, internal admin panels, debug routes or container-management sockets publicly.

### 3.2 Service boundaries

Keep separate operational responsibilities for:
- public API and authentication;
- database and migrations;
- media/object storage;
- background jobs and notification delivery;
- provider webhooks;
- moderation/support tooling;
- financial ledger and reconciliation;
- observability and backup systems.

A component may initially share a host for cost reasons only after threat, availability and resource isolation are reviewed. Shared hosting must not imply shared credentials or unrestricted network access.

### 3.3 Health endpoints

Distinguish:
- liveness: process is running and can be restarted safely;
- readiness: instance can accept the relevant class of requests;
- dependency health: database/provider availability measured separately;
- synthetic user journey: a controlled external check of a minimal non-sensitive path.

Public health responses must not expose versions, environment variables, SQL details, secrets, hostnames, stack traces or personal data. A dependency outage should not necessarily cause every instance to restart in a loop. Define timeouts, failure thresholds and probe behavior before enabling orchestrated restarts.

## 4. Environments and configuration

Use clearly separated environments:
- local development with synthetic accounts and local-only debug behavior;
- staging with isolated database, credentials, storage and provider sandbox accounts;
- production with unique credentials, restricted access, monitored services and real-user data.

Requirements:
- No production secrets or user data in local/staging by default.
- No local debug OTP or debug response in staging/production.
- Distinct signing keys, DB credentials, storage credentials and webhook secrets per environment.
- Configuration is validated at startup; missing required production values cause safe startup failure, not insecure defaults.
- Environment identity is visible to authorized operators but not exposed in public APIs.
- Provider sandbox/live modes are explicit and cannot be switched by client input.
- Production access requires named owner, purpose, approval and audit.
- Environment parity is documented for runtime versions, extensions, schema migration level and feature flags.

Do not paste secrets into GitHub issues, commits, chat, screenshots or logs. The owner may provide non-secret status evidence such as provider name, runtime version and whether backup automation exists; credential values are never needed.

## 5. DNS, TLS, ingress and network controls

Before production:
- Register/identify a domain and assign an accountable DNS owner; no domain is assumed here.
- Use HTTPS for all public API and provider callback traffic. Redirect HTTP safely or reject it; never accept bearer credentials over plaintext.
- Automate certificate renewal and monitor expiry well before the renewal window.
- Enable modern TLS configurations supported by the chosen platform; disable obsolete protocols and weak cipher suites.
- Configure HSTS only after HTTPS coverage and subdomain behavior are verified.
- Configure trusted proxy headers only for known ingress addresses. Ignore client-supplied forwarded IP headers from untrusted sources.
- Set conservative body-size, upload-size, request-duration, connection and rate limits at ingress and application layers.
- Restrict database and internal service ports to required networks and identities.
- Apply egress controls where practical so a compromised application cannot freely reach arbitrary internal or external destinations.
- Document DNS, certificate and ingress recovery access without placing secrets in repository documentation.

## 6. Application runtime and deployment model

### 6.1 Runtime baseline

The repository currently describes PHP 8.2+ requirements and a Dockerfile using PHP 8.3 CLI. These are source declarations, not proof of deployed runtime. Before launch, select and pin supported PHP/runtime, extension, Composer dependency and base-image versions; define patch cadence and end-of-life review.

The PHP built-in development server must not be assumed to be an appropriate production serving topology. Choose a production web-serving/process model, configure worker/process limits, graceful shutdown, request timeouts and health checks, and document how logs reach the operations system.

Run the application as a non-root identity with a read-only filesystem where feasible, bounded writable temp/cache paths, resource limits and no unnecessary Linux capabilities. Keep database migration credentials separate from runtime credentials.

### 6.2 Release pipeline and artifact provenance

A future release pipeline must:
- build from a reviewed, immutable source commit;
- pin or review CI actions and build dependencies;
- use least-privilege workflow permissions;
- avoid exposing production secrets to pull-request code;
- record source SHA, dependency lock state, build metadata and artifact checksum;
- separate build, approval, signing and deployment privileges;
- preserve prior known-good release artifacts;
- require explicit approval for production deployment and database migrations;
- support staged rollout, health observation and rollback/forward-fix decision.

The current owner hold supersedes this target process: no tests, analysis, app execution, workflow dispatch, APK/AAB build or deployment may be run until the owner explicitly authorizes the verification/release phase.

### 6.3 Deployment sequence

Proposed controlled sequence:
1. Confirm target environment and owner.
2. Review code/configuration and dependency changes.
3. Validate schema compatibility and migration plan without applying it to unidentified databases.
4. Build a provenance-recorded artifact in an authorized phase.
5. Deploy to isolated staging with synthetic data.
6. Verify health, logs, critical flows, rollback and resource behavior under approved QA.
7. Obtain release approval and a maintenance/communication plan.
8. Apply separately approved production migration with backup and rollback/forward-fix plan.
9. Deploy gradually and monitor error/latency/business-integrity signals.
10. Confirm release state and retain the prior artifact for recovery.

Never claim deployment success from a successful source commit or workflow trigger alone.

## 7. Database operations and migrations

- Identify the actual database provider, version, environment and schema state before connecting or changing anything.
- Maintain one ordered, versioned migration history and compare repository schema with the actual target before applying changes.
- Use a dedicated migration role; application runtime roles receive only required DML/EXECUTE permissions.
- Review long locks, table rewrites, index creation, transaction duration, foreign keys and backward compatibility.
- Prefer expand-and-contract changes for app/database compatibility across staged rollouts.
- Back up before high-risk changes and define tested rollback or forward-fix procedures.
- Never use seed/demo SQL against a database that may contain real user data without explicit review.
- Monitor connection count, pool saturation, slow queries, lock waits, deadlocks, replication lag if applicable, storage growth and failed jobs.
- Set connection and statement timeouts; use bounded transactions and retry only safe/idempotent operations.
- Keep financial journals and audit history consistent; database restore procedures must include reconciliation with payment/provider events.
- Do not treat a persistent volume as a backup.

No schema, role, extension, index, migration or database configuration is changed by this contract.

## 8. Background jobs, queues and provider resilience

Where asynchronous work is introduced, use a durable queue/outbox with:
- stable job/event ID and idempotency key;
- explicit queued, processing, succeeded, retryable-failed, terminal-failed and dead-letter states;
- bounded retry with exponential backoff and jitter;
- maximum attempts and age;
- visibility/lease timeout and safe worker recovery;
- poison-message isolation and operator replay controls;
- per-provider concurrency and rate limits;
- correlation ID and privacy-safe diagnostics.

Do not hold a database transaction open during a slow provider request. Use an outbox/inbox pattern to bridge committed business state and external side effects. Verify webhook signatures, event identity, timestamp/replay window and payload binding before processing. Provider timeouts must not mint rewards, mark payments paid, expose private media or silently discard messages.

Define provider-specific degradation:
- SMS outage: explain unavailable OTP delivery and allow safe retry; never expose a debug OTP in production.
- Payment outage: retain pending state, never grant purchase entitlement without verification.
- Push outage: preserve in-app notification state where supported; retry with dedupe.
- Storage outage: keep upload pending or safely failed; do not publish broken attachment references.
- Ad verification outage: keep reward pending; do not award from client callback.
- Realtime outage: fall back to bounded refresh/polling where appropriate without weakening authorization.

## 9. Observability and alerting

### 9.1 Structured logs

Use structured, timestamped logs with severity, service/environment, request or job correlation ID, route class, result category and duration. Redact:
- OTPs, passwords, authorization headers, cookies and full tokens;
- phone/email and private account identifiers unless strictly necessary and access-restricted;
- message bodies, private media URLs and report evidence;
- payment credentials, raw card data, provider secrets and signed callback secrets;
- sensitive query parameters and environment values.

Do not log entire request/response bodies by default. Define access controls, retention and deletion for logs. Audit access to restricted logs.

### 9.2 Metrics and traces

Collect service-level metrics:
- request rate, latency percentiles, status/error rates and saturation;
- PHP worker/process health and memory/CPU;
- DB connections, pool wait, query latency, locks and storage;
- queue depth, oldest job age, retries and dead-letter count;
- OTP delivery/verification outcomes and rate-limit events;
- message/outbox delivery and attachment failures;
- notification delivery and provider response classes;
- ledger reconciliation mismatch, duplicate callback and fulfilment delay;
- storage capacity, upload failures and egress;
- deployment version and restart rate.

Use traces/correlation IDs across API, database transaction boundaries, queues and provider adapters without embedding secrets or message contents.

### 9.3 Alerts and service objectives

Define service-level indicators and objectives before making availability promises. At minimum, establish alerts for:
- public API unavailability and sustained elevated latency/error rate;
- database connectivity, storage exhaustion and connection saturation;
- repeated OTP provider failure or suspicious request spikes;
- growing queue backlog/dead-letter accumulation;
- financial ledger/order/entitlement reconciliation mismatch;
- unusual authorization denials or suspected data exposure;
- backup job failure, missed backup window and certificate expiry;
- unexpected spend, provider quota exhaustion and cost anomalies.

Each alert needs severity, owner, response expectation, escalation path, runbook and suppression policy. Avoid alert fatigue through deduplication and actionable thresholds. Do not claim 24/7 monitoring or response until staffed and evidenced.

## 10. Backup, restore and disaster recovery

### 10.1 Scope

Create a data inventory and backup policy for:
- PostgreSQL data and schema/migration history;
- object storage and media metadata;
- essential configuration and feature flags;
- encrypted operational secrets/keys where the chosen key-management system supports recoverable escrow;
- critical audit and financial records;
- deployment artifacts and release metadata.

Do not copy ephemeral caches, OTPs or unnecessary sensitive content into backups. Define exclusions and retention explicitly.

### 10.2 Backup requirements

- Automated scheduled backups plus appropriate point-in-time recovery/WAL archiving where supported.
- Encrypted backups with keys stored separately from backup objects and access restricted to named recovery roles.
- Off-host/off-account or separate failure-domain copies to reduce single-provider/account loss risk.
- Immutable or deletion-protected retention where supported, with controlled expiry.
- Backup success/failure monitoring, inventory, timestamps, sizes and integrity metadata.
- Documented retention periods based on legal, product and cost requirements; no duration is assumed here.
- Never store backup credentials in the application repository or mobile app.
- Protect exports containing personal data at least as strongly as production.
- Ensure backup copies do not become an unbounded secondary data store; apply approved deletion/expiry policy.

### 10.3 Restore and recovery

A backup is not proven until restoration has been exercised. In an authorized phase:
1. Select an isolated recovery environment.
2. Verify backup identity, integrity, encryption key availability and expected point-in-time.
3. Restore without overwriting production.
4. Verify schema/migration level and critical record consistency.
5. Reconcile financial ledger, orders, provider callbacks, entitlements, account/session revocation and message/outbox state.
6. Validate object-storage references and access controls.
7. Record restore duration, data-loss window, errors and operator.
8. Obtain approval before any production cutover.

Define Recovery Point Objective (RPO) and Recovery Time Objective (RTO) by service criticality and business tolerance; do not invent numerical targets. Payment/ledger integrity, authentication, messaging and media may require different targets. Document dependencies and whether each target is technically and financially achievable.

### 10.4 Disaster scenarios

Runbooks must cover:
- accidental deletion or corrupt migration;
- primary database loss or regional outage;
- leaked database/provider credentials;
- storage object loss or accidental public exposure;
- failed or compromised release;
- provider outage and webhook backlog;
- compromised GitHub or deployment identity;
- billing/ledger discrepancy after restore;
- loss of DNS or TLS certificate control.

A recovery decision must identify incident commander, data-loss window, source of truth, containment state, communication owner and approval authority.

## 11. Capacity, performance and cost governance

Do not select a hosting tier from guesswork. Build a cost model from measured or explicitly assumed workload:
- registered and daily active accounts;
- peak concurrent API requests and realtime connections;
- messages/media uploads per active user;
- average media size, retention and egress;
- database storage, query/connection load and backup growth;
- OTP/SMS volume and country pricing;
- push, payment, ad and observability provider pricing;
- staging, monitoring, backup and recovery overhead.

Define budget alerts and monthly review. Set spending limits or provider quotas where possible. Ensure an exhausted budget cannot silently weaken security, drop financial integrity or expose private data. Prioritize safe degradation and owner notification.

Capacity planning should identify bottlenecks and scaling levers separately: stateless API replicas, worker concurrency, DB connection pooling, indexes, storage lifecycle, CDN/private media delivery and provider rate limits. Do not scale horizontally until session, idempotency, queue and storage state are safe across instances.

Performance goals must be measurable and device/network-aware. Preserve accessibility, reduced-motion settings and low-bandwidth fallbacks. Run load/profile tests only in an authorized, isolated environment after the owner lifts the current hold.

## 12. Operational ownership and runbooks

Assign named roles for:
- infrastructure and DNS/TLS;
- application release and rollback;
- database/migration and restore;
- secrets/key management;
- monitoring/alert response;
- provider integrations;
- financial reconciliation;
- privacy/security incidents and user communications.

Maintain versioned runbooks for deploy, rollback, failed migration, backup verification, restore, secret rotation, certificate renewal, database saturation, queue backlog, provider outage, storage incident, cost spike and account/data deletion propagation.

Each runbook states: trigger, severity, prerequisites, authorized operator, exact safe action, forbidden actions, expected result, verification evidence, rollback/stop condition and escalation route. A runbook does not authorize its execution under the current hold.

## 13. Production readiness gates

Production activation remains NO-GO until evidence supports all relevant gates:

1. Hosting provider, region, environment, owner and public API hostname are identified.
2. Network diagram and trust boundaries are reviewed; internal ports are not publicly exposed.
3. HTTPS, certificate renewal, ingress limits and trusted proxy behavior are confirmed.
4. Production runtime, extensions, process model, non-root execution and patch policy are documented.
5. Secrets are unique, external to Git, access-controlled and rotatable.
6. Actual database identity/schema/migration state and least-privilege roles are confirmed.
7. Backup automation, encryption, off-host retention, expiry and accountable owners are in place.
8. A restore drill provides measured RPO/RTO evidence and reconciliation results.
9. Centralized redacted logs, metrics, traces, alerts and escalation ownership are operational.
10. Queue/outbox retries, dead-letter handling and provider callback verification are defined.
11. Deployment artifacts have provenance, approval, staged rollout and rollback controls.
12. Cost model, budget alerts, quota limits and capacity plan are approved.
13. Identity, session revocation, privacy, moderation and financial contracts are implemented and reviewed.
14. Staging uses synthetic data and is isolated from production.
15. Required integration, security, load, restore and Android device verification occurs only after explicit owner approval.

## 14. Implementation order

1. Obtain non-secret deployment facts and identify accountable infrastructure owner.
2. Decide target hosting/region/domain and estimate monthly operating costs; do not provision under the current hold.
3. Design production ingress, private network, runtime and database trust boundaries.
4. Complete PHP identity/session and secure secret management prerequisites.
5. Select logging/metrics/alerting approach and redact sensitive fields.
6. Approve database migration and backup/retention policy.
7. Implement durable outbox/worker/provider retry patterns as needed.
8. Establish staging, artifact provenance, deployment approvals and rollback plan.
9. Implement encrypted off-host backups and recovery procedures.
10. Run an authorized isolated restore drill and collect actual RPO/RTO.
11. Perform approved security, load, cost and release verification.
12. Obtain explicit production activation approval.

## 15. Explicit non-actions and limitations

- No hosting provider, cloud region, domain, server plan, database vendor, monitoring vendor or backup vendor was selected or contacted.
- No environment, DNS record, TLS certificate, firewall, reverse proxy, server, database, secret, provider or deployment configuration was inspected or changed.
- No source code, schema, migration, workflow or production data was changed.
- No backup was created, downloaded, restored or tested.
- No health probe, network scan, load test, PHP/Composer command, Flutter analysis, test, app execution, workflow dispatch, APK/AAB build or deployment was run.
- No RPO/RTO, uptime, performance, staffing or cost target is claimed as measured or approved.
- This is a design contract only. All operational actions require separate authorization and verified environment details.
