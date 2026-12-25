#!/usr/bin/env python3
"""Static contract checks for the Flutter ↔ Godot integration."""

from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def read(path: str) -> str:
    target = ROOT / path
    if not target.is_file():
        raise SystemExit(f"[BRIDGE-CHECK] Missing required file: {path}")
    return target.read_text(encoding="utf-8")


hub = read("lib/board_games_hub.dart")
bridge = read("lib/godot_game_bridge.dart")
stages = read("lib/game_stages_page.dart")
host = read("tooling/prepare_godot_flutter_android.py")
router = read("games/godot-proof/game_router.gd")
mystery = read("games/godot-proof/main.gd")
race = read("games/godot-proof/speed_race.gd")

checks = {
    "stage selector remains in the launch path": "GameStagesPage(gameCode: gameCode" in hub,
    "Flutter launches Godot, not the legacy Flutter game pages": "GodotGameBridge.launchGame(" in hub
        and "Real3DSpeedRacePage" not in hub and "Real3DMysteryCasePage" not in hub,
    "both approved game codes are constrained in Dart": "'speed_race', 'mystery_case'" in bridge,
    "stage range is validated before bridge launch": "stage > 4" in bridge,
    "launch IDs are included in launch envelopes": "'launchId': launchId" in bridge,
    "only completed games reach the score callback": "result.status == 'completed'" in bridge,
    "account changes invalidate stale game results": "ownerAfterGame" in bridge,
    "server remains responsible for paid stage unlocks": "unlockGameStage(widget.gameCode, stage)" in stages,
    "host exposes launch configuration": "fun getLaunchConfig(): String" in host,
    "host validates returned launch identity": 'expected.optString("launchId") == actual.optString("launchId")' in host,
    "host forwards structured game results": 'invokeMethod("gameResult", payload)' in host,
    "router selects both Godot scenes": 'res://speed_race.tscn' in router and 'res://mystery_case.tscn' in router,
    "Mystery Case sends structured result": '"gameCode": "mystery_case"' in mystery and "submitGameResult" in mystery,
    "Speed Race sends structured result": '"gameCode": "speed_race"' in race and "submitGameResult" in race,
    "Speed Race records are scoped by account and stage": "speed_race_best_%s_stage_%d.save" in race and "_save_best_score()" in race,
    "Godot receives no bearer token": "Authorization" not in bridge and "gapino_token" not in bridge,
}

failed = [name for name, passed in checks.items() if not passed]
for name, passed in checks.items():
    print(("[PASS] " if passed else "[FAIL] ") + name)
if failed:
    raise SystemExit(f"[BRIDGE-CHECK] {len(failed)} contract check(s) failed.")
print(f"[BRIDGE-CHECK] {len(checks)} checks passed.")
