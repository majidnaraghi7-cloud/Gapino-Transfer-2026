# Moderation roles, case workflow and audit contract

**Status: design and source-review contract only. No moderation RPC, role, policy, table, UI action or live database object was added or changed.**

## 1. Confirmed client-side report behavior

`SupabaseAccountService.submitReport` currently validates a six-value target-type allowlist and basic text lengths, then inserts directly into `reports` with `reporter_id` copied from the current client Auth UUID. This is a source-visible client contract, not proof of the deployed table's RLS/grants or proof that a caller can impersonate another reporter. The server must derive identity from the authenticated principal.

The checked-in repository search did not surface a defined moderator/staff role model, moderation review RPC, case audit schema or staff authorization helper. Search absence is not proof that no such object exists in the live project.

## 2. Separate roles and capabilities

Use explicit, server-managed capabilities rather than client booleans or display labels:

- **Member:** submit a report, view only their own permitted submission receipt, block/mute users, appeal an eligible enforcement action.
- **Moderator:** access only assigned/authorized report cases; add internal notes; apply policy-defined reversible actions within scope; cannot grant roles or change owner/admin privileges.
- **Senior moderator:** review escalations and appeals; approve high-impact enforcement under dual-control rules.
- **Administrator:** manage operational settings and staff access within an audited scope; cannot rebind the canonical owner or bypass immutable owner controls.
- **Canonical owner:** highest product governance authority, still authenticated through the canonical server-side binding; no client-supplied UUID or UI flag can confer this role.

Role assignment, revocation, scope, expiry and actor identity must be server-controlled and audited. Avoid a client-editable `profiles.is_admin` or `user_metadata.role` as an authorization source. If roles are stored in JWT claims, define refresh/revocation semantics and do not rely on stale claims for immediate privilege removal.

## 3. Report intake boundary

A trusted RPC/service should:

1. derive reporter exclusively from `auth.uid()`;
2. accept target type/id, normalized reason and bounded details only;
3. validate target existence and reporter authorization without leaking private target existence;
4. apply server-side rate limits, duplicate policy and abuse controls;
5. assign immutable server timestamps and initial state;
6. create case/audit metadata atomically;
7. return only a minimal receipt to the reporter.

The client must not set reporter ID, review status, severity, reviewer ID, internal notes, enforcement outcome, timestamps or appeal decision.

## 4. Case access and workflow

Recommended state machine (exact enum names to be reconciled with the actual schema):

`submitted → triaged → assigned → investigating → actioned | dismissed → appealed → appeal_reviewed → closed`

- Every transition must be validated server-side against the prior state and actor capability.
- A moderator must not review a case involving their own account, a close conflict, or a case they submitted.
- Internal notes and evidence references are private staff data; they must never be returned through member-facing report queries.
- Evidence access must be least-privilege, time-bounded where practical, and logged.
- Enforcement actions must reference a policy reason and case; high-impact or irreversible actions require senior/dual approval.
- Appeals must be reviewed by a different authorized person where staffing allows.
- Case deletion should be prohibited or replaced by retention-controlled archival and immutable audit events.

## 5. Audit and privacy requirements

Record append-only events for report creation, assignment, reads of sensitive evidence, notes, state transitions, enforcement, reversal, appeal, role grants/revocations and administrative configuration changes. Each event should capture server timestamp, actor Auth UUID, capability/scope, case ID, action, reason code, outcome and correlation ID. Never log passwords, tokens, OTPs, raw session data or unnecessary sensitive report content.

Define retention, access, export, correction and deletion policy consistent with applicable privacy obligations. Reports must not become a backdoor for staff to browse unrelated private messages or profiles.

## 6. Database and API prerequisites

Before implementation, obtain the full authoritative Supabase migration chain and exact deployed definitions for `reports`, target tables and keys, RLS policies, grants, triggers, role tables/claims, moderation helpers, audit tables, storage/evidence buckets and all legacy PHP/JWT paths. Reconcile how target types map to actual table keys. Do not copy the legacy PHP `reports` schema into Supabase.

For every SECURITY DEFINER function: fixed safe `search_path`, schema-qualified references, strict input validation, actor derived from `auth.uid()`, narrow EXECUTE grants, explicit revocation from PUBLIC/anon where appropriate, no caller-controlled dynamic SQL, and transactionally consistent case/audit writes.

## 7. Acceptance scenarios (not run)

- A member cannot submit a report as another user or set its status/reviewer.
- Anonymous users cannot submit or read private reports.
- Members cannot read other reporters' cases, staff notes or evidence.
- A moderator cannot grant themselves roles, review prohibited conflicts or change canonical owner binding.
- Revoking staff access blocks subsequent privileged calls after the documented token/claim invalidation boundary.
- Every state change and sensitive evidence access creates an immutable audit event.
- Concurrent duplicate submissions follow the server's defined idempotency/rate policy.
- Appeal and escalation controls prevent the same actor from approving their own high-impact action.
- Legacy PHP and Supabase paths cannot create inconsistent or bypassed moderation authority.

## 8. Explicit non-claims

This document does not establish that the live database lacks moderation roles or that deployed RLS is exploitable. It records source-visible client behavior and missing repository evidence. No guessed RPC was wired; no schema, policy, role, report row, staff account, Edge Function, secret, test, build, deployment or merge was changed or performed.

## Current UI and service call-site reconciliation — 2026-12-27

- Re-read the complete checked `SupabaseAccountService` and searched the full `lib/main.dart` for report, block/unblock and support call sites. The service defines `submitReport`, but the inspected main UI contains no located call to it and no report-submission screen/action was evidenced there. A service wrapper alone is not a user-facing moderation workflow.
- `submitReport` inserts directly into `reports` and includes `reporter_id: ownerId` copied from the client Auth session. It validates a fixed target-type allowlist and string lengths locally, but does not call a server RPC or receive a report receipt. These checks do not prove the live table's RLS/grants are unsafe; deployed policy remains unverified.
- The inspected `SupabaseAccountService` has no block/unblock methods, no moderator case listing, no assignment or status-transition calls, no internal-note or evidence-access methods, and no appeal workflow. The checked main UI search also found no report/moderation/block/support action call sites. This is absence in the inspected branch source, not proof of absence in an external or legacy system.
- Repository inventory contains design contracts for report identity, staff roles, privacy/blocking and anti-abuse, but no corresponding moderation Edge Function directory or current ordered Supabase migration chain. The only tracked Edge Function is `media-orphan-cleanup`; it is unrelated to report intake or moderation.
- **Release decision:** reporting, blocking and moderation remain incomplete user-facing capabilities. Do not claim that users can report/block through the current app or that staff can triage/resolve reports until the UI, authenticated server intake, staff-only case workflow, appeals, audit trail and authoritative RLS/grants are implemented and verified.
- Before implementation, reconcile the live `reports` schema, target registry, policies/grants, staff roles and audit objects. Then replace client-supplied reporter identity with a narrowly granted server RPC deriving the actor from `auth.uid()`; add only the UI actions supported by the verified contract.
- This was branch-source and repository-tree review only. No live reports, RLS, roles, staff accounts, RPCs or moderation records were inspected or changed. No tests, analyzer, app execution, CI, build, deployment or merge were performed.



## Implementation status — 2026-12-27

Direct conversations now expose user-facing block and report actions. Reports use the live target-type contract (`user`, `post`, `story`, `message`, `group`, `channel`); user reports populate `target_user_id`, not `target_id`. Moderator report listing and review are server-authorized, with review logic in the private schema, public invoker wrappers and an audit record. Client UPDATE on `public.reports` is revoked. A separate moderator refund review screen is also present.

The UI and service code are committed; compile/runtime and role-based device tests remain pending the quality workflow.
