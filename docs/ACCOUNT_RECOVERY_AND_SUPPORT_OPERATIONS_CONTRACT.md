# Gapino — Account Recovery and Support Operations Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only operational contract. No support inbox, recovery endpoint, reviewer account, database object, PHP/Flutter code, provider, or deployment is created or changed.

## 1. Purpose and boundaries

Define a safe, auditable support process for sign-in failures, lost-device reports, inaccessible phone numbers, suspected account compromise, blocked accounts, and PHP/Supabase identity conflicts.

This contract is operational policy, not proof that a staffed support team, verified contact channel, recovery evidence provider, or moderation console currently exists. The repository's management UI explicitly marks moderation/support capabilities as inactive, and the backend README describes a development foundation rather than a production-approved service.

Keep these processes separate:
- **Authentication recovery:** proving control of an account and issuing a fresh session.
- **Security incident response:** containing suspected compromise and revoking sessions.
- **Moderation appeal:** reviewing a platform restriction; it is not a way to bypass a block.
- **Identity linking:** proving control of both PHP and Supabase principals.
- **Account merge:** a separate data migration; ordinary support must never merge accounts or transfer balances/content.

## 2. Supported request categories

Use a small fixed category set:
- sign-in or OTP delivery problem;
- lost device / request to revoke a session;
- inaccessible or changed phone number;
- suspected account compromise;
- blocked or restricted account review;
- PHP/Supabase identity-link conflict;
- privacy, report, or moderation concern;
- general product support.

Do not ask the user to choose a category that reveals whether a phone number or account exists. Public-facing intake responses should be neutral and consistent.

## 3. Intake: collect the minimum, never secrets

An intake record may contain:
- random case reference;
- category and short user-authored description;
- created/updated timestamps and status;
- a safe reply channel supplied by the requester;
- non-sensitive app version/platform details if needed;
- a coarse urgency flag and correlation/request ID where available.

Do not request or accept:
- password, OTP, bearer/access token, refresh token, recovery code, private key, full session export, database credential, or screenshot that exposes these values;
- full payment-card/bank credentials;
- another person's private messages or identity documents through an unapproved channel;
- unnecessary precise location, device fingerprint, contact list, or unrelated personal data.

If a user sends a secret unsolicited, do not quote it back or copy it into case notes. Follow the approved incident process to invalidate/rotate it where applicable and tell the user to use the official sign-in/security flow. Never ask them to send it again.

Do not establish an intake form or support email address until the owner has verified that the channel exists, is controlled, encrypted/access-restricted as appropriate, and has an assigned operator.

## 4. Case lifecycle

Recommended states:
1. `received` — a case reference exists; no ownership conclusion has been made.
2. `triage` — category, urgency and scope are assessed.
3. `awaiting_user` — a safe clarification is required; do not request secrets.
4. `proof_pending` — an approved ownership proof is being verified.
5. `security_hold` — account/link/session changes are frozen due to risk or conflict.
6. `in_review` — an authorized reviewer is evaluating the case.
7. `approved` — the exact approved action and scope are recorded.
8. `declined` — proof or authority was insufficient; preserve existing account state.
9. `completed` — the approved action is confirmed by system evidence.
10. `closed` — user has been informed through an approved channel and retention rules apply.

State changes require an actor, timestamp, reason code, and case reference. A case being received, reviewed, or approved does not itself prove that an account action succeeded.

## 5. Triage and escalation

### Routine sign-in / OTP delivery

- Direct users to the normal sign-in flow and neutral retry guidance.
- Do not disclose whether a phone number is registered.
- Distinguish a delivery delay from an invalid/expired challenge without exposing provider diagnostics.
- Escalate repeated delivery failures or suspicious volume to security/operations.
- Do not manually issue an OTP or ask a staff member to relay one.

### Lost device

- If the user still controls the registered phone, require fresh standard authentication before sensitive account changes.
- Once the PHP session registry and revoke endpoint exist, guide the user through revoke-one-device or logout-all.
- Until server-side revocation exists, explain that deleting the app or clearing local data does not revoke a copied token. Do not claim remote logout is complete.
- Do not revoke sessions based solely on an unverified support message.

### Inaccessible phone number

- Do not bypass OTP based on profile name, avatar, device label, IP address, social account, email text, public facts, or knowledge of an account ID.
- Use exceptional recovery only if an independent proof method is formally approved, supported by a real trusted provider/channel, and assigned to authorized reviewers.
- If no such proof exists, decline transfer and preserve the existing account. This is safer than transferring access on weak evidence.

### Suspected compromise

- Set a security hold; stop account linking, phone changes, unlinking, and account merge.
- Use only confirmed server/provider controls to revoke sessions after resolving the exact principal.
- Preserve relevant audit evidence while limiting access and retention.
- Require fresh authentication after containment.
- Escalate potential financial/Gold/payment abuse to a separately authorized ledger review; never edit balances manually through support.

### Blocked or restricted account

- Keep platform suspension separate from user-to-user blocking.
- Route appeals to an authorized moderation reviewer, not the authentication recovery queue.
- Support staff cannot remove restrictions or set admin flags.
- A recovery decision cannot erase reports, moderation history, or restrictions.

### PHP/Supabase identity conflict

- Freeze link/unlink changes and preserve both principals and current mappings.
- Require independent proof of both identities under the approved linking challenge.
- Never transfer a mapping because phone strings match or because one identity is inaccessible.
- Never merge accounts, messages, reports, subscriptions, purchases, or Gold as part of a support ticket.

## 6. Evidence and reviewer authorization

Before any exceptional recovery path is activated, the owner must document:
- which independent proof sources are actually available;
- what exact claim each source proves and its limitations;
- how the source is authenticated without relying on the inaccessible factor;
- who can review, who can approve, and who can execute;
- how the user is notified through an existing trusted channel;
- how elevated-risk cases receive a cooling-off period or second review;
- how evidence is stored, accessed, retained and deleted.

Use separation of duties for identity transfer or other high-impact recovery: requester/initiator must not be the sole approver. Reviewer roles must be server-enforced, deny by default, and never inferred from a client-side admin flag or hidden UI. Every read of sensitive case evidence and every privileged decision must be auditable.

If there is no independent proof method, no authorized reviewer, or no trustworthy notification channel, the only permitted outcome is to preserve the existing account state and decline the transfer.

## 7. User communication rules

Use neutral, non-enumerating language. Example templates:

- **Receipt:** “We received your request. Your reference is [case reference]. This message does not confirm account ownership or a change to your account.”
- **More information:** “We need additional information that does not include passwords, verification codes, or session tokens. Please use only the official support channel.”
- **Security hold:** “Some account changes are temporarily paused while the request is reviewed. This does not mean ownership has been confirmed.”
- **Insufficient proof:** “We could not verify the required account control, so no account transfer or identity change was made.”
- **Completed action:** “The approved action has been completed.” Use only after system evidence confirms the exact action.
- **Service limitation:** “Remote session revocation is not available for this account flow yet. Signing out locally does not guarantee that a copied credential is invalidated.”

Never promise a completion time or outcome unless a real service-level commitment has been approved and can be met. Do not reveal internal user IDs, Supabase subject IDs, phone-registration status, provider responses, risk rules, or another person's case.

## 8. Audit, privacy and retention

Keep the case system separate from ordinary chat/message storage. Record only:
- case ID;
- category and status transitions;
- minimal account reference available only to authorized reviewers;
- reviewer/approver identities;
- decision and action codes;
- timestamps and correlation IDs;
- a pointer to separately protected evidence, if collection is approved.

Do not store raw OTPs, bearer credentials, full request headers, unnecessary message content, or raw identity documents in application logs. Define retention and deletion periods before collecting evidence. Restrict exports, log reviewer access, and review access periodically. Do not use support cases for marketing, profiling, or unrelated product analytics.

## 9. Operational prerequisites and launch gates

Before a real support/recovery workflow is announced:
1. A verified support channel and named operational owner exist.
2. A restricted case store and role-based reviewer access are implemented.
3. The recovery proof method and escalation authority are documented and tested.
4. PHP server-side sessions, current-session logout and session revocation are implemented before promising remote device logout.
5. OTP delivery-state and atomic challenge-consumption defects are resolved.
6. Account-block and moderation authorization are server-enforced.
7. Identity-link challenges and conflict handling are implemented separately.
8. Privacy notice, retention, deletion, incident response and user communications are approved.
9. Authorized security/abuse tests and operational drills are completed after the owner lifts the current QA hold.

## 10. Explicit hold and non-actions

This document does not create a support form, email address, hotline, helpdesk, reviewer role, admin endpoint, case table, recovery proof provider, manual override, session revoke route, PHP/Flutter code, database object, Supabase setting, or production workflow.

No account was inspected or changed; no real user evidence was collected; no support case was opened. No test, app execution, PHP/Composer command, Flutter analysis, database mutation, migration, RPC, deployment, workflow dispatch, or APK/AAB build was performed. All remain paused pending explicit authorization.
