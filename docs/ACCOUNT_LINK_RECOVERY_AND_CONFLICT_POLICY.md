# Gapino account-link recovery and conflict policy

## Status and scope

Design-only policy for the proposed PHP-to-Supabase identity link. It complements the endpoint contract, legacy-account linking plan, challenge design, audit design, and database privilege design.

No recovery endpoint, support workflow, database table, migration, account change, or authentication setting is implemented by this document. No tests, runtime execution, or APK build were performed.

## Core invariants

1. A PHP account and a Supabase Auth identity are separate principals until the server verifies both and commits an explicit mapping.
2. A phone-number match by itself is never sufficient to merge or link accounts.
3. Existing mappings are never silently overwritten, transferred, or reassigned.
4. A failed or ambiguous recovery attempt must not weaken the normal sign-in requirements.
5. Support staff must not ask users to send passwords, OTPs, bearer tokens, recovery codes, or full session exports.
6. Every recovery decision must be attributable to a controlled process, with minimal audit data and restricted access.

## Conflict classes and required outcomes

### Same verified pair is already linked

Return idempotent success. Do not create a second mapping or consume unrelated challenges. Record only the minimum event needed to distinguish a retry from a new link.

### PHP account is already linked to a different Supabase identity

Reject with a generic conflict response. Do not replace the current mapping, even if the requester claims to have lost access to the previous identity. Route the case to account recovery.

### Supabase identity is already linked to a different PHP account

Reject with a generic conflict response. Do not move the identity to the currently authenticated PHP account. Route the case to recovery and preserve both records.

### Verified phone values differ or verification evidence is missing

Do not link. Do not infer ownership from profile metadata, user-entered phone fields, or support messages. Use the recovery process only if an independent proof path exists.

### PHP account is blocked or under a security restriction

Do not link, provision, or bypass the restriction. Refer to the existing moderation/security review process. Recovery must not erase a block or moderation state.

### Database or provider result is ambiguous

Fail closed. Do not report success, do not issue a replacement mapping, and do not retry a non-idempotent operation blindly. Use the correlation ID and server-side transaction outcome to reconcile before another attempt.

## Lost phone or inaccessible legacy number

A user who cannot receive a fresh verification code at the phone already associated with the legacy PHP account cannot complete the standard self-service link flow.

A separate recovery path may be considered only after the project defines:
- which independent evidence is accepted;
- how the evidence is verified without relying on the inaccessible phone alone;
- who is authorized to review the request;
- how reviewer actions are recorded and separated from ordinary support;
- how to notify the account owner through an existing trusted channel;
- how to impose a review delay or hold when takeover risk is elevated;
- how to reject cases where evidence is insufficient.

Do not invent a fallback based solely on display name, avatar, email text, device identifier, IP address, social profile, or knowledge of public account details. These are not reliable ownership proofs.

If no independent proof method is available, preserve the existing account and decline the link rather than transferring it.

## Suspected account compromise

If either credential or account may be compromised:
1. Stop linking and provisioning.
2. Preserve existing mappings and account records.
3. Follow the established account-security process to secure the affected identity.
4. Revoke sessions only through the relevant provider's supported server-side mechanism and only after confirming the correct account.
5. Require fresh authentication after recovery.
6. Resume linking only when both identities can be independently verified and no unresolved conflict remains.

Do not use account linking as a way to regain access to an account under active compromise investigation.

## Unlinking and changing a linked identity

Unlinking is a high-impact security operation and is not the inverse of ordinary linking.

Before any unlink feature is considered:
- require recent re-authentication of the currently linked identity;
- verify the user controls a durable sign-in method that will remain after unlinking;
- explain which services and records depend on the mapping;
- prevent removal if it would orphan the account or break required access;
- revoke or rotate relevant sessions using provider-supported mechanisms;
- write an immutable audit event;
- apply a cooling-off or manual review for high-risk changes where appropriate.

Never allow a client to submit an arbitrary replacement Supabase UUID. A replacement must use the full dual-proof process and must not overwrite a conflicting mapping. Until these requirements are implemented and reviewed, unlinking and reassignment should remain unsupported.

## Account merge policy

Do not merge two PHP user rows as part of identity linking. Existing foreign keys may reference messages, conversations, reports, subscriptions, payments, wallet history, rewards, and other records. A row merge is a separate data migration with its own ownership, duplicate handling, financial-ledger, moderation, and audit requirements.

If two accounts appear to belong to one person:
- preserve both accounts during investigation;
- do not move messages, balances, purchases, reports, or moderation history automatically;
- do not combine or transfer Gold balances or paid entitlements;
- require a separately approved merge specification and recovery plan before any data movement.

## User-facing error principles

- Use neutral wording that does not disclose whether another person's phone, PHP account, or Supabase identity exists.
- Distinguish a generic verification failure from a support escalation without exposing which internal check failed.
- Provide a stable reference/correlation ID for support where appropriate; it must not grant access.
- Never reveal internal user UUIDs, Supabase subjects, mapping state, challenge hashes, or provider details to an unauthenticated caller.
- Do not promise a recovery time or outcome before a reviewer has completed the process.

## Audit and reviewer controls

A recovery case record, if later approved, should contain only a case identifier, internal account references needed by authorized reviewers, reason category, status, timestamps, reviewer identity, decision code, and correlation IDs. Keep evidence documents in an approved restricted system rather than copying them into application logs.

Require separation of duties for exceptional identity transfers: the person requesting or initiating a change must not be the sole approver. Review access itself should be logged. Define retention and deletion rules before collecting any evidence.

## Rollback and incident handling

- A failed link transaction must leave the mapping and challenge unchanged, except for a committed failed-attempt counter update where applicable.
- A successful committed link must not be "rolled back" by deleting the mapping without a controlled unlink/recovery procedure.
- If an incorrect mapping is discovered, freeze further link changes and use an audited correction procedure with verified ownership of both identities.
- Preserve evidence needed for incident review while avoiding secrets and unnecessary personal data.
- Document the rollback owner, approval requirement, and notification policy before launch.

## Decisions required before implementation

- Which independent recovery proofs, if any, can actually be supported by the deployed providers.
- Whether manual review is available and who can authorize exceptional cases.
- How provider sessions are revoked and how users are notified.
- Whether unlinking is out of scope for the first release; recommended: yes.
- Whether account merge is permanently separate from identity linking; recommended: yes.
- Retention, reviewer access, escalation, and incident-response requirements.

## Explicit hold

This policy authorizes no recovery or unlink endpoint, manual-review tool, database migration, PHP code, Supabase configuration, SMS-provider setup, account linking, account merge, Flutter integration, tests, PHP execution, Flutter analysis, or APK build. All remain paused pending explicit approval.
