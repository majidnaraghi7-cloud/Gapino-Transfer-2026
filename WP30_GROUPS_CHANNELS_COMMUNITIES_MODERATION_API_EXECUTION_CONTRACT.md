# Gapino — WP-30 Groups, Channels, Communities, Public Pages and Moderation API Contract

## 1. Boundary

Builds on WP-04, WP-20, WP-22 and WP-27. Existing simple room routes do not prove full membership, role, invitation, feed, page ownership or moderation workflows. This is a proposed contract, not implementation.

## 2. Distinct product objects

- Group: member-based interactive space with governed membership and roles.
- Channel: publisher-led broadcast stream with controlled posting.
- Community: umbrella entity connecting spaces and shared governance.
- Public page: discoverable publisher/organization presence with explicit administrators.

Do not collapse these into one generic room flag. Each has visibility, lifecycle, owner, role capabilities and publication rules.

## 3. Proposed API domains

- `POST /v1/groups`, `GET /v1/groups/{id}`, `PATCH /v1/groups/{id}`
- `POST /v1/groups/{id}/join-requests`, `POST /v1/groups/{id}/members`
- `PATCH /v1/groups/{id}/members/{user_id}/role`
- `POST /v1/groups/{id}/invitations`, `POST /v1/invitations/{id}/accept`
- `POST /v1/channels`, `POST /v1/pages`
- `POST /v1/content`, `PATCH /v1/content/{id}`, `POST /v1/content/{id}/publish`
- `POST /v1/reports`, `GET /v1/me/reports/{id}`
- Staff-only moderation endpoints under a separately authorized namespace.

All are proposals. Apply WP-27 envelopes, idempotency, cursors and stable errors.

## 4. Role and lifecycle model

Define capabilities rather than relying only on role labels: view, post, moderate, invite, manage members, edit settings, manage integrations and transfer ownership. Owner cannot be silently removed; transfer requires explicit acceptance, re-authentication where appropriate and audit. Last-owner deletion/archive must be blocked or routed through recovery.

Membership states: invited, requested, active, muted, suspended, removed, left, banned. Transitions require actor capability and server validation. Private membership lists must not leak.

## 5. Content lifecycle

Draft → submitted → published → edited/hidden/removed/archived. Moderation states and user-visible publication states are distinct. Comments/reactions inherit parent visibility. Media authorization is delegated to WP-31. Content export/deletion and retention follow WP-22.

## 6. Reports and moderation

Report intake must capture category, target reference, concise explanation and optional evidence reference; never request passwords, OTPs or bearer tokens. Staff actions require scoped RBAC, reason codes, audit trail and appeal route. Evidence access is least-privilege and time-limited. Appeals must be reviewed independently from the original decision where feasible.

## 7. Safety and abuse controls

Rate-limit invitations, joins, posts, comments and reports. Prevent report spam without suppressing good-faith reporting. Detect role abuse, invite bombing, impersonation and coordinated harassment. Block state and account restrictions apply across group discovery and interaction.

## 8. Flutter integration

Keep current Messaging and YOU & ME navigation locations. Groups/channels/pages may be reached through existing approved surfaces, not by unapproved menu rearrangement. Add capability-aware controls, membership status and clear loading/offline/error states. Do not show moderation actions to unauthorized roles.

## 9. File sequence

Fresh-fetch backend router/schema, current room UI/service and relevant feature pages. Implement canonical data model and migration plan first; then authorization policies; membership/roles; invitations; content lifecycle; report/moderation/appeals; notification/media integration. Shared router/schema edits serialized.

## 10. Acceptance evidence — future only

Verify private group non-disclosure, role escalation resistance, last-owner safeguards, invitation replay, idempotent joins, block enforcement, content audience inheritance, report confidentiality, staff scope, audit completeness and independent appeals. No test run.

## 11. Stop/go and non-actions

Stop if moderation staffing, appeal ownership, role capabilities, group privacy policy or canonical database owner is unresolved. No source/schema/user content/moderation action, test, build or deployment is performed.