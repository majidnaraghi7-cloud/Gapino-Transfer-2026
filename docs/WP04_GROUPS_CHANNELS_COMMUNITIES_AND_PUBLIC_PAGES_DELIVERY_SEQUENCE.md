# Gapino — WP-04 Groups, Channels, Communities and Public Pages Delivery Sequence

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only delivery plan. No source or runtime implementation is authorized.

## 1. Purpose and fixed navigation boundary

This plan converts the existing groups/channels/public-pages contract into an ordered delivery sequence. Preserve the approved Messaging and YOU & ME destinations and their current navigation positions. This package defines service behavior behind existing surfaces; it does not move, remove, rename or rearrange menus.

The user's hold on tests, app execution, database changes, migrations, workflow dispatch and APK/AAB builds remains active.

## 2. Current repository evidence

The existing read-only contract records:

- PHP schema has a basic `rooms` table with title, description, optional creator, public/private flag and creation time.
- The inspected API exposes limited room listing and room-message operations. It does not establish room creation, private membership, invitation approval, role management, ownership transfer or channel publishing.
- The inspected room message path is text-only; attachment payloads are rejected.
- There are no proven membership, manager-role, invitation, social-object, post, comment, reaction or channel-subscription tables in the inspected schema.
- YOU & ME displays sample people/channel cards, local follows and locally stored stories; the UI labels these as preview/local rather than a connected online service.
- A basic reports table exists, but a full typed-target moderation lifecycle is not established.
- The backend is a development foundation, not production-approved.

These are repository observations, not proof of deployed service behavior. A public room is not equivalent to a private group, managed community or broadcast channel.

## 3. Product object boundaries

Keep four distinct object types under a shared authorization framework:

1. **Managed group:** member-based space with explicit join policy, member roles and optional group discussion/feed.
2. **Broadcast channel:** publisher-led stream; subscriber status never grants publishing or group membership.
3. **Topic community:** discoverable hub that may contain groups/resources; community membership is distinct from membership in each group.
4. **Public page:** presence for a creator, organization or project, with explicit page managers and public content; it is not a personal account.

Do not reuse one boolean `is_public` as the complete lifecycle or access policy. Visibility and lifecycle must be separate, explicit values.

## 4. Entry gates

### G0 — Identity and session (WP-00/WP-01)

- Validated PHP session and server-derived actor identity.
- Secure credential storage and account isolation.
- PHP and Supabase credentials remain distinct.
- Staff authorization is separate from ordinary user profile flags.

### G1 — Messaging and privacy (WP-02/WP-03)

- Conversation membership and message authorization contract accepted.
- Block precedence and account restrictions apply consistently.
- Profile audience, discovery and privacy rules are approved.
- Media authorization is not inferred from a room/object ID or public URL.

### G2 — Governance and moderation

- Object owner and scoped manager roles are explicit.
- Staff RBAC, case-scoped evidence access, audit and appeals are defined.
- Typed report targets cover objects and their content.
- Ownership transfer, orphaned-object and deletion/retention rules are approved.

### G3 — Infrastructure and data ownership

- One canonical writer for social objects, memberships, invitations and posts.
- PHP-first target ownership follows the data ownership matrix, subject to deployment and authorization gates.
- No duplicate writable PHP/Supabase model.
- Migration/rollback plan and production backup/restore evidence are approved before schema work.

## 5. File-by-file delivery sequence (future authorized implementation)

These are proposed targets. Reconcile the current tree and existing route/schema definitions before any future source edit.

| Order | File / area | Planned responsibility | Stop condition |
|---|---|---|---|
| 1 | `backend/public/index.php` and shared middleware | Route boundaries, session actor, authorization/error envelopes and rate limiting | Stop if WP-01 session/revocation is not accepted |
| 2 | PHP social-object service/repository (new modules after tree review) | Shared lifecycle for group/channel/community/page; capability-based authorization | Stop if object semantics or ownership are unresolved |
| 3 | PHP membership/invitation service | Join/request/approve/leave/remove/suspend, invite token lifecycle and atomic eligibility checks | Stop if block, capacity or privacy rules are unclear |
| 4 | PHP content service | Posts/comments/reactions, cursor pagination, idempotent submission and moderation states | Stop if media/content moderation gates are incomplete |
| 5 | `backend/database/schema.sql` plus separate migration proposal | Conceptual schema for objects/managers/memberships/invitations/posts/reactions/comments/audit | No SQL or migration without explicit DB authorization |
| 6 | `lib/api_service.dart` | Typed API methods using the single WP-01 transport | No guessed endpoints or second API client |
| 7 | Social domain models/repository/controller (new files after tree review) | Object types, capability snapshots, membership state and pagination | Stop if stale/unauthorized cache behavior is unresolved |
| 8 | Existing group/channel/community/page UI surfaces | Connect existing surfaces to server-confirmed data and honest local/preview states | Preserve approved navigation and avoid implying live service |
| 9 | Owner/admin/moderator tools | Scoped capabilities, member review, reports and appeals | No UI-only role checks; staff tools require RBAC |
| 10 | Notifications integration | Object event categories, mute controls and delivery-time authorization | Push provider and device registry remain separate gates |

## 6. Visibility and discovery contract

Each object has independent visibility and lifecycle:

- public;
- unlisted (share-link discovery only; not a security boundary);
- private;
- restricted (moderation/legal hold);
- archived;
- deleted-pending-retention.

Define separately whether metadata, owner identity, membership, member counts, posts, search results and recommendations are visible. Search and recommendations must apply privacy, block, account restriction and moderation predicates on the server before returning results.

Do not expose private member lists, contact information, invitation secrets or moderator-only notes through ordinary discovery DTOs.

## 7. Roles and capabilities

Recommended scoped roles:

- owner;
- administrator;
- moderator;
- editor/publisher;
- member;
- subscriber/follower;
- pending applicant/invitee;
- suspended member;
- former member.

Capabilities must be explicit and object-scoped, not scattered UI booleans. Subscriber/follower is not member/publisher. Moderators cannot transfer ownership or appoint owners unless separately granted. Platform staff are a separate authorization domain and must not be inferred from user-editable flags.

Sensitive actions (ownership transfer, making private content public, deleting a page, removing the last owner, rotating invite controls) require recent authentication or step-up verification.

## 8. Membership and invitation state machine

Membership states:

`invited → active`, `requested → active/declined`, and terminal/transition states `left`, `removed`, `suspended`, `expired`.

Rules:
- Public group join policy is explicit: immediate or approval.
- Private group requires invitation or approved request; URL alone grants no access.
- Invite tokens are high-entropy, stored hashed, scoped, expiring, revocable and single-use/bounded-use.
- Accepting an invite atomically checks account eligibility, block relationship, capacity, current membership and invite state.
- Membership operations are idempotent and auditable.
- Last owner cannot leave without transfer or explicit closure.
- Removal/suspension revokes future private history, media, posting, discovery, notifications and deep-link access according to policy.
- Old room IDs, media references and cached content never bypass current authorization.
- Rejoining does not restore former elevated privileges.
- Group membership, channel subscription, community membership and page following remain separate relations.

## 9. Publishing and content lifecycle

### Groups
Optional group feed with explicitly defined posting, comment, reaction, pin, edit, delete, report and appeal permissions. Group chat continues to use the WP-02 messaging contract; group ID alone grants no access.

### Channels
Only owner and authorized publishers may publish by default. Subscriber interaction is a separate setting: disabled, reactions only, subscriber replies or linked discussion group. Linked discussions must enforce their own membership and moderation.

### Communities and pages
Reuse the same content and moderation primitives with object-specific audience rules. A page's managers are explicit relationships; a page is not a user account.

### Content state
Local draft, submitted, published, edited, hidden-pending-review, removed, archived and deleted-pending-retention. A timeout is an unknown submission outcome; reconcile with the same idempotency key before retrying. Do not label local drafts as published.

## 10. Messaging, media and notifications integration

- Group discussions use the WP-02 conversation/message contract.
- Every message/history request verifies current membership or relevant publisher capability.
- Do not reinterpret legacy public-room routes as private group routes.
- Private media uses authorized object references and short-lived grants; never trust arbitrary client URLs or expose service-role credentials.
- Removal, leave, suspension, block and privacy changes are rechecked on every request.
- Membership, invitation, message, channel publication, page post, mention and moderation notifications are distinct event types.
- Delivery fan-out rechecks current authorization; former members, blocked users and non-members must not receive private-object notifications.
- Local mute is not represented as a synchronized server preference until confirmed.

## 11. Reports, moderation and appeals

Reports use typed targets: group, channel, community, page, post, comment, message, account or manager action. The reporter supplies a bounded reason/context; evidence is private and access-controlled.

Object owners/moderators may moderate their own space but cannot inspect platform-private reports or staff evidence unless a separately approved capability allows it. Report volume alone must not trigger automatic punishment.

Staff moderation requires server-side RBAC, least privilege, immutable audit events, evidence access logging, appeal/reversal and conflict-of-interest controls. A user block is distinct from group removal and platform suspension.

## 12. Ownership transfer, archive and deletion

- Transfer requires an active owner, recent authentication, successor acceptance and an auditable event.
- Never leave an active object ownerless.
- Archive stops new joins/posts while preserving the approved read audience.
- Delete hides the object from normal access and discovery, then follows approved retention, legal-hold, media, index, notification and backup-expiry rules.
- If an owner account disappears, freeze high-risk changes and follow a documented orphaned-object transfer/closure process. Never silently appoint an arbitrary member.
- Do not invent retention periods or promise immediate deletion from immutable backups.

## 13. Conceptual data model (not executable SQL)

Potential entities: `social_objects`, `social_object_managers`, `social_memberships`, `social_invitations`, `social_posts`, `social_post_reactions`, `social_comments`, `social_audit_events` and `social_notification_preferences`.

Before designing constraints, foreign keys, indexes, cascades or RLS, reconcile the existing `rooms`, `messages`, conversation and report models. Do not create duplicate room/member tables or assume PHP user IDs equal Supabase Auth subjects.

## 14. Proposed API surface (not implemented)

Illustrative routes:
- `GET/POST /v1/social/objects`
- `GET/PATCH /v1/social/objects/{id}`
- `POST /v1/social/objects/{id}/join`, `/leave`
- `GET /v1/social/objects/{id}/members`
- `POST /v1/social/objects/{id}/invitations`
- `POST /v1/social/invitations/{id}/accept`
- `PATCH /v1/social/objects/{id}/members/{subject}`
- `GET/POST /v1/social/objects/{id}/posts`
- `PATCH/DELETE /v1/social/posts/{id}`
- `POST /v1/social/posts/{id}/comments`, `/reactions`
- `POST /v1/social/objects/{id}/transfer`, `/archive`
- `POST /v1/reports`

All routes are proposals, not existing endpoints. They must derive actor from the verified session, enforce object capability/audience/block/restriction rules, bound input, rate-limit abuse, use idempotency for retryable writes and return stable error envelopes.

## 15. Required later acceptance evidence (not performed)

After explicit authorization:
- private object metadata/content/membership is inaccessible to non-members;
- unlisted objects do not appear in search/recommendations;
- invitation expiry, revocation, reuse and cross-account misuse are rejected;
- membership changes are idempotent and cannot race capacity/owner invariants;
- removed/suspended users lose future access through API, media grants, notifications and deep links;
- channel subscribers cannot publish without publisher capability;
- community membership does not silently grant child-group membership;
- block and platform suspension have distinct, consistent behavior;
- reports are case-scoped and staff-only evidence is not exposed to object moderators;
- ownership transfer and orphaned-object handling preserve accountable ownership;
- local drafts never appear as server-published content;
- existing Messaging and YOU & ME navigation remains unchanged.

These are criteria only. No tests have been run and no criterion is marked passed.

## 16. Stop/go checklist

Source work may begin only when:
- [ ] WP-01 session and actor identity gates are accepted.
- [ ] WP-02 messaging and block authorization contracts are accepted.
- [ ] WP-03 profile/privacy/discovery defaults are approved.
- [ ] Object types, visibility, join policies and role capabilities are approved.
- [ ] Staff RBAC, reports, appeals and audit requirements are defined.
- [ ] Media/notification dependencies and retention policy are approved.
- [ ] Schema/migration and rollback plan receive separate explicit authorization.
- [ ] Owner explicitly authorizes source changes and later verification separately.

If any item is unresolved, continue documentation/review only.

## 17. Source documents reconciled

- `docs/GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_CONTRACT.md`
- `docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md`
- `docs/REPORTING_BLOCKING_AND_MODERATION_STATIC_REVIEW.md`
- `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/WP02_MESSAGING_IMPLEMENTATION_SEQUENCE_AND_INTEGRATION_GATES.md`
- `docs/WP03_PROFILE_PRIVACY_DISCOVERY_AND_YOU_AND_ME_DELIVERY_SEQUENCE.md`

## 18. Explicit non-actions

Documentation-only. No Flutter/PHP source, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, room, group, membership, invitation, post, report, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The user's hold remains active; `main` remains untouched.
