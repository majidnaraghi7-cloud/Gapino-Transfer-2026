# Gapino Flutter ↔ Godot bridge contract

## Ownership and security
- Flutter owns authentication, the current account, stage catalog, coin wallet, payment confirmation, and server-side stage unlock authorization.
- Godot receives only a launch envelope: `gameCode`, `stage`, opaque `ownerId`, and one-use `launchId`. No bearer token or payment authority is sent to Godot.
- The bridge cannot unlock stages or debit coins. It can only return gameplay results.

## Launch
Flutter calls MethodChannel `gapino/godot` method `launchGame` with:
- `gameCode`: `speed_race` or `mystery_case`
- `stage`: integer 1–4, already authorized by the existing stage flow
- `ownerId`: account identifier used only to scope local progress
- `launchId`: unique per launch

The Android host stores this envelope before creating the GodotFragment. The Godot host plugin exposes it as JSON through `getLaunchConfig()`. The Godot router selects `speed_race.tscn` or `mystery_case.tscn`.

## Result
Godot calls `submitGameResult(json)` with `gameCode`, `stage`, `score`, `status`, `durationSeconds`, and `launchId`. The Android host rejects mismatched launch IDs/game/stage and forwards the JSON to Flutter as `gameResult`.

Only a result with `status=completed` reaches the existing Flutter score callback. Exiting early does not award a score. A failed race can return a failed result without a reward.

## Lifecycle
- Flutter waits for one result or an explicit exit event.
- Back navigation closes the GodotFragment and resolves the pending launch as exited.
- Flutter always requests `closeGame` in a finally block.
- A second simultaneous game launch is rejected.

## Acceptance checks
1. Godot project imports and headless startup succeeds.
2. Both game scenes load through the router with distinct launch envelopes.
3. Wrong launch ID, game code, or stage is rejected by the host.
4. Back/exit resolves the Flutter future without hanging.
5. Existing GameStagesPage remains the only stage-payment gate.
6. Integrated APK build succeeds; device lifecycle and gameplay tests remain a separate release gate.
