extends CharacterBody3D

const SPEED = 6.0
const JUMP_VELOCITY = 4.5
const LOOK_SENSITIVITY = 0.005
const GRENADE_FORCE = 12.0

var weapon
var mobile_direction = Vector2.ZERO
var mobile_jump = false
var camera_yaw = 0.0
var camera_pitch = -0.18
var first_person = false
var aiming = false
var weapon_index = 0
var weapon_names = ["АВТОМАТ", "ДРОБОВИК"]
var weapon_damage = [25, 55]
var weapon_rates = [0.3, 0.8]
var grenade_count = 3
var first_person_weapon

@onready var camera = $Camera3D

func _ready():
    weapon = Node3D.new()
    weapon.name = "Weapon"
    weapon.set_script(load("res://scripts/weapon.gd"))
    add_child(weapon)
    create_first_person_weapon()
    update_camera()
    update_weapon()

func create_first_person_weapon():
    first_person_weapon = Node3D.new()
    first_person_weapon.name = "FirstPersonWeapon"
    first_person_weapon.position = Vector3(0.30, -0.28, -0.62)
    camera.add_child(first_person_weapon)
    var body_mesh = MeshInstance3D.new()
    var body = BoxMesh.new()
    body.size = Vector3(0.12, 0.13, 0.48)
    body_mesh.mesh = body
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(0.07, 0.09, 0.07)
    body_mesh.material_override = mat
    first_person_weapon.add_child(body_mesh)
    var barrel_mesh = MeshInstance3D.new()
    var barrel = CylinderMesh.new()
    barrel.top_radius = 0.018
    barrel.bottom_radius = 0.018
    barrel.height = 0.34
    barrel_mesh.mesh = barrel
    barrel_mesh.rotation.x = PI / 2.0
    barrel_mesh.position.z = -0.38
    barrel_mesh.material_override = mat
    first_person_weapon.add_child(barrel_mesh)
    first_person_weapon.visible = first_person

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

    if direction.length() > 0.01:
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
    camera.fov = 48.0 if aiming else 75.0
    if first_person:
        camera.position = Vector3(0, 1.48, 0.05)
        camera.rotation = Vector3(camera_pitch, camera_yaw, 0)
    else:
        var distance = 3.2 if aiming else 6.0
        camera.position = Vector3(sin(camera_yaw) * distance, (2.0 if aiming else 3.0) + camera_pitch * 2.0, cos(camera_yaw) * distance)
        camera.look_at(global_position + Vector3(0, 1.1, 0))

func toggle_aim():
    aiming = not aiming
    update_camera()

func toggle_camera():
    first_person = not first_person
    aiming = false
    var visual = get_node_or_null("PlayerVisual")
    if visual:
        visual.visible = not first_person
    if first_person_weapon:
        first_person_weapon.visible = first_person
    update_camera()

func switch_weapon():
    weapon_index = (weapon_index + 1) % weapon_names.size()
    update_weapon()

func update_weapon():
    if weapon:
        weapon.damage = weapon_damage[weapon_index]
        weapon.fire_rate = weapon_rates[weapon_index]

func set_mobile_direction(direction):
    mobile_direction = direction

func mobile_shoot():
    weapon.shoot(camera)

func mobile_jump_pressed():
    mobile_jump = true

func throw_grenade():
    if grenade_count <= 0:
        return
    grenade_count -= 1
    var grenade = RigidBody3D.new()
    grenade.name = "Grenade"
    grenade.position = camera.global_position + (-camera.global_transform.basis.z * 0.8)
    var mesh_instance = MeshInstance3D.new()
    var mesh = SphereMesh.new()
    mesh.radius = 0.13
    mesh.height = 0.26
    mesh_instance.mesh = mesh
    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.18, 0.28, 0.12)
    mesh_instance.material_override = material
    grenade.add_child(mesh_instance)
    var collision = CollisionShape3D.new()
    var shape = SphereShape3D.new()
    shape.radius = 0.13
    collision.shape = shape
    grenade.add_child(collision)
    get_tree().current_scene.add_child(grenade)
    grenade.apply_central_impulse((-camera.global_transform.basis.z + Vector3.UP * 0.35).normalized() * GRENADE_FORCE)
    explode_grenade(grenade)

func explode_grenade(grenade):
    await get_tree().create_timer(2.0).timeout
    if not is_instance_valid(grenade):
        return
    var query = PhysicsShapeQueryParameters3D.new()
    var sphere = SphereShape3D.new()
    sphere.radius = 4.0
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, grenade.global_position)
    query.exclude = [grenade.get_rid(), get_rid()]
    var hits = get_world_3d().direct_space_state.intersect_shape(query, 32)
    for hit in hits:
        var target = hit.collider
        if target and target.has_method("take_damage"):
            target.take_damage(100)
    grenade.queue_free()
