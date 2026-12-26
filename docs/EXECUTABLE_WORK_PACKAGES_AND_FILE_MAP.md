# Gapino — Executable Work Packages and File Ownership Map

Date: 2026-12-26
Branch: design/no-ci-completion
Type: implementation planning only; no code or service changes.

## Product and workflow constraints

- Preserve the approved placement and current design of Messaging, YOU & ME and related destinations. This document does not authorize navigation redesign.
- Keep the current red/white/gold visual identity, branded background, motion controls and creator credit.
- The owner’s hold is active: no Flutter tests, Flutter analysis, app execution, PHP/Composer execution, APK/AAB build, workflow dispatch, database write/migration, Supabase policy/ACL change, Auth/SMS configuration, deployment or production-data operation.
- Work stays on design/no-ci-completion. Do not change main.
- A package is not complete merely because its UI or client method exists. Record source implementation, server implementation, service configuration and runtime verification as separate evidence.

## Package A — Identity and session foundation (first implementation package after authorization)

Primary files:
- lib/main.dart
- lib/api_service.dart
- backend/public/index.php
- backend/database/schema.sql
- backend/database/migrations/001_add_supabase_identity_mapping.sql
- backend/README.md
- docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md
- docs/ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION_DESIGN.md
- docs/AUTH_API_LINKING_ENDPOINT_CONTRACT.md
- docs/ACCOUNT_LINK_RECOVERY_AND_CONFLICT_POLICY.md

Tasks:
1. Follow the accepted PHP-first Phase 1 sequence; keep the long-term canonical identity decision open until deployment facts are confirmed, and document the PHP/Supabase trust boundary.
2. Design secure token storage and server-validated startup restoration.
3. Specify server-side session IDs, revocation, expiry, logout and account switching.
4. Repair OTP delivery/consumption failure boundaries and rate-limit behavior.
5. Define account linking, collision and recovery semantics before adding UI activation.

Dependencies: accepted PHP-first Phase 1 sequencing; confirmed deployment facts, SMS ownership and secrets handling; separate approval for all code, database and provider changes.

Acceptance evidence:
- one canonical subject identifier across services;
- no ordinary-preference token trust;
- remote session validation and revocation contract;
- OTP failure/retry behavior documented;
- account linking and recovery threat model reviewed.

Do not run migrations or alter Auth/SMS settings under the current hold.

## Package B — Profile, privacy and blocking

Primary files:
- lib/main.dart (ProfilePage and profile entry points)
- lib/features/you_and_me_page.dart
- lib/api_service.dart
- backend/public/index.php
- backend/database/schema.sql
- docs/PROFILE_PRIVACY_AND_DISCOVERABILITY_REVIEW.md
- docs/REPORTING_BLOCKING_AND_MODERATION_STATIC_REVIEW.md

Tasks:
1. Centralize profile field validation so every editor shares the same limits.
2. Separate public display fields from private account/security attributes.
3. Define profile visibility and phone discoverability consent.
4. Add server-backed profile read/update contracts after Package A.
5. Add server-side user block/unblock and enforce bilateral checks in discovery, conversation creation, message send/read and profile access.
6. Define account export/deletion, retention and local cache cleanup.

Acceptance evidence:
- server is authoritative for visibility and block checks;
- local edits clearly distinguish drafts from confirmed saves;
- account switching does not leak cached profile or social data;
- export/deletion/retention behavior is documented.

## Package C — Messaging, inbox, attachments and offline delivery

Primary files:
- lib/main.dart (MessagesPage and message entry points)
- lib/api_service.dart
- backend/public/index.php
- backend/database/schema.sql
- docs/STATIC_MESSAGING_GROUPS_AND_OFFLINE_SYNC_AUDIT.md
- docs/MEDIA_ATTACHMENTS_AND_GROUPS_STATIC_REVIEW.md
- docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md
- docs/STORAGE_INTEGRATION.md

Tasks:
1. Preserve the current Messaging route and visual layout.
2. Wire the active message UI to the authenticated service only after Package A.
3. Add inbox/conversation listing, stable cursor pagination and explicit message states.
4. Harden outbox persistence, account isolation, retry/backoff, retention and logout cleanup.
5. Define attachment metadata, upload state, private object ownership and signed retrieval.
6. Implement membership and block enforcement for every message operation.
7. Add realtime or a documented polling strategy and delivery/read receipts.

Acceptance evidence:
- server-authorized inbox and message operations;
- idempotent delivery and deterministic pagination;
- bounded retry behavior that does not permanently block unrelated messages;
- private attachment access and cleanup;
- account-switch and logout isolation.

Do not make Storage buckets public or put service-role credentials in the app.

## Package D — YOU & ME and social publishing

Primary files:
- lib/features/you_and_me_page.dart
- lib/main.dart (profile and discovery integration points)
- lib/api_service.dart
- backend/public/index.php
- backend/database/schema.sql
- docs/SOCIAL_DISCOVERY_FOLLOW_STORIES_AND_LIVE_PRIVACY_AUDIT.md
- docs/PROFILE_PRIVACY_AND_DISCOVERABILITY_REVIEW.md

Tasks:
1. Preserve YOU & ME's approved location and current design.
2. Replace sample discovery data with paginated server results when APIs are ready.
3. Add server-backed follow/unfollow with private-account, block, idempotency and count semantics.
4. Distinguish local story drafts from published stories.
5. Define story audience, expiry, moderation, deletion and media attachment policy.
6. Keep live controls explicitly preview/local until streaming and audience enforcement exist.

Acceptance evidence:
- discovery data is not mistaken for real users while still sample content;
- follow state and counts come from the server;
- story publication and audience are enforced server-side;
- block/privacy rules apply to all social surfaces.

## Package E — Notifications and preferences

Primary files:
- lib/main.dart (SettingsPage)
- lib/api_service.dart
- pubspec.yaml
- backend/public/index.php
- backend/database/schema.sql
- docs/SETTINGS_NOTIFICATIONS_AND_AD_DRAFTS_REVIEW.md

Tasks:
1. Keep sound and reduced-motion as device-local preferences unless cross-device sync is explicitly approved.
2. Separate app preference from Android notification permission and server push consent.
3. Select push provider and define device-token registration, rotation and revocation.
4. Define notification categories, quiet hours and lock-screen privacy.
5. Remove device tokens on logout and account deletion.

Acceptance evidence:
- explicit OS permission and category consent;
- server-managed device token lifecycle;
- no claim that a local switch alone enables or disables server delivery.

## Package F — Reporting, moderation and support

Primary files:
- lib/main.dart (help, report entry points and management pages)
- lib/api_service.dart
- backend/public/index.php
- backend/database/schema.sql
- docs/SUPPORT_HELP_AND_MODERATION_ENTRYPOINT_AUDIT.md
- docs/REPORTING_BLOCKING_AND_MODERATION_STATIC_REVIEW.md

Tasks:
1. Add report intake from relevant profile, message and content surfaces.
2. Add private moderator queue with server-side role enforcement.
3. Add immutable moderation decisions, audit trail, appeal and escalation.
4. Add support ticket/contact lifecycle with status and response history.
5. Keep management controls visibly disabled until backed by authorized server operations.

Dependencies: Package A identity, Package B block enforcement, and approved moderator roles.

Acceptance evidence:
- report receipt and status are server-backed;
- moderators cannot elevate their own permissions through client flags;
- private evidence is access-controlled and audited;
- support requests have clear ownership and retention.

## Package G — Gold, store, advertising and game progression

Primary files:
- lib/main.dart (Gold/store/ad UI)
- lib/games/mind_arena.dart
- lib/api_service.dart
- backend/public/index.php
- backend/database/schema.sql
- docs/LIVE_GOLD_LEDGER_CONSTRAINT_AND_RPC_ACL_AUDIT.md
- docs/ADVERTISING_STORE_GOLD_AND_PAYMENT_READINESS_AUDIT.md
- docs/GAMES_SCORING_PROGRESS_AND_REWARD_INTEGRATION_AUDIT.md

Tasks:
1. Select the single financial source of truth and align it with Package A identity.
2. Correct ledger locking, payload-bound idempotency, reward-to-ledger linkage and zero-price item semantics.
3. Add verified payment callbacks, reconciliation, refund and provider-event idempotency before enabling checkout.
4. Add advertiser ownership, campaign submission, review, moderation, billing and measurement.
5. Define game metric semantics, validate score boundaries and make progress/rewards account-bound.
6. Keep local opponent simulation clearly distinct from real multiplayer.

Acceptance evidence:
- balances and rewards are server-authoritative;
- every financial action is replay-safe and auditable;
- payment events are signature-verified and reconciled;
- campaigns have moderation and billing lifecycle;
- game progress is consistent across devices and account sessions.

## Package H — Visual system, accessibility and release verification

Primary files:
- lib/main.dart
- lib/widgets/gapino_visual_background.dart
- assets/*
- pubspec.yaml
- .github/workflows/build-apk.yml
- docs/NAVIGATION_VISUAL_ACCESSIBILITY_AND_UI_READINESS_AUDIT.md
- docs/VISUAL_ANIMATION_PERFORMANCE_STATIC_REVIEW.md

Tasks:
1. Preserve the accepted navigation design and branded visual language.
2. Resolve duplicate ambient-light painting and inactive-route animation only after implementation approval.
3. Review RTL, text scaling, contrast, semantics, focus order and touch targets.
4. Verify launcher/splash assets and responsive behavior.
5. Only after the owner lifts the hold, run authorized analysis, tests, device profiling and release builds.

Acceptance evidence:
- accessible layouts across supported sizes;
- reduced-motion behavior remains functional;
- animation performance is measured on representative devices;
- CI, tests, signing and store preparation are evidenced, not assumed.

## Suggested execution order

A (identity/session) → B (profile/privacy/blocking) → C (messaging/media) and D (social) → E (push) → F (moderation/support) → G (financial/game services) → H (accessibility/release).

Packages C and D can be designed in parallel, but their account and authorization implementation must wait for A and B. Package E's local preferences may remain independent; actual push delivery waits for A. Financial writes and production database work require separate explicit approval.

## Current work allowed without lifting the hold

- Static source inspection and documentation reconciliation.
- File ownership mapping and API contract drafting.
- Identifying conflicting local validation rules and sample/placeholder labels.
- Reviewing workflow path filters before documentation-only commits.

No runtime or service action is implied by this plan.
