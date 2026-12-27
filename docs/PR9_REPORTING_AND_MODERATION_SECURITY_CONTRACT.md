# PR #9 — Reporting and moderation security contract

**Status:** design contract only — no policy or moderation code changed  
**Date:** 2026-12-27  
**Branch:** `release-readiness/2026-12`

## Current client contract observed

`SupabaseAccountService.submitReport` accepts a target type, target ID, reason and optional details. It currently inserts into `reports` with an explicit `reporter_id` equal to the locally authenticated user UUID, plus `target_type`, `target_id`, `reason` and `details`. The client validates the target type against profile/post/message/story/group/page and applies basic length checks.

This is input validation, not an authorization boundary. A modified client can submit arbitrary values. The exact live Supabase `reports` table definition, RLS policies, grants, moderation roles and audit trail are not present in the repository's complete migration history. The legacy PHP `reports` schema is a separate contract and must not be used to infer Supabase policy behavior.

## Submission authorization

1. Derive reporter identity from `auth.uid()` at the database boundary. Never trust a client-supplied `reporter_id`.
2. Require an authenticated, eligible account; apply server-side rate limits and abuse controls.
3. Validate `target_type` against a server-side allowlist and validate the target identifier format for that entity.
4. Verify the target exists and is reportable. Avoid revealing private content or existence details to unauthorized reporters.
5. Apply visibility and block rules without allowing a block to become a universal bypass of reporting safety.
6. Normalize and bound reason/details on the server. Store structured reason codes separately from optional free text.
7. Prevent duplicate spam using a carefully scoped idempotency/deduplication strategy; do not prevent distinct legitimate reports merely because multiple people report the same target.
8. Keep reporter identity and report content private from the reported user and ordinary users.

Prefer a narrow RPC that derives reporter identity and validates target type/existence, or an INSERT policy plus immutable reporter enforcement that is proven against the exact schema. Do not add a privileged function without a fixed safe `search_path`, explicit authorization, restricted EXECUTE grants, and a documented threat model.

## Moderation boundary

- Ordinary users may create reports and, where product policy allows, view only their own submission status. They must not read other users' reports.
- Reported users must not be able to read reporter identity, report details, internal notes, or moderation evidence.
- Moderators receive least-privilege access to assigned queues and only the fields required for review.
- Moderator role assignment must be server-controlled and unavailable to self-service profile updates.
- Moderator decisions, content takedowns, account restrictions, appeals and reversals must be recorded in an append-only audit trail with actor, timestamp, action, target, reason code and correlation ID.
- No client-facing RPC may allow a user to grant themselves moderator/owner privileges or directly change moderation status.
- Define retention, appeal, escalation, emergency handling and legal-request procedures before launch.

## Data minimization and evidence

- Do not automatically copy private message bodies, private profile fields or unrelated personal data into a report.
- Prefer target references and minimal context snapshots with access controls; if evidence snapshots are necessary, define retention and redaction.
- Sanitize rendered details to prevent script/markup injection in moderator tools.
- Do not place OTPs, access tokens, secrets or unnecessary personal data in report text or logs.
- Keep operational logs free of report body text unless explicitly justified and protected.

## Abuse and resilience

- Rate-limit per reporter, target and network/account risk signals with privacy-preserving controls.
- Detect repeated malicious or coordinated reporting without suppressing legitimate safety reports.
- Make report creation idempotent for a stable client request ID; same ID with altered payload must conflict.
- Use transactional creation for report + evidence references + audit metadata when those records must stay consistent.
- Fail closed on missing authorization data. Do not accept client-supplied moderator status or arbitrary target table names.

## Required schema evidence before implementation

Obtain the authoritative Supabase definitions for:

- `reports` columns, constraints, indexes, triggers, RLS policies and grants;
- canonical identity and account-status fields;
- target tables and visibility helpers for each supported target type;
- moderator role storage, assignment process and current privileged RPCs;
- audit/event tables, retention and access policies;
- any report deduplication, rate-limit or abuse-detection functions.

Reconcile against the full live migration chain; do not borrow the legacy PHP report schema.

## Acceptance criteria

- A client cannot submit a report as another user by changing `reporter_id`.
- A client cannot read reports submitted by other users or see reporter identity for reports against them.
- Unknown/nonexistent/inaccessible targets are handled without private-data disclosure.
- Moderation actions require server-authorized roles and are fully audited.
- Concurrent duplicate requests are handled safely without suppressing independent reporters.
- Abuse controls cannot be bypassed by changing the client.
- Tests cover RLS, privilege escalation, target authorization, rate limits, privacy, audit integrity and account switching after explicit test authorization.

## Non-actions

Design contract only. No report row, RLS policy, role, moderation action, audit record, SQL, RPC, live database setting, test, build or deployment was changed.
