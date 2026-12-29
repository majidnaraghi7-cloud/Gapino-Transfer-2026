# Account lifecycle, deletion and data-rights security contract

**Status: branch source audit and design contract only. No Auth account, live user data, database object, Storage object, session, provider setting or deployment was changed.**

## 1. Confirmed branch baseline

- `SupabaseAuthService` exposes the current user/session, Auth state changes, phone OTP sign-in/verification and a direct `signOut()` wrapper.
- OTP profile provisioning includes a best-effort cleanup sign-out if provisioning fails while the newly authenticated user is still active.
- `SupabaseAccountService` supports own-profile reads/updates, avatar replacement, report submission and recipient-scoped notifications. No account deletion, deactivation, export, retention request or global session-revocation method was found in the reviewed service.
- `SupabaseBootstrap` initializes Supabase without an app-defined secure `LocalStorage` adapter. Existing branch notes identify SharedPreferences-backed default persistence and a required migration before secure storage can safely replace it.
- The repository snapshot does not contain an authoritative complete Supabase migration chain. Auth provider settings, deployed triggers, deletion functions, storage policies, backups and legacy PHP account paths were not verified in this pass.
- These observations describe the inspected branch only; they do not prove the absence of provider-native controls or legacy endpoints.

## 2. Account lifecycle state machine

Define server-authoritative account states and permitted transitions:
- **ACTIVE** — normal authenticated access.
- **DEACTIVATION_PENDING** — user-requested temporary suspension with a documented reactivation window.
- **DEACTIVATED** — sign-in and public discovery restricted; retained data handled under the declared retention policy.
- **DELETION_REQUESTED** — authenticated request recorded with timestamp, actor, request ID and confirmation state.
- **DELETION_COOLDOWN** — cancellation window, if offered, with narrowly scoped account access only for cancellation.
- **DELETION_PROCESSING** — server-controlled, idempotent workflow with progress and retry tracking.
- **DELETED / PSEUDONYMIZED** — account identity and personal data removed or irreversibly pseudonymized to the extent required by law and documented product policy.
- **LEGAL_HOLD / SECURITY_HOLD** — restricted exception requiring documented basis, minimum scope, review date and audited authorization.

Clients must never directly set account state, deletion completion, hold status, retention deadline or processing outcome.

## 3. Authentication and session revocation

- Normal sign-out must clear local in-memory state and the active device session without claiming that other devices were signed out.
- Provide a server-authorized revoke-all-sessions operation with recent reauthentication, explicit confirmation and audit record.
- Revoke refresh-token/session families using supported Supabase Auth/provider controls; verify actual semantics against the deployed Auth version and configuration before implementation.
- Define whether password/phone changes, recovery, account deletion and suspected compromise trigger revocation of other sessions.
- A session revocation request must be idempotent and safe under retry; do not accept a client-supplied user UUID as the authority.
- On sign-out, account switch, expiry or revocation, invalidate active page state, subscriptions, cached private profiles, messages, media URLs and pending operations for that account.
- A local sign-out must not be represented as proof that a stolen token or every remote session has been revoked.

## 4. Deletion workflow and data inventory

Before implementing deletion, build a complete data inventory across:
- Auth identity, linked identities, phone/email identifiers and provider metadata;
- profile fields, avatar files and account preferences;
- posts, stories, comments, reactions, reports and moderation case references;
- conversations, memberships, messages, attachments and notifications;
- follows, blocks, groups, channels, marketplace listings and user-generated media;
- wallet balances, Gold purchases, transaction ledger, rewards, refunds and payment-provider receipts;
- support requests, security events, legal records and abuse-prevention records;
- analytics, crash reports, push tokens, search indexes, caches, exports and third-party processors;
- backups, snapshots, replicas, logs and disaster-recovery copies.

For every category specify owner, purpose, legal basis, retention period, deletion/pseudonymization action, backup expiry, third-party propagation and exception path. Financial ledger integrity, fraud prevention, legal obligations and moderation evidence may require restricted retention; never promise total immediate erasure if a lawful retention exception applies. Keep retained data minimized, access-restricted and separated from ordinary product use.

## 5. Idempotent deletion orchestration

- The request must be bound to the authenticated principal server-side and require recent reauthentication or equivalent step-up verification.
- Use a durable deletion job with a unique request ID, explicit stages, retry policy, bounded batches, audit trail and a terminal state.
- Replays with the same request ID and same actor/payload return the existing job; changed actor/payload is rejected.
- Prevent new writes, follows, uploads, purchases, messages and push-token registration after the account enters the deletion freeze state.
- Delete or anonymize owned content according to the documented social-content policy; preserve conversation integrity for other participants without exposing the deleted person's private profile.
- Remove Storage objects through supported Storage APIs and owner-safe cleanup, not direct mutation of `storage.objects`.
- Delete provider identities and revoke sessions at the correct stage; do not remove the only recoverable identity before dependent cleanup jobs are durably recorded.
- Make every stage resumable after timeout, worker restart or partial failure. Record failures without storing tokens or sensitive payloads in logs.

## 6. Export and access requests

- Provide an authenticated, rate-limited export request with step-up verification, job status and short-lived download access.
- Export only data the requester is entitled to receive; exclude other users' private messages, private profile fields, moderation secrets, credentials, tokens and internal security controls.
- Define export formats, scope, processing time, expiry and secure delivery.
- Do not place export archives in public buckets. Use private storage, short-lived links, download audit and automatic expiry.
- Ensure export jobs are account-bound and cannot be accessed after account switch or by guessing a job identifier.

## 7. Secure session storage migration dependency

- Preserve existing users' valid sessions during migration from current SDK-backed SharedPreferences storage to platform secure storage.
- Determine the exact resolved SDK key, serializer, platform files, minimum Android API and backup/restore behavior before coding.
- Read and validate the legacy value, write to secure storage, read it back, verify equivalence, activate the secure adapter, and only then remove the legacy value.
- Migration must be idempotent and resumable. On failure preserve a safe recovery path; never silently write credentials back to plaintext.
- Never log access tokens, refresh tokens, OTPs, serialized sessions or secure-store contents.
- Treat secure-store/Keystore invalidation as explicit reauthentication, not plaintext fallback.
- This migration contract is documented separately in `docs/PR10_SECURE_SESSION_MIGRATION_STATE_MACHINE.md`; no adapter or dependency is claimed implemented.

## 8. Required evidence before implementation

Reconcile the complete deployed Supabase migration chain and Auth configuration; session/token lifetime and revocation semantics; all RLS policies, grants, triggers and SECURITY DEFINER functions; Storage buckets and cleanup jobs; legacy PHP endpoints; payment and marketplace retention obligations; third-party processors; backup and log retention; and applicable privacy/legal requirements for the launch markets. Identify a canonical deletion owner and operational escalation path. Do not invent schema or deploy an unreviewed destructive workflow.

## 9. Acceptance scenarios (not run)

- Normal sign-out clears the active device's private state and does not falsely claim global revocation.
- Revoke-all-sessions is server-authorized, step-up protected, idempotent and verified against actual Auth behavior.
- A deleted/deactivated account cannot create new messages, uploads, follows, purchases or push registrations.
- Account deletion is resumable and safe after a crash at every stage.
- Repeating the same deletion request does not duplicate destructive work; altered actor/payload is rejected.
- A deletion job never deletes another user's objects or private records.
- Other conversation participants retain only the data permitted by policy; deleted account identity is not unintentionally exposed.
- Export never includes other users' private data, tokens or internal moderation/security fields.
- Export download URLs expire and cannot be reused by another account.
- Backup, analytics, logs and third-party processors follow documented retention and propagation rules.
- Legal/security holds are narrowly scoped, audited and reviewed.
- Secure session migration preserves valid sessions and never falls back to plaintext writes.

## 10. Explicit non-claims

No deletion/export/revocation endpoint, schema, Auth setting, retention job, backup policy or provider integration was inspected or changed in this pass. No live accounts or data were modified. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.


## Account integrity and appeal dependency
See `docs/PR10_ANTI_ABUSE_ACCOUNT_INTEGRITY_AND_APPEALS.md`. Account restrictions, OTP abuse controls and suspected-compromise recovery must be auditable, proportionate and appealable. Security telemetry needs documented retention and must not be retained indefinitely under the guise of account lifecycle management. Global session revocation semantics still require verification against the deployed Auth configuration.



## Implementation status — 2026-12-27

A private RLS-enabled account deletion request queue now supports authenticated request creation, status lookup and cancellation while the request is pending. The app exposes these actions and accurately tells users that a request is not the same as completed deletion. No worker currently calls Auth Admin delete-user or purges related data; final retention periods, financial-record handling, backup expiry and legal exceptions must be approved before that worker is deployed.

A private support ticket/reply system is also deployed, with per-user ticket listing, moderator queue, internal-message filtering, status transitions and audit records.
