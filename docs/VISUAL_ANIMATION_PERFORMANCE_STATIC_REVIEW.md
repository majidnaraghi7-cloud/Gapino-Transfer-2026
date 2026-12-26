# Gapino Visual Animation and Rendering Cost Static Review

Date: 2026-12-26
Branch: `design/no-ci-completion`

## Scope

Read-only inspection of `lib/widgets/gapino_visual_background.dart`, its use in `lib/main.dart`, and the motion setting. No performance benchmark, app execution, test, Flutter analysis, or APK build was run.

## Findings

### PERF-01 — Each branded page background owns an independent particle animation controller

**Evidence**
- `GapinoVisualBackground` creates a `_GapinoParticleLayer`.
- `_GapinoParticleLayerState` owns an `AnimationController` and repeats it while motion is allowed.
- `_gapinoBackdrop` is used by multiple route/page wrappers, while the main navigation body also creates a `GapinoVisualBackground` directly.

**Impact**
The number of active particle controllers can increase with the number of mounted branded backgrounds/routes. The exact concurrent count depends on navigation and widget lifecycle and was not measured.

### PERF-02 — Particle painter combines 24 particles with six large blurred ambient lights

**Evidence**
- `_GapinoParticlePainter._seeds` contains 24 particle positions.
- Every paint also draws six large blurred ambient light circles using a blur mask filter.
- Each particle draws a blurred glow and a foreground dot.

**Impact**
The visual effect is richer than a simple particle layer and can be GPU/raster intensive on lower-end phones, especially if several background layers remain mounted. No device profiling was performed, so frame rate or battery impact is not quantified.

### PERF-03 — A separate global six-light animation overlays the entire navigator

**Evidence**
- `GapinoApp` mounts `GapinoLightShowOverlay` in the MaterialApp builder.
- Its painter draws six additional large blurred circles and owns a separate repeating animation controller.
- The per-page particle painter independently draws another six ambient lights.

**Impact**
The global light wash duplicates the six-color ambient-light treatment already present in every particle background. This is a clear optimization candidate: retain the desired look while avoiding redundant blurred layers.

### PERF-04 — Reduced-motion controls are already present

**Evidence**
- Motion is disabled when `MediaQuery.disableAnimations` is true or the subtree's `TickerMode` is off.
- The app-level motion preference is stored locally as `gapino_motion_effects` and updates `GapinoMotion.enabled`.
- When motion is disabled, the particle layer paints a static frame instead of running its controller.

**Impact**
This is a useful accessibility foundation. Preserve the operating-system reduced-motion respect and the user-controlled off switch during any optimization.

### PERF-05 — No measured performance evidence is available under the current hold

**Evidence**
- The project owner has deferred app execution, profiling, tests, analysis and APK builds.

**Impact**
Do not claim a specific FPS, memory, battery, or device compatibility result. The current findings are static risk indicators only.

## Recommended optimization order

1. Keep the existing visual identity and accessibility controls, but choose one owner for the six-color ambient light wash; avoid drawing the same six blurred lights globally and again in every page background.
2. Consider a shared/reused animation source for pages where it is safe, or ensure inactive/offstage route backgrounds stop ticking.
3. Keep particle count and blur radii configurable by a low/standard visual-quality profile if later profiling shows low-end device pressure.
4. Preserve `RepaintBoundary` isolation and the reduced-motion path.
5. After the owner lifts the hold, profile representative low-, mid-, and high-tier Android devices before selecting final defaults.

## Status

- Static findings documented only.
- No source code, visual behavior, setting, or workflow changed.
- No tests, app execution, Flutter analysis, profiling, or APK build ran.
- This audit does not increase the weighted product-completion estimate.
