# Gapino report identity and moderation contract

**Status: design contract only — not an applied migration or production fix.**  
Branch: `unified-repair/2026-12`

## Confirmed client behavior

`lib/services/supabase_account_service.dart` currently inserts a row into `reports` with these fields:

- `reporter_id`: copied from the current client session UUID;
- `target_type`, `target_id`, `reason`, `details`: client-supplied report attributes.

The client validates the target type against `profile`, `post`, `message`, `story`, `group`, and `page`, and checks basic string lengths. These checks are usability validation, not authorization. A client-supplied reporter UUID must never be treated as proof of identity.

## Required server contract

The eventual authenticated RPC should:

1. Derive the reporter exclusively from `auth.uid()`; reject a null authenticated identity.
2. Accept only the report attributes, never a reporter UUID.
3. Validate target type against the canonical target registry and validate the target identifier against the actual target table/type. Do not rely on client validation.
4. Enforce target visibility and privacy rules without disclosing whether a private target exists to an unauthorized reporter.
5. Apply server-side rate limits and duplicate-report policy using a stable, documented key (for example reporter + target + normalized reason + policy-defined time window).
6. Insert the report and its audit metadata atomically; the caller must not be able to set moderation status, reviewer identity, timestamps reserved for the server, or internal notes.
7. Grant execution only to the intended authenticated role; revoke unintended PUBLIC/anon execution. Use a fixed `search_path` and schema-qualified object references.
8. Return only a non-sensitive receipt (for example report ID and submitted timestamp); never expose reviewer notes or other reporters' records.
9. Keep moderation reads and state transitions in separately authorized staff-only paths, with an immutable audit trail for reviewer actions.

## Required client transition

After the server contract and migration history are reconciled, replace the direct table insert with the agreed RPC. Remove `reporter_id` from the client payload entirely. The client should continue to treat the server as authoritative and surface a generic success receipt; it must not infer that a report was upheld or that enforcement occurred.

Do not add a guessed RPC call before its exact name, argument types, return shape, grants, and deployed migration are established.

## Schema reconciliation prerequisites

The repository branch inspected for this work contains no authoritative ordered `supabase/migrations` baseline. Before authoring or applying the concrete SQL migration, obtain and reconcile:

- the exact `reports` table definition, including identifier types, defaults, constraints, indexes, and triggers;
- all existing RLS policies and table grants for `reports`;
- canonical target table names and key types for every supported `target_type`;
- existing report duplicate/rate-limit rules, if any;
- moderation roles, reviewer tables, audit tables, and staff authorization helpers;
- any legacy PHP/JWT report path and the intended single authority during transition.

A prior live read-only inspection is not a substitute for the complete ordered migration history. No live database change is authorized by this document.

## Acceptance evidence required

- A caller cannot submit a report as another user, even by changing the request body.
- Anonymous callers cannot submit reports.
- Unsupported target types and invalid/nonexistent targets are rejected without leaking private-object existence.
- Duplicate/rate-limit behavior is deterministic and server-enforced.
- Ordinary users cannot set moderation status, reviewer fields, or read private moderation data.
- Authorized reviewer actions are attributable and auditable.
- The Flutter client sends no reporter identity field.
- Unit, integration, RLS, abuse/rate-limit, and account-switch tests pass in an isolated environment.

## Current status

**Open / P0 security contract.** This document records the required design and the confirmed client-side identity field. It does not claim the server is currently vulnerable, because the deployed RLS policies, grants, triggers, and table constraints have not been reconciled here. It does not claim a fix has been implemented.


## Staff roles and case workflow supplement — 2026-12-27
See [PR10_MODERATION_ROLES_AND_CASE_AUDIT_CONTRACT.md](PR10_MODERATION_ROLES_AND_CASE_AUDIT_CONTRACT.md) for the proposed separation of member, moderator, senior moderator, administrator and canonical owner capabilities; server-controlled case transitions; conflict-of-interest controls; append-only audit events; and required schema/RLS prerequisites. No role model or moderation RPC was inferred or added.


## Anti-abuse integration follow-up
See `docs/PR10_ANTI_ABUSE_ACCOUNT_INTEGRITY_AND_APPEALS.md` for layered report/OTP throttling, duplicate suppression, report-brigading safeguards, privacy-minimized risk signals and user appeals. The reviewed client still performs a direct `reports` insert with a client-supplied `reporter_id`; do not treat client validation as authorization. No deployed RLS or server configuration was changed or verified in this branch-only task.
