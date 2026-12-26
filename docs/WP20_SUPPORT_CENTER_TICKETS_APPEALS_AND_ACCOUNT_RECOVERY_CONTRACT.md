# Gapino — WP-20 Support Center, Help, Tickets, Appeals and Account Recovery Contract

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only product and architecture contract.

## 1. Purpose

Define a complete, safe and accountable customer-support system for Gapino: self-service help, searchable knowledge base, support requests, incident/problem reports, account recovery guidance, status tracking, staff workflows, appeals and service communications.

The support center must make it possible for a user to understand where a request stands, what information is needed, what action has been taken and how to appeal a decision. It must not expose internal security controls, private staff data or another user's records.

This is a target design, not a claim that a complete ticketing/helpdesk platform is currently deployed. The existing app's Management surface and basic report-related foundations are not equivalent to a staffed support operation.

Existing navigation and product placement remain unchanged. Messaging and YOU & ME retain their approved positions. WP-20 does not create an unapproved primary navigation destination.

## 2. Current evidence and limitations

Fresh read-only source snapshots:
- `backend/public/index.php`: SHA `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad`, 138 lines.
- `lib/api_service.dart`: SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5`, 314 lines.
- `lib/main.dart`: SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109`, 3,736 lines.

Read-only source review indicates:
- The inspected PHP public router includes OTP authentication and messaging routes, but no complete ticket lifecycle/help center/account recovery case-management API was established in that router snapshot.
- The Flutter source includes a Management page and local ad-contact draft fields; these are not evidence of a complete support desk, secure ticket evidence storage or staff case workflow.
- The PHP auth foundation includes OTP request/verification and JWT issuance. This does not itself constitute an account recovery process for lost phone access, compromised accounts, identity conflicts or appeals.
- Previous operations/security contracts describe a basic report foundation and incomplete moderation/support operations; an `is_admin` flag is not a full staff RBAC system.
- Current PHP router source is a compact development foundation; no production helpdesk staffing, service-level commitments, external case platform or live recovery workflow is established by this inspection.

These are repository/static observations only. They do not prove the absence or presence of uninspected external services.

## 3. Support principles

1. **User safety and dignity:** clear, respectful, non-blaming language; no threats or shame.
2. **Confidentiality:** each user sees only their own cases and permitted evidence.
3. **Least privilege:** support agents see only fields needed for their assigned task.
4. **No secret collection:** never request passwords, OTP codes, session tokens, full payment card data, private keys or recovery codes in ticket text or attachments.
5. **Account ownership:** recovery decisions rely on approved verification processes, not persuasive wording or social familiarity.
6. **Transparent status:** every case has a defined state, owner/team and next expected action where practical.
7. **Human review:** high-impact account, safety, moderation and financial decisions have a documented human review/appeal path.
8. **Evidence minimization:** collect only relevant evidence, with retention and access controls.
9. **Accessible support:** Persian-first UX, RTL, plain language and accessible status/attachment controls.
10. **Honest commitments:** no invented response time, refund promise or guaranteed restoration.
11. **Separation of duties:** the same staff member must not unilaterally approve sensitive recovery and erase the audit trail.
12. **No retaliation:** reporting, appeal or asking for help must not lower account standing.

## 4. Support center information architecture

The support center may be surfaced through existing approved settings/profile/help entry points without changing primary navigation. Suggested sections:
- Help home and searchable FAQ;
- Getting started and feature guides;
- Account, login and session help;
- Privacy and security;
- Messaging and media;
- Profile, YOU & ME and discovery;
- Groups, channels and community pages;
- Marketplace, orders, payments and seller support;
- Gold, subscriptions and rewards;
- Games, progress and leaderboard;
- Reports, moderation decisions and appeals;
- Service status and known incidents;
- Contact support / create request;
- My requests and request history;
- Legal, privacy and safety resources.

A help article must be versioned, localized and reviewed. A generic FAQ must not substitute for an individual case where account-specific investigation is required.

## 5. Help center and knowledge base

### 5.1 Article model

Each article includes:
- stable article ID and version;
- language and locale;
- title, summary and structured content;
- topic/category and tags;
- audience/eligibility;
- publication state (draft/review/published/retired);
- owner/editor and reviewer;
- created/updated/published timestamps;
- related articles and relevant product version;
- accessibility review state;
- last review date and next review due;
- optional safe attachments/illustrations.

### 5.2 Content lifecycle

```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Review
  Review --> Published: approved
  Review --> Draft: changes requested
  Published --> Review: material update
  Published --> Retired: obsolete
  Retired --> Draft: replacement
```

- Publish only reviewed content.
- Show last-updated date and applicability.
- Keep outdated instructions from appearing as current guidance.
- Distinguish product guidance from legal/financial/medical advice.
- Avoid exposing fraud-detection thresholds, internal moderation signals or security bypass details.
- Search results must respect article audience and language.

### 5.3 Guided troubleshooting

- Ask only the minimum questions required to route a case.
- Do not require users to disclose passwords, OTP, exact card details or sensitive personal data.
- Offer a clear “this did not solve my issue” route to a ticket.
- Never loop users through irrelevant articles to prevent support contact.
- Preserve draft request content when the user navigates back, subject to safe local storage and account isolation.

## 6. Ticket taxonomy and intake

Proposed request categories:
- Account access and login;
- Lost phone number / number change;
- Suspicious access / compromised account;
- Privacy and personal data request;
- Messaging delivery or account-specific issue;
- Group/community administration;
- Marketplace listing/order/payment;
- Gold, subscription and reward discrepancy;
- Game progress or score issue;
- Report/blocked-content follow-up;
- Moderation decision appeal;
- Accessibility issue;
- Bug/technical problem;
- Safety concern;
- Legal request or other.

Intake form principles:
- category and short subject;
- concise description;
- affected feature/object reference where safe;
- approximate time window, not unnecessary precise location;
- optional relevant attachment;
- preferred response language;
- consent/notice about processing the submitted information;
- confirmation that secrets must not be included.

Do not ask users to upload identity documents by default. If a jurisdictionally required verification step is later approved, use a dedicated secure provider/workflow with explicit purpose, retention, access and deletion rules—not ordinary ticket attachments.

## 7. Ticket lifecycle and service states

```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Submitted
  Submitted --> Triaged
  Triaged --> Assigned
  Assigned --> InProgress
  InProgress --> WaitingForUser
  WaitingForUser --> InProgress: user replied
  InProgress --> WaitingForSpecialist
  WaitingForSpecialist --> InProgress
  InProgress --> Resolved
  Resolved --> Reopened: user replies within policy
  Resolved --> Closed: closure rule met
  Submitted --> Duplicate
  Triaged --> Rejected: invalid/out of scope
  Rejected --> Appealed
  Appealed --> Triaged: review accepted
  Appealed --> Rejected: review denied
  Closed --> [*]
```

Rules:
- Case ID is opaque and non-sequential externally.
- Submission creates a timestamped acknowledgement, not a promise of resolution.
- Every status transition records actor, timestamp, prior/new state and reason code.
- Users can see a safe status timeline and next requested action.
- Staff-only notes are separate from user-visible replies.
- Duplicate cases may be linked, but the user receives a clear explanation and canonical case reference.
- Reopening policy is explicit and must not silently erase the original resolution.
- High-risk cases can be routed to specialist queues with limited visibility.
- Do not close a case solely because the user did not reply to a sensitive safety or account-compromise request without appropriate review.

## 8. Priorities, severity and service levels

Use severity based on user impact and safety, not loudness or payment status:
- **P0 Critical:** active widespread outage, credible imminent safety risk or systemic account compromise.
- **P1 High:** user locked out after suspected compromise; material privacy/security incident; broad payment/account integrity issue.
- **P2 Normal:** individual feature malfunction, order/reward dispute or standard account support.
- **P3 Low:** general how-to, suggestion or non-blocking cosmetic issue.

Severity is staff-assigned with an auditable reason and may be updated as facts change. A paid subscription or Gold balance must not buy priority for safety-critical review. Public response-time targets must be chosen only after staffing and operational capacity are demonstrated; this contract does not invent an SLA.

## 9. User-visible communication

- Separate automated acknowledgement from human response.
- Show the responsible support team, not personal staff details.
- Provide timestamp and timezone.
- Explain what information is missing and why it is needed.
- Allow user reply and safe attachment addition while the case is active.
- Notify users only through channels they have authorized; do not reveal sensitive ticket content in lock-screen previews.
- Provide a secure in-app case view as the primary source of truth.
- Do not send OTPs, passwords or recovery secrets through support messages.
- Email/SMS may notify that an update exists but should not contain sensitive evidence or full account details.
- Message templates must be localized and avoid guaranteeing outcomes.

## 10. Attachments and evidence security

- Allow only approved file types, sizes and counts.
- Validate content server-side; do not trust file extension or client MIME.
- Quarantine uploads pending malware/content scanning.
- Store in private storage with short-lived scoped access grants.
- Verify that the requester and assigned staff are authorized for every read/download.
- Strip unnecessary metadata where safe; avoid exposing EXIF/GPS.
- Separate evidence from public media and marketplace listing assets.
- Log access to sensitive evidence.
- Support evidence deletion/retention policy and legal hold where lawful.
- Never expose evidence via predictable public URLs.
- Do not accept secrets or identity documents in ordinary attachments.
- Evidence from reports/appeals must not be reused for unrelated personalization or advertising.

## 11. Account recovery and compromised-account response

Account recovery is a security-sensitive workflow, not an ordinary password reset ticket.

### 11.1 Recovery scenarios

- user still controls registered phone;
- user changed/lost phone number;
- SIM/device lost or stolen;
- suspected account compromise;
- account blocked or disabled;
- duplicate/conflicting account;
- session revoked or expired;
- legacy account linking or identity mismatch.

### 11.2 Recovery safeguards

- Never ask for an OTP or password in support chat.
- Verify ownership only through approved challenge channels and risk-based policy.
- A phone-number change requires independent verification and conflict handling; control of a new number alone must not silently take over an existing account.
- Apply session revocation and device review when compromise is confirmed.
- Notify existing verified channels of sensitive recovery actions where safe.
- Introduce cooling-off or specialist review for high-risk identity changes.
- Prevent social engineering of support agents; staff cannot override identity checks merely because a requester knows profile details.
- Keep recovery evidence restricted and time-limited.
- Avoid collecting biometrics or government IDs unless separately justified and legally approved.
- Recovery failure must not reveal which hidden account or phone number exists.
- Maintain a safe route for users whose old phone is unavailable; exact challenge design requires security/legal approval.
- Never disclose internal anti-abuse rules or allow users to bypass them through repeated tickets.

### 11.3 Recovery lifecycle

```mermaid
stateDiagram-v2
  [*] --> Requested
  Requested --> ChallengePending
  ChallengePending --> Verified
  ChallengePending --> SpecialistReview
  ChallengePending --> Denied
  SpecialistReview --> Verified
  SpecialistReview --> Denied
  Verified --> ActionPending
  ActionPending --> SessionsRevoked
  SessionsRevoked --> Completed
  Denied --> Appealed
  Appealed --> SpecialistReview
  Appealed --> Denied
  Completed --> [*]
```

The specific proofing factors, risk scoring and challenge channels remain a security-owner decision. Do not treat this diagram as implementation instructions for bypassing existing authentication.

## 12. Appeals and independent review

Appeal categories:
- moderation/content removal;
- account restriction/suspension;
- marketplace listing/seller action;
- order/refund decision;
- reward/Gold correction;
- account recovery denial;
- support case closure.

Requirements:
- explain the decision in user-safe terms;
- identify appeal eligibility and deadline where policy supports one;
- accept concise additional context/evidence;
- assign reviewer not solely responsible for the original decision where practical;
- preserve original decision and appeal outcome as separate records;
- record reason codes and policy version;
- notify the user of outcome and available next step;
- prevent repeated abusive submissions while retaining a fair route for materially new evidence;
- no guarantee that appeal will be accepted;
- emergency safety restrictions may remain while appeal is reviewed, with documented proportionality and review timing.

## 13. Support staff console and RBAC

Roles must be granular and scoped:
- Support intake agent;
- Account recovery specialist;
- Trust & Safety reviewer;
- Marketplace support specialist;
- Payments/finance support (read-only by default);
- Knowledge-base editor;
- Knowledge-base approver;
- Support supervisor;
- Security incident responder;
- Auditor (read-only).

Requirements:
- least-privilege access by case category and assignment;
- separate customer-facing replies from internal notes;
- step-up authentication for sensitive actions;
- dual approval for material account/financial actions;
- immutable audit of view/export/download and state changes;
- time-limited access and prompt revocation on role change;
- no shared staff accounts;
- no staff access to unrelated user messages or private media;
- no direct arbitrary balance editing from support console;
- finance support cannot mint Gold or alter ledger entries; corrections use approved ledger workflows;
- emergency break-glass access is time-limited, reason-coded and reviewed afterward.

An `is_admin` boolean is not a sufficient authorization model.

## 14. Privacy, retention and legal requests

- Define a data inventory for tickets, attachments, internal notes, recovery cases and audit events.
- Collect only fields necessary for support purpose.
- Define retention by case type and legal basis.
- Provide user export/deletion workflow where legally applicable, with documented exceptions for fraud, safety, legal hold and financial records.
- Separate deletion of user-visible ticket content from immutable audit records where legally required; explain the distinction.
- Encrypt data in transit and at rest using approved platform controls.
- Restrict cross-border staff access and data residency according to approved jurisdictional requirements.
- Never sell ticket data or use it for ads/recommendations.
- Legal requests require documented authority review, scope minimization, approval and audit.
- Do not promise deletion from backups before backup lifecycle supports it.

## 15. Notifications and service incidents

- Ticket updates use WP-16 notification consent and device lifecycle.
- Push payloads contain minimal non-sensitive text; deep links re-check current authorization.
- User may choose in-app/email/push where available and consented.
- Quiet hours and notification preferences are respected except narrowly defined critical security notifications under approved policy.
- Service status page distinguishes confirmed incident, investigating, monitoring and resolved.
- Do not expose exploitable infrastructure detail or individual account information.
- Incident communications should include affected feature, impact window when known, workaround if safe and next update commitment only if operationally supportable.
- Support queue outage must not silently discard submitted requests; use durable server-side intake and idempotent acknowledgement.

## 16. Proposed conceptual data model

Potential entities (illustrative, not schema instructions):
- `support_cases`: opaque case ID, account, category, severity, state, assignment, created/updated/resolved timestamps.
- `support_case_messages`: user-visible message, author type, safe content, created timestamp.
- `support_internal_notes`: restricted staff-only notes, reason and access scope.
- `support_case_events`: append-only state/assignment/priority timeline.
- `support_attachments`: private object key, scan state, metadata, retention and evidence classification.
- `support_categories`: versioned category and routing rules.
- `support_sla_policies`: approved operational target versions; no target before capacity approval.
- `knowledge_articles`: versioned localized content and publication state.
- `staff_roles`, `staff_permissions`, `staff_assignments`: scoped RBAC and access.
- `support_audit_events`: immutable view/export/change events.
- `account_recovery_cases`: restricted challenge state, proofing reference and decision.
- `appeals`: original decision reference, appeal evidence, reviewer and outcome.
- `service_incidents`: public-safe status and internal incident linkage.

All account ownership must follow WP-00 canonical identity decisions. Do not duplicate identity authority between PHP and Supabase.

## 17. Proposed API domains (not existing endpoint claims)

Candidate routes, subject to WP-00/WP-01 identity and ownership gates:
- `GET /v1/help/categories`
- `GET /v1/help/articles`
- `GET /v1/help/articles/{id}`
- `POST /v1/support/cases`
- `GET /v1/support/cases`
- `GET /v1/support/cases/{caseId}`
- `POST /v1/support/cases/{caseId}/messages`
- `POST /v1/support/cases/{caseId}/attachments`
- `POST /v1/support/cases/{caseId}/reopen`
- `POST /v1/support/appeals`
- `GET /v1/support/appeals/{appealId}`
- `POST /v1/account-recovery/cases` — dedicated secure workflow, not ordinary ticket upload.
- `GET /v1/account-recovery/cases/{caseId}` — safe status only.
- `GET /v1/status/incidents`

Staff-only domains (separate audience and authorization):
- case queue, assignment and status transitions;
- internal notes and evidence review;
- category/severity routing;
- article draft/review/publish;
- recovery specialist actions;
- appeal assignment/decision;
- audit and aggregate operations reporting.

These are proposed route shapes, not evidence that endpoints exist. Every route requires schema validation, object-level authorization, idempotency, rate limits, audit, retention and typed error handling.

## 18. UX and accessibility

- Preserve red/white/gold visual identity and approved navigation.
- Keep existing Messaging and YOU & ME placement unchanged.
- Persian-first RTL support with readable mixed Latin identifiers and timestamps.
- Plain-language category names and progress timeline.
- Large touch targets, TalkBack labels, dynamic text and keyboard focus.
- Do not rely on color alone for priority or status.
- Reduced-motion support for status transitions.
- Clear loading, empty, offline, stale, permission, error and success states.
- Preserve safe draft text without persisting secrets.
- Explain whether a reply is automated or human.
- Provide an easy way to find existing cases and avoid duplicate submissions.
- No fake agent avatars, fabricated “online now” indicators or false wait-time counters.

## 19. Operational metrics and service ownership

Aggregate, privacy-minimized metrics:
- incoming case volume by category;
- time to first human response and resolution (only after staffing exists);
- reopen and appeal rates;
- case backlog and ageing;
- recovery outcomes and suspected social-engineering attempts;
- attachment scan failure and access anomalies;
- knowledge article usefulness and stale-content rate;
- user satisfaction with optional feedback;
- staff access anomalies and audit completeness;
- support intake availability and durable acknowledgement rate.

Define queue owner, on-call escalation, training, quality review, coverage schedule, vendor dependency, incident runbooks and staffing cost before promising service levels. Metrics must not incentivize premature closure or denial.

## 20. Delivery sequence and dependencies

| Order | Work package | Dependency |
|---|---|---|
| SUP-0 | Confirm scope, languages, support categories and staffing | Product owner |
| SUP-1 | Canonical identity and account ownership | WP-00/WP-01 |
| SUP-2 | Data classification, retention and privacy review | Security/privacy contract |
| SUP-3 | Knowledge base content model and editorial workflow | UX/accessibility |
| SUP-4 | Ticket lifecycle, user timeline and durable intake | SUP-1–3 |
| SUP-5 | Private attachments and evidence scanning | Storage/security readiness |
| SUP-6 | Staff RBAC, queue assignment and audit | Operations blueprint |
| SUP-7 | Account recovery specialist workflow | Auth/session and security owners |
| SUP-8 | Appeals and independent review | Moderation/support policy |
| SUP-9 | Notifications and service status | WP-16/infrastructure |
| SUP-10 | Metrics, staffing, training and incident runbooks | Operations readiness |
| SUP-11 | Accessibility, security review and staged rollout | Release evidence gates |

Start with a published knowledge base and durable ticket intake. Do not launch account recovery or sensitive evidence upload until the specialist workflow, identity proofing and access audit are approved.

## 21. Future verification matrix

No tests are run in this WP. After separate authorization, verify:
- users can read only their own tickets and attachments;
- staff can access only cases allowed by scoped RBAC;
- internal notes never appear in user APIs or notifications;
- ticket creation and message retries are idempotent;
- submitted cases survive service restart and queue outage;
- state transitions are audited and invalid transitions rejected;
- attachments are quarantined/scanned and private by default;
- expired/revoked evidence grants stop working;
- OTPs, passwords, tokens and payment secrets are rejected/redacted;
- recovery flow never accepts OTP/password via support text;
- account change and session revocation follow approved recovery policy;
- appeals receive independent review and preserve original decision;
- no hidden account existence leaks through recovery responses;
- legal retention/deletion rules are enforced;
- notification payloads reveal no sensitive case content;
- staff offboarding revokes access promptly;
- accessibility, RTL and reduced-motion criteria pass;
- public SLA claims match actual staffing and measured capacity.

No acceptance criterion is marked passed.

## 22. Stop/go gates

- **H0:** support scope, categories and staffing model approved.
- **H1:** canonical identity and session authority confirmed.
- **H2:** data classification, retention, deletion and residency approved.
- **H3:** knowledge base editorial owner and review workflow established.
- **H4:** ticket lifecycle, durable storage and user authorization approved.
- **H5:** attachment quarantine, scanning and private access grants ready.
- **H6:** staff RBAC, training, audit and separation of duties ready.
- **H7:** account recovery proofing and session-revocation policy approved.
- **H8:** appeals policy and independent reviewer availability established.
- **H9:** notification consent, incident communications and on-call readiness.
- **H10:** operational metrics, support capacity and service commitments approved.
- **H11:** security/privacy/accessibility review and release evidence complete.
- **H12:** implementation, test/runtime and deployment work separately authorized.

Any unchecked gate means design-only. Do not claim support coverage, recovery availability, response SLA or refund guarantee by implication.

## 23. Related contracts

- `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/WP03_PROFILE_PRIVACY_DISCOVERY_AND_YOU_AND_ME_DELIVERY_SEQUENCE.md`
- `docs/WP16_NOTIFICATIONS_REALTIME_DEVICE_AND_CALL_ARCHITECTURE.md`
- `docs/WP19_LOYALTY_XP_MISSIONS_ACHIEVEMENTS_AND_FAIR_REWARDS_CONTRACT.md`

## 24. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, Auth, RLS, Storage, ticket, support message, attachment, recovery case, appeal, staff role, notification, provider, workflow or production setting was modified. No user/account/support evidence or private message data was read. No ticket was submitted and no account recovery or external communication was initiated. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
