extends CanvasLayer

signal move_input(direction: Vector2)
signal fire_pressed
signal jump_pressed
signal grenade_pressed
signal camera_pressed
signal weapon_pressed
signal aim_pressed

var joystick_center = Vector2.ZERO
var joystick_active = false
var joystick_touch = -1
var joystick_radius = 66.0
var joystick_base
var joystick_knob

func _ready():
    create_joystick()
    create_buttons()

func create_joystick():
    joystick_base = Panel.new()
    joystick_base.name = "ModernJoystickBase"
    joystick_base.anchor_left = 0.0
    joystick_base.anchor_top = 1.0
    joystick_base.anchor_right = 0.0
    joystick_base.anchor_bottom = 1.0
    joystick_base.offset_left = 28
    joystick_base.offset_top = -188
    joystick_base.offset_right = 178
    joystick_base.offset_bottom = -38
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
    joystick_center = Vector2(103, -113)

func make_button(label_text: String, width: float, height: float, right: float, bottom: float, color: Color):
    var button = Button.new()
    button.text = label_text
    button.size = Vector2(width, height)
    button.anchor_left = 1.0
    button.anchor_right = 1.0
    button.anchor_top = 1.0
    button.anchor_bottom = 1.0
    button.offset_left = -right - width
    button.offset_right = -right
    button.offset_top = -bottom - height
    button.offset_bottom = -bottom
    var style = StyleBoxFlat.new()
    style.bg_color = color
    style.corner_radius_top_left = 18
    style.corner_radius_top_right = 18
    style.corner_radius_bottom_left = 18
    style.corner_radius_bottom_right = 18
    style.border_width_left = 1
    style.border_width_top = 1
    style.border_width_right = 1
    style.border_width_bottom = 1
    style.border_color = Color(0.75, 0.9, 1.0, 0.65)
    button.add_theme_stylebox_override("normal", style)
    button.add_theme_stylebox_override("hover", style)
    button.add_theme_stylebox_override("pressed", style)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_font_size_override("font_size", 16)
    add_child(button)
    return button

func create_buttons():
    var fire_button = make_button("ОГОНЬ", 104, 72, 26, 34, Color(0.65, 0.12, 0.12, 0.9))
    fire_button.pressed.connect(func(): fire_pressed.emit())

    var jump_button = make_button("ПРЫЖОК", 92, 58, 145, 38, Color(0.12, 0.35, 0.62, 0.9))
    jump_button.pressed.connect(func(): jump_pressed.emit())

    var grenade_button = make_button("ГРАНАТА", 104, 58, 26, 122, Color(0.30, 0.42, 0.12, 0.95))
    grenade_button.pressed.connect(func(): grenade_pressed.emit())

    var weapon_button = make_button("ОРУЖИЕ", 104, 52, 145, 112, Color(0.12, 0.32, 0.42, 0.95))
    weapon_button.pressed.connect(func(): weapon_pressed.emit())

    var camera_button = make_button("1P / 3P", 112, 48, 26, 210, Color(0.25, 0.25, 0.42, 0.95))
    camera_button.pressed.connect(func(): camera_pressed.emit())

    var aim_button = make_button("ПРИЦЕЛ", 104, 52, 145, 180, Color(0.12, 0.42, 0.38, 0.95))
    aim_button.pressed.connect(func(): aim_pressed.emit())

func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < get_viewport().size.x * 0.48 and event.position.y > get_viewport().size.y * 0.55:
            if not joystick_active:
                joystick_active = true
                joystick_touch = event.index
                update_joystick(event.position)
        elif not event.pressed and event.index == joystick_touch:
            joystick_active = false
            joystick_touch = -1
            joystick_knob.position = Vector2(43, 43)
            move_input.emit(Vector2.ZERO)
    elif event is InputEventScreenDrag and event.index == joystick_touch:
        update_joystick(event.position)

func update_joystick(screen_position):
    var center_on_screen = Vector2(103, get_viewport().size.y - 113)
    var direction = (screen_position - center_on_screen).limit_length(joystick_radius)
    joystick_knob.position = Vector2(43, 43) + direction
    move_input.emit(direction / joystick_radius)
