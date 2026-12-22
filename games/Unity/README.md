# Gapino Unity Games Workspace

This directory is the dedicated Unity workspace for the two approved Gapino flagship games.

## Engine baseline
- Unity 6.7 LTS
- Universal Render Pipeline (URP)
- Android first; target device for the first performance pass: HONOR Magic5 (standard model)
- Flutter remains the host application. The Unity games are separate modules until the Android lifecycle and memory integration is proven.

Unity 6.7 LTS is selected because Unity identifies it as the current LTS release. Pin the exact Editor patch and matching URP package in Unity Hub/Package Manager before the first Editor-generated project commit. Do not mix package versions from another Unity 6 minor release.

## Projects
- `SpeedRace/`: real-time 3D driving game.
- `MysteryCase/`: real-time 3D investigation game.

Each project must contain its own `Assets`, `Packages`, and `ProjectSettings` directories after initialization. Keep generated Library, Temp, Obj, Logs, UserSettings, and build output out of Git.

## First vertical-slice order
1. Create each project in Unity Hub using the Universal 3D (URP) template and the exact Unity 6.7 LTS patch.
2. Commit the Editor-generated `Packages/manifest.json`, `Packages/packages-lock.json`, and `ProjectSettings/ProjectVersion.txt` for reproducibility.
3. Build one representative playable scene per game before producing extra levels or decorative assets.
4. Build Android ARM64 development APKs and profile them on the HONOR Magic5.
5. Record frame-time, thermal behavior, memory, battery drain and crash results over a sustained session.
6. Only after both vertical slices pass, implement Flutter-to-Unity launch/return integration.

## Acceptance rules
A project folder or C# script is not a playable game. A game is accepted only after a real 3D scene, interactive gameplay loop, Android build, device test, and documented results are present. A 60 FPS target is a measurement goal, not a guarantee.

## Cloud build limitation
The existing Flutter workflow does not build Unity projects. Unity Android builds require a licensed Unity Editor environment and Android build modules. A GitHub Actions workflow must not be enabled until the repository owner configures an authorized Unity license and required secrets. Never commit Unity license files, signing keys, or credentials.
