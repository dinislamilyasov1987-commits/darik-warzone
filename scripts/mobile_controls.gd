extends CanvasLayer

# Keep mobile controls above the 3D world and HUD.

signal move_input(direction: Vector2)
signal fire_pressed
signal fire_released
signal jump_pressed
signal grenade_pressed
signal camera_pressed
signal overview_pressed
signal overview_released
signal weapon_pressed
signal aim_pressed
signal slide_pressed
signal crouch_pressed
signal quit_match_pressed
signal reload_pressed
signal look_input(delta: Vector2)
signal aim_assist_changed(enabled: bool)
signal voice_pressed
signal voice_released

var joystick_center = Vector2.ZERO
var joystick_active = false
var joystick_touch = -1
var joystick_radius = 42.0
var joystick_base
var joystick_knob
var look_touch = -1
var look_pad: Panel
var layout_items: Dictionary = {}
var layout_defaults: Dictionary = {}
var layout_edit_mode = false
var dragged_item: Control = null
var dragged_touch = -1
var layout_panel: Panel
var layout_button: Button
var settings_button: Button
var settings_panel: Panel
var look_sensitivity := 1.0
var button_scale := 1.0
var controls_opacity := 0.92
var left_handed := false
var haptics_enabled := true
var aim_assist_enabled := true

func _ready():
    layer = 100
    visible = true
    show()
    create_joystick()
    create_look_pad()
    create_buttons()
    create_layout_menu()
    _load_settings()
    create_settings_menu()
    _load_layout()
    _apply_control_appearance()
    var startup_config = ConfigFile.new()
    if startup_config.load("user://controls_layout.cfg") == OK and bool(startup_config.get_value("layout", "open_editor_on_start", false)):
        startup_config.set_value("layout", "open_editor_on_start", false)
        startup_config.save("user://controls_layout.cfg")
        _toggle_layout_editor()

func create_joystick():
    joystick_base = Panel.new()
    joystick_base.name = "ModernJoystickBase"
    joystick_base.position = Vector2(28, get_viewport().size.y - 188)
    joystick_base.size = Vector2(150, 150)
    var base_style = StyleBoxFlat.new()
    base_style.bg_color = Color(0.06, 0.10, 0.15, 0.62)
    base_style.corner_radius_top_left = 75
    base_style.corner_radius_top_right = 75
    base_style.corner_radius_bottom_left = 75
    base_style.corner_radius_bottom_right = 75
    base_style.border_width_left = 2
    base_style.border_width_top = 2
    base_style.border_width_right = 2
    base_style.border_width_bottom = 2
    base_style.border_color = Color(0.25, 0.75, 1.0, 0.75)
    joystick_base.add_theme_stylebox_override("panel", base_style)
    joystick_base.z_index = 10
    joystick_base.visible = true
    add_child(joystick_base)

    joystick_knob = Panel.new()
    joystick_knob.name = "JoystickKnob"
    joystick_knob.position = Vector2(43, 43)
    joystick_knob.size = Vector2(64, 64)
    var knob_style = StyleBoxFlat.new()
    knob_style.bg_color = Color(0.15, 0.65, 1.0, 0.92)
    knob_style.corner_radius_top_left = 32
    knob_style.corner_radius_top_right = 32
    knob_style.corner_radius_bottom_left = 32
    knob_style.corner_radius_bottom_right = 32
    knob_style.border_width_left = 2
    knob_style.border_width_top = 2
    knob_style.border_width_right = 2
    knob_style.border_width_bottom = 2
    knob_style.border_color = Color(0.75, 0.93, 1.0, 0.95)
    joystick_knob.add_theme_stylebox_override("panel", knob_style)
    joystick_base.add_child(joystick_knob)
    joystick_center = joystick_base.position + joystick_base.size * 0.5
    _register_layout_item("joystick", joystick_base, Vector2(28, get_viewport().size.y - 188))

func create_look_pad():
    look_pad = Panel.new()
    look_pad.name = "RightTurnPad"
    var screen_size = get_viewport().get_visible_rect().size
    look_pad.position = Vector2(maxf(250.0, screen_size.x - 390.0), maxf(70.0, screen_size.y * 0.22))
    look_pad.size = Vector2(350, 330)
    var style = StyleBoxFlat.new()
    style.bg_color = Color(0.04, 0.18, 0.25, 0.16)
    style.corner_radius_top_left = 60
    style.corner_radius_top_right = 60
    style.corner_radius_bottom_left = 60
    style.corner_radius_bottom_right = 60
    style.border_width_left = 2
    style.border_width_top = 2
    style.border_width_right = 2
    style.border_width_bottom = 2
    style.border_color = Color(0.25, 0.85, 1.0, 0.32)
    look_pad.add_theme_stylebox_override("panel", style)
    var label = Label.new()
    label.text = "ПОВОРОТ КАМЕРЫ"
    label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.add_theme_color_override("font_color", Color(0.8, 0.92, 1.0, 0.42))
    label.add_theme_font_size_override("font_size", 20)
    look_pad.add_child(label)
    look_pad.z_index = 90
    look_pad.visible = true
    add_child(look_pad)
    _register_layout_item("look", look_pad, look_pad.position)

func make_button(label_text: String, width: float, height: float, right: float, bottom: float, color: Color):
    var button = Button.new()
    button.name = "Mobile_" + label_text.replace(" ", "_").replace("/", "_")
    button.text = label_text
    button.size = Vector2(width, height)
    var viewport_size = get_viewport().get_visible_rect().size
    button.position = Vector2(maxf(8.0, viewport_size.x - right - width), maxf(8.0, viewport_size.y - bottom - height))
    button.custom_minimum_size = Vector2(width, height)
    button.add_theme_font_size_override("font_size", 17)
    button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color.WHITE)
    button.add_theme_color_override("font_outline_color", Color(0.015, 0.025, 0.035, 0.95))
    button.add_theme_constant_override("outline_size", 1)
    var normal_style := StyleBoxFlat.new()
    normal_style.bg_color = color
    normal_style.set_corner_radius_all(16)
    normal_style.set_border_width_all(2)
    normal_style.border_color = Color(0.78, 0.88, 0.94, 0.82)
    normal_style.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
    normal_style.shadow_size = 5
    normal_style.content_margin_left = 7
    normal_style.content_margin_right = 7
    normal_style.content_margin_top = 5
    normal_style.content_margin_bottom = 5
    var hover_style := normal_style.duplicate() as StyleBoxFlat
    hover_style.bg_color = color.lightened(0.12)
    hover_style.border_color = Color(0.88, 0.96, 1.0, 1.0)
    var pressed_style := normal_style.duplicate() as StyleBoxFlat
    pressed_style.bg_color = color.darkened(0.22)
    pressed_style.shadow_size = 1
    pressed_style.border_color = Color(0.55, 0.78, 0.88, 1.0)
    button.add_theme_stylebox_override("normal", normal_style)
    button.add_theme_stylebox_override("hover", hover_style)
    button.add_theme_stylebox_override("pressed", pressed_style)
    button.add_theme_stylebox_override("focus", normal_style)
    button.focus_mode = Control.FOCUS_NONE
    button.mouse_filter = Control.MOUSE_FILTER_STOP
    button.visible = true
    button.modulate = Color.WHITE
    add_child(button)
    button.z_index = 100
    button.show()
    move_child(button, get_child_count() - 1)
    _register_layout_item(label_text, button, button.position)
    return button

func create_buttons():
    var fire_button = make_button("●  ОГОНЬ", 112, 78, 26, 34, Color(0.65, 0.12, 0.12, 0.9))
    fire_button.button_down.connect(func(): if not layout_edit_mode: _vibrate_feedback(); fire_pressed.emit())
    fire_button.button_up.connect(func(): if not layout_edit_mode: fire_released.emit())

    var jump_button = make_button("↑  ПРЫЖОК", 104, 62, 145, 38, Color(0.12, 0.35, 0.62, 0.9))
    jump_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); jump_pressed.emit())

    var grenade_button = make_button("◉  ГРАНАТА", 112, 60, 26, 122, Color(0.30, 0.42, 0.12, 0.95))
    grenade_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); grenade_pressed.emit())

    var weapon_button = make_button("⇄  ОРУЖИЕ", 112, 56, 145, 112, Color(0.12, 0.32, 0.42, 0.95))
    weapon_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); weapon_pressed.emit())

    var camera_button = make_button("◉  КАМЕРА", 112, 52, 26, 210, Color(0.25, 0.25, 0.42, 0.95))
    camera_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); camera_pressed.emit())

    var overview_button = make_button("◎  ОБЗОР", 112, 54, 265, 190, Color(0.20, 0.34, 0.48, 0.94))
    overview_button.button_down.connect(func(): if not layout_edit_mode: _vibrate_feedback(); overview_pressed.emit())
    overview_button.button_up.connect(func(): if not layout_edit_mode: overview_released.emit())

    var aim_button = make_button("⊕  ПРИЦЕЛ", 128, 66, 145, 180, Color(0.08, 0.22, 0.27, 0.16))
    aim_button.add_theme_font_size_override("font_size", 19)
    aim_button.add_theme_color_override("font_color", Color(0.82, 0.97, 1.0, 0.96))
    aim_button.add_theme_color_override("font_hover_color", Color.WHITE)
    aim_button.add_theme_color_override("font_pressed_color", Color(0.72, 0.94, 1.0, 1.0))
    var aim_normal := StyleBoxFlat.new()
    aim_normal.bg_color = Color(0.04, 0.16, 0.20, 0.12)
    aim_normal.set_corner_radius_all(28)
    aim_normal.set_border_width_all(2)
    aim_normal.border_color = Color(0.56, 0.88, 0.94, 0.72)
    aim_normal.shadow_color = Color(0.10, 0.72, 0.82, 0.18)
    aim_normal.shadow_size = 8
    aim_normal.content_margin_left = 10
    aim_normal.content_margin_right = 10
    aim_normal.content_margin_top = 6
    aim_normal.content_margin_bottom = 6
    var aim_hover := aim_normal.duplicate() as StyleBoxFlat
    aim_hover.bg_color = Color(0.12, 0.38, 0.44, 0.28)
    aim_hover.border_color = Color(0.72, 0.96, 1.0, 0.95)
    var aim_pressed_style := aim_normal.duplicate() as StyleBoxFlat
    aim_pressed_style.bg_color = Color(0.18, 0.52, 0.58, 0.38)
    aim_pressed_style.border_color = Color(0.84, 0.98, 1.0, 1.0)
    aim_pressed_style.shadow_size = 2
    aim_button.add_theme_stylebox_override("normal", aim_normal)
    aim_button.add_theme_stylebox_override("hover", aim_hover)
    aim_button.add_theme_stylebox_override("pressed", aim_pressed_style)
    aim_button.add_theme_stylebox_override("focus", aim_normal)
    aim_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); aim_pressed.emit())

    var slide_button = make_button("↘  ПОДКАТ", 112, 56, 145, 250, Color(0.12, 0.48, 0.52, 0.95))
    slide_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); slide_pressed.emit())

    var crouch_button = make_button("↓  ПРИСЕСТЬ", 112, 54, 265, 112, Color(0.10, 0.28, 0.34, 0.82))
    crouch_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); crouch_pressed.emit())

    var leave_button = make_button("×  ВЫХОД", 112, 48, 26, 350, Color(0.38, 0.12, 0.14, 0.88))
    leave_button.add_theme_font_size_override("font_size", 13)
    leave_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); quit_match_pressed.emit())

    var reload_button = make_button("↻  ПЕРЕЗАРЯДКА", 132, 50, 26, 282, Color(0.38, 0.32, 0.12, 0.95))
    reload_button.add_theme_font_size_override("font_size", 13)
    reload_button.pressed.connect(func(): if not layout_edit_mode: _vibrate_feedback(); reload_pressed.emit())

    var voice_button = make_button("🎙  ГОВОРИТЬ", 132, 54, 265, 350, Color(0.12, 0.36, 0.30, 0.94))
    voice_button.add_theme_font_size_override("font_size", 14)
    voice_button.button_down.connect(func(): if not layout_edit_mode: voice_pressed.emit())
    voice_button.button_up.connect(func(): if not layout_edit_mode: voice_released.emit())

    _create_voice_status_ui()


func _create_voice_status_ui() -> void:
    var viewport_size: Vector2 = get_viewport().get_visible_rect().size
    var status_label := Label.new()
    status_label.name = "VoiceChatStatus"
    status_label.position = Vector2(maxf(12.0, viewport_size.x - 300.0), 18.0)
    status_label.size = Vector2(280.0, 28.0)
    status_label.text = "ГОЛОС: МИКРОФОН ВЫКЛЮЧЕН"
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(0.82, 0.91, 0.86))
    status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(status_label)
    status_label.z_index = 205

    var level_bar := ProgressBar.new()
    level_bar.name = "VoiceMicLevel"
    level_bar.position = Vector2(maxf(12.0, viewport_size.x - 210.0), 48.0)
    level_bar.size = Vector2(190.0, 8.0)
    level_bar.min_value = 0.0
    level_bar.max_value = 1.0
    level_bar.value = 0.0
    level_bar.show_percentage = false
    level_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(level_bar)
    level_bar.z_index = 205

func set_voice_status(message: String) -> void:
    var status_label := get_node_or_null("VoiceChatStatus") as Label
    if is_instance_valid(status_label):
        status_label.text = message

func set_voice_level(level: float) -> void:
    var level_bar := get_node_or_null("VoiceMicLevel") as ProgressBar
    if is_instance_valid(level_bar):
        level_bar.value = clampf(level, 0.0, 1.0)

func _register_layout_item(key: String, control: Control, default_position: Vector2):
    layout_items[key] = control
    layout_defaults[key] = default_position

func create_layout_menu():
    layout_button = Button.new()
    layout_button.text = "⚙ РАСКЛАДКА"
    layout_button.position = Vector2(18, 18)
    layout_button.size = Vector2(150, 44)
    layout_button.add_theme_font_size_override("font_size", 14)
    add_child(layout_button)
    layout_button.pressed.connect(_toggle_layout_editor)
    layout_button.z_index = 210

    layout_panel = Panel.new()
    layout_panel.position = Vector2(180, 18)
    layout_panel.size = Vector2(470, 58)
    layout_panel.visible = false
    layout_panel.z_index = 210
    var panel_style = StyleBoxFlat.new()
    panel_style.bg_color = Color(0.035, 0.055, 0.065, 0.94)
    panel_style.border_color = Color(0.35, 0.68, 0.78, 0.9)
    panel_style.set_border_width_all(2)
    layout_panel.add_theme_stylebox_override("panel", panel_style)
    add_child(layout_panel)

    var hint = Label.new()
    hint.text = "ПЕРЕТАЩИ КНОПКИ ПАЛЬЦЕМ"
    hint.position = Vector2(12, 16)
    hint.size = Vector2(230, 28)
    hint.add_theme_font_size_override("font_size", 14)
    hint.add_theme_color_override("font_color", Color(0.85, 0.93, 0.96))
    layout_panel.add_child(hint)

    var save_button = Button.new()
    save_button.text = "СОХРАНИТЬ"
    save_button.position = Vector2(245, 8)
    save_button.size = Vector2(105, 42)
    layout_panel.add_child(save_button)
    save_button.pressed.connect(_save_layout)

    var reset_button = Button.new()
    reset_button.text = "СБРОС"
    reset_button.position = Vector2(355, 8)
    reset_button.size = Vector2(75, 42)
    layout_panel.add_child(reset_button)
    reset_button.pressed.connect(_reset_layout)

func create_settings_menu():
    settings_button = Button.new()
    settings_button.text = "⚙ УПРАВЛЕНИЕ"
    settings_button.position = Vector2(18, 68)
    settings_button.size = Vector2(170, 44)
    settings_button.z_index = 220
    settings_button.add_theme_font_size_override("font_size", 14)
    add_child(settings_button)

    settings_panel = Panel.new()
    settings_panel.name = "ControlsSettingsPanel"
    settings_panel.position = Vector2(18, 120)
    settings_panel.size = Vector2(350, 396)
    settings_panel.visible = false
    settings_panel.z_index = 220
    var panel_style = StyleBoxFlat.new()
    panel_style.bg_color = Color(0.025, 0.045, 0.055, 0.97)
    panel_style.border_color = Color(0.25, 0.75, 0.9, 0.9)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(12)
    settings_panel.add_theme_stylebox_override("panel", panel_style)
    add_child(settings_panel)
    settings_button.pressed.connect(func(): settings_panel.visible = not settings_panel.visible)

    var title = Label.new()
    title.text = "НАСТРОЙКИ УПРАВЛЕНИЯ"
    title.position = Vector2(14, 10)
    title.size = Vector2(320, 28)
    title.add_theme_font_size_override("font_size", 17)
    title.add_theme_color_override("font_color", Color(0.55, 0.88, 1.0))
    settings_panel.add_child(title)

    _add_settings_slider("ЧУВСТВИТЕЛЬНОСТЬ КАМЕРЫ", 48, 0.5, 2.0, 0.1, look_sensitivity, "sensitivity")
    _add_settings_slider("РАЗМЕР КНОПОК", 104, 0.75, 1.3, 0.05, button_scale, "size")
    _add_settings_slider("ПРОЗРАЧНОСТЬ КНОПОК", 160, 0.35, 1.0, 0.05, controls_opacity, "opacity")

    var handed_button = Button.new()
    handed_button.text = "ЛЕВАЯ РАСКЛАДКА: ВЫКЛ"
    handed_button.position = Vector2(14, 218)
    handed_button.size = Vector2(230, 48)
    handed_button.add_theme_font_size_override("font_size", 14)
    settings_panel.add_child(handed_button)
    handed_button.pressed.connect(_toggle_handedness)
    _update_handed_button(handed_button)

    var haptics_button = Button.new()
    haptics_button.text = "ВИБРАЦИЯ: ВКЛ" if haptics_enabled else "ВИБРАЦИЯ: ВЫКЛ"
    haptics_button.position = Vector2(14, 270)
    haptics_button.size = Vector2(230, 46)
    haptics_button.add_theme_font_size_override("font_size", 14)
    settings_panel.add_child(haptics_button)
    haptics_button.pressed.connect(_toggle_haptics.bind(haptics_button))

    var assist_button = Button.new()
    assist_button.text = "ПОМОЩЬ ПРИЦЕЛА: ВКЛ" if aim_assist_enabled else "ПОМОЩЬ ПРИЦЕЛА: ВЫКЛ"
    assist_button.position = Vector2(14, 322)
    assist_button.size = Vector2(260, 46)
    assist_button.add_theme_font_size_override("font_size", 14)
    settings_panel.add_child(assist_button)
    assist_button.pressed.connect(_toggle_aim_assist.bind(assist_button))

func _add_settings_slider(caption: String, y: float, min_value: float, max_value: float, step_value: float, current: float, setting: String):
    var label = Label.new()
    label.text = caption
    label.position = Vector2(14, y)
    label.size = Vector2(310, 20)
    label.add_theme_font_size_override("font_size", 13)
    label.add_theme_color_override("font_color", Color(0.82, 0.9, 0.94))
    settings_panel.add_child(label)
    var slider = HSlider.new()
    slider.position = Vector2(14, y + 22)
    slider.size = Vector2(310, 22)
    slider.min_value = min_value
    slider.max_value = max_value
    slider.step = step_value
    slider.value = current
    settings_panel.add_child(slider)
    match setting:
        "sensitivity":
            slider.value_changed.connect(_on_sensitivity_changed)
        "size":
            slider.value_changed.connect(_on_size_changed)
        "opacity":
            slider.value_changed.connect(_on_opacity_changed)

func _load_settings():
    var config = ConfigFile.new()
    if config.load("user://controls_layout.cfg") == OK:
        look_sensitivity = clampf(float(config.get_value("controls", "sensitivity", 1.0)), 0.5, 2.0)
        button_scale = clampf(float(config.get_value("controls", "button_scale", 1.0)), 0.75, 1.3)
        controls_opacity = clampf(float(config.get_value("controls", "opacity", 0.92)), 0.35, 1.0)
        left_handed = bool(config.get_value("controls", "left_handed", false))
        haptics_enabled = bool(config.get_value("controls", "haptics", true))
        aim_assist_enabled = bool(config.get_value("controls", "aim_assist", true))

func _save_settings() -> void:
    var config: ConfigFile = ConfigFile.new()
    config.load("user://controls_layout.cfg")
    config.set_value("controls", "sensitivity", float(look_sensitivity))
    config.set_value("controls", "button_scale", float(button_scale))
    config.set_value("controls", "opacity", float(controls_opacity))
    config.set_value("controls", "left_handed", bool(left_handed))
    config.set_value("controls", "haptics", bool(haptics_enabled))
    config.set_value("controls", "aim_assist", bool(aim_assist_enabled))
    var save_error: Error = config.save("user://controls_layout.cfg")
    if save_error != OK:
        push_warning("Не удалось сохранить настройки управления: " + str(save_error))

func _apply_control_appearance():
    for key in layout_items:
        var control: Control = layout_items[key]
        control.modulate = Color(1.0, 1.0, 1.0, controls_opacity)
        if control is Button:
            control.scale = Vector2(button_scale, button_scale)
            control.pivot_offset = control.size * 0.5

func _vibrate_feedback():
    if not haptics_enabled:
        return
    if OS.has_feature("android") or OS.has_feature("ios"):
        Input.vibrate_handheld(24)

func _toggle_aim_assist(button: Button):
    aim_assist_enabled = not aim_assist_enabled
    button.text = "ПОМОЩЬ ПРИЦЕЛА: ВКЛ" if aim_assist_enabled else "ПОМОЩЬ ПРИЦЕЛА: ВЫКЛ"
    aim_assist_changed.emit(aim_assist_enabled)
    _save_settings()

func _toggle_haptics(button: Button):
    haptics_enabled = not haptics_enabled
    button.text = "ВИБРАЦИЯ: ВКЛ" if haptics_enabled else "ВИБРАЦИЯ: ВЫКЛ"
    if haptics_enabled:
        _vibrate_feedback()
    _save_settings()

func _on_sensitivity_changed(value: float):
    look_sensitivity = value
    _save_settings()

func _on_size_changed(value: float):
    button_scale = value
    _apply_control_appearance()
    _save_settings()

func _on_opacity_changed(value: float):
    controls_opacity = value
    _apply_control_appearance()
    _save_settings()

func _update_handed_button(button: Button):
    button.text = "ЛЕВАЯ РАСКЛАДКА: ВКЛ" if left_handed else "ЛЕВАЯ РАСКЛАДКА: ВЫКЛ"

func _toggle_handedness():
    left_handed = not left_handed
    var viewport_size = get_viewport().get_visible_rect().size
    for key in layout_items:
        var control: Control = layout_items[key]
        control.position.x = viewport_size.x - control.position.x - control.size.x
    _update_joystick_center()
    for child in settings_panel.get_children():
        if child is Button and child.text.begins_with("ЛЕВАЯ РАСКЛАДКА"):
            _update_handed_button(child)
    _save_layout()
    _save_settings()

func _toggle_layout_editor():
    layout_edit_mode = not layout_edit_mode
    layout_panel.visible = layout_edit_mode
    layout_button.text = "ГОТОВО" if layout_edit_mode else "⚙ РАСКЛАДКА"
    if not layout_edit_mode:
        dragged_item = null
        dragged_touch = -1
    for control in layout_items.values():
        control.modulate = Color(1.0, 0.88, 0.55, 1.0) if layout_edit_mode else Color.WHITE

func _save_layout():
    var config = ConfigFile.new()
    config.load("user://controls_layout.cfg")
    var viewport_size = get_viewport().get_visible_rect().size
    for key in layout_items:
        var control: Control = layout_items[key]
        var save_position = control.position
        if left_handed:
            save_position.x = viewport_size.x - control.position.x - control.size.x
        config.set_value("layout", key, Vector2(save_position.x / viewport_size.x, save_position.y / viewport_size.y))
    config.set_value("controls", "sensitivity", look_sensitivity)
    config.set_value("controls", "button_scale", button_scale)
    config.set_value("controls", "opacity", controls_opacity)
    config.set_value("controls", "left_handed", left_handed)
    config.save("user://controls_layout.cfg")
    layout_edit_mode = false
    layout_panel.visible = false
    layout_button.text = "⚙ РАСКЛАДКА"
    for control in layout_items.values():
        control.modulate = Color.WHITE

func _load_layout():
    var config = ConfigFile.new()
    if config.load("user://controls_layout.cfg") != OK:
        return
    var viewport_size = get_viewport().get_visible_rect().size
    for key in layout_items:
        if config.has_section_key("layout", key):
            var normalized: Vector2 = config.get_value("layout", key)
            var control: Control = layout_items[key]
            control.position = Vector2(normalized.x * viewport_size.x, normalized.y * viewport_size.y)
            if left_handed:
                control.position.x = viewport_size.x - control.position.x - control.size.x
    _update_joystick_center()

func _reset_layout():
    var viewport_size = get_viewport().get_visible_rect().size
    for key in layout_items:
        var control: Control = layout_items[key]
        control.position = layout_defaults[key]
        if left_handed:
            control.position.x = viewport_size.x - control.position.x - control.size.x
    _update_joystick_center()
    _save_layout()

func _update_joystick_center():
    if is_instance_valid(joystick_base):
        joystick_center = joystick_base.position + joystick_base.size * 0.5

func _input(event):
    if layout_edit_mode:
        if event is InputEventScreenTouch:
            if event.pressed:
                if dragged_touch == -1:
                    for key in layout_items:
                        var control: Control = layout_items[key]
                        if control.get_global_rect().has_point(event.position):
                            dragged_item = control
                            dragged_touch = event.index
                            break
            elif event.index == dragged_touch:
                dragged_item = null
                dragged_touch = -1
        elif event is InputEventScreenDrag and event.index == dragged_touch and is_instance_valid(dragged_item):
            var viewport_size = get_viewport().get_visible_rect().size
            var next_pos = event.position - dragged_item.size * 0.5
            next_pos.x = clampf(next_pos.x, 0.0, viewport_size.x - dragged_item.size.x)
            next_pos.y = clampf(next_pos.y, 0.0, viewport_size.y - dragged_item.size.y)
            dragged_item.position = next_pos
            _update_joystick_center()
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            if joystick_base.get_global_rect().has_point(event.position) and not joystick_active:
                joystick_active = true
                joystick_touch = event.index
                update_joystick(event.position)
            elif look_pad.get_global_rect().has_point(event.position) and look_touch == -1:
                look_touch = event.index
        else:
            if event.index == joystick_touch:
                joystick_active = false
                joystick_touch = -1
                joystick_knob.position = Vector2(43, 43)
                move_input.emit(Vector2.ZERO)
            if event.index == look_touch:
                look_touch = -1
    elif event is InputEventScreenDrag:
        if event.index == joystick_touch:
            update_joystick(event.position)
        elif event.index == look_touch:
            look_input.emit(event.relative * look_sensitivity)

func update_joystick(screen_position):
    var center_on_screen = joystick_base.position + joystick_base.size * 0.5
    var direction = (screen_position - center_on_screen).limit_length(joystick_radius)
    joystick_knob.position = Vector2(43, 43) + direction
    move_input.emit(direction / joystick_radius)
