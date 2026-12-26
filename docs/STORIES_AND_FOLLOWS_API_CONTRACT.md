# Gapino stories and follows: production API contract

Status: design-only. This document does not add endpoints, alter source behavior, create migrations, or enable production features. Database changes remain locked pending explicit approval.

## Current behavior (must be described honestly)

- The YOU & ME screen reads and writes follows in device-local SharedPreferences.
- Text stories are device-local, limited to 30 entries, and are not published to other accounts.
- Profile display name and bio are loaded/saved through the authenticated profile API.
- The existing people list contains presentation/sample entries; it is not a verified server directory.
- Local follow state must never be used to imply a real social relationship or audience permission.

## Shared API conventions

All routes below are proposed, not implemented.

- Require a validated authenticated session and bind every operation to the authenticated user ID.
- Validate UUIDs, lengths, enum values, pagination cursors, and ownership on the server.
- Return stable IDs and server timestamps; clients must not supply owner IDs or moderation state.
- Enforce authorization on every read and write. Hiding a button in the client is not access control.
- Use idempotency keys for create operations where client retries may occur.
- Return structured, non-sensitive errors. Do not reveal private story existence or hidden profile state.
- Use cursor pagination with a stable (created_at, id) ordering.
- Never trust client-supplied follower counts, view counts, author IDs, or story expiry.

## Follow graph

### Suggested routes

- GET /v1/users/{user_id}/follow-status — return whether the authenticated account follows the target and whether the target requires approval.
- POST /v1/users/{user_id}/follow — create a follow request or follow edge, according to target privacy.
- DELETE /v1/users/{user_id}/follow — remove the authenticated account's follow edge or pending request.
- GET /v1/me/following?limit=&cursor= — list accounts followed by the authenticated user.
- GET /v1/me/followers?limit=&cursor= — list followers visible under privacy rules.
- GET /v1/me/follow-requests?limit=&cursor= — list pending requests for a private account.
- POST /v1/me/follow-requests/{request_id}/accept and /reject — owner-only moderation of pending requests.

### Authorization rules

- A user cannot follow themselves.
- A public profile can accept a follow immediately; a private profile creates a pending request.
- Repeated follow requests must be idempotent and must not create duplicate edges.
- A user can unfollow or cancel their own pending request only.
- Only the target account can accept or reject its pending requests.
- Personal block relationships override follow state in both directions.
- Suspended accounts cannot create or manipulate follow relationships.
- Counts and lists are derived from authorized server records, not local preferences.
- Server-side rate limits prevent automated follow/unfollow churn.

### Client behavior

- Use optimistic UI only with rollback on server failure.
- Distinguish following, requested, not_following, and unavailable; do not collapse private/pending states into a false success.
- Clear account-scoped follow cache on logout/account switch.
- Keep local legacy follows visibly labeled as local and do not silently upload handles from sample/demo lists.

## Stories

### Suggested routes

- POST /v1/stories — create a text or media story owned by the authenticated user.
- GET /v1/stories/feed?limit=&cursor= — return stories visible to the authenticated user.
- GET /v1/me/stories?limit=&cursor= — list the authenticated user's stories, including moderation/expiry state appropriate to the owner.
- DELETE /v1/stories/{story_id} — owner deletion, with moderation/admin exceptions audited separately.
- POST /v1/stories/{story_id}/views — record a view only under a documented privacy policy; deduplicate per viewer/story.
- Optional reactions/replies must be designed separately with block, abuse, and retention rules.

### Story data contract

A story record should eventually include:
- opaque story ID and owner ID;
- text or private media reference (never an arbitrary public URL);
- audience enum: public, followers, or private;
- created timestamp and server-controlled expiry timestamp;
- moderation state and deletion state;
- optional content-warning / audience safety metadata where needed.

The server chooses and enforces expiry. Clients may display a countdown but cannot extend story lifetime. Expired or deleted stories must not be returned in ordinary feeds. Private media requires authenticated, short-lived access URLs and storage authorization.

### Feed authorization

A story is visible only if:
- the story is active, not expired, and not removed by moderation;
- the viewer is allowed by the selected audience;
- neither account blocks the other;
- account and safety restrictions allow the interaction.

For followers, the server must verify an active follow edge; pending requests do not grant access. For private, only the owner may read it. The client must not download or cache media before authorization.

### Client behavior

- Mark local draft, upload-pending, published, failed, expired, and deleted states distinctly.
- A locally saved draft is not a published story.
- Retry uploads safely with idempotency and bounded retry/backoff.
- Never show a local story in another account's feed.
- Clear private cached story media on logout/account switch and honor deletion/expiry.
- Provide report and block actions on eligible stories, with server authorization.

## Privacy, abuse, and retention

- Explicit profile visibility and follow approval settings.
- Block enforcement on follow, feed, story detail, view, reaction, and messaging routes.
- Report flows for stories and accounts with evidence retention limited by a documented policy.
- Rate limits for follows, follow requests, story creation, views, and reactions.
- Text length and media type/size limits; malware/content scanning for uploads.
- No sensitive story content in analytics, crash logs, or ordinary application logs.
- Clear user controls for story deletion, audience, and account privacy.
- Moderation audit trail with least-privilege access.

## Migration and rollout gates

1. Approve schema design and data-retention policy.
2. Review migrations and rollback plan; no migration is authorized by this document.
3. Implement server authorization and API contract tests in a separately approved test phase.
4. Add account-scoped API methods and typed client models.
5. Replace sample people with a verified, privacy-filtered server directory.
6. Add remote follow state and pending-request UI; retain local legacy data only as clearly labeled, non-authoritative cache until a safe migration plan exists.
7. Add story create/feed/delete, then private media lifecycle.
8. Add reporting, blocking, moderation, rate limits, and operational monitoring.
9. Enable for a limited cohort only after deployment, security, privacy, and release checks are approved.

## Acceptance criteria

- [ ] All listed routes have a reviewed OpenAPI contract and authorization matrix.
- [ ] Follow uniqueness, self-follow prevention, private-profile approval, and block precedence are enforced server-side.
- [ ] No client-controlled ownership, follower counts, audience authorization, or expiry.
- [ ] Story feed filters visibility, expiry, moderation, and blocks before returning records.
- [ ] Media is private by default and served through authorized short-lived access.
- [ ] Pagination is stable and bounded.
- [ ] Client handles offline, retry, duplicate submission, account switching, and logout safely.
- [ ] Legacy local stories/follows are labeled accurately and never presented as server-published.
- [ ] Moderation, reporting, retention, and abuse controls are operational before public launch.
- [ ] Tests and production rollout occur only after the separate user authorization to lift the current freeze.

## Current release blockers

Stories, follows, private media, and the global people directory are not production social features yet. Existing local entries must not be represented as remote posts or relationships. This contract is a planning artifact only.
