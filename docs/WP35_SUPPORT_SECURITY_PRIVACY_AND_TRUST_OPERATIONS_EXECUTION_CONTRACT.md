# Gapino — WP-35 Support, Security, Privacy and Trust Operations Execution Contract

## 1. Boundary

Reconciles WP-20, WP-21, WP-22 and the security/trust operations blueprint. Support, moderation, appeals, recovery and privacy rights require staffed processes and enforceable access controls; a UI alone is insufficient. Design-only.

## 2. Support lifecycle

Ticket states: submitted, triaged, waiting-user, waiting-internal, resolved, closed, reopened. Separate user-visible replies from internal staff notes. Define category, severity, SLA target, escalation owner and closure reason. Never request password, OTP, bearer token or full payment credentials in a ticket. Attachments are quarantined and scoped.

## 3. Account recovery and compromise

Recovery must not rely solely on possession of an already compromised session. Use verified channels, risk checks, step-up verification and independent review for high-risk changes. Notify the user through previously trusted channels where safe. Session revocation is server-authoritative. Avoid disclosing whether a phone/account exists during unauthenticated recovery.

## 4. Staff access and audit

Implement explicit RBAC with least privilege, scoped resources, time-bounded access and periodic review. Separate support, moderation, finance, privacy and security roles. Sensitive actions require reason codes and immutable audit. High-impact actions may require dual control. A client-side admin flag is not authorization.

## 5. Reporting, moderation and appeals

Reports need clear categories, target reference and evidence handling. Moderation actions include warning, content restriction, temporary limits, suspension and removal, each with policy basis, duration and appeal path. Evidence visibility is restricted. Appeals should be independently reviewed when feasible. Publish clear user-facing decision status without exposing reporter identity or internal signals.

## 6. Privacy rights workflow

Support access, correction, export, deletion and objection requests with identity verification proportional to risk. Track request scope, legal hold, processors, export generation, deletion propagation, exceptions and completion evidence. Do not promise immediate deletion where backup/legal retention obligations apply. Minimize data collected for analytics and advertising; consent withdrawal must propagate to relevant processors.

## 7. Security operations

Maintain incident severity levels, on-call ownership, containment authority, evidence preservation, credential rotation, session revocation, user notification assessment and post-incident review. Monitor OTP abuse, account takeover, unusual staff access, report abuse, payment mismatch and queue backlog. Logs must redact tokens, OTPs, private message content and unnecessary personal data.

## 8. Data retention and cross-border handling

Define purpose, legal basis, retention period, access region, processor, deletion mechanism and transfer safeguards for each data class. Do not infer jurisdictional compliance from app-store availability. Obtain qualified legal review for target markets before production data collection.

## 9. Operational runbooks

Required: account takeover; lost device; OTP abuse/provider outage; staff account compromise; report escalation; appeal; media takedown; payment dispute; privacy request; data breach; backup restore; data deletion; law-enforcement request handling.

## 10. File and service sequence

After owner authorization: staff identity/RBAC; support case service; report/moderation service; recovery/session controls; privacy request service; audit events; dashboards and runbooks. Each service needs a canonical owner and data-retention policy before schema work.

## 11. Acceptance evidence — future only

Verify role boundaries, audit completeness, appeal independence, recovery abuse resistance, export authorization, deletion propagation, legal-hold behavior, attachment quarantine, incident response tabletop and log redaction. No tests or drills run here.

## 12. Stop/go and non-actions

Stop if staff owner, escalation coverage, privacy/legal basis, retention, appeals independence or incident authority is unresolved. No tickets, reports, user data, staff roles, database, providers, source, tests, builds or deployment changed.