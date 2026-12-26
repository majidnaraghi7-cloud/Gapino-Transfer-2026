# Gapino — Stories, Live Broadcast, Voice/Video Calls and Group Communication Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only. No application code, database object/data, Storage policy, identity bridge, provider, signaling server, TURN infrastructure, Android permission or production configuration is changed.

## 1. Purpose and fixed product boundaries

Define a safe architecture for ephemeral stories, one-to-many live broadcasts, one-to-one voice/video calls and multi-participant audio/video rooms. These capabilities share identity, privacy, media authorization, moderation, notifications and lifecycle foundations but have distinct permissions and states.

Preserve the approved placement of Messaging, YOU & ME and related destinations. This contract does not move, remove, rename or rearrange navigation.

## 2. Current repository evidence

Read-only review of the existing social, media, storage, notification and moderation contracts plus the current PHP schema/router and YOU & ME source establishes:
- Stories are currently local text notes in SharedPreferences and are explicitly not published.
- Audience/comment switches are local preferences; there is no live-session creation or server-side viewer authorization in the inspected source.
- People/channel cards and following are sample/local, not a live social network.
- The current PHP message API rejects attachment payloads; the Flutter outbox is text-only.
- STORAGE_INTEGRATION.md describes private media buckets, but the PHP bearer token is not a Supabase Auth token. The identity bridge and content-aware Storage authorization remain unresolved.
- The reviewed API/schema does not establish call signaling, call history, live-session, participant or recording-consent endpoints.
- Notification and moderation contracts are design prerequisites, not evidence of deployed push, realtime or moderation services.

These are repository observations, not assertions about an external deployment. Local stories and preference switches must not be represented as published or enforceable online features.

## 3. Capability definitions

- Story: a short-lived published item with explicit audience, expiry, report/delete lifecycle and authorized media access. A local draft is not a published story.
- Live broadcast: a host publishes one-to-many audio/video. Viewers need a server-authorized entitlement. Chat/reactions are optional separate features.
- One-to-one call: a private real-time session between two eligible accounts. A missed-call record does not authorize repeated unsolicited calls.
- Group audio/video room: a bounded session with explicit admission, host/moderator roles, capacity and end-of-session lifecycle. Group-chat membership is not blanket consent to receive a call.

## 4. Shared prerequisites and trust boundaries

Production enablement depends on:
1. Canonical identity, secure session storage, expiry and server-side revocation.
2. Verified PHP/Supabase identity bridge before client Storage access using Supabase Auth.
3. Server-enforced profile audience, discoverability and block graph.
4. Reporting, moderation, appeals and staff audit controls.
5. Private media ownership, MIME/size validation, signed access and deletion lifecycle.
6. Android notification permission, device registration, category consent and push delivery.
7. Documented realtime transport and operational ownership.
8. Privacy notice, retention schedule, age-appropriate defaults and abuse response.
9. Provider selection, deployment, secrets management, incident response and cost limits.

The client requests capabilities; the server verifies eligibility and issues short-lived scoped authorization. Never expose service-role credentials, provider secrets, permanent media URLs or arbitrary client-supplied stream URLs in the app.

## 5. Stories and published media lifecycle

### States
Use explicit states: local_draft, upload_pending, processing, published, expired, removed_by_owner, hidden_pending_review, removed_by_moderation, failed_retryable and failed_terminal.

Drafts remain private to their owner. Publication occurs only after server authorization, successful media processing and audience validation. Upload and publish retries must be idempotent.

### Media constraints
- Define allowed media types, duration, dimensions, byte limits and transcoding profiles.
- Validate file signatures, not only extension or client MIME declaration.
- Strip unnecessary EXIF/location metadata by default.
- Generate thumbnails/renditions server-side.
- Use private object storage and short-lived, audience-authorized playback URLs.
- Define scanning/validation, cancellation, orphan cleanup, retry/backoff and quota behavior.
- Reject executable files and arbitrary document payloads as story media.
- Link originals and derived renditions so deletion covers all copies.

### Audience and visibility
Support public, followers/approved connections, selected audience and private/self-only draft. Decide whether later follower changes affect already-published stories. Blocks and account restrictions must take effect immediately; audience changes must not silently expand access to existing content.

Check authorization server-side on every retrieval or signed URL issuance. A client-side audience selector is not a security boundary.

### Expiry and interaction
Expired content disappears from normal feeds and discovery; define the operational media-deletion window. Decide whether creators see viewer lists and how viewer privacy is respected. Define replies, reactions, notifications, reports, blocks and deletion. Do not promise screenshot prevention.

## 6. Live broadcast lifecycle

### Session states
scheduled, created, host_connecting, live, reconnecting, ended, cancelled, interrupted and restricted_review. The server is authoritative. Heartbeat/lease expiry must prevent a disconnected host from leaving a session falsely marked live.

### Roles and controls
Host starts/ends the stream and sets audience. Co-host receives only delegated permissions. Moderator receives scoped controls. Viewer can watch and use only enabled interactions.

Support mute/remove participant, disable comments/reactions, slow mode, report/block, restrict invitations and end stream. Privileged actions are server-authorized and auditable.

### Audience and chat
Private/unlisted sessions must not appear in public discovery. Invitations are revocable and session-scoped. Re-check blocks, audience and account restrictions at join and after policy changes. Live chat is a separate moderated content surface with rate limits, slow mode, report/block controls and retention rules.

### Recording
Recording is off by default. If introduced, require clear consent, persistent recording status, access/deletion controls, retention rules and legal review. Never hide recording indicators or claim external capture is impossible.

## 7. Voice and video calls

### Call states
initiated, ringing, accepted, connecting, active, reconnecting, declined, missed, busy, ended, failed and expired. Use server timestamps, idempotent transitions and a defined invitation expiry. Deduplicate retries and multi-device races.

### Admission and privacy
- Caller must be authenticated and eligible to contact the recipient.
- Enforce blocks, profile privacy, account restrictions and recipient call preferences before ringing.
- Offer controls such as eligible users, approved connections or nobody; defaults require product approval and should be conservative.
- Do not reveal online status or device details through call lookup.
- Allow silencing unknown callers and declining without unnecessary presence disclosure.
- Re-check authorization on answer and reconnect.
- Group calls require explicit invitation/admission; chat membership alone is insufficient.

### Device permissions
Request microphone/camera permission only in context after the user initiates the feature. Audio-only calls must not request camera access. Handle denial, revocation, device switching, audio route changes and app lifecycle. Show clear microphone/camera indicators and a prominent leave/end control. Never activate camera or microphone before explicit user action.

### Encryption and provider
Use a reputable real-time communications stack with current transport encryption and documented key management. Do not advertise end-to-end encryption unless independently reviewed across signaling, group membership, key rotation, backups and multi-device behavior. Signaling authorization and media authorization are separate. Call tokens are short-lived and scoped to one session, role and expiry.

## 8. Group audio/video rooms

- Set participant capacity from provider limits and measured product policy; do not promise unlimited rooms.
- Define host, co-host, speaker and listener roles.
- Promotion from listener to speaker requires an explicit request and host approval.
- New participants enter muted by default unless an explicit consent flow says otherwise.
- Host can lock room, approve entry, mute/remove participants, transfer host under defined rules and end the room.
- Roster visibility follows audience and privacy rules.
- Reconnection must not restore revoked access.
- Host departure transfers control to an eligible co-host or safely ends the session.
- Prevent invitation loops, repeated ringing and unsolicited group-call blasts.
- Provide report and moderation controls even when media is not recorded.

## 9. Network quality and resilience

Design for unstable mobile networks: adaptive bitrate/resolution, audio priority, jitter buffering, packet-loss recovery, bounded reconnect with backoff, user-controlled audio-only/low-data mode, graceful degradation on older Android devices and cleanup after disconnect.

Do not promise fixed quality, unlimited duration or unlimited concurrency before provider capacity, device coverage and operating costs are known. Establish limits only after authorized measurement.

## 10. Push, realtime and offline behavior

Push is an attention mechanism, not the source of truth for call signaling. On opening a notification, refresh authoritative state. Expired, cancelled, blocked or answered invitations must not ring. Deduplicate provider callbacks by stable event ID.

Do not queue a live call as an offline action. Temporary disconnection may reconnect only while the server lease and authorization remain valid. Lock-screen previews respect privacy settings. Push payloads must not contain private media credentials, call tokens or full private message bodies.

## 11. Abuse prevention, safety and support

Provide report entry points for stories, streams, chat, callers and participants. Keep user block, platform restriction, report and moderation finding distinct. Rate-limit calls, session creation, comments, reactions and invitations. Do not automatically suspend solely because of report volume or opaque risk scores. Provide host/moderator tools, appeals and auditable staff access. Users can disable incoming calls, restrict unknown callers, mute rooms and block accounts.

## 12. Proposed data model and API boundaries — not implemented

Conceptual records:
- story_items: owner, audience, state, text, created/published/expiry timestamps and revision.
- media_objects: owner, private bucket/object path, verified MIME, byte size, checksum, processing and retention state.
- story_view_events: story, viewer or privacy-preserving aggregate, timestamp and retention class.
- live_sessions: host, audience, state, title, start/end, lease expiry and provider reference.
- live_participants: session, subject, role, state, join/leave timestamps.
- call_sessions: caller, recipient, call type, state, expiry, start/end and provider reference.
- media_access_grants: scoped short-lived grants, never reusable permanent secrets.
- session_moderation_events: actor, target, action, reason code, timestamp and audit reference.

Illustrative routes only:
- POST /v1/stories/drafts; POST /v1/stories/{id}/publish; GET /v1/stories/{id}; DELETE /v1/stories/{id}
- POST /v1/live-sessions; POST /v1/live-sessions/{id}/start; POST /v1/live-sessions/{id}/join; POST /v1/live-sessions/{id}/end
- POST /v1/calls; POST /v1/calls/{id}/answer; POST /v1/calls/{id}/decline; POST /v1/calls/{id}/end
- POST /v1/group-rooms/{id}/participants; POST /v1/group-rooms/{id}/moderation
- POST /v1/media/uploads; POST /v1/media/{id}/complete; DELETE /v1/media/{id}

Derive actor identity from validated server session. Enforce state transitions, audience/block/moderation predicates, idempotency and scoped grants. Never accept client-authoritative owner IDs, participant roles or arbitrary provider URLs.

## 13. Retention, accessibility and user controls

Define retention separately for drafts, published story media, expired media awaiting deletion, call/session metadata, reports/appeals and operational logs. Do not retain raw audio/video by default. Provide controls to delete drafts, remove published content, manage story audiences, disable incoming calls and manage call history where policy permits. Explain records retained for safety, disputes or legal obligations.

Support Persian RTL, screen-reader labels, reachable controls, non-color-only states, reduced motion, low-data mode and audio-only fallback. Explain microphone/camera permissions in localized language.

## 14. Acceptance criteria

1. Local drafts never appear as published stories or in another user's feed.
2. Media is private, validated, owner-bound and served only after server-side audience authorization.
3. Blocks and account restrictions revoke story, stream, call and invitation access consistently.
4. Live sessions have server-authoritative lifecycle and expire after host disconnect/lease expiry.
5. Recording is off by default and cannot start without visible status and required consent.
6. Call invitations are deduplicated, expire and respect recipient preferences and blocks.
7. Microphone/camera permissions are requested only in context and never activated without explicit action.
8. Group roles, admission and host controls are enforced server-side.
9. Reconnection cannot restore expired or revoked access.
10. Push payloads contain no reusable media/call credentials or private content.
11. Reports and appeals follow the moderation contract.
12. Network degradation is handled without unsupported quality or unlimited-capacity claims.
13. Privacy, abuse, permission, reconnect and device tests occur only after the owner lifts the verification hold.

## 15. Implementation sequence

1. Complete identity/session and PHP-to-Storage trust boundary.
2. Complete profile audience, block graph, moderation and reporting.
3. Complete private media upload, processing, signed access and deletion.
4. Complete push/realtime foundations and device registration.
5. Implement story drafts and publication.
6. Implement one-to-one voice calls and recipient controls.
7. Implement group audio rooms with roles, capacity and moderation.
8. Implement video calls and live video after provider capacity, data-use and cost are understood.
9. Add accessibility and low-data behavior.
10. Perform authorized privacy, abuse, integration and device verification only after explicit release of the hold.

## 16. Explicit non-actions

No Flutter/PHP source, dependency, API route, database schema/data, migration, index, RLS policy, grant, trigger, function, Storage bucket/policy, provider, signaling service, TURN server, push token or Android permission was changed or configured. No story, live session, call, participant or recording was created. No tests, app execution, Flutter analysis, PHP/Composer command, workflow dispatch or APK/AAB build was run. Messaging and YOU & ME navigation placements remain unchanged. Main remains outside this work.

This is a design contract, not evidence that stories, live broadcasts or voice/video calls currently operate.
