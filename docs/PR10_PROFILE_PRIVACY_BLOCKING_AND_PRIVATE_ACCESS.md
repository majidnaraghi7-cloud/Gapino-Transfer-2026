# Profile privacy, blocking and private-access contract

**Status: source audit and security contract only. No live RLS, grants, database schema, user data or account state was changed.**

## 1. Confirmed client source behavior

- `myProfile()` selects a fixed set of profile fields and filters by the current authenticated UUID.
- `updateMyProfile()` validates basic field formats and updates only the row whose profile ID equals the captured authenticated UUID; it checks the active account after the request.
- Username lookup requires `visibility = public` and `discoverable_by_username = true`, and returns a limited set of profile fields.
- Direct conversation creation rechecks that the target profile is public and discoverable, then queries `blocks` for either direction (creator blocks target or target blocks creator) before creating the conversation.
- The block check and conversation creation are separate client requests. A concurrent block, privacy change or membership change can race this sequence unless the database enforces the invariant transactionally.
- The messaging client filters conversation lists by membership and message streams/loads by conversation ID. These client filters do not replace RLS: a modified client can issue arbitrary requests.
- The repository snapshot's `supabase/` directory contains config, functions, operations and proposals but no authoritative `supabase/migrations` directory. Consequently, the exact deployed policies, grants, constraints and helper functions cannot be established from this branch.

## 2. Profile visibility contract

- Define visibility as explicit server-enforced states, at minimum private and public; any future follower-only state must have a separately specified relationship check.
- Public visibility must not imply that every profile field is public. Define a public projection that excludes email, phone, private metadata, moderation state, account recovery data and internal identifiers not needed by the feature.
- Private profiles must not be discoverable through username search, recommendations, profile detail endpoints, avatar URL endpoints or indirect joins unless the viewer has a valid approved relationship.
- Enforce discoverability and visibility in database policies or narrowly scoped server functions, not only in Flutter query filters.
- Make username uniqueness and normalization server-enforced, including race-safe case-insensitive uniqueness.
- A profile owner may update only explicitly user-editable fields. Owner ID, trust/verification state, moderation flags, roles, creation time and other server-managed fields must not be client writable.
- Avatar media visibility must follow the same profile visibility policy, with separate rules for group/channel/page avatars where applicable.

## 3. Blocking contract

- A block is directional in storage (blocker → blocked), but access restrictions apply symmetrically to the pair.
- A block must prevent new direct conversations, message delivery, invitations, mentions, profile discovery and other explicitly listed contact surfaces in both directions.
- Existing direct conversations need a defined policy: stop sending and receiving, hide or archive the thread, and define whether either party may retain locally cached history. Do not silently erase the other party's records.
- Block/unblock operations must be authenticated and owner-bound; a client cannot create a block on behalf of another user or edit the actor field.
- Block state must be checked at the server transaction boundary for conversation creation, message send, membership changes and any notification delivery that could reveal private activity.
- Unblocking must not automatically restore prior conversation membership or deliver messages that were suppressed while blocked unless an explicit product rule says so.
- Rate-limit block/unblock and prevent self-block, duplicate rows and malformed identifiers.

## 4. Private conversation and message authorization

- Conversation reads require current membership; message reads, inserts, updates, deletes and media access must independently verify membership and the relevant role/ownership rules.
- Sender identity must be derived from `auth.uid()`; clients must not impersonate another sender or assign arbitrary conversation membership.
- A message insert must verify that the authenticated sender is an active member, the conversation is eligible for messaging, the recipient relationship is not blocked, and any group/channel posting permissions are satisfied.
- Membership changes and direct conversation creation must be transactional. Prefer a server RPC that validates both users, current block state, profile eligibility, and then creates conversation plus both membership rows atomically.
- For existing conversations, define what happens when a participant blocks another member; enforce the rule for all subsequent sends and notifications.
- Avoid exposing whether a private conversation or target account exists to unauthorized users; return a consistent unavailable/forbidden result where appropriate.
- Realtime subscriptions are not authorization boundaries. Realtime publication and RLS must enforce the same membership checks as ordinary reads.

## 5. Privacy changes, cache and account switching

- Re-evaluate visibility and block state on each server request; do not rely on stale client profile state.
- When visibility changes from public to private, invalidate cached public profile projections and ensure media access follows the new rule.
- On sign-out or Auth UUID change, clear profile detail, search result, conversation, message and avatar caches belonging to the previous account.
- Do not persist private profile or message data in unencrypted shared preferences.
- Signed media URLs should be short-lived and issued only after current authorization; do not treat an unguessable path as access control.

## 6. Required schema evidence before implementation

Obtain the complete authoritative Supabase migration chain and deployed schema for `profiles`, `blocks`, `conversations`, `conversation_members`, `messages`, Storage policies and Realtime publication. Also obtain all table grants, RLS policies, triggers, constraints, RPC definitions, function grants and any legacy PHP routes that still serve profile or messaging data. Do not infer the Supabase schema from legacy PHP or from Flutter field names.

## 7. Acceptance scenarios (not run)

- A private profile is absent from username search and inaccessible through direct ID/API requests by an unauthorized viewer.
- A public profile exposes only its explicitly approved public projection.
- A user cannot modify another profile by substituting an ID or changing client payload fields.
- Either direction of a block prevents direct-conversation creation and all disallowed contact surfaces.
- A block inserted concurrently with conversation creation cannot bypass the server-side transaction rule.
- A block inserted after conversation creation prevents subsequent disallowed messages and notifications.
- A non-member cannot read messages, subscribe to their realtime stream, access attachments or modify membership.
- A sender cannot spoof `sender_id`; a client cannot add an arbitrary member to a private conversation.
- Switching accounts clears all prior profile, search, conversation and message data from the UI.
- Visibility changes take effect for profile data and avatar media without waiting for a client cache refresh.

## 8. Explicit non-claims

The client checks described above are not proof of deployed database security. No live Supabase policies, grants, rows, functions, Storage rules or Realtime configuration were inspected or changed in this pass. This document does not claim that a live privacy breach exists. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.

## Full messaging and profile UI reconciliation — 2026-12-27

- Username lookup in `SupabaseMessagingService.findPublicProfileByUsername` selects only `id, username, display_name, avatar_path` and filters for exact normalized username, `visibility = public`, and `discoverable_by_username = true`. The client checks the captured account before and after the request. This is a useful public projection, but the live RLS/view/function policy is not established by this source.
- The profile editor exposes public/private visibility and discoverability controls. Client validation prevents enabling username discovery while the profile is private. These checks are UX controls; database constraints/policies must independently enforce allowed values and field ownership.
- Direct conversation creation is a four-stage client sequence: read target profile, query `blocks` in both directions, insert a conversation row, then insert two membership rows. These requests are not one transaction. A block or privacy change can race between the check and writes; a failed membership insert relies on best-effort client deletion of the conversation. The required correction is one authenticated transactional server operation that rechecks both users, privacy and block state while creating conversation plus memberships atomically.
- Message list/load/watch calls filter by membership or conversation ID at the client. The service documentation expects RLS, but client filters do not establish server authorization. Exact policies for conversation membership, message rows, Realtime publication and Storage objects remain unverified without the authoritative deployed schema and grants.
- The messaging page captures the owner UUID, listens for Auth changes, increments a session generation, clears the active conversation and replaces the page with an account-changed notice. Send/search/create-conversation handlers check the captured account around awaits. This is a positive UI boundary for this page; it does not replace server-side RLS or prove that other routes/caches have the same lifecycle.
- Text-message retry IDs are retained in a page-memory map keyed by conversation and body, so they survive a transient retry only while that page instance remains alive. Image-message IDs are generated inside `sendImageMessage` on each invocation, with no caller-supplied stable key. The existing text preflight read also remains race-prone without a matching server unique constraint. These are messaging reliability gaps, distinct from profile privacy.
- The messaging page lists conversations by membership and provides a username-based new-conversation flow. The inspected page has no block/unblock action, no user-facing report action, and no existing-conversation block-state control. The account service likewise has no block/unblock methods. Thus the current UI does not expose a complete user blocking workflow.
- **Release decision:** public-profile lookup has client-side filtering and a limited field projection, and the messaging page has an account-switch guard; neither establishes production authorization. Block enforcement, atomic conversation creation, message/Realtime/Storage RLS and account-scoped cache behavior remain release gates. Do not claim blocking or private-chat security as verified until deployed policies and server transaction behavior are reconciled and tested.
- This was a branch-source review only. No live profile, block, conversation, message or media rows/policies were inspected or changed. No SQL, RPC, tests, analyzer, app execution, CI, build, deployment or merge was performed.

## Live Supabase policy and RPC reconciliation — 2026-12-27

Read-only live inspection found:
- The live `profiles_select_visible` policy applies visibility/follower conditions and excludes both directions of blocked pairs. The app username lookup also filters public + discoverable and selects a limited projection.
- Live `get_or_create_direct_conversation(uuid)` is an authenticated-only transactional RPC. It checks peer existence and block state in both directions, takes a pair advisory transaction lock, creates/reuses the conversation and inserts the peer membership. A trigger automatically creates the caller's owner membership.
- **The live RPC does not enforce public visibility or username discoverability.** Since authenticated users can call the RPC directly, the client-side profile preflight alone is not a server authorization boundary. The RPC needs a server-side eligibility check before release.
- The live `messages_insert_member` RLS policy checks sender identity and membership, but not block state. The block-insert trigger only cleans follows in both directions; it does not remove conversation membership. The notification trigger suppresses notifications for blocked pairs, but that does not prevent message insertion.
- The branch's direct-conversation method was updated to call the existing RPC rather than insert both membership rows. This resolves the duplicate primary-key conflict with the live creator-membership trigger, but the code must not ship until the RPC privacy guard is deployed.
- A proposal-only SQL file adds server-side profile eligibility and serialized block/message checks. It is not applied and must be reconciled with the 26-migration authoritative source before any deployment.

This is source and catalog evidence, not a runtime test. No live schema or policy was changed.
