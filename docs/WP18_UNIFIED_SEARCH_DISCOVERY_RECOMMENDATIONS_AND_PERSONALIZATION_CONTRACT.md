# Gapino — WP-18 Unified Search, Discovery, Recommendations and Personalization Contract

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only product and architecture contract.

## 1. Objective

Define a unified, privacy-respecting discovery experience across Gapino: people, profiles, groups, channels, communities, public pages, posts/stories where eligible, marketplace listings, games, knowledge topics and help resources.

The purpose is useful retrieval and user-directed discovery, not maximizing time spent in the app. Search and recommendations must be explainable, controllable, age-appropriate, privacy-aware and resilient to incomplete/offline data.

This is a target design. It does not claim that a server-backed search engine, follow graph, social feed, recommendation service or marketplace search is currently deployed.

Existing navigation and product placement must remain unchanged. Messaging and YOU & ME retain their approved positions. WP-18 does not move, remove or rename existing menus or routes.

## 2. Current evidence and limitations

Fresh read-only source snapshots:
- `lib/features/you_and_me_page.dart`: SHA `395143c4d7e036341c2671dfd84f91db9bce03d1`, 1,073 lines.
- `lib/main.dart`: SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109`, 3,736 lines.

The existing search/discovery and WP-03 contracts record:
- YOU & ME contains a local search controller/query, local following state in SharedPreferences, local profile data and local story operations.
- Sample people and sample follower/following figures are presentation data, not verified server profiles or real social graph metrics.
- Contact discovery is off by default in the reviewed design; phone lookup requires an explicit discoverability/consent model before being used for discovery.
- No complete server-backed people search, follow graph, public feed, post/reaction search or personalized recommendation service was established by the reviewed source contracts.
- Existing phone lookup must not be repurposed as an unrestricted public directory.
- Existing Messaging and YOU & ME destinations remain as approved.

These are repository/static review findings, not proof about an external live deployment.

## 3. Product principles

1. **User intent first:** direct query and chosen filters outrank inferred interests.
2. **Privacy by default:** private accounts, hidden profiles, blocks and audience rules are enforced server-side before ranking.
3. **No sensitive inference:** do not infer or target users based on health, disability, religion, ethnicity, sexual orientation, political beliefs, precise location, financial distress or other sensitive traits.
4. **No contact scraping:** address-book access is off by default, separately permissioned, purpose-limited and revocable; do not upload contacts merely to improve ranking.
5. **Age-appropriate results:** exclude restricted goods/services, adult content, gambling and other prohibited or age-inappropriate material; apply eligibility rules before ranking.
6. **Transparent promotion:** paid placement is labelled and never disguised as organic recommendation.
7. **No engagement manipulation:** no deceptive urgency, infinite autoplay, shame-based prompts, hidden controls or ranking optimized solely for session duration.
8. **Control and reset:** users can choose feed mode, mute topics/accounts, clear eligible search history, pause personalization and reset recommendation signals.
9. **Explainability:** provide concise reasons such as “because you follow this public topic” or “popular in this category”, only where true.
10. **Data minimization:** retain only signals needed for a documented purpose and approved retention period.

## 4. Search domains and unified experience

The search surface may present domain tabs/filters without changing the app's approved primary navigation:
- All results
- People and public profiles
- Groups and channels
- Communities and public pages
- Posts and stories (only public/authorized)
- Marketplace listings
- Games and knowledge topics
- Help and support resources

Search results must carry a typed entity kind and stable canonical ID. Never infer entity type from display text or trust a client-supplied result URL.

### 4.1 Search modes

- Exact/phrase search for names, titles and known identifiers.
- Prefix search for names and categories.
- Full-text search for public descriptions and eligible content.
- Structured filters for category, public region, date/status and other non-sensitive fields.
- Semantic/related discovery only after explicit product approval, privacy review and an evaluation dataset.
- Recent searches stored locally/account-scoped according to user choice and retention rules; clear-history action available.
- Suggestions must not reveal hidden accounts, private group names or another user's queries.

### 4.2 Persian and multilingual handling

- Normalize Persian/Arabic character variants (including ی/ي and ک/ك), zero-width non-joiner, whitespace and common punctuation for matching.
- Preserve original display text; normalization is for indexing/query comparison only.
- Handle Persian digits, Arabic-Indic digits and Latin digits where appropriate.
- Support mixed Persian/Latin names, transliteration variants only where reliable.
- Do not silently rewrite a person's public display name.
- Provide accessible “no results” and alternative query suggestions without exposing private data.

## 5. Authorization before ranking

The retrieval pipeline must filter for access before scoring:
1. Authenticate when the domain requires it.
2. Apply public/private visibility.
3. Apply account discoverability preference.
4. Apply bilateral block and safety restrictions.
5. Apply group membership and channel/page role visibility.
6. Apply content audience and publication status.
7. Apply age/jurisdiction and prohibited-category eligibility.
8. Apply seller/listing moderation and expiry state.
9. Only then rank eligible candidates.

A hidden or unauthorized object must not leak through result counts, autocomplete, spelling correction, snippets, thumbnails, timing differences or “people you may know” cards.

### 5.1 People discovery

- Only profiles with discoverability enabled may appear in public people search.
- Private accounts appear only in authorized contexts and with limited profile fields.
- Phone number/email are never returned as search result fields.
- Phone lookup is not equivalent to profile discovery; any phone-based lookup requires separate, explicit, revocable consent and anti-enumeration controls.
- Contacts import is opt-in, purpose-specific, revocable and not a prerequisite for using the app.
- Never reveal whether a specific phone number is registered.
- Rate-limit exact identifiers and repeated queries; detect enumeration.
- Do not show precise distance or home/work location.
- Respect block in both directions across search, suggestions, recommendations and messaging handoff.

### 5.2 Groups, channels and pages

- Public groups/pages may be indexed only when publication and discovery settings allow it.
- Private/invite-only groups are excluded from public search and suggestion counts.
- Membership-only posts and member lists remain invisible to non-members.
- Join requests/invitations are explicit user actions; recommendations never auto-join.
- Group owners can control discoverability and preview fields within policy.
- Membership changes and block state must invalidate affected caches.

### 5.3 Posts and stories

- Index only published content whose audience allows the requesting viewer.
- Stories are ephemeral by product policy and must not silently become permanent search records.
- Expired, deleted, hidden or removed content must disappear from retrieval and invalidate cached previews within a documented bound.
- Search snippets must not reveal text beyond the viewer's access.
- Do not include private message content in global search by default; any future private-message search is a separate, opt-in, account-scoped feature with its own retention and authorization design.

### 5.4 Marketplace discovery

Marketplace search follows WP-17:
- only published, non-expired and eligible listings;
- seller and listing moderation state enforced before ranking;
- category and structured filters;
- coarse location only;
- promoted placements explicitly labelled;
- no restricted goods or age-inappropriate listings;
- no use of sensitive personal traits to target offers.

## 6. Recommendation surfaces

Recommendations are optional modules, not a hidden replacement for search:
- suggested public profiles;
- public groups/channels/pages;
- relevant posts/topics;
- marketplace categories/listings;
- games and learning topics;
- “continue where you left off” only for the user's own eligible progress.

Each surface needs a clear purpose, eligibility filter, explanation and dismiss/mute control. Empty states must remain useful without fabricating candidates.

### 6.1 Recommendation modes

- **Following:** content from accounts/pages the user explicitly follows and is authorized to view.
- **Latest:** chronological eligible public content.
- **For you:** optional relevance ranking with visible explanation and reset/pause controls.
- **Popular in category:** aggregate popularity with minimum privacy thresholds and anti-manipulation controls.
- **Explore by topic:** user-selected topic/category, not inferred sensitive identity.

If a mode cannot be supported by reliable server data, show a truthful unavailable/empty state rather than a sample feed presented as live.

### 6.2 Candidate generation

Candidates may be generated from:
- explicit follows and saved topics;
- user-selected categories and search filters;
- public content metadata and freshness;
- aggregate interactions after privacy thresholds;
- language selected in app settings;
- coarse region only when the user explicitly requests local results.

Do not use contact lists, private messages, hidden profile attributes, sensitive demographic inference, device fingerprinting or precise location as ranking features.

### 6.3 Ranking principles

Apply hard eligibility first. Within eligible candidates, a transparent score may consider:
- direct query match;
- explicit topic/category selection;
- freshness;
- explicit follow relationship;
- quality/safety status;
- aggregate relevance with anti-spam safeguards;
- diversity and repetition limits.

Do not optimize solely for clicks, outrage, controversy, compulsive return or time-on-app. Avoid popularity feedback loops that permanently suppress new creators. Provide exploration opportunities with clear labels and minimum quality/safety checks.

## 7. User controls and privacy settings

Provide:
- personalization on/off;
- feed mode selector;
- manage followed topics/accounts;
- mute/unmute account or topic;
- “not interested” feedback;
- hide/report result;
- clear recent searches;
- reset eligible recommendation history;
- discoverability control for profile;
- separate phone lookup consent;
- separate contacts permission and revocation;
- coarse region selection;
- explanation of why a recommendation appeared.

Turning personalization off must not disable basic search, safety enforcement or user-selected follows. Revocation must stop future collection/use and clear derived signals where policy requires. Do not promise immediate deletion from backups unless the retention system supports it.

## 8. Search history, events and retention

Define an event taxonomy before collecting data:
- search submitted (query handling minimized);
- filter selected;
- result opened;
- follow/unfollow;
- save/unsave;
- not interested/mute;
- report;
- recommendation impression/click;
- personalization toggle/reset.

Requirements:
- avoid storing raw sensitive queries where not necessary;
- never log passwords, OTPs, tokens, private messages or contact books;
- redact identifiers from analytics;
- aggregate with minimum cohort thresholds;
- document purpose, access, retention and deletion;
- separate security/abuse telemetry from personalization data;
- do not reuse support/moderation evidence as recommendation training data;
- provide export/deletion handling consistent with the privacy contract.

## 9. Search infrastructure and index lifecycle

Proposed logical components:
- canonical domain databases remain the source of truth;
- an asynchronous indexer consumes authorized, versioned domain events;
- search index contains only minimum searchable fields and access metadata;
- query service applies current authorization filters;
- cache keys include viewer/account context and policy version;
- invalidation events handle block, privacy change, deletion, moderation and membership changes;
- periodic reconciliation detects stale/missing index documents.

Index is derived data, never canonical ownership. Search outages must not compromise authorization: fail closed for restricted objects. Public results may degrade to a limited safe fallback, clearly marked as stale where applicable.

Do not introduce a new search vendor, vector database or embedding pipeline before cost, data residency, deletion, access control, safety and operational ownership are approved.

## 10. Proposed conceptual data model

Potential entities (names illustrative, not schema instructions):
- `search_documents`: entity kind, entity ID, public searchable fields, source version, visibility class, language, index timestamp.
- `search_index_outbox`: domain event ID, aggregate ID/version, event type, retry state, created/processed timestamps.
- `search_preferences`: account ID, personalization enabled, feed mode, coarse region preference, updated version.
- `discoverability_preferences`: account ID, public profile discoverability, phone lookup consent, consent version/time.
- `follow_edges`: follower ID, target type/ID, state, created timestamp, uniqueness and block constraints.
- `muted_entities`: account ID, entity type/ID, reason and timestamp.
- `topic_preferences`: account ID, topic ID, explicit selection state.
- `recommendation_feedback`: account ID, recommendation ID, feedback type, expiry/retention.
- `recommendation_impressions`: pseudonymous event, candidate ID, surface, timestamp, privacy threshold.
- `search_audit_events`: minimized security event data for abuse investigation.

All proposed account references must resolve to the selected canonical identity authority. Do not create a second independent follow graph or account identity in Supabase/PHP without an explicit ownership decision.

## 11. Proposed API domains (not existing endpoint claims)

Candidate routes, subject to WP-00/WP-01 identity and ownership gates:
- `GET /v1/search` — query, typed filters, cursor and explicit sort.
- `GET /v1/search/suggestions` — safe public suggestions only.
- `GET /v1/discovery/people` — discoverable profiles only.
- `GET /v1/discovery/groups`
- `GET /v1/discovery/topics`
- `GET /v1/feed` — explicit feed mode and cursor.
- `GET /v1/recommendations/{surface}` — optional, authorized candidates and reason codes.
- `GET/PATCH /v1/me/discovery-preferences`
- `GET/PUT/DELETE /v1/me/follows/{targetType}/{targetId}`
- `PUT/DELETE /v1/me/mutes/{entityType}/{entityId}`
- `POST /v1/recommendations/feedback`
- `DELETE /v1/me/search-history`
- `POST /v1/me/recommendations/reset`
- `POST /v1/me/phone-discoverability-consent` — separate explicit consent if legally and product-approved.

Every route requires request/response schema, canonical identity, object-level authorization, privacy filtering, block enforcement, rate limiting, cursor semantics, idempotency where applicable, audit and retention rules.

## 12. API and event safety requirements

- Use opaque IDs; never accept arbitrary SQL/order/filter fragments.
- Validate query length, Unicode normalization and allowed filter values.
- Bound result counts, cursor size and query complexity.
- Rate-limit by account, IP/risk signal and sensitive query pattern without creating a privacy-invasive tracking system.
- Defend against enumeration, scraping, spam, injection, cache poisoning and ranking manipulation.
- Cache public results separately from viewer-specific results.
- Never share personalized cache entries across accounts.
- Ensure block/privacy changes invalidate cached and indexed data.
- Search indexer must process events idempotently and reject stale aggregate versions.
- Do not trust client impression/click counters for billing or ranking.
- Do not expose hidden-result counts or exact-match existence.

## 13. UX, accessibility and navigation constraints

- Keep the existing approved navigation architecture, including Messaging and YOU & ME.
- Search entry may be surfaced within approved discovery/search destinations without creating an unapproved top-level menu.
- Maintain red/white/gold visual identity and readable contrast over backgrounds.
- Support Persian RTL, mixed-script results, dynamic type, TalkBack, keyboard focus and reduced motion.
- Use clear domain labels, filter chips and sort state.
- Distinguish sponsored content visually and textually.
- Provide loading, empty, offline, stale, permission, error and success states.
- Preserve query and selected filters when returning from a result where safe.
- Do not auto-follow, auto-join, auto-message or auto-purchase from recommendation cards.
- Provide accessible explanations and a direct way to hide/report a result.

## 14. Abuse, safety and quality controls

- Detect coordinated follows, fake profiles, bot search scraping and artificial engagement.
- Apply per-domain rate limits and progressive friction for suspicious behavior.
- Prevent search suggestions from becoming harassment or doxxing tools.
- Respect blocks across search, suggestions, feeds, group discovery and marketplace enquiry.
- Provide reporting for misleading, unsafe, prohibited or impersonating results.
- Moderation state must be authoritative and propagate to indexes/caches.
- New accounts and low-trust sources may receive conservative distribution until quality/safety signals are established; avoid opaque permanent suppression.
- Do not permit recommendations for age-restricted products/services to ineligible users.
- Keep safety decisions independent from paid placement.

## 15. Observability and operational ownership

Monitor aggregate, privacy-minimized metrics:
- query latency/error and timeout rates;
- index lag and event retry/dead-letter counts;
- stale/deleted document detection;
- authorization-filter failures;
- rate-limit and enumeration alerts;
- search quality evaluation by query class;
- recommendation hide/report rates;
- sponsored-label and billing reconciliation integrity;
- cost per query and index storage growth.

Define on-call owner, incident severity, index rebuild procedure, rollback to previous index version, retention/deletion propagation and vendor escalation before production.

## 16. Delivery sequence and dependencies

| Order | Work package | Dependency |
|---|---|---|
| DISC-0 | Confirm scope, domain taxonomy and UX entry points | Product owner approval |
| DISC-1 | Canonical identity, privacy and discoverability authority | WP-00/WP-01 |
| DISC-2 | Block graph and visibility authorization contract | WP-03/security |
| DISC-3 | Domain ownership and versioned event contracts | WP-13 |
| DISC-4 | Typed public search for one approved domain | DISC-1–3 |
| DISC-5 | Persian normalization, filters and cursor pagination | Search contract |
| DISC-6 | Groups/pages and marketplace index adapters | WP-04/WP-17 |
| DISC-7 | Following feed and explicit topic preferences | Follow graph ownership |
| DISC-8 | Optional recommendation service and controls | Privacy review + evaluation |
| DISC-9 | Abuse protection, observability and index recovery | Infrastructure readiness |
| DISC-10 | Accessibility, quality evaluation and staged rollout | Release evidence gates |

Start with deterministic, typed search over explicitly public/authorized data. Add personalization only after privacy controls, user settings, safety filtering and measurable quality evaluation are ready.

## 17. Future verification matrix

No tests are run in this WP. After separate authorization, verify:
- private profiles never appear to unauthorized viewers;
- phone/email and registration existence cannot be enumerated;
- blocks suppress results, suggestions, feed and enquiry handoff in both directions;
- private groups and member-only content never leak through counts/snippets;
- deleted/expired/removed content is invalidated within the documented bound;
- Persian character normalization works without altering display names;
- pagination is stable, bounded and duplicate-free;
- account-specific caches never cross-contaminate;
- stale index events cannot overwrite newer versions;
- user can pause/reset personalization and clear eligible search history;
- no sensitive attributes or private messages feed recommendation ranking;
- sponsored results are always labelled and do not bypass moderation;
- age/jurisdiction filters apply before candidate ranking;
- offline and empty states do not fabricate live results;
- search abuse protections resist scraping and enumeration;
- observability avoids raw sensitive queries and credentials.

No acceptance criterion is marked passed.

## 18. Stop/go gates

- **S0:** approved product taxonomy and navigation entry points.
- **S1:** canonical account identity and domain ownership.
- **S2:** discoverability, privacy, block and audience rules.
- **S3:** data minimization, consent, retention and deletion review.
- **S4:** typed search and event/index ownership approved.
- **S5:** Persian/multilingual search quality and accessibility criteria.
- **S6:** recommendation controls, explainability and safety evaluation.
- **S7:** age/jurisdiction restrictions and prohibited-content enforcement.
- **S8:** operational monitoring, recovery, cost and vendor review.
- **S9:** independent test/runtime work explicitly authorized.
- **S10:** staged release evidence and rollback approval.

Any unchecked gate means design-only. Do not enable personalized feed, contact discovery, semantic search or third-party search infrastructure by implication.

## 19. Related contracts

- `docs/SEARCH_DISCOVERY_FOLLOW_GRAPH_AND_PERSONALIZED_FEED_CONTRACT.md`
- `docs/WP03_PROFILE_PRIVACY_DISCOVERY_AND_YOU_AND_ME_DELIVERY_SEQUENCE.md`
- `docs/WP13_MODULE_CONTRACTS_AND_CROSS_FEATURE_INTERFACES.md`
- `docs/WP17_MARKETPLACE_LISTINGS_SELLER_OPERATIONS_AND_TRANSACTION_SAFETY.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/WP16_NOTIFICATIONS_REALTIME_DEVICE_AND_CALL_ARCHITECTURE.md`

## 20. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, Auth, RLS, Storage, search vendor, index, embedding/vector service, analytics pipeline, contact data, profile, follow graph, search history, recommendation signal, workflow or production setting was modified. No user data or address book was read. No third-party service was configured. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
