# Feed, media, comments and reactions security contract

**Status: branch capability audit and security contract only. No feed client feature, comment/reaction schema, SQL policy, live data or Storage configuration was changed.**

## 1. Repository evidence and scope

- The current `lib/services` snapshot contains no dedicated feed/post, story, comment or reaction service.
- Repository code searches for `from('posts')`, `from('stories')`, `from('comments')`, `from('reactions')`, `post_comments`, `story_views` and `post_likes` returned no matches.
- The current Supabase media service implements avatar and chat-image upload/URL flows; it does not evidence feed media upload, story publishing, comments or reactions.
- Existing branch-only media cleanup/reference-guard proposal maps `post-media` to `posts` and `channel_posts`, and `story-media` to `stories`. It includes proposed INSERT/UPDATE media-path guards for those parent records and proposed media visibility helpers. It contains no comment or reaction policy/schema.
- Prior read-only infrastructure notes record all four Storage buckets as private at audit time, and identify a live helper gap: `can_view_post_media` only recognized `posts`, not `channel_posts`. The branch proposal attempts to extend that helper. This historical snapshot is not a current guarantee.
- The branch lacks the complete deployed Supabase migration history. The proposal is not applied and must not be treated as proof of live RLS.

## 2. Content visibility model

Define one canonical server-side visibility predicate for every content read and dependent resource:
- public content: readable by signed-in users only if the product explicitly allows it; anonymous access must be an explicit decision;
- followers-only content: requires an accepted follow relationship and no blocking relationship;
- private content: author and explicitly authorized audience only;
- page/channel content: requires public visibility or an active membership/role with the correct access;
- deleted, removed, expired, archived or moderation-held content: hidden according to a documented state model;
- blocked pairs: do not leak private content, comments, reactions, previews or media through alternate lookup paths.

A client-side visibility filter is only a presentation optimization. RLS and Storage authorization must enforce the same rule for direct table queries, RPCs, signed URL creation and Realtime.

## 3. Posts and channel posts

- Derive author identity from `auth.uid()`; never trust client author IDs or moderation flags.
- Validate parent/page/channel membership and posting role inside the same transaction as the insert.
- Restrict updates/deletes to the author or authorized moderators; preserve immutable author and creation metadata.
- Enforce content length, allowed media types, attachment count and rate limits server-side.
- Do not let a post switch its parent or visibility to bypass the destination's access policy.
- Treat post media as a dependent resource: read authorization must resolve the exact parent post and current visibility state.
- Moderation hide/remove/restore operations must be role-gated and append an immutable audit event.

## 4. Stories and expiry

- Enforce author identity, audience, allowed expiry window and media ownership in server policies.
- Expired stories must be excluded from reads, views, replies, previews and Realtime; cleanup of the underlying object is a separate lifecycle process.
- Story audience must not be widened by editing a row or replaying a stale request.
- Story views must be deduplicated per viewer/story according to product rules and must not reveal private viewer lists to unauthorized users.
- If story replies create messages, enforce both story audience and messaging/block rules transactionally.

## 5. Comments and replies

Before adding comment support, reconcile the actual schema and define parent relationships for post, channel post and story comments. Enforce:
- author identity from `auth.uid()`;
- read access no broader than the parent content;
- insert access only while the parent is visible, active and comment-enabled;
- edit/delete by author within policy or authorized moderator;
- bounded length, nesting depth, attachment policy and rate limits;
- parent deletion/removal behavior and soft-delete/audit semantics;
- block rules for author/recipient interactions;
- no client-set moderation status, pinned status, verified badge or timestamps.

A comment row must not remain publicly readable if its parent becomes private, blocked, deleted or moderation-held.

## 6. Reactions, likes and counters

- Enforce a unique key for (actor, target, reaction type) or the exact product-approved equivalent.
- Actor identity is always derived from `auth.uid()`.
- A reaction is allowed only if the actor can currently view the parent content.
- Add/remove operations must be idempotent and safe under concurrent requests.
- Counts must be derived or transactionally maintained; never trust a client-supplied count.
- Restrict reaction-type enumeration and prevent arbitrary target types/IDs.
- Reaction lists and actor identities must follow parent visibility and privacy settings.
- If reactions are disabled/locked by moderation or content state, reject writes server-side.

## 7. Media and Storage alignment

- Keep `avatars`, `chat-attachments`, `post-media` and `story-media` private.
- Signed URL issuance must rely on Storage SELECT policy and the same canonical parent visibility check; a guessed object path must not be enough.
- The post-media visibility helper must cover both regular posts and channel posts with their exact audience and membership rules.
- Story media must be visible only while the story is active and only to its authorized audience.
- Validate object ownership, generated path format, MIME signature, size, parent relationship and tombstone state before attaching media.
- Reconcile cleanup tombstones and parent-reference guards so an object cannot be deleted while referenced or reattached after a permanent cleanup claim.
- Never expose service-role credentials in clients or use public bucket URLs for private content.

## 8. Realtime, notifications and cache invalidation

- Realtime publication and server-side filters must enforce the same audience as table reads.
- Remove/ban/block/privacy changes must invalidate subscriptions and cached content immediately.
- Notifications and push payloads should contain minimal preview data; opening the target must re-check current access.
- On account switch/sign-out, clear feed, story, comment, reaction and media URL state before rendering the next account.
- Signed URLs should be short-lived and not persisted as durable content identifiers.

## 9. Required schema evidence before implementation

Recover and review the complete deployed migration history and current definitions for posts, channel_posts, stories, comments/replies, reactions/likes, follows, blocks, page/channel membership, reports, moderation cases, Storage policies and Realtime publication. Confirm all constraints, indexes, triggers, RPCs, grants and legacy PHP endpoints. Decide audience semantics, deletion model, comment nesting, reaction catalog, story expiry/view rules and moderation behavior. Only then author migration proposals and client services.

## 10. Acceptance scenarios (not run)

- A non-follower cannot read followers-only post content, comments, reactions or media by changing IDs or calling Storage directly.
- A blocked pair cannot bypass the block through post previews, comment threads, reactions, story views or signed URLs.
- A private channel post and its media are inaccessible to non-members through REST, Realtime and Storage.
- A channel subscriber without publishing rights cannot create a post through a modified client.
- Expired or removed stories are hidden from every read and Realtime path, including their media and replies.
- A comment cannot be inserted after its parent is removed or comments are disabled.
- A comment becomes inaccessible when its parent becomes inaccessible.
- Concurrent duplicate reactions create only the product-approved single state and do not inflate counts.
- A user cannot forge author IDs, counts, moderation state, timestamps or audience.
- A stale signed URL cannot be newly issued after access revocation; short TTL limits residual exposure of already-issued URLs.
- Account switching clears all prior account feed and media state.
- Cleanup cannot remove an object referenced by a live post/story and cannot allow a tombstoned path to be reused.

## 11. Explicit non-claims

No current live policies, grants, RPCs, Realtime configuration or media objects were queried in this pass. Existing branch SQL is an unapplied proposal and not a complete feed security migration. No comments/reactions implementation is evidenced. This document is a design contract, not proof of enforcement. No tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.
