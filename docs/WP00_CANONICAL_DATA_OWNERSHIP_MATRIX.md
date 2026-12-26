# Gapino — WP-00 Canonical Data Ownership Matrix

Date: 2026-12-26
Branch: design/no-ci-completion
Status: architecture proposal aligned to the accepted PHP-first Phase 1 sequence; unresolved choices require owner approval. Documentation only; no implementation authorized.

## 1. Governing rules

This matrix assigns one authoritative writer for each Gapino data domain, distinguishes authoritative records from device-local drafts/caches, and identifies unresolved long-term ownership.

1. One authoritative writer per domain. Never dual-write the same business fact to PHP and Supabase.
2. Flutter is a client, not an authority for identity, permissions, financial balances, entitlements, moderation outcomes, delivery receipts or competitive rewards.
3. PHP-issued HS256 tokens and Supabase Auth access tokens are different credentials. Never forward one to a service expecting the other.
4. Supabase Auth, Database, Storage and Realtime are not implicitly active because a schema, bucket, migration or package exists.
5. A cache, local draft, offline outbox or read projection must be labelled and must not be presented as server-confirmed state.
6. Cross-system projections require a named owner, stable ID, version/event, idempotency, lag semantics, deletion propagation, reconciliation and rollback.
7. No real account, financial, message or user-generated data may be migrated or duplicated without a separately approved plan and verified backup.

## 2. Phase 1 identity foundation

| Concept | Phase 1 rule | Later bridge rule |
|---|---|---|
| Gapino account ID | PHP account ID is the application identity for PHP-owned Phase 1 records, subject to deployment/database confirmation | Keep a stable internal Gapino account ID even if Supabase Auth later becomes the login authority |
| Phone number | Mutable login/contact attribute; normalize and verify server-side | Never use phone text as a cross-system primary key or automatic linking proof |
| PHP session | PHP session service owns PHP API credential issuance, validation and revocation | Keep PHP and Supabase sessions distinct during any compatibility window |
| Supabase subject | No implied mapping in Phase 1 | Unique server-verified mapping to one Gapino account only after dual-proof linking |
| Roles and staff status | Derived from server-controlled records and authorization rules | Never accept client role flags or user-supplied account IDs as authority |
| Account recovery | PHP support/recovery contract for PHP-first phase | Cross-provider recovery must prove control of both identities or follow audited manual recovery |

The PHP API is a development foundation, not production-approved. This matrix does not authorize activating login until deployment, SMS, OTP atomicity, revocable sessions, secure client storage, monitoring and rollback gates pass.

## 3. Canonical domain ownership matrix

| Domain / record | Phase 1 authoritative writer | Flutter may hold | Supabase role in Phase 1 | Migration / consistency rule |
|---|---|---|---|---|
| Account identity and phone verification | PHP auth/account service | Minimal display snapshot; approved secure session credential | No competing Auth identity assumed | Future subject mapping must be unique and dual-proof; no phone-string auto-link |
| Session issuance, expiry and revocation | PHP session service | Secure credential and non-authoritative session UI state | Separate, inactive for PHP login | Server validates each restore; local logout is not confirmed remote revocation |
| Profile and profile privacy | PHP profile service once endpoints/schema are approved; current local fields remain drafts | Editable draft and cache | No duplicate profile writer | Field-level privacy, revision and conflict policy required before syncing |
| Block, mute and relationship safety state | PHP authorization/social service | Read cache for display only | No independent block truth | Enforce on lookup, messages, group membership, stories and notifications |
| Direct conversations and text messages | PHP API + its selected PostgreSQL database | Drafts, owner-bound offline outbox, local cache | No duplicate message store | PHP validates actor from session, membership and block rules; idempotency and cursor pagination required |
| Groups, channels, communities, public pages and memberships | PHP API/database after membership and role model exists; current room primitive is insufficient | Cached authorized views and pending drafts | No duplicate membership or role truth | Separate group/channel/page semantics; membership, role, owner transfer, bans and moderation are server-derived |
| Posts, comments, reactions and follows | PHP social service after implementation; current YOU & ME examples/follows remain local preview | Drafts and read cache | No second social graph | Stable account IDs, privacy filtering, block precedence, idempotent mutations and moderation required |
| Stories and live-session metadata | PHP social/live orchestration service if approved and implemented | Local story drafts and ephemeral UI state | No duplicate story/session state | Media bytes are separate; audience, expiry, consent and moderation enforced server-side |
| Message attachments and user media binaries | No production authority selected; unavailable/preview until media service, identity bridge and private authorization are approved | Local upload queue metadata only; no public permanent URL | Supabase Storage is a candidate private object store only after verified Supabase identity exists | Choose one object store and one metadata owner; short-lived grants, access checks, deletion lifecycle and content review required |
| Media metadata and attachment references | PHP message/media API for PHP-owned messages; exact schema/API still required | Local pending references | Supabase may store bytes only after separate approval | Object path/public URL is not authorization; avoid split ownership of metadata |
| Notification preferences and inbox | PHP API/database after durable endpoints exist; current SharedPreferences values are local preferences only | OS permission state, local presentation cache | No competing preference/inbox writer | Separate OS permission, product preference, device registration and delivery status |
| Device registrations and push tokens | PHP notification/device service after provider approval | Current device token only as transport input | Provider is delivery adapter, not identity authority | Register, rotate and revoke per device; provider receipt is not account truth |
| Presence, typing and realtime ephemeral state | No provider/authority selected; unavailable until realtime provider and identity bridge are approved | Ephemeral UI state only | Supabase Realtime is not active by assumption | Ephemeral TTL; no durable business truth; enforce auth/privacy on subscriptions |
| Gold wallet balance and ledger | UNRESOLVED: PHP ledger versus Supabase ledger | Display cache only | Existing Supabase wallet schema is a candidate, not an integrated ledger | One append-only ledger, integer units, idempotency, transactional locking, audit and reconciliation |
| Purchases, orders, subscriptions and refunds | PHP payment/order service is the repository foundation, but checkout is 501 and not operational | Checkout UI state and receipts as untrusted evidence | No second order/entitlement writer | One order state machine; verify merchant receipts server-side; refunds/revocations reconcile to ledger |
| Store catalogue and user entitlements | UNRESOLVED; must match selected wallet/commerce authority | Read cache | Supabase store tables are candidate schema only | Stable SKU/entitlement IDs; exactly one grant/revoke authority; never infer ownership from UI |
| Reward claims and advertising rewards | UNRESOLVED; align with chosen wallet ledger; server-side verification required | Ad/reward interaction state only | Supabase reward tables are candidate schema only | One idempotent claim/credit path; provider callback verified server-side; no client-minted Gold |
| Advertiser identity, campaigns, approvals and billing | PHP moderation/advertising service after implementation and provider/legal approval | Draft form and status cache | No campaign authority by assumption | Staff approval, campaign state, billing and ad delivery are server-authoritative; ads clearly labelled and age/privacy appropriate |
| Offline game progress and practice scores | Device-local for offline practice | Local progress and checkpoints | No required Supabase write | Clearly label local-only; future sync must not treat local score as competitive proof |
| Competitive scores, leaderboards and valuable rewards | Server-authoritative game service after anti-cheat, account identity and reward ledger are approved | Submission request and display cache | No duplicate score authority | Validate events/session/question version server-side; rewards use the one selected ledger |
| Support tickets, reports and appeals | PHP support/moderation service after workflow implementation | Draft report and status cache | No parallel moderation truth | Immutable audit trail, scoped staff RBAC, evidence retention and appeal lifecycle |
| Staff roles, moderation actions and audit events | Restricted PHP operations service after RBAC implementation | No authoritative staff privilege | No client-side staff authority | Dual control for sensitive actions; immutable audit; is_admin alone is not a full staff permission model |
| Operational telemetry and security logs | Restricted infrastructure/operations systems; owner/provider to be confirmed | Redacted diagnostics only | No client write to privileged audit store | Never log OTP, JWT, refresh token, signing secret or private message body |

## 4. Explicit Phase 1 source-of-truth decisions

### PHP-owned application domains

Subject to A0 deployment verification and A1 security hardening, PHP is the first planned authority for:
- account/session operations;
- profile/privacy and block enforcement;
- direct conversations and text messages;
- groups and memberships once their server model exists;
- support/moderation workflows once their server model exists;
- notification preferences/device registry once implemented;
- order/subscription records as the existing PHP commerce foundation, without claiming checkout is operational.

The current schema/routes do not yet implement all these target capabilities. “Planned PHP owner” does not mean “implemented”.

### Supabase domains

During PHP-first Phase 1:
- Supabase Auth is not silently activated as a second login authority.
- Supabase Database tables are not written alongside PHP-owned records.
- Supabase Storage remains private and unavailable to the PHP-token client until a separately approved trusted identity bridge and access policy exist.
- Supabase Realtime is not used with the PHP JWT.
- Existing Supabase wallet/reward/store structures remain candidate designs only until the single commerce owner is explicitly chosen.

### Flutter-local domains

Flutter may own:
- offline practice progress and checkpoints;
- unsent message drafts and a bounded, account-scoped outbox;
- unsent story/ad/report drafts;
- UI preferences and presentation cache;
- temporary upload progress and ephemeral interface state.

Flutter-local state must never mint authoritative Gold, payment status, entitlement, moderation decisions, membership roles, server delivery receipts or competitive ranking.

## 5. Unresolved owner decisions

1. **Gold/commerce owner:** PHP ledger versus Supabase ledger/RPC. Select exactly one before real Gold, purchase, reward or refund activation.
2. **Media topology:** Supabase Storage with a future verified Supabase session versus a PHP-authorized object-storage service. Choose one object store and one metadata owner.
3. **Long-term identity:** retain PHP identity across services or introduce Supabase Auth with a dual-proof bridge after deployment inventory.
4. **Profile/social ownership:** confirm PHP as long-term owner or approve a separately designed migration; do not dual-write.
5. **Game synchronization scope:** whether non-competitive progress is ever synced; competitive scores and valuable rewards must be server-validated regardless.
6. **Notifications/realtime providers:** select providers and operational owners before showing connected/online status.
7. **Data retention and deletion:** approve per-domain retention, export, erasure, legal hold and backup-expiry policy before user-data lifecycle operations.

Until approved, affected features remain local preview, unavailable or read-only as appropriate. Do not market them as connected production services.

## 6. Cross-domain event and projection contract

Any future read projection or event-driven integration must define:
- immutable event ID and stable Gapino account/domain IDs;
- event schema version and producer authority;
- idempotent consumer and retry/dead-letter behavior;
- ordering key and conflict-resolution rule;
- projection lag and stale-data UI state;
- deletion, block, privacy change and entitlement-revocation propagation;
- reconciliation query/report and discrepancy owner;
- retention, audit and rollback behavior.

A projection is never a second write authority. Avoid distributed dual-write from Flutter or synchronous writes to both databases.

## 7. Recommended implementation order after approval

1. A0 deployment/account/database/provider inventory and ownership sign-off.
2. A1 PHP OTP atomicity, session registry/revocation, route authorization and logging hardening.
3. A2 Flutter auth bootstrap, secure storage, server restore and account-scoped cache/outbox boundaries.
4. Profile/privacy/block and text messaging integration on the PHP authority.
5. Groups/membership/moderation and notification/device registry.
6. Explicit Gold/commerce owner decision before any real-value wallet/purchase/reward work.
7. Explicit media topology and identity bridge before attachments, private Storage or realtime.
8. Server-validated competitive game scores and rewards after identity and ledger gates.
9. Operational, accessibility and release evidence gates.

The no-test/no-build/no-execution hold remains active. Any later verification or rollout requires separate explicit authorization.

## 8. Source documents reconciled

- docs/WP00_AUTHORITY_AND_SESSION_DECISION_RECORD.md
- docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md
- docs/PHP_SUPABASE_FLUTTER_INTEGRATION_AND_DATA_OWNERSHIP_CONTRACT.md
- docs/MESSAGING_GROUPS_NOTIFICATIONS_AND_REALTIME_INTEGRATION_BLUEPRINT.md
- docs/MARKETPLACE_GOLD_PAYMENTS_REWARDS_AND_ADVERTISING_DELIVERY_BLUEPRINT.md
- docs/GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_CONTRACT.md
- docs/GAME_PROGRESS_AND_REWARD_STATIC_REVIEW.md
- docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md
- docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md

## 9. Explicit non-actions

This matrix is documentation only. No Flutter/PHP source, dependency, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, wallet, message, media object, production configuration or workflow was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; main remains untouched.
