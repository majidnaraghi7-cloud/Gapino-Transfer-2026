extends Node3D

const DIAGNOSTIC_PREFIX := "[GAPINO][ROUTER]"

func _ready() -> void:
	var launch_config := _read_launch_config()
	var game_code := str(launch_config.get("gameCode", "mystery_case"))
	var scene_path := "res://speed_race.tscn" if game_code == "speed_race" else "res://mystery_case.tscn"
	var packed_scene := load(scene_path) as PackedScene
	if packed_scene == null:
		push_error("%s Could not load game scene: %s" % [DIAGNOSTIC_PREFIX, scene_path])
		_notify_bridge_error("SCENE_LOAD_FAILED: " + scene_path)
		return
	var game_instance := packed_scene.instantiate()
	game_instance.set_meta("gapino_launch_config", launch_config)
	add_child(game_instance)
	print("%s Started %s stage %s" % [DIAGNOSTIC_PREFIX, game_code, str(launch_config.get("stage", 1))])

func _read_launch_config() -> Dictionary:
	if Engine.has_singleton("GapinoHostPlugin"):
		var bridge = Engine.get_singleton("GapinoHostPlugin")
		if bridge != null and bridge.has_method("getLaunchConfig"):
			var raw := str(bridge.getLaunchConfig())
			var parsed: Variant = JSON.parse_string(raw)
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return {
		"gameCode": "mystery_case",
		"stage": 1,
		"ownerId": "editor-preview",
		"launchId": "editor-preview"
	}

func _notify_bridge_error(message: String) -> void:
	if not Engine.has_singleton("GapinoHostPlugin"):
		return
	var bridge = Engine.get_singleton("GapinoHostPlugin")
	if bridge != null and bridge.has_method("reportBridgeError"):
		bridge.reportBridgeError(message)
