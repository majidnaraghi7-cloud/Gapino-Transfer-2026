# Gapino Super-App Product Audit and Redesign Plan

- Date: 2026-12-23
- Baseline: latest integrated development branch `feature/gapino-real-3d-games` (includes the cinematic UI/content/revenue work and the draft 3D-game work)
- Working branch: `work/gapino-superapp-redesign`
- Status: Audit accepted; implementation is gated by build and device validation.

## Product direction

Gapino must feel like one coherent social utility and entertainment product, not a collection of unrelated demo pages. The primary loop is:

1. Open the app and immediately understand what is happening.
2. Connect with people through public, private, and group chat.
3. Discover a small number of high-quality experiences.
4. Return through useful content, community activity, and meaningful notifications.
5. Support the service through clearly explained Gold benefits and relevant paid advertising.

Do not advertise features as live until the backend, permissions, payment and user flows are implemented and tested.

## Findings from the current branch

### P0 — Release blockers

- The main navigation currently has Home, Games, Discover, Profile, and Premium; **there is no chat destination in the primary navigation**. This contradicts Gapino's core identity as a hybrid messenger.
- The backend README explicitly says the API is a development foundation, not production-approved. Real SMS, signed payment callbacks, file storage, pagination, push notifications, rate limits, audit logs, abuse reporting, backups, HTTPS, secrets management, security review and load testing remain.
- The checkout endpoint deliberately returns HTTP 501 until a real payment gateway is integrated. Do not expose a paid checkout as if it were functional.
- The ad flow currently accepts an image URL, not a complete managed image-upload pipeline. Payment verification and moderation are not yet a complete production workflow.
- Admin authorization must remain server-enforced. Client-side visibility of an admin panel is not authorization.

### P1 — Product and UX simplification

- The Games area and the separate Board Club expose multiple extra games. The approved launch lineup is **only Speed Race and Mystery Case**. Remove or hide unapproved game entries from the launch navigation; do not delete their source until dependencies and rollback are checked.
- The current 3D branch is an experimental Flutter Scene implementation, not a finished game. Speed Race currently uses primitive cuboid/cylinder meshes, a single hazard lane loop, simple timer-driven movement and no finished track/vehicle art or opponent AI. Mystery Case renders a small table and four primitive evidence objects; evidence is collected through chips rather than selecting the 3D objects, and the case ends with interrogation/conclusion deferred. Keep both labelled internal prototypes until rebuilt and tested.
- The current home hub gives prominent space to games, books, films and fortune/poetry, but chat is absent. Rebalance the dashboard around recent conversations, quick actions, a small featured experience, and relevant community/content cards.
- The "Discover" destination combines several unrelated content experiences. Separate content categories internally, but avoid adding more bottom-navigation destinations. Use a single Discover hub with clear sub-sections and search.
- The book/film catalogue is static and contains editorial descriptions, not licensed full books or playable film streams. Keep descriptions clearly labelled as editorial previews; do not imply licensed full-text or streaming availability.
- Coin balance and game-stage unlocks currently rely on SharedPreferences. Treat them as local demo state only; move balances, entitlements, purchases and anti-fraud checks to the backend before monetized release.
- Avoid duplicated or competing premium/revenue entry points. Gold, ad purchases and service listings should have clear separate purposes and a consistent purchase status.

### P2 — Visual quality

- Retain the dark cinematic direction, but reduce repeated gradients, gold borders and oversized hero panels. Use a consistent spacing/type/color system, stronger Persian typography, restrained lighting, meaningful artwork and clear hierarchy.
- Use real imagery/illustration only where it improves comprehension; avoid icon-only cards for major experiences.
- Keep RTL layouts, readable Persian line-height, accessible touch targets, responsive layouts and reduced-motion/performance options.
- Keep animations purposeful and short. Avoid continuous effects on every card or screen.
- Make empty, loading, offline, error, permission-denied and success states intentional and consistent.

## Launch information architecture

Recommended bottom navigation:
1. خانه — personalized dashboard, recent activity and shortcuts.
2. گفتگوها — private chats, public rooms and groups, requests and unread indicators.
3. کشف — content, services and the two featured games.
4. آگهی‌ها — paid placements and service listings, clearly labelled as sponsored.
5. حساب من — profile, privacy, Gold, wallet/transactions, settings and support.

Admin tools are shown only to verified administrators and every action is authorized by the server.

## Approved launch scope

- Hybrid messaging: private, public and group conversations; contact and open discovery modes; requests, privacy controls, block/report, message history and offline outbox.
- Two featured games only: Speed Race and Mystery Case. Both must be real interactive 3D experiences with complete gameplay loops, not just 3D-looking scenes.
- Gold subscription with server-backed entitlements and transparent benefits.
- Ad listings with image, description, 12/24/36-hour duration, configurable pricing, moderation and verified payment.
- Service marketplace only when provider listings, moderation, contact and payment/dispute rules are ready.
- Admin panel with server-side authorization, audit trail and clear confirmation for sensitive actions.

## Immediate implementation sequence

1. Preserve the current `main` branch and work only on `work/gapino-superapp-redesign`.
2. Run and inspect CI for the latest integrated branch; no 3D branch is considered validated until Android build and real-device rendering pass.
3. Reconcile the cinematic UI/content/revenue work with the latest main-branch CI changes.
4. Rebuild the navigation and dashboard so chat is a first-class destination and unapproved games are not promoted.
5. Complete a chat flow audit against the existing API; do not create a fake chat screen backed only by local demo data.
6. Build the two 3D games behind a documented engine boundary; keep the current Flutter Scene code as a prototype pending a reproducible Android build and performance test.
7. Complete backend/security/payment gaps before any public launch.
8. Require automated tests, APK build, two-account chat test, offline sync test, privacy/block/report test, payment/ad test and real-device performance review before release.

## Acceptance rule

A feature is complete only when its user flow works end-to-end, its server rules are enforced where needed, automated checks pass, and the behaviour has been verified on Android. A mockup, placeholder, local-only state or untested scene is not a release-ready feature.

## Quality-first implementation update (2026-12-23)

Implemented on `work/gapino-superapp-redesign`:
- Added a first-class Conversations destination in the primary navigation.
- Added a combined Discover hub for the two selected games and the knowledge quiz.
- Added a chat entry screen with OTP sign-in, private conversation list, public room list, new private conversation flow, cached/outbox message display and periodic refresh.
- Added authenticated `GET /v1/conversations` API and the matching Flutter client method.
- Updated widget tests for the revised navigation and the chat server-configuration state.
- Removed an unused state field that caused the previous Flutter analyzer run to fail.
- PHP syntax validation passed in the latest observed GitHub Actions run.

## Chat scope and remaining limitations

This is an initial real API-backed chat foundation, not a finished production messenger:
- Current backend supports one-to-one private conversations and public rooms. Full member-managed groups are not implemented yet.
- Refresh is periodic polling, not WebSocket/push real-time delivery.
- The current schema/API does not yet provide read receipts, typing indicators, message edit/delete, attachment upload, privacy preferences, user blocking or full abuse-report workflow.
- SMS delivery depends on configuring a real provider. Development-only OTP codes must never be enabled in production.
- Production release remains blocked until server deployment, security review, database migration, two-account device testing and abuse controls pass.

## Current quality gate

A new GitHub Actions run is being used to validate the updated branch. Do not merge this draft PR or distribute an APK until Flutter analysis, widget tests and Android release build all pass, followed by real-device rendering and chat tests.


## Superseded navigation consolidation note

The earlier navigation-consolidation implementation temporarily placed the editorial book catalogue, film catalogue and Hafez collection inside Discover. This intermediate arrangement is **superseded** by the later launch-content decision recorded below.

Current authoritative launch scope:
- Discover contains only **Daily Challenge**, **Games** (Speed Race and Mystery Case), and **Knowledge**.
- Books, Films and Hafez/fortune features are removed from launch navigation and dashboard shortcuts.
- Their source files are retained for rollback and dependency safety, but are not active launch destinations.
- Do not use this earlier five-section Discover description as the current product requirement.

The unified Gapino Gold hub remains the single account-area home for subscription and wallet/transaction access. Checkout remains disabled until a verified payment provider is integrated.

## Architecture and maintainability requirements

- Keep the five primary destinations stable; new capabilities belong inside their owning domain hubs unless a product decision explicitly changes the information architecture.
- Keep UI, domain rules, API/data access, and platform/game runtime integration separated. Widgets must not become the source of truth for balances, entitlements, moderation or permissions.
- Treat server responses as authoritative for identity, wallet balances, subscriptions, ad status, permissions and moderation.
- Use explicit loading, empty, offline, error and retry states. Do not disguise missing backend capabilities with local demo values.
- Preserve backward-compatible API contracts and database migrations; document breaking changes and provide rollback paths.
- Require automated tests for navigation, domain logic, API contracts and authorization, followed by Android build and real-device validation.
- Do not merge a release candidate while required checks are failing or production configuration is absent.


## Visual identity implementation update — 2026-12-24

- The approved dark, red, white and gold identity is being applied consistently to the app theme, primary navigation and cinematic discovery dashboard.
- Red replaces the previous dominant violet accent; warm gold remains the premium highlight. Secondary cyan/violet decoration is being reduced in favor of restrained warm neutrals.
- This is a visual-system pass only. It does not imply that gameplay, payment, messaging or production services are complete; those retain their separate acceptance gates.

## Daily Challenge and launch-content refinement — 2026-12-24

The launch Discover experience is now intentionally focused on three destinations:
- **چالش روزانه**: five deterministic questions per local calendar day, 20 points per correct answer, persisted daily result and consecutive-day streak on the device.
- **بازی‌ها**: only Speed Race and Mystery Case remain featured.
- **دانستنی‌ها**: the existing topic-based quiz remains available as a separate practice experience.

The daily challenge currently uses the existing local question bank and SharedPreferences. Its score and streak are device-local convenience data, not a trusted competitive ranking. Global leaderboards, friend comparisons, anti-cheat validation and cross-device streaks must wait for an authenticated server-side challenge service. The UI explicitly communicates this limitation; no fake global ranking is shown.

Books, film recommendations and the Hafez/fortune area are removed from launch navigation and dashboard shortcuts for focus. Their source files are deliberately retained for dependency safety and possible rollback; they are not promoted as active launch features. The previous five-section Discover test has been replaced with coverage for the focused three-section structure and daily challenge entry.

## Non-negotiable 3D game acceptance gate — 2026-12-24

This rule is mandatory for both approved games, **Speed Race** and **Mystery Case**. Neither game may be marked complete, accepted, or release-ready merely because an APK builds, a page looks three-dimensional, or a scene can be opened.

### Real 3D requirement

Each game must use a genuine 3D runtime scene with a perspective camera and actual 3D geometry, depth, materials, lighting and spatial interaction. A 2D screen, layered sprites, perspective tricks, animated cards, or a visually 3D-looking interface does not satisfy this requirement.

### Gameplay and correctness requirement

Each game must have a complete, repeatable gameplay loop. Its controls, camera behavior, collision/selection, object interaction, stage progression, scoring, state persistence, pause/resume, failure/success conditions and end-of-stage behavior must be implemented and tested. The tests must reflect the actual game design; do not report an unimplemented feature as passed.

### Device and adaptive performance requirement

Both games must be verified on the standard **HONOR Magic5 (not the Pro model)**. They must also provide adaptive Low, Balanced and High graphics profiles for supported mid-range and lower-capability Android devices. Lower profiles may reduce resolution, effects, shadows, object detail or draw distance, but **must retain genuine 3D geometry, perspective camera and interactive spatial gameplay**. A low profile must never silently replace the game with a 2D version.

### Required evidence before acceptance

- Reproducible Android build and successful installation/launch.
- Runtime evidence that the actual 3D scene renders and remains interactive.
- Automated tests for gameplay rules and state transitions.
- Device test records for frame pacing/FPS, memory use, thermal behavior, controls, pause/resume and extended play on the Magic5.
- Compatibility checks for the adaptive profiles on representative lower-tier hardware or a documented device test matrix.

CI build success alone is not proof of game correctness, visual quality, or device performance. A real-device test cannot be claimed unless it was actually performed and recorded.

### Release decision

Any missing requirement above is a release blocker for the affected game. Keep the game explicitly labelled as an internal prototype until all required evidence is available. Do not merge or publish a release candidate with either game failing this gate.
