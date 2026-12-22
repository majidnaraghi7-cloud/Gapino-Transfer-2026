# Gapino — Technical Audit and Acceptance Baseline

Date: 2026-12-23
Repository: MNaragh/gapino_v2
Baseline branch: main
Working branch: feature/gapino-quality-redesign

## Purpose

This document records findings from a source-level inspection of the current Flutter repository and establishes a verifiable implementation sequence. It is not a claim that the app has been executed, device-tested, or made production-ready.

## Confirmed source findings

### Project and dependencies
- Flutter application package: gapino, version 0.9.0+9.
- Declared runtime dependencies in pubspec.yaml are Flutter, http, and shared_preferences.
- The declared asset list currently contains founder_avatar.jpg and gapino_founder_full.jpg.
- The current theme is dark purple/gold. The home navigation exposes Home, Games, Knowledge, Ads, Messages, and Profile.

### Games
- The current GamesPage exposes six action games: Endless Chase, Free Fall, Penalty/Free Kick, Drone Arena, Motor Racing, and Highway Racing.
- HighwayRacingPage is implemented with Flutter widgets, timers, lanes, traffic/rival counters, nitro/drift and a garage-like UI. The inspected implementation does not establish a real 3D rendering pipeline.
- MysteryCasePage exists in lib/games/mystery_case.dart, with five fixed text-led cases and suspect selection. It is not imported or exposed by the current GamesPage in lib/main.dart.
- The selected product direction is two flagship games only: Speed Race and Mystery Case. Other game entries should be removed from the user-facing catalogue unless they independently pass the agreed quality gate.
- No Unity, Flame, or Godot dependency is declared in pubspec.yaml. A real 3D implementation therefore requires an explicit technical choice and validation rather than relabelling 2D/2.5D effects as 3D.

### Knowledge
- QuestionBank contains a small set of authored general-knowledge questions plus 480 generated arithmetic questions. The generated arithmetic items do not constitute 480 verified general-knowledge questions.
- Category selection and a ten-question session are present. The content bank requires editorial review, category balancing, duplicate checks, and persistence tests before being described as a large verified knowledge library.

### Advertising and messaging
- AdCenterPage is currently a local form/preview. It accepts an image URL, title, description and contact details, and offers hourly durations from 1 to 24 hours. Its submit action displays a message that server order/payment integration is a later step.
- The current ad form does not implement the agreed 12/24/36-hour packages, real payment, server-side publication, or an admin-managed price catalogue.
- MessagesPage explicitly describes itself as a local test conversation and stores messages in an in-memory list. It is not real multi-user public/private chat.

### Backend
- backend/README.md describes a REST/PostgreSQL development foundation with OTP, rooms, conversations, messages and subscription endpoints.
- The same README explicitly lists production gaps: real SMS provider adapter, payment gateway callbacks/signature verification, file storage, message pagination, push notifications, rate limiting, audit logs, abuse reporting, backup/restore, HTTPS, secrets management, security review and load testing.
- The checkout endpoint is documented as returning HTTP 501 until a real gateway is configured. Backend presence must not be interpreted as production readiness.

### Hafez, film and book
- No Hafez divination, electronic Divan, film catalogue, or book catalogue page was found in the inspected lib/main.dart sections.
- These features require source-backed content, image rights/API terms, data validation and a dedicated presentation flow; they must not be represented by placeholder text or invented metadata.

## Priority implementation sequence

1. Preserve the existing main branch and work only on feature/gapino-quality-redesign until reviewed.
2. Establish build/analyzer/test baseline and inspect all backend files, routes, schema, environment handling and current CI results.
3. Rebuild the game catalogue around the two approved flagship games; preserve approved cover art while replacing weak in-game experiences.
4. Redesign Hafez as a complete electronic-book experience with verified ghazals, non-repeating user cycle and contextual literary interpretation.
5. Build film/book catalogues using licensed or permitted data sources and real cover/poster images.
6. Replace local-only ads and messaging with backend-backed workflows, role-based admin controls and secure persistence.
7. Add automated tests, run CI, inspect release artifacts, and require Android device acceptance before claiming final delivery.

## Acceptance gates

A feature is accepted only when:
- Its main user journey works end-to-end, not merely its screen.
- Loading, empty, error, success and retry states are handled.
- State survives the required app restart/network scenarios.
- Permissions and role checks are enforced server-side where relevant.
- No misleading placeholder or fake success state remains.
- Flutter analysis and automated tests pass for the changed scope.
- A release APK is built successfully and the feature is exercised on Android hardware.
- Any known limitation is documented before delivery.

## Explicit non-claims

At the time this audit was written, no source changes to production app functionality have been made, no APK has been built in this turn, and no Android device test has been performed. This file is an audit baseline and implementation contract only.


## Additional backend source inspection

The PHP API entry point is currently concentrated in backend/public/index.php rather than a separately versioned routing/controller structure.

Additional source-level observations:
- JWT authentication and blocked-user checks are present for authenticated routes.
- OTP requests are rate-limited to three per phone within 15 minutes, and verification attempts are capped. Real SMS delivery still depends on environment-provided provider settings.
- Direct conversations check membership when reading or sending messages.
- Public-room message reads and writes are available to authenticated users; the inspected API does not expose a moderation/admin route set.
- The users table has an is_admin field, but the inspected API does not apply an explicit admin authorization guard to management operations because no management endpoints were found in the inspected entry point.
- Message retrieval is limited to the latest 100 records and does not expose cursor pagination.
- The message endpoint accepts attachment_url as supplied input; a production implementation needs validated upload/storage ownership and safe URL policy rather than trusting arbitrary client URLs.
- The API sets CORS origin from configuration but falls back to '*'. Production deployment must set a narrow trusted origin where applicable.
- The current endpoints are request/response REST operations. The inspected files do not establish websocket/realtime delivery or push-notification delivery.
- A payment_orders table exists, but checkout is explicitly disabled with HTTP 501. No verified payment callback/signature flow is present in the inspected entry point.

These are source-inspection findings, not penetration-test results. They require runtime verification and a dedicated security review before public launch.


## Game-engine architecture decision (2026-12-23)

Approved technical direction:
- Use **Unity 6 + Universal Render Pipeline (URP)** as the single engine for both flagship games.
- Do not introduce Godot in parallel for these two games. A single engine reduces duplicated build, asset, integration and maintenance pipelines.
- Do not use HDRP for the Android target; the project must use an Android-supported pipeline.
- Keep Flutter as the Gapino application shell and account/navigation layer. Treat each game as a separately versioned Unity project/module with a narrow, documented integration contract.
- First build a vertical slice for each game and benchmark on the actual target Android device before scaling content or visual effects.

### Quality gates for Unity vertical slices

**Speed Race**
- Real 3D scene, controllable vehicle, stable follow camera, collision/physics response, track boundaries, traffic/obstacles, brake and nitro, sound and haptics where supported.
- Consistent frame pacing, thermal/memory checks and graphics quality tiers for target Android devices.
- Gameplay loop: start, play, pause/resume, finish, results, retry and persistent best score.

**Mystery Case**
- Real-time 3D investigation scene with interactable evidence, camera/navigation controls, inspect states, evidence inventory, clue relationships, suspect selection and reasoned conclusion.
- Narrative state must persist through the case and produce distinct outcomes based on collected evidence and decisions.
- Gameplay loop: briefing, explore, inspect, connect evidence, accuse, evaluate and replay.

### Integration and delivery
- Flutter-to-Unity integration must be tested on-device, including opening/closing games, lifecycle pause/resume, memory release, back navigation and returning to the correct Gapino state.
- Keep the Unity projects and build pipeline separate from the Flutter app source until integration is proven.
- Android CI must use a licensed/authorized Unity build environment and configured Unity license credentials; never commit license files, signing keys or secrets.
- A visual mockup, rendered video, static 3D model or 2.5D parallax effect does not pass the real-3D acceptance gate.
- No Unity game is accepted until its Android build runs on the target device and the gameplay acceptance checklist passes.

This is an architectural decision and implementation plan. It does not claim that Unity projects, scenes, gameplay code, integration or APK builds have been created yet.
