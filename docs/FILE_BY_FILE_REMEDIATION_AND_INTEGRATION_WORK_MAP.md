# Gapino — File-by-File Remediation and Integration Work Map

Date: 2026-12-26
Branch baseline: `design/no-ci-completion`
Type: planning and source mapping only; no application implementation performed.

## 1. Purpose and operating constraints

This map converts the static repository evidence audit into an ordered, file-by-file implementation plan. It identifies existing source touchpoints, proposed new boundaries, prerequisites, acceptance evidence and sequencing.

It is not a declaration that the listed capabilities are implemented or operational. All code changes, database changes, provider configuration, tests, builds and deployment remain subject to the owner's separate authorization. Until that authorization is explicitly given:
- Do not run Flutter analyze/test, PHP/Composer, app execution or any QA command.
- Do not build APK/AAB or dispatch GitHub Actions.
- Do not execute SQL, migrations, DDL/DML, RLS, grants, Auth, Storage, triggers, functions or production configuration changes.
- Keep `main` untouched and work only on `design/no-ci-completion`.
- Do not claim runtime success from source inspection.
- Preserve the existing navigation placement of Messaging and YOU & ME.

## 2. Source baseline and evidence anchors

| File | Current evidence | Implementation implication |
|---|---|---|
| `lib/main.dart` | Main app shell and most screens; `MessagesPage`, `ProfilePage`, `GoldRewardsPage`, `AdCenterPage`, settings and themes; local SharedPreferences state; no `ApiService` reference in the inspected file | Split responsibilities into feature/repository boundaries and wire through explicit app-level session/dependency state; do not keep expanding the monolith |
| `lib/api_service.dart` | PHP API client; `API_BASE_URL` compile-time value defaults to empty; OTP, me, rooms, lookup, conversations, text messages, local cache and owner-bound outbox; token stored in SharedPreferences | Preserve API behavior while extracting transport/session/cache/outbox responsibilities; add typed results and safe configuration validation |
| `lib/features/you_and_me_page.dart` | Profile, follows, stories and live preferences stored locally; example social people and story cards | Keep the current menu location; separate local draft/cache from server-confirmed social state |
| `lib/games/mind_arena.dart` | Mind Room and Brain Arena questions, stages, endless generation, simulated opponent | Keep offline play; separate local progression from server-verified competitive records/rewards |
| `backend/public/index.php` | OTP, /me, rooms, lookup, conversations, text messages, subscription; checkout deliberately 501 | Add server capabilities only after identity authority and security contracts are approved |
| `backend/database/schema.sql` | Users, OTP, lookup attempts, rooms, conversations, members, messages, subscriptions, payment orders and reports | Treat as a partial development schema, not a production migration instruction |
| `backend/README.md` | Explicitly says development foundation, not production-approved; no SMS/payment/push/object-storage provider configured | Deployment/provider readiness is a separate workstream and owner decision |
| `pubspec.yaml` | `http` and `shared_preferences`; no secure-storage, media-picker, realtime or push dependency evidenced | Dependency additions require deliberate package and platform review |
| `docs/AUTH_BRIDGE_DECISION.md`, `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md` | Existing design decisions and integration contract | Resolve architecture from these documents; do not create a second conflicting auth model |

## 3. Ordered implementation work packages

### WP-00 — Architecture and ownership freeze

**Goal:** establish one agreed authority for identity, sessions, profile, messages, media, Gold and game rewards before code changes.

Files to reconcile:
- `docs/AUTH_BRIDGE_DECISION.md`
- `docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md`
- `docs/ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION_DESIGN.md`
- `docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md`
- `docs/GOLD_WALLET_PURCHASES_REWARDS_AND_ADVERTISING_CONTRACT.md` (or the current consolidated Gold/commerce contract)
- `docs/GAPINO_FINAL_EXECUTION_BLUEPRINT.md)

Required owner decisions:
1. Confirm canonical identity authority and whether PHP remains the first production API or a staged Supabase Auth bridge is selected.
2. Confirm account linking/recovery rules and which system owns the canonical user ID.
3. Confirm authoritative data owner for profile/privacy/block, conversations/messages, groups, media, wallet/entitlements and game progression.
4. Confirm launch scope for features that must remain preview/local until online services exist.

Acceptance evidence: signed architecture decision record and an approved data-ownership matrix. No code change should precede this gate.

### WP-01 — Client foundation, configuration and session safety (P0)

**Contract:** `docs/WP01_CLIENT_FOUNDATION_AND_SESSION_INTEGRATION_CONTRACT.md` defines the shared client architecture, configuration, typed transport outcomes, auth state machine, PHP OTP/session endpoints, secure storage migration and account-generation isolation. Design only; A0/A1 prerequisites remain open.

**Existing files:**
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md` — validated API configuration, secure credential migration, auth bootstrap, logout and account-generation isolation.
- `lib/api_service.dart`
- `lib/main.dart`
- `pubspec.yaml`
- `backend/public/index.php`
- `backend/README.md`

**Proposed new files:**
- `lib/core/config/app_config.dart`
- `lib/core/network/api_client.dart`
- `lib/core/session/session_store.dart`
- `lib/core/session/session_controller.dart`
- `lib/core/result/app_result.dart`

Work sequence:
1. Replace the empty-base-URL silent configuration state with validated environment configuration and a visible non-production/unconfigured state.
2. Add secure token storage using a reviewed platform-backed storage package; migrate legacy `gapino_token` carefully without logging or exposing secrets.
3. Restore a session only after server validation; handle expired/revoked tokens, account switching and logout consistently.
4. Separate transport, session, API endpoint and local cache responsibilities.
5. Introduce typed network outcomes for offline, unauthorized, forbidden, validation, conflict, rate-limit and server failures.
6. Ensure no private cached data is displayed across account changes.
7. Do not mix PHP JWT and Supabase access-token formats; implement only the explicitly approved verifier/authority.

Acceptance criteria:
- No token is written to ordinary preferences after migration.
- Session restore validates server authority.
- Logout/revocation and account switching cannot leak the previous account's cache or outbox.
- Missing API configuration is explicit and cannot be mistaken for successful online operation.
- Secret/token values never appear in UI logs, diagnostics or crash reports.

Dependencies: WP-00; approved identity/session contract; separate package approval.

### WP-02 — Messaging integration and reliable offline outbox (P0)

**Existing files:**
- `lib/main.dart` — `MessagesPage`
- `lib/api_service.dart` — rooms, conversations, history, send and outbox methods
- `backend/public/index.php` — conversation/message routes
- `backend/database/schema.sql` — conversation/message tables
- `docs/MESSAGING_V1_API_AND_OFFLINE_OUTBOX_CONTRACT.md` — proposed endpoint, pagination, idempotency, authorization, error and offline queue contract

**Proposed new files:**
- `lib/features/messaging/data/message_repository.dart`
- `lib/features/messaging/domain/message.dart`
- `lib/features/messaging/domain/message_status.dart`
- `lib/features/messaging/presentation/messages_controller.dart`
- `lib/features/messaging/data/outbox_store.dart`

Work sequence:
1. Preserve the current Messaging navigation location and existing user-facing entry point.
2. Replace the local-only message list as the authoritative conversation view with repository-driven server history plus clearly distinguished local pending messages.
3. Add conversation list and selection backed by authenticated API data.
4. Connect direct conversation creation and room list to the existing API methods.
5. Make the outbox persist per-account ownership, client-generated idempotency IDs, retry state and last failure category.
6. Mark messages as pending, sending, sent, failed or blocked; never display a local queue write as server delivery.
7. Add bounded pagination/cursor support and stable ordering before long histories are enabled.
8. Add block/privacy authorization checks server-side for both conversation creation and every message read/send.
9. Keep attachment controls disabled until private media upload/download grants and server validation exist.
10. Add push, read receipts, typing and realtime only as separate provider-backed work after the core text flow is secure.

Backend work requiring separate schema/API design and approval:
- Message pagination and deterministic ordering.
- Idempotency conflict semantics and duplicate-safe retry.
- Membership checks for every room operation (current public-room-only history is not a group membership model).
- Block and privacy checks.
- Rate limits, abuse reporting hooks and audit events.

Acceptance criteria:
- Online send produces a server-confirmed message ID.
- Offline send is visibly pending and survives restart.
- Queue items are sent only for their original authenticated owner.
- Duplicate retry does not create duplicate messages.
- Expired session pauses sending without losing queued content.
- Account switch cannot send or reveal another account's queued messages.
- Private conversations are accessible only to members.
- Message pagination does not silently omit or duplicate records.

### WP-03 — Profile, privacy, discovery and YOU & ME (P1)

**Existing files:**
- `lib/main.dart` — `ProfilePage`, `DiscoveryPage`
- `lib/features/you_and_me_page.dart`
- `lib/api_service.dart` — current phone lookup method
- `backend/public/index.php` — user lookup route

**Proposed new files:**
- `lib/features/profile/data/profile_repository.dart`
- `lib/features/profile/domain/profile.dart`
- `lib/features/social/data/social_repository.dart`
- `lib/features/social/domain/social_relationship.dart`
- `lib/features/social/domain/story.dart`
- `lib/features/social/presentation/social_controller.dart`

Work sequence:
1. Preserve YOU & ME's current navigation placement and visual identity.
2. Separate editable local drafts from server-confirmed profile data.
3. Add authenticated profile read/update and field-level privacy settings.
4. Replace sample people and hard-coded counts with server-backed, privacy-filtered discovery.
5. Implement follow/unfollow as server-authoritative idempotent operations.
6. Apply block precedence consistently to lookup, profile visibility, follows, messages, stories and notifications.
7. Keep stories local drafts until media/text publishing, expiry, audience controls and moderation are implemented.
8. Do not label local live-broadcast preference controls as a live-streaming service.
9. Add feed, reactions, comments and story viewers only after server-side privacy and moderation foundations are approved.

Acceptance criteria:
- No sample user appears as a real registered account.
- Profile and follow state persist across devices through the approved server.
- Private fields are not exposed through discovery or phone lookup.
- Block/unblock behavior is consistent across all social entry points.
- Story audience settings are enforced server-side, not only stored locally.

### WP-04 — Groups, channels, public pages and moderation (P1)

**Existing files:**
- `lib/main.dart` — group tab within `MessagesPage`
- `lib/api_service.dart` — current rooms methods
- `backend/public/index.php` — simple room routes
- `backend/database/schema.sql` — rooms table

**Proposed new files:**
- `lib/features/communities/data/community_repository.dart`
- `lib/features/communities/domain/community.dart`
- `lib/features/communities/domain/membership.dart`
- `lib/features/communities/presentation/community_controller.dart`

Work sequence:
1. Replace sample group cards with explicit empty/loading/error states until backed by server records.
2. Define group/channel/page types and visibility rules.
3. Add membership, invitations, roles, owner transfer, bans, mute and archive lifecycle.
4. Enforce membership and role capabilities on every API operation.
5. Add posts/comments/reactions only after moderation and report lifecycle are connected.
6. Preserve current Messaging and YOU & ME placement; this work does not authorize menu rearrangement.

Acceptance criteria: membership and role permissions are server-authoritative; private community data cannot be retrieved by non-members; owner transfer and recovery have auditable paths.

### WP-05 — Gold, wallet, store, rewards and advertising (P0 before real-money use)

**Existing files:**
- `lib/main.dart` — Gold, local balance, cosmetics, rewards and `AdCenterPage`
- `backend/public/index.php` — subscription and checkout placeholder
- `backend/database/schema.sql` — subscriptions, payment orders and reports
- Existing Gold/commerce and marketplace delivery contracts

**Proposed new files:**
- `lib/features/wallet/data/wallet_repository.dart`
- `lib/features/wallet/domain/wallet_balance.dart`
- `lib/features/store/data/store_repository.dart`
- `lib/features/advertising/data/campaign_repository.dart`

Work sequence:
1. Keep local coin balance and cosmetics clearly marked as local/preview until server ledger exists.
2. Approve one canonical wallet and entitlement authority; reconcile PHP and Supabase models before implementing either.
3. Implement an append-only, server-authoritative ledger with integer minor units, idempotency, transactional locking and reconciliation.
4. Add catalogue/SKU and entitlement validation.
5. Implement Bazaar/Myket/Google Play receipt verification only after merchant/provider and legal requirements are confirmed.
6. Add order lifecycle, refunds, subscription renewals and cancellation.
7. Keep checkout unavailable while backend returns 501.
8. Keep advertising forms as local drafts until advertiser identity, campaign moderation, billing, placement and delivery are integrated.
9. Validate rewarded ad callbacks server-side before granting rewards.

Acceptance criteria:
- Client cannot mint, alter or spend authoritative Gold locally.
- Duplicate purchase/reward callbacks cannot double-credit.
- Refund and subscription revocation update entitlements consistently.
- Campaign draft, submitted, approved, scheduled, active, paused and rejected states are distinct.
- No ad is described as published until server confirmation.

### WP-06 — Games, progression and competitive integrity (P1)

**Existing files:**
- `lib/games/mind_arena.dart`
- `lib/main.dart` — `GameProgress`, `GameScore`, checkpoints and local Gold hooks

**Proposed new files:**
- `lib/features/games/data/game_progress_repository.dart`
- `lib/features/games/domain/game_progress.dart`
- `lib/features/games/domain/score_submission.dart`
- `lib/features/games/presentation/game_progress_controller.dart`

Work sequence:
1. Preserve offline Mind Room and Brain Arena play.
2. Separate local practice progress from server-verified scores and rewards.
3. Keep the current simulated opponent explicitly labelled as a practice opponent.
4. Define question bank versioning, content provenance, answer validation and correction workflow.
5. Add server score submission only for explicitly online competitions.
6. Validate score events and reward grants server-side; never trust a client-submitted Gold amount.
7. Add leaderboards only after anti-abuse, privacy, moderation and account identity are ready.
8. Reconcile README question-count claims with the actual bank and generated question types before marketing claims.

Acceptance criteria:
- Offline games remain playable without network.
- Online score/reward cannot be forged by editing local preferences.
- Local practice and competitive records are never conflated.
- Question-bank counts and content categories are documented accurately.

### WP-07 — Notifications, media and realtime (P1/P2)

**Proposed new files:**
- `lib/core/notifications/notification_preferences.dart`
- `lib/core/notifications/device_registration_repository.dart`
- `lib/core/media/media_repository.dart`
- `lib/core/realtime/realtime_gateway.dart`

Prerequisites:
- Approved push provider, object storage and realtime/signaling providers.
- Device registration, consent, revocation and notification preference contracts.
- Private media authorization and signed grant lifecycle.
- Upload limits, malware/content moderation and deletion lifecycle.

Do not add push/media/realtime UI controls that imply a connected provider until server registration and provider delivery are confirmed.

### WP-08 — UX, accessibility, performance and release evidence (final gate)

**Existing files:**
- `lib/main.dart`
- `lib/widgets/gapino_visual_background.dart`
- `pubspec.yaml`
- `android/` platform source and launcher assets
- Existing UX/accessibility and release evidence contracts

Work sequence:
1. Consolidate page-level loading, empty, offline, stale, permission, error and success states.
2. Verify RTL, text scaling, touch target size, screen reader semantics and keyboard/focus behavior.
3. Preserve reduced-motion preference and ensure animated background does not obscure controls or reduce readability.
4. Review image assets and generated launcher icon visually on device.
5. Validate package metadata, app signing, privacy disclosures, permissions and store listing.
6. Only after explicit authorization, execute a single planned verification cycle and capture evidence for each release gate.
7. Keep release status blocked until identity, privacy, messaging, financial integrity, support, infrastructure, backup and rollback evidence are accepted.

Acceptance criteria: signed evidence register, reproducible artifact provenance, approved go/no-go decision and documented rollback plan.

## 4. Dependency order

```text
WP-00 Architecture and data ownership
  └── WP-01 Client config and secure session
        ├── WP-02 Messaging and offline outbox
        ├── WP-03 Profile, privacy, discovery and YOU & ME
        │     └── WP-04 Groups, channels and public pages
        ├── WP-05 Wallet, store and advertising
        └── WP-06 Game progression and competitive integrity
              └── WP-07 Push, media and realtime (provider-dependent)
                    └── WP-08 Accessibility, performance and release evidence
```

The ordering is logical dependency, not a claim that each work package has started or passed.

## 5. Cross-cutting engineering rules

- Keep UI widgets thin; repositories own data access; controllers own feature state.
- Keep server-confirmed, local draft, pending outbox and sample/demo data distinct in both model and UI.
- Use typed IDs and explicit ownership on cached/private data.
- Every mutating network operation needs idempotency and defined retry semantics.
- Every private read/write needs server-side authorization; client-side visibility is not security.
- Avoid putting credentials, OTPs, JWTs or private message bodies in logs.
- All destructive account/data operations need confirmation, auditability and recovery/retention rules.
- New package/provider choices require review of maintenance, platform support, privacy, licensing and operational cost.
- Keep Persian RTL and current approved navigation positions intact.
- Never claim provider connectivity, delivery, purchase, synchronization or release readiness without direct evidence.

## 6. Immediate next implementation-ready task (after owner approval)

The first code package should be WP-01, but only after WP-00's identity/session authority is formally approved. The first implementation PR should be narrowly scoped to client configuration, secure session storage and session lifecycle; it should not simultaneously rewrite messaging, Gold or social features. This reduces the risk of mixing multiple account authorities or corrupting locally stored user state.

## 7. Explicit non-actions in this planning change

This document does not modify Flutter/PHP source, dependencies, assets, database schema, Auth, RLS, Storage, providers, workflows or production settings. No tests, analysis, PHP/Composer, app execution, SQL, build, workflow dispatch, deployment or store submission was performed. The existing execution hold remains in force.
