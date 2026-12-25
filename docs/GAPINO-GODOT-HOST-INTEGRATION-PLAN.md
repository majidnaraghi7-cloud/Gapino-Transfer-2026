# Gapino Godot host integration — verified plan

Status: app-shell startup/lifecycle split and first allowlisted Godot-to-Flutter navigation bridge are committed; Android build and runtime validation are still pending.

## Confirmed current architecture

- `lib/main.dart` still boots `HomePage` as `MaterialApp.home`.
- `HomePage` owns the visible Flutter navigation and hosts Dashboard, ChatHubPage, DiscoverHubPage, RevenueHubPage, and ProfilePage.
- `tooling/prepare_godot_flutter_android.py` converts the activity to `FlutterFragmentActivity`, schedules a persistent `gapino_godot_home` fragment after the host view is ready, and adds game sessions as separate `gapino_godot_game` fragments on the back stack.
- The generated native `gapino/godot` channel currently handles only `launchGame` and `closeGame`.
- `lib/godot_game_bridge.dart` validates game launch/result sessions. Its native-call handler handles game exit, bridge errors, and game results only.
- `games/godot-proof/game_router.gd` contains a fallback that starts the six-page Godot UI when no game launch configuration is present. However, the current Kotlin host only creates `GodotFragment` inside the validated `launchGame` branch, which always supplies a game code, so this fallback is not an implemented app-start path.
- The Godot UI currently labels game launch, wallet/plans, marketplace, language, and privacy actions as pending host/service connections. This must remain explicit until connected.

## Required destination architecture

1. Keep Flutter as the Android/Flutter host and service layer, but make the Godot home scene the visible primary application surface.
2. Add a narrowly scoped, typed UI-action bridge from Godot to Flutter. Do not reuse the game-result payload channel for unrelated UI actions.
3. Flutter must validate each action against an allowlist and route to the existing, real page/service implementation. Unknown actions must fail closed.
4. Keep account identity, wallet balance, stage authorization, purchases, ads, messaging, and marketplace operations in their existing Flutter/API/server owners. Godot must not fabricate these values or authorize transactions.
5. Define explicit navigation lifecycle behavior: opening a Flutter-owned service page overlays or temporarily replaces the Godot fragment; returning restores the same Godot page and selected theme. Back handling must not be mistaken for a game exit.
6. Only after the bridge and lifecycle are implemented should Godot controls be changed from pending notices to real actions.

## Implementation gates

- Inspect the complete navigation destinations and service constructors before mapping action names.
- Confirm the Godot Android plugin callback API from the exact bundled Godot AAR/version rather than assuming an API.
- Implement and statically validate Dart, Kotlin, and GDScript sides together.
- Verify fragment transactions, back stack, rotation/configuration changes, process recreation, and account-switch behavior.
- Do not claim Godot is the primary UI until an installed Android runtime visibly starts in Godot and can reach the existing Flutter-owned services and return safely.
- Do not build or test game scenes as part of this UI integration scope unless separately authorized.

## Current blocker

The existing bridge is game-specific and the Flutter app still boots into `HomePage`. More importantly, the Godot home fallback is currently unreachable through the normal app startup: the native host only attaches `GodotFragment` after `launchGame`, and that path always supplies a game code. Therefore, changing `MaterialApp.home` or adding a generic GDScript callback alone would not make Godot the primary UI.

The native `onBackPressed()` handler also treats every fragment tagged `gapino_godot` as a game session and reports `gameExited`. Reusing that fragment tag for a persistent home surface would incorrectly complete the game-exit flow. A correct integration must first separate app-shell lifecycle from game-session lifecycle, define how Flutter-owned service pages temporarily take focus, and preserve the Godot scene/theme state when returning. Do not paper over this with a broad channel or by routing the marketplace to an unrelated page.

The next implementation step is a dedicated app-shell host state machine (distinct from the existing game launch/result state machine), followed by a typed, allowlisted UI-action bridge and a verified return path. The current repository inspection does not establish a safe implementation of that state machine yet; no bridge should be claimed until Kotlin, Dart, and GDScript agree and are validated together.

## Current Godot UI source review — 2026-12-25

The six page builders and four palette definitions are present in `games/godot-proof/gapino_3d_ui.gd`. The current implementation is a meaningful 3D UI shell, but it is not yet a complete match to the binding reference.

| Reference requirement | Current source evidence | Remaining gap |
|---|---|---|
| Home night-city scene and founder identity | Procedural building silhouettes, gold platform, crowned G, creator card | No verified founder portrait asset; gold light trails are not yet represented as a rich scene element; quick actions still lead to pending service notices for some destinations |
| Games | Two dedicated cards and simple 3D car / mystery-case artwork | Cards are still geometric illustrations rather than rich finished game art; launch action is explicitly pending from this Godot UI |
| Gold & Rewards | Treasure chest, wallet entry, three offer cards | Wallet balance, coin top-up, offers, and daily reward are not connected to the real account/API flow |
| Profile | Creator identity, three stat tiles, maker biography | Stats are placeholders; user/account profile and portrait are not bound to the authenticated account |
| Settings | Notifications, theme, sound, language, privacy, About rows | Theme and two local preferences persist in Godot config; language and privacy remain pending; settings are not yet synchronized with Flutter preferences |
| Themes | Four preview cards and selected-state indicator | Selection persists locally in Godot; cross-runtime synchronization with Flutter has not been implemented |

### Visual constraints to preserve

- The Persian UI continues to use `Label3D`; do not switch Persian labels to `TextMesh` extrusion without verifying correct shaping and glyph order.
- The current raised-card helper builds multiple physical mesh layers. Retain this actual geometry when refining the cards; do not replace it with a flat panel and shadow.
- The English crowned GAPINO identity uses extruded `TextMesh` geometry in the page header; keep the exact Latin creator name unchanged.
- No ratings, wallet values, profile statistics, purchase status, or rewards should be invented to fill visual gaps.

### Next safe visual work

Refine each page against its own reference composition using existing 3D primitives and truthful empty/pending states. Prioritize richer Games card composition and a clearer Gold wallet/reward hierarchy, then verify the Persian text path and portrait-safe layout in a real runtime when build authorization is available. These are source-review findings only; no visual runtime comparison has been performed.
