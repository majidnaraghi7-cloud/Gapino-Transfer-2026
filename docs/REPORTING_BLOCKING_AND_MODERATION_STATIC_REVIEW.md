# Gapino — Reporting, Blocking and Moderation Static Review

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Scope: static source/schema review only. No endpoint was called and no database operation was performed.

## Executive result

The repository contains a basic `reports` table and a management screen that clearly labels moderation tools as inactive. However, the inspected PHP API has no report-submission, report-review, user-block, moderation-action, or admin-management routes. The current backend therefore does not provide an end-to-end moderation workflow.

## Findings

### MOD-01 — Report storage exists, but there is no report API
**Evidence:** `backend/database/schema.sql` defines `reports` with reporter, optional target user, optional message, reason, status and timestamp. The inspected complete route dispatcher in `backend/public/index.php` contains no `/v1/reports` route or equivalent INSERT/SELECT workflow.

**Impact:** A client cannot submit a report through the current API, and moderators cannot retrieve or process reports through it.

**Required remediation:** Add authenticated report submission with server-side validation, target/message ownership and visibility checks, abuse/rate limits, and a separate moderator-only queue and decision endpoint. Keep reporter identity and evidence private.

### MOD-02 — Report row constraints are incomplete
**Evidence:** The table permits both `target_user_id` and `message_id` to be NULL or both to be populated; `reason` is VARCHAR(500) but has no non-empty check; `status` is free-form VARCHAR(20) with default `open`, not a constrained state set. No update/audit fields are present in this table definition.

**Impact:** Malformed or ambiguous reports and arbitrary status values can enter the database if a future endpoint does not enforce invariants. A status change would not have a structured actor/time trail in this table.

**Required remediation:** Define exactly one target form (user or message), trim and validate reason, constrain status transitions, and record moderator actor, decision, timestamps and immutable audit events. Choose either an enum/check constraint or a normalized status model.

### MOD-03 — Admin flag is exposed but no admin authorization boundary exists
**Evidence:** The users schema has `is_admin`; `auth()` loads it into the authenticated user object. The inspected route dispatcher does not use it to guard any admin-only route because no moderation/admin routes exist.

**Impact:** A future admin screen or endpoint must not rely on a hidden UI item or client-supplied role. There is currently no server-enforced moderation authorization contract.

**Required remediation:** Centralize a server-side `requireAdmin` guard, deny by default, avoid client-controlled role changes, log every privileged action, and add authorization tests during the later approved QA phase.

### MOD-04 — No user block relationship or block API
**Evidence:** The schema contains only `users.is_blocked`, which represents platform-level account suspension. There is no per-user block relationship table. No block/unblock endpoint or client API method was found in the inspected `lib/api_service.dart`.

**Impact:** A user cannot block another user through a server-backed relationship. Platform account suspension and user-to-user blocking are different controls and must not be conflated.

**Required remediation:** Add a directed user-block relationship with uniqueness, self-block prevention and timestamps; implement authenticated block/unblock/list operations; enforce blocks in lookup, conversation creation, message send/read and any future social surfaces.

### MOD-05 — Existing messaging routes do not enforce bilateral block rules
**Evidence:** `POST /v1/conversations` checks that the destination user exists and is not platform-blocked, then creates/reuses membership. `POST /v1/messages` checks conversation membership but not whether either participant has blocked the other. The room message route similarly has no moderation state check.

**Impact:** Even after adding a block UI, the server would remain the security boundary; client-side hiding alone cannot prevent delivery.

**Required remediation:** Enforce block and account status checks transactionally on conversation creation and message delivery. Define behavior for existing conversations after a block, and ensure message history/read endpoints follow the same policy.

### MOD-06 — Management screen is intentionally disabled; no report-user action found
**Evidence:** `ManagementPage` labels advertising review, reports/violations, group/channel management and user/access management with lock icons and explanatory dialogs stating that these tools are not connected. The social rules text tells users to report violations, but the inspected UI does not provide a functional report submission flow.

**Impact:** The UI communicates the intended policy but does not yet let users report content or obtain moderation outcomes.

**Required remediation:** Keep these actions visibly marked unavailable until their backend contracts and authorization are implemented. Add contextual report actions to user profiles and messages, confirmation/feedback, report status tracking where appropriate, and a safe appeal/support path.

### MOD-07 — Phone lookup is rate-limited but lacks discoverability consent
**Evidence:** `GET /v1/users/lookup` enforces per-account and per-IP request limits, but looks up any non-blocked user by exact phone number. No discoverability/consent field or opt-out predicate appears in the inspected schema/query.

**Impact:** Rate limits reduce automated enumeration but do not provide user control over whether their phone number can be used to discover their account.

**Required remediation:** Add explicit discoverability preference and consent-aware lookup, default conservatively, provide a user setting to opt out, and avoid returning unnecessary profile information.

## Positive safeguards observed

- The management UI does not pretend the moderation tools are live; it explicitly explains that they are disabled.
- API authentication rejects platform-blocked accounts in the common authenticated request path.
- User lookup has both account-level and IP-level rate limits.
- The report table already provides a starting point for a future report workflow.

## Priority remediation order

1. Define report and block domain rules, privacy and retention policy.
2. Add server-side block relationships and enforce them in all relevant messaging/lookup paths.
3. Add report submission and moderator queue endpoints with strict admin authorization.
4. Add immutable moderation audit trail, status transition rules and appeals/support handling.
5. Add contextual report/block UI and clear unavailable states.
6. Add automated authorization, abuse and regression tests after the owner lifts the test hold.

## Evidence boundary / non-actions

- Findings are based on static inspection of `lib/main.dart`, `lib/api_service.dart`, `backend/public/index.php`, `backend/database/schema.sql` and `backend/README.md`.
- No PHP, Composer, Flutter, SQL, database migration, endpoint, app, test, workflow or APK was executed.
- No source code or database object was changed by this review.
- This is not a penetration test or production security certification.
