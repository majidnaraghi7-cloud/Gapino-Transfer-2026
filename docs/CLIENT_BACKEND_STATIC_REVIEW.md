# Gapino Client and Backend Static Review
Date: 2026-12-26
Repository: `majidnaraghi7-cloud/Gapino-Transfer-2026`
Reviewed branch: `design/no-ci-completion`

> **Source-baseline correction — 2026-12-27:** Several findings below reflect an older snapshot and must not be treated as current without rechecking. The current Flutter source initializes Supabase Auth, gates access through `AuthGate`, and stores its session through `FlutterSecureAuthStorage`/ `FlutterSecureStorage`; it is not using the older PHP bearer-token SharedPreferences flow. Current `YouAndMePage` and conversation/room pages call `ApiService` for Supabase-backed profiles, stories, follows, messages, media, and notifications. PHP remains a separate backend; do not assume it is the active Flutter API. See `IDENTITY_AND_SESSION_INTEGRATION_READINESS_AUDIT.md`. This is a static correction, not runtime verification.

## Scope and method
Read-only source inspection of:
- `lib/api_service.dart`
- `lib/main.dart`
- `lib/features/you_and_me_page.dart`
- `lib/games/mind_arena.dart`
- `lib/widgets/gapino_visual_background.dart`
- `backend/public/index.php`
- relevant GitHub Actions workflow definitions and `pubspec.yaml`

No tests, Flutter analysis, app execution, PHP execution, Composer validation, APK build, or workflow run was performed. Findings are static source observations, not runtime proof.

## Executive summary
The codebase contains meaningful foundations: HTTPS is required by the Flutter API client, OTP values are not returned to production clients, OTPs are stored hashed server-side, private messages are membership-checked, message retry uses a client message ID, and the visual layer has both a user toggle and platform reduced-motion handling.

However, the repository is not yet a production-complete social app. Multiple major areas explicitly remain local-only or disabled, and authentication/message data is stored in unencrypted SharedPreferences.

## P0 — Session and local message data protection

### APPSEC-01 — Authentication token in SharedPreferences
- `ApiService.restore()` reads `gapino_token` from SharedPreferences.
- `verifyOtp()` writes `gapino_token` and `gapino_user` to SharedPreferences.
- This is not secure token storage and does not meet the previously defined Android Keystore-backed storage requirement.
- Required correction: migrate token storage to a maintained secure-storage implementation backed by Android Keystore; design migration of existing token, failure rollback, logout, reinstall, and key invalidation behavior. Keep non-secret display preferences separate.
- Status: OPEN — source and dependency change required; device verification deferred.

### APPSEC-02 — Chat outbox and message cache are plaintext preferences
- `gapino_outbox` stores queued message body, destination, client message ID, owner ID and timestamp as JSON in SharedPreferences.
- Message caches are also serialized to SharedPreferences under `gapino_cache_...` keys.
- These records may contain private communications and should not be treated as ordinary preferences.
- Required correction: use encrypted local storage or an encrypted database with a documented key lifecycle; minimize retention and protect data across backups/device transfer. Consider encrypting or excluding private caches and outbox from cloud backup.
- Status: OPEN — design and source change required.

### APPSEC-03 — Logout leaves queued messages and message caches on device
- `logout()` clears only `gapino_token` and `gapino_user`; it does not clear `gapino_outbox` or owner-scoped message caches.
- The queue's owner_id check prevents automatic sending under a different account, which is positive, but the data remains stored locally after logout.
- Required correction: define an explicit account-removal policy. On logout, either securely delete that account's local queue/cache or retain it only encrypted and inaccessible until the same account is reauthenticated. Never transfer one account's pending messages to another account.
- Status: OPEN — product/security decision and implementation required.

## P0 — Authentication and API boundary

### APPSEC-04 — PHP JWT claim profile is minimal
- `tokenFor()` emits `sub`, `iat`, and `exp` (seven days), signed with HS256.
- `auth()` verifies HS256 signature and expiration through firebase/php-jwt, then loads the user and checks blocked status.
- No issuer, audience, token purpose/type, or server-side session identifier/version is emitted or checked in the inspected code.
- Required correction: define and enforce a strict token profile (issuer, audience, algorithm allowlist, issued-at/not-before/expiry, subject format, purpose/type); add session inventory/version or revocation strategy before production. Continue to keep this PHP token separate from Supabase Auth JWTs.
- Status: OPEN — align with `docs/PHP_SUPABASE_JWT_VERIFICATION.md` and `docs/ACCOUNT_SESSION_LIFECYCLE_AND_REVOCATION.md`.

### APPSEC-05 — Phone lookup discoverability/privacy policy
- `GET /v1/users/lookup` allows an authenticated user to search by phone number, with rate limits (20 per user and 60 per IP per 15 minutes).
- Rate limits are positive, but no profile-level discoverability/consent rule is checked in this route.
- Required correction: decide whether phone lookup is opt-in; enforce visibility/consent, avoid exposing existence where appropriate, and add abuse monitoring. Keep the current rate limits as a baseline, not a complete privacy control.
- Status: OPEN — product privacy rule required.

### APPSEC-06 — Conversation creation does not enforce block relationships
- `POST /v1/conversations` checks that the other account exists and is not blocked at account level, then creates/reuses a conversation.
- It does not check whether either user has blocked the other.
- Message sending checks conversation membership, not block relationships.
- Required correction: enforce block semantics before conversation creation and message delivery; align with Supabase block-aware policy design. Define what happens to already-existing conversations after a block.
- Status: OPEN — backend and product rule required.

## P1 — Messaging correctness and data minimization
- Flutter queue sends text messages only; backend explicitly rejects `attachment_url`. Attachments are not implemented.
- Room and conversation reads are scoped by public-room visibility or conversation membership. This is a positive baseline.
- The GET message routes return `SELECT *`; prefer explicit response columns to avoid accidentally exposing future internal fields.
- Idempotent insertion uses `(sender_id, client_message_id)` and checks that a repeated key matches destination/body before returning the existing row. Preserve this behavior and test concurrent retries later.
- Required correction: define stable response DTOs, explicit columns, server-side message limits, block enforcement, and attachment authorization before enabling media.
- Status: OPEN — API contract and integration work required.

## P1 — Social/profile/content implementation remains local-only
The inspected `YouAndMePage` imports SharedPreferences and does not import/use the API client or an HTTP/storage client:
- profile name and bio are saved locally;
- follows are local;
- stories are text-only and local;
- profile discovery lists are seeded local sample records;
- there is no actual image/media picker or upload implementation in the inspected file;
- the page itself states that stories, channels and pages are not connected to online services.
Required correction: connect real profile, follow, page/channel, story, moderation, and private Storage flows to authenticated backend operations. Remove seeded examples or label them clearly as sample content.
Status: OPEN — substantial feature implementation.

## P1 — Other visible capabilities are still previews/local-only
Static labels and code paths in `main.dart` indicate:
- the bottom navigation currently has five destinations: Home, Messaging, Discover, Gold, Profile. Settings and Themes are nested in the settings/menu route, and games are reached through Discover. This differs from the previously specified six primary sections (Home, Games, Gold & Rewards, Profile, Settings, Themes). Confirm final navigation information architecture.
- ad center saves up to five local drafts; it explicitly states that registration, scheduling, and publication need a server advertising service and moderation panel.
- management tools for ad approval, reports, groups/channels, and users are intentionally disabled pending secure server-side admin authorization.
- local messaging screen describes messages as local; live audio/video and video sending are disabled.
- gold balance, purchase cosmetics, and transaction history are local SharedPreferences state; no payment provider is connected. Do not treat local balances as authoritative currency.
- settings for notifications and sound are local preferences; notification delivery provider is not connected.
Required correction: keep preview/local labels explicit until real server integration is complete; implement server-authoritative state and moderation before describing these features as live.

## P1 — Game content and progression
Static inventory of `lib/games/mind_arena.dart` found:
- `_mindQuestions`: 80 authored questions, 8 for each of stages 1–10.
- `_brainQuestions`: 80 authored questions, 8 for each of stages 1–10.
- Both games include additional generated questions after the authored stages, plus separate modes (including memory sequence and timed duel).
- Brain Arena's opponent is explicitly described in its UI/guide as a local simulated practice opponent, not online multiplayer or an independent AI service.
- Endless question generation computes `level = (stage - 10).clamp(1, 25)`; generated difficulty therefore stops increasing after the 25-step increment (approximately stage 35), even though stages may continue.
Required correction: verify all generated question families and answer/distractor generation; extend or intentionally tier endless difficulty beyond the current cap; keep local opponent claims accurate; define online competitive mode separately if still required.
Status: OPEN — static review only; tests deferred.

## P1 — Visual motion and accessibility/performance
Positive:
- `GapinoMotion.enabled` is user-toggleable and persisted.
- Both particle and global light layers check `MediaQuery.disableAnimations` and `TickerMode`.
- Particles are behind content and ignore pointer input.
Review concern:
- the app-wide `GapinoLightShowOverlay` paints six blurred light glows, while each `GapinoVisualBackground` can also paint six blurred glows plus 24 particles. On routes using both, these layers may duplicate expensive blur work.
Required correction: profile on representative low/mid-range Android devices after the test/build hold is lifted; consider a single shared ambient renderer, lower blur/rate on constrained devices, and preserve the reduced-motion option.
Status: OPEN — performance verification deferred.

## P1 — Asset declaration and delivery
- `pubspec.yaml` declares `assets/gapino_launcher.png`, `assets/founder_avatar.jpg`, `assets/gapino_founder_full.jpg`, and `assets/gapino_home_background.webp`.
- A direct listing of `assets/` on the reviewed branch confirmed all four declared files are present at their exact paths: `gapino_launcher.png`, `founder_avatar.jpg`, `gapino_founder_full.jpg`, and `gapino_home_background.webp`.
- This confirms path presence only; it does not verify image dimensions, visual identity, launcher adaptive-icon rendering, or runtime loading.
Required correction: retain these exact paths and inspect image dimensions/appearance and actual launcher rendering during the final build/device phase.
Status: PARTIALLY VERIFIED — file presence confirmed; visual/runtime verification deferred.

## GitHub Actions hold / trigger safety
Workflow definitions inspected:
- `.github/workflows/build-apk.yml` has push triggers only for `main` and `feature/premium-gapino-redesign`, and pull requests targeting `main`. The current review branch `design/no-ci-completion` is not listed in its push branch filter.
- `.github/workflows/build-gapino-apk-only.yml` is manual `workflow_dispatch` only.
- `.github/workflows/extract-zip.yml` is manual only and checks out/pushes to `main`; it must not be run.
- `.github/workflows/gapino-diagnostics-report.yml` is triggered by workflow_run on a separate Godot spike branch, not by commits to the current review branch.
No workflow was run. Do not manually dispatch any workflow. Continue to avoid creating pull requests into main until the owner lifts the hold.

## Prioritized items to add to the central remediation bundle
| ID | Priority | Required action | Status |
|---|---|---|---|
| APPSEC-01 | P0 | Migrate auth token from SharedPreferences to Android Keystore-backed secure storage with safe legacy migration. | OPEN |
| APPSEC-02 | P0 | Encrypt message outbox and local message caches; define backup/retention policy. | OPEN |
| APPSEC-03 | P0 | Clear or securely retain per-account queue/cache on logout; prevent cross-account replay. | OPEN |
| APPSEC-04 | P0 | Harden PHP JWT claims/profile and implement server-side revocation/session versioning. | OPEN |
| APPSEC-05 | P1 | Add phone discoverability consent/privacy checks to user lookup. | OPEN |
| APPSEC-06 | P0 | Enforce block checks in conversation creation and message delivery. | OPEN |
| MSG-01 | P1 | Return explicit message DTO columns; keep attachment flow disabled until secure Storage authorization is ready. | OPEN |
| SOCIAL-01 | P1 | Replace local-only profile/follow/story/page/channel examples with authenticated backend and Storage integration. | OPEN |
| PRODUCT-01 | P1 | Complete real ad registration/moderation, support, reports, notifications, and server-authoritative Gold/payment. | OPEN |
| NAV-01 | P1 | Decide and implement the six-section primary navigation requirement. | OPEN |
| GAME-01 | P1 | Extend endless difficulty beyond the current 25-step cap and verify generated questions. | OPEN |
| VISUAL-01 | P1 | Profile layered particle/light rendering and optimize for low/mid-range Android while preserving reduced motion. | OPEN |
| ASSET-01 | P1 | All four declared asset files exist at exact pubspec paths; verify image quality, dimensions and actual launcher rendering during final build. | PARTIALLY VERIFIED |

## Limits and non-actions
- No source code was changed in this review.
- No database mutation, migration, policy, function, trigger, grant, revoke, Auth setting, or Storage bucket setting was changed.
- No test, Flutter analysis, app execution, PHP execution, Composer validation, APK build, or GitHub Actions workflow was run.
- Findings are static and must not be represented as runtime validation or a penetration test.
- Keep `main` untouched and continue on `design/no-ci-completion`.


## Additional static review — game progress and Gold economy
A focused follow-up review is recorded in `docs/GAMES_GOLD_PROGRESS_STATIC_REVIEW.md`. It confirms that game progress, Gold, cosmetic ownership, achievements, and transaction history are currently device-local; mini-games award Gold through a shared local scoring path; endless difficulty scaling reaches a fixed cap; and the current five bottom-navigation destinations do not match the requested six-section structure. These remain OPEN and require server-authoritative design and an information-architecture decision. No runtime validation was performed.


## Authored question bank structural audit
A source-level structural check found 80 authored questions in each game bank (8 per stage across stages 1–10), with all 160 declarations parsed and no duplicate prompts per bank, invalid answer indices, non-four-option items, or duplicate options detected. This is not semantic answer validation. Independent editorial review and endless-generator review remain OPEN. Details: `docs/GAME_QUESTION_BANK_STATIC_AUDIT.md`.

## Question-content and endless-generator follow-up
A focused source review identified one contradictory explanation in a stage 7 Mind Room sequence item, an integer-truncation issue in some generated percentage-increase questions, and a duplicated comeback-bonus label in the result card. Evidence and remediation are in docs/GAME_QUESTION_CONTENT_AND_GENERATOR_REVIEW.md. Source changes remain deferred under the owner's hold.
## Game progress and reward recording follow-up
Review of GameScore and game stage routing identified device-local progress storage, missing input bounds at the recordGame boundary, a zero/negative-score Gold award edge case in add(), and an unused unlockStage persistence helper. Detailed findings are in docs/GAME_PROGRESS_AND_REWARD_STATIC_REVIEW.md. No source changes were made.
## Score semantics and legacy game route follow-up
Global GameScore.best is updated from cumulative total rather than a best round; GameScore.played increments on every add() reward event, not consistently once per completed session. Legacy CodeBreaker, MindMatrix, and WordForge source classes remain, although no constructor/call site was found in the inspected file; KnowledgePage remains reachable and calls add() at quiz completion. See docs/GAME_SCORE_SEMANTICS_AND_LEGACY_ROUTES_REVIEW.md.
## Achievement and checkpoint persistence follow-up
Game achievement unlocks are recalculated from stored aggregate progress, and the stage-five/stage-ten checkpoints are captured once at 10/35 completed rounds, matching the milestone map. A confirmed reliability gap remains: `_saveCheckpoint()` ignores boolean write results, while `_readCheckpoint()` accepts a present played key and fills missing fields with zero. See docs/GAME_ACHIEVEMENTS_CHECKPOINTS_AND_PERSISTENCE_REVIEW.md.
## Gold ledger consistency follow-up
GameScore.add() updates coin balance and persists general progress separately from its unawaited gold-history write; these use independent queues and can diverge. The shared reward method also has no event/session idempotency key. Cosmetic purchases use sequential local writes with compensating rollback rather than an atomic transaction; rollback can fail. Gold history is capped at 100 entries and is therefore recent activity, not a complete ledger. See docs/GOLD_LEDGER_AND_PURCHASE_CONSISTENCY_REVIEW.md.

## Current-source delta — 2026-12-27

The following observations supersede contradictory statements in the older sections above:

- Flutter's current authentication path is Supabase Auth, guarded by `AuthGate`, with Supabase session persistence through `FlutterSecureAuthStorage` / `FlutterSecureStorage`.
- `YouAndMePage` currently calls `ApiService` for profile updates, username discovery, conversations, stories, follow/unfollow, follow requests, blocks, reports, and signed story media. These are Supabase-backed calls, not merely local sample records in the current inspected source.
- Private conversations and group rooms use Supabase tables/RPCs. Both pages support text and image sending; image uploads go directly to private Supabase Storage. The text outbox is persisted in secure storage and flushed when a session is available.
- Image uploads are **not** integrated into the text outbox. A failed image upload/message insert is surfaced to the user; the upload path attempts to remove the uploaded object if message insertion fails. Offline image retry is not implemented.
- Notifications are fetched from the Supabase `notifications` table and refreshed through a per-user Postgres Changes subscription. This is in-app/realtime notification refresh, not proof of operating-system push delivery.
- No FCM/APNs token registration or push-delivery Edge Function was present in the inspected project function list; only `owner-bind` was listed. Push delivery remains unverified/not implemented by current evidence.
- The active Flutter source does not establish a call path to the PHP `/v1/auth/*` endpoints. PHP remains a separate backend until all possible external consumers are inventoried.

### Current open reliability/security review points

1. `AuthGate` can start overlapping session refreshes (initial refresh plus auth-state events). Add generation/session-identity guards so a stale profile request cannot overwrite the current user's in-memory profile.
2. `AuthGate` catches profile restoration failures and still opens the child app when a Supabase session exists. This preserves a valid auth session but the UI has no explicit profile-unavailable state; distinguish session validity from profile bootstrap success.
3. Secure storage is used for message cache/outbox as well as auth session. Review retention, account-switch cleanup, backup policy, and whether old account caches should be purged after logout.
4. Image and story uploads are online-only; define retry/cleanup for orphaned objects and offline user expectations.
5. In-app notifications should not be described as push notifications until a device-token lifecycle and server-side push delivery provider are implemented and verified.

This delta is a static source review only. No tests, Flutter analysis, app execution, push delivery, or storage upload was run.
