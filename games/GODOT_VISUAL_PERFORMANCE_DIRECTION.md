# Gapino Godot Games — Visual and Performance Direction

Status: production direction and acceptance criteria; not a claim that the games are complete.

## Shared art direction
- Premium, contemporary 3D presentation with clear silhouettes, restrained accent colors, readable typography, and consistent UI spacing.
- Keep gameplay information legible on small phone screens; use large touch targets and avoid tiny labels.
- Prefer authored composition, baked/static lighting, material variation, fog/sky gradients, decals, and geometry silhouettes over expensive post-processing.
- Use a cohesive Gapino identity without making both games look like reskinned copies.

## Speed Race
- Visual identity: night-time/late-evening urban circuit, deep navy asphalt, warm amber track accents, restrained red player-car accents, cool glass highlights.
- Build a convincing sense of speed using trackside parallax, lane/road markings, camera follow smoothing, wheel/body animation, and carefully limited particles.
- Vehicle and traffic silhouettes must be distinguishable at a glance. Avoid relying on primitive boxes as final art.
- HUD: compact race status, score/distance, timer, pause, restart, and accessible touch steering. Controls must not obscure the road.
- Gameplay correctness: deterministic lane changes, fair obstacle spacing, robust collision checks, clear hit feedback, pause/resume, and restart without stale hazards or duplicate timers.

## Mystery Case
- Visual identity: cinematic investigation room, warm practical lamps against cool ambient shadows, wood/paper/metal material contrast, restrained gold clue highlights.
- Use a readable 3D scene with evidence props that have distinct silhouettes and contextual placement; avoid generic glowing spheres as final evidence.
- Interaction feedback: subtle focus outline/highlight, clear clue title and description, evidence collected state, and accessible case-board UI.
- Investigation progression must be evidence-driven. Do not hard-code the culprit as the answer independently of clue logic; each conclusion must be supported by discoverable evidence and contradictions.
- Camera orbit/zoom must clamp safely and remain usable with touch input; UI panels need responsive sizing for portrait and landscape where supported.

## Android performance tiers
- Renderer baseline: Godot Compatibility renderer; no Forward+/Vulkan-only dependency.
- Target baseline: stable 30 FPS on lower-tier supported Android devices; 60 FPS option on capable devices. Measure rather than assume.
- Provide Low / Balanced / High presets. Low reduces shadow distance/resolution, effects, reflections, render scale, and environmental detail; it must not remove gameplay information.
- Prefer static/baked lighting, few or no real-time shadow-casting lights, simple collision shapes, pooled/reused hazards, bounded object counts, compressed textures, and low-overdraw UI.
- Avoid costly screen-space effects, excessive transparency, large particle bursts, dense geometry, and per-frame allocations.
- Use scalable viewport/render scale and device-safe texture sizes. Keep memory use and APK growth under control.
- Pause background simulation when the game is not active; release transient resources on exit.

## Release gates
1. Godot headless import and script validation pass with no parse errors.
2. Android AAR export and Flutter embedding build pass in CI.
3. Automated smoke tests cover launch, pause/resume, restart, save/load, and bridge callbacks.
4. Real-device checks cover at least one lower-tier and one mid-range Android phone: frame pacing, heat, memory, touch latency, lifecycle interruptions, and install size.
5. Do not describe a game as release-ready until gameplay, visual quality, and physical-device performance gates all pass.
