
extends CharacterBody3D

const SPEED = 6.0
const JUMP_VELOCITY = 4.5
const LOOK_SENSITIVITY = 0.005

var weapon
var mobile_direction = Vector2.ZERO
var mobile_jump = false
var camera_yaw = 0.0
var camera_pitch = -0.25

@onready var camera = $Camera3D

func _ready():
    weapon = Node3D.new()
    weapon.name = "Weapon"
    weapon.set_script(load("res://scripts/weapon.gd"))
    add_child(weapon)
    update_camera()

func _physics_process(delta):
    if not is_on_floor():
        velocity.y -= 9.8 * delta

    var input_dir = Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )

    if mobile_direction.length() > 0.1:
        input_dir = mobile_direction

    var direction = Vector3(input_dir.x, 0, input_dir.y).normalized()
    direction = direction.rotated(Vector3.UP, camera_yaw)

    if direction:
        velocity.x = direction.x * SPEED
        velocity.z = direction.z * SPEED
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED)
        velocity.z = move_toward(velocity.z, 0, SPEED)

    if (Input.is_action_just_pressed("ui_accept") or mobile_jump) and is_on_floor():
        velocity.y = JUMP_VELOCITY

    mobile_jump = false
    move_and_slide()

func _input(event):
    if event is InputEventScreenDrag:
        if event.position.x > get_viewport().size.x * 0.5:
            camera_yaw -= event.relative.x * LOOK_SENSITIVITY
            camera_pitch -= event.relative.y * LOOK_SENSITIVITY
            camera_pitch = clamp(camera_pitch, -0.8, 0.4)
            update_camera()

func update_camera():
    camera.position = Vector3(
        sin(camera_yaw) * 6,
        3 + camera_pitch * 3,
        cos(camera_yaw) * 6
    )
    camera.look_at(global_position + Vector3(0, 1, 0))

func set_mobile_direction(direction):
    mobile_direction = direction

func mobile_shoot():
    weapon.shoot(camera)

func mobile_jump_pressed():
    mobile_jump = true
