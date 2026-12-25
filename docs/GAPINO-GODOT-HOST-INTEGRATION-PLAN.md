# Gapino Godot host integration — verified plan

Status: investigation only; no Android build or runtime test has been performed.

## Confirmed current architecture

- `lib/main.dart` still boots `HomePage` as `MaterialApp.home`.
- `HomePage` owns the visible Flutter navigation and hosts Dashboard, ChatHubPage, DiscoverHubPage, RevenueHubPage, and ProfilePage.
- `tooling/prepare_godot_flutter_android.py` converts the activity to `FlutterFragmentActivity` and adds a `GodotFragment` when Flutter invokes `launchGame`.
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
