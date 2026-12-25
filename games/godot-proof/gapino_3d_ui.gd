extends Node3D
## Six-screen, 3D-first Gapino interface. Visual controls use real 3D meshes
## and ray-cast hit areas; service actions remain explicitly host-owned.

var GOLD := Color("#ffc928")
var RED := Color("#e51b32")
var PINK := Color("#ed42b8")
var ORANGE := Color("#ff8b24")
var selected_theme := 0
var notifications_enabled := true
var sound_enabled := true
const THEME_PALETTES := [
 {"gold": Color("#ffc928"), "red": Color("#e51b32"), "pink": Color("#ed42b8"), "orange": Color("#ff8b24")},
 {"gold": Color("#ffb8df"), "red": Color("#e94b9b"), "pink": Color("#ff78c6"), "orange": Color("#ff9dbe")},
 {"gold": Color("#ffd15a"), "red": Color("#e51b32"), "pink": Color("#bd3555"), "orange": Color("#f36b36")},
 {"gold": Color("#ffd05a"), "red": Color("#ed4935"), "pink": Color("#f07c42"), "orange": Color("#ff8b24")}
]
const WHITE := Color("#fff4df")
const BG := Color("#08090e")
const PANEL := Color("#19151d")
const PERSIAN_FONT := preload("res://fonts/Vazirmatn-Regular.ttf")
const DISPLAY_FONT := preload("res://fonts/Vazirmatn-Bold.ttf")

var camera: Camera3D
var ui_root: Node3D
var current_page := "home"
var page_title := "خانه"
var hit_targets: Array[Area3D] = []

const PAGES := {
 "home": ["خانه", "LIVE IN THE MOMENT"],
 "games": ["بازی‌ها", "SPEED RACE  •  MYSTERY CASE"],
 "gold": ["گلد و جوایز", "GOLD & REWARDS"],
 "profile": ["پروفایل", "MAJID NARAGHIZADEH"],
 "settings": ["تنظیمات", "SETTINGS"],
 "themes": ["تم‌های برنامه", "CHOOSE YOUR THEME"]
}

func _ready() -> void:
 _load_saved_theme()
 _build_world()
 _show_page("home")

func _load_saved_theme() -> void:
 var config := ConfigFile.new()
 var error := config.load("user://gapino_settings.cfg")
 if error != OK:
  return
 var saved_theme := int(config.get_value("appearance", "theme_index", 0))
 if saved_theme < 0 or saved_theme >= THEME_PALETTES.size():
  saved_theme = 0
 _apply_theme_palette(saved_theme)
 notifications_enabled = bool(config.get_value("preferences", "notifications", true))
 sound_enabled = bool(config.get_value("preferences", "sound", true))

func _save_theme() -> void:
 var config := ConfigFile.new()
 config.load("user://gapino_settings.cfg")
 config.set_value("appearance", "theme_index", selected_theme)
 var error := config.save("user://gapino_settings.cfg")
 if error != OK:
  push_warning("[GAPINO][UI] Could not persist selected theme: %s" % error)

func _save_preferences() -> void:
 var config := ConfigFile.new()
 config.load("user://gapino_settings.cfg")
 config.set_value("preferences", "notifications", notifications_enabled)
 config.set_value("preferences", "sound", sound_enabled)
 var error := config.save("user://gapino_settings.cfg")
 if error != OK:
  push_warning("[GAPINO][UI] Could not persist preferences: %s" % error)

func _apply_theme_palette(theme_index: int) -> void:
 if theme_index < 0 or theme_index >= THEME_PALETTES.size():
  return
 selected_theme = theme_index
 var palette: Dictionary = THEME_PALETTES[selected_theme]
 GOLD = palette["gold"]
 RED = palette["red"]
 PINK = palette["pink"]
 ORANGE = palette["orange"]

func _build_world() -> void:
 var world := WorldEnvironment.new()
 var env := Environment.new()
 env.background_mode = Environment.BG_COLOR
 env.background_color = BG
 env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color = Color("#59452a")
 env.ambient_light_energy = 0.7
 world.environment = env
 add_child(world)
 var key := DirectionalLight3D.new()
 key.rotation_degrees = Vector3(-35, -25, 0)
 key.light_color = Color("#ffe1a0")
 key.light_energy = 1.15
 key.shadow_enabled = true
 add_child(key)
 var fill := OmniLight3D.new()
 fill.position = Vector3(-3.2, 2.8, 2.2)
 fill.light_color = Color("#9b2b55")
 fill.light_energy = 1.1
 fill.omni_range = 10.0
 add_child(fill)
 # Restrained cool rim light separates gold/red cards from the dark city backdrop.
 var rim := OmniLight3D.new()
 rim.position = Vector3(3.4, 1.8, 2.8)
 rim.light_color = Color("#6d8fc4")
 rim.light_energy = 0.42
 rim.omni_range = 8.0
 add_child(rim)
 camera = Camera3D.new()
 camera.projection = Camera3D.PROJECTION_ORTHOGONAL
 camera.size = 13.0
 camera.position = Vector3(0, 0, 12)
 add_child(camera)
 camera.current = true
 get_viewport().size_changed.connect(_fit_camera_to_viewport)
 _fit_camera_to_viewport()
 ui_root = Node3D.new()
 ui_root.name = "Gapino3DInterface"
 add_child(ui_root)

func _fit_camera_to_viewport() -> void:
 # Keep the full 7.25-unit interface width visible on narrow portrait phones.
 # Orthographic framing expands vertically rather than cropping the side cards.
 if camera == null:
  return
 var viewport_size := get_viewport().get_visible_rect().size
 if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
  return
 var aspect := viewport_size.x / viewport_size.y
 camera.size = maxf(13.0, 7.25 / aspect)

func _clear_page() -> void:
 for target in hit_targets:
  if is_instance_valid(target):
   target.queue_free()
 hit_targets.clear()
 for child in ui_root.get_children():
  child.queue_free()

func _show_page(page: String) -> void:
 if not PAGES.has(page):
  return
 current_page = page
 _clear_page()
 _panel(Vector3(0, 0, -0.5), Vector2(7.25, 10.3), BG, 0.28)
 _text(Vector3(0, 4.42, 0.45), "GAPINO", 0.48, GOLD, true)
 _brand_emblem(Vector3(-2.82, 4.12, 0.55), 0.30)
 _button(Vector3(2.12, 4.28, 0.45), Vector2(0.82, 0.46), ("اعلان" if notifications_enabled else "بی‌صدا"), "notifications", GOLD, 0.11)
 _button(Vector3(3.05, 4.28, 0.45), Vector2(0.72, 0.46), "تنظیم", "settings", RED, 0.11)
 _text(Vector3(0, 3.92, 0.45), PAGES[page][0], 0.29, WHITE)
 _text(Vector3(0, 3.53, 0.45), "در لحظه زندگی کن  •  LIVE IN THE MOMENT", 0.14, GOLD)
 match page:
  "home": _home_page()
  "games": _games_page()
  "gold": _gold_page()
  "profile": _profile_page()
  "settings": _settings_page()
  "themes": _themes_page()
 _text(Vector3(0, -3.63, 0.42), "Majid Naraghizadeh", 0.13, GOLD, true)
 _navigation()

func _home_page() -> void:
 _home_city_backdrop()
 _brand_emblem(Vector3(0, 2.45, 0.55), 0.95)
 _text(Vector3(0, 1.62, 0.35), "گپینو؛ فراتر از یک اپلیکیشن", 0.19, GOLD)
 _text(Vector3(0, 1.28, 0.35), "Gapino — Beyond an App", 0.15, WHITE)
 _card(Vector3(0, 0.30, 0.0), Vector2(5.9, 0.82), Color("#211b20"), GOLD)
 _panel(Vector3(-2.42, 0.30, 0.47), Vector2(0.58, 0.58), Color("#34242b"), 0.12)
 _text(Vector3(-2.42, 0.25, 0.57), "G", 0.38, RED, true)
 _text(Vector3(0.38, 0.39, 0.42), "Majid Naraghizadeh", 0.18, WHITE, true)
 _text(Vector3(0.38, 0.12, 0.42), "Founder & Creator  •  بنیان‌گذار", 0.12, GOLD)
 var quick := [
  ["بازی‌ها", "games", RED], ["گلد و جوایز", "gold", GOLD],
  ["بازارچه", "market", ORANGE], ["سایر بخش‌ها", "settings", PINK]
 ]
 for i in range(quick.size()):
  var x := -2.25 + float(i) * 1.5
  _button(Vector3(x, -0.78, 0.1), Vector2(1.34, 0.9), quick[i][0], quick[i][1], quick[i][2], 0.15)
 _button(Vector3(-1.88, -1.72, 0.42), Vector2(1.62, 0.42), "پیام‌ها", "messages", PINK, 0.14)
 _button(Vector3(0, -1.72, 0.42), Vector2(1.62, 0.42), "چالش روزانه", "daily_challenge", GOLD, 0.13)
 _button(Vector3(1.88, -1.72, 0.42), Vector2(1.62, 0.42), "دانش", "knowledge", ORANGE, 0.14)
 _text(Vector3(0, -2.15, 0.3), "طراحی سه‌بعدی | تجربه‌ای یکپارچه", 0.13, GOLD)

func _home_city_backdrop() -> void:
 # Layered low-rise silhouettes and a lit foreground plinth establish the
 # night-city atmosphere from the approved home reference without image assets.
 for i in range(9):
  var x := -3.25 + float(i) * 0.81
  var height := 1.05 + float((i * 7) % 5) * 0.22
  var building := MeshInstance3D.new()
  var mesh := BoxMesh.new()
  mesh.size = Vector3(0.62, height, 0.16)
  building.mesh = mesh
  building.position = Vector3(x, 2.35 - height * 0.5, -0.62)
  building.material_override = _material(Color("#17151d"), 0.12, 0.48)
  ui_root.add_child(building)
  for window_index in range(2):
   var window := MeshInstance3D.new()
   var window_mesh := BoxMesh.new()
   window_mesh.size = Vector3(0.075, 0.12, 0.025)
   window.mesh = window_mesh
   window.position = Vector3(x - 0.13 + float(window_index) * 0.25, 2.12 - height * 0.35, -0.51)
   window.material_override = _material(Color("#b88638"), 0.72, 0.2)
   ui_root.add_child(window)
 _panel(Vector3(0, -2.72, -0.42), Vector2(6.25, 0.12), Color("#6f4a20"), 0.08)
 _panel(Vector3(0, -2.81, -0.30), Vector2(5.75, 0.035), GOLD, 0.035)

func _games_page() -> void:
 _text(Vector3(0, 3.08, 0.38), "دو تجربهٔ مستقل؛ هرکدام با دنیای مخصوص خود", 0.14, WHITE)
 _game_card(Vector3(0, 1.78, 0), "Speed Race", "مسابقه سرعت  •  تجربه سه‌بعدی", RED, "speed_race")
 _game_card(Vector3(0, -0.12, 0), "Mystery Case", "پرونده مرموز  •  ماجراجویی", PINK, "mystery_case")
 _card(Vector3(0, -1.92, 0), Vector2(5.9, 0.68), Color("#2a2115"), GOLD)
 _text(Vector3(0, -1.85, 0.4), "چالش‌ها و جوایز پس از اتصال سرویس فعال می‌شوند", 0.15, GOLD)

func _game_card(pos: Vector3, title: String, subtitle: String, accent: Color, code: String) -> void:
 _card(pos, Vector2(5.95, 1.55), Color("#171421"), accent)
 _panel(pos + Vector3(-2.05, 0.0, 0.18), Vector2(1.42, 1.18), Color("#211b29"), 0.22)
 _panel(pos + Vector3(-2.05, -0.59, 0.22), Vector2(1.24, 0.045), accent.lightened(0.25), 0.025)
 _panel(pos + Vector3(-1.28, 0.0, 0.30), Vector2(0.035, 1.12), accent.lightened(0.18), 0.025)
 _game_artwork(pos + Vector3(-2.05, 0.0, 0.42), code, accent)
 _text(pos + Vector3(-0.55, 0.30, 0.48), title, 0.34, accent, true)
 _text(pos + Vector3(-0.55, -0.10, 0.48), subtitle, 0.15, WHITE)
 _text(pos + Vector3(-0.55, -0.43, 0.48), ("RACING  •  SPEED" if code == "speed_race" else "STORY  •  DISCOVERY"), 0.105, accent.lightened(0.22), true)
 _panel(pos + Vector3(-0.55, -0.60, 0.46), Vector2(1.72, 0.022), accent.darkened(0.05), 0.018)
 _button(pos + Vector3(1.82, -0.43, 0.55), Vector2(1.42, 0.46), "شروع بازی", "game:" + code, RED, 0.15)

func _game_artwork(pos: Vector3, code: String, accent: Color) -> void:
 if code == "speed_race":
  # Layered road markings and speed streaks give the miniature track depth.
  _panel(pos + Vector3(0.0, 0.0, 0.015), Vector2(1.12, 0.88), Color("#11131a"), 0.035)
  for lane in range(3):
   _panel(pos + Vector3(-0.28 + float(lane) * 0.28, 0.0, 0.055), Vector2(0.035, 0.76), accent.lightened(0.12), 0.035)
  for streak in range(3):
   _panel(pos + Vector3(-0.48 + float(streak) * 0.12, 0.32 - float(streak) * 0.12, 0.09), Vector2(0.24, 0.025), GOLD, 0.025)
  var car := MeshInstance3D.new()
  var body := BoxMesh.new()
  body.size = Vector3(0.62, 0.25, 0.18)
  car.mesh = body
  car.position = pos + Vector3(0.0, -0.16, 0.2)
  car.material_override = _material(RED, 0.72, 0.2)
  ui_root.add_child(car)
  var cabin := MeshInstance3D.new()
  var cabin_mesh := BoxMesh.new()
  cabin_mesh.size = Vector3(0.34, 0.17, 0.16)
  cabin.mesh = cabin_mesh
  cabin.position = pos + Vector3(0.0, 0.015, 0.22)
  cabin.material_override = _material(Color("#f4d7b0"), 0.48, 0.24)
  ui_root.add_child(cabin)
  for wheel_x in [-0.2, 0.2]:
   var wheel := MeshInstance3D.new()
   var wheel_mesh := CylinderMesh.new()
   wheel_mesh.top_radius = 0.075
   wheel_mesh.bottom_radius = 0.075
   wheel_mesh.height = 0.08
   wheel.mesh = wheel_mesh
   wheel.position = pos + Vector3(wheel_x, -0.30, 0.25)
   wheel.rotation_degrees.z = 90
   wheel.material_override = _material(Color("#09090d"), 0.3, 0.6)
   ui_root.add_child(wheel)
  for lamp_x in [-0.23, 0.23]:
   _panel(pos + Vector3(lamp_x, -0.15, 0.31), Vector2(0.09, 0.055), Color("#fff0b0"), 0.025)
 else:
  # Case folder, clipped evidence strip, and three dimensional evidence markers.
  _panel(pos + Vector3(0.0, 0.0, 0.08), Vector2(0.68, 0.72), Color("#30212b"), 0.12)
  _panel(pos + Vector3(0.0, 0.0, 0.17), Vector2(0.48, 0.52), Color("#17121b"), 0.08)
  _panel(pos + Vector3(0.0, 0.39, 0.18), Vector2(0.42, 0.07), accent, 0.035)
  _panel(pos + Vector3(-0.12, -0.28, 0.22), Vector2(0.26, 0.025), GOLD, 0.02)
  for marker in range(3):
   var evidence := MeshInstance3D.new()
   var evidence_mesh := SphereMesh.new()
   evidence_mesh.radius = 0.045
   evidence_mesh.height = 0.07
   evidence.mesh = evidence_mesh
   evidence.position = pos + Vector3(-0.22 + float(marker) * 0.22, 0.48, 0.24)
   evidence.material_override = _material([RED, GOLD, PINK][marker], 0.7, 0.18)
   ui_root.add_child(evidence)
  _text(pos + Vector3(0.0, -0.02, 0.25), "?", 0.48, accent, true)


func _gold_page() -> void:
 _card(Vector3(0, 2.25, 0), Vector2(5.95, 1.25), Color("#241a0b"), GOLD)
 _treasure_chest(Vector3(-2.05, 2.24, 0.55))
 _text(Vector3(0.48, 2.48, 0.5), "گنجینهٔ گپینو", 0.31, GOLD, true)
 _text(Vector3(0.48, 2.05, 0.5), "موجودی شما: برای مشاهده به کیف پول متصل شوید", 0.145, WHITE)
 _button(Vector3(0, 1.18, 0.5), Vector2(3.2, 0.62), "کیف پول و افزایش سکه", "wallet", GOLD, 0.18)
 var offers := [["Golden Premium", GOLD], ["Ruby Premium", RED], ["Pink Premium", PINK]]
 for i in range(3):
  var x := -1.95 + float(i) * 1.95
  _card(Vector3(x, -0.15, 0), Vector2(1.72, 1.55), Color("#17121a"), offers[i][1])
  _panel(Vector3(x, 0.43, 0.46), Vector2(1.30, 0.055), offers[i][1].lightened(0.25), 0.03)
  _gem_icon(Vector3(x, 0.13, 0.48), offers[i][1])
  _text(Vector3(x, -0.17, 0.45), offers[i][0], 0.12, offers[i][1], true)
  _text(Vector3(x, -0.39, 0.45), "Premium", 0.12, WHITE)
  _button(Vector3(x, -0.62, 0.5), Vector2(1.22, 0.34), "مشاهده", "plans", offers[i][1], 0.13)
 _card(Vector3(0, -1.55, 0), Vector2(5.85, 0.58), Color("#201522"), PINK)
 _text(Vector3(0, -1.49, 0.4), "جایزه روزانه  •  پس از اتصال حساب", 0.16, PINK)

func _gem_icon(pos: Vector3, tint: Color) -> void:
 var gem := MeshInstance3D.new()
 var mesh := SphereMesh.new()
 mesh.radius = 0.13
 mesh.height = 0.20
 gem.mesh = mesh
 gem.position = pos
 gem.scale = Vector3(1.0, 1.25, 0.65)
 gem.material_override = _material(tint.lightened(0.18), 0.86, 0.12)
 ui_root.add_child(gem)

func _profile_page() -> void:
 _card(Vector3(0, 1.35, 0), Vector2(5.85, 1.55), Color("#21151b"), GOLD)
 _brand_emblem(Vector3(-2.05, 1.42, 0.62), 0.66)
 _text(Vector3(0.55, 1.62, 0.52), "Majid Naraghizadeh", 0.22, WHITE, true)
 _text(Vector3(0.55, 1.20, 0.52), "پژوهشگر  •  مدرس  •  سازنده گپینو", 0.14, GOLD)
 var stat_labels := [["امتیاز", "—"], ["دستاورد", "—"], ["عضویت گلد", "—"]]
 for i in range(3):
  var x := -1.92 + float(i) * 1.92
  var tint: Color = [RED, GOLD, PINK][i]
  _card(Vector3(x, -0.02, 0), Vector2(1.68, 0.82), Color("#21151b"), tint)
  _panel(Vector3(x, 0.34, 0.45), Vector2(1.20, 0.035), tint.lightened(0.22), 0.025)
  _text(Vector3(x, 0.10, 0.45), stat_labels[i][0], 0.13, WHITE)
  _text(Vector3(x, -0.19, 0.45), stat_labels[i][1], 0.20, tint, true)
 _card(Vector3(0, -1.12, 0), Vector2(5.7, 1.05), Color("#21151b"), RED)
 _text(Vector3(0, -0.77, 0.45), "معرفی سازنده", 0.17, GOLD, true)
 _text(Vector3(0, -1.08, 0.45), "پژوهشگر روان‌شناسی بالینی و علوم اعصاب", 0.13, WHITE)
 _text(Vector3(0, -1.32, 0.45), "مدرس زبان انگلیسی  •  علاقه‌مند به فناوری و برنامه‌نویسی", 0.115, WHITE)
 _text(Vector3(0, -1.55, 0.45), "سازنده گپینو و پروژهٔ انقلاب بردگان  •  مبتکر", 0.105, GOLD)
 _button(Vector3(0, -2.18, 0.45), Vector2(3.3, 0.42), "دربارهٔ گپینو", "about", GOLD, 0.16)

func _treasure_chest(pos: Vector3) -> void:
 _panel(pos + Vector3(0, -0.14, 0.02), Vector2(0.92, 0.42), Color("#8b4e18"), 0.28)
 _panel(pos + Vector3(0, 0.13, 0.02), Vector2(0.98, 0.24), GOLD, 0.20)
 _panel(pos + Vector3(0, -0.12, 0.19), Vector2(0.12, 0.35), Color("#ffd978"), 0.06)
 _panel(pos + Vector3(0, -0.14, 0.24), Vector2(0.22, 0.12), Color("#f5d58b"), 0.06)
 var gem := MeshInstance3D.new()
 var gem_mesh := SphereMesh.new()
 gem_mesh.radius = 0.12
 gem_mesh.height = 0.16
 gem.mesh = gem_mesh
 gem.position = pos + Vector3(0.0, 0.43, 0.18)
 gem.material_override = _material(Color("#e51b32"), 0.82, 0.16)
 ui_root.add_child(gem)

func _settings_page() -> void:
 _text(Vector3(0, 3.08, 0.4), "شخصی‌سازی تجربهٔ گپینو", 0.14, WHITE)
 var rows := [[("اعلان‌ها: روشن" if notifications_enabled else "اعلان‌ها: خاموش"), "notifications"], ["تم‌های زیبا", "themes"], [("صدا: روشن" if sound_enabled else "صدا: خاموش"), "sound"], ["زبان برنامه", "language"], ["حریم خصوصی", "privacy"], ["درباره گپینو", "about"]]
 var accents: Array[Color] = [GOLD, PINK, RED, ORANGE, GOLD, PINK]
 for i in range(rows.size()):
  var y := 2.48 - float(i) * 0.68
  var action := str(rows[i][1])
  _card(Vector3(0, y, 0.35), Vector2(5.8, 0.54), Color("#19151e"), accents[i])
  _panel(Vector3(-2.70, y, 0.58), Vector2(0.07, 0.34), accents[i], 0.04)
  _text(Vector3(0, y - 0.015, 0.62), str(rows[i][0]), 0.17, WHITE)
  var area := Area3D.new()
  area.position = Vector3(0, y, 0.68)
  area.set_meta("action", action)
  var shape := CollisionShape3D.new()
  var box := BoxShape3D.new()
  box.size = Vector3(5.8, 0.54, 0.5)
  shape.shape = box
  area.add_child(shape)
  ui_root.add_child(area)
  hit_targets.append(area)

func _themes_page() -> void:
 var themes := [["طلایی", GOLD], ["صورتی", PINK], ["قرمز", RED], ["نارنجی", ORANGE]]
 for i in range(4):
  var x := -1.45 + float(i % 2) * 2.9
  var y := 1.65 - float(i / 2) * 1.55
  _card(Vector3(x, y, 0.45), Vector2(2.65, 1.22), Color("#17131a"), themes[i][1])
  _panel(Vector3(x, y + 0.25, 0.62), Vector2(2.05, 0.16), themes[i][1], 0.06)
  _panel(Vector3(x - 0.62, y + 0.25, 0.68), Vector2(0.42, 0.16), Color("#fff4df"), 0.035)
  _panel(Vector3(x + 0.62, y + 0.25, 0.68), Vector2(0.42, 0.16), Color("#e51b32"), 0.035)
  _panel(Vector3(x, y + 0.02, 0.70), Vector2(1.75, 0.045), GOLD.lightened(0.16), 0.025)
  _button(Vector3(x, y - 0.20, 0.72), Vector2(2.15, 0.44), str(themes[i][0]), "theme:" + str(i), themes[i][1], 0.2)
  if i == selected_theme:
   _panel(Vector3(x, y + 0.47, 0.70), Vector2(0.52, 0.055), GOLD.lightened(0.15), 0.045)
   _text(Vector3(x, y - 0.48, 0.58), "✓ فعال", 0.15, GOLD, true)
 _text(Vector3(0, -0.45, 0.4), "تم فعال: " + str(["طلایی", "صورتی", "قرمز", "نارنجی"][selected_theme]), 0.14, GOLD)

func _navigation() -> void:
 var nav := [["خانه", "home"], ["بازی‌ها", "games"], ["گلد", "gold"], ["پروفایل", "profile"], ["تنظیمات", "settings"], ["تم‌ها", "themes"]]
 for i in range(nav.size()):
  var x := -2.75 + float(i) * 1.1
  var color := GOLD if nav[i][1] == current_page else Color("#b9b2a8")
  _button(Vector3(x, -4.25, 0.6), Vector2(0.98, 0.55), nav[i][0], "page:" + str(nav[i][1]), color, 0.13)

func _brand_emblem(pos: Vector3, scale_value: float) -> void:
 # The mark is built from actual meshes so the crown does not depend on
 # platform-specific text glyph coverage.
 _text(pos + Vector3(0, -0.02 * scale_value, 0), "G", 1.05 * scale_value, RED, true)
 var crown_y := pos.y + 0.53 * scale_value
 var crown_z := pos.z + 0.13 * scale_value
 var crown_base := MeshInstance3D.new()
 var base_mesh := BoxMesh.new()
 base_mesh.size = Vector3(0.82 * scale_value, 0.13 * scale_value, 0.16 * scale_value)
 crown_base.mesh = base_mesh
 crown_base.position = Vector3(pos.x, crown_y, crown_z)
 crown_base.material_override = _material(GOLD, 0.88, 0.18)
 ui_root.add_child(crown_base)
 for i in range(5):
  var spike := MeshInstance3D.new()
  var spike_mesh := CylinderMesh.new()
  spike_mesh.top_radius = 0.015 * scale_value
  spike_mesh.bottom_radius = 0.105 * scale_value
  spike_mesh.height = 0.34 * scale_value
  spike_mesh.radial_segments = 5
  spike.mesh = spike_mesh
  spike.position = Vector3(pos.x + (-0.34 + float(i) * 0.17) * scale_value,
   crown_y + 0.19 * scale_value, crown_z)
  spike.material_override = _material(GOLD.lightened(0.08), 0.9, 0.16)
  ui_root.add_child(spike)
 var jewel := MeshInstance3D.new()
 var jewel_mesh := SphereMesh.new()
 jewel_mesh.radius = 0.075 * scale_value
 jewel_mesh.height = 0.12 * scale_value
 jewel.mesh = jewel_mesh
 jewel.position = Vector3(pos.x, crown_y - 0.01 * scale_value, crown_z + 0.095 * scale_value)
 jewel.material_override = _material(RED, 0.72, 0.16)
 ui_root.add_child(jewel)
 _panel(pos + Vector3(0, -0.58 * scale_value, -0.05), Vector2(1.6 * scale_value, 0.055), GOLD, 0.04)

func _card(pos: Vector3, size: Vector2, color: Color, edge: Color) -> void:
 # Three physical layers create a raised, glass-and-metal card rather than a flat panel.
 var shadow := MeshInstance3D.new()
 var shadow_mesh := BoxMesh.new()
 shadow_mesh.size = Vector3(size.x + 0.16, size.y + 0.16, 0.12)
 shadow.mesh = shadow_mesh
 shadow.position = pos + Vector3(0.035, -0.055, -0.22)
 shadow.material_override = _material(Color("#050407"), 0.12, 0.72)
 ui_root.add_child(shadow)
 var rim := MeshInstance3D.new()
 var rim_mesh := BoxMesh.new()
 rim_mesh.size = Vector3(size.x + 0.075, size.y + 0.075, 0.13)
 rim.mesh = rim_mesh
 rim.position = pos + Vector3(0, 0, -0.105)
 rim.material_override = _material(edge.darkened(0.22), 0.68, 0.28)
 ui_root.add_child(rim)
 _panel(pos, size, color, 0.16)
 var highlight := MeshInstance3D.new()
 var highlight_mesh := BoxMesh.new()
 highlight_mesh.size = Vector3(maxf(0.08, size.x - 0.18), 0.018, 0.018)
 highlight.mesh = highlight_mesh
 highlight.position = pos + Vector3(0, size.y * 0.5 - 0.055, 0.095)
 highlight.material_override = _material(edge.lightened(0.2), 0.78, 0.2)
 ui_root.add_child(highlight)
 # Fine metallic rails reinforce the layered premium-card language while
 # keeping the content area uncluttered and readable.
 _panel(pos + Vector3(-size.x * 0.5 + 0.055, 0, 0.105),
  Vector2(0.035, size.y * 0.62), edge.lightened(0.12), 0.022)
 _panel(pos + Vector3(size.x * 0.5 - 0.055, size.y * 0.5 - 0.055, 0.105),
  Vector2(0.16, 0.035), edge.lightened(0.24), 0.022)
 _panel(pos + Vector3(-size.x * 0.5 + 0.16, -size.y * 0.5 + 0.045, 0.105),
  Vector2(0.22, 0.025), edge.darkened(0.05), 0.018)
 # Jewel-like corner inlays refine the raised metallic card silhouette.
 for corner_x in [-1.0, 1.0]:
  for corner_y in [-1.0, 1.0]:
   _panel(pos + Vector3(corner_x * (size.x * 0.5 - 0.13), corner_y * (size.y * 0.5 - 0.11), 0.112), Vector2(0.075, 0.075), edge.lightened(0.18), 0.035)
 _panel(pos + Vector3(0, -size.y * 0.5 + 0.075, 0.108), Vector2(minf(size.x * 0.42, 0.72), 0.018), edge.lightened(0.08), 0.016)

func _panel(pos: Vector3, size: Vector2, color: Color, depth: float) -> void:
 var node := MeshInstance3D.new()
 var mesh := BoxMesh.new()
 mesh.size = Vector3(size.x, size.y, depth)
 node.mesh = mesh
 node.position = pos
 node.material_override = _material(color, 0.18, 0.3)
 ui_root.add_child(node)

func _button(pos: Vector3, size: Vector2, label: String, action: String, accent: Color, font_size: float) -> void:
 _card(pos, size, Color("#18141b"), accent)
 _text(pos + Vector3(0, -0.015, 0.42), label, font_size, WHITE, not _contains_persian(label))
 var area := Area3D.new()
 area.position = pos + Vector3(0, 0, 0.45)
 area.set_meta("action", action)
 var shape := CollisionShape3D.new()
 var box := BoxShape3D.new()
 box.size = Vector3(size.x, size.y, 0.5)
 shape.shape = box
 area.add_child(shape)
 ui_root.add_child(area)
 hit_targets.append(area)

func _contains_persian(value: String) -> bool:
 for codepoint in value.to_utf32_buffer():
  if codepoint >= 0x0600 and codepoint <= 0x06FF:
   return true
 return false

func _text(pos: Vector3, value: String, font_size: float, color: Color, extruded := false) -> void:
 if extruded:
  # TextMesh creates actual extruded glyph geometry (the RETRO reference treatment),
  # rather than simulating depth with a flat text label and a drop shadow.
  var mesh := TextMesh.new()
  mesh.text = value
  mesh.font = DISPLAY_FONT
  mesh.font_size = int(font_size * 100)
  mesh.depth = 0.16
  mesh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  mesh.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  var glyphs := MeshInstance3D.new()
  glyphs.mesh = mesh
  glyphs.material_override = _material(color, 0.62, 0.24)
  glyphs.position = pos
  ui_root.add_child(glyphs)
  return
 var label := Label3D.new()
 label.font = PERSIAN_FONT
 label.text = value
 label.font_size = int(font_size * 100)
 label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
 label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 label.modulate = color
 label.pixel_size = 0.001
 label.outline_size = 10
 label.outline_modulate = Color("#100b12")
 label.position = pos
 ui_root.add_child(label)

func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
 var mat := StandardMaterial3D.new()
 mat.albedo_color = color
 mat.metallic = metallic
 mat.roughness = roughness
	mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.24
	mat.clearcoat_roughness = 0.22
 mat.emission_enabled = true
	mat.emission = color * 0.12
	mat.emission_energy_multiplier = 0.7
 return mat

func _unhandled_input(event: InputEvent) -> void:
 var point := Vector2.ZERO
 var pressed := false
 if event is InputEventScreenTouch and event.pressed:
  point = event.position
  pressed = true
 elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
  point = event.position
  pressed = true
 if not pressed:
  return
 var origin := camera.project_ray_origin(point)
 var direction := camera.project_ray_normal(point)
 var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 30.0)
 query.collide_with_areas = true
 var hit := get_world_3d().direct_space_state.intersect_ray(query)
 if hit.is_empty():
  return
 var collider: Object = hit.get("collider")
 if collider is Area3D:
  _activate(str(collider.get_meta("action", "")))

func _show_notice(heading: String, message: String) -> void:
 # Place an invisible hit shield in front of the page controls so a pending
 # destination behaves like a true modal and cannot trigger cards underneath.
 var blocker := Area3D.new()
 blocker.position = Vector3(0, 0, 0.96)
 blocker.set_meta("action", "notice_block")
 var blocker_shape := CollisionShape3D.new()
 var blocker_box := BoxShape3D.new()
 blocker_box.size = Vector3(7.25, 10.3, 0.28)
 blocker_shape.shape = blocker_box
 blocker.add_child(blocker_shape)
 ui_root.add_child(blocker)
 hit_targets.append(blocker)
 # Focus pending destinations in a 3D dialog instead of stacking loose text.
 _card(Vector3(0, -0.05, 1.15), Vector2(5.8, 1.85), Color("#211b20"), GOLD)
 _text(Vector3(0, 0.38, 1.52), heading, 0.22, GOLD, true)
 _text(Vector3(0, -0.08, 1.52), message, 0.125, WHITE)
 _button(Vector3(0, -0.62, 1.55), Vector2(1.75, 0.42), "متوجه شدم", "notice_dismiss", GOLD, 0.15)

func _dispatch_ui_action(action: String) -> void:
 if not Engine.has_singleton("GapinoHostPlugin"):
  _show_notice("اتصال میزبان", "پل ارتباطی میزبان در دسترس نیست.")
  return
 var bridge = Engine.get_singleton("GapinoHostPlugin")
 if bridge == null or not bridge.has_method("dispatchUiAction"):
  _show_notice("اتصال میزبان", "فرمان این بخش هنوز در میزبان ثبت نشده است.")
  return
 bridge.dispatchUiAction(action)

func _activate(action: String) -> void:
 if action == "notice_dismiss":
  _show_page(current_page)
 elif action.begins_with("page:"):
  _show_page(action.trim_prefix("page:"))
 elif action.begins_with("theme:"):
  var requested_theme := int(action.trim_prefix("theme:"))
  if requested_theme >= 0 and requested_theme < THEME_PALETTES.size():
   _apply_theme_palette(requested_theme)
   _save_theme()
   _show_page("themes")
 elif action.begins_with("game:"):
  _dispatch_ui_action("games")
 elif action == "wallet" or action == "plans":
  _dispatch_ui_action("gold")
 elif action in ["messages", "revenue", "dashboard", "daily_challenge", "knowledge"]:
  _dispatch_ui_action(action)
 elif action == "market":
  _show_notice("بازارچه", "ثبت و مدیریت آگهی‌ها هنوز به سرویس اصلی متصل نشده است.")
 elif action == "language":
  _show_notice("زبان برنامه", "انتخاب زبان تا زمان تکمیل بستهٔ ترجمه غیرفعال است.")
 elif action == "privacy":
  _show_notice("حریم خصوصی", "کنترل‌های حساب و سیاست حریم خصوصی هنوز به سرویس اصلی متصل نشده‌اند.")
 elif action == "about":
  _dispatch_ui_action("about")
 elif action == "settings":
  _show_page("settings")
 elif action == "notifications":
  notifications_enabled = not notifications_enabled
  _save_preferences()
  _show_page("settings")
 elif action == "sound":
  sound_enabled = not sound_enabled
  _save_preferences()
  _show_page("settings")
