extends Control

var selected_weapon := 0
var selected_sight := 0
var selected_uniform := 0
var selected_helmet := 0
var selected_pack := 0
var selected_gloves := 0
var selected_vest := 0
var selected_camo := 0
var status_label: Label
var player_name_input: LineEdit
var player_name := "Игрок"
var weapon_buttons: Array[Button] = []
var sight_buttons: Array[Button] = []
var uniform_buttons: Array[Button] = []
var helm_buttons: Array[Button] = []
var pack_buttons: Array[Button] = []
var glove_buttons: Array[Button] = []
var vest_buttons: Array[Button] = []
var camo_buttons: Array[Button] = []
var preview_viewport: SubViewport
var preview_input_area: Control
var preview_camera: Camera3D
var preview_scene: Node3D
var preview_touch_points: Dictionary = {}
var preview_mouse_down: bool = false
var preview_dragging: bool = false
var preview_pinch_distance: float = 0.0
var preview_camera_distance: float = 4.55
var preview_orbit: Node3D
var preview_body: CharacterBody3D
var preview_builder
var preview_visual: Node3D
var preview_left_arm: Node3D
var preview_right_arm: Node3D
var preview_left_elbow: Node3D
var preview_right_elbow: Node3D
var preview_left_leg: Node3D
var preview_right_leg: Node3D
var preview_rifle: Node3D
var preview_torso: MeshInstance3D
var preview_head_pivot: Node3D
var preview_idle_time: float = 0.0
var preview_left_arm_rest := Vector3.ZERO
var preview_right_arm_rest := Vector3.ZERO
var preview_left_leg_rest := Vector3.ZERO
var preview_right_leg_rest := Vector3.ZERO
var preview_rifle_rest := Vector3.ZERO
var preview_torso_scale := Vector3.ONE

const PANEL := Color(0.055, 0.075, 0.075, 0.96)
const MUTED := Color(0.62, 0.68, 0.64)
const ACCENT := Color(0.78, 0.84, 0.57)

func _ready():
	_load_loadout()
	_load_player_name()
	_load_fps_setting()
	_setup_audio_buses()
	_load_audio_settings()
	_build_menu()
	# Menu music temporarily disabled to isolate the Android startup crash.

func _process(delta: float) -> void:
	if is_instance_valid(preview_orbit) and not preview_dragging:
		preview_orbit.rotation.y += delta * 0.22
	if not is_instance_valid(preview_visual):
		return

	preview_idle_time += delta
	var breath := sin(preview_idle_time * 1.55)
	var sway := sin(preview_idle_time * 0.72)
	var weight_shift := sin(preview_idle_time * 0.48)
	# Slow weight transfer keeps the operator alive without looking like a walk cycle.
	preview_visual.position.x = weight_shift * 0.018
	preview_visual.position.y = breath * 0.004
	preview_visual.rotation.y = sway * 0.035
	preview_visual.rotation.z = weight_shift * 0.014
	preview_visual.rotation.x = sin(preview_idle_time * 0.58 + 0.4) * 0.008

	if is_instance_valid(preview_torso):
		preview_torso.scale = preview_torso_scale
		preview_torso.scale.y *= 1.0 + breath * 0.009
	if is_instance_valid(preview_head_pivot):
		preview_head_pivot.rotation.y = sin(preview_idle_time * 0.42) * 0.065
		preview_head_pivot.rotation.x = sin(preview_idle_time * 0.68 + 0.7) * 0.016
	if is_instance_valid(preview_left_arm):
		preview_left_arm.rotation = preview_left_arm_rest + Vector3(0.014 * breath, 0.0, -0.010 * breath)
	if is_instance_valid(preview_right_arm):
		preview_right_arm.rotation = preview_right_arm_rest + Vector3(-0.014 * breath, 0.0, 0.010 * breath)
	if is_instance_valid(preview_left_leg):
		preview_left_leg.rotation = preview_left_leg_rest + Vector3(weight_shift * 0.012, 0.0, maxf(0.0, weight_shift) * 0.008)
	if is_instance_valid(preview_right_leg):
		preview_right_leg.rotation = preview_right_leg_rest + Vector3(-weight_shift * 0.012, 0.0, maxf(0.0, -weight_shift) * -0.008)
	if is_instance_valid(preview_rifle):
		preview_rifle.rotation = preview_rifle_rest + Vector3(breath * 0.009, 0.0, sway * 0.004)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(preview_input_area):
		return
	var preview_rect := preview_input_area.get_global_rect()
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if preview_rect.has_point(touch.position):
				preview_touch_points[touch.index] = touch.position
				preview_dragging = true
				if preview_touch_points.size() == 2:
					var points: Array = preview_touch_points.values()
					preview_pinch_distance = (points[0] as Vector2).distance_to(points[1] as Vector2)
		else:
			preview_touch_points.erase(touch.index)
			preview_dragging = preview_touch_points.size() > 0
			if preview_touch_points.size() < 2:
				preview_pinch_distance = 0.0
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if preview_touch_points.has(drag.index):
			preview_touch_points[drag.index] = drag.position
			if preview_touch_points.size() >= 2:
				var points: Array = preview_touch_points.values()
				var new_distance: float = (points[0] as Vector2).distance_to(points[1] as Vector2)
				if preview_pinch_distance > 0.0:
					_set_preview_zoom(preview_camera_distance - (new_distance - preview_pinch_distance) * 0.012)
				preview_pinch_distance = new_distance
			else:
				_rotate_preview(drag.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse_button := event as InputEventMouseButton
		if mouse_button.pressed and preview_rect.has_point(mouse_button.position):
			preview_mouse_down = true
			preview_dragging = true
		elif not mouse_button.pressed:
			preview_mouse_down = false
			preview_dragging = preview_touch_points.size() > 0
	elif event is InputEventMouseMotion and preview_mouse_down:
		var mouse_motion := event as InputEventMouseMotion
		_rotate_preview(mouse_motion.relative)


func _rotate_preview(relative: Vector2) -> void:
	if not is_instance_valid(preview_orbit):
		return
	preview_orbit.rotation.y -= relative.x * 0.008
	preview_orbit.rotation.x = clampf(preview_orbit.rotation.x - relative.y * 0.004, -0.22, 0.22)


func _set_preview_zoom(distance: float) -> void:
	preview_camera_distance = clampf(distance, 3.2, 6.0)
	if is_instance_valid(preview_camera):
		preview_camera.position.z = -preview_camera_distance


func _load_loadout():
	var config = ConfigFile.new()
	if config.load("user://loadout.cfg") == OK:
		selected_weapon = clampi(int(config.get_value("loadout", "weapon", 0)), 0, 3)
		selected_sight = clampi(int(config.get_value("loadout", "sight", 0)), 0, 2)
		selected_uniform = clampi(int(config.get_value("loadout", "uniform", 0)), 0, 2)
		selected_helmet = clampi(int(config.get_value("loadout", "helmet", 0)), 0, 2)
		selected_pack = clampi(int(config.get_value("loadout", "pack", 0)), 0, 2)
		selected_gloves = clampi(int(config.get_value("loadout", "gloves", 0)), 0, 2)
		selected_vest = clampi(int(config.get_value("loadout", "vest", 0)), 0, 2)
		selected_camo = clampi(int(config.get_value("loadout", "camo", 0)), 0, 2)


func _load_player_name() -> void:
	var config := ConfigFile.new()
	if config.load("user://player.cfg") == OK:
		player_name = str(config.get_value("player", "name", "Игрок"))
	if player_name.strip_edges().is_empty():
		player_name = "Игрок"

func _save_player_name() -> void:
	if is_instance_valid(player_name_input):
		player_name = player_name_input.text.strip_edges()
	if player_name.is_empty():
		player_name = "Игрок"
	player_name = player_name.substr(0, 20)
	var config := ConfigFile.new()
	config.set_value("player", "name", player_name)
	config.save("user://player.cfg")

func _build_menu():
	# Dark tactical command-center background.
	var bg := ColorRect.new()
	bg.color = Color(0.012, 0.020, 0.022)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var left_tint := ColorRect.new()
	left_tint.position = Vector2(0, 0)
	left_tint.size = Vector2(330, 720)
	left_tint.color = Color(0.055, 0.085, 0.070, 0.62)
	add_child(left_tint)

	var top_line := ColorRect.new()
	top_line.position = Vector2(34, 91)
	top_line.size = Vector2(1210, 2)
	top_line.color = Color(0.55, 0.66, 0.40, 0.62)
	add_child(top_line)

	var header := Label.new()
	header.text = "DARIK  /  WARZONE"
	header.position = Vector2(38, 17)
	header.size = Vector2(500, 48)
	header.add_theme_font_size_override("font_size", 32)
	header.add_theme_color_override("font_color", ACCENT)
	add_child(header)

	var sub := Label.new()
	sub.text = "TACTICAL OPERATIONS     •     СЕЗОН 01"
	sub.position = Vector2(41, 58)
	sub.size = Vector2(500, 22)
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", MUTED)
	add_child(sub)

	var edition := Label.new()
	edition.text = "ОПЕРАЦИЯ 01  /  СИСТЕМА ГОТОВА"
	edition.position = Vector2(820, 35)
	edition.size = Vector2(420, 25)
	edition.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	edition.add_theme_font_size_override("font_size", 13)
	edition.add_theme_color_override("font_color", MUTED)
	add_child(edition)

	# Left navigation and player profile.
	var nav_panel := _panel(Vector2(32, 112), Vector2(270, 570))
	add_child(nav_panel)

	var nav_title := Label.new()
	nav_title.text = "ГЛАВНОЕ МЕНЮ"
	nav_title.position = Vector2(20, 18)
	nav_title.size = Vector2(230, 28)
	nav_title.add_theme_font_size_override("font_size", 18)
	nav_title.add_theme_color_override("font_color", ACCENT)
	nav_panel.add_child(nav_title)

	var nickname_label := Label.new()
	nickname_label.text = "ИМЯ ОПЕРАТОРА"
	nickname_label.position = Vector2(20, 62)
	nickname_label.size = Vector2(230, 22)
	nickname_label.add_theme_font_size_override("font_size", 12)
	nickname_label.add_theme_color_override("font_color", MUTED)
	nav_panel.add_child(nickname_label)

	player_name_input = LineEdit.new()
	player_name_input.position = Vector2(18, 87)
	player_name_input.size = Vector2(234, 40)
	player_name_input.text = player_name
	player_name_input.placeholder_text = "Введите игровой ник"
	player_name_input.max_length = 20
	player_name_input.add_theme_font_size_override("font_size", 16)
	player_name_input.text_changed.connect(_on_player_name_changed)
	nav_panel.add_child(player_name_input)

	var profile_line := ColorRect.new()
	profile_line.position = Vector2(18, 143)
	profile_line.size = Vector2(234, 1)
	profile_line.color = Color(0.30, 0.38, 0.30)
	nav_panel.add_child(profile_line)

	var profile_label := Label.new()
	profile_label.text = "ПРОФИЛЬ ОПЕРАТОРА"
	profile_label.position = Vector2(20, 157)
	profile_label.size = Vector2(230, 22)
	profile_label.add_theme_font_size_override("font_size", 12)
	profile_label.add_theme_color_override("font_color", MUTED)
	nav_panel.add_child(profile_label)

	var rank_label := Label.new()
	rank_label.text = "РАНГ  /  НОВИЧОК"
	rank_label.position = Vector2(20, 184)
	rank_label.size = Vector2(230, 28)
	rank_label.add_theme_font_size_override("font_size", 17)
	rank_label.add_theme_color_override("font_color", Color(0.90, 0.92, 0.85))
	nav_panel.add_child(rank_label)

	var profile_note := Label.new()
	profile_note.text = "ОПЕРАТОР ГОТОВ К ЗАДАНИЮ"
	profile_note.position = Vector2(20, 214)
	profile_note.size = Vector2(230, 34)
	profile_note.add_theme_font_size_override("font_size", 10)
	profile_note.add_theme_color_override("font_color", MUTED)
	nav_panel.add_child(profile_note)

	var play := Button.new()
	play.text = "▶   НАЧАТЬ ИГРУ"
	play.position = Vector2(18, 275)
	play.size = Vector2(234, 52)
	play.add_theme_font_size_override("font_size", 19)
	play.add_theme_color_override("font_color", Color(0.04, 0.06, 0.04))
	var play_style := StyleBoxFlat.new()
	play_style.bg_color = ACCENT
	play_style.set_corner_radius_all(5)
	play.add_theme_stylebox_override("normal", play_style)
	var play_hover := play_style.duplicate() as StyleBoxFlat
	play_hover.bg_color = Color(0.88, 0.93, 0.68)
	play.add_theme_stylebox_override("hover", play_hover)
	play.pressed.connect(_start_game)
	nav_panel.add_child(play)

	var online_button := Button.new()
	online_button.text = "СЕТЕВАЯ ИГРА"
	online_button.position = Vector2(18, 337)
	online_button.size = Vector2(234, 42)
	online_button.add_theme_font_size_override("font_size", 15)
	online_button.pressed.connect(_open_online_lobby)
	nav_panel.add_child(online_button)

	var controls_button := Button.new()
	controls_button.text = "НАСТРОЙКА КНОПОК"
	controls_button.position = Vector2(18, 388)
	controls_button.size = Vector2(234, 42)
	controls_button.add_theme_font_size_override("font_size", 14)
	controls_button.pressed.connect(_open_control_editor)
	nav_panel.add_child(controls_button)

	var screen_button := Button.new()
	screen_button.text = "⚙  НАСТРОЙКИ ЭКРАНА"
	screen_button.position = Vector2(18, 439)
	screen_button.size = Vector2(234, 42)
	screen_button.add_theme_font_size_override("font_size", 13)
	screen_button.pressed.connect(_open_fps_settings)
	nav_panel.add_child(screen_button)

	var sound_button := Button.new()
	sound_button.text = "♫  НАСТРОЙКИ ЗВУКА"
	sound_button.position = Vector2(18, 490)
	sound_button.size = Vector2(234, 42)
	sound_button.add_theme_font_size_override("font_size", 14)
	sound_button.pressed.connect(_open_audio_settings)
	nav_panel.add_child(sound_button)

	var exit_button := Button.new()
	exit_button.text = "ВЫХОД ИЗ ИГРЫ"
	exit_button.position = Vector2(18, 541)
	exit_button.size = Vector2(234, 42)
	exit_button.add_theme_font_size_override("font_size", 14)
	exit_button.add_theme_color_override("font_color", Color(0.96, 0.78, 0.72))
	var exit_style := StyleBoxFlat.new()
	exit_style.bg_color = Color(0.22, 0.09, 0.08)
	exit_style.border_color = Color(0.52, 0.22, 0.18)
	exit_style.set_border_width_all(1)
	exit_style.set_corner_radius_all(5)
	exit_button.add_theme_stylebox_override("normal", exit_style)
	exit_button.pressed.connect(_show_exit_confirmation)
	nav_panel.add_child(exit_button)

	var footer := Label.new()
	footer.text = "BUILD  /  MOBILE"
	footer.position = Vector2(20, 590)
	footer.size = Vector2(230, 18)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", MUTED)
	nav_panel.add_child(footer)

	# Operator showcase in the center.
	var soldier_panel := _panel(Vector2(322, 112), Vector2(330, 570))
	add_child(soldier_panel)

	var operator_title := Label.new()
	operator_title.text = "ОПЕРАТОР"
	operator_title.position = Vector2(20, 18)
	operator_title.size = Vector2(290, 34)
	operator_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	operator_title.add_theme_font_size_override("font_size", 23)
	operator_title.add_theme_color_override("font_color", Color(0.91, 0.93, 0.87))
	soldier_panel.add_child(operator_title)

	var operator_desc := Label.new()
	operator_desc.text = "ПОДГОТОВЬТЕ СНАРЯЖЕНИЕ\nПЕРЕД ВЫХОДОМ НА ЗАДАНИЕ"
	operator_desc.position = Vector2(18, 55)
	operator_desc.size = Vector2(294, 42)
	operator_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	operator_desc.add_theme_font_size_override("font_size", 11)
	operator_desc.add_theme_color_override("font_color", MUTED)
	soldier_panel.add_child(operator_desc)

	var soldier_stage := _panel(Vector2(337, 220), Vector2(300, 385))
	add_child(soldier_stage)
	_add_3d_soldier_preview(soldier_stage)

	var operator_tag := Label.new()
	operator_tag.text = "ELITE OPERATIVE  /  001"
	operator_tag.position = Vector2(15, 350)
	operator_tag.size = Vector2(270, 22)
	operator_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	operator_tag.add_theme_font_size_override("font_size", 12)
	operator_tag.add_theme_color_override("font_color", ACCENT)
	soldier_stage.add_child(operator_tag)

	# Scrollable equipment panel keeps all eight categories accessible on mobile.
	var content := _panel(Vector2(670, 112), Vector2(578, 570))
	add_child(content)

	var loadout_title := Label.new()
	loadout_title.text = "КОМПЛЕКТ БОЙЦА"
	loadout_title.position = Vector2(20, 14)
	loadout_title.size = Vector2(520, 32)
	loadout_title.add_theme_font_size_override("font_size", 22)
	loadout_title.add_theme_color_override("font_color", Color(0.90, 0.93, 0.86))
	content.add_child(loadout_title)

	var loadout_hint := Label.new()
	loadout_hint.text = "ВЫБЕРИТЕ СНАРЯЖЕНИЕ  •  ИЗМЕНЕНИЯ СОХРАНЯЮТСЯ"
	loadout_hint.position = Vector2(22, 46)
	loadout_hint.size = Vector2(530, 20)
	loadout_hint.add_theme_font_size_override("font_size", 10)
	loadout_hint.add_theme_color_override("font_color", MUTED)
	content.add_child(loadout_hint)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(12, 75)
	scroll.size = Vector2(550, 475)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var options_root := Control.new()
	options_root.custom_minimum_size = Vector2(525, 625)
	scroll.add_child(options_root)

	_add_section(options_root, "01  /  ОСНОВНОЕ ОРУЖИЕ", 8)
	weapon_buttons = _add_choices(options_root, ["АВТОМАТ", "ДРОБОВИК", "ПИСТОЛЕТ", "МАЧЕТА"], 34, selected_weapon, "weapon")
	_add_section(options_root, "02  /  ПРИЦЕЛ", 82)
	sight_buttons = _add_choices(options_root, ["КОЛЛИМАТОР", "ГОЛОГРАФИЧЕСКИЙ", "БЕЗ ПРИЦЕЛА"], 108, selected_sight, "sight")
	_add_section(options_root, "03  /  ФОРМА", 156)
	uniform_buttons = _add_choices(options_root, ["ОЛИВА", "ПЕСОЧНЫЙ", "ТЁМНЫЙ"], 182, selected_uniform, "uniform")
	_add_section(options_root, "04  /  ШЛЕМ", 230)
	helm_buttons = _add_choices(options_root, ["СТАНДАРТ", "ГАРНИТУРА", "ВИЗОР"], 256, selected_helmet, "helmet")
	_add_section(options_root, "05  /  РЮКЗАК", 304)
	pack_buttons = _add_choices(options_root, ["КОМПАКТНЫЙ", "ШТУРМОВОЙ", "РАДИО"], 330, selected_pack, "pack")
	_add_section(options_root, "06  /  ПЕРЧАТКИ", 378)
	glove_buttons = _add_choices(options_root, ["ТАКТИЧЕСКИЕ", "УСИЛЕННЫЕ", "БЕЗ ПАЛЬЦЕВ"], 404, selected_gloves, "gloves")
	_add_section(options_root, "07  /  БРОНЕЖИЛЕТ", 452)
	vest_buttons = _add_choices(options_root, ["ЛЁГКИЙ", "ШТУРМОВОЙ", "ТЯЖЁЛЫЙ"], 478, selected_vest, "vest")
	_add_section(options_root, "08  /  КАМУФЛЯЖ", 526)
	camo_buttons = _add_choices(options_root, ["ЛЕСНОЙ", "ПУСТЫННЫЙ", "ГОРОДСКОЙ"], 552, selected_camo, "camo")

	status_label = Label.new()
	status_label.position = Vector2(340, 650)
	status_label.size = Vector2(890, 28)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.add_theme_font_size_override("font_size", 12)
	status_label.add_theme_color_override("font_color", MUTED)
	status_label.text = "СНАРЯЖЕНИЕ СОХРАНЯЕТСЯ АВТОМАТИЧЕСКИ"
	add_child(status_label)

func _panel(pos: Vector2, panel_size: Vector2) -> Panel:
	var panel = Panel.new()
	panel.position = pos
	panel.size = panel_size
	var style = StyleBoxFlat.new()
	style.bg_color = PANEL
	style.border_color = Color(0.22, 0.29, 0.25)
	style.set_border_width_all(1)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _add_3d_soldier_preview(parent: Control) -> void:
	var viewport_container := SubViewportContainer.new()
	viewport_container.position = Vector2(5, 5)
	viewport_container.size = Vector2(290, 330)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_input_area = viewport_container
	parent.add_child(viewport_container)

	preview_viewport = SubViewport.new()
	preview_viewport.size = Vector2i(580, 660)
	preview_viewport.transparent_bg = true
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport_container.add_child(preview_viewport)

	preview_scene = Node3D.new()
	preview_scene.name = "OperatorPreviewScene"
	preview_viewport.add_child(preview_scene)

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color(0.012, 0.022, 0.025)
	sky_material.sky_horizon_color = Color(0.075, 0.105, 0.095)
	sky_material.ground_bottom_color = Color(0.008, 0.014, 0.016)
	sky_material.ground_horizon_color = Color(0.035, 0.055, 0.048)
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.58, 0.64, 0.56)
	environment.ambient_light_energy = 1.18
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.16
	environment.adjustment_contrast = 1.08
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment_node.environment = environment
	preview_scene.add_child(environment_node)

	# Dark studio wall behind the operator gives the preview more depth.
	var backdrop := MeshInstance3D.new()
	backdrop.name = "TacticalBackdrop"
	var backdrop_mesh := BoxMesh.new()
	backdrop_mesh.size = Vector3(3.35, 4.2, 0.12)
	backdrop.mesh = backdrop_mesh
	backdrop.position = Vector3(0, 1.65, 1.05)
	var backdrop_material := StandardMaterial3D.new()
	backdrop_material.albedo_color = Color(0.025, 0.039, 0.035)
	backdrop_material.metallic = 0.22
	backdrop_material.roughness = 0.78
	backdrop.material_override = backdrop_material
	preview_scene.add_child(backdrop)

	# Subtle vertical light bars frame the character without hiding equipment.
	for side in [-1.0, 1.0]:
		var light_bar := MeshInstance3D.new()
		light_bar.name = "BackdropLightBar"
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(0.025, 2.55, 0.035)
		light_bar.mesh = bar_mesh
		light_bar.position = Vector3(side * 1.28, 1.62, 0.96)
		var bar_material := StandardMaterial3D.new()
		bar_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bar_material.albedo_color = Color(0.43, 0.55, 0.31, 0.82)
		light_bar.material_override = bar_material
		preview_scene.add_child(light_bar)

	var backdrop_line := MeshInstance3D.new()
	var line_mesh := BoxMesh.new()
	line_mesh.size = Vector3(2.5, 0.018, 0.025)
	backdrop_line.mesh = line_mesh
	backdrop_line.position = Vector3(0, 0.48, 0.96)
	var line_material := StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color(0.20, 0.29, 0.19)
	backdrop_line.material_override = line_material
	preview_scene.add_child(backdrop_line)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-32, -28, 0)
	key_light.light_color = Color(1.0, 0.89, 0.73)
	key_light.light_energy = 1.7
	key_light.shadow_enabled = true
	preview_scene.add_child(key_light)

	var fill_light := OmniLight3D.new()
	fill_light.position = Vector3(2.0, 2.1, -2.0)
	fill_light.light_color = Color(0.60, 0.76, 0.61)
	fill_light.light_energy = 1.65
	fill_light.omni_range = 6.0
	preview_scene.add_child(fill_light)

	# Soft frontal fill reveals the face, vest and hands without flattening the model.
	var front_light := OmniLight3D.new()
	front_light.name = "OperatorFrontFill"
	front_light.position = Vector3(0.0, 2.0, -2.65)
	front_light.light_color = Color(0.82, 0.88, 0.78)
	front_light.light_energy = 1.8
	front_light.omni_range = 5.2
	preview_scene.add_child(front_light)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(-1.45, 2.35, 1.25)
	rim_light.light_color = Color(0.72, 0.83, 0.58)
	rim_light.light_energy = 2.2
	rim_light.omni_range = 4.5
	preview_scene.add_child(rim_light)

	var preview_floor := MeshInstance3D.new()
	preview_floor.name = "PreviewFloor"
	var floor_mesh := CylinderMesh.new()
	floor_mesh.top_radius = 1.05
	floor_mesh.bottom_radius = 1.05
	floor_mesh.height = 0.10
	preview_floor.mesh = floor_mesh
	preview_floor.position.y = -0.08
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.055, 0.073, 0.064)
	floor_material.metallic = 0.48
	floor_material.roughness = 0.34
	preview_floor.material_override = floor_material
	preview_scene.add_child(preview_floor)

	var platform_ring := MeshInstance3D.new()
	platform_ring.name = "PreviewPlatformRing"
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.91
	ring_mesh.outer_radius = 0.96
	platform_ring.mesh = ring_mesh
	platform_ring.position.y = -0.015
	var ring_material := StandardMaterial3D.new()
	ring_material.albedo_color = Color(0.34, 0.43, 0.25)
	ring_material.metallic = 0.62
	ring_material.roughness = 0.28
	platform_ring.material_override = ring_material
	preview_scene.add_child(platform_ring)

	preview_orbit = Node3D.new()
	preview_orbit.name = "CameraOrbit"
	preview_orbit.position = Vector3(0, 1.25, 0)
	preview_scene.add_child(preview_orbit)

	preview_camera = Camera3D.new()
	preview_camera.position = Vector3(0, 0.12, -preview_camera_distance)
	preview_camera.rotation.y = PI
	preview_camera.fov = 37.0
	preview_camera.current = true
	preview_orbit.add_child(preview_camera)

	preview_builder = load("res://scripts/world.gd").new() as Node3D
	preview_builder.name = "SoldierModelBuilder"
	_refresh_soldier_preview()


func _refresh_soldier_preview() -> void:
	if not is_instance_valid(preview_scene) or not is_instance_valid(preview_builder):
		return
	if is_instance_valid(preview_body):
		preview_body.queue_free()

	preview_body = CharacterBody3D.new()
	preview_body.name = "MenuPreviewOperator"
	preview_body.set_script(load("res://scripts/menu_preview_dummy.gd"))
	preview_body.set("selected_sight", selected_sight)
	preview_body.set("selected_uniform", selected_uniform)
	preview_body.set("selected_helmet", selected_helmet)
	preview_body.set("selected_pack", selected_pack)
	preview_body.set("selected_gloves", selected_gloves)
	preview_body.set("selected_vest", selected_vest)
	preview_body.set("selected_camo", selected_camo)
	preview_body.set("weapon_index", selected_weapon)
	preview_body.position = Vector3(0, 1.25, 0)
	preview_scene.add_child(preview_body)
	preview_builder.create_soldier(preview_body, Color(0.34, 0.43, 0.28))
	preview_visual = preview_body.get_node_or_null("PlayerVisual") as Node3D
	preview_head_pivot = null
	if is_instance_valid(preview_visual):
		preview_head_pivot = Node3D.new()
		preview_head_pivot.name = "MenuHeadPivot"
		preview_head_pivot.position = Vector3(0, 0.85, 0)
		preview_visual.add_child(preview_head_pivot)
		var head_part_names := [
			"Head", "LeftEar", "RightEar", "LeftEyebrow", "RightEyebrow",
			"LeftEye", "RightEye", "NoseBridge", "FaceCover",
			"HelmetEarLeft", "HelmetEarRight", "HelmetCrown", "Helmet",
			"HelmetFrontMount", "EyeProtection", "HelmetLeftRail",
			"HelmetRightRail", "HelmetChinStrapLeft", "HelmetChinStrapRight",
			"HelmetRearBand", "HelmetCommsLeft", "HelmetCommsRight",
			"CommsMicrophone", "CommsHelmetTopRail", "HelmetVisor",
			"VisorTopRim", "VisorSideLeft", "VisorSideRight"
		]
		for part_name in head_part_names:
			var head_part := preview_visual.get_node_or_null(part_name)
			if head_part != null:
				head_part.reparent(preview_head_pivot, true)
	preview_left_arm = preview_visual.get_node_or_null("LeftArm") as Node3D if is_instance_valid(preview_visual) else null
	preview_right_arm = preview_visual.get_node_or_null("RightArm") as Node3D if is_instance_valid(preview_visual) else null
	preview_left_elbow = preview_visual.get_node_or_null("LeftArm/ElbowPivot") as Node3D if is_instance_valid(preview_visual) else null
	preview_right_elbow = preview_visual.get_node_or_null("RightArm/ElbowPivot") as Node3D if is_instance_valid(preview_visual) else null
	preview_left_leg = preview_visual.get_node_or_null("LeftLegPivot") as Node3D if is_instance_valid(preview_visual) else null
	preview_right_leg = preview_visual.get_node_or_null("RightLegPivot") as Node3D if is_instance_valid(preview_visual) else null
	preview_rifle = preview_visual.get_node_or_null("VisibleRifle") as Node3D if is_instance_valid(preview_visual) else null
	preview_torso = preview_visual.get_node_or_null("Torso") as MeshInstance3D if is_instance_valid(preview_visual) else null
	# Menu-only two-handed ready pose: bend elbows and bring both palms
	# toward the grip and handguard while keeping the rifle at chest height.
	if is_instance_valid(preview_left_arm):
		preview_left_arm.position.z = 0.10
		preview_left_arm_rest = preview_left_arm.rotation + Vector3(0.12, 0.0, 0.06)
		preview_left_arm.rotation = preview_left_arm_rest
	if is_instance_valid(preview_right_arm):
		preview_right_arm.position.z = 0.10
		preview_right_arm_rest = preview_right_arm.rotation + Vector3(0.12, 0.0, -0.06)
		preview_right_arm.rotation = preview_right_arm_rest
	if is_instance_valid(preview_left_elbow):
		preview_left_elbow.position = Vector3(0.25, -0.18, -0.13)
		preview_left_elbow.rotation = Vector3(0.72, -0.10, 0.0)
	if is_instance_valid(preview_right_elbow):
		preview_right_elbow.position = Vector3(-0.25, -0.18, -0.13)
		preview_right_elbow.rotation = Vector3(0.72, 0.10, 0.0)
	if is_instance_valid(preview_rifle):
		preview_rifle.position = Vector3(0.03, 0.30, -0.20)
	if is_instance_valid(preview_left_leg):
		preview_left_leg_rest = preview_left_leg.rotation
	if is_instance_valid(preview_right_leg):
		preview_right_leg_rest = preview_right_leg.rotation
	if is_instance_valid(preview_rifle):
		preview_rifle_rest = preview_rifle.rotation
	if is_instance_valid(preview_torso):
		preview_torso_scale = preview_torso.scale

func _soldier_piece(parent: Control, pos: Vector2, piece_size: Vector2, color: Color, radius: int = 6) -> Panel:
	var piece := Panel.new()
	piece.position = pos
	piece.size = piece_size
	var piece_style := StyleBoxFlat.new()
	piece_style.bg_color = color
	piece_style.set_corner_radius_all(radius)
	piece.add_theme_stylebox_override("panel", piece_style)
	parent.add_child(piece)
	return piece

func _add_soldier_preview(parent: Control) -> void:
	var art_root := Control.new()
	art_root.position = Vector2(-55, -5)
	art_root.scale = Vector2(1.42, 1.42)
	parent.add_child(art_root)
	var glow := ColorRect.new()
	glow.position = Vector2(93, 2)
	glow.size = Vector2(160, 160)
	glow.color = Color(0.30, 0.42, 0.25, 0.16)
	art_root.add_child(glow)

	var dark_gear := Color(0.12, 0.17, 0.14)
	var armor := Color(0.29, 0.36, 0.25)
	var armor_light := Color(0.40, 0.47, 0.31)
	var trim := Color(0.56, 0.61, 0.39)
	var skin := Color(0.39, 0.34, 0.27)

	_soldier_piece(art_root, Vector2(143, 126), Vector2(27, 43), dark_gear, 5)
	_soldier_piece(art_root, Vector2(176, 126), Vector2(27, 43), dark_gear, 5)
	_soldier_piece(art_root, Vector2(137, 161), Vector2(36, 9), Color(0.07, 0.09, 0.08), 3)
	_soldier_piece(art_root, Vector2(174, 161), Vector2(36, 9), Color(0.07, 0.09, 0.08), 3)

	_soldier_piece(art_root, Vector2(111, 77), Vector2(30, 61), armor, 8)
	_soldier_piece(art_root, Vector2(202, 77), Vector2(30, 61), armor, 8)
	_soldier_piece(art_root, Vector2(119, 70), Vector2(108, 72), dark_gear, 10)
	_soldier_piece(art_root, Vector2(130, 77), Vector2(86, 59), armor, 8)
	_soldier_piece(art_root, Vector2(149, 83), Vector2(49, 43), armor_light, 5)
	_soldier_piece(art_root, Vector2(155, 88), Vector2(37, 5), trim, 2)
	_soldier_piece(art_root, Vector2(155, 99), Vector2(37, 5), dark_gear, 2)
	_soldier_piece(art_root, Vector2(155, 110), Vector2(37, 5), trim, 2)

	_soldier_piece(art_root, Vector2(158, 60), Vector2(29, 17), skin, 5)
	_soldier_piece(art_root, Vector2(151, 31), Vector2(43, 36), skin, 8)
	_soldier_piece(art_root, Vector2(143, 17), Vector2(59, 23), armor_light, 10)
	_soldier_piece(art_root, Vector2(139, 34), Vector2(67, 7), dark_gear, 3)
	_soldier_piece(art_root, Vector2(157, 12), Vector2(31, 7), trim, 3)

	_soldier_piece(art_root, Vector2(148, 42), Vector2(48, 7), dark_gear, 3)
	_soldier_piece(art_root, Vector2(153, 51), Vector2(39, 13), dark_gear, 5)
	_soldier_piece(art_root, Vector2(105, 75), Vector2(37, 22), armor_light, 7)
	_soldier_piece(art_root, Vector2(210, 75), Vector2(37, 22), armor_light, 7)
	_soldier_piece(art_root, Vector2(136, 117), Vector2(30, 20), dark_gear, 4)
	_soldier_piece(art_root, Vector2(174, 117), Vector2(30, 20), dark_gear, 4)
	_soldier_piece(art_root, Vector2(141, 120), Vector2(20, 13), trim, 3)
	_soldier_piece(art_root, Vector2(179, 120), Vector2(20, 13), trim, 3)
	_soldier_piece(art_root, Vector2(139, 143), Vector2(31, 12), armor_light, 4)
	_soldier_piece(art_root, Vector2(177, 143), Vector2(31, 12), armor_light, 4)
	_soldier_piece(art_root, Vector2(135, 164), Vector2(40, 10), dark_gear, 3)
	_soldier_piece(art_root, Vector2(172, 164), Vector2(40, 10), dark_gear, 3)

	var rifle := ColorRect.new()
	rifle.position = Vector2(105, 105)
	rifle.size = Vector2(137, 8)
	rifle.rotation = -0.28
	rifle.color = Color(0.055, 0.07, 0.065)
	art_root.add_child(rifle)
	var barrel := ColorRect.new()
	barrel.position = Vector2(99, 99)
	barrel.size = Vector2(48, 3)
	barrel.rotation = -0.28
	barrel.color = Color(0.48, 0.52, 0.39)
	art_root.add_child(barrel)

	var role := Label.new()
	role.text = "ELITE OPERATIVE  •  READY"
	role.position = Vector2(18, 220)
	role.size = Vector2(309, 20)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role.add_theme_font_size_override("font_size", 13)
	role.add_theme_color_override("font_color", ACCENT)
	parent.add_child(role)

func _add_section(parent: Control, text_value: String, y: float):
	var label = Label.new()
	label.text = text_value
	label.position = Vector2(28, y)
	label.size = Vector2(690, 30)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", ACCENT)
	parent.add_child(label)

func _add_choices(parent: Control, names: Array, y: float, selected: int, category: String) -> Array[Button]:
	var result: Array[Button] = []
	for i in range(names.size()):
		var button = Button.new()
		button.text = names[i]
		var button_width := 122.0 if names.size() > 3 else 158.0
		var button_step := 128.0 if names.size() > 3 else 168.0
		button.position = Vector2(18 + i * button_step, y)
		button.size = Vector2(button_width, 42)
		button.add_theme_font_size_override("font_size", 12)
		button.pressed.connect(_select_option.bind(category, i))
		parent.add_child(button)
		result.append(button)
	_update_choice_styles(result, selected)
	return result

func _update_choice_styles(buttons: Array[Button], selected: int):
	for i in range(buttons.size()):
		var style = StyleBoxFlat.new()
		style.bg_color = Color(0.30, 0.36, 0.27) if i == selected else Color(0.09, 0.12, 0.12)
		style.border_color = ACCENT if i == selected else Color(0.22, 0.28, 0.25)
		style.set_border_width_all(1)
		style.corner_radius_top_left = 5
		style.corner_radius_top_right = 5
		style.corner_radius_bottom_left = 5
		style.corner_radius_bottom_right = 5
		buttons[i].add_theme_stylebox_override("normal", style)
		buttons[i].add_theme_color_override("font_color", Color(0.95, 0.96, 0.90) if i == selected else MUTED)

func _select_option(category: String, index: int):
	match category:
		"weapon":
			selected_weapon = index
			_update_choice_styles(weapon_buttons, selected_weapon)
		"sight":
			selected_sight = index
			_update_choice_styles(sight_buttons, selected_sight)
		"uniform":
			selected_uniform = index
			_update_choice_styles(uniform_buttons, selected_uniform)
		"helmet":
			selected_helmet = index
			_update_choice_styles(helm_buttons, selected_helmet)
		"pack":
			selected_pack = index
			_update_choice_styles(pack_buttons, selected_pack)
		"gloves":
			selected_gloves = index
			_update_choice_styles(glove_buttons, selected_gloves)
		"vest":
			selected_vest = index
			_update_choice_styles(vest_buttons, selected_vest)
		"camo":
			selected_camo = index
			_update_choice_styles(camo_buttons, selected_camo)
	_save_loadout()
	_refresh_soldier_preview()
	if status_label:
		status_label.text = "ВЫБРАНО: " + _selection_name(category, index)

func _selection_name(category: String, index: int) -> String:
	var choices = {
		"weapon": ["АВТОМАТ", "ДРОБОВИК", "ПИСТОЛЕТ", "МАЧЕТА"],
		"sight": ["КОЛЛИМАТОР", "ГОЛОГРАФИЧЕСКИЙ", "БЕЗ ПРИЦЕЛА"],
		"uniform": ["ОЛИВА", "ПЕСОЧНЫЙ", "ТЁМНЫЙ"],
		"helmet": ["СТАНДАРТ", "ГАРНИТУРА", "ВИЗОР"],
		"pack": ["КОМПАКТНЫЙ", "ШТУРМОВОЙ", "РАДИО"],
		"gloves": ["ТАКТИЧЕСКИЕ", "УСИЛЕННЫЕ", "БЕЗ ПАЛЬЦЕВ"],
		"vest": ["ЛЁГКИЙ", "ШТУРМОВОЙ", "ТЯЖЁЛЫЙ"],
		"camo": ["ЛЕСНОЙ", "ПУСТЫННЫЙ", "ГОРОДСКОЙ"]
	}
	return choices[category][index]

func _save_loadout():
	var config = ConfigFile.new()
	config.set_value("loadout", "weapon", selected_weapon)
	config.set_value("loadout", "sight", selected_sight)
	config.set_value("loadout", "uniform", selected_uniform)
	config.set_value("loadout", "helmet", selected_helmet)
	config.set_value("loadout", "pack", selected_pack)
	config.set_value("loadout", "gloves", selected_gloves)
	config.set_value("loadout", "vest", selected_vest)
	config.set_value("loadout", "camo", selected_camo)
	config.save("user://loadout.cfg")


func _on_player_name_changed(_value: String) -> void:
	_save_player_name()

func _start_game():
	_save_player_name()
	_save_loadout()
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _open_control_editor():
	var config = ConfigFile.new()
	config.set_value("layout", "open_editor_on_start", true)
	config.save("user://controls_layout.cfg")
	get_tree().change_scene_to_file("res://scenes/main.tscn")


var menu_music_player: AudioStreamPlayer

func _play_menu_music():
	var sample_rate := 11025
	var duration := 8.0
	var frame_count := int(sample_rate * duration)
	var bytes := PackedByteArray()
	bytes.resize(frame_count * 2)
	var melody := [
		[392.0, 0.0], [493.88, 2.0], [587.33, 4.0], [493.88, 6.0]
	]
	for i in range(frame_count):
		var t := float(i) / sample_rate
		var section := fmod(t, 8.0)
		var chord_root := 110.0
		if section >= 2.0 and section < 4.0:
			chord_root = 130.81
		elif section >= 4.0 and section < 6.0:
			chord_root = 146.83
		elif section >= 6.0:
			chord_root = 98.0
		var pad := sin(TAU * chord_root * t) * 0.25
		pad += sin(TAU * chord_root * 1.5 * t) * 0.13
		pad += sin(TAU * chord_root * 2.0 * t) * 0.07
		var note_index := int(section / 2.0)
		var note_frequency: float = melody[note_index][0]
		var note_phase := fmod(section, 2.0)
		var note_envelope := sin(PI * note_phase / 2.0) * (1.0 - note_phase / 2.0)
		var lead := sin(TAU * note_frequency * t) * note_envelope * 0.13
		lead += sin(TAU * note_frequency * 2.0 * t) * note_envelope * 0.035
		var beat_phase := fmod(t, 0.5)
		var beat_index := int(t / 0.5)
		var kick := 0.0
		if beat_phase < 0.18:
			var kick_fade := 1.0 - beat_phase / 0.18
			kick = sin(TAU * (92.0 - 48.0 * beat_phase / 0.18) * beat_phase) * kick_fade * 0.20
		var percussion := 0.0
		if beat_index % 4 == 2 and beat_phase < 0.12:
			var snare_fade := 1.0 - beat_phase / 0.12
			percussion = sin(TAU * 1750.0 * t) * snare_fade * 0.045
		if beat_phase < 0.025:
			percussion += sin(TAU * 6200.0 * t) * (1.0 - beat_phase / 0.025) * 0.025
		var sample := pad + lead + kick + percussion
		bytes.encode_s16(i * 2, int(clamp(sample * 0.72, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frame_count
	menu_music_player = AudioStreamPlayer.new()
	menu_music_player.name = "TacticalMenuMusic"
	menu_music_player.stream = stream
	menu_music_player.bus = "Music"
	menu_music_player.volume_db = -14.5
	add_child(menu_music_player)
	menu_music_player.play()


const AUDIO_BUS_NAMES: Array[String] = ["Music", "Effects", "Character"]
var audio_levels := {"Music": 0.70, "Effects": 0.85, "Character": 0.80}
var audio_muted := false

func _setup_audio_buses() -> void:
	for bus_name in AUDIO_BUS_NAMES:
		var bus_index := AudioServer.get_bus_index(bus_name)
		if bus_index < 0:
			bus_index = AudioServer.bus_count
			AudioServer.add_bus(bus_index)
			AudioServer.set_bus_name(bus_index, bus_name)
		AudioServer.set_bus_send(bus_index, "Master")
	_apply_audio_settings()

func _load_audio_settings() -> void:
	var config := ConfigFile.new()
	if config.load("user://audio.cfg") == OK:
		for bus_name in AUDIO_BUS_NAMES:
			audio_levels[bus_name] = clampf(float(config.get_value("audio", bus_name, audio_levels[bus_name])), 0.0, 1.0)
		audio_muted = bool(config.get_value("audio", "muted", false))
	_apply_audio_settings()

func _save_audio_settings() -> void:
	var config := ConfigFile.new()
	for bus_name in AUDIO_BUS_NAMES:
		config.set_value("audio", bus_name, float(audio_levels[bus_name]))
	config.set_value("audio", "muted", audio_muted)
	config.save("user://audio.cfg")

func _apply_audio_settings() -> void:
	for bus_name in AUDIO_BUS_NAMES:
		var bus_index := AudioServer.get_bus_index(bus_name)
		if bus_index >= 0:
			var level := float(audio_levels[bus_name])
			var volume_db := linear_to_db(maxf(level, 0.0001))
			AudioServer.set_bus_volume_db(bus_index, volume_db)
			AudioServer.set_bus_mute(bus_index, audio_muted)

func _open_audio_settings() -> void:
	var popup := PopupPanel.new()
	popup.name = "AudioSettingsPopup"
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(390, 300)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)

	var title := Label.new()
	title.text = "НАСТРОЙКИ ЗВУКА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	layout.add_child(title)

	var descriptions := [
		["Music", "МУЗЫКА"],
		["Effects", "ЭФФЕКТЫ И ИНТЕРФЕЙС"],
		["Character", "ЗВУКИ БОЙЦА"]
	]
	for item in descriptions:
		var bus_name: String = item[0]
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		var heading := Label.new()
		heading.text = item[1] + "  —  " + str(roundi(float(audio_levels[bus_name]) * 100.0)) + "%"
		heading.name = bus_name + "Value"
		row.add_child(heading)
		var slider := HSlider.new()
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.05
		slider.value = float(audio_levels[bus_name])
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value_changed.connect(_on_audio_level_changed.bind(bus_name, heading, item[1]))
		row.add_child(slider)
		layout.add_child(row)

	var mute_button := Button.new()
	mute_button.text = "ВКЛЮЧИТЬ ЗВУК" if audio_muted else "ОТКЛЮЧИТЬ ЗВУК"
	mute_button.custom_minimum_size = Vector2(0, 42)
	mute_button.pressed.connect(func():
		audio_muted = not audio_muted
		_apply_audio_settings()
		_save_audio_settings()
		mute_button.text = "ВКЛЮЧИТЬ ЗВУК" if audio_muted else "ОТКЛЮЧИТЬ ЗВУК"
	)
	layout.add_child(mute_button)

	var close_button := Button.new()
	close_button.text = "ГОТОВО"
	close_button.custom_minimum_size = Vector2(0, 40)
	close_button.pressed.connect(popup.queue_free)
	layout.add_child(close_button)

	panel.add_child(layout)
	popup.add_child(panel)
	add_child(popup)
	popup.popup_centered()

func _on_audio_level_changed(value: float, bus_name: String, heading: Label, label_text: String) -> void:
	audio_levels[bus_name] = value
	heading.text = label_text + "  —  " + str(roundi(value * 100.0)) + "%"
	_apply_audio_settings()
	_save_audio_settings()


const FPS_OPTIONS: Array[int] = [30, 60, 90, 120, 0]
var selected_fps_limit: int = 60

func _load_fps_setting() -> void:
	var config := ConfigFile.new()
	if config.load("user://display.cfg") == OK:
		selected_fps_limit = int(config.get_value("display", "fps_limit", 60))
	if not FPS_OPTIONS.has(selected_fps_limit):
		selected_fps_limit = 60
	_apply_fps_limit()

func _apply_fps_limit() -> void:
	Engine.max_fps = selected_fps_limit

func _save_fps_setting() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "fps_limit", selected_fps_limit)
	config.save("user://display.cfg")

func _open_fps_settings() -> void:
	var popup := PopupPanel.new()
	popup.name = "FpsSettingsPopup"
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(460, 440)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 13)

	var title := Label.new()
	title.text = "НАСТРОЙКИ ЭКРАНА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 25)
	layout.add_child(title)

	var info := Label.new()
	var refresh_rate: float = DisplayServer.screen_get_refresh_rate()
	info.text = "Частота экрана телефона: %.0f Гц" % refresh_rate if refresh_rate > 0.0 else "Частота экрана: данные недоступны"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 15)
	info.add_theme_color_override("font_color", MUTED)
	layout.add_child(info)

	var fps_label := Label.new()
	fps_label.text = "ОГРАНИЧЕНИЕ КАДРОВ ИГРЫ"
	fps_label.add_theme_font_size_override("font_size", 17)
	layout.add_child(fps_label)

	var fps_option := OptionButton.new()
	fps_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fps_option.custom_minimum_size = Vector2(0, 48)
	fps_option.add_theme_font_size_override("font_size", 18)
	fps_option.get_popup().add_theme_font_size_override("font_size", 18)
	fps_option.get_popup().add_theme_constant_override("v_separation", 8)
	for value in FPS_OPTIONS:
		fps_option.add_item("Без ограничения" if value == 0 else str(value) + " FPS", value)
	fps_option.select(maxi(FPS_OPTIONS.find(selected_fps_limit), 0))
	fps_option.item_selected.connect(_on_fps_option_selected.bind(fps_option))
	layout.add_child(fps_option)

	var scale_label := Label.new()
	scale_label.text = "КАЧЕСТВО РЕНДЕРИНГА"
	scale_label.add_theme_font_size_override("font_size", 17)
	layout.add_child(scale_label)

	var scale_option := OptionButton.new()
	scale_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_option.custom_minimum_size = Vector2(0, 48)
	scale_option.add_theme_font_size_override("font_size", 18)
	scale_option.get_popup().add_theme_font_size_override("font_size", 18)
	scale_option.get_popup().add_theme_constant_override("v_separation", 8)
	scale_option.add_item("Низкое — быстрее", 70)
	scale_option.add_item("Среднее — баланс", 85)
	scale_option.add_item("Высокое — чётче", 100)
	var render_percent := _load_display_value("render_percent", 100)
	scale_option.select(0 if render_percent == 70 else (1 if render_percent == 85 else 2))
	scale_option.item_selected.connect(_on_render_scale_selected.bind(scale_option))
	layout.add_child(scale_option)

	var fov_label := Label.new()
	fov_label.text = "ОБЗОР ПО БОКАМ / FOV"
	fov_label.add_theme_font_size_override("font_size", 17)
	layout.add_child(fov_label)

	var fov_option := OptionButton.new()
	fov_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fov_option.custom_minimum_size = Vector2(0, 48)
	fov_option.add_theme_font_size_override("font_size", 18)
	fov_option.get_popup().add_theme_font_size_override("font_size", 18)
	fov_option.get_popup().add_theme_constant_override("v_separation", 8)
	for value in [75, 80, 85, 90]:
		fov_option.add_item(str(value) + "°", value)
	var saved_fov := _load_display_value("camera_fov", 75)
	var fov_values: Array[int] = [75, 80, 85, 90]
	fov_option.select(maxi(fov_values.find(saved_fov), 0))
	fov_option.item_selected.connect(_on_fov_option_selected.bind(fov_option))
	layout.add_child(fov_option)

	var note := Label.new()
	note.text = "Больше FOV — шире обзор по бокам. Высокое значение немного искажает края."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", MUTED)
	layout.add_child(note)

	panel.add_child(layout)
	popup.add_child(panel)
	add_child(popup)
	popup.popup_centered()

func _load_display_value(key: String, default_value: int) -> int:
	var config := ConfigFile.new()
	if config.load("user://display.cfg") == OK:
		return int(config.get_value("display", key, default_value))
	return default_value

func _save_display_value(key: String, value: int) -> void:
	var config := ConfigFile.new()
	config.load("user://display.cfg")
	config.set_value("display", key, value)
	config.save("user://display.cfg")

func _on_fps_option_selected(index: int, option: OptionButton) -> void:
	selected_fps_limit = option.get_item_id(index)
	_apply_fps_limit()
	_save_fps_setting()

func _on_render_scale_selected(index: int, option: OptionButton) -> void:
	var percent := option.get_item_id(index)
	_save_display_value("render_percent", percent)

func _on_fov_option_selected(index: int, option: OptionButton) -> void:
	_save_display_value("camera_fov", option.get_item_id(index))

func _open_online_lobby():
	_save_player_name()
	get_tree().change_scene_to_file("res://scenes/online_lobby.tscn")


func _show_exit_confirmation() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "ВЫХОД ИЗ ИГРЫ"
	dialog.dialog_text = "Вы действительно хотите закрыть игру?"
	dialog.confirmed.connect(_quit_game)
	add_child(dialog)
	dialog.popup_centered()

func _quit_game() -> void:
	get_tree().quit()
