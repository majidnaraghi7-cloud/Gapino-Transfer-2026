# Static Navigation and Feature Completeness Audit

Date: 2026-12-26
Branch reviewed: `design/no-ci-completion`
Scope: read-only inspection of the checked-in Flutter source and workflow trigger definitions. No application execution, Flutter analysis, tests, build, backend request, database access, or data mutation was performed for this audit.

## 1. Executive findings

The current Flutter navigation does not yet match the approved six-destination product structure. The bottom navigation in `lib/main.dart` has five destinations: Home, Messaging, Discovery, Gold, and Profile. Games are nested under Discovery. Settings are opened from the end drawer, and Themes are nested inside Settings rather than exposed as a sixth primary destination.

Several pages are usable as local UI demonstrations, but their visible actions do not yet represent multi-user, server-backed product functionality. The most important examples are local-only messaging, local profile and social state, local story drafts, local advertisement drafts, local Gold balances/purchases, and sample group/person cards.

A separate HTTP client exists in `lib/api_service.dart`, with OTP, account, room, private-conversation, message-cache and offline-outbox methods. However, the reviewed Flutter entry point `lib/main.dart` does not import or reference `ApiService` (zero textual references in that file), and the current visible messaging/profile/social pages use their own SharedPreferences state. Therefore the existence of the API client must not be interpreted as proof that these UI flows are wired to the backend.

## 2. Navigation map against the six approved sections

| Approved destination | Current entry point | Current implementation evidence | Static status |
|---|---|---|---|
| خانه | Bottom navigation tab 1 -> `Dashboard` | Brand/home dashboard, game summary and links into Discovery | Present |
| بازی‌ها | Discovery -> `GamesPage` | `MindRoomPage` and `BrainArenaPage` are opened from the nested game list | Present but nested, not a primary destination |
| گلد و جوایز | Bottom navigation tab 4 -> `GoldRewardsPage` | Local balance, cosmetic catalogue, local purchase/equip state; subscription activation disabled | Local implementation; no server wallet/payment connection in this page |
| پروفایل | Bottom navigation tab 5 -> `ProfilePage` | Display name and bio load/save through SharedPreferences | Local profile; no account sync in this page |
| تنظیمات | End drawer -> `SettingsPage` | Local notification/sound preferences, motion preference, links to Themes and rules | Present but not a bottom destination; notification/sound are preferences only |
| تم‌ها | Settings -> `ThemesPage` | Four color choices (gold, red, pink, orange), persisted locally | Present but nested under Settings |

Additional bottom-navigation destinations not in the approved six are Messaging and Discovery. This is a product/navigation decision to resolve before the final navigation redesign: either expose all six approved destinations and relocate Messaging/Discovery, or explicitly revise the approved information architecture. Do not silently drop either capability.

## 3. Feature-by-feature observations

### 3.1 Home and dashboard
- `Dashboard` is the home tab and presents brand identity, local game totals, score and coin balance.
- Its discovery and game cards navigate to nested pages.
- The dashboard is an implemented UI surface; displayed scores and balance are sourced from the local `GameScore` state, not a verified account-wide service.

### 3.2 Games
- `GamesPage` exposes two named games: Mind Room and Brain Arena.
- Both are described in the UI as free practice experiences; Brain Arena explicitly describes a local practice opponent.
- `lib/games/mind_arena.dart` contains a bundled question bank and local opponent simulation. The source labels the opponent as simulated/local, not online or an independent AI service.
- Game totals, milestones, checkpoints, achievements, coins and owned cosmetics are persisted with SharedPreferences in `lib/main.dart`.
- This is a local/offline game progression path, not cross-device or server-authoritative progress.
- `CodeBreaker`, `MindMatrix`, `WordForge`, and `KnowledgePage` also exist in the source. Their presence alone does not establish that they are part of the current approved two-game product flow; the main visible game catalogue presents Mind Room and Brain Arena. Review whether these additional screens are legacy/secondary content before removing or promoting them.

### 3.3 Messaging and groups
- The visible `MessagesPage` loads and saves its text list using the `gapino_local_messages` SharedPreferences key.
- Its first-run content can include a welcome message explicitly described as local.
- The group tab contains two cards labelled as UI samples; tapping them displays notices that no real group or server-backed member/message list exists.
- Group creation is presented as not yet active pending online service and secure storage.
- Video sending is disabled; voice/video calls are not connected to a live service.
- The current page therefore must be treated as a local text demonstration, not a production private/group messaging implementation.

### 3.4 Discovery and YOU & ME
- Discovery is a separate bottom tab and contains entries for Games, Knowledge, YOU & ME, and Features/Rules.
- `lib/features/you_and_me_page.dart` stores profile details, stories and following state locally.
- The page labels profile data as local and not synchronized online; story creation/edit/delete messages state that stories are stored only on the device and are not published.
- Person cards display follower/following figures prefixed as examples. Photo publishing is disabled; video publishing is disabled.
- Live video is described as not active pending streaming, permissions, moderation and stop controls.
- These social cards and metrics must not be represented as real user discovery or real social graph data.

### 3.5 Gold, rewards and store
- `GoldRewardsPage` explicitly states that the balance and purchases are stored on the device and that account synchronization/server wallet are not active.
- The Gold subscription card is marked as a preview and its activation button is disabled until the account/payment service is connected.
- Cosmetic and profile-style purchases are local SharedPreferences operations, including a local history and local rollback attempts.
- The initial balance defaults to 120 when no local value exists.
- These client-side balances and purchases are not authoritative currency transactions and must not be treated as a production wallet, reward claim or payment record.

### 3.6 Profile
- `ProfilePage` loads and saves display name and bio through SharedPreferences.
- The UI uses a default local profile until the user edits it.
- No account-profile synchronization is visible in this page's reviewed implementation.

### 3.7 Settings and themes
- Notification and sound switches save local boolean preferences. The page explicitly says these are local preferences and that online messaging, groups, stories and advertising services are not connected.
- Motion effects have a persisted on/off setting. The background animation also checks the platform's reduced-animation preference.
- Themes currently expose four choices: gold, red, pink and orange, persisted locally.
- Themes are reached from Settings and do not have their own primary navigation destination.

### 3.8 Advertising and management
- `AdCenterPage` supports five local ad draft slots and saves titles, descriptions, contact details, durations and local status values in SharedPreferences.
- The page explicitly says drafts remain on the device and have not been submitted for publication. Actual registration, scheduling and publication require an advertising service and management panel.
- `ManagementPage` notices state that ad review/approval, real report handling and user permission management are not connected to a server and remain inactive.
- These surfaces are drafts or explanatory UI, not a live ad marketplace or operational moderation console.

## 4. Backend client wiring boundary

The repository contains `lib/api_service.dart`. Static inspection shows methods for:
- HTTPS API configuration via `API_BASE_URL` (empty default if no build-time value is supplied);
- OTP request and verification, token restore and logout;
- current-user lookup, room listing, room messages and private conversations;
- local message cache and offline outbox enqueue/flush.

But:
- `lib/main.dart` does not import `api_service.dart` and contains no `ApiService` reference.
- The reviewed visible messaging, profile, social, Gold, advertisement and settings pages use local preferences or explicitly disabled/sample controls.
- No conclusion is made here about whether any server endpoint works independently; endpoint availability and integration require a separately authorized, controlled verification phase.

This creates a clear integration gap: a backend client exists in the repository, but the current visible product flows are not shown to consume it.

## 5. Placeholder, sample and local-only inventory

| Surface | Evidence/marker | Required product treatment |
|---|---|---|
| Messaging | Local message list and local send/delete/clear operations | Connect authenticated conversations, server persistence, delivery state and offline outbox; retain explicit pending/failed states |
| Groups | Sample private/public group cards and explanatory notices | Replace samples with server-backed group discovery, membership, roles and messages |
| YOU & ME people | Example follower/following metrics and local follow list | Load real authorized user profiles and server-side follow relationships |
| Stories | Local-only text stories, not published | Add server-backed publishing, expiry, audience and moderation controls |
| Media | Photo/video publishing disabled | Add safe upload/storage policies and moderation before enabling |
| Profile | Local display name and bio | Bind to authenticated account profile with privacy controls |
| Gold | Local default balance, local purchase and local ledger history | Use server-authoritative wallet, idempotent transactions, reward claims and purchase reconciliation |
| Subscription | Preview card and disabled activation | Integrate verified billing and entitlement lifecycle |
| Ads | Five local draft slots | Add server-side ad registration, review, scheduling, payment and publication |
| Management | Reports/permissions/approval inactive | Build audited, role-restricted moderation and admin workflows |
| Notifications | Local preference only | Connect push token lifecycle and server-triggered delivery |
| Themes | Four local color themes | Functional local feature; confirm final approved theme catalogue and persistence behavior |

## 6. Navigation and routing cleanup decisions

1. Confirm the final six primary destinations and decide where Messaging and Discovery belong.
2. Decide whether Games should be a primary destination or remain nested under Discovery.
3. Promote Settings and Themes to the approved navigation structure without creating duplicate entry points.
4. Keep local-only and sample states clearly labelled until server integration is implemented; do not make sample data look like real users or real groups.
5. Review the secondary/legacy game screens (`CodeBreaker`, `MindMatrix`, `WordForge`, `KnowledgePage`) against the product scope before changing routes.
6. Establish a single navigation/route registry and remove duplicate ad-hoc `Navigator.push` wrappers only after the route map is approved.
7. Wire the visible account, messaging, social and Gold flows to the approved backend contracts in dependency order; do not expose local-only state as authoritative.

## 7. Recommended implementation order

- **N0 — Product decision:** freeze the six-destination map and the placement of Messaging/Discovery.
- **N1 — Route consolidation:** define canonical routes and entry points; inventory every route before removing legacy screens.
- **N2 — Identity/profile:** connect login/session and account profile, with server-authoritative identity and privacy controls.
- **N3 — Messaging/social:** integrate conversations, groups, follows, stories and media using the existing backend contracts only after security review.
- **N4 — Gold/ads/admin:** replace local financial state and draft-only advertising/management UI with server-authoritative services and audited permissions.
- **N5 — Settings/notifications:** distinguish local preferences from actual push delivery; complete theme catalogue and reduced-motion behavior.
- **N6 — Authorized verification:** only after the owner explicitly lifts the existing no-test/no-execution/no-build hold.

## 8. Verification boundaries and hold

This is a static source review only. It does not prove runtime behavior, API reachability, backend correctness, security, buildability or release readiness. No Flutter test, Flutter analyze, application execution, PHP/Composer command, workflow dispatch, APK/AAB build, database query/mutation, migration, RPC invocation, deployment or production data operation was performed.

The existing owner hold remains active:
- no tests, analysis, app execution or builds until explicit approval;
- no database migrations or writes, policy/grant/function/trigger changes, or production data operations;
- keep `main` untouched and work only on `design/no-ci-completion`;
- no percentage progress reporting.

## 9. Workflow-trigger check before documentation commit

The reviewed APK workflow `.github/workflows/build-apk.yml` has push filters only for `main` and `feature/premium-gapino-redesign`, and path filters for application source/assets/configuration. The active documentation-only branch `design/no-ci-completion` is not included in that push branch list. The APK-only workflow is `workflow_dispatch` only. Therefore a documentation-only commit to the active branch does not match the inspected APK workflow's push trigger. No workflow was run or dispatched.
