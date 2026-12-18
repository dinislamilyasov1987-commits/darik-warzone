extends Control

var selected_weapon := 0
var selected_sight := 0
var selected_uniform := 0
var status_label: Label
var weapon_buttons: Array[Button] = []
var sight_buttons: Array[Button] = []
var uniform_buttons: Array[Button] = []

const PANEL := Color(0.055, 0.075, 0.075, 0.96)
const MUTED := Color(0.62, 0.68, 0.64)
const ACCENT := Color(0.78, 0.84, 0.57)

func _ready():
	_load_loadout()
	_build_menu()

func _load_loadout():
	var config = ConfigFile.new()
	if config.load("user://loadout.cfg") == OK:
		selected_weapon = clampi(int(config.get_value("loadout", "weapon", 0)), 0, 2)
		selected_sight = clampi(int(config.get_value("loadout", "sight", 0)), 0, 2)
		selected_uniform = clampi(int(config.get_value("loadout", "uniform", 0)), 0, 2)

func _build_menu():
	var bg = ColorRect.new()
	bg.color = Color(0.018, 0.027, 0.03)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var left_glow = ColorRect.new()
	left_glow.color = Color(0.08, 0.13, 0.11, 0.45)
	left_glow.position = Vector2(0, 0)
	left_glow.size = Vector2(430, 720)
	add_child(left_glow)

	var header = Label.new()
	header.text = "DARIK  /  WARZONE"
	header.position = Vector2(54, 28)
	header.size = Vector2(620, 52)
	header.add_theme_font_size_override("font_size", 34)
	header.add_theme_color_override("font_color", ACCENT)
	add_child(header)

	var sub = Label.new()
	sub.text = "TACTICAL OPERATIONS     •     СЕЗОН 01"
	sub.position = Vector2(57, 78)
	sub.size = Vector2(620, 30)
	sub.add_theme_font_size_override("font_size", 15)
	sub.add_theme_color_override("font_color", MUTED)
	add_child(sub)

	var operator_title = Label.new()
	operator_title.text = "БОЕЦ"
	operator_title.position = Vector2(68, 190)
	operator_title.size = Vector2(330, 54)
	operator_title.add_theme_font_size_override("font_size", 38)
	operator_title.add_theme_color_override("font_color", Color(0.9, 0.92, 0.86))
	add_child(operator_title)

	var operator_desc = Label.new()
	operator_desc.text = "ПОДГОТОВЬТЕ СНАРЯЖЕНИЕ\nПЕРЕД ВЫХОДОМ НА ЗАДАНИЕ"
	operator_desc.position = Vector2(70, 248)
	operator_desc.size = Vector2(330, 70)
	operator_desc.add_theme_font_size_override("font_size", 17)
	operator_desc.add_theme_color_override("font_color", MUTED)
	add_child(operator_desc)

	var soldier_panel = _panel(Vector2(55, 350), Vector2(345, 210))
	add_child(soldier_panel)
	var silhouette = Label.new()
	silhouette.text = "◢"
	silhouette.position = Vector2(130, 5)
	silhouette.size = Vector2(100, 145)
	silhouette.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	silhouette.add_theme_font_size_override("font_size", 110)
	silhouette.add_theme_color_override("font_color", Color(0.42, 0.49, 0.39))
	soldier_panel.add_child(silhouette)
	var operator_tag = Label.new()
	operator_tag.text = "ОПЕРАТОР  /  001"
	operator_tag.position = Vector2(15, 158)
	operator_tag.size = Vector2(315, 30)
	operator_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	operator_tag.add_theme_font_size_override("font_size", 16)
	operator_tag.add_theme_color_override("font_color", ACCENT)
	soldier_panel.add_child(operator_tag)

	var content = _panel(Vector2(455, 135), Vector2(770, 470))
	add_child(content)
	var loadout_title = Label.new()
	loadout_title.text = "КОМПЛЕКТ БОЙЦА"
	loadout_title.position = Vector2(28, 20)
	loadout_title.size = Vector2(700, 42)
	loadout_title.add_theme_font_size_override("font_size", 27)
	loadout_title.add_theme_color_override("font_color", Color(0.9, 0.93, 0.86))
	content.add_child(loadout_title)

	_add_section(content, "01  /  ОСНОВНОЕ ОРУЖИЕ", 82)
	weapon_buttons = _add_choices(content, ["АВТОМАТ", "ДРОБОВИК", "МАЧЕТА"], 125, selected_weapon, "weapon")
	_add_section(content, "02  /  ПРИЦЕЛ", 225)
	sight_buttons = _add_choices(content, ["КОЛЛИМАТОР", "ГОЛОГРАФИЧЕСКИЙ", "БЕЗ ПРИЦЕЛА"], 268, selected_sight, "sight")
	_add_section(content, "03  /  ФОРМА", 368)
	uniform_buttons = _add_choices(content, ["ОЛИВА", "ПЕСОЧНЫЙ", "ТЁМНЫЙ"], 411, selected_uniform, "uniform")

	var nav = Label.new()
	nav.text = "БОЕЦ     ОРУЖИЕ     ПРИЦЕЛЫ     ЭКИПИРОВКА"
	nav.position = Vector2(470, 625)
	nav.size = Vector2(730, 28)
	nav.add_theme_font_size_override("font_size", 15)
	nav.add_theme_color_override("font_color", MUTED)
	add_child(nav)

	var play = Button.new()
	play.text = "В БОЙ  ➊"
	play.position = Vector2(890, 660)
	play.size = Vector2(335, 48)
	play.add_theme_font_size_override("font_size", 23)
	play.add_theme_color_override("font_color", Color(0.04, 0.06, 0.04))
	var style = StyleBoxFlat.new()
	style.bg_color = ACCENT
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	play.add_theme_stylebox_override("normal", style)
	play.pressed.connect(_start_game)
	add_child(play)

	var controls_setup = Button.new()
	controls_setup.text = "⚙ НАСТРОЙКА КНОПОК"
	controls_setup.position = Vector2(650, 660)
	controls_setup.size = Vector2(225, 48)
	controls_setup.add_theme_font_size_override("font_size", 16)
	controls_setup.pressed.connect(_open_control_editor)
	add_child(controls_setup)

	status_label = Label.new()
	status_label.position = Vector2(470, 665)
	status_label.size = Vector2(400, 35)
	status_label.add_theme_font_size_override("font_size", 14)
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
		button.position = Vector2(28 + i * 235, y)
		button.size = Vector2(220, 48)
		button.add_theme_font_size_override("font_size", 15)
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
	_save_loadout()
	if status_label:
		status_label.text = "ВЫБРАНО: " + _selection_name(category, index)

func _selection_name(category: String, index: int) -> String:
	var choices = {
		"weapon": ["АВТОМАТ", "ДРОБОВИК", "МАЧЕТА"],
		"sight": ["КОЛЛИМАТОР", "ГОЛОГРАФИЧЕСКИЙ", "БЕЗ ПРИЦЕЛА"],
		"uniform": ["ОЛИВА", "ПЕСОЧНЫЙ", "ТЁМНЫЙ"]
	}
	return choices[category][index]

func _save_loadout():
	var config = ConfigFile.new()
	config.set_value("loadout", "weapon", selected_weapon)
	config.set_value("loadout", "sight", selected_sight)
	config.set_value("loadout", "uniform", selected_uniform)
	config.save("user://loadout.cfg")

func _start_game():
	_save_loadout()
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _open_control_editor():
	var config = ConfigFile.new()
	config.set_value("layout", "open_editor_on_start", true)
	config.save("user://controls_layout.cfg")
	get_tree().change_scene_to_file("res://scenes/main.tscn")
