# Gapino — Consolidated Functional Remediation Map

Date: 2026-12-26
Branch: design/no-ci-completion
Method: documentation-only synthesis of existing static audits and current source excerpts re-read for notifications and profile behavior.

## Purpose and scope

This document consolidates outstanding functional dependencies across identity, messaging/media, social features, notifications, privacy, support/moderation, monetization and games. It is a planning map, not an implementation or production-readiness certification.

The approved placement of Messaging, YOU & ME and related destinations is accepted as already addressed in the newer design. This map does not propose moving, deleting or renaming those destinations. Navigation placement and service functionality are tracked separately.

The owner's hold remains in force: no tests, app execution, Flutter analysis, PHP/Composer commands, APK/AAB builds, workflow dispatches, database writes/migrations, Supabase policy changes, Auth/SMS changes, deployments or production-data changes.

## Source audit references

- docs/STATIC_AUTHENTICATION_AND_SESSION_INTEGRATION_AUDIT.md
- docs/SESSION_TOKEN_AND_OFFLINE_OUTBOX_REVIEW.md
- docs/STATIC_MESSAGING_GROUPS_AND_OFFLINE_SYNC_AUDIT.md
- docs/MEDIA_ATTACHMENTS_AND_GROUPS_STATIC_REVIEW.md
- docs/SOCIAL_DISCOVERY_FOLLOW_STORIES_AND_LIVE_PRIVACY_AUDIT.md
- docs/PROFILE_PRIVACY_AND_DISCOVERABILITY_REVIEW.md
- docs/SETTINGS_NOTIFICATIONS_AND_AD_DRAFTS_REVIEW.md
- docs/SUPPORT_HELP_AND_MODERATION_ENTRYPOINT_AUDIT.md
- docs/ADVERTISING_STORE_GOLD_AND_PAYMENT_READINESS_AUDIT.md
- docs/GAMES_SCORING_PROGRESS_AND_REWARD_INTEGRATION_AUDIT.md
- docs/NAVIGATION_VISUAL_ACCESSIBILITY_AND_UI_READINESS_AUDIT.md
- docs/LIVE_GOLD_LEDGER_CONSTRAINT_AND_RPC_ACL_AUDIT.md

## Consolidated dependency order

### Gate 0 — Product decisions and deployment facts

Before code changes, confirm the identity source of truth (PHP, Supabase Auth, or a formally designed bridge), deployed backend environment, domain/TLS, database ownership, SMS provider, push provider, Storage project, payment provider and operational ownership. Repository code and schema are not proof that these services are deployed or configured.

Exit evidence: approved architecture decision, environment inventory, provider ownership and secrets-management plan. No secrets should be committed to the repository or embedded in the mobile app.

### Gate 1 — Identity, account lifecycle and sessions

1. Establish one canonical account identity and a verified PHP/Supabase mapping contract.
2. Complete OTP delivery and failure/retry semantics with rate limits and anti-enumeration behavior.
3. Replace ordinary SharedPreferences token storage with an appropriate secure-storage design.
4. Add server-side session identifiers, expiry, revocation and logout semantics; validate token issuer/audience/purpose where applicable.
5. Make startup restoration validate the remote session rather than trusting a cached token/user pair.
6. Define account linking, recovery, conflict handling and re-authentication for sensitive actions.

Exit evidence: documented trust boundaries, server-enforced revocation, recovery and account-switch behavior, and security review. Do not activate downstream account-owned features before this gate.

### Gate 2 — Privacy, profile and block enforcement

1. Separate public profile fields from private account/security fields.
2. Define profile visibility, avatar/bio audience and phone discoverability consent.
3. Unify profile validation limits across all editors and enforce them server-side.
4. Add authenticated profile read/update contracts and clear local-draft versus server-confirmed states.
5. Implement a server-side block graph and enforce it consistently across lookup, discovery, conversations, messaging and content access.
6. Define account export, deletion, retention exceptions, backup lifecycle and device-cache cleanup.

Exit evidence: privacy defaults and consent are documented; server authorization is authoritative; local UI cannot override access rules.

### Gate 3 — Messaging, media and offline delivery

1. Keep the existing Messaging destination and its approved placement.
2. Complete inbox/conversation discovery and stable cursor pagination with deterministic ordering.
3. Define message status, read/delivery receipts, duplicate handling and realtime/polling strategy.
4. Complete the identity bridge before any client access to private Supabase Storage.
5. Define attachment metadata, size/type limits, object ownership, upload lifecycle, signed-URL authorization and cleanup.
6. Extend the offline outbox to track upload and message-delivery states separately, with bounded retry/backoff, retention, account isolation and reliable persistence checks.
7. Enforce conversation membership and block relationships on every read/write.

Exit evidence: server-authorized text/media paths, duplicate-safe synchronization, pagination and account-switch isolation. Never expose service-role credentials or make private buckets public.

### Gate 4 — YOU & ME and social services

1. Keep YOU & ME and its approved placement.
2. Replace sample people/metrics with authenticated, paginated discovery records when the social API is ready; retain clear sample labels until then.
3. Implement server-backed follow/unfollow semantics, including private accounts, block precedence, idempotency and counts.
4. Define published story lifecycle, expiry, audience, reporting and deletion; distinguish local drafts from server-published stories.
5. Treat live audience/comment controls as local preferences until a streaming provider and server-side audience enforcement exist.
6. Centralize profile editing/validation so all profile entry points use the same rules.

Exit evidence: social relationships and content are account-scoped and server-authorized; local preview controls never imply actual publication or privacy enforcement.

### Gate 5 — Notifications and user preferences

1. Preserve sound and motion as device-local preferences unless a clear cross-device requirement is approved.
2. Keep the reduced-motion control available and ensure it applies consistently to animation and transitions.
3. Separate local notification UI preference from actual OS permission and server push preference.
4. When push is introduced, obtain explicit platform permission and category-level consent, register per-device tokens, handle token rotation/revocation, and remove tokens on logout/account deletion.
5. Define notification categories, quiet hours, privacy-safe lock-screen content and account/device synchronization rules.

Exit evidence: a push provider and server token lifecycle are operational; OS permission and user consent are respected. A default local boolean is not consent.

### Gate 6 — Reporting, moderation and support

1. Implement report actions at relevant profile/content/message surfaces with target type/ID, reason, context limits, duplicate handling and private receipt.
2. Enforce block relationships before expanding social discovery or private messaging.
3. Add moderator-only queue access with server-side role checks, least privilege and immutable decision/audit history.
4. Define evidence access, appeals, reversal, escalation and staff accountability.
5. Add a private support request/inbox lifecycle with ownership, status, response history and retention.
6. Add account export/deletion/privacy request workflows only after cross-system retention semantics are defined.

Exit evidence: report intake, moderation authorization and support workflows are real server operations. Locked management notices remain honest placeholders until then.

### Gate 7 — Gold, store, advertising and games

1. Choose one financial source of truth and complete identity alignment.
2. Resolve wallet locking, idempotency payload binding, reward-claim/ledger linkage, zero-price semantics and replay behavior before connecting the app.
3. Add verified payment callbacks, reconciliation and refund lifecycle before enabling checkout.
4. Implement advertiser ownership, campaign submission/review, prohibited-content controls, billing and measurement before presenting ads as publishable.
5. Validate game score inputs and define metric semantics; make progress/rewards account-bound and idempotent.
6. Keep local opponent simulations distinct from real multiplayer and do not imply a live competitive service.

Exit evidence: server-authoritative balances/rewards, verified payment events, moderated campaign lifecycle and auditable game progress.

### Gate 8 — Accessibility, performance and release verification

Only after the owner explicitly lifts the verification hold:
1. Review RTL, scaling, contrast, semantics, focus order and touch targets.
2. Profile particle/overlay animation and reduce duplicated painting/controllers without weakening the approved visual identity.
3. Run authorized static checks, unit/integration/security tests and device-level checks.
4. Verify signing, privacy disclosures, store assets, crash reporting, monitoring, rollback and staged release.
5. Build and distribute APK/AAB only with explicit authorization.

Exit evidence: reproducible CI/device evidence, security/privacy review and a release checklist signed off by the owner.

## Immediate implementation priorities once authorized

The safest first implementation tranche is identity/session contract and secure token storage; server-enforced block and profile/privacy contracts; messaging inbox/pagination and attachment authorization; social follow/discovery and published-story contracts; push notification token lifecycle; reporting/support and moderation; Gold/payment/advertising and game progression; then final UI/performance/accessibility and release QA.

Do not parallelize dependent implementation across unresolved identity or authorization boundaries. Independent documentation and non-invasive design work can continue, but database and production changes require separate explicit approval.

## Status and evidence boundary

This file is a synthesis of static reports and source excerpts. It does not claim that any integration has been implemented, tested, deployed or verified at runtime. No source code, assets, database object/data, Supabase setting, Auth/SMS configuration, workflow, app, test, analysis, PHP/Composer command, migration, RPC, deployment or build was changed or run for this synthesis. The main branch remains outside the work scope.
