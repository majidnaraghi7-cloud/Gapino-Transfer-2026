# Gapino — WP-10 File-by-File Implementation Runbook and Change-Control Plan

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only implementation runbook. No application, backend, database, provider, workflow or runtime change is authorized or performed.

## 1. Purpose

WP-10 turns WP-00 through WP-09 into a practical file-by-file runbook. It identifies the likely existing touchpoints, proposed new boundaries, order of edits, prerequisites, expected outputs, acceptance evidence and stop conditions.

This is not a promise that every listed path is currently present or that a feature is implemented. Before any future edit, fetch the exact current file and verify its contents on the approved branch. A proposed new file must not be created until its owning feature boundary and API contract are approved.

## 2. Change-control rules

The owner's hold remains active:
- no Flutter analyze/test, PHP/Composer, app execution, QA or device profiling;
- no APK/AAB build, workflow dispatch or release;
- no SQL, migrations, DDL/DML, RLS/grant/Auth/Storage/Realtime changes;
- no provider setup, secrets, production configuration, deployment or production-data operations.

For the current documentation-only phase:
- work only on `design/no-ci-completion`; keep `main` untouched;
- documentation-only commits must not alter paths watched by build workflows;
- inspect workflow triggers before each commit; never dispatch;
- do not claim a file was tested, compiled, deployed or operational based on static inspection;
- no percentage progress reporting;
- preserve the red/white/gold brand, approved G/crown/diamond logo, exact creator credit **Majid Naraghizadeh**, and approved primary navigation roles;
- preserve the existing Messaging and YOU & ME navigation placements exactly.

## 3. File ownership and change map

### 3.1 Shared foundation — WP-00/WP-01

| Order | Existing path | Intended responsibility | Change boundary |
|---|---|---|---|
| F01 | `lib/main.dart` | App composition, route/screen integration, session-aware dependency wiring | Reduce monolithic ownership gradually; preserve current routes and navigation |
| F02 | `lib/api_service.dart` | Legacy API compatibility during extraction | Keep public behavior stable; move transport/session/cache responsibilities behind adapters |
| F03 | `pubspec.yaml` | Flutter package declarations | Add packages only after platform/security review and explicit approval |
| F04 | `backend/public/index.php` | PHP route dispatch and HTTP boundary | Preserve legacy routes; add only approved, version-compatible handlers |
| F05 | `backend/database/schema.sql` | Development schema reference | Never edit as a substitute for a reviewed migration; production DB changes separately gated |
| F06 | `backend/README.md` | Backend operating and environment documentation | Keep development-only status honest until production evidence exists |
| N01 | `lib/core/config/app_config.dart` | Validated API origin and environment state | Proposed new boundary; reject missing/unsafe origins, no guessed fallback |
| N02 | `lib/core/network/api_client.dart` | HTTP transport, timeouts, redaction, response normalization | Proposed new boundary; do not leak PHP credentials cross-origin |
| N03 | `lib/core/result/app_result.dart` | Typed success/offline/auth/permission/validation/conflict/rate-limit/server outcomes | Proposed shared result type |
| N04 | `lib/core/session/session_store.dart` | Secure token persistence and migration boundary | Proposed; never persist new credentials in ordinary preferences |
| N05 | `lib/core/session/session_controller.dart` | Bootstrap, validation, logout, revocation and account generation | Proposed; session restore requires server validation |

**Sequence:** approve WP00 ownership and A0/A1 deployment/session prerequisites → define typed transport and configuration → implement secure storage migration → implement session bootstrap/revocation/account isolation → connect app composition.

**Do not proceed** if API origin, PHP session validation/revocation, secure-storage package/platform behavior or canonical account authority is unresolved.

### 3.2 Messaging and offline delivery — WP-02

| Order | Existing/proposed path | Responsibility | Required boundary |
|---|---|---|---|
| M01 | `lib/main.dart` — existing `MessagesPage` | Keep current Messaging entry point | Replace data source behind the existing surface; no navigation redesign |
| M02 | `lib/api_service.dart` | Existing conversation/history/send API compatibility | Preserve legacy route semantics; adapt to typed client |
| M03 | `backend/public/index.php` | Conversation/message handlers | Verify exact current route shape before edits; enforce participant/block policy |
| M04 | `backend/database/schema.sql` | Existing conversation/member/message reference | Any schema change requires separate migration design and approval |
| M05 | `lib/features/messaging/domain/message.dart` | Proposed message model | Include server ID, client ID, sender, timestamp and delivery state |
| M06 | `lib/features/messaging/domain/message_status.dart` | Proposed pending/sending/sent/failed/blocked states | Local queue is never labelled server-delivered |
| M07 | `lib/features/messaging/data/message_repository.dart` | Proposed server/local coordination | One repository boundary for list/history/send/reconcile |
| M08 | `lib/features/messaging/data/outbox_store.dart` | Proposed durable account-scoped outbox | Stable idempotency key, payload, retry state and account owner |
| M09 | `lib/features/messaging/presentation/messages_controller.dart` | Proposed UI state orchestration | Prevent stale requests crossing account generations |

**Sequence:** secure session → server authorization and block checks → cursor history/idempotency API → repository/outbox → existing screen wiring → explicit pending/sent/error states.

**Acceptance evidence later required:** server message ID on accepted send; offline item survives restart; duplicate retry does not duplicate; unknown delivery reconciles with the same idempotency key; expired session pauses queue; account switch cannot read/send prior account content; cursor history has no silent gaps/duplicates.

### 3.3 Profile, privacy, discovery and YOU & ME — WP-03

| Order | Existing/proposed path | Responsibility | Required boundary |
|---|---|---|---|
| S01 | `lib/main.dart` — `ProfilePage` / `DiscoveryPage` | Existing profile/discovery surfaces | Preserve approved navigation |
| S02 | `lib/features/you_and_me_page.dart` | Existing YOU & ME screen | Keep location; distinguish local drafts/sample cards from remote records |
| S03 | `lib/api_service.dart` | Existing phone lookup compatibility | No phone enumeration; require discoverability policy |
| S04 | `backend/public/index.php` | Proposed profile/privacy/block/social handlers | Actor from verified PHP session; block/visibility enforced server-side |
| S05 | `lib/features/profile/domain/profile.dart` | Proposed public/private profile model | Field-level privacy and version |
| S06 | `lib/features/profile/data/profile_repository.dart` | Proposed profile read/update adapter | Separate editable draft from confirmed profile |
| S07 | `lib/features/social/domain/social_relationship.dart` | Proposed follow/block relationship model | Idempotent operations; block takes precedence |
| S08 | `lib/features/social/domain/story.dart` | Proposed story metadata model | Audience, expiry, moderation and media state |
| S09 | `lib/features/social/data/social_repository.dart` | Proposed discovery/follow/story adapter | No hard-coded sample person presented as registered |
| S10 | `lib/features/social/presentation/social_controller.dart` | Proposed UI state | Clear local/pending/confirmed states |

**Sequence:** identity → profile and privacy API → bilateral block enforcement → consent-filtered discovery → follow graph → stories/feed only after media and moderation gates.

### 3.4 Groups, channels, communities and public pages — WP-04

| Order | Existing/proposed path | Responsibility | Required boundary |
|---|---|---|---|
| G01 | `lib/main.dart` — existing group tab/surfaces | Current entry points | Do not move Messaging or YOU & ME |
| G02 | `lib/api_service.dart` | Existing rooms API | Legacy rooms are not full private-group membership |
| G03 | `backend/public/index.php` | Group/channel/page routes | Server-side role and membership authorization |
| G04 | `backend/database/schema.sql` | Current rooms foundation | Do not infer full membership/role model from rooms table |
| G05 | `lib/features/communities/domain/community.dart` | Proposed group/channel/page distinctions | Distinct lifecycle and visibility semantics |
| G06 | `lib/features/communities/domain/membership.dart` | Proposed member/role state | Roles never accepted from client as authority |
| G07 | `lib/features/communities/data/community_repository.dart` | Proposed API adapter | Membership, invitations, posts and lifecycle |
| G08 | `lib/features/communities/presentation/community_controller.dart` | Proposed UI state | Explicit loading/empty/private/forbidden/error states |

**Sequence:** identity + block/privacy → domain definitions → membership/invitation/role/owner transfer → moderation/reporting → posts/comments/reactions → media and notification integration.

### 3.5 Gold, wallet, store, rewards and advertising — WP-05

| Order | Existing/proposed path | Responsibility | Required boundary |
|---|---|---|---|
| W01 | `lib/main.dart` — Gold/rewards/store/ad screens | Existing UI surfaces | Local preview clearly distinguished from authoritative balance |
| W02 | `backend/public/index.php` | Existing subscription/checkout route | Checkout remains unavailable while it returns 501 |
| W03 | `backend/database/schema.sql` | Existing payment/subscription reference | Not permission to mutate production financial data |
| W04 | `lib/features/wallet/domain/wallet_balance.dart` | Proposed integer balance model | No floating-point money |
| W05 | `lib/features/wallet/data/wallet_repository.dart` | Proposed canonical ledger adapter | Must wait for one ledger owner decision |
| W06 | `lib/features/store/data/store_repository.dart` | Proposed catalogue/entitlement adapter | Client cannot mint entitlements |
| W07 | `lib/features/advertising/data/campaign_repository.dart` | Proposed campaign adapter | Draft != submitted != approved != active |
| W08 | Backend financial route and migration files | To be named only after ledger owner decision | Append-only ledger, idempotency, locking, receipt verification, refunds and reconciliation |

**Sequence:** choose one PHP/Supabase ledger owner → approve data model and migration/rollback → server ledger → receipt/order/subscription lifecycle → entitlements/refunds → verified game rewards → advertiser campaigns and ad delivery.

### 3.6 Games and competitive integrity — WP-06

| Order | Existing/proposed path | Responsibility | Required boundary |
|---|---|---|---|
| GM01 | `lib/games/mind_arena.dart` | Existing Mind Room/Brain Arena logic | Preserve offline play; do not call local opponent multiplayer |
| GM02 | `lib/main.dart` — `GameProgress`, `GameScore`, checkpoints | Existing progression/reward hooks | Audit boundaries before changing; separate score, XP and Gold |
| GM03 | `lib/features/games/domain/game_progress.dart` | Proposed progression model | Versioned checkpoints and local/remote distinction |
| GM04 | `lib/features/games/domain/score_submission.dart` | Proposed competitive submission model | Server validates session/ruleset; client values untrusted |
| GM05 | `lib/features/games/data/game_progress_repository.dart` | Proposed local practice/sync adapter | Offline practice remains independent |
| GM06 | `lib/features/games/presentation/game_progress_controller.dart` | Proposed progression state | Account-generation and checkpoint guards |
| GM07 | Question-bank source/data locations | Existing content to inventory before editing | Fact-checking/editorial review separate from structural count |

**Sequence:** correct local score/progression semantics → version checkpoints → reconcile question metadata/content claims → identity-gated optional sync → server-authoritative competitive sessions → reward integration with WP05.

### 3.7 Notifications, media and realtime — WP-07

| Order | Existing/proposed path | Responsibility | Required boundary |
|---|---|---|---|
| NTF01 | Existing settings/local notification preference in `lib/main.dart` | Local preference only | Not OS permission, push consent or delivery |
| NTF02 | `lib/core/notifications/notification_preferences.dart` | Proposed app preference model | Distinct from OS permission and server consent |
| NTF03 | `lib/core/notifications/device_registration_repository.dart` | Proposed device token lifecycle | Register/rotate/revoke only after provider approval |
| NTF04 | `lib/core/media/media_repository.dart` | Proposed private upload/read adapter | Grants, size/type checks, quarantine, moderation and revocation |
| NTF05 | `lib/core/realtime/realtime_gateway.dart` | Proposed transport abstraction | Provider and credential boundary approved first |
| NTF06 | `backend/public/index.php` + approved migration set | Proposed device/inbox/media handlers | Only after owner, authorization and provider decisions |

**Sequence:** identity/consent → private media authorization → device registration and inbox → push delivery → optional realtime → reconnect/history reconciliation. Do not equate push delivery, realtime receipt and read receipt.

### 3.8 UX, accessibility and release — WP-08

| Order | Existing path | Responsibility | Required boundary |
|---|---|---|---|
| UX01 | `lib/main.dart` | Existing screen composition | Page-by-page state integration, no navigation reshuffle |
| UX02 | `lib/widgets/gapino_visual_background.dart` | Shared animated background | Preserve visual identity and reduced-motion behavior |
| UX03 | `pubspec.yaml` | Fonts/assets/dependencies | Avoid unreviewed package churn |
| UX04 | `android/` | Permissions, app identity, launcher and signing config | Review only; no signing secret exposure |
| UX05 | Existing UX/accessibility and release evidence docs | Criteria and evidence register | Device evidence only after explicit QA authorization |

**Sequence:** feature-state truthfulness → route-wide RTL/text scaling/contrast/semantics → reduced-motion and animation lifecycle → measured device performance → launcher/permission/privacy review → signed E0–E5 release gate.

## 4. Cross-file implementation order and merge gates

| Gate | Files/work packages | Must be true before proceeding |
|---|---|---|
| A — Authority | WP00 decisions, ownership matrix, API registry | One writer per domain; unresolved owners listed as blockers |
| B — Identity | F01–F06, N01–N05 | Secure PHP session, validated origin, revocation and account isolation |
| C — Authorization | S01–S10, G01–G08 foundations | Profile/privacy/block and object authorization agreed |
| D — Messaging | M01–M09 | Authorized conversation/member checks, cursor and idempotency semantics |
| E — Media/delivery | NTF01–NTF06 | Provider, consent, private grants, retention and deletion lifecycle |
| F — Commerce | W01–W08 | Canonical ledger, receipt validation, refunds and reconciliation |
| G — Games | GM01–GM07 | Local practice correctness; competitive authority and reward boundary |
| H — UX/operations | UX01–UX05 plus moderation/support/infrastructure contracts | Truthful states, accessible routes, operational owners and recovery |
| I — Release | E0–E5 register | Authorized repeatable evidence and signed go/no-go |

A failed gate blocks dependent work. Do not compensate by adding UI that implies the missing service is active.

## 5. Per-file change protocol

For every future source file:
1. Fetch the exact file from the target branch and record its current SHA.
2. Confirm the file is in the approved scope and no parallel commit has changed it.
3. Identify callers, models, API routes, persistence keys and platform assumptions before editing.
4. Make one cohesive, reviewable change; avoid broad rewrites of `lib/main.dart`.
5. Preserve backward compatibility or document an explicit versioned migration.
6. Review secrets, PII, authorization, idempotency, account isolation, offline and accessibility behavior.
7. Re-fetch the file and verify the intended content and diff.
8. Record exact changed paths, commit SHA, known limitations and rollback method.
9. Do not run any prohibited test/build/runtime action while the hold remains active.
10. Do not merge to `main` or activate production services without separate authorization.

## 6. Required artifacts at each implementation package close

Every package must produce:
- source path inventory (existing vs new);
- API request/response and error contract;
- data owner and authorization matrix;
- migration plan only where separately approved;
- local/offline/cache semantics;
- privacy/security threat notes;
- UI state coverage;
- acceptance criteria mapped to later evidence;
- rollback and compatibility plan;
- E0–E5 evidence links, with unknown states left unknown.

## 7. Known high-risk anti-patterns to prevent

- expanding `lib/main.dart` into another all-in-one feature module;
- treating `SharedPreferences` as secure credential storage or canonical financial storage;
- treating a PHP JWT as a Supabase credential;
- trusting client-supplied actor, role, owner, score, Gold or purchase result;
- treating `rooms` as a complete private group model;
- treating local notification toggle as push permission;
- treating a local queue write as a delivered message;
- enabling attachments before private media grants and moderation;
- presenting sample social cards as real users;
- presenting local Brain Arena simulation as online multiplayer;
- dual-writing financial or identity facts across PHP and Supabase;
- using a successful build as a substitute for privacy, security, operations or release evidence.

## 8. Source documents reconciled

- `docs/WP09_CROSS_WORKSTREAM_INTEGRATION_AUDIT_AND_REMAINING_WORK_REGISTER.md`
- `docs/FILE_BY_FILE_REMEDIATION_AND_INTEGRATION_WORK_MAP.md`
- `docs/EXECUTABLE_WORK_PACKAGES_AND_FILE_MAP.md`
- `docs/WP00_CANONICAL_DATA_OWNERSHIP_MATRIX.md`
- `docs/WP00_API_ENDPOINT_REGISTRY_AND_COMPATIBILITY_MAP.md`
- `docs/WP01_CLIENT_CONFIGURATION_SECURE_SESSION_AND_BOOTSTRAP_CONTRACT.md`
- `docs/WP02_MESSAGING_IMPLEMENTATION_SEQUENCE_AND_INTEGRATION_GATES.md`
- `docs/WP03_PROFILE_PRIVACY_DISCOVERY_AND_YOU_AND_ME_DELIVERY_SEQUENCE.md`
- `docs/WP04_GROUPS_CHANNELS_COMMUNITIES_AND_PUBLIC_PAGES_DELIVERY_SEQUENCE.md`
- `docs/WP05_GOLD_WALLET_STORE_PURCHASES_REWARDS_AND_ADVERTISING_DELIVERY_SEQUENCE.md`
- `docs/WP06_GAMES_PROGRESSION_COMPETITIVE_INTEGRITY_AND_REWARD_DELIVERY_SEQUENCE.md`
- `docs/WP07_NOTIFICATIONS_MEDIA_DEVICE_LIFECYCLE_AND_REALTIME_DELIVERY_SEQUENCE.md`
- `docs/WP08_UX_VISUAL_ACCESSIBILITY_RTL_AND_RELEASE_EXPERIENCE_SEQUENCE.md`
- `docs/RELEASE_CANDIDATE_EVIDENCE_REGISTER_AND_GO_NO_GO_GOVERNANCE.md`

## 9. Explicit non-actions

This runbook is documentation only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, Realtime, provider, secret, account, message, wallet, score, notification, media object, workflow or production setting was changed. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. No release gate is marked passed. The owner's hold remains active; `main` remains untouched.
