# Supabase Content and Storage RLS Review
Date: 2026-12-26
Project: Gapino (`jibcjtvvzkixdcxzpzkm`, eu-west-1, PostgreSQL 17.12)
Branch for this review record: `design/no-ci-completion`

## Scope and method
Read-only catalog review of RLS policies, table grants, columns/defaults, constraints, triggers, selected helper-function definitions, and Storage bucket metadata for:
- `pages`, `page_members`, `posts`, `stories`, `post_likes`, `channel_posts`, `reports`, `blocks`, `follows`, `profiles`
- `storage.objects` and buckets `avatars`, `post-media`, `story-media`, `chat-attachments`

No application data was used to infer user behavior; previous database inventory reported these public tables empty. Findings are static and catalog-based, not penetration tests or runtime authorization tests.

## Executive summary
1. All four inspected Storage buckets are private. This is a positive baseline; do not make them public to fix media delivery.
2. Storage object SELECT policies for post media, story media, and avatars currently restrict reads to the uploader's own first folder. This prevents ordinary readers from retrieving other users' otherwise-visible feed/story media unless the application has a separate privileged delivery path. A secure relation-aware authorization design is needed.
3. Chat attachment reads are scoped to conversation membership; uploads also bind the second folder segment to the current user. This is a sound direction, subject to consistent object path construction and membership helper correctness.
4. Content visibility policies for posts and stories check accepted follows, but do not explicitly consult the `blocks` table. The `set_follow_status()` trigger also sets accepted/pending from profile visibility without checking blocks. Define and enforce a consistent block rule across follow, profile, page, channel, post, story, and media access.
5. `reports` has reporter-only SELECT and reporter-bound INSERT. No moderation-role SELECT policy or moderation RPC was found in this policy/trigger inventory. The INSERT policy checks only `reporter_id = auth.uid()`; `status` has a default of pending but the policy does not force pending on insert. A client can potentially submit another allowed status value at insert time. Server-control report status and provide a narrowly authorized moderation path.
6. `post_likes` policies use an EXISTS reference to `posts`, but the policy text does not itself spell out the visibility predicate. Its safety depends on RLS behavior of the referenced posts relation; keep this dependency explicit and verify in integration tests.
7. Authenticated and anon have broad table privileges on `storage.objects` (including INSERT/UPDATE/DELETE/SELECT) in the catalog, while the inspected policies target authenticated only. RLS still applies, but anon grants are unnecessary exposure and should be included in a least-privilege review. Do not revoke in this review.
8. Several exposed public tables show table-level TRUNCATE/REFERENCES/TRIGGER grants to anon/authenticated. RLS does not protect TRUNCATE. This aligns with the separate database-wide privilege audit and requires an approved grant/default-privilege remediation plan.

## Policy observations

### Pages and page membership
- `pages_select_visible`: owner, public page, or `private.is_page_member(id)`.
- Insert/update/delete are owner-bound.
- `page_members` SELECT is self or page manager; INSERT is manager-only; UPDATE is manager-only in both USING and WITH CHECK; DELETE permits self-leave or manager.
- Page member role constraint allows `admin` and `editor`. `can_manage_page` treats owner and admin as managers.
- No explicit block check appears in these page/page-members policy predicates or the reviewed `is_page_member` / `can_manage_page` helpers.
- Review expected behavior for blocked owner/member pairs and page discovery, then encode it consistently.

### Posts and likes
- Personal public posts require both post visibility public and author profile visibility public.
- Personal follower posts require an accepted follow row.
- Author can see own posts.
- Page posts are visible when the page is public and the post is public, or when `private.is_page_member(page_id)` returns true. Confirm whether all page members should see every post regardless of the post's own visibility value; if not, narrow this branch.
- Insert binds author_id to auth.uid and requires page membership when page_id is set.
- Update binds author_id in USING and WITH CHECK; delete permits author or page manager.
- None of the reviewed post policy predicates explicitly checks blocks.
- `post_likes` INSERT binds user_id to auth.uid and checks an associated post exists; SELECT similarly checks an associated post exists. Keep visibility authorization tied to the referenced post and test that a user cannot enumerate likes for an invisible post.

### Stories
- Story SELECT requires non-expired story and then author, public story plus public profile, or accepted follower for follower visibility.
- Story INSERT binds author to auth.uid and limits expiry to at most seven days; a table constraint also bounds expiry relative to created_at.
- DELETE is author-only. No UPDATE policy appeared in the inspected result.
- Follower visibility does not explicitly check blocks. Private visibility is effectively author-only in the inspected policy.
- Confirm whether story audience semantics should inherit page/profile blocks and whether story viewers are ever tracked elsewhere.

### Channels
- `channel_posts_select` permits public-channel posts or active channel members.
- Insert requires author_id = auth.uid and channel manager; update/delete permit author or manager as defined in policies.
- No explicit block predicate appears in channel-post policies. Cross-check the channel membership helper and channel visibility model.
- The reviewed `is_channel_member` and `can_manage_channel` helpers use schema-qualified `(select auth.uid())` and restricted `search_path`; that is positive for the specific helpers inspected here.

### Blocks and follows
- Block rows are visible to either participant; insert/delete are blocker-bound; self-block is prevented by constraint.
- The `set_follow_status()` BEFORE INSERT trigger sets status based on target profile visibility (public => accepted, private => pending), but does not inspect `blocks`.
- Follow status policy/trigger behavior should be extended in a designed way so a block prevents new accepted follows and does not leave an existing accepted follow usable for feed/story authorization.
- Block semantics should be explicit about one-way vs mutual restriction and what happens to existing follows/memberships/conversations.

### Reports and moderation
- `reports_select_own` exposes only rows where reporter_id = auth.uid().
- `reports_insert_own` checks only reporter_id = auth.uid().
- No UPDATE/DELETE policy appeared in the inspected policy list, and no report trigger appeared in the inspected trigger list.
- `status` defaults to `pending`, but the INSERT policy does not enforce that value. Since the CHECK constraint accepts pending/reviewing/resolved/rejected, a client may attempt to insert a report already marked reviewed/resolved/rejected.
- `target_type` is constrained to user/post/story/message/group/channel, but `target_id` is nullable and has no polymorphic foreign-key enforcement in the inspected constraints. Validate target existence/type in a trusted server-side operation or carefully designed trigger/RPC.
- No moderation-role SELECT policy or controlled moderation RPC was surfaced. Keep reporter identity and report details private from other ordinary users while providing a narrowly scoped moderation workflow with auditability.
- Consider rate limits, duplicate-report handling, and evidence retention as application/backend controls; not verified in this database-only review.

## Storage review
All inspected buckets are `public = false`:
| Bucket | Public | Size limit | Allowed MIME types |
|---|---:|---:|---|
| avatars | false | 5 MiB | image/jpeg, image/png, image/webp |
| post-media | false | 15 MiB | image/jpeg, image/png, image/webp, video/mp4 |
| story-media | false | 15 MiB | image/jpeg, image/png, image/webp, video/mp4 |
| chat-attachments | false | 20 MiB | image/jpeg, image/png, image/webp, video/mp4, application/pdf |

### Object policies observed
- Avatars: SELECT/DELETE/INSERT limited to first folder segment = auth.uid().
- Post media: SELECT/DELETE/INSERT limited to first folder segment = auth.uid().
- Story media: SELECT/DELETE/INSERT limited to first folder segment = auth.uid().
- Chat attachments: SELECT requires conversation membership based on first folder segment; INSERT also requires second folder segment = auth.uid(); DELETE requires second folder segment = auth.uid() and conversation membership.
- No UPDATE policy was surfaced for these named object policies. Storage upsert/replace behavior therefore needs explicit review before the client relies on upsert.
- Private buckets mean ordinary public object URLs are not the intended delivery path. Use short-lived signed URLs only after server-side/application authorization has established access to the referenced post/story/avatar/conversation. Do not issue signed URLs solely because a client supplied a storage path.
- Design a consistent object key contract and ensure the referenced row's media_path maps to the expected bucket and owner/content identity. Never trust an arbitrary bucket/path from a client.
- The current own-folder-only post/story read rules are likely incompatible with sharing media from visible posts/stories authored by other users. A future policy/RPC should check the corresponding content row and its full audience rules (including blocks), not simply allow all authenticated users to read the bucket.
- Anon has table-level SELECT/INSERT/UPDATE/DELETE privileges on storage.objects in the observed role grants, but the listed object policies target authenticated. RLS remains an additional gate; remove unnecessary anon grants only through a separately approved least-privilege change.

## Priority remediation items to add to the central bundle
| ID | Priority | Action | Status |
|---|---|---|---|
| CONTENT-01 | P0 | Add block-aware access rules consistently to follow creation/status and post/story/page/channel visibility paths. | OPEN — design and migration required |
| CONTENT-02 | P0 | Prevent client-controlled report status on INSERT; force pending in trusted code and define an audited moderator-only review path. | OPEN — design and migration required |
| CONTENT-03 | P0 | Validate report target_type/target_id consistency and existence using trusted server-side logic. | OPEN — design required |
| MEDIA-01 | P0 | Design relation-aware read authorization for post/story media and avatar visibility; retain private buckets. | OPEN — design and migration required |
| MEDIA-02 | P1 | Formalize object key contract and signed-URL issuance after content-level authorization; use short TTLs and avoid arbitrary client paths. | OPEN — client/backend integration review |
| MEDIA-03 | P1 | Confirm upload replacement/upsert needs and whether narrowly scoped UPDATE policies are required. | OPEN — client behavior not verified |
| ACCESS-01 | P1 | Remove unnecessary anon Storage table privileges and broad public-table TRUNCATE/REFERENCES/TRIGGER grants through approved least-privilege plan. | OPEN — approval required |
| ACCESS-02 | P1 | Confirm page-member visibility semantics for posts whose own visibility is private/followers. | OPEN — product rule required |
| ACCESS-03 | P1 | Verify post_likes access cannot reveal activity for a post the caller cannot view. | OPEN — integration test required |

## Limits and non-actions
- Database tables were previously observed empty; no user-specific row behavior was inferred.
- This was a read-only catalog inspection. No INSERT/UPDATE/DELETE/DDL, migrations, grants/revokes, policies, triggers, functions, or bucket settings were changed.
- No app execution, tests, Flutter analysis, build, APK generation, or GitHub Actions workflow was run.
- Signed URL issuance, actual Storage API behavior, moderator identity/role model, and runtime RLS outcomes were not exercised.
- No security claim should be interpreted as a penetration-test result.

## Next steps
1. Decide intended semantics for blocks (one-way/mutual; effects on follows, pages, channels, messages, and content).
2. Define moderator authorization model before adding any report visibility or status-changing capability.
3. Specify content-row-to-storage-object path contract and signed URL authorization flow.
4. Prepare migration proposals and rollback plan for review; do not apply to production until explicit approval.
5. Add integration tests for public/private/follower/block combinations and storage access once the owner lifts the current test/build hold.
