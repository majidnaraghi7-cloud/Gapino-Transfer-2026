# Gapino — Release Candidate Evidence Register and Go/No-Go Governance

Date: 2026-12-26
Branch: design/no-ci-completion
Status: release-governance specification only; no release was prepared or executed.

## 1. Purpose

This register defines the evidence required to decide whether a Gapino release candidate may advance from repository preparation to controlled production rollout. It connects the existing final execution blueprint, work-package map, security/privacy contract, integration/data-ownership contract, infrastructure/recovery contract and UX/accessibility blueprint.

It does not replace those domain contracts. It establishes a single release decision process so that a polished interface, a passing build, or a connected provider cannot individually be mistaken for production readiness.

The current owner hold remains active. This document does not authorize tests, analysis, app execution, backend commands, database changes, provider configuration, workflow dispatch, APK/AAB creation, deployment, production-data operations or public release.

## 2. Release evidence levels

Every capability and release gate must be classified using the following evidence levels. Record the evidence link, commit/version, date, reviewer and known limitations.

| Level | Meaning | What it does not prove |
|---|---|---|
| E0 — Specified | Requirement, design or contract exists | Code exists or behavior works |
| E1 — Implemented in source | Relevant client/server code exists and is reviewed | Provider is configured or service is deployed |
| E2 — Environment configured | Required service, secrets, DNS, TLS, provider and access controls are configured | End-to-end behavior is correct |
| E3 — Integrated | Client, API, database and provider exchange the expected data | Edge cases, security and device behavior pass |
| E4 — Verified | Authorized tests, security checks, restore drills and device validation pass with retained evidence | Real-world rollout is risk-free |
| E5 — Operationally accepted | Monitoring, on-call ownership, support, rollback and incident runbooks are ready | Future changes need no revalidation |

A gate cannot inherit a higher evidence level from a neighboring feature. For example, a successful APK build does not verify OTP delivery, payment settlement, private media access or backup restoration.

## 3. Mandatory release gates

### G0 — Scope, ownership and legal readiness

Required:
- Approved release scope, target markets, supported Android versions and distribution channels.
- Named product owner and accountable technical/release approvers.
- Data inventory, purposes, retention, deletion/export and processor list.
- Terms, privacy notice, community rules, safety/reporting policy and support contact reviewed for the target market.
- Age-appropriate product decisions and ad/content controls approved.
- Third-party SDK/provider licenses, store declarations and required disclosures reviewed.
- Clear separation of enabled, preview, local-only and unavailable features.

Block release if:
- A material data purpose or provider is unknown.
- The UI promises a capability that is not implemented.
- Required policy, ownership or support accountability is absent.

### G1 — Identity, authentication and session safety

Required:
- One approved account identity model across Flutter, PHP and Supabase.
- Explicit separation of PHP JWT and Supabase Auth credentials.
- Secure token storage, expiry, server-side revocation, logout and account-switch behavior.
- OTP delivery, rate limits, replay protection, recovery and account-link collision handling.
- Staff/admin authorization enforced server-side, not by client flags.
- Evidence for unauthorized, expired, malformed and cross-account requests.

Block release if:
- Credentials are accepted by the wrong service.
- A logged-out/revoked session remains authorized.
- Account linking can silently merge or expose accounts.
- Client-controlled role or ownership fields grant authority.

### G2 — Data, privacy and database integrity

Required:
- A per-domain source-of-truth and writer matrix.
- Reconciled schema/migration baseline and reviewed rollback plan.
- Effective grants, RLS, function ACL and Storage policies reviewed together.
- Private data access, account deletion/export and retention behavior verified.
- Backup encryption, off-host separation, restore ownership and successful restore evidence.
- No unresolved critical/high data exposure or destructive migration risk.

Block release if:
- Two systems can independently write the same authoritative record without reconciliation.
- Private data is accessible without the intended identity/relationship checks.
- No usable backup/restore path exists.
- Migration state or production schema is unknown.

### G3 — Messaging, social graph and media

Required:
- Server-authoritative conversation, membership, block and visibility checks.
- Stable pagination, message idempotency, bounded offline outbox and account isolation.
- Clear queued/sent/delivered/read semantics based on actual evidence.
- Private media upload/download grants, file constraints and cleanup.
- Push token registration/revocation and notification privacy behavior.
- Group/channel roles, invitation and ownership transfer controls where enabled.
- YOU & ME discovery/follow/content is server-backed or clearly marked preview/local-only.

Block release if:
- One account can send another account's queued messages.
- Block/privacy rules can be bypassed through search, messages, media, notifications or deep links.
- A local draft or sample record is presented as published/server-saved.
- Private media can be fetched through public or transferable long-lived links.

### G4 — Gold, rewards, store, payment and advertising

Required:
- One authoritative ledger and reconciled balance projection.
- Atomic/idempotent credit, debit, reward claim and purchase operations.
- Payload-bound idempotency, concurrency protection and immutable transaction history.
- Verified payment provider callbacks, refund handling and reconciliation.
- Server-side reward eligibility and provider verification for rewarded ads.
- Clear pricing, currency, renewal, refund and entitlement semantics.
- Advertiser verification, campaign moderation, billing, disclosure and complaint handling.

Block release if:
- Client input can create currency or alter authoritative price/score.
- A replay or concurrent request can double-credit/debit.
- Payment outcome is inferred from a client callback or animation.
- Checkout is still unavailable (for example, HTTP 501) while the UI advertises active purchase.
- Sponsored content cannot be identified or reported.

### G5 — Games and progression

Required:
- Approved scope limited to Mind Room and Brain Arena unless separately authorized.
- Fixed question bank, stage transitions, retry and endless-mode semantics reviewed.
- Score, XP and Gold kept distinct.
- Local opponent simulation clearly labeled; do not imply real multiplayer.
- Checkpoint persistence and account ownership defined.
- Server validation for any reward or competitive ranking that affects shared value.

Block release if:
- A local score or animation directly grants spendable Gold.
- Progress can be attributed to the wrong account.
- Legacy/duplicate game routes expose inconsistent rules.
- Competitive claims exceed the actual multiplayer implementation.

### G6 — UX, accessibility and client quality

Required:
- Every shipped route has loading, empty, offline/stale, error, permission and success states as applicable.
- Persian RTL, mixed-script identifiers, dynamic text scaling and small-screen layouts reviewed.
- Contrast, semantics, focus order, touch targets and screen-reader labels reviewed.
- System and in-app reduced-motion settings respected.
- Motion/background rendering profiled on representative low-, mid- and high-tier devices after authorization.
- No false success for queued messages, pending payments, rewards or moderation.
- Crash-free and performance acceptance thresholds defined before measurement.

Block release if:
- A core task is inaccessible or unusable at supported text/display settings.
- Error states lose user content or falsely confirm completion.
- Continuous animation cannot be reduced or causes unacceptable device load.

### G7 — Infrastructure and operational readiness

Required:
- Production topology, DNS, TLS, ingress, runtime, secrets and network boundaries documented.
- Separate development/staging/production environments and access controls.
- Health/readiness checks, structured redacted logs, metrics, alert routing and dashboards.
- Capacity assumptions, rate limits, abuse protection and cost alerts.
- Encrypted backups, restore drill, RPO/RTO, incident commander and escalation contacts.
- Deployment, rollback, migration and emergency-disable runbooks.
- On-call and customer-support ownership.

Block release if:
- No verified production host/API or database is available.
- Secrets are stored in source or client assets.
- No alert/incident owner or recovery route exists.
- A release cannot be rolled back or safely disabled.

### G8 — Store and release artifact integrity

Required:
- Authorized release build from a reviewed commit and controlled workflow.
- Correct application ID, versioning, signing key custody and artifact provenance.
- Launcher icon, screenshots, app name, privacy disclosures and store listing reviewed.
- Permissions and SDK declarations match actual behavior.
- Release artifact checksum, source commit, build log and approver retained.
- Staged rollout and rollback/stop criteria prepared.

Block release if:
- Signing credentials or release artifact provenance are uncertain.
- Store declarations do not match app behavior.
- Build came from an unreviewed branch or commit.
- No staged rollout/stop mechanism exists.

## 4. Release decision record

Every candidate requires a signed decision record with:
- Candidate version and source commit.
- Target channel, region and cohort.
- Gate-by-gate E0–E5 status and evidence links.
- Open issues with severity, owner, mitigation and due date.
- Security/privacy exceptions, explicit expiry and approving authority.
- Data migration plan, backup reference and rollback conditions.
- Monitoring dashboard and alert owner.
- Support readiness and incident escalation.
- Decision: NO-GO, CONDITIONAL-GO or GO.
- Names/roles and timestamp of required approvers.

A conditional approval must list exact conditions, deadline and automatic stop criteria. “Known issue” is not an adequate waiver for account compromise, private data exposure, financial corruption, unsafe content handling or unrecoverable data loss.

## 5. Staged rollout model

Only after all mandatory gates reach the required evidence level:

1. Internal staff cohort with production-like configuration and synthetic/test accounts.
2. Closed external cohort with explicit feedback and support coverage.
3. Small percentage rollout with active monitoring and a stop switch.
4. Gradual expansion only after the observation window and error budgets are met.
5. Full availability only after operational acceptance and store/provider compliance.

For each stage, define:
- minimum observation duration;
- crash/error/latency thresholds;
- auth/OTP delivery and session failure thresholds;
- message delivery/outbox backlog thresholds;
- payment reconciliation mismatch threshold (must be zero unexplained);
- report/moderation queue age and abuse signals;
- infrastructure saturation and cost thresholds;
- customer-support response capacity;
- who can halt rollout and who can authorize resume.

Do not choose numeric thresholds after seeing results. Agree them before the cohort starts.

## 6. Stop, rollback and incident triggers

Immediately pause rollout or disable the affected capability when evidence indicates:
- account takeover, session revocation failure or cross-account data exposure;
- private media, profile, message or report evidence exposure;
- unexplained Gold/ledger mismatch, duplicate charge or unauthorized purchase;
- data corruption, migration mismatch or restore failure;
- message queue cross-account leakage or uncontrolled duplicate delivery;
- severe crash/ANR or widespread inability to sign in;
- moderation bypass, coordinated abuse or unsafe content exposure;
- secrets compromise or unauthorized staff access.

Rollback must not blindly reverse irreversible financial or user-generated data. Prefer forward-fix or feature-disable where data rollback could cause loss. Preserve audit evidence and notify affected parties under the approved incident plan.

## 7. Release dependency order

The minimum dependency sequence is:

1. Resolve ownership decisions: identity, data writers, provider choices and target market.
2. Establish infrastructure and safe deployment/backup foundation.
3. Stabilize identity, sessions, OTP and account recovery.
4. Enforce profile privacy, discoverability, block and account lifecycle.
5. Complete messaging, media, offline delivery, push and realtime.
6. Complete groups, YOU & ME publishing/discovery and moderation.
7. Complete ledger, store, payments, rewards and ad operations.
8. Complete game progression and reward validation.
9. Complete UX/accessibility/localization and performance review.
10. Run authorized integrated/security/device/restore validation.
11. Prepare store artifact, controlled rollout and operational handover.

Some design and source work can proceed in parallel, but integration gates must respect these dependencies. A downstream screen must not activate a server-dependent action before its upstream identity, authorization and data ownership contracts are operational.

## 8. Required evidence register template

For each gate, maintain one row with:
- Gate ID and requirement ID.
- Capability and risk class.
- Current evidence level (E0–E5).
- Repository path/commit or environment evidence.
- Verification method and date.
- Reviewer and approver.
- Result and limitations.
- Open issue and owner.
- Next evidence required.
- Release-blocking flag.

Do not infer E2 from a configuration file, E3 from a route existing, E4 from a successful build, or E5 from a monitoring dashboard screenshot alone.

## 9. Current evidence boundary

Existing repository contracts document significant design and source groundwork, but they also explicitly record unresolved external facts: production hosting/domain/database, TLS/secrets, SMS provider, push provider, payment/ad providers, backup/restore drills, monitoring and operational staffing are not established by repository files alone. The PHP backend is documented as a development foundation, not production-approved. The checkout route is documented as unavailable (501). These findings must be rechecked only through authorized, read-only evidence and later approved operational work.

This document does not claim that any release gate has passed. No live environment was queried or changed for this document.

## 10. Explicit non-actions

- No source code or assets changed.
- No database, RLS, ACL, Auth, Storage, provider or production configuration changed.
- No secrets or credentials requested or handled.
- No tests, analysis, app execution, PHP/Composer commands, profiling or restore drill performed.
- No workflow dispatch, APK/AAB build, deployment, store submission or rollout performed.
- `main` remains untouched; this is documentation for `design/no-ci-completion` only.
- The owner's current execution hold remains active.

## 11. Related authoritative documents

- `docs/GAPINO_FINAL_EXECUTION_BLUEPRINT.md`
- `docs/EXECUTABLE_WORK_PACKAGES_AND_FILE_MAP.md`
- `docs/PROJECT_COMPLETION_INVENTORY.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/INFRASTRUCTURE_DEPLOYMENT_OBSERVABILITY_BACKUP_AND_RECOVERY_CONTRACT.md`
- `docs/COMPLETE_UX_STATES_ACCESSIBILITY_RTL_AND_VISUAL_CONSISTENCY_BLUEPRINT.md`
- `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md`
- `docs/MARKETPLACE_GOLD_PAYMENTS_REWARDS_AND_ADVERTISING_DELIVERY_BLUEPRINT.md`
- `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`

---
End of release candidate evidence and go/no-go governance.
