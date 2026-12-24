# Gapino 3D Games — Implementation Status

Date: 2026-12-24  
Branch: `design/gapino-visual-rebuild-2026-12-24`  
Scope: source inspection only; no tests, CI workflow, APK build, installation, or device profiling were run for this update.

## Current source observations

### Shared entry points
- The active game catalogue in `lib/board_games_hub.dart` imports `games/real_3d_games.dart`.
- Both catalogue cards construct `Real3DSpeedRacePage` and `Real3DMysteryCasePage` after stage selection.
- The catalogue currently exposes only Speed Race and Mystery Case.
- This inspection confirms the two primary catalogue routes, but does not prove that no other screen or deep link references a legacy game page. A repository-wide route/reference audit remains open.

### Speed Race
- Uses `SceneView.declarative`, a `PerspectiveCamera`, 3D cuboid/cylinder meshes, materials and a directional light.
- Includes three lanes, a timer, score, nitro, a moving hazard, collision-based failure, timed completion, best-score persistence, pause/resume and lifecycle pause.
- Stage-dependent road/building/barrier materials provide visual variation, but the inspected scene still uses a shared simple road layout and primitive geometry.
- Adaptive quality currently adjusts scene pixel ratio and frame-rate caps using sampled frame deltas. This is an in-app heuristic, not proof of stable FPS or thermal performance.
- A user-visible active quality-tier indicator is still desirable when automatic mode is selected.

### Mystery Case
- Uses a perspective 3D scene, spatial meshes, camera orbit/zoom and screen-point raycasting to select scene nodes.
- Four evidence items feed the case engine; evidence links, interviews, suspect selection and case evaluation are present.
- Stage-specific clue text and selected evidence props have been introduced, with progress save checkpoints and pause handling.
- Some room elements and evidence presentation remain shared/simple. The scene and scenarios still need stronger stage identity and deeper spatial interactions.
- The evidence chips remain a fallback interaction surface; they should not be mistaken for proof that every evidence interaction is fully spatial.

## Open implementation work

1. Audit all application routes and references for legacy 2D Speed Race entry points; preserve legacy source until dependencies are understood.
2. Make race obstacle sequences deterministic per stage and verify that score/reward callbacks cannot be granted more than once per run.
3. Make the race's stage layouts and gameplay patterns meaningfully distinct, not only recolored.
4. Improve Mystery Case room layouts, evidence placement and spatial interaction so each stage has a distinct investigative scene.
5. Show the actual active adaptive tier and make the automatic mode understandable to players.
6. Add source-level safeguards and automated coverage for gameplay state transitions when test execution is explicitly authorized.
7. Complete reproducible Android build, runtime validation and HONOR Magic5 performance/thermal testing before acceptance.

## Release status

**Not accepted / not release-ready.** Source inspection confirms real 3D scene constructs and several gameplay systems, but does not establish reliable gameplay, complete stage design, device compatibility, or production quality. The mandatory acceptance gate in `docs/GAPINO_SUPERAPP_PRODUCT_AUDIT.md` remains in force.

No claim of test, CI, APK, installation, or HONOR Magic5 validation is made in this document.
