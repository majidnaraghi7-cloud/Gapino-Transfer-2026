# Gapino — Groups, Channels, Communities and Public Pages Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only contract. No source code, database object/data, RLS policy, Storage bucket, API endpoint, role, provider or production setting is changed by this document.

## 1. Purpose and fixed product boundaries

This contract defines a server-authorized social publishing and membership model for Gapino. It separates managed groups, broadcast channels, topic communities and public pages instead of treating a public chat room or a static discovery card as a complete social service.

**Preserve the approved placement and design of Messaging, YOU & ME and related destinations.** This document does not move, remove, rename or rearrange any approved navigation destination. It specifies the service behavior behind those destinations.

The current repository contains a narrow public-room text-message primitive and local/sample social UI. It does not establish a production group, channel, community or public-page service. All target behavior below is a design contract, not a claim of implementation.

## 2. Current repository evidence and limits

Read-only inspection of `backend/database/schema.sql`, `backend/public/index.php`, `lib/features/you_and_me_page.dart`, `lib/api_service.dart` and existing static reviews supports these observations:

- The PHP schema has a `rooms` table with title, description, optional creator, public/private boolean and creation timestamp. It has no room membership, invitation, role, ownership-transfer, moderation, post, comment, reaction, follow, or channel metadata tables.
- The API exposes room listing and message routes. Sending to a room requires that the room exists and is public; reading room messages also checks public-room status. The inspected router does not expose room creation, private-room membership, invite approval, owner/moderator controls or channel publishing APIs.
- Room messages are text-only through the current route; attachment payloads are rejected. The message contract separately defines the missing media, cursor, notification and multi-device work.
- `YouAndMePage` currently uses hard-coded sample people/channel cards, device-local following, local story storage, and local profile fields. Its visible explanatory notice identifies the social content as preview/local rather than connected online service.
- The inspected schema has a basic `reports` table tied to users/messages, but no content-target model or complete moderation workflow. The separate reporting/moderation contract defines the required enforcement and staff controls.
- The current public-room concept must not be silently reinterpreted as a private group or a broadcast channel.

These are repository-level observations only. They do not prove the state of any separately deployed service.

## 3. Product object definitions

### 3.1 Managed group

A group is a member-based space for discussion and shared activity. It may have:
- a member directory subject to privacy settings;
- group conversation(s) using the Messaging contract;
- optional group feed posts and comments;
- owner and moderator roles;
- join, invitation and approval rules;
- pinned rules, announcements and events when enabled.

A group is not automatically public merely because it has a chat room.

### 3.2 Broadcast channel

A channel is a publisher-led stream. Only its owner and explicitly authorized editors may publish by default. Followers/subscribers receive updates according to notification preferences. Replies or discussion may be disabled, enabled for members, or routed to a linked discussion group.

A channel is not a group chat. Subscriber status does not grant publishing rights.

### 3.3 Topic community

A community is a discoverable topic hub that may contain one or more managed groups and curated public resources. Community membership, if enabled, is distinct from membership in each child group. A community may be operated by a verified organization or by named individual owners, subject to the same moderation rules.

Do not create a second independent identity or permission system for a community. Reuse the canonical account, membership and moderation contracts.

### 3.4 Public page

A public page represents a creator, organization, project, business or public-interest presence. It has a public profile and publisher-controlled posts. A page is not a personal user account and does not inherit personal account phone fields or private profile data. Page ownership and authorized page managers are explicit relationships.

## 4. Visibility, discovery and privacy

Each object must have an explicit visibility state; a single `is_public` flag is insufficient for all lifecycle and access decisions.

Recommended visibility values:
- **public** — anyone may view public metadata and published public content; interaction still requires an authenticated, eligible account where applicable.
- **unlisted** — accessible through a valid share link or direct identifier, but excluded from public search and recommendations. Unlisted is not a security boundary for highly sensitive content.
- **private** — only approved members/managers can view content and membership details.
- **restricted** — temporarily unavailable to ordinary viewers because of moderation, safety or legal review; access is limited to authorized staff and permitted owners as policy allows.
- **archived** — read-only or owner-defined limited access; excluded from ordinary discovery.
- **deleted_pending_retention** — hidden from normal product surfaces while required retention, appeal or legal holds are resolved.

For each object define separately:
- whether its name, description, avatar, owner identity and member count are public;
- whether membership is visible to non-members;
- whether posts can be indexed or previewed;
- whether a share link grants view access or only opens a join request;
- whether the object appears in recommendations;
- whether search can return it to blocked users or people outside its audience.

Default to data minimization. Do not expose private member lists, contact details, phone numbers, internal moderation notes or invitation tokens through discovery APIs.

Search and recommendation results must apply account status, audience, block, age-appropriate content and moderation restrictions on the server before returning records. Client-side filtering is not authorization.

## 5. Ownership, roles and capabilities

Every group, channel, community and page must have an explicit owner account or organization identity, creation time, current lifecycle state and auditable manager list.

Recommended role model:
- **owner** — full control, including ownership transfer, deletion/archive request and manager appointment.
- **administrator** — settings, membership decisions, role assignment within delegated limits, content moderation and announcements.
- **moderator** — member/content review, removals and time-limited restrictions within assigned scope; cannot transfer ownership or appoint owners.
- **editor/publisher** — create and manage published channel/page content but cannot manage membership or security settings unless separately granted.
- **member** — participate according to object rules.
- **subscriber/follower** — receive channel/page updates; no implicit group membership or publishing rights.
- **pending applicant/invitee** — no private-content access until approval/acceptance.
- **suspended member** — cannot interact during the enforced restriction period.
- **former member** — access revoked, subject to retained historical content and approved deletion policy.

Permissions must be explicit capability checks, not scattered UI booleans. Enforce least privilege and scope every manager role to the object. A platform administrator is a separate staff identity/authorization domain and must never be inferred from a user-editable profile flag.

Require recent authentication or step-up verification for sensitive operations such as ownership transfer, changing a private object to public, removing the last owner, deleting a page, or rotating sensitive invitation controls.

## 6. Membership and invitation lifecycle

Define and enforce the following membership states:
- invited;
- requested;
- approved/active;
- declined;
- left;
- removed;
- suspended;
- expired.

Rules:
1. Public groups may allow immediate join or require approval; the choice is explicit per group.
2. Private groups require an invitation or an approved join request. A direct URL alone never grants access.
3. Invite tokens are high entropy, scoped to one object and intended action, expire, can be revoked, and are single-use or explicitly bounded-use.
4. The server checks capacity, account eligibility, block relationships, existing membership and invitation status atomically when accepting.
5. Membership changes are idempotent and produce an auditable event.
6. A member may leave unless a product-critical owner constraint applies. An owner cannot leave as the last owner without transferring ownership or completing an explicit closure flow.
7. Removal and suspension revoke access to private history, media, search results, posting, notifications and future invitations according to policy. Cached private content must be purged or rendered inaccessible on the device.
8. A removed or suspended person must not regain access by retaining an old room ID, media URL, notification deep link or stale client cache.
9. Group membership and channel subscription are separate relations. Following a public page does not create a group membership.
10. Rejoining must not silently restore former privileges, moderator status or old invitation capabilities.

## 7. Posting, discussion and content lifecycle

### 7.1 Group feed

If a group feed is enabled, support a defined content model for text posts and, only after the media contract is implemented, authorized media references. Specify:
- who may create posts;
- whether members may comment or react;
- edit window and edit-history policy;
- author deletion and moderator removal semantics;
- pin/unpin capability and maximum pinned items;
- content visibility after leaving/removal;
- reporting, appeal and evidence retention;
- pagination, ordering and duplicate-safe client synchronization.

### 7.2 Channel publishing

Channel posts are publisher-authored. Each post records the authenticated publisher, channel, canonical server timestamp, content type, moderation state and edit/deletion metadata. The server verifies the publisher's current capability on every write.

Optional subscriber interaction must be an explicit channel setting:
- no replies;
- reactions only;
- replies by subscribers;
- linked discussion group.

Do not allow subscriber comments to bypass the linked group's membership or moderation rules.

### 7.3 Community and page content

Community and page feeds reuse the same content lifecycle and moderation primitives, with an object-specific audience. Do not create separate unreviewed publishing endpoints for each surface.

### 7.4 Content states

Recommended states: draft_local, submitted, published, edited, hidden_pending_review, removed, archived and deleted_pending_retention. Local drafts must be labeled as local until the server confirms publication. A network timeout produces an unknown submission outcome and must be reconciled by a stable idempotency key before retrying.

## 8. Messaging and media integration

- Group discussion must use the conversation/message authorization and synchronization contract in `MESSAGING_OFFLINE_MEDIA_AND_MULTI_DEVICE_SYNC_CONTRACT.md`.
- A group ID or channel ID is not a bearer credential. Every message/history request verifies active membership or publisher/subscriber permission as appropriate.
- Do not reuse public-room endpoints for private groups.
- Channel announcement delivery and group chat delivery are separate event types, even if they share notification infrastructure.
- Private attachments use bucket/object references and server-authorized access; never trust arbitrary client URLs or expose service-role credentials.
- On removal, leave, suspension, privacy changes or deletion, re-evaluate access to existing messages and media. Revocation must apply to future requests, not merely hide a client button.
- Message edits, deletions, reports and moderation actions must preserve the required audit trail without exposing moderator-only evidence to ordinary members.

## 9. Blocking, reporting and moderation

Apply the reporting/blocking contract consistently to:
- group/page/community discovery;
- member and manager lists;
- join requests and invitations;
- posts, comments, reactions and channel replies;
- message delivery, media access, mentions and notifications;
- search, recommendation and shared-object context.

A block is not the same as a group removal or platform suspension. Define how two blocked people may appear in a shared public group without exposing profile details or enabling direct contact. The server must enforce the chosen behavior across all APIs.

Reports must identify a typed target (group, channel, community, page, post, comment, message, account or manager action), a bounded reason/context payload and the reporter. Report volume alone must not trigger automatic punishment. Moderator actions require server-side staff authorization, least privilege, evidence access controls, immutable audit events, appeal and reversal paths.

Object owners and moderators may moderate their own space but cannot inspect private platform reports or staff-only evidence unless a separately approved permission explicitly allows it.

## 10. Notifications and user controls

Separate:
- membership and invitation events;
- new group messages;
- new channel publications;
- page/community posts;
- mentions and replies;
- moderation and account-safety notices.

Users need per-object mute/unfollow controls and category-level notification preferences. A local mute must not be represented as a server push preference unless synchronized. Quiet hours, lock-screen privacy and OS notification permission remain separate controls.

Do not send notifications for private objects to non-members, former members or blocked recipients. Re-check current authorization at delivery/fan-out time, not only when the event is created. Device-token lifecycle follows the notifications contract.

## 11. Ownership transfer, closure and deletion

Before ownership can be transferred or an object closed:
- require an active owner and step-up verification;
- verify the successor accepts the transfer;
- prevent ownerless active objects;
- record the transfer event and notify affected managers;
- revoke old manager capabilities that are not explicitly retained.

Closure options:
- **archive** — stop new joins/posts while preserving read access for the allowed audience;
- **delete** — remove the object from normal access and discovery, then apply retention/deletion policy to content, media, indexes and notification references;
- **transfer** — preserve the object under a new accountable owner.

If the only owner deletes or loses their account, enter a documented orphaned-object process: freeze high-risk management changes, notify eligible managers where safe, offer a time-bounded transfer path, then archive or close according to policy. Never silently assign ownership to an arbitrary member or platform account.

Deletion must account for legal holds, reports/appeals, financial obligations if any, media cleanup, backups, export requests and cross-device cache invalidation. Exact retention periods require a separately approved policy and must not be invented in code.

## 12. Proposed data model (design only)

A normalized model may include:
- `social_objects`: object_id, object_type (group/channel/community/page), owner_subject, slug, title, description, avatar/media references, visibility, join_policy, content_policy, lifecycle_state, created_at, updated_at, archived_at.
- `social_object_managers`: object_id, subject_id, role, capability overrides (if approved), granted_by, granted_at, revoked_at.
- `social_memberships`: object_id, subject_id, membership_state, joined_at, state_changed_at, invited_by, notification preferences.
- `social_invitations`: invitation_id, object_id, token_hash, intended_subject (optional), created_by, expires_at, use_limit, use_count, revoked_at.
- `social_posts`: post_id, object_id, author_subject, content_type, body, media references, publication_state, client_idempotency_key, created_at, edited_at, removed_at.
- `social_post_reactions`: post_id, subject_id, reaction_type, created_at.
- `social_comments`: comment_id, post_id, author_subject, body/media references, publication_state, parent_comment_id, created_at, edited_at, removed_at.
- `social_audit_events`: object_id, actor_subject, event_type, target_id, bounded metadata, occurred_at.
- `social_notification_preferences`: subject_id, object_id, category, muted_until or enabled state, updated_at.

This is a conceptual model, not approved executable SQL. Exact constraints, indexes, foreign keys, cascade behavior, retention and row-level security must be designed against the actual deployment and identity architecture before any migration. Do not add duplicate room/member tables without reconciling existing `rooms`, `messages` and future conversation relationships.

## 13. Proposed API surface (not implemented)

Illustrative routes, subject to the PHP-first identity and session contract:
- `GET /v1/social/objects` — paginated, privacy-filtered discovery.
- `POST /v1/social/objects` — create a group/channel/community/page with type-specific validation.
- `GET /v1/social/objects/{id}` — authorized metadata and capabilities.
- `PATCH /v1/social/objects/{id}` — update permitted metadata/settings.
- `POST /v1/social/objects/{id}/join` — immediate join or join request.
- `POST /v1/social/objects/{id}/leave` — leave.
- `GET /v1/social/objects/{id}/members` — audience-filtered membership listing.
- `POST /v1/social/objects/{id}/invitations` and `POST /v1/social/invitations/{id}/accept` — invitation lifecycle.
- `PATCH /v1/social/objects/{id}/members/{subject}` — role/state change with capability checks.
- `POST /v1/social/objects/{id}/posts`, `GET /v1/social/objects/{id}/posts` — create and cursor-page feed.
- `PATCH /v1/social/posts/{id}`, `DELETE /v1/social/posts/{id}` — edit/remove.
- `POST /v1/social/posts/{id}/comments`, `POST /v1/social/posts/{id}/reactions` — interactions.
- `POST /v1/social/objects/{id}/transfer`, `POST /v1/social/objects/{id}/archive`, `DELETE /v1/social/objects/{id}` — lifecycle operations.
- `POST /v1/reports` — typed reports integrated with the separate moderation contract.

Every route must derive the actor from the validated session, enforce object-specific capability and audience rules, apply block/restriction policy, validate bounded input, rate-limit abuse, use idempotency for retryable writes and return stable error envelopes. Route names are proposals only.

## 14. Abuse prevention, reliability and audit

- Apply per-account, per-object and source-network rate limits to creation, invitations, join requests, posts, comments, reactions, reports and discovery.
- Prevent invitation spam, repeated mention abuse, mass-following and rapid object creation.
- Use server-side idempotency for create/join/leave/invite/post actions where retries may occur.
- Use cursor pagination with stable ordering and tie-breakers; never rely on client timestamps for authoritative ordering.
- Bound text, metadata, image dimensions, media bytes and attachment types in a shared policy. Do not invent final limits until product, infrastructure and safety requirements are approved.
- Record security-relevant changes (owner/manager changes, visibility, join policy, member removals, content moderation, transfers and deletion) in append-only audit history.
- Do not log OTPs, bearer tokens, invitation secrets, private message bodies or unnecessary personal data.
- Make moderation and ownership actions recoverable where possible, but never roll back an audit record.

## 15. Acceptance criteria for future implementation

A later implementation package is not complete until all applicable evidence exists:

1. Object type, visibility, join policy and lifecycle are server-enforced.
2. Owners and managers can perform only their granted capabilities; role escalation is rejected server-side.
3. Public discovery does not reveal private metadata, private membership or blocked-user information.
4. Private groups cannot be accessed through public-room routes or guessed identifiers.
5. Join, invitation, leave, removal and suspension behave idempotently and revoke access consistently.
6. Group chat uses the messaging contract; channel publishing cannot be performed by subscribers.
7. Posts, comments, media and notifications respect current audience and moderation state.
8. Block/report rules apply consistently across discovery, content, messaging and notifications.
9. Ownership transfer and orphaned-object handling cannot leave an active object ownerless.
10. Deletion/archive honors retention, appeals, media cleanup and device-cache isolation.
11. UI clearly distinguishes local drafts/previews from server-confirmed publication and membership.
12. Automated, integration, security and device tests are run only after the owner explicitly lifts the current verification hold.

## 16. Implementation sequence and dependencies

1. Confirm identity/session authority and deployment facts (Package A); do not build account-owned social APIs on an unverified identity.
2. Approve profile privacy, discoverability and block semantics (Package B).
3. Finalize object taxonomy, visibility defaults, manager capabilities, join policies and page ownership decisions.
4. Implement the server-side object and membership foundation, with migrations and RLS/ACL review only after separate explicit authorization.
5. Integrate group conversation access with the messaging authorization and offline synchronization work.
6. Implement posts/comments/reactions and authorized media lifecycle.
7. Integrate typed reports, moderator queue, appeals and audit.
8. Add notification preferences, push fan-out and search/recommendation only after authorization checks are complete.
9. Replace sample/local cards and following controls with server-backed records; retain honest preview labels until that work is implemented.
10. Conduct authorized tests, app execution and release verification only after the owner lifts the hold.

## 17. Explicit non-actions and status

- No Flutter/PHP source code was changed.
- No database schema, migration, table, index, RLS policy, grant, trigger, function or production data was changed.
- No API endpoint, role, invitation, social object, moderation queue or notification provider was implemented.
- No Supabase Auth, Storage, SMS, push, payment or deployment configuration was changed.
- No tests, app execution, Flutter analysis, PHP/Composer command, workflow dispatch or APK/AAB build was run.
- The approved Messaging and YOU & ME navigation placements remain unchanged.
- The main branch remains outside this work.

This contract is a design and implementation boundary. It must not be used as evidence that live groups, channels, communities or public pages are available.
