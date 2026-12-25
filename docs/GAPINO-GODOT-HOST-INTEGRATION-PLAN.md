# Gapino Godot host integration — verified plan

Status: investigation only; no Android build or runtime test has been performed.

## Confirmed current architecture

- `lib/main.dart` still boots `HomePage` as `MaterialApp.home`.
- `HomePage` owns the visible Flutter navigation and hosts Dashboard, ChatHubPage, DiscoverHubPage, RevenueHubPage, and ProfilePage.
- `tooling/prepare_godot_flutter_android.py` converts the activity to `FlutterFragmentActivity` and adds a `GodotFragment` when Flutter invokes `launchGame`.
- The generated native `gapino/godot` channel currently handles only `launchGame` and `closeGame`.
- `lib/godot_game_bridge.dart` validates game launch/result sessions. Its native-call handler handles game exit, bridge errors, and game results only.
- `games/godot-proof/game_router.gd` starts the six-page Godot UI when no game launch configuration is present.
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

The existing bridge is game-specific and the Flutter app still boots into `HomePage`. A generic route bridge cannot safely be added by editing only the GDScript or Dart side: the generated Kotlin host, Flutter routing, and Godot plugin lifecycle must agree. The next implementation step is to map the actual Flutter service pages and then implement the typed bridge end-to-end.
