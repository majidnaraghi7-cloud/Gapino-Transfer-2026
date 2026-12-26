# Gapino — Support, Help and Moderation Entry-Point Static Audit

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Method: read-only inspection of the active Flutter source and existing backend/moderation audit records.

## Scope and evidence boundary

Reviewed `lib/main.dart` management, rules/help, discovery, profile and navigation surfaces; the API client and previously recorded PHP/schema moderation findings. This is a source-level review only. It does not establish deployed service behavior, runtime correctness, or legal compliance.

No application code, database object, account data, API request, test, Flutter analysis, app execution, PHP/Composer command, migration, RPC, deployment, or build was changed or run.

## Findings

### SUP-01 — No dedicated customer-support workflow is present in the active page catalogue

The inspected `lib/main.dart` declares the visible page classes for home, discovery, games, achievements, advertising, messaging, Gold, settings, themes and profile, plus management and feature/rules information. No dedicated support/ticket/contact page class or support submission flow was found in this active source file.

**Impact:** Users do not have a demonstrated in-app path to create a support request, attach context, track its status, or receive a support response.

**Required direction:** Define a support request contract with authenticated ownership, category, message limits, optional attachment references, status lifecycle, response history, retention and abuse/rate limits. Add a client support inbox/form only after identity and media authorization are settled. Do not route support requests to a public chat or expose private account data to staff unnecessarily.

### SUP-02 — Help/rules page is informational, not an operational reporting channel

The `FeaturesRulesPage` lists product areas and social rules. Its text asks users to use a reporting path when they see violations, but the reviewed page does not implement a report action, target selector, submission form or confirmation tied to a server record.

**Impact:** The policy wording promises a reporting route that is not evidenced in the active UI. Users may reasonably expect a report capability that they cannot actually invoke.

**Required direction:** Add a clear report action at relevant content/profile/message surfaces, with explicit target type, target ID, reason, optional context, duplicate handling and user-visible receipt. Keep sensitive report content private and never trust a client-provided moderator role.

### SUP-03 — Management controls are intentionally disabled notices

The management page contains entries for ad review, reports/violations, groups/channels and user/access management. Each entry opens an explanatory notice rather than a queue or action screen. The page explicitly states that tools remain disabled until a manager account and secure server service are connected.

**Impact:** This is a transparent placeholder, not a functioning moderation console. There is no demonstrated server-side authorization boundary or review/audit workflow in the client.

**Required direction:** Implement a server-authorized moderator console only after identity/session and role authorization are finalized. Enforce authorization on every server operation; use immutable moderation decision history, reason codes, evidence access controls, appeal/reversal handling and least-privilege roles.

### SUP-04 — No in-app account-access or privacy request workflow is demonstrated

The inspected active profile/settings surfaces expose local profile editing and device preferences. No operational account export, account deletion, privacy request, support escalation or data-retention request flow was found in the reviewed client pages.

**Impact:** Users cannot be shown a complete lifecycle for account and privacy requests from the current app UI.

**Required direction:** Define export/deletion and retention semantics across PHP, Supabase, Storage, message/media records, logs and backups before adding UI. A client-side delete button alone must never imply that all server and backup copies were erased.

### SUP-05 — Backend moderation prerequisites remain unresolved

The existing moderation audit records that a `reports` table exists but the inspected PHP API has no report intake or moderator queue endpoints; `is_admin` is loaded in the user record but no admin-only moderation route is implemented; no user-to-user block relationship/API was found; and the message/conversation paths do not enforce bilateral user-block relationships.

**Impact:** Enabling the current management UI without server-side authorization, report intake, block enforcement and audit history would create a misleading and unsafe control surface.

**Required direction:** Follow dependency order: identity/session foundation → server-enforced block graph → report intake and private queue → centralized moderator authorization and immutable audit history → appeals/support workflows → client surfaces. Keep moderation actions unavailable until their server-side enforcement exists.

## Positive observations

- The management page clearly marks unavailable controls as locked and explains their prerequisites.
- The rules page communicates expected social conduct.
- Local profile editing is explicitly labelled as device-local.
- The advertising area distinguishes local drafts from actual submission/publication.

## Acceptance criteria for the eventual implementation

- A user can submit a report from the relevant content surface and receive a non-sensitive receipt/reference.
- A user can block/unblock another account, and the server enforces the relationship across discovery, messaging and content access.
- A moderator can access only authorized queues and evidence; all decisions are attributable and auditable.
- Support requests are private, owner-scoped and have a visible status/response lifecycle.
- Account export/deletion requests have documented server-side and retention behavior.
- Client UI never claims that a local preference or disabled preview enforces a server privacy/security rule.

## Workflow and non-action check

The active APK workflow was re-read before this documentation-only update. Its push branch filters are `main` and `feature/premium-gapino-redesign`; its pull-request target is `main`, with source/build path filters that do not include `docs/**`. The separate APK-only workflow is manual-dispatch only. The ZIP extraction workflow is also manual-dispatch only and, if manually invoked, targets `main`; it was not invoked. This report is confined to `docs/` on `design/no-ci-completion`.

No source code, database schema/data, RLS policy, function, trigger, bucket, Auth/SMS setting, workflow, app, test, analysis, PHP/Composer command, migration, RPC, deployment or APK/AAB build was changed or run. The default branch `main` remains untouched.
