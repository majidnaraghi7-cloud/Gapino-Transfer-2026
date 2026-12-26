# Gapino Infrastructure Remediation Roadmap

Date: 2026-12-26
Branch: design/no-ci-completion

## Purpose

Consolidate the existing static reviews into a dependency-aware implementation sequence. This is a planning document, not a claim that the listed work has been implemented.

## Non-negotiable development hold

Until the project owner explicitly lifts the hold:
- Do not execute the app, Flutter analysis, tests, profiling, PHP/Composer checks, or APK builds.
- Do not run migrations or mutate Supabase tables, policies, buckets, Auth settings, or production data.
- Do not trigger manual GitHub workflows.
- Keep main unchanged; work only on design/no-ci-completion.
- Treat all current findings as static inspection, not runtime verification.

## Dependency map

Identity authority + account mapping
              |
              v
Secure session lifecycle + private account DTOs
              |
      +-------+-------------------+
      |                           |
      v                           v
Profile/privacy APIs       Storage identity bridge
                                  |
                                  v
                         Authorized media uploads
                                  |
                                  v
                        Attachment-aware messaging
                                  |
                                  v
                   Message pagination + offline retry

Identity + block enforcement
              |
              v
       Groups / channels / membership
              |
              v
      Reports + moderation workflows

Server-authoritative ledger
              |
       +------+------+
       |             |
       v             v
    Rewards      Payments / Gold
                     |
                     v
             Ads billing & campaigns

All implementation tracks
              |
              v
   Controlled QA, profiling, release readiness

## Priority tracks

### P0 — Identity and session foundation

Why first: Every authenticated API, Storage operation, profile update, and private social feature depends on a stable identity.

Required work:
1. Select one authoritative identity model and document the mapping between Gapino user IDs and Supabase Auth IDs.
2. Complete the verified account-linking contract and conflict/recovery behavior.
3. Move client bearer-token storage out of ordinary SharedPreferences into platform secure storage.
4. Define server-side session identifiers, revocation, expiry, and logout semantics.
5. Minimize public/session DTOs; keep phone, administrative flags, and enforcement state out of general public payloads.
6. Enforce roles and permissions only on the server.

Exit criteria:
- A single account maps deterministically to one identity.
- A revoked/expired session is rejected server-side.
- Client storage contains no Supabase service-role/secret credential.
- Public profile data is separated from private account data.

### P1 — Core social data and privacy contracts

Required work:
1. Add server-backed profile read/update with server-side validation and privacy defaults.
2. Add discoverability consent and opt-out to phone lookup.
3. Define account export, correction, deletion, and retention behavior.
4. Implement bilateral block relationships and enforce them on conversation creation, message delivery, discovery, and content visibility.
5. Keep lookup rate limits and minimize returned fields.

Exit criteria:
- Profile edits persist across devices and obey server validation.
- Lookup respects user consent.
- Block rules are consistently enforced by server endpoints and data policies.

### P2 — Media and messaging

Required work:
1. Keep all Storage buckets private.
2. Resolve the Storage Auth identity bridge before any Flutter upload.
3. Define attachment metadata and ownership references using bucket/object path, not permanent public URLs.
4. Implement file type/size enforcement, authorized signed-URL retrieval, cleanup, and orphan handling.
5. Extend offline outbox with separate upload and message-delivery states and idempotency keys.
6. Add stable cursor pagination and deterministic ordering for message history.
7. Preserve account-bound queue behavior and clear or isolate local cached data on logout/account removal.

Exit criteria:
- Unauthorized users cannot upload/read/delete another user's objects.
- Conversation attachments require active conversation authorization.
- Retries do not create duplicate messages or orphaned uploads.
- Older messages can be paginated without gaps or duplicates.

### P3 — Groups, channels, reporting and moderation

Required work:
1. Define group/channel entities, public/private visibility, owners, moderators, members, and invitations.
2. Add server-backed discovery, create/update, join/leave, membership, posting, and moderation routes.
3. Replace hard-coded sample people/channel cards and local-only following with account-scoped APIs.
4. Implement report intake, exactly-one-target validation, constrained statuses, moderator queue, and immutable decision audit.
5. Apply block, visibility, and membership checks to feeds and media.

Exit criteria:
- Every group/channel action has server-side authorization.
- UI no longer presents sample data as live data.
- Reports can be submitted and reviewed only by authorized roles with an audit trail.

### P4 — Gold, rewards, subscriptions and advertising

Required work:
1. Make the server authoritative for balances, reward issuance, purchases, and ownership.
2. Use idempotent event IDs and transaction-safe ledger updates.
3. Validate game mode, score components, completion state, and reward eligibility on the server.
4. Integrate a supported payment provider only after merchant credentials and reconciliation rules are ready.
5. Add advertiser verification, campaign lifecycle, moderation, billing, reports, and appeals before real ad publication.
6. Keep client UI as a presentation layer; never trust client-supplied balances or admin status.

Exit criteria:
- Every balance change has one durable ledger event.
- Replayed reward/purchase requests do not duplicate value.
- Payment state is verified by server-side provider callbacks/reconciliation.
- Campaign publication follows moderation and billing rules.

### P5 — Notifications and operational readiness

Required work:
1. Add device registration and server-managed notification preferences.
2. Separate local sound/motion preferences from server push consent.
3. Add abuse monitoring, operational logging without secrets, backups, retention, and incident procedures.
4. Optimize animation layers by removing duplicate ambient blur rendering and stopping inactive route tickers.
5. Profile low-, mid-, and high-tier Android devices only after the execution hold is lifted.
6. Run staged security, data migration, integration, performance, and release checks after explicit owner approval.

Exit criteria:
- Push delivery and consent are server-managed.
- Restore/backup and incident response procedures are documented.
- Performance and release claims are supported by actual device evidence.

## Immediate next work that is safe under the hold

- Continue read-only source/schema audits and reconcile conflicting contracts.
- Draft exact API request/response contracts and migration files without applying them.
- Prepare secure, reversible implementation changes only when they can be kept off the production database and without triggering automatic builds.
- Keep the inventory updated and do not increase completion percentages for documentation alone.

## Progress accounting

The weighted product estimate remains 42.5% complete. This roadmap and the associated audits improve planning and evidence, but do not themselves implement production functionality. Runtime verification remains pending by owner instruction.
