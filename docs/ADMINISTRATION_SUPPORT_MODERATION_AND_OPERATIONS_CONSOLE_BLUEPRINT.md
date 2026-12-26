# Gapino — Administration, Support, Moderation and Operations Console Blueprint

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only operational blueprint; no management capability is activated by this document.

## 1. Purpose and fixed boundaries

This blueprint reconciles the security/trust contract, reporting/blocking static review, account recovery/support contract, infrastructure operations contract, group/community contract and Gold/advertising contract into one controlled operating model for Gapino.

It defines the future administration console and its backend authority boundaries: user/account operations, reports and appeals, community moderation, advertiser review, financial support and reconciliation, operational monitoring, audit and incident response.

Preserve the approved navigation layout and all existing placements, especially Messaging and YOU & ME. The management screen currently communicates that several controls are inactive; keep them visibly unavailable until the complete server-side capability and operational process is implemented. Do not make a disabled UI look functional.

The project owner's hold remains active: no tests, Flutter analysis, app execution, PHP/Composer commands, database writes/migrations, workflow dispatch, APK/AAB build or deployment. This is documentation-only.

## 2. Current evidence and limitations

Static repository reviews establish:
- A `reports` table exists, but the reviewed PHP API has no end-to-end report intake, moderator queue, decision or appeal workflow.
- The users table's `is_admin` flag is not a complete staff authorization system. The inspected routes do not establish a centralized admin capability boundary.
- Platform account suspension (`users.is_blocked`) is distinct from user-to-user block relationships; the latter and its API were not established in the inspected schema/routes.
- The ManagementPage labels advertising review, reports/violations, group/channel management and user/access management as inactive.
- A support/account recovery contract exists, but the inspected application does not establish a complete operational case queue with staff assignment, internal notes, SLA tracking and audited resolution.
- The PHP backend is documented as a development foundation, not a production-approved monitored deployment.
- Wallet, purchase, rewards, ad campaign and payment domains are not proven to be integrated into one authoritative operational system.

These are static repository observations. They do not prove deployed service state, staffing, legal compliance or runtime security.

## 3. Operating principles

1. **Server-enforced authority:** hiding controls in the console is not authorization. Every privileged action is checked server-side.
2. **Least privilege:** staff see only the data and actions required for their role and assigned case.
3. **Purpose limitation:** support, moderation, security, finance and advertising review are separate purposes and permission scopes.
4. **Separation of duties:** high-impact actions require a second approver where practicable.
5. **Evidence integrity:** preserve provenance, timestamps, access history and decision rationale; do not silently rewrite evidence.
6. **Data minimization:** do not expose private messages, contact details, identity documents or payment credentials by default.
7. **Due process:** users receive understandable notices and an appeal route for significant restrictions, subject to safety/legal constraints.
8. **Proportionality:** distinguish a report, temporary safeguard, warning, feature restriction and account suspension.
9. **Transparency:** distinguish pending, under review, approved, rejected, reversed and unavailable states.
10. **Accessibility:** staff and user-facing flows must support keyboard/screen-reader use, RTL Persian text and reduced motion.

## 4. Staff identity, roles and capability model

Do not use a client-supplied `is_admin` boolean as the authorization model. Staff accounts require strong authentication, session revocation, named identity, role assignment, and auditable access.

### 4.1 Proposed role families

| Role | Permitted scope | Explicitly excluded |
|---|---|---|
| Support agent | Assigned support cases, limited account metadata, approved recovery workflow | Read private message bodies by default; change wallet; approve own escalations |
| Senior support | Escalated cases, supervised recovery and support quality | Unreviewed financial adjustments or permanent moderation |
| Moderator | Assigned reports, relevant content evidence, warnings and scoped content actions | Payment credentials, wallet adjustment, staff role management |
| Safety lead | High-risk cases, appeals, policy decisions and moderator oversight | Direct production secret access |
| Community manager | Group/channel metadata, membership and community-level actions | Private direct-message access without a case-specific legal/safety basis |
| Advertising reviewer | Campaign creative, destination, advertiser verification status and review history | Wallet ledger mutation or self-approval of own campaign |
| Finance operator | Orders, ledger references, provider verification and reconciliation cases | Change moderation outcomes or approve own adjustment |
| Finance approver | Approve/reject proposed adjustments and refunds under policy | Initiate and solely approve same high-impact action |
| Security/operations | Redacted logs, incidents, service health, access revocation | Routine browsing of private user content |
| Auditor/read-only | Scoped audit and compliance evidence | Mutations and content moderation |
| Super-admin | Staff role lifecycle and emergency access under dual control | Routine use without reason, approval and audit |

Roles are capability bundles, not broad trust labels. Add scoped attributes: assigned queue, region/jurisdiction where needed, product area, case sensitivity and time-bounded elevation.

### 4.2 Authorization requirements

- Every request derives staff identity from a verified server session.
- Check role, capability, object scope, case assignment, action state and step-up authentication where required.
- Deny by default when role, scope or target is unknown.
- Staff cannot grant themselves roles, widen their own scope or approve their own high-impact actions.
- Emergency access is time-limited, reason-coded, notified to security owner and reviewed after use.
- Remove staff sessions and provider credentials promptly on role removal or departure.
- Do not expose unrestricted impersonation. If a supervised “view as user” diagnostic is ever approved, it must be read-only, masked, time-limited and explicitly disclosed in audit logs.

## 5. Console information architecture

The console should be a separate staff-only application surface, not a hidden set of ordinary user routes. Proposed areas:

1. Overview and operational alerts.
2. User/account lookup with privacy-safe search.
3. Support case queue and recovery workflow.
4. Reports, moderation decisions and appeals.
5. Groups, channels, communities and public pages.
6. Advertiser onboarding and campaign review.
7. Orders, wallet references and reconciliation cases.
8. Service health, provider queues and incident records.
9. Staff, roles, access reviews and audit search.
10. Policy/configuration reference and runbooks.

Each list/detail page must have loading, empty, error, permission-denied and stale-data states. Do not show a button unless its server capability is available. Use explicit confirmation for irreversible or high-impact actions, with a reason and a clear consequence summary.

## 6. User and account operations

### 6.1 Search and privacy

- Search by exact account ID or a privacy-reviewed exact identifier; do not provide unrestricted bulk phone/email enumeration.
- Apply role- and case-scoped field masking. Default result rows show minimum metadata.
- Require a reason/case reference before revealing restricted contact or security data.
- Log query actor, purpose, scope, timestamp and fields revealed without copying sensitive values into audit text.
- Rate-limit searches and detect unusual staff browsing patterns.
- Never expose password, OTP, access/refresh tokens, secret answers or full payment credentials.

### 6.2 Account action model

Separate:
- user-to-user block;
- user mute;
- group/channel removal;
- feature-specific restriction;
- temporary platform suspension;
- permanent platform termination;
- account recovery hold;
- account deletion request;
- security session revocation.

Each action has a defined reason taxonomy, actor, scope, start/end time, evidence/case link, notification policy, appealability and reversal path. A user block is not a platform suspension. A report is not a finding. A suspension must not silently delete user data.

### 6.3 Recovery and identity changes

Support agents follow the dedicated account recovery contract. Staff must not manually change a phone number, merge identities, bypass OTP or transfer account ownership based only on chat claims. High-risk identity changes require step-up proof, conflict checks, cooling-off/notification policy and second-person review where specified.

## 7. Reports, moderation and appeals

### 7.1 Intake

Provide contextual report actions for profiles, messages, group/channel content, comments, stories, ads and other supported objects. Intake:
- identifies exactly one target object type and ID;
- checks reporter access to the target and current visibility;
- validates reason/category and optional user-provided explanation;
- rate-limits duplicate/abusive submissions;
- returns a private report reference;
- does not reveal other reporters or internal review notes.

Do not require the reporter to disclose unnecessary personal information. A report is a signal for review, not proof.

### 7.2 Case lifecycle

Proposed states:
`submitted → triaged → assigned → investigating → action_pending_approval → resolved`
Alternate states: `duplicate`, `insufficient_information`, `no_violation`, `escalated`, `appealed`, `reopened`, `closed`.

Every transition records actor, timestamp, previous/new state, reason code and case version. Assignment and state transitions are concurrency-safe. Duplicate reports may be linked to one parent case while preserving individual reporter references and privacy.

### 7.3 Evidence handling

- Capture only the minimum relevant content and metadata needed to assess the report.
- Preserve object ID, author ID, event timestamps, content version and visibility context.
- Restrict raw evidence to assigned staff; default case lists show redacted summaries.
- Never make private direct messages broadly searchable for moderators. Access to private message evidence must be target-specific, purpose-limited, policy-approved and audited.
- Define evidence retention and legal-hold exceptions in the data lifecycle policy.
- Keep internal notes separate from user-visible resolution messages.
- Do not let staff alter or delete original evidence; corrections are appended as annotations.

### 7.4 Decisions and sanctions

Possible outcomes include no action, guidance, warning, content visibility restriction, content removal, feature restriction, temporary suspension and permanent termination. Each outcome must map to policy, scope, duration, notification and appeal rules. Use the least restrictive effective action.

High-impact sanctions require a second reviewer. Emergency temporary safeguards may be applied under a documented narrow policy, then reviewed promptly. Staff must not invent sanctions or use free-form unbounded account controls.

### 7.5 Appeals

- Provide an accessible appeal path for appealable decisions.
- Route appeal to a reviewer who did not make the original decision where practicable.
- Preserve original decision and evidence; appeal creates a new linked event.
- Return a concise reasoned outcome and next available step.
- Define appeal time windows and exceptions transparently.
- Never promise reversal or reveal protected reporter identities.

## 8. Support operations

### 8.1 Ticket lifecycle

Proposed states:
`new → triaged → assigned → waiting_for_user / waiting_for_provider → in_progress → resolved → closed`.
Reopen creates a new event and preserves prior history.

A case includes category, severity, user reference, channel, assigned team/agent, SLA target, status, permitted attachments, related account/order/report references, public replies, private notes and audit events.

### 8.2 Data boundaries

- Support staff see only the account data necessary for the case.
- Do not request passwords, OTPs, full card details or session tokens.
- Attachments are malware-scanned and access-controlled before staff viewing.
- Internal notes are never included in user exports or public replies.
- Separate account recovery from ordinary support; apply stronger identity proof.
- Use templates for common outcomes but require human review for account lock, identity conflict, financial dispute and safety-critical cases.

### 8.3 Service levels

Define severity-based response targets only after staffing and support hours are known. Do not advertise a 24/7 response promise without staffed coverage. Track first response, time to resolution, reopen rate and aging by category, not by exposing private case content in general dashboards.

## 9. Group, channel and community operations

Moderation tools operate on server-authoritative membership and role records. Support:
- view object metadata and current owner/moderators;
- review reported posts/comments/media;
- remove content within authorized scope;
- restrict posting or invitations for a defined duration;
- remove or restore membership under policy;
- transfer ownership through an explicit, confirmed and audited workflow;
- archive/close an object under its lifecycle contract.

Do not let community managers read private direct messages by default. Group-level moderation must respect the defined shared-space policy when two members block one another. Owner transfer cannot leave an active object ownerless. All role and membership changes re-check current server state and use concurrency-safe transitions.

## 10. Advertising review and advertiser operations

Separate advertiser account verification, creative review, campaign approval, billing and ad delivery.

Review checklist:
- advertiser identity/eligibility and authorization;
- creative rights and destination ownership;
- clear sponsored labeling;
- prohibited/restricted category policy;
- deceptive claims, impersonation, scams and unsafe destinations;
- age-appropriate content and privacy-safe targeting;
- campaign schedule, placement, frequency cap and budget;
- destination changes after approval trigger re-review.

Campaign states follow the monetization contract. Advertisers cannot approve their own campaigns or edit immutable review evidence. Rejection includes a reason category and appeal path. Pausing an unsafe campaign must be fast, auditable and reversible only by an authorized reviewer.

## 11. Financial support and controlled adjustments

The console may display financial case references and read-only order/ledger details to appropriately scoped finance staff. It must not expose payment credentials or allow arbitrary balance editing.

- Wallet adjustment is a proposed compensating ledger event, never an UPDATE of balance or historical ledger row.
- Require reason code, source case, amount/unit, supporting evidence and idempotency key.
- Initiator and approver are separate for material adjustments.
- Refund and chargeback transitions follow provider verification and commerce contract.
- Reconciliation mismatch creates a case; do not silently “fix” totals.
- Finance support replies must distinguish pending provider state from confirmed settlement.
- Every financial mutation is independently auditable and reconciled.

## 12. Audit, observability and operational dashboards

### 12.1 Immutable audit events

Record at minimum:
- staff authentication, session revocation and role changes;
- restricted data access and search purpose;
- case assignment, evidence view/export and state transition;
- moderation decision, approval, sanction and reversal;
- campaign review, pause, approval and rejection;
- financial adjustment proposal/approval and reconciliation action;
- configuration and feature-flag changes;
- emergency access and incident response actions.

Each event contains stable event ID, actor/staff subject, role/capability snapshot, action, object type/ID, timestamp, reason/case reference, correlation ID, outcome and relevant before/after state references. Avoid copying message bodies, phone numbers, tokens or secrets into audit payloads. Protect logs from ordinary staff modification and define retention/access review.

### 12.2 Operational metrics

Overview dashboards may include:
- API availability/latency and error rate;
- OTP provider delivery/error rates without exposing codes or phone values;
- message queue/outbox age and retry/dead-letter counts;
- notification delivery attempts and invalid-token rates;
- media processing failures and storage capacity;
- report queue age, severity and SLA breaches;
- support queue age and first-response/resolution time;
- campaign review queue and paused inventory;
- ledger reconciliation status and unmatched provider events;
- backup freshness and restore evidence age;
- security alerts and privileged access review due dates.

Use aggregate metrics by default. Drill-down to user/case-level data requires a specific role and purpose. Dashboards must not become a backdoor for browsing private content.

## 13. Incident response and escalation

Maintain an incident lifecycle:
`detected → triaged → contained → investigated → recovered → reviewed`.

For each incident:
1. assign incident commander and technical/safety/communications owners;
2. preserve relevant logs and evidence with access controls;
3. contain through scoped session/token revocation, provider disablement, campaign pause or feature flag as appropriate;
4. assess affected accounts/data and legal/notification obligations with qualified owners;
5. restore from verified known-good state where necessary;
6. communicate accurately without exposing other users;
7. conduct a blameless post-incident review with corrective actions, owner and due date.

Define separate playbooks for account takeover, mass report abuse, private data exposure, payment callback compromise, wallet mismatch, ad scam, provider outage, staff account compromise and backup/restore failure. Do not store incident secrets or exploitable details in public repository documents.

## 14. Proposed API domains (not implemented)

All endpoints are target contracts only. Use PHP-first identity until a separately approved identity migration. Every route must derive actor from session, apply object-level authorization, scope staff role and write audit events.

### Staff and access
- `GET /v1/admin/me/capabilities`
- `GET /v1/admin/staff?cursor=...`
- `POST /v1/admin/staff/invitations`
- `PUT /v1/admin/staff/{id}/roles` (approval-gated)
- `POST /v1/admin/sessions/{id}/revoke`

### User/account operations
- `GET /v1/admin/users/search?query=...` (privacy-scoped, rate-limited)
- `GET /v1/admin/users/{id}/summary`
- `GET /v1/admin/users/{id}/restrictions`
- `POST /v1/admin/users/{id}/restrictions`
- `POST /v1/admin/restrictions/{id}/reverse`

### Reports and appeals
- `POST /v1/reports` (user-facing intake)
- `GET /v1/admin/reports?cursor=...`
- `GET /v1/admin/reports/{id}`
- `POST /v1/admin/reports/{id}/assign`
- `POST /v1/admin/reports/{id}/decisions`
- `POST /v1/admin/reports/{id}/approve`
- `POST /v1/appeals`
- `GET /v1/admin/appeals?cursor=...`

### Support
- `POST /v1/support/cases`
- `GET /v1/admin/support/cases?cursor=...`
- `POST /v1/admin/support/cases/{id}/reply`
- `POST /v1/admin/support/cases/{id}/assign`
- `POST /v1/admin/support/cases/{id}/resolve`

### Communities, advertising and finance
- `GET /v1/admin/communities?cursor=...`
- `POST /v1/admin/communities/{id}/actions`
- `GET /v1/admin/campaigns?cursor=...`
- `POST /v1/admin/campaigns/{id}/review`
- `GET /v1/admin/finance/reconciliation-cases?cursor=...`
- `POST /v1/admin/finance/adjustment-proposals`
- `POST /v1/admin/finance/adjustment-proposals/{id}/approve`

### Audit and operations
- `GET /v1/admin/audit-events?cursor=...`
- `GET /v1/admin/operations/summary`
- `GET /v1/admin/incidents?cursor=...`

These route names are illustrative contracts, not existing endpoints. Exact API naming must be reconciled with existing route conventions before implementation.

## 15. Console and service integration map

Known current touchpoints:
- `ManagementPage` in Flutter is the existing disabled management surface; preserve truthful unavailable labels until capabilities are live.
- `lib/api_service.dart` is the current client API boundary; no complete report/moderation/admin API was established in the static review.
- `backend/public/index.php` is the inspected PHP route dispatcher; the static review found no complete admin/report/block workflow.
- `backend/database/schema.sql` contains a basic reports table and `users.is_admin`; neither alone supplies the required workflow or role model.
- Account recovery/support, moderation, Gold/commerce and infrastructure contracts remain domain authorities for their detailed rules.

Future implementation should introduce a separate staff API client/session boundary and typed repositories. Do not expose staff endpoints through ordinary user capabilities. Keep staff tokens separate from consumer sessions; require stronger session controls and immediate revocation. Do not reuse the Android consumer app as an admin console without a separate threat review.

## 16. Delivery packages and dependencies

### O0 — Governance and ownership
Name accountable owners, support hours, escalation coverage, role approvers, privacy owner, retention policy and incident commander.
Acceptance: every operational queue and high-impact action has a named owner and documented escalation.

### O1 — Staff identity and RBAC
Implement staff identity, MFA/step-up, capability model, scoped assignments, role lifecycle and revocation.
Acceptance: ordinary user tokens cannot access staff routes; unassigned staff cannot access restricted cases; revoked staff lose access immediately.

### O2 — Audit foundation
Create append-only audit events, redaction rules, protected access, retention and review.
Acceptance: every privileged read/mutation has attributable event; secrets/private bodies are absent; staff cannot alter audit history.

### O3 — User-facing reports, blocks and appeals
Implement contextual intake, block relationship enforcement, report state machine, moderator queue and appeal flow.
Acceptance: report visibility is private; blocks are enforced server-side across discovery/messages/groups/presence; appeal preserves original decision.

### O4 — Support and account recovery
Implement ticket queues, assignment, internal/public notes, attachments, SLA and identity-safe recovery.
Acceptance: no credential collection; identity changes require approved proof and audit; private notes never appear in user replies/exports.

### O5 — Community moderation
Connect server-authoritative group/channel membership and role actions to scoped console capabilities.
Acceptance: no private DM browsing by default; all actions enforce object scope and preserve ownership invariants.

### O6 — Advertising review
Connect advertiser/campaign state machine, reviewer assignment, destination re-review, pause and appeal.
Acceptance: only approved eligible campaigns deliver; advertiser cannot approve own campaign; every review is auditable.

### O7 — Finance support and reconciliation
Expose read-only ledger/order references, reconciliation cases and dual-control compensating adjustment proposals.
Acceptance: no direct balance edit; every adjustment is balanced, approved, idempotent and reconcilable.

### O8 — Operations and incident console
Connect redacted metrics, queue health, backup freshness, incident playbooks and provider status.
Acceptance: alerts route to named owners; dashboards are aggregate-first; restore and incident evidence are available.

No package skips its prerequisite. User-facing functionality remains unavailable until its server authorization and operational ownership are established.

## 17. Acceptance and abuse scenarios

| Scenario | Required outcome |
|---|---|
| Consumer account calls admin endpoint | Denied regardless of hidden UI state |
| Support agent opens unassigned sensitive case | Denied or requires approved reassignment |
| Moderator searches arbitrary private DMs | Denied; only case-specific approved evidence access |
| Staff member attempts self-role elevation | Denied and audited |
| Same staff member initiates and approves high-impact sanction | Second-person approval required |
| Report submitted twice | Duplicate handling without exposing reporter identities |
| Report has no valid target | Rejected before persistence |
| User appeals a decision | Independent review path; original event preserved |
| Advertiser reviews own campaign | Denied |
| Finance operator edits wallet balance directly | No such capability; adjustment proposal only |
| Staff account compromised | Session revocation and incident escalation |
| Emergency access used | Time-bound, reasoned, alerted and post-reviewed |
| Audit search includes secrets | Redaction prevents secret exposure |
| Staff leaves organization | Role and sessions revoked; prior audit retained per policy |
| Queue/provider outage | Durable work remains pending; no false success shown |

## 18. Owner decisions required before implementation

1. Staff roster, roles, approval owners and separation-of-duty thresholds.
2. Whether the management console is a separate web application or protected staff surface.
3. MFA/step-up requirements and staff session lifetime.
4. Support hours, response targets and escalation coverage.
5. Moderation policy taxonomy, sanction durations and appeal windows.
6. Evidence access, retention and legal-hold process.
7. Privacy jurisdiction and applicable user-notification obligations.
8. Advertiser verification standard and prohibited inventory policy.
9. Finance adjustment thresholds and second-approval rules.
10. Incident commander, communications owner and backup/restore responsibility.
11. Staff audit retention and periodic access-review cadence.

Do not invent staffing capacity, response SLAs or legal conclusions.

## 19. Risk register

| Risk | Impact | Control |
|---|---|---|
| UI-only admin protection | Unauthorized privileged access | Server RBAC and object scope |
| Broad staff visibility | Privacy breach and insider misuse | Purpose-scoped access, masking and audit |
| Single-person high-impact action | Fraud or mistaken sanctions | Separation of duties |
| Missing evidence lifecycle | Unfair decisions or exposure | Restricted evidence, retention and appeals |
| Report treated as proof | Unjust restriction | Review, evidence and proportionality |
| Financial console edits balances | Ledger corruption | Append-only adjustment workflow |
| Advertiser self-approval | Unsafe or deceptive ads | Independent review |
| No incident ownership | Slow containment | Named roles and runbooks |
| Overstated support SLA | Loss of trust | Publish only staffed, evidenced coverage |
| Unmonitored queues | User reports and payments stall | Queue-age metrics and alerts |

## 20. Non-actions and evidence boundary

This blueprint does not authorize implementation. No Flutter/PHP source, dependency, database schema/data, RPC, RLS, grant, function, trigger, Storage bucket, Auth identity, staff account, role, support ticket, report, moderation action, campaign, financial adjustment, secret, workflow or deployment was changed.

No tests, Flutter analysis, app execution, PHP/Composer command, SQL migration, workflow dispatch or APK/AAB build was run. No production service or staffing arrangement was configured or claimed. Main remains untouched.

When implementation is later authorized, each package requires reviewed source diffs, migration/security/privacy review, operational owner and acceptance evidence. Runtime QA and release remain separate explicit authorization gates.

## 21. Related contracts

- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/REPORTING_BLOCKING_AND_MODERATION_STATIC_REVIEW.md`
- `docs/REPORTING_BLOCKING_MODERATION_AND_APPEALS_CONTRACT.md`
- `docs/ACCOUNT_RECOVERY_AND_SUPPORT_OPERATIONS_CONTRACT.md`
- `docs/GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_CONTRACT.md`
- `docs/GOLD_WALLET_PURCHASES_REWARDS_ADVERTISING_AND_MONETIZATION_CONTRACT.md`
- `docs/MARKETPLACE_GOLD_PAYMENTS_REWARDS_AND_ADVERTISING_DELIVERY_BLUEPRINT.md`
- `docs/INFRASTRUCTURE_DEPLOYMENT_OBSERVABILITY_BACKUP_AND_RECOVERY_CONTRACT.md`

---
End of design-only administration and operations blueprint.
