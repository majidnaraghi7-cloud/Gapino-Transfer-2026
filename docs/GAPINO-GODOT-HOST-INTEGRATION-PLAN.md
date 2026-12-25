# Gapino Godot host integration — source-verified status

Status: the app-shell fragment, separate game fragment lifecycle, and allowlisted Godot-to-Flutter UI-action bridge are present in source. Android build, Godot runtime parsing, navigation behavior, and device validation remain unverified and are deferred to final stabilization.

## Five parallel development tracks

1. **3D visual system** — `games/godot-proof/gapino_3d_ui.gd` defines six pages, four persisted local palettes, raised multi-layer cards, dimensional G/crown branding, portrait-aware orthographic framing, and touch raycast controls. Visual matching against the supplied reference is not runtime-verified.
2. **Screen content and truthful states** — Games has separate Speed Race and Mystery Case cards; Gold has a chest, wallet entry, and three offer cards; Profile keeps unavailable account statistics as placeholders; Settings exposes local notification/sound preferences and pending language/privacy destinations. Marketplace remains an explicit pending notice rather than routing to an unrelated screen.
3. **Game entry and result ownership** — `game_router.gd` reads native launch configuration and starts `speed_race.tscn` or `mystery_case.tscn`; without a recognized game code it starts the six-page UI. Stage authorization, account ownership, and result validation remain in Flutter/API code, not Godot artwork.
4. **Flutter/native navigation bridge** — `tooling/prepare_godot_flutter_android.py` generates a `FlutterFragmentActivity`, attaches a persistent `gapino_godot_home` fragment after the host view is ready, and uses a separate `gapino_godot_game` fragment for game sessions. Kotlin exposes an allowlisted `dispatchUiAction`; Dart validates the same action set and routes to existing destinations. Returning from a Flutter destination invokes `showHome`.
5. **Release readiness and evidence** — source-level checks and documentation may proceed now. Do not start a build, CI run, runtime test, or device install until the agreed final stabilization stage. The previous successful proof APK predates the latest visual commits and is not the current preview.

## Latest historical integration-proof diagnosis (25 December 2026)

The latest inspected integration workflow run is **51767214239**. It did not reach Flutter dependency resolution or APK compilation.

- Godot AAR export completed successfully in that run.
- The next host-generation/import step failed while Godot loaded `res://gapino_3d_ui.gd`.
- Godot reported a GDScript parse error at **line 527**: a tab character was used where the surrounding function uses space indentation.
- Source inspection confirms the mixed indentation in `_material()`: lines 527–529 and 532–533 begin with tabs, while the other statements in that function use one leading space.
- The log also reports that no Godot project icon is configured. The Godot project directory currently has no dedicated icon asset; this remains a branding/export item, not the cause of the parse failure.
- Flutter dependency resolution, Flutter tests, integrated APK compilation, and APK-content verification were skipped after the earlier failure.

**Required source correction:** replace the five tab-indented statements in `_material()` with the same one-space indentation used by the rest of the function. Add the approved Gapino icon resource to the Godot project and reference it in `project.godot` before the final export.

This is a diagnosis of an existing historical run, not a new test or a claim that the source has already been corrected. The source patch and all verification remain deferred to the agreed final stabilization stage.

## Current action routing

| Godot action | Current behavior |
|---|---|
| `messages` | Flutter `ChatHubPage` |
| `games` | Flutter `GamesPage`; the user then selects a game/stage through the existing flow |
| `gold`, `wallet`, `plans` | Flutter `GoldHubPage` |
| `profile`, `about` | Flutter `ProfilePage` |
| `revenue` | Flutter `RevenueHubPage` |
| `dashboard` | Flutter `Dashboard` |
| `daily_challenge` | `DiscoverHubPage(initialIndex: 0)` |
| `knowledge` | `DiscoverHubPage(initialIndex: 2)` |
| `market` | Explicit pending notice; no verified marketplace destination |
| `language`, `privacy` | Explicit pending notices |
| `notifications`, `sound` | Persist locally in Godot configuration only; Flutter preference synchronization is not established |
| `page:*`, `theme:*` | Local Godot navigation and palette selection |

The Kotlin and Dart allowlists agree on the cross-runtime destinations plus `about`. Unknown actions fail closed. The Godot host callback hides the persistent home fragment before dispatch; Dart route completion requests `showHome`. These are source observations, not proof of correct Android fragment behavior.

## Source constraints and remaining risks

- `project.godot` sets a 540×960 portrait viewport and the GL Compatibility renderer.
- The Godot UI uses `Label3D` for Persian. Persian shaping, ordering, and font coverage still require runtime inspection; do not claim they are correct yet.
- English extruded text uses `TextMesh`; preserve the exact Latin creator name `Majid Naraghizadeh`.
- Wallet amounts, purchase completion, reward grants, user statistics, ratings, and account profile data must never be fabricated by the Godot presentation layer.
- The game cards currently navigate to the Flutter Games destination; this is not a direct launch of a selected stage from the Godot card.
- The Speed Race scene is `speed_race.tscn` → `speed_race.gd`; the Mystery Case scene is `mystery_case.tscn` → `main.gd` (the latter is intentionally the Room 13 gameplay script, despite its generic filename). Both scripts read the host launch configuration and submit the shared result contract (`gameCode`, `stage`, `score`, `status`, `durationSeconds`, `launchId`). This was checked by source inspection only.
- The latest visual pass adds layered road markings/speed streaks to the Speed Race card art and evidence markers/case-folder detailing to the Mystery Case card art. These are source changes, not a rendered visual verification.
- Pending-destination notices now add an invisible front-layer hit shield, preventing taps from reaching controls underneath until the notice is dismissed. This is source-verified only; touch hit ordering still needs runtime confirmation.
- The Android host source includes a persistent home fragment and separate game fragment tags. Rotation, process recreation, repeated navigation, Back behavior, and service-page return still need device validation.
- The prior CI proof artifact was built from an earlier commit. The adaptive-camera, card-detail, and latest notice-dialog source changes are not contained in that old APK.

## Final stabilization gates

1. Run static checks for GDScript, Dart, generated Kotlin, and the Android preparation script.
2. Run the Android integration workflow and resolve build/export issues.
3. Verify the fresh APK contains the Flutter host and Godot runtime/project.
4. Install on the target Android phone and inspect portrait framing, Persian text, touch targets, theme persistence, both game launch/back flows, Flutter destination return, and process recreation.
5. Report only checks actually completed; deliver a fresh APK only after the current branch has been built and the artifact path verified.

## Latest integrated visual/responsive pass

- Speed Race touch controls now calculate their positions and widths from the live viewport. The previous fixed-width row extended to roughly 930 px and was clipped by the project's 540 px portrait viewport; the revised layout keeps steering on the left, throttle/brake/pause on the right, and the start control in a separate row. It reflows on viewport-size changes.
- Mystery Case now sizes its top bar, heading, creator label, evidence counter, bottom detail area, interview dialog, case board, and verdict dialog against the live viewport. The prior 900 px header and 620–680 px centered dialogs were wider than the 540 px phone canvas. Layout refresh is connected to viewport-size changes.
- The six-page shell retains adaptive orthographic framing, raised metallic cards, separate illustrated game cards, four persisted palettes, and explicit pending notices for unconnected destinations.
- These are source-level layout corrections only. No Godot parser, Android build, CI, emulator, or physical-device validation was run; the visual score must not be raised to a verified 9/10 until those checks are completed.

- Follow-up HUD polish: Speed Race now places the creator credit below the score panel and moves the live race status beneath it, avoiding the previous overlap between the top-right creator label and the top-left HUD card on narrow portrait screens. Mystery Case dialog headings were restored as local labels so responsive layout references remain reserved for the main HUD title.
- Static source review caught and corrected a heading-variable regression introduced during the responsive panel refactor before any build was attempted. This correction was source-reviewed only; runtime behavior remains unverified.

## Follow-up visual polish — mobile HUD and 3D materials

- Mystery Case HUD now uses a viewport-sized top and bottom bar. The creator credit and live status occupy separate rows at the upper-right, while the case title and evidence count reserve the left area; this removes the previous overlap and keeps the lower detail strip aligned to the viewport.
- Mystery Case interview, case-board, and verdict panels now clamp both dimensions to positive viewport-safe bounds before centering, avoiding negative panel sizes on unusually small windows.
- Gapino's 3D shell adds a restrained cool rim light to balance the existing warm key light and red fill. Shared card materials now use a controlled clear coat/specular response and lower emission, aiming for more legible metal/glass surfaces without excessive glow.
- Changes remain source-level. Godot parser/runtime, Persian glyph shaping, touch behavior, frame rate, Android build, and physical-device appearance are not verified in this pass.

## Persian typography integration pass

- Bundled the existing Vazirmatn Regular and Bold font files inside the Godot project at `games/godot-proof/fonts/`, so the Godot resource paths do not depend on files outside the project root.
- The six-screen 3D shell now loads the bundled Vazirmatn font for Label3D text and the bold face for extruded TextMesh display text.
- Mystery Case now applies the bundled regular/bold font overrides to its labels, buttons, and panel/container controls so the investigation HUD does not silently fall back to the engine default font.
- This is a source/resource integration only. Actual Persian shaping, glyph coverage, baseline/line-height, and clipping still require a Godot render and Android device review; the current pass does not claim those visual checks have passed.

## Speed Race typography and source consistency pass

- Speed Race now preloads the same bundled Vazirmatn Regular/Bold resources used by the 3D shell and Mystery Case. Its HUD labels, creator credit, status label, HUD containers, and dynamically created touch buttons receive explicit theme font overrides instead of relying on the platform default font.
- Normalized the recently added rim-light block indentation in the six-screen shell to match the surrounding GDScript file style. This is a source consistency correction only; no parser or runtime result is inferred from it.
- Static follow-up re-fetch confirmed both game scripts and the shell still reference the bundled font paths, and all targeted Speed Race labels/buttons have font overrides.
- Persian shaping, bidirectional ordering, line wrapping, touch-target fit, Android rendering, and runtime stability remain pending Godot/physical-device validation. No APK, CI, emulator, or device test was run in this pass.

## Speed Race interaction and touch-layout review

- Corrected swipe direction parity: horizontal swipes now map to the same lane direction for Android screen-touch and desktop mouse drag input.
- Replaced the fixed 36 px gesture threshold with a viewport-relative threshold clamped to 24–64 px, so gesture recognition scales more consistently across phone widths.
- Reworked the bottom control row using a shared responsive scale. The left steering pair and right accelerate/brake/pause group are laid out as a single measured row; button dimensions and font sizes scale together, and the start button is centered using the current viewport width.
- Source review of Mystery Case confirmed that interview prompts remain evidence-gated, repeated answers are disabled, the verdict remains blocked until all six clues and six interview prompts are recorded, and a submitted verdict cannot be submitted again. No change was required in that flow during this pass.
- These are source-level corrections/reviews only. No Godot parser, runtime, emulator, Android device, APK build, or CI execution was performed. Actual safe-area fit, gesture feel, Persian rendering, and collision behavior still require device validation.

## Session-result and save-integrity pass

- Mystery Case now rejects persisted progress unless both the expected save schema version (3) and the active stage match. This prevents a stale or cross-stage save from silently restoring evidence/interview state into another stage.
- An incorrect Mystery Case accusation now reports a `failed` result instead of `completed` with zero points. This keeps completion semantics distinct from a submitted-but-incorrect verdict.
- Speed Race now starts its elapsed-time clock when the race actually begins, rather than when the scene first loads. Replaying a race therefore measures the active attempt instead of including time spent in the menu or prior attempt.
- Speed Race has a per-attempt result-submission guard, reset on each new race, to prevent duplicate result callbacks for one attempt.
- Best-score loading now validates the saved integer string before conversion and retains the safe default if the local file is malformed.
- Source review only; persistence behavior, Godot API compatibility, and bridge delivery still require runtime/device verification. No build, CI, emulator, or APK was run.

## Visual polish pass — premium 3D card language

- The shared 3D card builder now adds restrained metallic jewel-like corner inlays and a fine lower accent rail. The treatment is shared by the six shell screens, keeping the component language consistent rather than styling isolated pages.
- The two game cards receive a clearer vertical accent divider and a thin title-area underline, strengthening hierarchy between artwork, game identity, descriptive copy, and launch action.
- These are source-level geometry and material refinements. The visual target remains 9/10; actual rendered quality, Persian shaping, mobile safe-area fit, and performance must still be judged in a later approved runtime/device pass. No APK, CI, emulator, or device test was run.
