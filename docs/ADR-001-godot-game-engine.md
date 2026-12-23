# Architecture Decision Record 001: Game Engine for Gapino

- Status: Accepted for implementation spike
- Date: 2026-12-23
- Applies to: Speed Race and Mystery Case

## Decision

Use **Godot 4.x stable** as the game engine for the two dedicated 3D game modules. Keep Flutter/Dart as the Android application shell and retain the existing PHP API/PostgreSQL backend as the service layer.

## Why this is the best fit

- Godot is open source and avoids making a paid engine licence or editor activation part of the project's delivery path.
- The product needs two focused 3D games, not a large cross-platform game studio pipeline.
- One engine keeps rendering, input, physics, assets and game-state implementation consistent across both games.
- The owner works from an Android phone and has no desktop development machine. Reproducible command-line exports through GitHub Actions are therefore essential.
- Flutter remains the best place for chat, navigation, identity, Gold, ads, marketplace, profile and admin screens. Game logic should remain isolated.

## Existing 3D branch assessment

The current draft pull request uses Flutter Scene 0.25.1 and enables Flutter GPU in Android CI. It is useful as a visual experiment, but it has not passed CI/device validation. The current scenes use primitive geometry and incomplete gameplay. Mystery Case currently selects evidence through UI chips rather than hit-testing the 3D evidence objects; the case's interrogation and conclusion flow is explicitly deferred.

Do not merge or advertise this draft as finished 3D games. Keep it as a reference prototype only. If a reproducible device test demonstrates that Flutter Scene provides a materially better and stable result, revisit this ADR with measured evidence; do not maintain two engines in parallel.

## Integration strategy

- Flutter owns the app shell and launches each Godot game through a narrow Android integration boundary.
- First prove a small Android export and Flutter-to-game launch/result hand-off.
- Test app pause/resume, back navigation, audio focus, memory, frame pacing and return-to-app behaviour.
- If in-process embedding is brittle, use a separately launched Godot Android Activity first. Do not claim seamless embedding before it is built and tested.
- Game modules must not own account identity, subscriptions, purchases or admin permissions; these remain backend responsibilities.

## Minimum game acceptance

### Speed Race
Real 3D track geometry, vehicles, camera, materials, lighting, collisions, responsive controls, opponent behaviour, race progression, scoring, restart and scalable graphics settings.

### Mystery Case
A complete 3D investigation environment, inspectable evidence objects with actual 3D hit-testing, clue records, logical evidence combinations, suspect interrogation, a defensible conclusion and replayable cases.

Both games must be tested on a real Android device. A scene made from a few primitive shapes, an icon-based minigame or a 2.5D mock-up is not accepted as a completed 3D game.

## Immediate gates

1. Pin an exact stable Godot 4.x version in CI.
2. Build a minimal Android export.
3. Prove launch/result communication with Flutter.
4. Benchmark on Honor Magic5 and define a lower-tier graphics profile.
5. Only after these gates pass, build the full game experiences.

Do not merge to `main` or distribute a release APK until all gates pass.
