# Group and channel membership and publishing security contract

**Status: repository capability audit and implementation contract only. No group/channel client feature, SQL schema, RLS policy, role, membership or live data was added or changed.**

## 1. Repository capability finding

- The current `lib/services` snapshot contains account, auth, bootstrap, media, messaging and wallet services; it contains no dedicated group or channel service.
- Source searches in the repository returned no matches for `group_members`, `channel_members`, `from('groups')`, `from('channels')` or `channel_posts`.
- The current `main.dart` snapshot likewise contains no matching group/channel data access call sites.
- The branch snapshot does not contain an authoritative `supabase/migrations` directory. Therefore the existence, structure and security of any deployed group/channel tables cannot be inferred.
- These findings mean the branch does not currently evidence an integrated Supabase group/channel membership and publishing implementation. They do not prove that no legacy PHP endpoint or live database object exists.

## 2. Minimum entity model to reconcile before coding

Do not create a guessed migration. First obtain the deployed schema and decide whether the product uses:
- groups with private/public/discoverable visibility;
- channels with owner/admin/editor/moderator/member roles and explicit posting mode;
- membership rows with status (pending, active, invited, banned, left) and timestamps;
- invitation records with expiry, inviter, recipient and single-use semantics;
- posts/messages with immutable author and parent references;
- moderation actions and append-only audit events.

Canonical identity must be UUIDs from Supabase Auth. A client-supplied role, owner ID, membership status or approval flag is never authoritative.

## 3. Group authorization rules

- Group discovery returns only fields intentionally public and only for discoverable groups.
- Private group details, members, posts, media and realtime events require active membership or a narrowly defined moderator/admin capability.
- Join requests for approval-based groups must remain pending until an authorized owner/admin approves them.
- Invite acceptance must validate recipient, expiry, revocation and group state on the server.
- Only authorized roles can invite, approve, remove members, change roles, edit group metadata or close a group.
- A member cannot elevate their own role, change the owner, forge another inviter or bypass bans by replaying a stale invitation.
- Membership removal/ban takes effect for subsequent reads, writes, Storage access and Realtime delivery, not merely by hiding UI elements.
- Group ownership transfer requires explicit acceptance by the new owner and an audited server transaction.

## 4. Channel authorization and publishing rules

- Channel visibility and subscription are separate concepts: public visibility does not grant publishing permission.
- Define explicit posting modes, for example owner/admin-only, role-based contributors, and member publishing. Enforce each mode server-side.
- Every post insert derives author identity from `auth.uid()`; clients cannot set verified status, moderation status, pinned status, publication time or privileged author metadata.
- Editing/deleting posts is restricted to the author within defined limits or authorized moderators; moderation removals and edits require an audit event.
- Only authorized roles can manage channel metadata, membership, moderators, pinned posts, announcement settings or publication controls.
- Private channel media and signed URLs must enforce the same channel visibility and active membership checks.
- Realtime publication must not expose private channel posts or membership events to non-members.

## 5. Cross-cutting transaction and race requirements

- Create group + creator membership atomically.
- Join/approve/invite/role-change/remove/ban/ownership-transfer operations must be server transactions with row-level locking or equivalent race-safe constraints.
- A concurrent ban/removal must not race a post insert and allow a post after access revocation.
- Check block state where group/channel invitations, mentions, DMs or other contact surfaces can bypass a block.
- Enforce unique membership per group/user and channel/user; prevent duplicate active invitations and conflicting ownership.
- Use idempotency keys for retryable membership mutations and invitation acceptance.
- Apply bounded rate limits to creation, invites, join requests, role changes and publishing.
- All SECURITY DEFINER functions require fixed search_path, schema-qualified references, strict EXECUTE grants and identity from `auth.uid()`.

## 6. Required evidence before implementation

Obtain the complete deployed schema, constraints, indexes, triggers, RLS policies and grants for groups, channels, memberships, invitations, posts, comments, reactions, reports and media references. Reconcile all Edge Functions/RPCs, Storage policies, Realtime publication, legacy PHP endpoints and migration history. Confirm the intended product behavior for public/private groups, approval flows, channel posting modes, role hierarchy, ownership transfer and bans. Only then write migration proposals and client integration.

## 7. Acceptance scenarios (not run)

- A non-member cannot read a private group, member list, post, media object or realtime event by changing an ID.
- Public group discovery reveals only the approved public projection.
- A join request cannot become active without authorized approval where approval is required.
- Expired, revoked, wrong-recipient and already-used invitations cannot be accepted.
- Members cannot assign themselves admin/moderator roles or change ownership.
- A channel subscriber without publishing rights cannot insert a post through a modified client.
- A post author cannot forge another author, moderation state, pin state or publication timestamp.
- A ban/removal immediately blocks subsequent reads, writes, media access and realtime delivery.
- Concurrent join/ban/post operations preserve the server-defined ordering and authorization rules.
- Duplicate retries do not create duplicate memberships, invitations or role-change effects.
- Ownership transfer requires acceptance and leaves an auditable record.

## 8. Explicit non-claims

No deployed group/channel schema, policies, grants, RPCs, Storage policies, Realtime configuration or legacy endpoint was inspected in this pass. No group/channel implementation was claimed as present. This document is a design contract, not a migration or proof of enforcement. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.
