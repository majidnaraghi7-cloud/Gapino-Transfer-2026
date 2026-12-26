# Gapino — WP-38 Unified Final QA, Defect Register and Single APK Gate

Date: 2026-12-26
Branch: design/no-ci-completion
Status: future verification protocol only. QA and build have NOT started.

## 1. Owner-requested sequence

The requested completion condition is:
1. Finish all remaining implementation, integration, provider/environment readiness, documentation and source review.
2. Freeze the release-candidate source and dependencies.
3. Start one coordinated end-to-end QA campaign.
4. Record every failure in one consolidated defect register.
5. Fix defects in prioritized batches, linked to their original failures.
6. Retest each fix and run full regression after integration.
7. Only after all mandatory gates pass, create one final Android APK from the approved frozen commit.

This is a conditional future plan, not permission to start tests or builds now. The existing hold remains active until remaining work is demonstrably complete and the owner explicitly opens the final QA gate.

## 2. Definition of remaining work complete

The QA gate opens only when evidence confirms:
- Every approved feature is implemented or explicitly excluded from release scope by the owner.
- No local-only, preview, unavailable or provider-dependent capability is represented as live.
- Authentication, secure token storage, authenticated bootstrap, logout, account switching and server-side session lifecycle are implemented.
- Messaging, offline queue, retry, pagination, attachments/media, privacy checks and account/session isolation are integrated.
- Profile, YOU & ME, follow/block, discoverability, stories/feed and groups are server-backed where promised, with server-side authorization.
- Reports, moderation, appeals, support and staff authorization have functional and auditable paths.
- Gold, rewards, store, payment and advertising are integrated with authoritative controls or disabled/clearly scoped out.
- Both approved games have consistent progression, persistence and score/reward boundaries; local opponents are not presented as live multiplayer.
- Navigation, page states, Persian RTL, accessibility, reduced motion, logo/icon, assets and themes have source-level review.
- Hosting, database baseline, DNS/TLS, secrets, SMS, push, media, payment/ad providers, monitoring, backup and restore are confirmed for every included capability.
- Security/privacy, data ownership, retention, support, legal/store disclosures and rollback plans are complete.
- No unresolved release-blocking dependency or unowned high/critical issue remains.
- A specific commit is selected and frozen; workflow triggers and signing/artifact custody are reviewed.

A document or UI screen alone does not satisfy implementation or integration.

## 3. Unified QA campaign

QA-00 — Candidate freeze and environment inventory
- Record candidate commit, branch, dependency lockfiles and app version.
- Confirm source state, approved test environment, Android device/OS matrix, API endpoints and provider test accounts.
- Confirm backups and rollback for test data; use synthetic accounts, not destructive production tests.

QA-01 — Static and dependency checks
- Flutter analysis and dependency compatibility.
- Android manifest, permissions, package ID, signing configuration and asset references.
- PHP syntax/static checks and dependency audit where applicable.
- Secret scanning and environment separation; retain complete logs and tool versions.

QA-02 — Authentication and account lifecycle
- OTP issue, delivery, expiry, replay/rate limits and errors.
- Secure credential storage and legacy migration.
- Session restore, /v1/me validation, expiry, revocation, logout and account switching.
- Unauthorized, malformed and cross-account requests.
- Verify stale asynchronous responses and outbox items cannot cross session boundaries.

QA-03 — Messaging, media and social privacy
- Online send/receive, ordering, idempotency, pagination and duplicate handling.
- Offline queue, reconnect, retry, permanent failure, cancellation and logout.
- Attachments: type/size constraints, private upload, authorization, expiry and cleanup.
- Block/privacy precedence across search, profile, messages, media, notifications and groups.
- YOU & ME publication, drafts, audience and follow state; distinguish local drafts from server-confirmed content.

QA-04 — Groups, moderation and support
- Membership, roles, invitations, posting permissions and ownership changes.
- Report intake, moderator queues, evidence access, decisions, appeals and audit history.
- Staff RBAC and permission-bypass attempts.
- Support ticket lifecycle and account recovery.

QA-05 — Gold, rewards, payments and ads
- Ledger invariants, idempotency, concurrency, refunds and reconciliation.
- Reward eligibility and duplicate/replay protection.
- Payment callbacks and failure/reversal states.
- Ad disclosures, consent, campaign review, pause and complaint paths.
- Verify client-side state cannot mint authoritative value.

QA-06 — Games and progression
- Question-bank integrity, stage transitions, retry and endless mode.
- Score semantics, checkpoint persistence and account ownership.
- XP/Gold separation and server-side reward validation.
- Label local opponent simulation accurately.

QA-07 — UX, accessibility and device behavior
- Every route: loading, empty, offline/stale, error, permission and success.
- Persian RTL, mixed-script text, dynamic type, small screens and touch targets.
- Screen-reader labels, focus order and contrast.
- Reduced-motion behavior and animation/performance on representative devices.
- Launcher icon, splash, assets, themes and creator attribution.

QA-08 — Security, recovery and release operations
- Authorization matrix and cross-account access tests.
- Rate limits, abuse cases, logging/redaction and secrets handling.
- Backup restore drill and documented result.
- Monitoring/alerts, incident escalation, feature disable and rollback readiness.
- Store declarations and release artifact integrity review.

## 4. Consolidated defect register

Every observed failure must be captured in one table, not scattered across chat messages.

| Field | Required content |
|---|---|
| Defect ID | Stable ID, e.g. GAP-QA-0001 |
| Test ID | Exact case that exposed it |
| Feature/gate | Auth, messaging, media, social, games, Gold, UX, operations |
| Environment | Device/OS, build, backend and provider environment |
| Reproduction | Minimal deterministic steps |
| Expected result | Contractually correct behavior |
| Actual result | Observed behavior and evidence/log reference |
| Severity | S0 blocker, S1 critical, S2 major, S3 minor, S4 cosmetic |
| Priority | P0–P3 and rationale |
| Root cause | Confirmed cause or explicitly unknown |
| Owner | Responsible implementation owner |
| Fix commit | Exact commit containing correction |
| Retest | Pass/fail, date and evidence |
| Regression scope | Related features requiring recheck |
| Status | New, triaged, in progress, fixed, retest, closed, accepted exception |

Severity:
- S0 — Release blocker: account/data compromise, cross-account exposure, unrecoverable data loss, financial ledger corruption, signing/secret compromise or severe safety/privacy failure.
- S1 — Critical: core authentication, messaging, payment, recovery or a major promised feature unusable with no safe workaround.
- S2 — Major: significant feature or device cohort impaired; safe workaround may exist.
- S3 — Minor: limited defect with low impact.
- S4 — Cosmetic: visual polish issue without functional/accessibility impact.

No S0/S1 defect may be waived for full release. S2 exceptions require explicit owner approval, documented impact and safe workaround. Accessibility, privacy and security defects must not be mislabeled cosmetic.

## 5. Fix and retest policy

- Triage all defects before broad fixes.
- Fix root causes and dependency areas, not isolated symptoms.
- Group related defects into coherent batches while preserving one defect ID per failure.
- Every fix references the defect ID and source commit.
- Retest the original failing case and all affected regression cases.
- Shared auth/API/database/session changes expand regression to dependent domains.
- Keep the candidate frozen except for approved defect-fix commits; record every new commit.
- Do not close a defect based only on code inspection; require retest evidence.
- Any new S0/S1 returns the candidate to NO-GO and triggers expanded review.

## 6. Final regression and single APK build

After fixes:
1. Run the full agreed regression suite against the final candidate.
2. Confirm all S0/S1 defects are closed and remaining exceptions approved.
3. Confirm mandatory release gates have evidence and owners.
4. Freeze and identify the exact final commit.
5. Obtain explicit owner authorization for the one final build.
6. Run the approved Android APK workflow once from that commit.
7. Retain workflow logs, artifact checksum, version, signing provenance and commit link.
8. Inspect and install/launch the artifact on the agreed Android device matrix.
9. If signing, install, launch or critical smoke checks fail, record a defect and return to fix/retest; do not claim success.
10. Do not create speculative APKs during implementation. A replacement build requires a documented release-blocking failure and recorded decision.

A successful APK build alone is not production release approval. Store submission and rollout remain separate approvals.

## 7. Go/No-Go checklist

- [ ] All implementation completion conditions are evidenced.
- [ ] All mandatory QA gates have recorded results.
- [ ] No open S0/S1 defects remain.
- [ ] S2 exceptions are explicitly approved and documented.
- [ ] Full regression passes on the frozen commit.
- [ ] Security/privacy, data integrity and recovery evidence are accepted.
- [ ] Android artifact is built from the approved commit and passes install/launch checks.
- [ ] Artifact checksum, logs and signing provenance are retained.
- [ ] Support, monitoring, incident and rollback owners are ready.
- [ ] Owner signs the final GO decision.

## 8. Current state and explicit non-actions

Current state: NOT READY TO START FINAL QA.

The current project inventory still records significant implementation and external-service work as outstanding. This document defines the requested future consolidated process only.

No tests, analysis, runtime execution, database operation, provider configuration, workflow dispatch, APK/AAB build, deployment or store submission was performed by WP-38. The owner's existing hold remains active until remaining work is demonstrably complete and the owner explicitly opens the QA gate.
