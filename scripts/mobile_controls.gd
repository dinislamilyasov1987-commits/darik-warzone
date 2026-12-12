
extends CanvasLayer

signal move_input(direction: Vector2)
signal fire_pressed
signal jump_pressed

var joystick_center = Vector2.ZERO
var joystick_active = false
var joystick_touch = -1
var joystick_radius = 75.0

var joystick_base
var joystick_knob
var fire_button
var jump_button

func _ready():
    create_joystick()
    create_buttons()

func create_joystick():
    joystick_base = ColorRect.new()
    joystick_base.size = Vector2(150, 150)
    joystick_base.position = Vector2(35, 0)
    joystick_base.color = Color(0.1, 0.1, 0.1, 0.5)
    add_child(joystick_base)

    joystick_knob = ColorRect.new()
    joystick_knob.size = Vector2(65, 65)
    joystick_knob.color = Color(0.2, 0.5, 1.0, 0.8)
    joystick_base.add_child(joystick_knob)

    joystick_center = joystick_base.position + joystick_base.size / 2
    joystick_knob.position = Vector2(42, 42)

func create_buttons():
    fire_button = Button.new()
    fire_button.text = "FIRE"
    fire_button.size = Vector2(110, 75)
    fire_button.position = Vector2(0, 0)
    fire_button.anchor_left = 1.0
    fire_button.anchor_right = 1.0
    fire_button.offset_left = -140
    fire_button.offset_right = -30
    fire_button.anchor_top = 1.0
    fire_button.anchor_bottom = 1.0
    fire_button.offset_top = -120
    fire_button.offset_bottom = -45
    fire_button.pressed.connect(func(): fire_pressed.emit())
    add_child(fire_button)

    jump_button = Button.new()
    jump_button.text = "JUMP"
    jump_button.size = Vector2(90, 60)
    jump_button.anchor_left = 1.0
    jump_button.anchor_right = 1.0
    jump_button.anchor_top = 1.0
    jump_button.anchor_bottom = 1.0
    jump_button.offset_left = -250
    jump_button.offset_right = -160
    jump_button.offset_top = -100
    jump_button.offset_bottom = -40
    jump_button.pressed.connect(func(): jump_pressed.emit())
    add_child(jump_button)

func _input(event):
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < get_viewport().size.x * 0.5:
            if not joystick_active:
                joystick_active = true
                joystick_touch = event.index
                update_joystick(event.position)
        elif not event.pressed and event.index == joystick_touch:
            joystick_active = false
            joystick_touch = -1
            joystick_knob.position = Vector2(42, 42)
            move_input.emit(Vector2.ZERO)

    elif event is InputEventScreenDrag and event.index == joystick_touch:
        update_joystick(event.position)

func update_joystick(position):
    var direction = position - joystick_center
    direction = direction.limit_length(joystick_radius)
    joystick_knob.position = Vector2(42, 42) + direction
    move_input.emit(direction / joystick_radius)
