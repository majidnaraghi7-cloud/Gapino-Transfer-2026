# Architecture Decision Record: 3D Game Engine for Gapino

- Status: Accepted for implementation spike
- Date: 2026-12-23
- Decision owner: Gapino project engineering

## Decision

Use **Godot 4.x (stable release, pinned to an exact version after the first CI build)** for the two native 3D game modules:

1. Speed Race (مسابقه سرعت)
2. Mystery Case (پرونده مرموز)

Keep Flutter/Dart as the Android app shell and primary UI. Keep the existing PHP API and PostgreSQL backend as the service layer unless an audited migration is justified.

## Why Godot

- Open-source licensing avoids introducing Unity Editor licensing and activation as a project dependency.
- Godot is suitable for the project's two focused 3D game experiences and can produce Android builds.
- A single game engine keeps the two game modules consistent and avoids maintaining two engine toolchains.
- The project owner currently works from an Android phone and does not have a desktop development machine. A reproducible GitHub Actions build path is therefore important; Godot's open-source command-line tooling is a practical fit for CI.
- The decision limits engine cost and operational complexity while leaving room for high-quality 3D scenes, lighting, materials, animation, physics, and camera work.

## Integration approach

Do not replace Flutter with Godot. Keep the app shell in Flutter and isolate each game behind a documented native integration boundary.

The first implementation milestone is a small Android integration proof-of-concept that verifies:
- a Godot 4.x Android export can be built reproducibly in CI;
- Flutter can launch the game experience and receive an exit/result payload;
- Android back navigation, pause/resume, audio focus, and lifecycle transitions work;
- memory use and frame pacing are acceptable on the project's target device class.

If embedding Godot as an in-process Android library proves brittle with the current Flutter/Android toolchain, use a separately launched Godot Android Activity as the initial reliable integration. Do not claim seamless embedding until it is implemented and tested.

## Quality gates

### Speed Race
- Real 3D road/track geometry, vehicles, camera, lighting, materials, collision and motion.
- Responsive controls, race progression, scoring, opponent behaviour and restart flow.
- Performance profile on a real Android device; scalable quality settings for weaker devices.

### Mystery Case
- Real 3D investigative environments and inspectable 3D evidence objects.
- Camera and interaction controls, clue discovery, case progression and suspect/evidence logic.
- Clear accessibility and mobile interaction design; scalable rendering settings.

## Constraints and non-goals

- Flutter remains responsible for navigation, accounts, chat, subscriptions, ads, profile, and admin UI.
- Game modules must not duplicate authentication, payments, or user entitlements. Those remain owned by the app/backend.
- Do not describe a prototype, static mockup, 2D lane game, or 2.5D scene as a completed 3D game.
- Do not merge this work into `main` until builds, device tests, and review pass.
- Do not replace existing game code until the new module is integrated and the rollback path is verified.

## Immediate next steps

1. Inspect the current Flutter Android Gradle and plugin configuration.
2. Add a minimal Godot 4.x project and a CI export workflow on the development branch.
3. Prove the Android launch/result hand-off from Flutter.
4. Benchmark on the Honor Magic5 and define a lower-device graphics profile.
5. Only then build the full game scenes and gameplay.

## Revisit criteria

Reconsider the engine only if the Android integration spike fails a documented technical gate, or if measured performance/production constraints cannot be met. Unity is the fallback candidate, not a parallel engine.
