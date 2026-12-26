# Gapino P0 implementation packets — source-only execution baseline

Status: implementation planning packets only. No migration, live data mutation, provider activation, deployment, test, app execution, or release build is authorized or performed by this document.

## Purpose and completion rule

Turn the six parallel tracks into reviewable work packages with explicit dependencies and acceptance evidence. A packet is not complete merely because its UI or API code exists. A production capability is complete only after schema, server authorization, client integration, operational configuration, privacy review, and independently verifiable staging evidence are all present.

## Packet A — real Gapino member discovery

**Current truth:** the YOU & ME page supports explicit, manual, one-number remote lookup. It does not read the address book or discover all contacts.

**Implementation slices**
1. Product/UI: a separate “Find contacts on Gapino” entry; plain-language consent explaining which selected contacts are processed, why, retention, and non-member implications; separate OS permission prompt only after consent; graceful deny/revoke path; never gate signup or messaging.
2. Privacy: default discoverability off; per-account opt-in/out and revocation; no raw address-book upload, persistent raw numbers, unsalted phone hashes, or phone-registration oracle.
3. Protocol: choose an independently reviewed PSI/OPRF implementation. If unavailable, do not improvise cryptography; ship invite/share links until an approved alternative exists.
4. Backend: authenticated short-lived discovery sessions; replay protection; strict item/byte/account/IP limits; uniform non-match behavior; bilateral privacy and block filtering; minimal profile-card response; no request-body logging.
5. Android integration: normalize selected numbers locally to E.164; request permission only in context; process only after a second explicit confirmation; do not retain the address book.
6. Operations: abuse telemetry without contact payloads, retention/expiry, consent audit, deletion and incident runbook.

**Acceptance evidence:** opt-in and opt-out verified; permission denial leaves the rest of the app usable; discoverability-off accounts never appear; blocked pairs never appear; no raw contact payloads in logs/storage; protocol threat-model review; rate-limit and replay tests; staging evidence.

**Dependencies:** approved privacy model, reviewed cryptographic library/protocol, personal-block schema/API, explicit DB approval, Android source path review.

## Packet B — messages, personal blocks, and offline delivery

**Current truth:** authenticated private conversations and paginated messages exist in source; the outbox is owner-bound and idempotency-aware but uses SharedPreferences; personal blocks do not exist; server conversation paths do not yet enforce bilateral personal blocks.

**Implementation slices**
1. Define personal block semantics separately from global account suspension (users.is_blocked).
2. Add approved block relation and server enforcement for conversation create, send, list, read, user lookup, room interaction, and notification fan-out. Enforce both directions consistently.
3. Define message delivery states (queued, accepted, delivered, read, failed) and authoritative server timestamps/cursors.
4. Move message bodies in the offline outbox to encrypted local storage; define account-switch isolation, expiry, size limits, cancellation, retry backoff, and uncertain-send idempotency.
5. Realtime is an optimization only; reconnect must recover from authoritative cursor-based API pagination and deduplicate events.
6. Add user-facing blocked, pending, retry, and failed states without exposing sensitive notification content.

**Acceptance evidence:** blocked pairs cannot create/send/read or receive discovery/notification exposure; account switching cannot leak queued messages; duplicate retries create one message; offline recovery is cursor-safe; encrypted-at-rest review; staging tests after explicit authorization.

**Dependencies:** DB approval, block policy approval, secure local-storage design, notification authorization.

## Packet C — server-backed follows and stories

**Current truth:** follows and text stories in YOU & ME are local SharedPreferences state; they are not remotely published or synchronized.

**Implementation slices**
1. Add server-authoritative follow graph with unique directed pairs, self-follow prohibition, private-profile approval, pending/accepted/rejected states, and block precedence.
2. Add story records with owner, text/media reference, audience, moderation state, creation and expiry; enforce audience server-side on feed, detail, view, and reaction paths.
3. Replace local-only affordances with explicit “on this device” labels until remote APIs are deployed; never display sample counts/people as live metrics.
4. Add report/delete/moderation flows and retention/expiry jobs before public posting.
5. Design feed pagination and privacy-safe counters; do not trust client-provided audience or counts.

**Acceptance evidence:** cross-account follow lifecycle; private profile authorization; audience leakage tests; expiry and deletion; block/report enforcement; no sample data presented as live; staging evidence.

**Dependencies:** DB approval, Packet B block enforcement, secure media for image/video stories, moderation policy.

## Packet D — rooms, membership, and moderation

**Current truth:** rooms are public; there is no room_members relation, private-room authorization, invite flow, moderator role, or owner transfer.

**Implementation slices**
1. Keep all current rooms explicitly public until membership authorization ships.
2. Define room_members roles and constraints (owner/moderator/member), invitations, join/leave, owner succession, moderator actions, and audit history.
3. Enforce authorization for room discovery, details, message history, send, edit/delete, membership changes, and report handling.
4. Add anti-spam and room creation controls; reconcile global moderation with room-local actions.
5. Do not expose private-room creation or controls before backend enforcement exists.

**Acceptance evidence:** role matrix tests; unauthorized read/write denied; owner transfer cannot orphan a room; removed/blocked members lose access; report actions audited; staging evidence.

**Dependencies:** DB approval, block policy, moderation governance, product decision on public/private defaults.

## Packet E — media, push, and realtime

**Current truth:** arbitrary attachment_url is rejected; there is no complete private upload lifecycle or production push/realtime provider.

**Implementation slices**
1. Select approved object-storage, scanning, push, and realtime providers; secrets remain in managed deployment storage, never repository files.
2. Media: authenticated upload intent, ownership binding, content-type/size limits, quarantine, malware/content scanning, private object storage, signed short-lived access, deletion and retention.
3. Push: device registration and revocation, preferences/consent, token rotation, minimal generic payloads, transactional event outbox, deduplication and delivery telemetry.
4. Realtime: authenticated subscriptions, reconnect/cursor recovery, event ordering and duplicate handling; REST pagination remains source of truth.
5. Keep media/push/realtime disabled until authorization, privacy, and operational runbooks are reviewed.

**Acceptance evidence:** cross-user object access denied; expired links denied; deleted media inaccessible; revoked devices stop receiving pushes; no message body in lock-screen payload; reconnect recovers missed events; provider staging evidence.

**Dependencies:** provider selection/credentials, DB approval, Packets B/C authorization, deployment secrets and monitoring.

## Packet F — release operations, compliance, and launch assurance

**Current truth:** production hosting/domain/TLS, SMS delivery, payments, backups/restore, monitoring and incident readiness are not confirmed. Checkout currently returns 501. No release QA/build has been authorized.

**Implementation slices**
1. Inventory environments, hosting, domain/TLS, secrets, database ownership, backup/restore, monitoring and alerting.
2. Verify SMS/OTP delivery callbacks, retry policy, abuse controls, account recovery and provider reconciliation.
3. Add server-side session revocation/refresh rotation design; current seven-day stateless JWT does not provide confirmed server-side logout revocation.
4. Add payment provider, verified webhooks, idempotent ledger, refunds/reconciliation and store compliance before enabling purchases.
5. Establish privacy disclosures, retention/deletion/export, moderation SLAs, appeals, incident response, accessibility and localization.
6. Only after every P0 closure and separate user authorization: run QA/security/load/accessibility checks, sign artifacts, and prepare store submissions.

**Acceptance evidence:** staging/production inventory; verified TLS and secret management; OTP delivery and abuse evidence; session revocation evidence; backup restore drill; monitoring alerts; payment reconciliation; privacy/store checklist; signed release and authorized QA record.

**Dependencies:** all other P0 packets and explicit approval to lift the current freeze.

## Critical sequence and parallelization

- In parallel now (source/docs only): packet decomposition, UI truthfulness review, API authorization review, provider-neutral contracts, operational checklist, migration proposal.
- Must precede contact matching: privacy protocol review + block enforcement + DB approval.
- Must precede remote stories: follow/story schema + block enforcement + media lifecycle + moderation.
- Must precede private rooms: membership schema + complete server authorization.
- Must precede push: device registration + notification preferences + transactional events + secret management.
- Must precede public launch: every P0 packet, operational evidence, and explicit release authorization.
- Do not run CI, tests, app, PHP/Composer, Flutter analysis, APK/AAB, deployment, provider activation, or database mutation while the freeze remains active.

## Estimated progress snapshot (not measured test coverage)

These estimates represent design/source readiness, not production completion:
- Workstream decomposition and blocker inventory: 90%
- Security/privacy/API contracts: 75%
- Source-level client/server integration: 35%
- Operational/provider readiness: 10%
- Verified production launch readiness: 0%

Update estimates only when a concrete source change or independently verified operational artifact changes the evidence.

## Supabase social data-plane gate

- `docs/SUPABASE_SOCIAL_DATA_PLANE_REVIEW.md` records that Flutter uses direct Supabase queries for profiles/follows/stories, separate from the PHP API. Live RLS, grants, storage policies and realtime authorization remain unverified and must be inspected read-only before any social feature is called production-ready.


## Supabase implementation status (2026-12-26)

- The social backend is no longer only a design packet: seven incremental migrations have been applied to the active Gapino Supabase project, and Flutter source now uses Supabase for core social operations.
- The current branch includes phone OTP gating, secure auth/session storage, encrypted offline message cache/outbox, server-side conversation RPCs, username opt-in discovery, follow requests, blocks, stories, reports, in-app notifications and Realtime subscriptions.
- Remaining P0 blockers: SMS provider configuration, media upload UI, FCM/APNs push, trusted moderator claim assignment, PSI/OPRF address-book matching, and a reproducible baseline for the pre-existing Supabase schema.
- Verification is in progress; do not report the app as tested, deployed or launch-ready until workflow evidence and provider checks exist.
- Full detail: `docs/SUPABASE_SOCIAL_CUTOVER_STATUS.md`.
