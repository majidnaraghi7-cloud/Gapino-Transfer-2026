# Gapino — Profile, Privacy, Social Graph and Discovery Implementation Blueprint

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Status: implementation blueprint only. No application source, API, database object/data, policy, account setting, external service or production configuration is changed.

## 1. Purpose and precedence

This blueprint joins the existing profile/privacy, search/discovery/follow/feed, reporting/blocking/moderation, group/community and PHP/Supabase/Flutter integration contracts into one ordered implementation plan. It does not replace those contracts or silently resolve decisions reserved for the owner.

Source contracts:
- `PROFILE_PRIVACY_DISCOVERABILITY_AND_DATA_LIFECYCLE_CONTRACT.md`
- `SEARCH_DISCOVERY_FOLLOW_GRAPH_AND_PERSONALIZED_FEED_CONTRACT.md`
- `REPORTING_BLOCKING_MODERATION_AND_APPEALS_CONTRACT.md`
- `SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_CONTRACT.md`
- `PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `MESSAGING_OFFLINE_MEDIA_AND_MULTI_DEVICE_SYNC_CONTRACT.md`
- `STORIES_LIVE_BROADCAST_VOICE_VIDEO_AND_GROUP_CALLS_CONTRACT.md`

Where these documents overlap, the stricter privacy, authorization and safety requirement applies. A contradiction or unresolved owner choice is a release blocker, not permission for an implementation guess.

The existing Messaging and YOU & ME destinations and their approved placement are preserved. This blueprint governs behavior behind existing surfaces; it does not rename, move or remove navigation.

## 2. Verified repository baseline

Read-only inspection of the current branch confirms:
- `lib/api_service.dart` contains room/message operations, phone lookup at `GET /v1/users/lookup`, conversation creation and an account-scoped local message queue. No public-profile, relationship, block, social search or feed API method was found in the inspected file.
- `lib/features/you_and_me_page.dart` stores profile display name/bio in SharedPreferences and follows under `gapino_you_me_following`; sample people and sample follower/following counts are rendered locally.
- `backend/public/index.php` contains authenticated phone lookup with account/IP rate limiting, but its inspected query returns a user by exact phone without a profile discoverability-consent predicate.
- The same PHP router creates conversations after checking that the target account exists and is not platform-blocked; no bilateral user-block check was present in the inspected route.
- The PHP message send/read paths check conversation membership, but no user-to-user block policy was present in the inspected path.
- Existing docs describe separate PHP and Supabase identity/token trust domains. The final identity bridge and the authority for social/privacy decisions must follow the approved integration decision; a PHP token must not be treated as a Supabase JWT.
- The groups contract describes a limited public-room primitive, not a complete group membership, channel, community or public-page service.

These are repository-source observations, not proof about an external deployment. A local UI, cached preference, sample count or route proposal must never be represented as a live server-backed feature.

## 3. Domain boundaries and authoritative ownership

Use one authoritative writer for each mutable domain. The default proposed allocation below is subject to the existing PHP/Supabase integration contract and owner approval.

| Domain | Proposed authority | Client/read model |
|---|---|---|
| Authentication credentials and verified identity | Approved identity provider after gated cutover; Phase 1 follows the recorded PHP-first decision | Flutter receives a short-lived application session; never mixes token types |
| Gapino account mapping | PHP account domain during Phase 1 | Stable opaque subject ID; no matching by phone alone |
| Profile fields and audience preferences | One approved account/profile service | Public and private DTO projections; cache only fields authorized for that account |
| Follow/friend requests, mutes and user blocks | One PHP social-policy service under the approved identity/session model | Server-derived relationship state and counts |
| Platform restrictions and moderator decisions | Restricted moderation service/role boundary | No client-supplied role or sanction authority |
| Group/channel/community/page ownership and membership | Group domain service, coordinated with social policy | Object-specific public/private projections |
| Search and feed | Derived read service; never a second writer for profiles or posts | Cursor-paginated, audience-filtered projections |
| Messages/conversations | Existing PHP messaging domain unless architecture approval moves it | Existing message cache/outbox remains account-scoped |
| Stories/posts/media | Their owning content/media domains after separate lifecycle and authorization gates | Only published and authorized content may enter discovery |

No database migration or table name in this document is an instruction to create it. The canonical schema, keys, constraints, indexes and RLS/service permissions must be reconciled against the actual live schema before any implementation authorization.

## 4. Profile model and DTO boundary

### 4.1 Canonical profile projection

The logical profile record should contain only account-facing attributes and explicit preferences. Proposed fields:
- stable `subject_id`;
- public handle and display name;
- biography and optional avatar/media reference;
- profile audience;
- independent discoverability preferences for handle/name and recommendations;
- explicit phone-discovery consent state and consent revision/time;
- follower/following visibility and count visibility;
- presence visibility preference;
- profile revision and server timestamps.

Do not put password hashes, OTP challenges, bearer tokens, refresh tokens, phone numbers, email addresses, device identifiers, internal admin flags, platform restriction notes, report contents or moderator-only data in a public profile object.

### 4.2 Separate response DTOs

1. **Self profile DTO** — editable account-facing fields plus the current user's own privacy settings. Restricted authentication/security fields remain in a separate session response.
2. **Public profile DTO** — only fields visible to the requesting audience; never contains phone/email or internal account state.
3. **Relationship-aware profile DTO** — public DTO plus a safe relationship action state such as `none`, `requested`, `following` or `mutual`; it must not reveal a hidden block edge.
4. **Moderator view DTO** — separate privileged endpoint and explicit moderator authorization; never reused by ordinary profile/search APIs.

A field that is not visible must be omitted from the response, not returned as an empty string and not merely hidden by Flutter.

### 4.3 Field-level policy matrix

| Field/action | Self | Approved followers | Registered members | Public/anonymous |
|---|---:|---:|---:|---:|
| Display name, public handle | View/edit | If audience permits | If audience permits | Only if profile is public |
| Biography/avatar | View/edit | If audience permits | If audience permits | Only if profile is public |
| Phone/email | Private account settings only | No | No | No |
| Online/last seen | Own setting | Only with explicit presence policy | Only with explicit presence policy | Hidden by default |
| Follower/following lists | View/manage | Per separate list preference | Per separate list preference | Per separate list preference |
| Follower/following counts | View | Per count preference | Per count preference | Per count preference |
| Follow request decision | Own pending requests | Request target only | Request target only | No |
| Moderation/report history | Only safe status details where appropriate | No | No | No |
| Internal role, risk and enforcement notes | No ordinary self-service exposure | No | No | No |

The table is a proposed policy matrix. Final audiences/defaults and any legal requirements must be approved before implementation.

## 5. Privacy settings and effective audience

Keep distinct controls rather than a single “private” switch:
- profile audience: private / approved followers / registered members / public;
- searchable by public handle/name;
- recommend my profile;
- find me by phone: off by default, explicit opt-in;
- allow follow requests and approval behavior;
- show follower list and following list;
- show follower/following counts;
- online/last-seen visibility;
- story/post audience, defined per content item;
- contact upload/sync, off until explicit OS and in-app consent.

Effective access is the intersection of account status, profile audience, relationship state, bilateral block state, group membership, content audience and moderation visibility. The server evaluates this intersection on every relevant request. Flutter visibility controls are presentation only.

Privacy changes must increment a profile/policy revision and invalidate relevant search, feed, relationship and profile caches. Cache invalidation must be scoped to the affected account and audience; account switching must not reuse another account's cached private data.

## 6. Social relationship state machine

### 6.1 Distinct relationship concepts

- **Follow**: one-way subscription to eligible updates.
- **Follow request**: pending request to a private profile; grants no access before approval.
- **Friend/connection**: optional mutual relationship, only if separately approved as a product concept.
- **Mute**: suppresses a user's or object's content without necessarily notifying them.
- **Block**: bilateral safety restriction with precedence across discovery, follows, messaging and invitations.
- **Platform restriction**: enforcement decision made by authorized staff; it is not a user block.

Do not treat “following” as friendship or use the platform `users.is_blocked` flag as a substitute for user-to-user blocks.

### 6.2 Follow request transitions

| Current state | Action | Next state | Authorization |
|---|---|---|---|
| none | Follow public profile | following | Authenticated actor; target eligible |
| none | Follow private profile | requested | Authenticated actor; target accepts requests |
| requested | Target accepts | following | Target account only |
| requested | Target declines | declined/closed | Target account only |
| requested | Actor withdraws | none/withdrawn | Request actor only |
| following | Actor unfollows | none | Follower only |
| following | Target removes follower | none | Target account only |
| any eligible state | Either side blocks | blocked policy state | Block actor; server atomically enforces precedence |
| muted | Unmute | unmuted | Muting actor only |

A repeated request with the same idempotency key and payload returns the original logical outcome. A reused key with a different target/action is rejected. Counts are calculated from committed server relationships, never accepted from client values.

### 6.3 Block precedence and coverage

A block must be checked before returning profile/search/recommendation results and before creating or delivering direct conversations/messages, mentions, follow requests, invitations, story replies, calls and notifications. It must not be possible to bypass a block by using a room, group, cached profile, deep link or older conversation.

The product owner must approve exact behavior for pre-existing group membership, shared public content and existing message history. Default safe behavior: stop new direct interaction and notifications; do not silently delete either user's historical data; hide or limit shared surfaces according to the approved policy and applicable retention requirements.

Do not disclose whether the other person blocked the requester. Use privacy-preserving generic unavailable/not-found responses where revealing a hidden relationship would expose private state.

## 7. Search, discovery and anti-enumeration

### 7.1 Typed search

Use separate typed result categories: people, groups, channels, communities, pages and published posts/stories. Unified search groups these results but does not weaken any category's authorization filter.

Search pipeline:
1. Authenticate and resolve the actor's current stable subject.
2. Validate query length/type and normalize for matching.
3. Build eligible candidates from public/discoverable projections.
4. Apply account status, audience, block, moderation and object membership predicates.
5. Apply bounded ranking and deterministic tie-breakers.
6. Return only audience-safe DTO fields and a signed/opaque cursor.

### 7.2 Persian and Arabic normalization

Normalize match keys consistently while preserving authored display text:
- Arabic ي to Persian ی; Arabic ك to Persian ک;
- Unicode normalization and combining-mark handling;
- collapse repeated whitespace and normalize equivalent whitespace;
- define treatment of zero-width non-joiner/joiner without destroying Persian word boundaries;
- case-fold Latin handles where appropriate;
- preserve original stored spelling for display and editing.

Normalization must be versioned so search indexes can be rebuilt consistently. It must not silently rewrite user profile text.

### 7.3 Phone and contact discovery

Phone lookup must not remain an unrestricted exact-match endpoint. Default phone discoverability is off. If the owner retains phone discovery, require explicit opt-in, a privacy-reviewed matching protocol, strict rate limits, uniform responses and abuse monitoring. Never expose the matched phone number. Contact upload is disabled until both OS permission and clear in-app consent exist; no silent address-book upload.

Rate limits should be configurable by account, network and query class, with operationally approved thresholds. Do not invent numeric limits in application code through this blueprint. Avoid distinct error text, result counts or timing that allow enumeration of private/undiscoverable accounts.

### 7.4 Search result controls

Provide clear empty/loading/error states, clear recent search only if history is deliberately enabled, hide/not-interested feedback and report/block actions. Do not retain raw query history indefinitely by default.

## 8. Feed and recommendation behavior

Start with deterministic relevance and recency, not opaque machine learning.

Supported modes:
- **Following**: published content from followed profiles and eligible joined objects;
- **Discover**: public content with simple explainable relevance/recency;
- **Chronological**: stable server-time ordering;
- **Object feed**: the selected group/channel/community/page's own authorization rules.

Candidate ranking may use public query/topic match, user-selected interests, followed topics and recency. Never use private messages, private group content, unconsented contacts, precise location, sensitive traits or proxies, hidden block edges, or disguised paid placement. Paid/sponsored items must be distinctly labelled and governed by the separate ads contract.

Use server timestamps, stable opaque item IDs and cursor pagination with deterministic tie-breakers. Deduplicate pages and refreshes. Do not interleave local drafts/sample cards with published records. Provide controls to switch feed mode, disable/reset personalization, hide an item and mark “not interested”. Stories remain outside discovery until the separate stories/media/moderation contract is implemented.

## 9. Proposed API contract and route map

All routes below are proposals, not existing endpoints. Exact naming may be adjusted once the current PHP router is decomposed into reviewed domain modules.

| Route | Purpose | Key rule |
|---|---|---|
| `GET /v1/profile/me` | Read self profile and own settings | Authenticated self only |
| `PATCH /v1/profile/me` | Update profile fields | Allow-listed fields, revision/ETag conflict check |
| `GET /v1/profiles/{handle}` | Read visible profile | Audience and block policy applied server-side |
| `GET /v1/profile/me/privacy` | Read privacy settings | Self only |
| `PATCH /v1/profile/me/privacy` | Update privacy/discovery settings | Explicit consent revision and audit event |
| `GET /v1/social/relationships?direction=...` | List visible relationships | List visibility and block policy enforced |
| `POST /v1/social/relationships` | Follow or request | Idempotency key; server derives actor |
| `POST /v1/social/relationships/{id}/decision` | Accept/decline request | Target only |
| `DELETE /v1/social/relationships/{id}` | Unfollow/withdraw/remove follower | Action-specific actor authorization |
| `POST /v1/social/blocks` | Block account | Idempotent; triggers policy/cache reconciliation |
| `DELETE /v1/social/blocks/{id}` | Unblock account | Block actor only |
| `POST /v1/social/mutes` / `DELETE /v1/social/mutes/{id}` | Mute/unmute | Muting actor only |
| `GET /v1/discovery/search` | Typed search | Privacy filters before ranking |
| `GET /v1/discovery/people` | Discoverable people | Opt-in/discoverability only |
| `GET /v1/feed?mode=...` | Feed page | Published authorized content only |
| `POST /v1/feed/feedback` | Hide/not-interested | Actor-scoped and idempotent |
| `POST /v1/users/{id}/reports` | Report a user/content item | Privacy-safe intake; separate moderator workflow |

### 9.1 Request/response conventions

- Derive actor identity from the validated session, never from a client-supplied `actor_id`.
- Use opaque IDs; never return raw SQL rows.
- Use one consistent success/error envelope and stable machine-readable error codes.
- Bound all text, list sizes, query lengths and page sizes.
- Use cursor pagination with deterministic ordering; do not expose offset-only pagination for changing feeds.
- Use idempotency keys for relationship mutations and feedback; bind each key to actor, route and payload hash.
- Return server-derived counts and relationship states.
- Do not leak internal ranking weights, moderation notes or hidden block state.
- Keep PHP bearer and Supabase JWT validation separate until the approved bridge exists.

## 10. Flutter implementation mapping

Current verified relevant files:
- `lib/api_service.dart` — existing HTTP and messaging client; candidate integration boundary, not a place to add UI-specific policy logic.
- `lib/features/you_and_me_page.dart` — current local profile/follow/sample discovery surface; candidate migration target.
- `lib/main.dart` — application startup/navigation composition; preserve existing destination placement.
- `backend/public/index.php` — current PHP router; source evidence only, not a safe long-term location for an unbounded collection of new domain rules.

Proposed future separation, only after implementation authorization:
- a profile repository/client for profile DTOs and privacy preferences;
- a social repository/client for follow requests, blocks and mutes;
- a discovery/feed repository/client for typed cursor pages;
- presentation state/view models that render loading, empty, offline-pending, conflict and error states;
- account-scoped cache keys including subject ID and policy/profile revision.

Do not invent or assume these files already exist. Their exact paths and state-management conventions must be selected after a fresh source-tree review at implementation time.

The YOU & ME screen should progressively replace local sample people and SharedPreferences follow state with server-backed records. Until then, visibly label samples as previews and do not display fabricated live follower counts. Existing Messaging remains in its approved location; conversation entry points must call the same server-side block policy. Preserve the existing message outbox's account ownership and do not queue follow/block/privacy mutations as if they were safely offline-committable. A pending offline action must be visibly pending and re-authorized on the server before it takes effect.

## 11. Cache, offline and multi-device consistency

- Cache only DTOs authorized for the current subject and audience.
- Partition cache keys by account ID, object ID, DTO revision and audience context.
- Clear or invalidate sensitive caches on logout, account switch, account deletion, privacy changes, block/unblock and moderation changes.
- Relationship mutations require online server authority; do not optimistically claim a follow, block or privacy change succeeded while offline.
- When offline, show last-known state with a clear stale indicator; never treat stale cache as proof of current permission.
- Multi-device state is server authoritative; local preferences are presentation hints only.
- Search history is not synchronized or retained unless an explicitly approved user-controlled feature requires it.

## 12. Stories, groups and content integration gates

- Group/channel/community/page visibility and membership must be resolved by their own contract and then passed into common discovery authorization.
- A public room is not automatically a public group or page.
- Stories/posts must not appear in public search/feed until publication, audience, expiry, media access, moderation and deletion are server-enforced.
- Block policy must be shared across direct messaging, group invitations, mentions, story replies and notification fan-out.
- Live broadcasts and calls require their own participant eligibility and block checks; a client-side audience switch is not access control.

## 13. Implementation work packages and dependencies

| Package | Scope | Depends on | Completion evidence |
|---|---|---|---|
| P0 — Identity and policy foundation | Confirm Phase 1 PHP session authority, stable subject IDs, policy owner and token boundaries | Auth/session decision; deployment readiness | Approved ownership record and route auth matrix |
| P1 — Profile read/write | Self/public DTOs, field allow-list, privacy settings, revisions and cache invalidation | P0; profile contract | DTO/API specification, authorization matrix, privacy review |
| P2 — Blocks and mutes | User block/mute state, precedence, conversation/message enforcement | P0; moderation contract | Complete route coverage matrix and abuse/privacy review |
| P3 — Follow graph | Public follow/private request state machine, decisions, counts, idempotency | P1/P2 | Transition table, concurrency/idempotency design, multi-device rules |
| P4 — Search and discovery | Persian normalization, typed search, phone consent, anti-enumeration | P1/P2/P3; operational rate-limit policy | Privacy-filtered query plan and adversarial acceptance cases |
| P5 — Feed | Following/Discover/Chronological/Object feeds and user controls | P3/P4; content publication | Cursor/order contract, ranking transparency and privacy review |
| P6 — Flutter migration | Repositories, state, account-scoped caches and YOU & ME migration | P1–P5; approved UI review | Screen-to-API mapping and honest offline/sample states |
| P7 — Content expansion | Stories, posts, groups/pages and media integration | P2–P6 plus specialized contracts | Per-object audience/moderation/media acceptance matrix |
| P8 — Verification and release | Automated authorization/privacy/abuse/device verification | All prior packages; explicit hold lifted separately | Owner-approved test evidence and controlled release approval |

Do not start a later package while its prerequisite policy or identity decision is unresolved. Implementation and verification remain separate authorizations.

## 14. Owner decisions still required

1. Confirm final profile audiences and conservative defaults.
2. Decide whether “friend/connection” is a real product relationship or whether one-way follow is sufficient.
3. Approve follower/following list and count visibility defaults.
4. Decide whether phone-based discovery should exist at all; default remains off.
5. Approve exact pre-existing conversation/group behavior after a block.
6. Approve whether public/anonymous users may view public profile metadata or whether sign-in is required.
7. Approve feed modes and whether personalization is enabled by default; chronological mode must remain available.
8. Confirm the final PHP/Supabase identity bridge and policy-service ownership under the existing integration decision.
9. Approve retention and deletion behavior for relationship edges, search history, reports and derived feed caches.

No choice is inferred from silence. Until decisions are recorded, use the more privacy-protective behavior and keep the affected feature gated.

## 15. Risk register

| Risk | Impact | Required mitigation |
|---|---|---|
| PHP/Supabase identity ambiguity | Cross-account data exposure or broken authorization | One validated subject mapping; never accept the wrong token type |
| Client-only block/follow state | Bypass through API, another device or stale cache | Server-authoritative relationship/policy checks |
| Phone lookup without consent | Account enumeration and unwanted discoverability | Opt-in, uniform responses, rate limits or removal |
| Public/private DTO confusion | Private field leakage | Separate DTOs and field omission |
| Search before block enforcement | Discovery bypasses safety settings | Enforce blocks before candidate generation |
| Stale cache after privacy change | Previously visible data remains exposed | Revisioned cache invalidation and reauthorization |
| Local sample data presented as live | Misleading product behavior | Preview labels until real server records exist |
| Opaque/manipulative ranking | Loss of user control and trust | Deterministic relevance, explanation and feed controls |
| Premature story/feed publication | Unauthorized content exposure | Separate content lifecycle and moderation gates |

## 16. Acceptance criteria for later authorized implementation

1. Self, public and moderator DTOs are separate and do not expose restricted fields.
2. Every profile field/action follows the approved audience matrix on the server.
3. Phone discovery is off unless explicit consent is recorded; no contact upload occurs without OS and in-app consent.
4. Follow/private-request transitions are server-authoritative, idempotent and consistent across devices.
5. User blocks override search, recommendations, follow actions, conversations, messages, invitations, mentions and notification fan-out.
6. Hidden block state cannot be inferred through result counts, error differences or relationship labels.
7. Persian/Arabic normalization is deterministic and display spelling remains unchanged.
8. Search/feed pagination is cursor-based, stable and deduplicated.
9. Following, Discover, Chronological and Object feeds are distinct; ranking excludes sensitive/private signals.
10. Sample/local records are never presented as online people, live counts or published content.
11. Cache invalidation follows account switch, privacy revision, block changes and deletion.
12. Messaging and YOU & ME navigation placement remains unchanged.
13. Stories and media remain gated until audience, lifecycle, moderation and storage authorization are enforced.
14. No implementation is considered production-ready without separately authorized tests, privacy review and operational readiness evidence.

## 17. Explicit non-actions and verification boundary

- No Flutter, PHP, SQL, schema, API, UI, dependency or workflow source was changed.
- No database object, migration, RLS policy, grant, trigger, function, account, profile, relationship, block, search history or feed record was created or modified.
- No privacy setting, contact permission, phone-discovery setting, external provider or production service was configured.
- No test, Flutter analysis, app execution, PHP/Composer command, workflow dispatch, APK/AAB build or deployment was run.
- No live deployment state is inferred from repository source.
- The approved Messaging and YOU & ME navigation placement remains unchanged.
- The implementation and verification hold remains active; this blueprint is not evidence that these online features currently work.
- The main branch is outside this work.

This document is an implementation plan, not an implementation or launch approval.
