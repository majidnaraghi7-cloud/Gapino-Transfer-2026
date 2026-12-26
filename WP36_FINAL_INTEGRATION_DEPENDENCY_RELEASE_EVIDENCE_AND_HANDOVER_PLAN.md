# Gapino — WP-36 Final Integration, Dependency, Release Evidence and Handover Plan

## 1. Purpose and status

WP-36 consolidates WP-00 through WP-35 into a controlled integration and eventual release plan. It does not declare the product complete or release-ready. Existing documents are design/evidence artifacts; implementation and production verification remain separate gates.

## 2. Workstream dependency map

| Workstream | Depends on | Exit evidence required |
|---|---|---|
| A0 Identity/config/session | WP-00/01/21/24/25/26 | HTTPS config, PHP session authority, secure storage, revocation |
| B Messaging/offline | A0, WP-15/27/28 | authorized history/send, durable outbox, idempotency, recovery |
| C Profile/social | A0, WP-03/18/22/29 | privacy DTOs, consent, follow/block, discovery controls |
| D Groups/moderation | A0, B/C, WP-04/20/30/35 | roles, membership, reports, moderation and appeals |
| E Media/notifications/realtime | A0, B/C/D, WP-07/16/31 | private media grants, device consent, durable inbox, provider evidence |
| F Commerce/marketplace | A0, WP-05/17/19/32 | canonical ledger, signed callbacks, refunds, reconciliation |
| G Games/loyalty | A0, F, WP-06/19/33 | practice recovery, competitive validation, reward integrity |
| H UX/accessibility | all product surfaces, WP-08/34 | route/device evidence, RTL, accessibility and reduced motion |
| I Support/security/privacy | all trust surfaces, WP-20/21/22/35 | staffed workflows, RBAC, audit, rights and incident runbooks |
| J Infrastructure/operations | WP-26 and all services | TLS, secrets, monitoring, jobs, backups and restore evidence |
| K Release governance | A0–J | signed evidence register, artifact provenance, go/no-go and rollback |

Design can progress in parallel; shared code, schema, router and deployment changes must be serialized through change control.

## 3. Release evidence levels

- E0: requirement and policy defined.
- E1: source implementation inspected.
- E2: automated contract/unit/integration evidence.
- E3: device/provider/staging evidence.
- E4: operational, security, privacy and recovery evidence.
- E5: signed release decision and staged rollout evidence.

A document or code path alone cannot satisfy E2–E5. No gate is automatically promoted by this plan.

## 4. Mandatory release gates

1. Product scope, target markets, age/safety and legal review.
2. Identity/session and recovery.
3. Data ownership, privacy, retention and rights.
4. Messaging, social, groups and media authorization.
5. Gold, payment, marketplace and advertising integrity.
6. Games, competition and reward integrity.
7. UX, accessibility, RTL and performance.
8. Infrastructure, monitoring, backup and restore.
9. Support, moderation, incident response and staffing.
10. Signing, store metadata, artifact provenance, staged rollout and rollback.

## 5. Integration sequence

- Freeze API contracts and ownership decisions.
- Implement shared transport/session foundation.
- Integrate one domain at a time behind stable repositories.
- Use expand/contract migrations and backward-compatible clients.
- Add observability and support workflows before enabling high-risk features.
- Run automated tests only after user explicitly lifts the current hold.
- Conduct staging/provider/device validation only with explicit environment and test-data approval.
- Build signed release artifact only after separate authorization.
- Start staged rollout with monitored stop criteria.

## 6. Change-control protocol

For every source change: fetch current file and SHA; map dependents; define exact patch and rollback; change one coherent package; re-fetch and inspect diff; update inventory; record commit and evidence. Do not combine unrelated shared-file edits. Never push to `main` without explicit approval. Inspect workflow triggers before any commit; do not dispatch workflows under the current hold.

## 7. Rollback and stop conditions

Stop rollout on identity/session leakage, cross-account data exposure, unauthorized private content, ledger mismatch, duplicate financial/reward issuance, unsafe moderation failure, data-loss risk, critical crash/availability issue or failed restore. Rollback must preserve financial audit and avoid replaying accepted messages/orders.

## 8. Handover package

Before release, produce:
- Final source and dependency manifest.
- API and data ownership register.
- Migration/rollback inventory.
- Security/privacy threat review.
- Provider/environment inventory.
- Test and device evidence with exact versions.
- Backup/restore and incident runbooks.
- Support/moderation staffing and escalation map.
- Store artifact hashes/signing custody.
- Signed go/no-go and staged rollout record.

## 9. Explicit current status

The following are not established by this planning package: production host/domain/TLS, deployed database ownership, SMS/push/media/payment providers, full server-backed social/group features, complete support/moderation staffing, restore drill, passing tests, signed artifact or store approval. Do not present Gapino as production-ready on the basis of documentation.

## 10. Explicit non-actions

No source, schema, user data, provider, secret, production setting, workflow, build artifact, test result, deployment or store submission is changed or created. Current test/execution/build/database hold remains in force.