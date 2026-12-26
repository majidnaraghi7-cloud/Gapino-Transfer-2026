# Gapino — WP-29 Profile, YOU & ME, Social Graph and Feed API Contract

## 1. Boundary

This target contract extends WP-03, WP-18, WP-22 and WP-27. Preserve the existing YOU & ME and Messaging placements. Current profile, follows, stories and sample discovery behavior are local/sample foundations; no complete server-backed social graph or feed is established. Design-only.

## 2. Data ownership and DTO separation

Separate private account data from public profile:
- Private account: authentication subject, phone, recovery/security settings and private contact data.
- Public profile: stable profile ID, chosen handle, display name, avatar reference, biography, visibility and discoverability settings.
- Social edges: follow request/follow/block/mute states with actor, target, timestamps and lifecycle.
- Content: posts/stories with audience, publication/expiry and moderation state.

Public profile DTO must never include phone, recovery data, private email, internal risk flags or staff notes. Client-supplied owner ID is not authorization.

## 3. Proposed API domains

All are proposals subject to source/schema and owner review:
- `GET /v1/profiles/{handle}`
- `PATCH /v1/me/profile`
- `GET /v1/me/privacy` and `PATCH /v1/me/privacy`
- `GET /v1/users/search?q=...`
- `POST /v1/users/{id}/follow`, `DELETE /v1/users/{id}/follow`
- `POST /v1/users/{id}/block`, `DELETE /v1/users/{id}/block`
- `GET /v1/me/following`, `GET /v1/me/followers`
- Future feed/story endpoints only after content model, audience policy and moderation are approved.

Every route uses WP-27 envelope, pagination and server-side authorization.

## 4. Privacy and discoverability

Phone discovery is opt-in and must not reveal account existence to arbitrary callers. Contacts access remains off until explicit platform permission and separate in-app consent. Do not upload address books by default. Handle search must apply discoverability and privacy filters before ranking. Private profiles expose only approved fields and approved content.

## 5. Social graph semantics

Follow and friendship are distinct. A follow request may be pending for private profiles. Block takes precedence over follow, search, recommendations, feed, messaging invitations and profile interactions. Unblocking does not automatically recreate prior follows. Mute affects presentation, not authorization. All state transitions must be idempotent and auditable where abuse or safety policy requires.

## 6. Feed and story rules

Feed is generated only from authorized content. Candidate ranking occurs after visibility, block, membership, age/safety and moderation filters. Provide chronological baseline before personalized ranking. Stories require audience, expiry, view semantics, report/takedown and retention policy. A local sample story is never labelled as server-published.

## 7. YOU & ME UI integration

Keep YOU & ME at its current approved navigation location. Introduce repositories/controllers behind existing screens; do not replace the section with a new navigation destination. Show loading, empty, offline, stale, permission-denied and server-error states distinctly. Local cached content must show freshness and ownership boundaries.

## 8. File-level implementation order

After explicit approval:
1. Re-fetch `lib/features/you_and_me_page.dart`, `lib/main.dart`, `lib/api_service.dart` and backend route/schema.
2. Finalize public/private DTOs and privacy predicates.
3. Implement server profile and privacy endpoints.
4. Implement follow/block graph and idempotency.
5. Implement discovery with consent and privacy-first filtering.
6. Add feed/stories only after moderation and retention dependencies.
7. Integrate YOU & ME without changing approved navigation.

## 9. Acceptance evidence — future only

Test private-field non-disclosure, phone lookup opt-in, contact consent, block precedence across every surface, private-profile requests, idempotent follow transitions, pagination, account switch/cache isolation, story audience/expiry and report/takedown. No test is run here.

## 10. Stop/go

Stop if profile owner, phone discoverability policy, legal basis, moderation operations or canonical social graph store is unresolved. No contact sync or personalized ranking until explicit privacy controls and evidence exist.

## 11. Explicit non-actions

No source, user profile, contacts, social graph, stories, database, provider, test, build, runtime or deployment changed.