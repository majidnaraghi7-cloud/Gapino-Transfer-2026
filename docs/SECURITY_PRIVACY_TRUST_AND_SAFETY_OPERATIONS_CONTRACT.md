# Gapino — Security, Privacy, Trust and Safety Operations Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: cross-cutting design and operational contract only

## 1. Purpose and relationship to existing contracts

This document defines the common security, privacy, abuse-prevention and operational governance baseline across Gapino. It connects, but does not replace, the more specific contracts:
- `ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION_DESIGN.md`, PHP session/OTP and identity-link contracts;
- `PROFILE_PRIVACY_DISCOVERABILITY_AND_DATA_LIFECYCLE_CONTRACT.md`;
- `REPORTING_BLOCKING_MODERATION_AND_APPEALS_CONTRACT.md`;
- `ACCOUNT_RECOVERY_AND_SUPPORT_OPERATIONS_CONTRACT.md`;
- messaging/offline, groups, stories/live/calls, notifications and Gold/monetization contracts.

The intent is to prevent each feature from inventing its own identity, authorization, privacy, evidence, retention or incident rules. Where a specialized contract is stricter, the stricter rule applies. Conflicts must be resolved explicitly before implementation; do not silently weaken an existing control.

Preserve the approved current placement and design of Messaging, YOU & ME and related navigation. This document authorizes no navigation changes.

## 2. Current evidence and limits

The repository's existing static reviews and contracts record the following unresolved foundations:
- PHP bearer authentication and Supabase Auth are distinct trust domains; a canonical verified identity bridge is not yet established.
- The Flutter bearer token is stored through SharedPreferences in the inspected path; this is not a secure credential vault.
- Profile edits, some social features, follow state, stories, selected message data and outbox records include device-local state; server confirmation and account isolation are not complete across all flows.
- Phone lookup is rate-limited but the reviewed query lacks an explicit discoverability-consent predicate.
- The reviewed PHP API lacks a complete server-backed user block, report intake, moderator queue, appeal and support ticket workflow.
- The management UI explicitly labels moderation/support controls as inactive.
- The backend README describes a development foundation, not a production-approved, monitored deployment.
- Push, realtime, media, live-call, payment and ad-provider configuration is not established by repository evidence.

These are source/documentation observations only. They do not prove deployed service state, runtime security, legal compliance or the absence of unreviewed controls elsewhere.

## 3. Security and privacy principles

1. **Server-side authorization:** every protected read and write is authorized at the service boundary. Hiding a button, route or UI element is not security.
2. **Least privilege:** grant each user, service, staff member and provider only the access required for the assigned purpose.
3. **Default deny:** unknown routes, unsupported targets, missing claims, invalid state transitions and unrecognized roles are denied.
4. **Data minimization:** collect, return, log and retain only what is necessary for a documented purpose.
5. **Purpose limitation:** authentication, support, moderation, analytics, advertising and financial records remain separate purposes; do not repurpose one domain's private data for another.
6. **Secure by default:** private contact details, messages, reports, drafts, media and account-security records are not public by default.
7. **Transparency:** clearly distinguish local drafts, pending operations, server-confirmed state and unavailable preview features.
8. **Accountability:** privileged access, decisions, security events and financial corrections have attributable, tamper-resistant audit records.
9. **Resilience:** failures are safe, bounded, recoverable and do not silently grant access, money, content publication or moderation powers.
10. **Accessibility and fairness:** safety controls must remain usable with assistive technology, reduced motion, slow connections and different input methods.

## 4. Security ownership and governance

Before production activation, name accountable owners for:
- product/security risk acceptance;
- backend and database operations;
- identity/session and recovery;
- privacy/data lifecycle;
- user reports and moderation;
- support intake and appeals;
- payments/Gold and reconciliation;
- advertising/third-party providers;
- incident coordination and user communications.

A single person may hold multiple responsibilities in an early-stage operation, but high-impact actions require separation of duties where practicable. The requester must not be the sole approver and executor of a permanent restriction, privileged role grant, account identity transfer, financial adjustment or evidence deletion.

Maintain a register of data assets, system owners, service dependencies, external processors, secrets, privileged roles and operational runbooks. Review role access periodically and remove access immediately when a staff member or provider no longer requires it.

## 5. Data classification and handling

Use a documented classification scheme at minimum:

### Public
Content intentionally published to an approved public audience. Public does not mean unrestricted reuse; moderation, deletion and audience rules still apply.

### Internal
Operational documentation, aggregate product metrics and non-sensitive diagnostics not intended for public display.

### Confidential
Private profiles, direct messages, group content, contact preferences, device tokens, support cases and account data. Access requires authenticated, purpose-specific authorization.

### Restricted
Passwords/OTP material, bearer and refresh tokens, signing keys, payment credentials, identity-recovery evidence, private moderation evidence, staff audit records and high-risk security events. Store only when essential, protect with dedicated access controls and never expose through ordinary APIs or client logs.

Rules:
- Keep phone numbers and private account identifiers out of public profile DTOs and general analytics.
- Do not place credentials, tokens, OTPs, secrets or raw private message bodies in logs, crash reports, issue trackers or support tickets.
- Redact authorization headers, cookies, query-string secrets and provider payloads at every proxy/application logging boundary.
- Encrypt network traffic; encrypt restricted data at rest using managed keys where supported. Define key rotation, access review and emergency revocation.
- Do not use predictable hashes of phone numbers or email addresses as anonymization.
- Avoid collecting precise location, contact lists, biometric data or sensitive personal attributes unless a separately reviewed, essential feature requires it and the owner has approved the purpose and controls.

## 6. Identity, sessions and authorization baseline

- Complete the accepted PHP-first identity/session foundation before enabling account-owned social, financial or staff capabilities.
- Never treat a PHP JWT as a Supabase Auth token or infer matching subjects from coincidentally equal IDs or phone numbers.
- Derive actor identity from a verified server session. Ignore client-supplied owner IDs, role claims, admin flags, target authorship and balance values.
- Use short-lived access credentials, protected refresh/session state, rotation and server-side revocation. The exact lifetime is a product/security decision documented in the session contract.
- Store credentials using platform-backed secure storage, not ordinary preferences. Clear credentials and sensitive in-memory state on logout/account switch.
- Bind offline queues and caches to immutable account identity; do not flush pending operations until the active session is validated and queue ownership matches.
- Enforce authorization on every API, RPC, object-storage request, signed URL and background job. Re-check sensitive audience permissions at access time.
- Use explicit capability checks and narrowly scoped staff roles; never rely on `is_admin` as the sole authorization system.
- Sensitive actions require recent authentication or step-up verification as defined in the identity contract.

## 7. Threat model and minimum mitigations

| Threat area | Example failure | Required baseline |
|---|---|---|
| Account takeover | OTP guessing, token theft, session replay | Rate limits, secure token storage, session revocation, generic errors, anomaly review |
| IDOR / privilege escalation | User changes another account's ID or role in a request | Derive subject server-side; object-level authorization on every request |
| Data leakage | Private profile, message, phone or report appears in logs/API | DTO allowlists, redaction, audience checks, access audit |
| Replay / duplicate actions | Repeated message, reward, purchase or webhook | Idempotency keys, unique event IDs, transaction locking, replay windows |
| Abuse and harassment | Repeated unwanted contact or group invitations | Server-enforced blocks, invitation controls, rate limits, report and appeal paths |
| Spam / manipulation | Bulk accounts, fake reports, deceptive links | Per-account/IP limits, duplicate handling, moderation and risk review |
| Malicious uploads | Spoofed file type, oversized or harmful media | Allowlisted types, size limits, server-side validation, private quarantine and controlled delivery |
| Provider compromise | Forged payment/ad callback or leaked API key | Signature verification, server-only secrets, event dedupe, rotation and provider isolation |
| Staff misuse | Unauthorized evidence browsing or self-approved ban | Least privilege, case-scoped access, access audit, dual approval for high-impact actions |
| Data loss / corruption | Partial deletion, failed migration or ledger mismatch | Backups, restore procedures, reconciliation, staged rollout and documented rollback |
| Supply-chain risk | Compromised dependency or build action | Dependency inventory, pinned/reviewed actions, update policy, secret scanning and release provenance |

This table is a design baseline, not evidence that the mitigations currently exist.

## 8. API, database and service security requirements

### 8.1 API boundary

- Require HTTPS and reject insecure production base URLs.
- Validate method, content type, body size, schema, encoding and field allowlists.
- Use parameterized queries; never concatenate untrusted values into SQL or shell commands.
- Apply per-route and per-identity rate limits; add IP-level limits without treating IP as identity proof.
- Return stable, non-enumerating error responses. Do not reveal whether an account, phone number, report or private object exists to unauthorized callers.
- Use CSRF protections for cookie-authenticated browser operations if introduced; use strict origin/CORS allowlists rather than permissive wildcard rules.
- Set request timeouts, bounded pagination, payload limits and safe retry behavior.
- Use idempotency for any state-changing endpoint that may be retried.
- Avoid putting secrets or personal data in URLs.

### 8.2 Database and storage

- Keep database credentials and service-role keys on trusted servers only.
- Apply row-level/object-level authorization and explicit grants; revoke default/public access not needed by the application.
- Review SECURITY DEFINER functions, pinned search_path, function ownership and EXECUTE ACLs before use.
- Make financial journals, moderation decisions and security audit events append-only; correct through linked compensating events.
- Separate public profile projections from private identity and operational records.
- Keep media buckets private. Use short-lived, audience-bound access grants and revoke or expire them when access is withdrawn.
- Apply storage quotas, content validation, malware/safety review appropriate to the feature, and cleanup for abandoned uploads.
- Backups must be encrypted, access-controlled and restore-tested in an authorized phase; retention and expiry must be disclosed.

### 8.3 Secrets and cryptographic material

- Never commit secrets to Git, app assets, build logs or documentation examples.
- Use a managed secret store or protected deployment environment; restrict read access and log secret access.
- Separate development, staging and production credentials.
- Rotate secrets after suspected exposure and maintain a documented emergency revocation path.
- Use established cryptographic libraries and protocols; do not invent token encryption, password hashing, signing or key exchange.
- Do not log OTPs, password material, full JWTs, recovery codes, payment credentials or private signing keys.

## 9. User safety, abuse prevention and age-appropriate design

Gapino's audience rating and permitted age groups must be formally confirmed before launch. If the product is intended for children or mixed-age audiences, apply the stricter child-safety and privacy requirements relevant to the target markets before enabling public social features or advertising.

Minimum design rules:
- No public display of phone numbers, private contact details, precise location or private account/security information.
- Phone/contact discovery is off unless the account owner gives clear, informed opt-in; contact upload is off by default.
- Use age-appropriate content and ad inventory; prohibit categories unsuitable for the approved audience. Do not use sensitive traits, private messages, contacts or inferred vulnerabilities for ad targeting.
- Keep public discovery, direct messaging, group invitations, live participation and profile visibility under explicit server-enforced audience and safety controls.
- Provide user-controlled block, mute/restrict where supported, report and notification controls; blocking must apply consistently across supported surfaces.
- Prevent unsolicited mass invitations, repeated unwanted contact, impersonation, scams, deceptive links and coordinated spam through limits and review.
- Clearly label sample profiles, local practice opponents, local stories, ad drafts and other non-live content.
- Do not promise emergency monitoring, instant moderation or staffed response times unless a real, monitored service exists.
- Safety/report flows must remain available without requiring a purchase, ad view or subscription.
- Do not use report volume alone as proof of wrongdoing or as an automatic ban trigger.
- Define content rules for harassment, threats, exploitation, impersonation, scams, dangerous challenges, sexual content, and other disallowed material before user-generated publishing is activated.
- Where live/audio/video features are introduced, define host/moderator controls, participant consent, block/report actions, recording disclosure, privacy-safe defaults and a staffed escalation plan before launch.

No specific legal age-verification method is selected here. Determine target markets, age rating, applicable obligations and proportionate age-assurance design with qualified review before launch; do not collect identity documents or sensitive age evidence without a separately approved necessity and retention plan.

## 10. User-generated content and media safety

Before uploads or public publishing are enabled:
- accept only explicitly supported file types; inspect actual file signatures rather than trusting filename extensions or client MIME labels;
- enforce byte, dimension, duration and rate limits;
- remove metadata not needed for the feature, especially location metadata;
- store uploads privately until ownership, processing and any required safety checks succeed;
- prevent path traversal, executable content, unsafe HTML/script rendering and cross-user object access;
- generate server-owned object IDs and safe derivative variants;
- provide a report/takedown workflow and preserve minimal evidence only when policy permits;
- scan/validate media with an approved provider or controlled process where warranted; define how failures, false positives and appeals are handled;
- use expiring access grants and verify audience permissions at delivery time;
- delete abandoned uploads and propagate account/content deletion across derivatives and caches according to the retention policy.

Do not publish a story, live stream, image, audio/video attachment or group file merely because the client reports that upload succeeded.

## 11. Reporting, moderation, support and appeals

Use the specialized reporting/moderation and recovery/support contracts as the source of detailed workflows. Common requirements:
- Reports are private review requests, not proof and not automatic sanctions.
- Reporter identity and evidence are visible only to authorized case-assigned reviewers.
- Support intake collects minimum information and never requests passwords, OTPs, session tokens or full payment credentials.
- Support, content moderation, security response and financial operations have distinct permissions.
- Staff access to private evidence is case-scoped and audited.
- High-impact actions require documented reason, duration/review point, approver where applicable, user notice and appeal route.
- Appeals preserve the original decision and evidence; a reversal is a new event, not deletion of history.
- Do not claim a support case, report or appeal was created or resolved until the server confirms it.
- Do not expose internal risk thresholds, private reporter notes, staff notes or another user's case.

## 12. Data rights, retention and account lifecycle

Before collecting production data, approve a retention schedule by category and purpose. Do not invent durations or promise immediate deletion from immutable backups.

Required lifecycle:
1. Collect only after a documented purpose and appropriate notice/consent where required.
2. Keep data separated by account, purpose and sensitivity.
3. Allow correction of eligible profile data and provide an authenticated export request.
4. Require re-authentication and clear confirmation for sensitive export/deletion requests.
5. On account deletion, stop new processing, revoke sessions/device tokens, suppress discovery, and propagate deletion/de-identification to connected services and object storage.
6. Define exceptions for financial ledger, fraud/security, reports/appeals and legal obligations; retain only minimum records, restricted and time-bounded.
7. Define backup expiry and restore procedures so deleted records are not silently reintroduced.
8. Provide a status receipt and disclose any categories retained under an approved exception.

Do not delete or modify immutable financial, security or moderation records in place; use the documented correction, reversal or de-identification procedure. Explain the effect on messages already delivered to other participants and shared/group content before enabling deletion.

## 13. Security incident response

Maintain a written, owner-assigned incident playbook with the following phases:

### Prepare
- Maintain a current system/data-flow inventory, contact tree, provider escalation contacts and access to protected backups.
- Define severity levels, decision authority, evidence handling, user notification criteria and approved communication templates.
- Keep incident-response access separate from routine support access.

### Detect and triage
- Monitor authentication anomalies, OTP/provider failures, unusual session creation, permission denials, data-export spikes, repeated report abuse, financial mismatches, provider callback anomalies and unexpected storage access.
- Minimize log content and use correlation IDs that do not grant access.
- Determine affected systems, data categories, time window and whether access is ongoing.

### Contain
- Revoke exposed credentials/keys, disable affected tokens or integrations, pause impacted endpoints/features, and restrict compromised staff access using confirmed controls.
- Preserve necessary evidence without collecting unrelated private content.
- Do not make irreversible account or ledger changes based solely on an unverified alert.

### Eradicate and recover
- Remove the root cause, rotate credentials, restore from verified backups where required, reconcile financial and entitlement state, and confirm authorization rules before re-enabling service.
- Use staged recovery and monitor for recurrence.

### Communicate and learn
- Notify affected users, providers or authorities when required by applicable rules and approved incident policy.
- Use factual, non-speculative language; do not claim there was no data exposure until evidence supports that conclusion.
- Record timeline, scope, decisions, remediation and follow-up owners.
- Conduct a post-incident review and update controls/runbooks without exposing exploit details publicly.

This contract does not create a 24/7 response service or guarantee a notification timeline.

## 14. Availability, backup and operational resilience

- Define service objectives and maintenance communication before making availability promises.
- Back up critical configuration and data with encryption, access controls and documented retention.
- Establish recovery objectives appropriate to the service and measure them only in an authorized drill.
- Separate backup operators from ordinary support/moderator roles.
- Reconcile financial ledgers, entitlements, message/outbox state and deletion propagation after restoration.
- Use staged deployments, reviewed migrations, rollback plans and compatibility windows after the owner authorizes implementation.
- Provider outages must fail closed for payment, reward minting, private media access and privileged actions; ordinary non-sensitive app use should degrade gracefully where safe.
- Do not silently discard offline messages or pending user actions; expose bounded pending/failed states and safe retry semantics.

## 15. Secure development and release governance

Before a production release:
- maintain dependency and license inventory; review security advisories and update vulnerable packages through controlled changes;
- pin and review CI actions and build dependencies; restrict workflow permissions and secrets;
- protect release signing keys and separate signing from ordinary source changes;
- require code review for authentication, privacy, moderation, financial, storage and permission changes;
- scan for accidental secrets and sensitive test fixtures;
- use separate environments and synthetic test data; never copy production personal data into development by default;
- document migrations and rollback/forward-fix plans;
- verify accessibility, RTL, text scaling, reduced motion and low-bandwidth behavior;
- record source commit, dependency set, build provenance and release artifact identity.

Testing, analysis, execution and builds remain subject to the owner's current explicit hold; this document does not lift it.

## 16. Proposed operational records and interfaces (design only)

Logical records, not approved DDL:
- `security_incidents`: severity, scope, status, owner, timeline and resolution reference;
- `security_incident_events`: append-only actor/time/action/correlation events;
- `privileged_access_audit`: staff actor, case/purpose, resource, action and timestamp;
- `data_processing_inventory`: data category, purpose, owner, service, processors, retention rule and access class;
- `provider_registry`: provider purpose, credentials reference (never secret value), data flows, owner, status and review date;
- `risk_reviews`: threat, impact, likelihood, mitigation, residual risk and approver;
- `operational_runbooks`: owner, trigger, prerequisites, approved actions and escalation contacts.

Potential user-facing surfaces, only after server enforcement exists:
- privacy and discoverability settings;
- active session/device list and revoke controls;
- report receipt and appeal status;
- private support request history;
- data export/deletion request status;
- notification and contact-consent preferences.

No endpoint names, schemas or UI controls in this section are implemented or authorized.

## 17. Acceptance gates before production activation

1. Canonical identity and server-side session revocation are implemented and independently reviewed.
2. Public/private/restricted data classes are mapped to APIs, database objects, logs and storage.
3. Every protected route has object-level authorization and deny-by-default behavior.
4. Staff roles are least-privilege, strongly authenticated, periodically reviewed and audited.
5. Phone discovery, profile audience, blocks and contact consent are enforced server-side.
6. Report, support, moderation and appeal workflows have privacy controls and attributable decisions.
7. Sensitive uploads are private, validated, bounded and deletable across derivatives.
8. Account caches and offline queues are isolated and validated before synchronization.
9. Data export, deletion, retention, backup expiry and exception handling are operational and transparent.
10. Secrets are server-only, rotatable and absent from client bundles/logs.
11. Security incident response, provider escalation and recovery runbooks have named owners.
12. Financial, reward, notification and ad providers have independent verification, idempotency and reconciliation.
13. Age rating, target markets, child-safety and ad suitability decisions are reviewed before social/advertising activation.
14. Accessibility and low-connectivity states do not hide or disable essential safety controls.
15. Required security, privacy, abuse, recovery, backup-restore and device verification is completed only after the owner explicitly lifts the current hold.

## 18. Implementation order and dependencies

1. Confirm product audience, target markets, privacy notice ownership and operational owners.
2. Complete PHP-first identity/session, secure credential storage and account recovery prerequisites.
3. Approve data classification, threat model, retention schedule and staff role model.
4. Implement profile/privacy DTOs, discoverability consent and server-enforced block rules.
5. Implement reporting, moderation, support and appeals with evidence privacy and audit.
6. Complete messaging/media/group authorization and account-isolated offline delivery.
7. Implement session/device controls, notification consent and privacy-safe delivery.
8. Implement Gold/payment/reward/ad systems only after identity and their dedicated contracts are satisfied.
9. Add incident monitoring, runbooks, backups and operational review.
10. Perform authorized security/privacy/abuse QA, device verification and release checks only after explicit approval.

Do not activate a client surface before its server-side authorization, data lifecycle and operational owner exist.

## 19. Explicit non-actions and limitations

- No Flutter, PHP, SQL, schema, migration, RLS, grant, RPC, trigger, Auth, Storage, provider or production configuration was changed.
- No report, block, support case, moderation action, security incident or account operation was created.
- No third-party security, analytics, age-assurance, advertising or identity provider was selected or contacted.
- No tests, Flutter analysis, app execution, PHP/Composer command, database query/write, workflow dispatch, APK/AAB build or deployment was run.
- No legal compliance, production security, active monitoring, staffed support or runtime behavior is claimed.
- This is a design and governance contract only. Any implementation requires separate authorization and appropriate current legal/provider review.
