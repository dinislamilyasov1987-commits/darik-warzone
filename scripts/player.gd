
extends CharacterBody3D

const SPEED = 6.0
const JUMP_VELOCITY = 4.5

var weapon
@onready var camera = $Camera3D

func _ready():
    weapon = Node3D.new()
    weapon.name = "Weapon"
    weapon.set_script(load("res://scripts/weapon.gd"))
    add_child(weapon)

func _physics_process(delta):
    if not is_on_floor():
        velocity.y -= 9.8 * delta

    var input_dir = Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )

    var direction = Vector3(input_dir.x, 0, input_dir.y).normalized()

    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED)
        velocity.z = move_toward(velocity.z, 0, SPEED)

    if Input.is_action_just_pressed("ui_accept") and is_on_floor():
        velocity.y = JUMP_VELOCITY

    move_and_slide()

func _input(event):
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            weapon.shoot(camera)

    if event is InputEventScreenTouch and event.pressed:
        weapon.shoot(camera)
