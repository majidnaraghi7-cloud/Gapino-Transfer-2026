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
- Added a text-first social feed backed by `posts` and `post_likes`.
- Feed supports public/follower visibility, text publishing, likes, follow/unfollow for public authors, owner deletion, and reporting posts.
- Stories now support owner-only deletion and user reporting.
- Channel listings now expose a user report action.
- The existing channel and story flows continue to rely on PostgreSQL RLS for actual authorization.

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

1. **Push notifications:** no device-token registration/delivery implementation was found in the inspected Flutter dependencies or public schema. The notification feed is in-app/realtime only.
2. **Sound preferences:** the setting is stored locally but no event playback is connected to it.
3. **Feed media and comments:** the new feed is intentionally text-only; there is no comments table/service in the inspected public schema. Do not present comments or media posting as available yet.
4. **Stories media:** current publishing UI is text-only; media display/upload is not complete.
5. **Follow requests:** public follow/unfollow is available from the feed; private-profile follow-request inbox/approval is not exposed as a user menu.
6. **Channel lifecycle:** report, create, join, invite, publish, and invitation acceptance are present; leave-channel and complete owner/admin member-management UI remain incomplete.
7. **Account deletion:** the UI records and tracks a deletion request; actual verified deletion processing and retention workflow remain a server-side release gate.
8. **Refunds:** managerial approval does not return money. A provider-side Zarinpal refund processor and reconciliation flow remain required.
9. **Theme coverage:** the accent preference exists, but all hard-coded page colors are not yet unified under the selected theme.
10. **Legal documents:** the current legal page is explanatory draft copy; final published privacy/terms documents and jurisdiction-specific review remain required.

## Verification boundary
All new/updated files were read back from the target GitHub branch after writing. Source-level checks confirmed the new feed is linked from Discovery, report/follow/delete actions are present, route boundaries are present, and no duplicate class declarations were found in `lib/main.dart`.

No Flutter analyze, tests, app execution, APK/AAB build, migration, live SQL mutation, Auth/Storage configuration change, Edge Function deployment, PR merge, or public release was performed.
