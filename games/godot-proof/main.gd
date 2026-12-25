extends Node3D

# First playable vertical-slice prototype: Mystery Case / Room 13.
# All geometry is procedural so the Android proof build needs no external assets.

var camera: Camera3D
var hud: CanvasLayer
var top_bar: ColorRect
var bottom_bar: ColorRect
var heading_label: Label
var creator_label: Label
var case_board_button: Button
var status_label: Label
var detail_label: Label
var count_label: Label
var collected: Dictionary = {}
var evidence_total := 6
var drag_origin := Vector2.ZERO
var drag_last := Vector2.ZERO
var dragging := false
var moved := false
var interview_panel: PanelContainer
var interview_title: Label
var interview_detail: Label
var interview_choices: VBoxContainer
var active_suspect := ""
var interview_progress: Dictionary = {}
var case_board_panel: PanelContainer
var case_board_label: Label
var verdict_panel: PanelContainer
var verdict_result: Label
var verdict_submitted := false
var verdict_suspect_id := ""
var launch_config: Dictionary = {}
var stage_number := 1
var owner_id := "guest"
var launch_id := ""
var progress_file_path := "user://room13_progress_guest_stage_1.json"
var started_at_msec := 0

const DIAGNOSTIC_PREFIX := "[GAPINO][ROOM13]"
const PERSIAN_FONT := preload("res://fonts/Vazirmatn-Regular.ttf")
const PERSIAN_DISPLAY_FONT := preload("res://fonts/Vazirmatn-Bold.ttf")

func _apply_persian_font(control: Control, bold := false) -> void:
	control.add_theme_font_override("font", PERSIAN_DISPLAY_FONT if bold else PERSIAN_FONT)


func _report_diagnostic(code: String, stage: String, message: String, fatal := false) -> void:
	var entry := "%s[%s][%s] %s" % [DIAGNOSTIC_PREFIX, code, stage, message]
	if fatal:
		push_error(entry)
	else:
		push_warning(entry)
	if is_instance_valid(status_label):
		status_label.text = "خطا در %s — کد %s" % [stage, code]
	if is_instance_valid(detail_label):
		detail_label.text = "عملیات کامل نشد. کد گزارش: %s. جزئیات فنی در گزارش خطا ثبت شد." % code


const EVIDENCE := [
	{"id":"phone", "title":"تلفن همراه", "detail":"ریز تماس هتل، تماس ورودی از اتاق مدیر به اتاق ۱۳ را در ساعت ۲۲:۱۴ ثبت کرده است.", "pos":Vector3(-1.75, 0.862, -3.05), "color":Color(0.16,0.19,0.24)},
	{"id":"glass", "title":"لیوان شکسته", "detail":"آزمایشگاه اثر انگشت لیلا را روی سطح داخلی لیوان تأیید کرده؛ گزارش نظافت ثبت می‌کند لیوان پس از ساعت ۲۱ پاک شده بود.", "pos":Vector3(2.2, 0.70, -3.35), "color":Color(0.42,0.8,0.88)},
	{"id":"note", "title":"یادداشت پاره‌شده", "detail":"یادداشت زمان‌دار با امضای آرش: «ساعت ۲۳:۱۰ از راهروی شرقی خارج می‌شوم»؛ زمان با انکار حضور او سازگار نیست.", "pos":Vector3(-0.85, 0.846, -3.05), "color":Color(0.88,0.76,0.52)},
	{"id":"key", "title":"کلید اتاق", "detail":"دفتر تحویل، امضای آرش برای دریافت کلید یدکی در ساعت ۲۱:۵۰ و بازگشت آن در ۲۲:۳۰ را ثبت کرده است.", "pos":Vector3(-1.2, 0.865, -2.78), "color":Color(0.88,0.68,0.2)},
	{"id":"photo", "title":"عکس قدیمی", "detail":"سه مظنون در عکس حضور دارند؛ یکی از آن‌ها پشت به دوربین ایستاده است.", "pos":Vector3(-2.7, 1.55, -4.87), "color":Color(0.72,0.62,0.48)},
	{"id":"case", "title":"چمدان قفل‌شده", "detail":"قفل چمدان دست‌کاری شده؛ شماره حک‌شده روی آن ۱۳ است.", "pos":Vector3(2.15, 0.14, -1.55), "color":Color(0.34,0.22,0.16)}
]

func _read_launch_config() -> Dictionary:
	if Engine.has_singleton("GapinoHostPlugin"):
		var bridge = Engine.get_singleton("GapinoHostPlugin")
		if bridge != null and bridge.has_method("getLaunchConfig"):
			var parsed: Variant = JSON.parse_string(str(bridge.getLaunchConfig()))
			if typeof(parsed) == TYPE_DICTIONARY:
				return parsed
	return {"gameCode":"mystery_case","stage":1,"ownerId":"editor-preview","launchId":"editor-preview"}

func _ready() -> void:
	launch_config = _read_launch_config()
	stage_number = clampi(int(launch_config.get("stage", 1)), 1, 4)
	owner_id = str(launch_config.get("ownerId", "guest"))
	launch_id = str(launch_config.get("launchId", "editor-preview"))
	var owner_scope := owner_id.sha256_text().substr(0, 16)
	progress_file_path = "user://room13_progress_%s_stage_%d.json" % [owner_scope, stage_number]
	started_at_msec = Time.get_ticks_msec()
	_build_room()
	_build_camera()
	_build_hud()
	_build_interview_panel()
	_build_case_board()
	_build_verdict_panel()
	get_viewport().size_changed.connect(_layout_responsive_hud)
	_layout_responsive_hud()
	_build_evidence()
	_build_suspects()
	_load_case_progress()
	_update_hud()

func _build_room() -> void:
	_add_box("Floor", Vector3(0,-0.12,-1), Vector3(8,0.24,8), Color(0.16,0.18,0.2))
	_add_box("BackWall", Vector3(0,1.5,-5), Vector3(8,3,0.2), Color(0.22,0.24,0.27))
	_add_box("LeftWall", Vector3(-4,1.5,-1), Vector3(0.2,3,8), Color(0.18,0.2,0.23))
	_add_box("RightWall", Vector3(4,1.5,-1), Vector3(0.2,3,8), Color(0.18,0.2,0.23))
	_add_box("Ceiling", Vector3(0,3.05,-1), Vector3(8,0.1,8), Color(0.12,0.13,0.16))
	# Furniture and architectural details.
	_add_box("DeskTop", Vector3(-1.25,0.78,-3.05), Vector3(2.2,0.12,0.9), Color(0.28,0.16,0.1))
	_add_box("DeskLegA", Vector3(-2.15,0.38,-2.75), Vector3(0.12,0.76,0.12), Color(0.12,0.09,0.07))
	_add_box("DeskLegB", Vector3(-0.35,0.38,-2.75), Vector3(0.12,0.76,0.12), Color(0.12,0.09,0.07))
	_add_box("BedBase", Vector3(2.25,0.28,-3.35), Vector3(2.2,0.45,1.5), Color(0.24,0.22,0.2))
	_add_box("BedCover", Vector3(2.25,0.54,-3.35), Vector3(2.18,0.12,1.48), Color(0.34,0.12,0.15))
	_add_box("Window", Vector3(0,1.9,-4.87), Vector3(1.8,1.35,0.06), Color(0.08,0.17,0.25), 0.5)
	_add_box("Door", Vector3(-3.65,1.1,1.7), Vector3(0.12,2.2,1.3), Color(0.19,0.11,0.08))
	_add_box("Rug", Vector3(0.3,0.015,-1.1), Vector3(3.2,0.025,2.0), Color(0.22,0.12,0.13))
	# Architectural trim, wall panels and a compact evidence shelf add depth
	# while keeping the scene procedural and inexpensive on mobile GPUs.
	_add_box("BackWallGoldTrim", Vector3(0,0.18,-4.86), Vector3(7.65,0.055,0.045), Color(0.62,0.43,0.19), 0.72)
	_add_box("LeftWallTrim", Vector3(-3.86,0.18,-1), Vector3(0.045,0.055,7.65), Color(0.62,0.43,0.19), 0.72)
	_add_box("RightWallTrim", Vector3(3.86,0.18,-1), Vector3(0.045,0.055,7.65), Color(0.62,0.43,0.19), 0.72)
	_add_box("EvidenceShelf", Vector3(3.38,1.22,-4.55), Vector3(0.62,0.08,0.42), Color(0.22,0.14,0.09), 0.18)
	_add_box("ShelfSupport", Vector3(3.38,0.88,-4.55), Vector3(0.08,0.62,0.08), Color(0.12,0.09,0.07), 0.25)
	_add_box("WallFrameOuter", Vector3(-3.05,1.92,-4.84), Vector3(0.82,0.92,0.08), Color(0.58,0.4,0.18), 0.78)
	_add_box("WallFrameInner", Vector3(-3.05,1.92,-4.78), Vector3(0.68,0.78,0.035), Color(0.045,0.075,0.11), 0.22)
	for tile_index in range(1, 8):
		var tile_x := -3.5 + float(tile_index) * 1.0
		_add_box("FloorInlay", Vector3(tile_x,0.006,0.0), Vector3(0.012,0.008,7.4), Color(0.28,0.23,0.17), 0.35)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0,2.65,-2.5)
	lamp.light_color = Color(1.0,0.72,0.48)
	lamp.light_energy = 1.1
	lamp.omni_range = 7.0
	add_child(lamp)
	var key_light := DirectionalLight3D.new()
	key_light.rotation = Vector3(-0.9,-0.45,0)
	key_light.light_energy = 0.55
	key_light.shadow_enabled = true
	add_child(key_light)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.025,0.03,0.045)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.34,0.38,0.48)
	environment.ambient_light_energy = 0.45
	env.environment = environment
	add_child(env)

func _add_box(node_name: String, pos: Vector3, dimensions: Vector3, tint: Color, metal := 0.0) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metal
	material.roughness = 0.62
	mesh_instance.material_override = material
	mesh_instance.position = pos
	add_child(mesh_instance)
	return mesh_instance

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0,1.62,3.35)
	camera.rotation = Vector3(-0.06,0,0)
	camera.fov = 72.0
	camera.current = true
	add_child(camera)

func _build_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	top_bar = ColorRect.new()
	top_bar.position = Vector2(0,0)
	top_bar.size = Vector2(900,76)
	top_bar.color = Color(0.035,0.045,0.065,0.88)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(top_bar)
	heading_label = Label.new()
	_apply_persian_font(heading_label, true)
	heading_label.text = "پرونده مرموز  /  اتاق شماره ۱۳  •  مرحله %d" % stage_number
	heading_label.position = Vector2(20,12)
	heading_label.add_theme_font_size_override("font_size",24)
	heading_label.add_theme_color_override("font_color",Color(0.94,0.78,0.48))
	heading_label.add_theme_color_override("font_shadow_color",Color(0.0,0.0,0.0,0.85))
	heading_label.add_theme_constant_override("shadow_offset_x",2)
	heading_label.add_theme_constant_override("shadow_offset_y",2)
	heading_label.size = Vector2(250,34)
	hud.add_child(heading_label)
	creator_label = Label.new()
	_apply_persian_font(creator_label)
	creator_label.text = "Majid Naraghizadeh"
	creator_label.position = Vector2(285,10)
	creator_label.size = Vector2(235,24)
	creator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	creator_label.add_theme_font_size_override("font_size",12)
	creator_label.add_theme_color_override("font_color",Color(0.88,0.72,0.46))
	hud.add_child(creator_label)
	count_label = Label.new()
	_apply_persian_font(count_label)
	count_label.position = Vector2(20,43)
	count_label.add_theme_font_size_override("font_size",16)
	count_label.add_theme_color_override("font_color",Color(0.82,0.86,0.92))
	count_label.size = Vector2(500,26)
	hud.add_child(count_label)
	var reticle := Label.new()
	_apply_persian_font(reticle)
	reticle.text = "+"
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.position = Vector2(-12,-22)
	reticle.size = Vector2(24,44)
	reticle.add_theme_font_size_override("font_size",32)
	reticle.add_theme_color_override("font_color",Color(1,0.86,0.58,0.9))
	reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(reticle)
	bottom_bar = ColorRect.new()
	bottom_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom_bar.position = Vector2(0,-112)
	bottom_bar.size = Vector2(900,112)
	bottom_bar.color = Color(0.025,0.035,0.055,0.9)
	bottom_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(bottom_bar)
	detail_label = Label.new()
	_apply_persian_font(detail_label)
	detail_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	detail_label.position = Vector2(22,-100)
	detail_label.size = Vector2(-44,82)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_label.add_theme_font_size_override("font_size",18)
	detail_label.add_theme_color_override("font_color",Color(0.9,0.92,0.96))
	detail_label.text = "برای چرخاندن دید، صفحه را بکشید؛ نشانه را روی مدرک قرار دهید و لمس کنید."
	hud.add_child(detail_label)
	status_label = Label.new()
	_apply_persian_font(status_label)
	status_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	status_label.position = Vector2(-250,18)
	status_label.size = Vector2(230,34)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size",17)
	status_label.add_theme_color_override("font_color",Color(0.7,0.9,0.76))
	hud.add_child(status_label)

 

func _layout_responsive_hud() -> void:
	# Fit the investigation HUD and all modal panels to the actual phone viewport.
	var viewport_size := get_viewport().get_visible_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	if is_instance_valid(top_bar):
		top_bar.size = Vector2(viewport_size.x, 76.0)
	if is_instance_valid(bottom_bar):
		bottom_bar.size = Vector2(viewport_size.x, 112.0)
	if is_instance_valid(heading_label):
		heading_label.size = Vector2(maxf(170.0, viewport_size.x - 300.0), 34.0)
	if is_instance_valid(creator_label):
		creator_label.position = Vector2(viewport_size.x - 250.0, 8.0)
		creator_label.size = Vector2(230.0, 22.0)
	if is_instance_valid(status_label):
		status_label.position = Vector2(-250.0, 38.0)
		status_label.size = Vector2(230.0, 28.0)
	if is_instance_valid(count_label):
		count_label.size = Vector2(maxf(160.0, viewport_size.x - 290.0), 26.0)
	if is_instance_valid(detail_label):
		detail_label.size = Vector2(-44.0, 82.0)
	if is_instance_valid(case_board_button):
		case_board_button.position = Vector2(-236.0, 58.0)
	var interview_size := Vector2(maxf(1.0, minf(660.0, viewport_size.x - 32.0)), maxf(1.0, minf(350.0, viewport_size.y - 180.0)))
	if is_instance_valid(interview_panel):
		interview_panel.size = interview_size
		interview_panel.position = -interview_size * 0.5
	var board_size := Vector2(maxf(1.0, minf(680.0, viewport_size.x - 32.0)), maxf(1.0, minf(440.0, viewport_size.y - 150.0)))
	if is_instance_valid(case_board_panel):
		case_board_panel.size = board_size
		case_board_panel.position = -board_size * 0.5
	var verdict_size := Vector2(maxf(1.0, minf(620.0, viewport_size.x - 32.0)), maxf(1.0, minf(380.0, viewport_size.y - 150.0)))
	if is_instance_valid(verdict_panel):
		verdict_panel.size = verdict_size
		verdict_panel.position = -verdict_size * 0.5


func _build_interview_panel() -> void:
	interview_panel = PanelContainer.new()
	_apply_persian_font(interview_panel)
	interview_panel.set_anchors_preset(Control.PRESET_CENTER)
	interview_panel.position = Vector2(-330, -175)
	interview_panel.size = Vector2(660, 350)
	interview_panel.visible = false
	hud.add_child(interview_panel)
	var layout := VBoxContainer.new()
	_apply_persian_font(layout)
	layout.add_theme_constant_override("separation", 10)
	interview_panel.add_child(layout)
	interview_title = Label.new()
	_apply_persian_font(interview_title, true)
	interview_title.add_theme_font_size_override("font_size", 23)
	interview_title.add_theme_color_override("font_color", Color(0.94, 0.78, 0.48))
	layout.add_child(interview_title)
	interview_detail = Label.new()
	_apply_persian_font(interview_detail)
	interview_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	interview_detail.custom_minimum_size = Vector2(0, 76)
	interview_detail.add_theme_font_size_override("font_size", 17)
	layout.add_child(interview_detail)
	interview_choices = VBoxContainer.new()
	_apply_persian_font(interview_choices)
	layout.add_child(interview_choices)
	var close_button := Button.new()
	_apply_persian_font(close_button)
	close_button.text = "بازگشت به بررسی اتاق"
	close_button.pressed.connect(func(): interview_panel.hide())
	layout.add_child(close_button)

func _build_suspects() -> void:
	var people := [
		{"id":"manager", "name":"آرش — مدیر هتل", "pos":Vector3(-2.65, 0.0, -1.0), "color":Color(0.22, 0.32, 0.48)},
		{"id":"guest", "name":"نادر — مهمان طبقه سوم", "pos":Vector3(2.65, 0.0, -1.0), "color":Color(0.42, 0.24, 0.22)},
		{"id":"staff", "name":"لیلا — مسئول خدمات", "pos":Vector3(0.0, 0.0, -4.15), "color":Color(0.22, 0.39, 0.31)}
	]
	for person in people:
		var body := StaticBody3D.new()
		body.name = "Suspect_" + str(person.id)
		body.position = person.pos
		body.set_meta("suspect_id", person.id)
		var collision := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = 0.34
		capsule.height = 1.75
		collision.shape = capsule
		collision.position.y = 0.88
		body.add_child(collision)
		var torso := MeshInstance3D.new()
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.34
		torso_mesh.height = 1.45
		torso.mesh = torso_mesh
		var material := StandardMaterial3D.new()
		material.albedo_color = person.color
		material.roughness = 0.72
		torso.material_override = material
		torso.position.y = 0.78
		body.add_child(torso)

		# Simple articulated silhouette: arms, legs and a subtle hair cap
		# make each suspect read as a person rather than a floating capsule.
		for side in [-1.0, 1.0]:
			var arm := MeshInstance3D.new()
			var arm_mesh := CapsuleMesh.new()
			arm_mesh.radius = 0.12
			arm_mesh.height = 0.78
			arm.mesh = arm_mesh
			arm.material_override = material
			arm.position = Vector3(side * 0.39, 0.76, 0.0)
			arm.rotation.z = -side * 0.16
			body.add_child(arm)

			var leg := MeshInstance3D.new()
			var leg_mesh := CapsuleMesh.new()
			leg_mesh.radius = 0.145
			leg_mesh.height = 0.72
			leg.mesh = leg_mesh
			leg.material_override = material
			leg.position = Vector3(side * 0.17, 0.19, 0.015)
			body.add_child(leg)

			var shoe := MeshInstance3D.new()
			var shoe_mesh := BoxMesh.new()
			shoe_mesh.size = Vector3(0.27, 0.12, 0.42)
			shoe.mesh = shoe_mesh
			var shoe_material := StandardMaterial3D.new()
			shoe_material.albedo_color = Color(0.055, 0.06, 0.075)
			shoe.material_override = shoe_material
			shoe.position = Vector3(side * 0.17, 0.055, 0.09)
			body.add_child(shoe)

		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.22
		head_mesh.height = 0.44
		head.mesh = head_mesh
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(0.72, 0.54, 0.42)
		head.material_override = skin
		head.position.y = 1.68
		body.add_child(head)
		var hair := MeshInstance3D.new()
		var hair_mesh := SphereMesh.new()
		hair_mesh.radius = 0.225
		hair_mesh.height = 0.16
		hair.mesh = hair_mesh
		var hair_material := StandardMaterial3D.new()
		hair_material.albedo_color = Color(0.075, 0.065, 0.06)
		hair_material.roughness = 0.88
		hair.material_override = hair_material
		hair.position.y = 1.84
		body.add_child(hair)
		var name_tag := Label3D.new()
		name_tag.text = person.name
		name_tag.position.y = 2.12
		name_tag.font_size = 34
		name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		body.add_child(name_tag)
		add_child(body)

func _open_interview(suspect_id: String) -> void:
	active_suspect = suspect_id
	for child in interview_choices.get_children():
		child.queue_free()
	var names := {
		"manager":"آرش — مدیر هتل",
		"guest":"نادر — مهمان طبقه سوم",
		"staff":"لیلا — مسئول خدمات"
	}
	interview_title.text = "بازجویی: " + str(names.get(suspect_id, "مظنون"))
	interview_detail.text = "پرسش‌ها با پیدا کردن مدارک پرونده فعال می‌شوند. پاسخ‌ها را با شواهد تطبیق بده."
	var options := []
	if suspect_id == "manager":
		options = [
			{"id":"corridor", "evidence":"note", "label":"مواجهه با یادداشت راهروی شرقی", "reply":"آرش حضور در راهروی شرقی را انکار می‌کند؛ اما یادداشت امضاشدهٔ خودش خروج از همان راهرو در ساعت ۲۳:۱۰ را ثبت کرده است."},
			{"id":"key", "evidence":"key", "label":"پرسش درباره کلید یدکی", "reply":"آرش می‌گوید کلید را تحویل نگرفته؛ دفتر تحویل با امضای او دریافت و بازگرداندن کلید را ثبت کرده است. این تناقض، دروغ درباره دسترسی را نشان می‌دهد؛ نه به‌تنهایی ارتکاب جرم را."}
		]
	elif suspect_id == "guest":
		options = [
			{"id":"phone", "evidence":"phone", "label":"مواجهه با تماس ساعت ۲۲:۱۴", "reply":"نادر می‌گوید هیچ تماسی دریافت نکرده؛ ریز تماس، تماس ورودی از اتاق مدیر به اتاق ۱۳ را در همان ساعت ثبت کرده است."},
			{"id":"photo", "evidence":"photo", "label":"پرسش درباره عکس قدیمی", "reply":"نادر حضور خود در عکس را تأیید می‌کند، اما درباره فردی که پشت به دوربین ایستاده سکوت می‌کند."}
		]
	else:
		options = [
			{"id":"case", "evidence":"case", "label":"مواجهه با چمدان دستکاری‌شده", "reply":"لیلا می‌گوید چمدان را جابه‌جا نکرده؛ قفل دستکاری‌شده نشان می‌دهد کسی به آن دسترسی داشته است."},
			{"id":"glass", "evidence":"glass", "label":"پرسش درباره لیوان شکسته", "reply":"لیلا می‌گوید پس از ساعت ۲۱ وارد اتاق نشده؛ اثر انگشت تأییدشدهٔ او روی سطحی است که طبق گزارش نظافت پس از آن ساعت پاک شده بود."}
		]
	for option in options:
		var button := Button.new()
		_apply_persian_font(button)
		var unlocked: bool = collected.has(str(option.evidence))
		var progress_key := suspect_id + "_" + str(option.id)
		var already_answered: bool = interview_progress.has(progress_key)
		if already_answered:
			button.text = "✓ " + str(option.label) + " — ثبت شده"
		else:
			button.text = str(option.label) if unlocked else "🔒 " + str(option.label) + " — ابتدا مدرک را پیدا کن"
		button.disabled = not unlocked or already_answered
		var reply_text: String = str(option.reply)
		button.pressed.connect(func():
			interview_progress[progress_key] = true
			button.disabled = true
			button.text = "✓ " + str(option.label) + " — ثبت شده"
			interview_detail.text = reply_text
			_refresh_case_board()
			_save_case_progress()
			status_label.text = "اظهارات ثبت شد: " + str(names.get(suspect_id, "مظنون"))
		)
		interview_choices.add_child(button)
	interview_panel.show()


func _build_case_board() -> void:
	case_board_button = Button.new()
	_apply_persian_font(case_board_button)
	case_board_button.text = "تخته پرونده"
	case_board_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	case_board_button.position = Vector2(-238, 58)
	case_board_button.size = Vector2(220, 42)
	case_board_button.pressed.connect(_show_case_board)
	hud.add_child(case_board_button)
	case_board_panel = PanelContainer.new()
	_apply_persian_font(case_board_panel)
	case_board_panel.set_anchors_preset(Control.PRESET_CENTER)
	case_board_panel.position = Vector2(-340, -220)
	case_board_panel.size = Vector2(680, 440)
	case_board_panel.visible = false
	hud.add_child(case_board_panel)
	var layout := VBoxContainer.new()
	_apply_persian_font(layout)
	layout.add_theme_constant_override("separation", 12)
	case_board_panel.add_child(layout)
	var heading := Label.new()
	_apply_persian_font(heading, true)
	heading.text = "تخته پرونده — اتاق شماره ۱۳"
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", Color(0.94, 0.78, 0.48))
	layout.add_child(heading)
	case_board_label = Label.new()
	_apply_persian_font(case_board_label, true)
	case_board_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	case_board_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	case_board_label.add_theme_font_size_override("font_size", 17)
	layout.add_child(case_board_label)

	var verdict_button := Button.new()
	_apply_persian_font(verdict_button)
	verdict_button.text = "صدور حکم نهایی"
	verdict_button.pressed.connect(_open_verdict)
	layout.add_child(verdict_button)
	var close_button := Button.new()
	_apply_persian_font(close_button)
	close_button.text = "بازگشت به صحنه"
	close_button.pressed.connect(func(): case_board_panel.hide())
	layout.add_child(close_button)
	_refresh_case_board()

func _show_case_board() -> void:
	_refresh_case_board()
	case_board_panel.show()

func _refresh_case_board() -> void:
	if case_board_label == null:
		return
	var lines := PackedStringArray()
	lines.append("مدارک: %d از %d ثبت شده" % [collected.size(), evidence_total])
	for clue in EVIDENCE:
		var state := "✓ ثبت شده" if collected.has(str(clue.id)) else "○ پیدا نشده"
		lines.append("• %s — %s" % [str(clue.title), state])
	lines.append("")
	lines.append("اظهارات ثبت‌شده: %d از ۶" % interview_progress.size())
	for suspect_id in ["manager", "guest", "staff"]:
		var suspect_name: String = {"manager":"آرش، مدیر هتل", "guest":"نادر، مهمان", "staff":"لیلا، مسئول خدمات"}[suspect_id]
		var count := 0
		for key in interview_progress:
			if str(key).begins_with(suspect_id + "_"):
				count += 1
		lines.append("• %s — %d پرسش پاسخ داده شده" % [suspect_name, count])
	lines.append("")
	lines.append("خط زمانیِ فعلی:")
	lines.append("• ساعت ۲۲:۱۴ — تماس ثبت‌شده در تلفن همراه")
	lines.append("• پیش از نیمه‌شب — اشاره یادداشت به راهروی شرقی")
	lines.append("• زمان سایر رویدادها هنوز با مدرک قطعی مشخص نشده است.")
	lines.append("")
	lines.append("تناقض‌ها و ابهام‌های ثبت‌شده:")
	var contradiction_lines := {
		"manager_corridor":"• آرش: انکار حضور در راهروی شرقی ↔ یادداشتِ راهرو",
		"manager_key":"• آرش: انکار دریافت کلید ↔ دفتر تحویل دارای امضای او",
		"guest_phone":"• نادر: انکار تماس ورودی ↔ ثبت تماس از اتاق مدیر به اتاق ۱۳ در ساعت ۲۲:۱۴",
		"guest_photo":"• نادر: حضور در عکس را تأیید می‌کند؛ نقش فرد پشت به دوربین هنوز مبهم است",
		"staff_case":"• لیلا: انکار جابه‌جایی چمدان ↔ قفل دستکاری‌شده",
		"staff_glass":"• لیلا: انکار ورود پس از ساعت ۲۱ ↔ اثر انگشت تأییدشده پس از ثبت نظافت"
	}
	var contradiction_count := 0
	for key in contradiction_lines:
		if interview_progress.has(key):
			lines.append(str(contradiction_lines[key]))
			contradiction_count += 1
	if contradiction_count == 0:
		lines.append("• هنوز بازجویی ثبت نشده است.")
	if interview_progress.size() == 6 and collected.size() == evidence_total:
		var inference: Dictionary = _infer_suspect_from_evidence()
		var scores: Dictionary = inference.get("scores", {})
		lines.append("")
		lines.append("ارزیابی تطبیقی شواهد:")
		lines.append("• آرش: %d امتیاز تناقض" % int(scores.get("manager", 0)))
		lines.append("• نادر: %d امتیاز تناقض" % int(scores.get("guest", 0)))
		lines.append("• لیلا: %d امتیاز تناقض" % int(scores.get("staff", 0)))
		if bool(inference.get("tie", false)):
			lines.append("• نتیجه هنوز قطعی نیست؛ شواهد هم‌وزن‌اند.")
		else:
			lines.append("• مظنون دارای بیشترین تناقض: %s" % str(inference.get("winner_name", "نامشخص")))
	case_board_label.text = "\n".join(lines)



func _save_case_progress() -> void:
	var payload := {
		"version": 3,
		"stage": stage_number,
		"collected": collected.keys(),
		"interviews": interview_progress.keys(),
		"verdict_submitted": verdict_submitted,
		"verdict_suspect": verdict_suspect_id
	}
	var file := FileAccess.open(progress_file_path, FileAccess.WRITE)
	if file == null:
		_report_diagnostic("R13-SAVE-001", "ذخیره پیشرفت", "FileAccess.open failed: " + str(FileAccess.get_open_error()), true)
		return
	file.store_string(JSON.stringify(payload))
	file.close()

func _load_case_progress() -> void:
	if not FileAccess.file_exists(progress_file_path):
		# Import the pre-bridge save only into the guest's first stage. Never
		# expose an old shared save to a signed-in account or another stage.
		if owner_id == "guest" and stage_number == 1 and FileAccess.file_exists("user://room13_progress.json"):
			var legacy := FileAccess.open("user://room13_progress.json", FileAccess.READ)
			if legacy != null:
				var legacy_text := legacy.get_as_text()
				legacy.close()
				var migrated := FileAccess.open(progress_file_path, FileAccess.WRITE)
				if migrated != null:
					migrated.store_string(legacy_text)
					migrated.close()
		if not FileAccess.file_exists(progress_file_path):
			return
	var file := FileAccess.open(progress_file_path, FileAccess.READ)
	if file == null:
		_report_diagnostic("R13-LOAD-001", "بازیابی پیشرفت", "FileAccess.open failed: " + str(FileAccess.get_open_error()), true)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		_report_diagnostic("R13-LOAD-002", "اعتبارسنجی فایل ذخیره", "Save root is not a Dictionary; a fresh case will be started.")
		return

	# Reject saves from another stage or unsupported schema before restoring state.
	var saved_version: int = int(parsed.get("version", 0))
	var saved_stage: int = int(parsed.get("stage", 0))
	if saved_version != 3 or saved_stage != stage_number:
		_report_diagnostic("R13-LOAD-005", "اعتبارسنجی نسخه ذخیره", "Save version or stage does not match this session; progress was not restored.")
		return

	# Validate collection types before iterating. A damaged or older save must
	# never crash the investigation scene during startup.
	var saved_evidence: Variant = parsed.get("collected", [])
	var saved_interviews: Variant = parsed.get("interviews", [])
	if typeof(saved_evidence) != TYPE_ARRAY:
		_report_diagnostic("R13-LOAD-003", "اعتبارسنجی مدارک", "Saved evidence collection is not an Array; saved evidence was ignored.")
		saved_evidence = []
	if typeof(saved_interviews) != TYPE_ARRAY:
		_report_diagnostic("R13-LOAD-004", "اعتبارسنجی بازجویی‌ها", "Saved interview collection is not an Array; saved interviews were ignored.")
		saved_interviews = []

	for evidence_id in saved_evidence:
		for clue in EVIDENCE:
			if str(clue.id) == str(evidence_id):
				collected[str(evidence_id)] = true
	for interview_id in saved_interviews:
		var key := str(interview_id)
		if key in ["manager_corridor", "manager_key", "guest_phone", "guest_photo", "staff_case", "staff_glass"]:
			interview_progress[key] = true

	var saved_verdict_submitted: Variant = parsed.get("verdict_submitted", false)
	var saved_verdict_suspect: Variant = parsed.get("verdict_suspect", "")
	if typeof(saved_verdict_submitted) == TYPE_BOOL and saved_verdict_submitted and str(saved_verdict_suspect) in ["manager", "guest", "staff"]:
		verdict_submitted = true
		verdict_suspect_id = str(saved_verdict_suspect)

func _build_verdict_panel() -> void:
	verdict_panel = PanelContainer.new()
	_apply_persian_font(verdict_panel)
	verdict_panel.set_anchors_preset(Control.PRESET_CENTER)
	verdict_panel.position = Vector2(-310, -190)
	verdict_panel.size = Vector2(620, 380)
	verdict_panel.visible = false
	hud.add_child(verdict_panel)
	var layout := VBoxContainer.new()
	_apply_persian_font(layout)
	layout.add_theme_constant_override("separation", 12)
	verdict_panel.add_child(layout)
	var heading := Label.new()
	_apply_persian_font(heading, true)
	heading.text = "جمع‌بندی پرونده و صدور حکم"
	heading.add_theme_font_size_override("font_size", 23)
	heading.add_theme_color_override("font_color", Color(0.94, 0.78, 0.48))
	layout.add_child(heading)
	verdict_result = Label.new()
	_apply_persian_font(verdict_result, true)
	verdict_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	verdict_result.custom_minimum_size = Vector2(0, 100)
	layout.add_child(verdict_result)
	for suspect in [
		{"id":"manager", "label":"متهم کردن آرش، مدیر هتل"},
		{"id":"guest", "label":"متهم کردن نادر، مهمان"},
		{"id":"staff", "label":"متهم کردن لیلا، مسئول خدمات"}
	]:
		var button := Button.new()
		_apply_persian_font(button)
		button.text = str(suspect.label)
		var suspect_id := str(suspect.id)
		button.pressed.connect(func(): _submit_verdict(suspect_id))
		layout.add_child(button)
	var close_button := Button.new()
	_apply_persian_font(close_button)
	close_button.text = "بازگشت به تخته پرونده"
	close_button.pressed.connect(func(): verdict_panel.hide())
	layout.add_child(close_button)

func _open_verdict() -> void:
	if verdict_submitted:
		var saved_name: String = str({"manager":"آرش، مدیر هتل", "guest":"نادر، مهمان طبقه سوم", "staff":"لیلا، مسئول خدمات"}.get(verdict_suspect_id, "نامشخص"))
		verdict_result.text = "این پرونده قبلاً بررسی و حکم آن ثبت شده است. مظنون انتخاب‌شده: " + str(saved_name) + ". برای جلوگیری از ثبت امتیاز تکراری، امکان صدور حکم مجدد وجود ندارد."
		verdict_panel.show()
		return
	var all_evidence := collected.size() == evidence_total
	var all_interviews := interview_progress.size() == 6
	if not all_evidence or not all_interviews:
		verdict_result.text = "برای صدور حکم باید هر ۶ مدرک را پیدا و هر ۶ پرسش را از سه مظنون مطرح کنید. شواهد ناقص می‌تواند به نتیجه اشتباه منجر شود."
	else:
		verdict_result.text = "همه شواهد و اظهارات ثبت شده‌اند. بر اساس تناقض‌ها، مظنون نهایی را انتخاب کنید."
	verdict_panel.show()

func _infer_suspect_from_evidence() -> Dictionary:
	# Scores are derived from corroborated contradictions, not a fixed verdict.
	# Directly contradicted statements carry more weight than ambiguous access.
	var scores: Dictionary = {"manager": 0, "guest": 0, "staff": 0}
	if interview_progress.has("manager_corridor") and collected.has("note"):
		scores["manager"] = int(scores["manager"]) + 3
	if interview_progress.has("manager_key") and collected.has("key"):
		scores["manager"] = int(scores["manager"]) + 2
	if interview_progress.has("guest_phone") and collected.has("phone"):
		scores["guest"] = int(scores["guest"]) + 2
	# Photo presence and a tampered case establish context, not a contradiction
	# against either suspect; they must not increase accusation scores.
	if interview_progress.has("staff_glass") and collected.has("glass"):
		scores["staff"] = int(scores["staff"]) + 2

	var highest := -1
	var winners: Array[String] = []
	for suspect_id in ["manager", "guest", "staff"]:
		var value: int = int(scores[suspect_id])
		if value > highest:
			highest = value
			winners.clear()
			winners.append(suspect_id)
		elif value == highest:
			winners.append(suspect_id)
	var winner := winners[0] if winners.size() == 1 else ""
	var names: Dictionary = {"manager":"آرش، مدیر هتل", "guest":"نادر، مهمان طبقه سوم", "staff":"لیلا، مسئول خدمات"}
	return {
		"scores": scores,
		"winner": winner,
		"winner_name": str(names.get(winner, "نامشخص")),
		"tie": winners.size() != 1
	}

func _submit_verdict(suspect_id: String) -> void:
	if verdict_submitted:
		return
	if suspect_id not in ["manager", "guest", "staff"]:
		_report_diagnostic("R13-VERDICT-001", "اعتبارسنجی حکم", "Unknown suspect verdict ID: " + suspect_id)
		return
	if collected.size() != evidence_total or interview_progress.size() != 6:
		verdict_result.text = "پرونده هنوز کامل نیست. ابتدا همه شواهد و پرسش‌ها را ثبت کنید."
		return

	var inference: Dictionary = _infer_suspect_from_evidence()
	if bool(inference.get("tie", false)) or str(inference.get("winner", "")).is_empty():
		verdict_result.text = "شواهد موجود برای صدور حکم قطعی کافی نیستند. تخته پرونده را بازبینی کنید؛ امتیازها برابر شده‌اند."
		return

	var inferred_winner: String = str(inference.get("winner", ""))
	var inferred_name: String = str(inference.get("winner_name", "نامشخص"))
	var scores: Dictionary = inference.get("scores", {})
	verdict_submitted = true
	verdict_suspect_id = suspect_id
	_save_case_progress()
	if suspect_id == inferred_winner:
		verdict_result.text = "پرونده حل شد. انتخاب شما با بیشترین وزنِ تناقض‌های تأییدشده مطابقت دارد: %s. امتیاز تطبیق: آرش %d، نادر %d، لیلا %d." % [inferred_name, int(scores.get("manager", 0)), int(scores.get("guest", 0)), int(scores.get("staff", 0))]
		status_label.text = "تحلیل شواهد موفق بود"
		_send_game_result(100, "completed")
	else:
		verdict_result.text = "نتیجه‌گیری با ارزیابی شواهد سازگار نیست. بیشترین تناقض‌های تأییدشده به %s مربوط است. امتیازها — آرش %d، نادر %d، لیلا %d." % [inferred_name, int(scores.get("manager", 0)), int(scores.get("guest", 0)), int(scores.get("staff", 0))]
		status_label.text = "نتیجه‌گیری نیازمند بازبینی"
		_send_game_result(0, "failed")
	interview_detail.text = verdict_result.text
	verdict_panel.show()

func _send_game_result(score: int, result_status: String) -> void:
	if not Engine.has_singleton("GapinoHostPlugin"):
		_report_diagnostic("R13-BRIDGE-001", "ارسال نتیجه", "GapinoHostPlugin singleton is unavailable; result was not delivered.", true)
		return
	var bridge = Engine.get_singleton("GapinoHostPlugin")
	if bridge == null or not bridge.has_method("submitGameResult"):
		_report_diagnostic("R13-BRIDGE-002", "ارسال نتیجه", "Bridge does not expose submitGameResult(json).", true)
		return
	var payload := {
		"gameCode": "mystery_case",
		"stage": stage_number,
		"score": maxi(0, score),
		"status": result_status,
		"durationSeconds": maxi(0, int((Time.get_ticks_msec() - started_at_msec) / 1000)),
		"launchId": launch_id
	}
	bridge.submitGameResult(JSON.stringify(payload))

func _build_evidence() -> void:
	for clue in EVIDENCE:
		var evidence_id := str(clue.id)
		var body := StaticBody3D.new()
		body.name = "Evidence_" + evidence_id
		body.position = clue.pos
		if evidence_id == "photo":
			body.rotation.x = PI * 0.5
		body.set_meta("evidence_id", evidence_id)

		# Keep a forgiving interaction volume while giving every clue a
		# recognizable silhouette instead of using identical glowing orbs.
		var shape := CollisionShape3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = 0.28
		shape.shape = sphere
		body.add_child(shape)

		match evidence_id:
			"phone":
				_add_evidence_mesh(body, _evidence_box(Vector3(0.22, 0.035, 0.36)), Color(0.055, 0.07, 0.09), Vector3.ZERO, 0.72)
				_add_evidence_mesh(body, _evidence_box(Vector3(0.18, 0.008, 0.29)), Color(0.12, 0.2, 0.27), Vector3(0, 0.022, 0), 0.35)
			"glass":
				_add_evidence_mesh(body, _evidence_cylinder(0.12, 0.16, 0.2), Color(0.38, 0.72, 0.78, 0.72), Vector3.ZERO, 0.35, 0.12)
				_add_evidence_mesh(body, _evidence_box(Vector3(0.12, 0.012, 0.035)), Color(0.62, 0.86, 0.88, 0.78), Vector3(0.12, 0.015, 0.08), 0.2, 0.18)
				_add_evidence_mesh(body, _evidence_box(Vector3(0.08, 0.01, 0.025)), Color(0.55, 0.8, 0.84, 0.78), Vector3(-0.1, 0.01, -0.07), 0.2, 0.18)
			"note":
				_add_evidence_mesh(body, _evidence_box(Vector3(0.3, 0.012, 0.22)), Color(0.82, 0.75, 0.57), Vector3.ZERO)
				_add_evidence_mesh(body, _evidence_box(Vector3(0.12, 0.014, 0.018)), Color(0.22, 0.18, 0.14), Vector3(-0.035, 0.014, -0.025))
			"key":
				_add_evidence_mesh(body, _evidence_cylinder(0.035, 0.035, 0.22), Color(0.88, 0.66, 0.22), Vector3(0.045, 0.01, 0), 0.9, 0.22, Vector3(0, 0, PI * 0.5))
				_add_evidence_mesh(body, _evidence_torus(0.025, 0.07), Color(0.88, 0.66, 0.22), Vector3(-0.09, 0, 0), 0.9, 0.22)
			"photo":
				_add_evidence_mesh(body, _evidence_box(Vector3(0.34, 0.025, 0.24)), Color(0.24, 0.16, 0.11), Vector3.ZERO, 0.15)
				_add_evidence_mesh(body, _evidence_box(Vector3(0.29, 0.008, 0.19)), Color(0.72, 0.65, 0.48), Vector3(0, 0.017, 0), 0.05)
			"case":
				_add_evidence_mesh(body, _evidence_box(Vector3(0.34, 0.25, 0.24)), Color(0.28, 0.16, 0.1), Vector3.ZERO, 0.25)
				_add_evidence_mesh(body, _evidence_box(Vector3(0.035, 0.04, 0.018)), Color(0.82, 0.62, 0.22), Vector3(0, 0.01, 0.132), 0.9, 0.2)
		add_child(body)


func _add_evidence_mesh(parent: Node3D, mesh: Mesh, tint: Color, local_pos: Vector3, metal := 0.0, rough := 0.48, local_rotation: Vector3 = Vector3.ZERO) -> void:
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position = local_pos
	visual.rotation = local_rotation
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	if tint.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.metallic = metal
	material.roughness = rough
	visual.material_override = material
	parent.add_child(visual)


func _evidence_box(dimensions: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return mesh


func _evidence_cylinder(bottom: float, top: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	return mesh


func _evidence_torus(inner: float, outer: float) -> TorusMesh:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	return mesh

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			drag_origin = event.position
			drag_last = event.position
			dragging = true
			moved = false
		else:
			if dragging and not moved:
				_inspect_center()
			dragging = false
	elif event is InputEventScreenDrag and dragging:
		var delta: Vector2 = event.position - drag_last
		if event.position.distance_to(drag_origin) > 12.0:
			moved = true
		camera.rotation.y -= delta.x * 0.004
		camera.rotation.x = clampf(camera.rotation.x - delta.y * 0.003, -0.75, 0.48)
		drag_last = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_inspect_center()
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		camera.rotation.y -= event.relative.x * 0.004
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * 0.003, -0.75, 0.48)

func _inspect_center() -> void:
	var center := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(center)
	var direction := camera.project_ray_normal(center)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 9.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		detail_label.text = "مدرکی در مرکز دید نیست. محیط را با کشیدن انگشت بررسی کنید."
		return
	var collider: Object = hit.get("collider")
	if collider != null and collider.has_meta("evidence_id"):
		_collect_evidence(str(collider.get_meta("evidence_id")))
	elif collider != null and collider.has_meta("suspect_id"):
		_open_interview(str(collider.get_meta("suspect_id")))
	else:
		detail_label.text = "این بخش از اتاق فعلاً سرنخ قابل ثبت ندارد."

func _collect_evidence(evidence_id: String) -> void:
	for clue in EVIDENCE:
		if str(clue.id) == evidence_id:
			if collected.has(evidence_id):
				detail_label.text = "این مدرک قبلاً ثبت شده است. " + str(clue.detail)
			else:
				collected[evidence_id] = true
				detail_label.text = "مدرک ثبت شد: " + str(clue.title) + " — " + str(clue.detail)
				_update_hud()
				_refresh_case_board()
				_save_case_progress()
			return

func _update_hud() -> void:
	count_label.text = "شواهد ثبت‌شده: %d از %d   |   اتاق را کامل بررسی کنید" % [collected.size(), evidence_total]
	if collected.size() == evidence_total:
		status_label.text = "همه شواهد پیدا شد"
		detail_label.text = "هر ۶ مدرک ثبت شد. به سه مظنون نزدیک شوید و پرسش‌های بازشده را مطرح کنید."
	else:
		status_label.text = "در حال تحقیق"
	_refresh_case_board()
