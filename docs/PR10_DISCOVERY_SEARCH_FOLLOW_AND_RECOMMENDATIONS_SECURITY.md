# Discovery, search, follow and recommendation security contract

**Status: repository capability audit and design contract only. No search/follow/recommendation feature, database schema, RLS policy, live user data or ranking job was changed.**

## 1. Confirmed branch behavior

- `SupabaseAccountService.myProfile()` reads a fixed set of fields for the authenticated user's own profile.
- `updateMyProfile()` supports username, visibility and `discoverable_by_username`, with client-side format checks and owner-scoped update.
- The messaging service's public username lookup requires both `visibility = public` and `discoverable_by_username = true`, and returns a limited profile projection. It is currently used to start a direct conversation by username.
- The current branch does not evidence dedicated discovery/search, follow/unfollow, follower/following list, or recommendation services and UI call sites. Repository code searches for common follow/follower/following/search methods returned no matching implementation.
- The existing profile privacy contract already identifies the need to keep private profiles out of username search and indirect lookups. The complete deployed Supabase migration chain and policies are not present in the branch snapshot.
- These are branch observations only. They do not prove that no legacy PHP endpoint or deployed database object exists.

## 2. Search and discovery rules

- Search may return a profile only when the server confirms the profile is discoverable and its visibility permits the viewer to see it.
- A private profile must not leak through exact username search, partial search, autocomplete, suggested accounts, mutual connections, trending lists, profile counts or timing differences.
- A public profile must expose only an explicit public projection. Never return phone, email, recovery metadata, moderation notes, internal roles, device tokens, private settings or private relationship details.
- Search results must not reveal whether a hidden account exists. Use consistent not-found behavior and avoid distinguishable errors for private/non-discoverable targets.
- Normalize usernames and enforce case-insensitive uniqueness in the database with a race-safe unique constraint. Client validation is not authoritative.
- Apply server-side pagination, maximum query length, minimum query length, bounded result count, rate limits and abuse monitoring. Do not fetch the entire profile table to filter locally.
- Search by display name should be separately configurable from username discovery; disabling username discovery must have a clearly documented effect on other discovery surfaces.
- Search indexes, logs, analytics and caches must not retain private query-to-account associations longer than necessary.

## 3. Follow request and relationship state

Define an explicit relationship state machine before implementing:
- public profile: follow may become active immediately if the product chooses open following;
- private profile: follow request remains pending until the owner approves;
- approved: follower relationship grants only the explicitly documented audience permissions;
- rejected/cancelled: no follower-only access is granted;
- removed/unfollowed: access is revoked according to policy and cached projections are invalidated;
- blocked: relationship creation and contact surfaces are denied in both directions;
- suspended/deactivated/deleted account: relationships and discovery are handled according to a documented lifecycle.

The server must derive the actor from `auth.uid()`. Clients must not set actor IDs, approval status, accepted timestamps, follower counts or privileged relationship flags.

## 4. Follower/following lists and counts

- A user may view their own full follower/following lists.
- Other viewers may see relationship lists only if the target profile's explicit privacy policy allows it.
- Private profiles must not leak follower identities through public counts, mutual-follower badges, suggestions, search facets or notification previews unless specifically permitted.
- Counts should be server-derived or transactionally maintained; never accept client-supplied counts.
- Enforce unique (follower_id, followed_id) pairs and prevent self-follow.
- Pagination must be stable and bounded. Do not expose raw emails, phone numbers or internal moderation fields in list projections.

## 5. Recommendation and ranking safeguards

- Recommendations must use only data whose use is covered by the product's privacy notice and user controls.
- Exclude private/non-discoverable profiles, blocked pairs, suspended accounts, and accounts the viewer has hidden.
- A mutual connection or shared group must not override a private profile's discovery preference.
- Do not use contact-book uploads, precise location, sensitive traits, inferred health/religion/politics, or private messages as recommendation signals.
- Avoid exposing why a specific private person was recommended or disclosing another user's hidden relationship graph.
- Provide controls to hide/dismiss recommendations and, where practical, disable personalized recommendations.
- Apply abuse controls against scraping, mass enumeration, fake follows, follow churn and automated account discovery.
- Ranking should not create a hidden path around blocks, privacy settings or moderation restrictions.

## 6. Blocking, race conditions and notifications

- Follow requests, approvals, unfollows and blocks must be serialized or protected by constraints/transactions so a concurrent block cannot race a follow approval.
- A block must prevent new follows and requests in either direction and must invalidate pending requests according to product policy.
- Unfollow/block/privacy changes must invalidate search/recommendation caches and relationship-dependent media access.
- Notifications for follow requests/approvals must reveal minimal information and re-check current access when opened.
- Realtime relationship events must be delivered only to authorized participants.
- Account switching must clear cached search results, suggestions, follower lists and profile previews before displaying another account's data.

## 7. Required schema evidence before implementation

Reconcile deployed and legacy definitions for profiles, follows/follow_requests, blocks, account status, moderation, search RPCs, indexes, triggers, RLS, grants, Storage helpers, Realtime publication, analytics and recommendation jobs. Confirm exact product rules for private-profile requests, public following, follower-list visibility, mutual connections, username/display-name search, recommendation controls and account deletion. Only then author migration proposals and client integration.

## 8. Acceptance scenarios (not run)

- Exact and partial search never returns a private or non-discoverable profile to an unauthorized viewer.
- Autocomplete, suggestions, mutual badges and counts do not reveal hidden accounts or relationships.
- A public search result contains only the approved public projection.
- Case variants cannot create duplicate usernames under concurrent updates.
- A private-profile follow request remains pending until the owner approves it.
- A client cannot forge actor ID, approval status, accepted timestamp or follower count.
- Self-follow and duplicate follow rows are rejected safely.
- Block and follow approval racing concurrently cannot leave an active relationship against the block policy.
- Unfollow, block and privacy changes invalidate cached and realtime access.
- A viewer cannot enumerate the profile table through unbounded search or pagination.
- Recommendation generation never bypasses privacy/block/suspension rules or uses prohibited sensitive/private signals.
- Account switching removes prior account search and relationship data from visible state.

## 9. Explicit non-claims

No deployed follow schema, search RPC, RLS, grants, ranking job, analytics configuration or legacy endpoint was inspected in this pass. No follow/discovery feature is claimed as implemented. This contract does not prove live enforcement. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.
