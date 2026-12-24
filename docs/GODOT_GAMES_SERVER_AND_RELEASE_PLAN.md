# Gapino Godot Games, Backend and Release Plan

## Scope and separation

This branch is based on the existing Godot Speed Race spike. It is for replacing the unsatisfactory Flutter game implementations with independently testable Godot games while preserving the existing Flutter Gapino shell, navigation, account, messaging, Gold and marketplace features.

Do not merge this branch into the Flutter release branch until both games pass the acceptance gates below. Do not remove or rewrite unrelated Gapino features.

## Godot game deliverables

### 1. Speed Race
- A real 3D scene with a controllable vehicle, camera follow, track geometry, lighting, materials and collision.
- Touch controls suitable for Android, with responsive steering and braking/acceleration.
- Obstacles, collision handling, score/distance, progressive difficulty, pause/resume and restart.
- Stable frame pacing and readable HUD on ARM64 Android devices.

### 2. Mystery Case
- A real 3D explorable case environment, not a 2D screen presented as 3D.
- Camera orbit/zoom, selectable evidence, clue collection, case-board progression and contextual interactions.
- A deterministic offline case flow first; server-backed leaderboards or shared challenges are optional later services, not prerequisites for core play.
- Clear progress, pause/resume and restart behavior.

## Integration strategy

1. Build and validate each game as a standalone Godot Android export.
2. Keep gameplay data and save state behind a small, versioned interface.
3. Integrate Godot into the Flutter Android host using the supported Android library/export route, with a thin platform-channel bridge for launch, exit, user identity token handoff and result reporting.
4. Keep Flutter responsible for Gapino navigation, account/session, Gold, store, notifications and social features.
5. Keep game core loops playable offline. Network features must fail gracefully and never block launching or completing a game.
6. Verify install, launch, pause/resume, back navigation, memory use and repeated play on a physical ARM64 Android device before acceptance.

## Backend/server connection plan

The repository's CI currently validates PHP syntax, but that alone does not establish that a production backend, database or server is deployed. First audit the existing backend source and configuration; reuse compatible code and data models instead of inventing a replacement.

### Phase A — backend audit and contract
- Inventory current PHP endpoints, database schema/migrations, authentication, upload handling and environment configuration.
- Identify which Gapino features truly require a server: accounts/sessions, messaging, profiles, marketplace listings, reports/support, Gold ledger and push-token registration.
- Define versioned HTTPS REST contracts; use WebSocket or another realtime channel only for chat after the basic authenticated API is stable.
- Keep secrets out of Git; use GitHub Actions secrets and server-side environment variables.

### Phase B — provision and secure hosting
- Select a Linux VPS and region after checking audience latency, provider terms, backups and budget.
- Connect a domain and configure DNS, TLS certificates, firewall, SSH-key access and automatic security updates.
- Deploy the existing PHP backend behind Nginx/Apache with PHP-FPM, and provision the database engine compatible with the existing schema.
- Configure private file storage for user images/attachments, scheduled encrypted database backups, log rotation and uptime monitoring.

### Phase C — staging and production
- Deploy a staging environment first; apply migrations and test authentication, authorization, rate limits, validation, upload limits and abuse/report flows.
- Test messaging delivery/reconnection, offline queue synchronization, duplicate prevention and push notifications.
- Restore a backup into a test database before declaring backup readiness.
- Promote the same tested build to production; configure monitoring, alerts, rollback and a documented incident process.

### Phase D — app connection
- Configure separate staging/production API base URLs through build-time configuration; never hardcode credentials.
- Require HTTPS, short-lived access tokens with secure refresh, server-side authorization and safe local token storage.
- Verify that offline-first game play and cached app areas remain usable when the server is unreachable.
- Do not enable payments, wallet top-ups or real-money features until their legal, provider and security requirements are independently reviewed.

## Android publication plan

1. Complete functional QA on physical devices and supported Android versions; fix all failing automated tests.
2. Set and freeze the application ID, version name/code, app icon, permissions and target SDK.
3. Generate and securely back up the release signing key; configure signing secrets in GitHub Actions. Never commit the keystore or passwords.
4. Build a signed release APK/AAB from the protected release branch and verify its signature, package ID, permissions and installed behavior.
5. Prepare privacy policy, support contact, accurate store description, screenshots, feature graphics, age/content rating and data-safety disclosures.
6. Run internal/closed testing, collect crash and compatibility results, then submit to the intended stores.
7. For Google Play, follow its current developer verification, target API, testing and review requirements. For Iranian stores such as Cafe Bazaar and Myket, complete their separate developer registration, app review, policy and payment setup.
8. Roll out gradually, monitor crashes/API health and keep a rollback-capable prior release.

## Acceptance gates

- No claim of completion based only on a successful compile.
- Each game must pass standalone Android export and physical-device runtime tests.
- The Flutter-Godot bridge must pass launch/exit, lifecycle, orientation, back-button and repeated-session tests.
- Server-dependent features must pass staging tests before production credentials are enabled.
- Final publication requires a signed release artifact, passing QA, completed store declarations and successful store review.

## Current status

- Existing Godot Speed Race spike: available as the starting point; runtime and Android export still require verification.
- Mystery Case Godot implementation: not yet completed.
- Production server: not confirmed as provisioned or deployed.
- Flutter-Godot integration: not yet verified.
- Store publication: not yet submitted.
