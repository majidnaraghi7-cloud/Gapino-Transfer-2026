# Gapino production architecture gaps and migration plan

Status: planning document only. This file does not apply database changes, deploy services, or enable features.

## Guardrails
- Never upload a user's address book by default.
- Contact discovery must be explicit opt-in, with a clear explanation before contact processing.
- Prefer privacy-preserving server-side matching (for example, keyed HMAC phone tokens with a server-held secret) over sending raw address books or exposing a public phone lookup API.
- Do not expose whether an arbitrary phone number is registered through an unauthenticated or bulk-queryable endpoint.
- Provide account-level discoverability controls, consent withdrawal, retention limits, and rate limits.
- A global account suspension flag is not a personal block relationship.
- Keep all database migration work pending until explicitly authorized.

## Required database work (not applied)

### 1. Discoverability and contact matching
- Add a user-controlled discoverability setting, defaulting to the least-exposing safe value.
- Add a versioned contact-match protocol and short-lived match-session records.
- Store only the minimum data needed for abuse prevention; avoid retaining raw address-book numbers.
- Define a revocation path and deletion/expiry policy.
- Add audit and rate-limit controls for lookup and match attempts.

### 2. Personal blocking
- Add a user_blocks relation with blocker, blocked user, created timestamp, unique pair, and self-block prohibition.
- Enforce block checks in conversation creation, message reads, message sends, room interactions where applicable, and user lookup.
- Keep users.is_blocked reserved for global moderation/suspension.

### 3. Stories
- Add story records with owner, text/media reference, audience, created/expiry timestamps, and moderation state.
- Add audience rules (public, followers, private) with server-side authorization.
- Add story views/reactions only after abuse, privacy, and retention rules are specified.
- Never trust client-provided audience restrictions without server enforcement.

### 4. Follow graph
- Add directed follow relations with unique follower/followed pair and self-follow prohibition.
- Decide whether follows are automatic or require approval for private profiles.
- Make follower/following counts and lists server-derived, not client-trusted.
- Enforce blocking and privacy rules in both directions.

### 5. Notifications and devices
- Add device registrations with owner, platform, token hash/rotation metadata, last-seen and revocation fields.
- Store notification preferences per account and category.
- Do not store push secrets in source control; use managed secrets in deployment.
- Implement token rotation, logout revocation, and notification deduplication.

### 6. Media lifecycle
- Add private upload intents, ownership checks, content-type/size validation, quarantine/scanning state, and expiring signed access.
- Keep attachments disabled until upload authorization, scanning, retention, deletion, and access control are complete.
- Do not accept arbitrary public attachment URLs from clients.

## Public room rollout status

- Authenticated users can create a public room from the app UI.
- The creation API validates title/description lengths and limits each account to five new public rooms per rolling 24-hour period, using a transaction-scoped account lock.
- Room discovery and text messaging use the existing rooms/messages tables.
- Rooms are currently public; there is no per-room membership, invite, moderator role, owner transfer, or private-room access model.
- Do not describe this as full group management until a reviewed room-membership and role model is approved and deployed.
- A future migration should define room_members, role constraints, invite flows, owner succession, moderation actions, and server-side authorization for every room read/write.

## API and service work still required
- Authenticated conversation list and pagination are implemented in source; deployment and integration verification remain pending.
- Public room chat UI now calls the room message API; room membership, roles, and moderation controls remain incomplete.
- Add server-side personal block enforcement after the migration is approved.
- Add realtime delivery (with reconnect and duplicate handling) only after provider and deployment choices are approved.
- Add push delivery only after device registration, consent/preferences, and secure secret management exist.
- Configure production SMS/OTP provider, delivery callbacks, abuse monitoring, and operational alerting.
- Configure payment provider and authoritative transaction ledger before enabling purchases or subscriptions.

## Release gates
1. Approve and review migrations.
2. Deploy staging backend and database.
3. Configure secrets and external providers.
4. Run security, privacy, functional, accessibility, and load tests.
5. Verify backup/restore, monitoring, incident response, and data deletion.
6. Build and sign release artifacts only after explicit authorization.
7. Publish only after store policy and privacy disclosures are complete.

## Current feature truth
- Phone lookup is manual and one-number-at-a-time; it is not address-book contact discovery.
- Stories and follows remain local-only.
- Personal blocking is not implemented.
- Message attachments, realtime delivery, push notifications, and production payments are not active.


## Social API design contracts

- `docs/CONTACT_DISCOVERY_PRIVACY_CONTRACT.md` defines privacy-safe contact discovery; it is design-only and does not enable address-book processing.
- `docs/STORIES_AND_FOLLOWS_API_CONTRACT.md` defines proposed follow/story endpoints, authorization, privacy, retention, and rollout gates; none of these endpoints are implemented by that document.
- The YOU & ME client currently stores follows and text stories locally. The UI must label these as local and must not imply remote publication or a server-backed social graph.
- Profile name and bio are server-backed, but local stories/follows, sample people, and remote profile data must remain clearly distinguished.

- `docs/BLOCKING_AND_ROOM_AUTHORIZATION_CONTRACT.md` defines proposed personal-block enforcement and room membership/role authorization; it is design-only and does not change the database or activate these features.

## Messaging, media, and delivery review

- `docs/SECURE_MEDIA_LIFECYCLE_CONTRACT.md` defines a private-by-default upload, quarantine, authorization, signed-download, expiry, and deletion lifecycle. Attachments remain disabled.
- `docs/NOTIFICATIONS_AND_OFFLINE_DELIVERY_CONTRACT.md` defines device registration, privacy-safe push payloads, transactional event delivery, realtime recovery, and encrypted offline queue requirements. Push/realtime remain inactive.
- Source review found that private conversation create/send/read paths currently authorize conversation membership but do not yet enforce personal-block relationships; the required relation and enforcement are still blocked on an approved database migration.
- Public room messages are readable to authenticated users because rooms are currently public. There is no room membership/role enforcement yet; do not treat public-room visibility as private group authorization.
- The client outbox is owner-bound and uses client idempotency IDs, but is stored in SharedPreferences. Move message bodies to encrypted local storage before claiming production-grade offline privacy.
- Keep the current rejection of client-provided `attachment_url`; do not enable media by accepting arbitrary URLs.

## Launch blockers and parallel execution

- `docs/LAUNCH_BLOCKERS_AND_PARALLEL_EXECUTION_PLAN.md` is the prioritized P0/P1/P2 launch register and coordinates six parallel tracks: contacts, messages/blocks/offline, stories/follows, rooms/moderation, media/push/realtime, and release operations/compliance.
- Public launch remains blocked until every P0 item has independently verifiable evidence; source code alone does not prove deployment or provider readiness.
- The execution plan preserves the current freeze: no database changes, provider activation, production deployment, tests, app execution, or APK/AAB builds without separate explicit authorization.
- `docs/AUTH_OTP_AND_MODERATION_PRODUCTION_REVIEW.md` records source-confirmed OTP/session limits, concurrency hardening needs, seven-day stateless JWT revocation gap, moderation governance, and the CORS PATCH correction. Findings are source-only; provider and staging verification remain pending.


## P0 implementation packet index

- docs/P0_IMPLEMENTATION_PACKETS.md is the detailed, dependency-aware execution packet set for contacts, messages/blocks/offline delivery, stories/follows, rooms/moderation, media/push/realtime, and release operations. It distinguishes source readiness from production evidence and preserves the current authorization freeze.


## Supabase authorization review

- `docs/SUPABASE_SOCIAL_DATA_PLANE_REVIEW.md` separates the active Flutter Supabase data plane from the PHP API and defines the read-only inventory required for RLS, grants, storage, Auth and Realtime. No live project inspection or mutation was performed by the source review.


## Supabase social cutover update

- See `docs/SUPABASE_SOCIAL_CUTOVER_STATUS.md` for the verified Supabase project state, seven applied migrations, current client integration, and remaining provider/media/contact blockers.
- The app's social API adapter on `design/no-ci-completion` now targets Supabase Auth/PostgREST. The PHP API/schema remain legacy and are not the active client path for these features.
- Phone OTP still requires an SMS provider configuration; address-book matching, media upload UI and external push delivery remain disabled.


## Live Supabase revalidation addendum — 2026-12-27

This addendum supersedes older status statements above that described personal blocking, stories/follows, Supabase social migration history, attachments, and realtime as wholly unimplemented. Those statements reflected an earlier repository snapshot and must not be used as the current release baseline.

- The active Flutter client now uses Supabase Auth/PostgREST for profiles, follows, follow requests, blocks, stories, direct/group conversations, text/image messages, reports, and notifications.
- The active Supabase project has 26 recorded remote migration metadata entries. The repository contains `supabase/migrations/README.md` with the exact version/name inventory, but not the exact SQL bodies. This remains non-replayable and is not a reproducible migration baseline.
- Direct-message creation and message access/insertion have a server-side bilateral block predicate through `private.is_blocked_pair` and `private.is_conversation_member`. The notification trigger also suppresses notifications for blocked pairs. Shared-group block semantics remain a product decision; current group membership logic does not remove all group content for a blocked pair.
- Public groups, group membership, group conversations, and group roles exist in the live Supabase model. The older statement that no group membership/role model exists is stale. Continue to verify each policy and workflow before calling the system production-ready.
- Image attachments can be sent online through private Supabase Storage; offline image retry, uncertain-commit reconciliation and a complete orphan-cleanup lifecycle remain incomplete. Realtime is used for message/notification updates; OS push delivery remains absent.
- PHP remains a separate backend trust domain. Its legacy route inventory and checkout placeholder must not be conflated with the active Supabase social path.

The detailed current evidence is in `docs/MESSAGING_BLOCK_ENFORCEMENT_AND_PRIVILEGED_RPC_AUDIT.md`, `docs/CROSS_ACCOUNT_OFFLINE_OUTBOX_AND_MEDIA_AUDIT.md`, `docs/NOTIFICATION_ACCOUNT_SWITCH_AND_PUSH_GAP_AUDIT.md`, and `docs/LAUNCH_BLOCKERS_AND_PARALLEL_EXECUTION_PLAN.md`. No live database change or runtime verification was performed for this addendum.
