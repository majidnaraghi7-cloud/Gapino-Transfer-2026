extends Node3D

# Godot 4.x embedded Android gameplay scene for Gapino Speed Race.
# Launch configuration and results are exchanged through GapinoHostPlugin.

const LANES := [-2.2, 0.0, 2.2]
const PLAYER_Z := 2.4
const DIAGNOSTIC_PREFIX := "[GAPINO][SPEEDRACE]"
const PERSIAN_FONT := preload("res://fonts/Vazirmatn-Regular.ttf")
const PERSIAN_DISPLAY_FONT := preload("res://fonts/Vazirmatn-Bold.ttf")

func _apply_persian_font(control: Control, bold := false) -> void:
	control.add_theme_font_override("font", PERSIAN_DISPLAY_FONT if bold else PERSIAN_FONT)


var rng := RandomNumberGenerator.new()
var player_lane := 1
var player: Node3D
var player_hitbox: Area3D
var hud_score: Label
var hud_time: Label
var hud_best: Label
var hud_status: Label
var hud_creator: Label
var left_button: Button
var right_button: Button
var start_button: Button
var pause_button: Button
var accelerate_button: Button
var brake_button: Button
var accelerating := false
var braking := false
var paused := false
var elapsed := 0.0
var score := 0
var speed := 16.0
var spawn_timer := 0.0
var running := false
var finished := false
var result_sent := false
var touch_start := Vector2.ZERO
var touch_active := false
var launch_config: Dictionary = {}
var stage_number := 1
var owner_id := "guest"
var launch_id := ""
var started_at_msec := 0
var best_score := 0
var best_score_file_path := ""

func _ready() -> void:
	launch_config = _read_launch_config()
	stage_number = clampi(int(launch_config.get("stage", 1)), 1, 4)
	owner_id = str(launch_config.get("ownerId", "guest"))
	launch_id = str(launch_config.get("launchId", "editor-preview"))
	var owner_scope := owner_id.sha256_text().substr(0, 16)
	best_score_file_path = "user://speed_race_best_%s_stage_%d.save" % [owner_scope, stage_number]
	_load_best_score()
	rng.randomize()
	_build_world()
	_build_player()
	_build_hud()
	_report("READY", "scene", "Speed Race scene initialized.")

func _read_launch_config() -> Dictionary:
	if Engine.has_singleton("GapinoHostPlugin"):
		var bridge = Engine.get_singleton("GapinoHostPlugin")
		if bridge != null and bridge.has_method("getLaunchConfig"):
			var parsed: Variant = JSON.parse_string(str(bridge.getLaunchConfig()))
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return {"gameCode":"speed_race","stage":1,"ownerId":"editor-preview","launchId":"editor-preview"}

func _report(code: String, stage: String, message: String, fatal := false) -> void:
	var line := "%s[%s][%s] %s" % [DIAGNOSTIC_PREFIX, code, stage, message]
	if fatal:
		push_error(line)
	else:
		push_warning(line)
	if is_instance_valid(hud_status):
		hud_status.text = "خطا %s • %s" % [code, stage]

func _material(color: Color, metallic := 0.0, roughness := 0.55) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material

func _box(parent: Node3D, node_name: String, position: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position
	parent.add_child(instance)
	return instance

func _build_world() -> void:
	var road_material := _material(Color(0.075, 0.09, 0.12), 0.12, 0.82)
	var line_material := _material(Color(0.86, 0.82, 0.7), 0.25, 0.35)
	var gold_material := _material(Color(0.9, 0.62, 0.22), 0.78, 0.28)
	var side_material := _material(Color(0.12, 0.15, 0.21), 0.45, 0.5)
	var tower_material := _material(Color(0.045, 0.065, 0.105), 0.38, 0.42)
	var window_material := _material(Color(0.95, 0.58, 0.22), 0.25, 0.3)
	window_material.emission_enabled = true
	window_material.emission = Color(0.9, 0.36, 0.08)
	window_material.emission_energy_multiplier = 0.65
	# Low-cost city silhouette: repeated modular towers, not expensive imported meshes.
	for z in range(-38, 10, 8):
		for side in [-1.0, 1.0]:
			var height := rng.randf_range(3.2, 7.0)
			var width := rng.randf_range(1.7, 2.8)
			var x: float = float(side) * rng.randf_range(7.0, 9.0)
			_box(self, "CityTower", Vector3(x, height * 0.5 - 0.1, float(z)), Vector3(width, height, 3.2), tower_material)
			for floor_index in range(1, 4):
				_box(self, "TowerWindowBand", Vector3(x, float(floor_index) * height * 0.23, float(z) + 1.62), Vector3(width * 0.68, 0.055, 0.035), window_material)
	_box(self, "Road", Vector3(0, -0.16, -13), Vector3(8.2, 0.3, 42), road_material)
	_box(self, "LeftShoulder", Vector3(-4.25, -0.05, -13), Vector3(0.25, 0.45, 42), gold_material)
	_box(self, "RightShoulder", Vector3(4.25, -0.05, -13), Vector3(0.25, 0.45, 42), gold_material)
	for z in range(-32, 8, 4):
		for x in [-1.1, 1.1]:
			_box(self, "LaneMarker", Vector3(x, 0.015, float(z)), Vector3(0.07, 0.035, 1.7), line_material)
	for z in range(-32, 8, 4):
		for x in [-5.0, 5.0]:
			_box(self, "TrackPillar", Vector3(x, 0.75, float(z)), Vector3(0.55, 1.5, 0.55), side_material)
	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.018, 0.025, 0.04)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.45, 0.5, 0.62)
	environment.ambient_light_energy = 0.65
	environment_node.environment = environment
	add_child(environment_node)
	var key_light := DirectionalLight3D.new()
	key_light.rotation = Vector3(-0.85, -0.35, 0.0)
	key_light.light_energy = 1.25
	key_light.shadow_enabled = true
	add_child(key_light)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 7.0, 11.5)
	camera.rotation = Vector3(deg_to_rad(-24.0), 0.0, 0.0)
	camera.current = true
	add_child(camera)

func _build_player() -> void:
	player = Node3D.new()
	player.name = "PlayerVehicle"
	player.position = Vector3(LANES[player_lane], 0.0, PLAYER_Z)
	add_child(player)
	# Collision is evaluated by Godot's 3D physics broadphase, not by lane-number guesses.
	player_hitbox = Area3D.new()
	player_hitbox.name = "VehicleHitbox"
	player_hitbox.collision_layer = 1
	player_hitbox.collision_mask = 2
	player_hitbox.monitoring = true
	player_hitbox.monitorable = true
	var player_collision := CollisionShape3D.new()
	var player_shape := BoxShape3D.new()
	player_shape.size = Vector3(1.15, 1.0, 1.85)
	player_collision.shape = player_shape
	player_collision.position = Vector3(0.0, 0.5, 0.0)
	player_hitbox.add_child(player_collision)
	player_hitbox.area_entered.connect(_on_player_area_entered)
	player.add_child(player_hitbox)
	var body_material := _material(Color(0.78, 0.12, 0.18), 0.72, 0.24)
	var glass_material := _material(Color(0.07, 0.15, 0.2), 0.55, 0.2)
	var wheel_material := _material(Color(0.025, 0.03, 0.04), 0.05, 0.88)
	_box(player, "VehicleBody", Vector3(0, 0.48, 0), Vector3(1.25, 0.55, 2.0), body_material)
	_box(player, "VehicleCabin", Vector3(0, 0.92, -0.12), Vector3(0.9, 0.45, 0.9), glass_material)
	for x in [-0.68, 0.68]:
		for z in [-0.62, 0.62]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.22
			wheel_mesh.bottom_radius = 0.22
			wheel_mesh.height = 0.16
			wheel.mesh = wheel_mesh
			wheel.material_override = wheel_material
			wheel.rotation.z = deg_to_rad(90.0)
			wheel.position = Vector3(x, 0.28, z)
			player.add_child(wheel)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	_apply_persian_font(panel)
	panel.position = Vector2(16, 14)
	panel.size = Vector2(360, 100)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	_apply_persian_font(stack)
	panel.add_child(stack)
	var title := Label.new()
	_apply_persian_font(title, true)
	title.text = "GAPINO  •  SPEED RACE  •  STAGE %d" % stage_number
	title.add_theme_color_override("font_color", Color(1.0, 0.79, 0.43))
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 2)
	stack.add_child(title)
	hud_creator = Label.new()
	_apply_persian_font(hud_creator)
	hud_creator.text = "Majid Naraghizadeh"
	hud_creator.add_theme_font_size_override("font_size", 12)
	hud_creator.add_theme_color_override("font_color", Color(0.88, 0.72, 0.46))
	hud_creator.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_creator.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	hud_creator.position = Vector2(-250, 16)
	hud_creator.size = Vector2(230, 24)
	layer.add_child(hud_creator)
	hud_score = Label.new()
	_apply_persian_font(hud_score)
	hud_score.text = "امتیاز: ۰"
	stack.add_child(hud_score)
	hud_time = Label.new()
	_apply_persian_font(hud_time)
	hud_time.text = "زمان: ۰"
	stack.add_child(hud_time)
	hud_best = Label.new()
	_apply_persian_font(hud_best)
	hud_best.text = "رکورد: %d" % best_score
	stack.add_child(hud_best)
	hud_status = Label.new()
	_apply_persian_font(hud_status, true)
	hud_status.text = "برای شروع مسابقه آماده‌ای؟"
	hud_status.position = Vector2(16, 148)
	hud_status.size = Vector2(508, 42)
	hud_status.add_theme_font_size_override("font_size", 20)
	hud_status.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
	layer.add_child(hud_status)
	left_button = _make_button(layer, "◀", Vector2(24, 440), Vector2(100, 72), _move_left)
	right_button = _make_button(layer, "▶", Vector2(140, 440), Vector2(100, 72), _move_right)
	accelerate_button = _make_button(layer, "گاز +", Vector2(270, 440), Vector2(112, 72), Callable())
	brake_button = _make_button(layer, "ترمز", Vector2(394, 440), Vector2(112, 72), Callable())
	pause_button = _make_button(layer, "توقف", Vector2(518, 440), Vector2(112, 72), _toggle_pause)
	start_button = _make_button(layer, "شروع مسابقه", Vector2.ZERO, Vector2(240, 64), _start_race)
	accelerate_button.button_down.connect(func(): accelerating = true)
	accelerate_button.button_up.connect(func(): accelerating = false)
	brake_button.button_down.connect(func(): braking = true)
	brake_button.button_up.connect(func(): braking = false)
	get_viewport().size_changed.connect(_layout_touch_controls)
	_layout_touch_controls()
	_update_hud()

func _layout_touch_controls() -> void:
	# Keep every touch control inside the actual portrait/landscape viewport.
	# The old fixed 930px row was clipped by the project's 540px portrait width.
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	if is_instance_valid(hud_creator):
		hud_creator.set_anchors_preset(Control.PRESET_TOP_LEFT)
		hud_creator.position = Vector2(16.0, 116.0)
		hud_creator.size = Vector2(minf(230.0, viewport_size.x - 32.0), 24.0)
	if is_instance_valid(hud_status):
		hud_status.position = Vector2(16.0, 144.0)
		hud_status.size = Vector2(maxf(180.0, viewport_size.x - 32.0), 42.0)
	var bottom_y := maxf(16.0, viewport_size.y - 104.0)
	var layout_scale := clampf((viewport_size.x - 32.0) / 436.0, 0.55, 1.0)
	var side_width := 76.0 * layout_scale
	var left_width := 84.0 * layout_scale
	var gap := 8.0 * layout_scale
	var control_height := 68.0 * layout_scale
	left_button.position = Vector2(16.0, bottom_y)
	left_button.size = Vector2(left_width, control_height)
	right_button.position = Vector2(16.0 + left_width + gap, bottom_y)
	right_button.size = Vector2(left_width, control_height)
	var left_group_width := left_width * 2.0 + gap
	var right_start := 16.0 + left_group_width + 16.0 * layout_scale
	accelerate_button.position = Vector2(right_start, bottom_y)
	accelerate_button.size = Vector2(side_width, control_height)
	brake_button.position = Vector2(right_start + side_width + gap, bottom_y)
	brake_button.size = Vector2(side_width, control_height)
	pause_button.position = Vector2(right_start + (side_width + gap) * 2.0, bottom_y)
	pause_button.size = Vector2(side_width, control_height)
	for control in [left_button, right_button, accelerate_button, brake_button, pause_button]:
		control.add_theme_font_size_override("font_size", maxi(14, int(22.0 * layout_scale)))
	var start_width := minf(240.0, viewport_size.x - 32.0)
	start_button.position = Vector2((viewport_size.x - start_width) * 0.5, maxf(150.0, bottom_y - 82.0 * layout_scale))
	start_button.size = Vector2(start_width, 64.0 * layout_scale)
	start_button.add_theme_font_size_override("font_size", maxi(14, int(22.0 * layout_scale)))

func _make_button(parent: Node, caption: String, position: Vector2, size: Vector2, action: Callable) -> Button:
	var button := Button.new()
	_apply_persian_font(button)
	button.text = caption
	button.position = position
	button.size = size
	button.add_theme_font_size_override("font_size", 22)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _start_race() -> void:
	for hazard in get_tree().get_nodes_in_group("race_hazards"):
		hazard.queue_free()
	elapsed = 0.0
	accelerating = false
	braking = false
	paused = false
	pause_button.text = "توقف"
	score = 0
	speed = 16.0
	spawn_timer = 0.45
	player_lane = 1
	player.position.x = LANES[player_lane]
	running = true
	finished = false
	result_sent = false
	started_at_msec = Time.get_ticks_msec()
	pause_button.disabled = false
	start_button.text = "در حال مسابقه"
	start_button.disabled = true
	hud_status.text = "با لمس چپ و راست یا کشیدن انگشت، مسیر را عوض کن."
	_update_hud()

func _toggle_pause() -> void:
	if finished:
		return
	if running:
		running = false
		paused = true
		accelerating = false
		braking = false
		pause_button.text = "ادامه"
		hud_status.text = "مسابقه متوقف شد؛ برای ادامه لمس کن."
	elif paused:
		running = true
		paused = false
		pause_button.text = "توقف"
		hud_status.text = "مسابقه ادامه یافت."

func _move_left() -> void:
	_change_lane(-1)

func _move_right() -> void:
	_change_lane(1)

func _change_lane(direction: int) -> void:
	if not running:
		return
	player_lane = clampi(player_lane + direction, 0, 2)
	var tween := create_tween()
	tween.tween_property(player, "position:x", LANES[player_lane], 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			touch_start = event.position
			touch_active = true
		elif touch_active:
			var dx: float = event.position.x - touch_start.x
			if absf(dx) > _swipe_threshold():
				_change_lane(-1 if dx < 0.0 else 1)
			touch_active = false
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_LEFT or event.keycode == KEY_A:
			_move_left()
		elif event.keycode == KEY_RIGHT or event.keycode == KEY_D:
			_move_right()
	elif event is InputEventMouseButton and event.pressed:
		touch_start = event.position
		touch_active = true
	elif event is InputEventMouseButton and not event.pressed and touch_active:
		var dx: float = event.position.x - touch_start.x
		if absf(dx) > _swipe_threshold():
			_change_lane(-1 if dx < 0.0 else 1)
		touch_active = false

func _swipe_threshold() -> float:
	var viewport_width := get_viewport().get_visible_rect().size.x
	return clampf(viewport_width * 0.06, 24.0, 64.0)

func _spawn_hazard() -> void:
	var hazard := Area3D.new()
	hazard.name = "TrafficHazard"
	hazard.add_to_group("race_hazards")
	hazard.collision_layer = 2
	hazard.collision_mask = 0
	hazard.monitoring = false
	hazard.monitorable = true
	var hazard_collision := CollisionShape3D.new()
	var hazard_shape := BoxShape3D.new()
	hazard_shape.size = Vector3(1.2, 1.0, 1.8)
	hazard_collision.shape = hazard_shape
	hazard_collision.position = Vector3(0.0, 0.5, 0.0)
	hazard.add_child(hazard_collision)
	var lane := rng.randi_range(0, 2)
	hazard.set_meta("lane", lane)
	hazard.position = Vector3(LANES[lane], 0.0, -34.0)
	var body_material := _material(Color(0.95, 0.48, 0.12), 0.62, 0.28)
	var glass_material := _material(Color(0.1, 0.2, 0.26), 0.5, 0.18)
	_box(hazard, "HazardBody", Vector3(0, 0.48, 0), Vector3(1.25, 0.55, 1.9), body_material)
	_box(hazard, "HazardCabin", Vector3(0, 0.9, -0.08), Vector3(0.88, 0.4, 0.82), glass_material)
	add_child(hazard)

func _on_player_area_entered(area: Area3D) -> void:
	if not running or finished or not area.is_in_group("race_hazards"):
		return
	_report("COLLISION", "physics", "3D vehicle and traffic hitboxes overlapped.")
	_finish_race(false)

func _physics_process(delta: float) -> void:
	if not running:
		return
	elapsed += delta
	var stage_pressure := float(stage_number - 1) * 1.15
	var target_speed := minf(29.0 + stage_pressure, 16.0 + elapsed * 0.32 + stage_pressure)
	if accelerating:
		target_speed = minf(34.0, target_speed * 1.22)
	if braking:
		target_speed = maxf(8.0, target_speed * 0.58)
	speed = move_toward(speed, target_speed, 12.0 * delta)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		_spawn_hazard()
		spawn_timer = maxf(0.55, 1.45 - elapsed * 0.009 - float(stage_number - 1) * 0.07)
	for hazard in get_tree().get_nodes_in_group("race_hazards"):
		hazard.position.z += speed * delta
		if hazard.position.z > PLAYER_Z + 2.0:
			hazard.queue_free()
			score += 100 + int(elapsed / 10.0) * 20
	_update_hud()
	if elapsed >= 60.0:
		_finish_race(true)

func _finish_race(completed: bool) -> void:
	if finished:
		return
	finished = true
	running = false
	paused = false
	accelerating = false
	braking = false
	pause_button.disabled = true
	start_button.disabled = false
	start_button.text = "مسابقه دوباره"
	if completed:
		hud_status.text = "پایان مسابقه! امتیاز نهایی: %d" % score
		if score > best_score:
			best_score = score
			_save_best_score()
	else:
		hud_status.text = "برخورد با مانع؛ امتیاز این دور: %d" % score
	_send_game_result(score if completed else 0, "completed" if completed else "failed")
	_update_hud()

func _send_game_result(final_score: int, result_status: String) -> void:
	if result_sent:
		_report("RESULT-DUPLICATE", "result", "A result was already submitted for this race session.")
		return
	result_sent = true
	if not Engine.has_singleton("GapinoHostPlugin"):
		_report("BRIDGE-001", "result", "GapinoHostPlugin singleton is unavailable; result was not delivered.", true)
		return
	var bridge = Engine.get_singleton("GapinoHostPlugin")
	if bridge == null or not bridge.has_method("submitGameResult"):
		_report("BRIDGE-002", "result", "Bridge does not expose submitGameResult(json).", true)
		return
	var payload := {
		"gameCode": "speed_race",
		"stage": stage_number,
		"score": maxi(0, final_score),
		"status": result_status,
		"durationSeconds": maxi(0, int((Time.get_ticks_msec() - started_at_msec) / 1000)),
		"launchId": launch_id
	}
	bridge.submitGameResult(JSON.stringify(payload))

func _load_best_score() -> void:
	if not FileAccess.file_exists(best_score_file_path):
		return
	var raw := FileAccess.get_file_as_string(best_score_file_path).strip_edges()
	if not raw.is_valid_int():
		_report("SAVE-002", "best-score", "Stored best score is invalid; default score was retained.")
		return
	best_score = maxi(0, int(raw))

func _save_best_score() -> void:
	var file := FileAccess.open(best_score_file_path, FileAccess.WRITE)
	if file == null:
		_report("SAVE-001", "best-score", "Could not persist the local best score.")
		return
	file.store_string(str(best_score))
	file.close()

func _update_hud() -> void:
	if is_instance_valid(hud_score):
		hud_score.text = "امتیاز: %d" % score
	if is_instance_valid(hud_time):
		hud_time.text = "زمان: %d ثانیه" % int(maxf(0.0, 60.0 - elapsed))
	if is_instance_valid(hud_best):
		hud_best.text = "رکورد: %d" % best_score
