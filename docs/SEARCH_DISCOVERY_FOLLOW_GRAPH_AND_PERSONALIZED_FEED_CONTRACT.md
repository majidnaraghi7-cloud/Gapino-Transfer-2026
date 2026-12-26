# Gapino — Search, Discovery, Follow Graph and Personalized Feed Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only. No application source, database object/data, API endpoint, search index, ranking model, moderation rule, RLS policy, analytics pipeline or production setting is changed.

## 1. Purpose and fixed product boundaries

This contract defines a privacy-preserving discovery system for people, groups, channels, communities and public pages; a server-authoritative follow/friend relationship graph; and a transparent, controllable feed.

The approved navigation placement of Messaging, YOU & ME and related destinations is preserved. This document specifies behavior behind the existing surfaces and does not rearrange navigation.

Discovery must not become a mechanism to expose private accounts, infer sensitive traits, reveal phone numbers, bypass blocks, or manufacture popularity. Search results and recommendations are suggestions, never authorization. The server remains authoritative for every profile, relationship and content access.

## 2. Current repository evidence and boundary

Read-only inspection of `docs/SOCIAL_DISCOVERY_FOLLOW_STORIES_AND_LIVE_PRIVACY_AUDIT.md`, `docs/PROFILE_PRIVACY_DISCOVERABILITY_AND_DATA_LIFECYCLE_CONTRACT.md`, `lib/features/you_and_me_page.dart`, `lib/api_service.dart` and `backend/public/index.php` supports these findings:

- YOU & ME currently contains hard-coded sample people, handles, biographies and follower/following labels. Search and following-only filtering operate on that in-memory collection.
- Follow/unfollow state is persisted locally in SharedPreferences under `gapino_you_me_following`; it is not a server relationship graph.
- Profile display name and bio in this surface are local fields. The profile audit records no authenticated public-profile read/update API.
- Text stories are local-only notes stored under `gapino_local_stories`; they are not published stories or a server-backed feed.
- The live audience and comments switches are local preferences and do not enforce access to a live stream.
- The PHP API includes exact phone lookup with rate limits, but the reviewed route does not enforce a profile-level phone discoverability consent rule.
- No server-backed people discovery, follow graph, ranked feed, post/reaction feed or search index is established by the reviewed repository.

These are source-level findings only. They do not establish the status of any external deployment. Sample records and local counts must remain clearly labeled as previews until real server-backed data exists.

## 3. Discovery object types

The discovery service may return only object types already defined by their respective contracts:
- people/profiles;
- groups;
- broadcast channels;
- topic communities;
- public pages;
- published stories/posts, only when their publishing and media authorization contracts are implemented.

Each result must include a typed opaque object ID, display-safe title/name, allowed avatar/preview reference, object type, visibility state as appropriate, and only those summary fields approved for its audience. Do not return raw database rows.

Never expose phone numbers, email addresses, OTP/session fields, device tokens, internal account flags, private moderation data, private membership lists or unapproved location details in discovery DTOs.

## 4. Search modes and query behavior

Separate search modes:
1. **People** — opt-in discoverable profiles and explicitly public profile handles/names.
2. **Groups and communities** — objects whose metadata is discoverable to the requesting audience.
3. **Channels and pages** — public or explicitly shared publisher identities.
4. **Posts/stories** — only published content visible to the requester; local drafts and private content are excluded.
5. **Unified search** — typed results grouped by category, with the same authorization filters applied before response.

Search rules:
- Normalize Unicode and Persian/Arabic character variants consistently; preserve the original display spelling. Define normalization for ی/ي, ک/ك, diacritics, whitespace and zero-width joiners without corrupting user-visible text.
- Treat query text as data, not executable syntax. Use parameterized queries and bounded query length.
- Apply minimum query length and per-account/network rate limits to reduce enumeration and scraping. Exact thresholds require operational evidence and approval.
- Support cursor pagination with deterministic tie-breakers; avoid offset-only pagination for a changing result set.
- Return a stable empty state and safe error envelope; do not reveal whether a hidden/private account exists.
- Search result snippets must not contain text from content the requester cannot open.
- Search must honor current account restrictions, audience settings, block rules, object membership and moderation visibility before ranking.
- Do not offer arbitrary phone-number lookup as the default people search. If phone discovery is retained, it must be opt-in per account, use a privacy-preserving match flow, rate limits and anti-enumeration response behavior.
- Contact upload/sync is off until explicit OS and in-app consent. Never silently upload the address book.

## 5. Discoverability and profile audience

Profile visibility and search discoverability are distinct settings. A person may have a visible profile link but opt out of recommendation/search, or allow search by public handle but not phone.

Proposed settings:
- profile audience: private / approved followers / registered members / public;
- searchable by handle/name: on/off;
- recommend my profile: on/off;
- find me by phone: off by default, explicit opt-in;
- allow follow requests: on/off or private-account approval;
- show follower/following lists: audience-controlled;
- show counts: optional audience-controlled;
- show online/last-seen: separate presence preference, hidden by default until opt-in.

Defaults in the existing profile contract remain proposed pending owner approval. Search and recommendation APIs must apply the effective audience server-side. Hidden fields must be omitted, not merely blanked in the UI.

Avoid sensitive-trait inference or targeting. Do not infer or rank people by health, disability, religion, ethnicity, political beliefs, sexuality, financial status, precise location or other sensitive attributes. Do not use private messages, contact books or private group membership as recommendation features.

## 6. Follow and friend relationship model

Do not conflate following with friendship:
- **Follow** is a one-way subscription to eligible public updates.
- **Follow request** is a pending request to a private account.
- **Friend/connection** is mutual and requires an explicit acceptance flow, only if the product chooses to offer it.
- **Block** is a safety relationship with precedence over follows, requests, recommendations and direct contact.
- **Mute** hides or suppresses content without necessarily notifying the other person.
- **Restrict** is a platform enforcement state, distinct from user-to-user follow state.

Recommended relationship states:
- none;
- requested;
- following;
- followed_by;
- mutual;
- declined;
- blocked_by_me;
- blocked_me (do not expose as a definitive state if it leaks private information);
- muted;
- removed/revoked.

Rules:
1. Follow and unfollow operations are authenticated, idempotent and server-authorized.
2. Private-account follow requests do not grant access until accepted.
3. A request may be accepted, declined, withdrawn or expire under a defined policy.
4. Blocking overrides follow, friend, mention, messaging, invitation and recommendation behavior according to the block contract.
5. Unfollow, remove-follower, mute and block are distinct actions with clear user-facing explanations.
6. A blocked account must not be suggested as a new contact or exposed through a mutual-follower explanation that defeats the block.
7. Counts are server-derived and must not be accepted from client-supplied values.
8. Relationship changes emit audit/notification events only after successful commit; retries must not duplicate them.
9. Account deletion, suspension and privacy changes must reconcile relationship edges and invalidate affected caches.
10. Do not use follower counts as a measure of user worth or as the sole ranking signal.

## 7. Discovery ranking and recommendation principles

Ranking must be explainable, bounded and privacy-preserving. Candidate signals may include:
- exact match to the submitted public name/handle/query;
- user-selected interests or followed topics, only with explicit control;
- recency and relevance of public content;
- public group/channel/page topic match;
- relationships the user explicitly created (e.g. follows), without exposing private relationship data;
- user feedback such as “show less” or “not interested”.

Do not use:
- private message contents or private group discussions;
- uploaded contacts without explicit consent;
- sensitive-trait inference or proxies;
- exact location or continuous location tracking;
- hidden block edges to recommend blocked people;
- paid placement disguised as organic ranking;
- engagement bait, outrage or compulsive usage as optimization objectives.

Initial product behavior should favor simple deterministic relevance and recency over opaque machine-learning ranking. If personalized ranking is later used, provide a concise “Why am I seeing this?” explanation, controls to reset or disable personalization, and a chronological/following feed alternative.

Sponsored content, if introduced, must be separately labeled, governed by ad privacy rules, and never sold as an organic recommendation. No advertising targeting by sensitive traits or private conversation content.

## 8. Feed types, ordering and controls

Provide distinct feed modes:
- **Following** — content from accounts/objects the user follows or belongs to, subject to visibility and mute rules.
- **Discover** — eligible public content selected by relevance and recency, with transparent controls.
- **Chronological** — a deterministic time-ordered view for users who prefer no ranking.
- **Object feed** — group/channel/community/page content under that object's rules.

Every feed item must be a published server record with an opaque ID, author/object reference, canonical server timestamp, content revision, visibility/audience and moderation state. Do not mix local drafts or sample cards into a live feed without an explicit preview label.

Ordering:
- Use server timestamps and stable ID tie-breakers.
- Cursor pagination must remain stable as new posts arrive.
- Deduplicate across pages and refreshes.
- Keep pinned items separate from ordinary chronological ordering and label them.
- Do not silently reorder already-read items in a way that causes loss or repeated display.
- Return the next cursor and enough metadata to explain feed mode; do not return internal ranking weights.

User controls:
- follow/unfollow;
- mute/unmute object;
- hide item / show less;
- not interested;
- report content/account;
- switch feed mode;
- reset or disable personalization;
- manage topic interests;
- block account;
- hide sensitive preview content where supported.

These controls must have clear scope and reversible behavior where safe.

## 9. Stories and ephemeral content

Stories remain outside the live discovery/feed service until the separate story lifecycle is implemented. Before enabling published stories define:
- content types and media constraints;
- expiry and retention;
- audience selection and server enforcement;
- viewer-list privacy and whether views are visible to creators;
- replies/reactions and their privacy;
- report, block, moderation and appeal behavior;
- deletion, archive and device-cache invalidation;
- duplicate-safe upload/publication and retry reconciliation.

A local story draft must never appear in another user's discovery results. A local audience preference does not secure a stream or story. Do not enable live audience controls as if they enforce privacy before a real provider and authorization path exist.

## 10. Abuse prevention and search integrity

- Apply layered rate limits per account, IP/network and query class, with adaptive safeguards against scraping and enumeration.
- Avoid revealing account existence through different error messages, result counts or timing where privacy settings hide the profile.
- Detect automated account creation and coordinated spam using proportionate, privacy-reviewed signals; provide appeal for erroneous restrictions.
- Rate-limit follows, requests, invitations, mentions, reactions and repeated searches.
- Use server-side deduplication and idempotency keys for relationship mutations and content interactions.
- Do not punish accounts solely because of report volume or popularity patterns.
- Maintain an audit trail for profile discoverability changes, relationship actions, moderation decisions and ranking-policy changes without logging raw sensitive query histories indefinitely.
- Provide user controls to clear recent searches and define retention limits for search history; do not retain query history by default unless an approved feature requires it.
- Do not expose private search terms to other users.

## 11. API and data model proposals (design only)

Conceptual data structures:
- `public_profile_projection`: subject_id, public_handle, display_name, avatar_reference, bio, audience, searchable_by_name, recommendable, updated_at.
- `social_relationships`: actor_subject, target_subject, relationship_type, state, created_at, updated_at, decision_at.
- `social_mutes`: actor_subject, target_type, target_id, muted_until, created_at.
- `discovery_preferences`: subject_id, personalization_enabled, feed_mode, topic selections, updated_at.
- `search_history`: optional, only if user-controlled feature is approved, with bounded retention and delete control.
- `feed_items` or materialized feed projection: opaque item ID, source object, author, revision, server timestamp and audience-safe metadata; canonical post records remain source of truth.
- `feed_feedback`: subject_id, item_id, feedback_type, created_at, with purpose limitation and retention.

Illustrative routes (not implemented):
- `GET /v1/discovery/search?q=...&type=...&cursor=...` — typed privacy-filtered search.
- `GET /v1/discovery/people?cursor=...` — discoverable profiles.
- `GET /v1/discovery/recommendations?cursor=...` — eligible suggestions with reason codes safe to disclose.
- `GET /v1/feed?mode=following|discover|chronological&cursor=...` — paginated feed.
- `POST /v1/social/relationships` — create follow/request/friend action under target policy.
- `DELETE /v1/social/relationships/{id}` — unfollow/withdraw under actor authorization.
- `POST /v1/social/relationships/{id}/decision` — accept/decline request.
- `POST /v1/social/mutes` and `DELETE /v1/social/mutes/{id}` — mute controls.
- `POST /v1/feed/feedback` — hide/not-interested feedback.
- `DELETE /v1/discovery/search-history` — clear optional search history.

All actor identities derive from the validated server session. Use typed response DTOs, parameterized search, bounded inputs, cursor pagination, rate limits, idempotency and consistent error envelopes. Apply audience, block, moderation and object membership predicates before candidate results leave the server. These routes and data structures are proposals only.

## 12. Accessibility, localization and UX honesty

- Normalize search consistently while preserving Persian text as authored.
- Support RTL layout, screen readers, keyboard/focus navigation and readable empty/loading/error states.
- Make sample content visually and textually distinct from real accounts.
- Label pending follow requests, local drafts and unsynchronized actions honestly.
- Explain why a result is recommended without revealing another user's private activity.
- Do not rely only on color, follower counts, badges or animation to communicate status.
- Respect reduced-motion and user preferences; avoid infinite feed auto-refresh or manipulative notification loops.
- Keep feed controls reachable and understandable on small Android screens.

## 13. Acceptance criteria for future implementation

1. Search returns only profiles and content visible to the authenticated requester.
2. Private/undiscoverable accounts cannot be enumerated through search, phone lookup, counts or error differences.
3. Persian/Arabic normalization yields consistent matching without altering display text.
4. Follow requests, approvals, unfollows, mutes and blocks are server-authoritative and idempotent.
5. Block rules override discovery, recommendations, follows, mentions, messaging and notifications consistently.
6. Counts and feed records are server-derived, paginated and stable across refreshes.
7. Following, Discover and Chronological feeds are distinct and user-selectable.
8. Local sample data and local stories are never represented as online accounts or published content.
9. Ranking avoids sensitive inference, private messages, unconsented contacts and disguised paid placement.
10. Users can control personalization, hide results, reset preferences and clear optional search history.
11. Stories remain unavailable to public discovery until audience, media, moderation and expiry are server-enforced.
12. Automated, integration, privacy and device tests occur only after the owner explicitly lifts the current verification hold.

## 14. Implementation sequence and dependencies

1. Close identity/session and deployment prerequisites; do not attach social graph records to an unverified account identity.
2. Approve profile audience, discoverability, phone lookup consent and block semantics.
3. Resolve unified profile validation limits and establish authenticated public-profile DTOs.
4. Implement the relationship graph and block enforcement before exposing discovery or follow feeds.
5. Implement typed, cursor-paginated search with privacy filters and anti-enumeration protections.
6. Implement Following and Chronological feeds using published, authorized records.
7. Add Discover ranking and user feedback only after privacy-safe candidate generation is proven.
8. Implement stories/posts/media publication after media authorization and moderation workflows are ready.
9. Replace local sample people and local follow actions with server-backed records; retain explicit preview labels until then.
10. Conduct authorized automated, integration, privacy and device verification only after the owner lifts the hold.

## 15. Explicit non-actions and status

- No Flutter/PHP source, dependency, API route, search index or ranking model was changed.
- No database schema, migration, index, RLS policy, grant, trigger, function or production data was changed.
- No account, follow edge, friend request, search history, feed item or content record was created or modified.
- No analytics, contact sync, personalization, advertising or external recommendation service was configured.
- No tests, app execution, Flutter analysis, PHP/Composer command, workflow dispatch or APK/AAB build was run.
- The approved Messaging and YOU & ME navigation placements remain unchanged.
- The main branch remains outside this work.

This contract is design-only and is not evidence that online discovery, follows or personalized feeds currently operate.
