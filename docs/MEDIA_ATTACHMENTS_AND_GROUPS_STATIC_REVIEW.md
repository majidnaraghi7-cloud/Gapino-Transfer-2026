# Gapino Media, Attachments, Groups and Channels Static Review

Date: 2026-12-26
Branch: `design/no-ci-completion`

## Scope and method

Read-only inspection of the Flutter API service, the PHP API router, the You & Me social page, and the existing Storage integration contract. No application execution, tests, Flutter analysis, APK build, database mutation, or Storage policy change was performed.

This is a static source review, not an end-to-end verification.

## Findings

### MEDIA-01 — Chat attachment upload is not implemented in the Flutter message service

**Evidence**
- `lib/api_service.dart`: `sendRoomMessage` and `sendPrivateMessage` enqueue only a text string.
- The offline outbox record contains `kind`, `destination_id`, `body`, `client_message_id`, `owner_id`, and `created_at`; it has no bucket, object path, MIME type, file size, or upload state.
- `flushOutbox` reconstructs a payload with only `body`, `client_message_id`, and the room/conversation identifier.

**Impact**
Image, video, and document attachments cannot be uploaded or retried through the current Flutter messaging path. The offline queue is text-only.

### MEDIA-02 — The PHP message endpoint explicitly rejects attachment payloads

**Evidence**
- `backend/public/index.php`, `POST /v1/messages`: requests containing `attachment_url` are rejected with HTTP 422 and the message that only text messages are supported.
- The insert statement includes an `attachment_url` column, but the route's explicit rejection prevents the client from using it.

**Impact**
The existence of a database column does not constitute an active attachment feature. A future implementation must use authorized bucket/object references rather than trusting arbitrary client-supplied URLs.

### MEDIA-03 — Supabase Storage exists, but the Flutter identity boundary is unresolved

**Evidence**
- `docs/STORAGE_INTEGRATION.md` documents four private buckets: `avatars`, `post-media`, `story-media`, and `chat-attachments`.
- The document states that Storage RLS evaluates the Supabase Auth identity, while the current Flutter API service uses a custom backend bearer token. These tokens are not interchangeable.
- The documented chat object path is `<conversation_id>/<user_id>/<unique_file_name>`; chat attachment access is intended to require conversation membership.
- The existing post/story media read policies are documented as owner-folder-only and do not yet grant other permitted viewers access.

**Impact**
Do not call Storage with the custom API token, expose a service-role key in the app, or make private buckets public. First complete a verified identity bridge and design content-aware read authorization. Store bucket/object path references and issue short-lived signed URLs only after authorization.

### MEDIA-04 — Message retrieval is bounded but not paginated

**Evidence**
- `backend/public/index.php`, `GET /v1/(conversations|rooms)/{id}/messages`: returns the latest 100 rows ordered by `created_at DESC`.
- No cursor/older-message pagination contract is present in the inspected route.
- The Flutter service refreshes the message list from this endpoint and merges it with local pending messages.

**Impact**
Long conversations cannot yet be navigated through a server pagination contract. Define stable cursor semantics (including a tie-breaker such as message ID), authorization, and duplicate-safe merge behavior before scaling chat history.

### SOCIAL-01 — People and channel cards are hard-coded preview data

**Evidence**
- `lib/features/you_and_me_page.dart`: `_people` and `_channels` are static constant lists with sample names, handles, descriptions, and counts.
- The same page includes a visible notice that the page is a UI preview, following is stored on the device, and stories, channels, and profiles are not connected to online services.
- The inspected PHP router has conversation, room-message, and subscription routes, but no group/channel creation, discovery, membership, posting, or moderation route.

**Impact**
The current cards should not be represented as real user accounts or live channels. A real social directory needs server-backed records and privacy-aware discovery.

### SOCIAL-02 — Following is device-local, not an account relationship

**Evidence**
- The You & Me page persists the following list locally and explicitly labels it as device-only.
- The displayed list is resolved against the same static people/channel collections.

**Impact**
Following does not synchronize between devices and cannot reliably drive feed visibility, notifications, channel membership, or follower counts.

### SOCIAL-03 — Public rooms are not a complete group/channel system

**Evidence**
- The PHP router permits text messages to a room when the room exists and is public.
- The inspected routes do not expose room creation, private membership management, roles, invitations, channel metadata, owner/moderator controls, or member moderation.

**Impact**
A public text room route is only a narrow messaging primitive. It does not satisfy the product requirement for managed groups and channels.

## Recommended implementation order

1. Resolve the single identity authority and verified Supabase Auth mapping before enabling client Storage calls.
2. Define attachment metadata and ownership contracts: bucket, object path, MIME type, byte size, uploader, parent message/content ID, upload status, and cleanup behavior.
3. Implement authorized upload and signed-URL retrieval for chat attachments; keep buckets private and enforce conversation membership server-side.
4. Extend the offline outbox to track attachment upload and message delivery as separate retryable states, with stable idempotency keys and cleanup for abandoned uploads.
5. Add message-history cursor pagination and deterministic ordering.
6. Design real groups/channels: directory, visibility, owner/admin/member roles, join/invite/leave, posting permissions, block/report enforcement, and moderation audit history.
7. Replace sample cards and local following with server-backed, account-scoped APIs; keep clear preview labels until the live service exists.

## Status

- Static findings documented.
- No source-code implementation was changed in this review.
- No Supabase schema, RLS policy, Storage bucket, or production setting was changed.
- No tests, app execution, Flutter analysis, or APK build were run.
