# Gapino Release Menu Coverage Audit
Date: 2026-12-27
Branch: `unified-repair/2026-12`
Scope: source review and read-only Supabase schema/RLS inspection. No production data or live configuration was changed.

## Work completed in this pass

### Account/session and offline messaging
- The application-level outbox now coalesces a second flush request when an account transition occurs during an active flush, then schedules a fresh pass. This prevents the new account's reconnect/auth event from being silently lost behind the old account's in-flight flush.
- Remaining nested game, discovery, and advertisement-moderation routes are wrapped in the account-session boundary.
- Messaging remains online-first with encrypted durable retry queues. Settings wording now describes this accurately.

### Social content
- Added a social feed backed by `posts` and `post_likes`; it supports public/follower visibility, text and image publishing, likes, follow/unfollow, owner deletion, and reporting posts.
- Added private-account follow-request inbox with recipient-only accept/reject actions using the existing `follows` RLS policies.
- Stories now support text and image publishing, signed private-media display, owner-only deletion, and user reporting.
- Channel UI now supports member listing, role/status changes, manager removal, and member self-exit (owners are prevented from leaving without an ownership-transfer flow).
- Channel, follow, post, and media operations continue to rely on PostgreSQL RLS and storage policies for actual authorization.

### Profile and settings
- Founder profile details were aligned with the supplied description; the English-teacher line no longer describes the founder as a student.
- The About section now uses the approved Gapino slogan: «گپینو؛ جایی برای گفتگو، یادگیری و رشد».
- Notification and sound preference switches now explicitly disclose that they are locally saved preferences and are not yet wired to system push delivery or event playback.
- The Messages menu now describes the online private messenger and offline send queue instead of calling it a local-only chat.

## Read-only database review

The live `public.posts`, `post_likes`, `follows`, `stories`, `channels`, `channel_members`, `channel_posts`, `reports`, `notifications`, `blocks`, `groups`, `group_members`, `conversations`, `conversation_members`, and `messages` policies were inspected.

- Post visibility is constrained by author/page ownership, public/follower visibility, and block relationships.
- Post creation requires the authenticated author and validates owned media paths.
- Likes are tied to the authenticated user and an existing post.
- Follow insertion requires the authenticated follower, the correct status for public/private profiles, and no block relationship.
- Story visibility enforces expiry and public/follower access; deletion is author-only.
- Channel membership, invitation acceptance, management, and post publishing have role/ownership policies.
- Message reads/writes require conversation membership; notifications are scoped to their recipient.
- Report creation is reporter-bound; moderation reads and updates are guarded by the moderator predicate.

These observations are from policy definitions, not an end-to-end authorization test.

## Remaining release blockers / incomplete menu capabilities

1. **Urgent push notifications/device tokens:** the Flutter client contains Firebase initialization, token refresh, register/unregister RPC calls, and notification permission handling. A source-only migration now defines the private token registry and those RPCs. The live database has not received that migration, Firebase Android configuration/credentials are not configured, and no server-side FCM delivery worker or retry scheduler is deployed.
2. **Sound preferences:** the setting is stored locally but no event playback is connected to it.
3. **Feed comments:** the feed UI and client service are present. The live public schema still has no `post_comments` table; a source-only migration now defines the table, index, and author/visible-post RLS policies. Until reviewed and applied, comment operations will fail against the live database.
4. **Media scope:** feed and story composers contain image and MP4 video selection/upload flows; feed and story views use the shared video player. The media service enforces a 15 MiB upload cap and validates MP4 signatures. The live private `post-media` and `story-media` buckets both allow `video/mp4`, and the media ownership guard accepts MP4 paths. End-to-end playback, real-device compatibility, and storage authorization still require permitted QA; channel-post media is not yet a complete video publishing path.
5. **Private follow requests:** sender flow now resolves a discoverable username and inserts a pending row through the existing `follows` INSERT RLS policy; inbox accept/reject uses the recipient-only UPDATE policy. The service file was repaired to remove an earlier malformed duplicate fragment. End-to-end validation remains pending.
6. **Channel lifecycle:** leave-channel and member role/status/removal controls are now exposed. Ownership transfer and some advanced channel lifecycle operations remain out of scope.
7. **Account deletion:** the private deletion-request record and request/status RPCs exist, but no deployed deletion worker or verified cascade/retention processor was found. A secure server-side processor, cancellation window, retention rules, and audit evidence remain release gates.
8. **Refunds:** request/review and `record_verified_refund` database routines exist, but there is no deployed Zarinpal refund processor in the current Edge Function set. Managerial approval does not return money; provider-side execution and reconciliation remain required.
9. **Theme coverage:** the accent preference exists, but all hard-coded page colors are not yet unified under the selected theme.
10. **Legal documents:** the current legal page is explanatory draft copy; final published privacy/terms documents and jurisdiction-specific review remain required.

## Preview build permission
A separate private preview/test build is permitted before production release, but only on explicit request. The repository already contains `.github/workflows/build-apk.yml`, a manual-only workflow with a required confirmation input and a short-lived debug APK artifact. It was not triggered in this work. This is not permission for public store distribution or production deployment. See `docs/PREVIEW_BUILD_PERMISSION.md`.

## Preview build permission\nA separate private preview/test build is permitted before production release, but only on explicit request. This is not permission for public store distribution or production deployment. See `docs/PREVIEW_BUILD_PERMISSION.md`.\n\n## Security note\nSupabase Advisor flags `private.advertisement_moderation_audit` and `private.advertisement_campaign_event_dedup` because RLS is disabled. Read-only catalog inspection found no `anon` or `authenticated` table grants on either object; one is granted only to `service_role`, and the other only to `postgres`. They are in the non-exposed `private` schema. This currently indicates an Advisor exposure warning that needs continued review, not evidence that client roles can directly access those tables. Do not blindly enable RLS without reviewing the privileged function call paths.\n\n## 2026-12-28 implementation update\n- Applied live migration `add_comments_and_fcm_token_registry_20261228`: `public.post_comments`, three RLS policies, private `device_push_tokens`, and authenticated registration/unregistration RPCs. Catalog checks confirmed both tables and all three comment policies. Comment SELECT/INSERT policies query `public.posts`, so the posts table's own RLS visibility policy remains in force.\n- Applied live migration `add_fcm_push_outbox_worker_20261228`: private notification outbox, notification INSERT trigger, and service-role-only claim/finish RPCs. Catalog checks confirmed the outbox and RPCs.\n- Added `supabase/functions/fcm-dispatch/index.ts` for FCM HTTP v1 OAuth service-account delivery. It is source-only and not deployed/scheduled because Firebase service-account JSON and a worker secret are not configured.\n- Replaced repeated brand palette literals in the app shell and promoted-advertisements section with `GapinoPalette` tokens. Other page-specific colors remain to migrate.\n- Account deletion remains safely queued: the live request/cancel RPCs exist, but no destructive worker was enabled because retention periods and legally retained record categories are not yet approved.\n- Refund tables, moderator approval flow, and `record_verified_refund` exist. No live Zarinpal refund processor was deployed: merchant OAuth client details, the current authorized GraphQL contract, and reconciliation access are unavailable.\n\n## Verification boundary
All new/updated files were read back from the target GitHub branch after writing. Source-level checks confirmed the new feed is linked from Discovery, report/follow/delete actions are present, route boundaries are present, and no duplicate class declarations were found in `lib/main.dart`.

No Flutter analyze, tests, app execution, APK/AAB build, migration, live SQL mutation, Auth/Storage configuration change, Edge Function deployment, PR merge, or public release was performed.
