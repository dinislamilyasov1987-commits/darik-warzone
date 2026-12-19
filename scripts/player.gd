extends CharacterBody3D

const SPEED = 6.0
const JUMP_VELOCITY = 4.5
const LOOK_SENSITIVITY = 0.005
const GRENADE_FORCE = 12.0
const SLIDE_SPEED = 12.0
const SLIDE_DURATION = 0.75

var weapon
var mobile_direction = Vector2.ZERO
var mobile_jump = false
var slide_requested = false
var sliding = false
var crouched = false
var slide_time = 0.0
var slide_direction = Vector3.ZERO
var camera_yaw = 0.0
var camera_pitch = -0.18
var first_person = false
var aiming = false
var overview_active: bool = false
var base_camera_fov: float = 75.0
var aim_assist_enabled := true
var weapon_index = 0
var selected_sight = 0
var selected_uniform = 0
var selected_helmet := 0
var selected_pack := 0
var selected_gloves := 0
var selected_vest := 0
var selected_camo := 0
var weapon_names = ["АВТОМАТ", "ДРОБОВИК", "ПИСТОЛЕТ", "МАЧЕТЕ"]
var weapon_damage = [25, 55, 22, 45]
var weapon_rates = [0.18, 0.8, 0.28, 0.55]
var grenade_count = 3
var health = 100
var team = "blue"
var player_name := "Игрок"
var is_alive = true
var spawn_position = Vector3(-18, 1, 0)
var first_person_weapon
var first_person_melee
var first_person_pistol: Node3D
var pistol_magazine: MeshInstance3D
var pistol_slide: MeshInstance3D
var weapon_body_mesh
var weapon_barrel_mesh
var step_timer = 0.0
var gait_phase = 0.0
var body_animation_time: float = 0.0
var weapon_bob_phase = 0.0
var weapon_recoil = 0.0
var weapon_recoil_side := 0.0
var weapon_recoil_roll := 0.0
var ammo_by_weapon = [30, 8, 15, 0]
var max_ammo_by_weapon = [30, 8, 15, 0]
var reloading = false
var firing_pose_timer: float = 0.0
var weapon_switch_tween: Tween
var fire_held = false
var fire_cooldown = 0.0
var reload_magazine: MeshInstance3D
var first_person_sight: Node3D
var collimator_dot: MeshInstance3D
var aim_blend = 0.0
var headshot_streak := 0
var headshot_streak_timer := 0.0
var kill_streak := 0
var kill_streak_timer := 0.0
var helmet_armor := 40.0
var vest_armor := 70.0

@onready var camera = $Camera3D

func _ready():
    var display_config := ConfigFile.new()
    if display_config.load("user://display.cfg") == OK:
        var render_percent: int = int(display_config.get_value("display", "render_percent", 100))
        get_viewport().scaling_3d_scale = clampf(float(render_percent) / 100.0, 0.5, 1.0)
        base_camera_fov = clampf(float(display_config.get_value("display", "camera_fov", 75)), 65.0, 95.0)
    camera.fov = base_camera_fov
    weapon = Node3D.new()
    weapon.name = "Weapon"
    weapon.set_script(load("res://scripts/weapon.gd"))
    add_child(weapon)
    create_first_person_weapon()
    create_first_person_melee()
    create_first_person_pistol()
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
    weapon_body_mesh = body_mesh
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
    weapon_barrel_mesh = barrel_mesh
    barrel_mesh.rotation.x = PI / 2.0
    barrel_mesh.position.z = -0.38
    barrel_mesh.material_override = mat
    first_person_weapon.add_child(barrel_mesh)
    reload_magazine = MeshInstance3D.new()
    reload_magazine.name = "Magazine"
    var magazine_mesh = BoxMesh.new()
    magazine_mesh.size = Vector3(0.075, 0.22, 0.10)
    reload_magazine.mesh = magazine_mesh
    reload_magazine.position = Vector3(0.0, -0.15, 0.08)
    reload_magazine.material_override = mat
    first_person_weapon.add_child(reload_magazine)

    # First-person tactical sleeves and gloved hands for rifle/shotgun view.
    var arm_mat := StandardMaterial3D.new()
    arm_mat.albedo_color = Color(0.13, 0.17, 0.12)
    arm_mat.roughness = 0.94
    var glove_mat := StandardMaterial3D.new()
    glove_mat.albedo_color = Color(0.075, 0.09, 0.07)
    glove_mat.roughness = 0.9
    var forearm_mesh := CapsuleMesh.new()
    forearm_mesh.radius = 0.052
    forearm_mesh.height = 0.31
    var right_arm := MeshInstance3D.new()
    right_arm.name = "RifleRightSleeve"
    right_arm.mesh = forearm_mesh
    right_arm.position = Vector3(0.17, -0.31, 0.19)
    right_arm.rotation.z = -0.42
    right_arm.material_override = arm_mat
    first_person_weapon.add_child(right_arm)
    var left_arm := MeshInstance3D.new()
    left_arm.name = "RifleLeftSleeve"
    left_arm.mesh = forearm_mesh
    left_arm.position = Vector3(-0.19, -0.27, -0.13)
    left_arm.rotation.z = 0.48
    left_arm.material_override = arm_mat
    first_person_weapon.add_child(left_arm)
    var palm_mesh := BoxMesh.new()
    palm_mesh.size = Vector3(0.105, 0.12, 0.075)
    var right_palm := MeshInstance3D.new()
    right_palm.name = "RifleRightPalm"
    right_palm.mesh = palm_mesh
    right_palm.position = Vector3(0.055, -0.145, 0.075)
    right_palm.material_override = glove_mat
    first_person_weapon.add_child(right_palm)
    var left_palm_mesh := BoxMesh.new()
    left_palm_mesh.size = Vector3(0.11, 0.075, 0.13)
    var left_palm := MeshInstance3D.new()
    left_palm.name = "RifleSupportPalm"
    left_palm.mesh = left_palm_mesh
    left_palm.position = Vector3(-0.025, -0.055, -0.27)
    left_palm.rotation.x = -0.18
    left_palm.material_override = glove_mat
    first_person_weapon.add_child(left_palm)
    var finger_mesh := CapsuleMesh.new()
    finger_mesh.radius = 0.014
    finger_mesh.height = 0.065
    for finger_index in range(4):
        var grip_finger := MeshInstance3D.new()
        grip_finger.name = "RifleGripFinger" + str(finger_index + 1)
        grip_finger.mesh = finger_mesh
        grip_finger.rotation.z = PI / 2.0
        grip_finger.position = Vector3(0.075, -0.095 - float(finger_index) * 0.026, 0.045)
        grip_finger.material_override = glove_mat
        first_person_weapon.add_child(grip_finger)
        var support_finger := MeshInstance3D.new()
        support_finger.name = "RifleSupportFinger" + str(finger_index + 1)
        support_finger.mesh = finger_mesh
        support_finger.rotation.z = PI / 2.0
        support_finger.position = Vector3(-0.025, -0.09 - float(finger_index) * 0.014, -0.325)
        support_finger.material_override = glove_mat
        first_person_weapon.add_child(support_finger)
    var thumb_mesh := CapsuleMesh.new()
    thumb_mesh.radius = 0.017
    thumb_mesh.height = 0.09
    var right_thumb := MeshInstance3D.new()
    right_thumb.name = "RifleRightThumb"
    right_thumb.mesh = thumb_mesh
    right_thumb.position = Vector3(-0.005, -0.13, 0.045)
    right_thumb.rotation.z = -0.75
    right_thumb.material_override = glove_mat
    first_person_weapon.add_child(right_thumb)

    first_person_sight = Node3D.new()
    first_person_sight.name = "CollimatorSight"
    first_person_weapon.add_child(first_person_sight)
    var sight_mount = MeshInstance3D.new()
    sight_mount.name = "SightMount"
    var mount_mesh = BoxMesh.new()
    mount_mesh.size = Vector3(0.09, 0.055, 0.12)
    sight_mount.mesh = mount_mesh
    sight_mount.position = Vector3(0.0, 0.095, -0.045)
    sight_mount.material_override = mat
    first_person_sight.add_child(sight_mount)
    var sight_ring = MeshInstance3D.new()
    sight_ring.name = "SightRing"
    var ring_mesh = TorusMesh.new()
    ring_mesh.inner_radius = 0.035 if selected_sight == 1 else 0.043
    ring_mesh.outer_radius = 0.057 if selected_sight == 1 else 0.052
    sight_ring.mesh = ring_mesh
    sight_ring.position = Vector3(0.0, 0.155, -0.105)
    sight_ring.rotation.x = PI / 2.0
    var ring_mat = StandardMaterial3D.new()
    ring_mat.albedo_color = Color(0.12, 0.15, 0.13)
    ring_mat.metallic = 0.75
    ring_mat.roughness = 0.28
    sight_ring.material_override = ring_mat
    first_person_sight.add_child(sight_ring)
    var sight_dot = MeshInstance3D.new()
    sight_dot.name = "SightDot"
    var dot_mesh = SphereMesh.new()
    dot_mesh.radius = 0.0045
    dot_mesh.height = 0.009
    sight_dot.mesh = dot_mesh
    collimator_dot = sight_dot
    sight_dot.position = Vector3(0.0, 0.155, -0.155)
    var dot_mat = StandardMaterial3D.new()
    dot_mat.albedo_color = Color(1.0, 0.12, 0.08)
    dot_mat.emission_enabled = true
    dot_mat.emission = Color(1.0, 0.04, 0.02)
    dot_mat.emission_energy_multiplier = 1.8
    sight_dot.material_override = dot_mat
    first_person_sight.add_child(sight_dot)
    first_person_weapon.visible = first_person

func create_first_person_pistol() -> void:
    first_person_pistol = Node3D.new()
    first_person_pistol.name = "FirstPersonPistol"
    first_person_pistol.position = Vector3(0.25, -0.30, -0.58)
    camera.add_child(first_person_pistol)
    var dark_mat := StandardMaterial3D.new()
    dark_mat.albedo_color = Color(0.035, 0.045, 0.04)
    dark_mat.metallic = 0.68
    dark_mat.roughness = 0.30
    var steel_mat := StandardMaterial3D.new()
    steel_mat.albedo_color = Color(0.075, 0.085, 0.075)
    steel_mat.metallic = 0.76
    steel_mat.roughness = 0.28
    var grip_mat := StandardMaterial3D.new()
    grip_mat.albedo_color = Color(0.075, 0.09, 0.075)
    grip_mat.roughness = 0.86
    var slide_mesh := CapsuleMesh.new()
    slide_mesh.radius = 0.047
    slide_mesh.height = 0.32
    pistol_slide = MeshInstance3D.new()
    pistol_slide.name = "PistolSlide"
    pistol_slide.mesh = slide_mesh
    pistol_slide.rotation.x = PI / 2.0
    pistol_slide.position = Vector3(0.0, 0.052, -0.10)
    pistol_slide.material_override = steel_mat
    first_person_pistol.add_child(pistol_slide)
    # Compact futuristic reflex optic (cosmetic game model).
    var optic_mat := StandardMaterial3D.new()
    optic_mat.albedo_color = Color(0.025, 0.045, 0.042)
    optic_mat.metallic = 0.78
    optic_mat.roughness = 0.24
    var optic_base_mesh := BoxMesh.new()
    optic_base_mesh.size = Vector3(0.075, 0.018, 0.105)
    var optic_base := MeshInstance3D.new()
    optic_base.name = "PistolOpticBase"
    optic_base.mesh = optic_base_mesh
    optic_base.position = Vector3(0.0, 0.105, -0.105)
    optic_base.material_override = optic_mat
    first_person_pistol.add_child(optic_base)
    var optic_frame := BoxMesh.new()
    optic_frame.size = Vector3(0.012, 0.082, 0.012)
    for side in [-1.0, 1.0]:
        var optic_post := MeshInstance3D.new()
        optic_post.mesh = optic_frame
        optic_post.position = Vector3(side * 0.034, 0.15, -0.105)
        optic_post.material_override = optic_mat
        first_person_pistol.add_child(optic_post)
    var optic_top_mesh := BoxMesh.new()
    optic_top_mesh.size = Vector3(0.078, 0.012, 0.012)
    var optic_top := MeshInstance3D.new()
    optic_top.mesh = optic_top_mesh
    optic_top.position = Vector3(0.0, 0.19, -0.105)
    optic_top.material_override = optic_mat
    first_person_pistol.add_child(optic_top)
    var optic_glass_mesh := BoxMesh.new()
    optic_glass_mesh.size = Vector3(0.058, 0.055, 0.004)
    var optic_glass := MeshInstance3D.new()
    optic_glass.mesh = optic_glass_mesh
    optic_glass.position = Vector3(0.0, 0.153, -0.105)
    var optic_glass_mat := StandardMaterial3D.new()
    optic_glass_mat.albedo_color = Color(0.12, 0.42, 0.38, 0.42)
    optic_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    optic_glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    optic_glass.material_override = optic_glass_mat
    first_person_pistol.add_child(optic_glass)
    var optic_dot_mesh := SphereMesh.new()
    optic_dot_mesh.radius = 0.004
    optic_dot_mesh.height = 0.008
    var optic_dot := MeshInstance3D.new()
    optic_dot.mesh = optic_dot_mesh
    optic_dot.position = Vector3(0.0, 0.155, -0.098)
    var optic_dot_mat := StandardMaterial3D.new()
    optic_dot_mat.albedo_color = Color(1.0, 0.18, 0.10)
    optic_dot_mat.emission_enabled = true
    optic_dot_mat.emission = Color(1.0, 0.06, 0.025)
    optic_dot_mat.emission_energy_multiplier = 1.5
    optic_dot.material_override = optic_dot_mat
    first_person_pistol.add_child(optic_dot)
    var rail_mesh := BoxMesh.new()
    rail_mesh.size = Vector3(0.045, 0.016, 0.19)
    var rail := MeshInstance3D.new()
    rail.mesh = rail_mesh
    rail.position = Vector3(0.0, 0.095, -0.12)
    rail.material_override = dark_mat
    first_person_pistol.add_child(rail)
    var frame_mesh := BoxMesh.new()
    frame_mesh.size = Vector3(0.105, 0.065, 0.22)
    var frame := MeshInstance3D.new()
    frame.mesh = frame_mesh
    frame.position = Vector3(0.0, -0.018, -0.035)
    frame.material_override = dark_mat
    first_person_pistol.add_child(frame)
    var grip_mesh := CapsuleMesh.new()
    grip_mesh.radius = 0.038
    grip_mesh.height = 0.22
    var grip := MeshInstance3D.new()
    grip.mesh = grip_mesh
    grip.position = Vector3(0.0, -0.145, 0.055)
    grip.rotation.x = -0.16
    grip.material_override = grip_mat
    first_person_pistol.add_child(grip)
    var barrel_mesh := CylinderMesh.new()
    barrel_mesh.top_radius = 0.014
    barrel_mesh.bottom_radius = 0.014
    barrel_mesh.height = 0.21
    var barrel := MeshInstance3D.new()
    barrel.mesh = barrel_mesh
    barrel.rotation.x = PI / 2.0
    barrel.position = Vector3(0.0, 0.048, -0.28)
    barrel.material_override = steel_mat
    first_person_pistol.add_child(barrel)
    var muzzle_mesh := CylinderMesh.new()
    muzzle_mesh.top_radius = 0.022
    muzzle_mesh.bottom_radius = 0.022
    muzzle_mesh.height = 0.018
    var muzzle := MeshInstance3D.new()
    muzzle.mesh = muzzle_mesh
    muzzle.rotation.x = PI / 2.0
    muzzle.position = Vector3(0.0, 0.048, -0.385)
    muzzle.material_override = dark_mat
    first_person_pistol.add_child(muzzle)
    var mag_mesh := CapsuleMesh.new()
    mag_mesh.radius = 0.031
    mag_mesh.height = 0.17
    pistol_magazine = MeshInstance3D.new()
    pistol_magazine.name = "PistolMagazine"
    pistol_magazine.mesh = mag_mesh
    pistol_magazine.position = Vector3(0.0, -0.18, 0.055)
    pistol_magazine.material_override = grip_mat
    first_person_pistol.add_child(pistol_magazine)
    # First-person forearms and hands, positioned to visibly hold the pistol.
    var sleeve_mat := StandardMaterial3D.new()
    sleeve_mat.albedo_color = Color(0.12, 0.16, 0.12)
    sleeve_mat.roughness = 0.92
    var glove_mat := StandardMaterial3D.new()
    glove_mat.albedo_color = Color(0.055, 0.065, 0.055)
    glove_mat.roughness = 0.88
    var right_forearm_mesh := CapsuleMesh.new()
    right_forearm_mesh.radius = 0.052
    right_forearm_mesh.height = 0.30
    var right_forearm := MeshInstance3D.new()
    right_forearm.name = "PistolRightForearm"
    right_forearm.mesh = right_forearm_mesh
    right_forearm.position = Vector3(0.13, -0.30, 0.20)
    right_forearm.rotation.z = -0.38
    right_forearm.material_override = sleeve_mat
    first_person_pistol.add_child(right_forearm)
    var left_forearm_mesh := CapsuleMesh.new()
    left_forearm_mesh.radius = 0.048
    left_forearm_mesh.height = 0.27
    var left_forearm := MeshInstance3D.new()
    left_forearm.name = "PistolLeftForearm"
    left_forearm.mesh = left_forearm_mesh
    left_forearm.position = Vector3(-0.15, -0.27, 0.12)
    left_forearm.rotation.z = 0.42
    left_forearm.material_override = sleeve_mat
    first_person_pistol.add_child(left_forearm)
    # First-person right hand: compact palm, visible knuckles and a wrapped thumb.
    glove_mat.albedo_color = Color(0.10, 0.12, 0.095)
    var palm_mesh := BoxMesh.new()
    palm_mesh.size = Vector3(0.105, 0.115, 0.075)
    var palm := MeshInstance3D.new()
    palm.name = "PistolRightPalm"
    palm.mesh = palm_mesh
    palm.position = Vector3(0.0, -0.125, 0.075)
    palm.rotation.x = -0.12
    palm.material_override = glove_mat
    first_person_pistol.add_child(palm)
    var knuckle_mesh := CapsuleMesh.new()
    knuckle_mesh.radius = 0.014
    knuckle_mesh.height = 0.052
    for finger_index in range(4):
        var finger := MeshInstance3D.new()
        finger.name = "PistolGripFinger" + str(finger_index + 1)
        finger.mesh = knuckle_mesh
        finger.rotation.z = PI / 2.0
        finger.position = Vector3(0.012, -0.085 - float(finger_index) * 0.025, 0.025)
        finger.material_override = glove_mat
        first_person_pistol.add_child(finger)
        var fingertip := MeshInstance3D.new()
        fingertip.name = "PistolFingerTip" + str(finger_index + 1)
        fingertip.mesh = knuckle_mesh
        fingertip.scale = Vector3(0.82, 0.72, 0.9)
        fingertip.rotation.z = PI / 2.0
        fingertip.position = Vector3(0.012, -0.085 - float(finger_index) * 0.025, -0.012)
        fingertip.material_override = glove_mat
        first_person_pistol.add_child(fingertip)
    var thumb_mesh := CapsuleMesh.new()
    thumb_mesh.radius = 0.017
    thumb_mesh.height = 0.085
    var thumb := MeshInstance3D.new()
    thumb.name = "PistolGripThumb"
    thumb.mesh = thumb_mesh
    thumb.position = Vector3(0.064, -0.105, 0.035)
    thumb.rotation.z = -0.85
    thumb.rotation.x = -0.35
    thumb.material_override = glove_mat
    first_person_pistol.add_child(thumb)
    # Reinforced glove cuff joins the palm to the sleeve.
    var cuff_mesh := CylinderMesh.new()
    cuff_mesh.top_radius = 0.057
    cuff_mesh.bottom_radius = 0.057
    cuff_mesh.height = 0.055
    var cuff := MeshInstance3D.new()
    cuff.name = "PistolGloveCuff"
    cuff.mesh = cuff_mesh
    cuff.position = Vector3(0.025, -0.205, 0.13)
    cuff.rotation.z = -0.38
    cuff.material_override = glove_mat
    first_person_pistol.add_child(cuff)
    # The support hand is smaller and flatter, resting under the front of the pistol.
    var support_palm_mesh := BoxMesh.new()
    support_palm_mesh.size = Vector3(0.105, 0.065, 0.12)
    var support_hand := MeshInstance3D.new()
    support_hand.name = "PistolSupportHand"
    support_hand.mesh = support_palm_mesh
    support_hand.position = Vector3(-0.055, -0.055, -0.17)
    support_hand.rotation.x = -0.12
    support_hand.material_override = glove_mat
    first_person_pistol.add_child(support_hand)
    for finger_index in range(4):
        var support_finger := MeshInstance3D.new()
        support_finger.name = "PistolSupportFinger" + str(finger_index + 1)
        support_finger.mesh = knuckle_mesh
        support_finger.rotation.z = PI / 2.0
        support_finger.position = Vector3(-0.055, -0.075 - float(finger_index) * 0.012, -0.225)
        support_finger.material_override = glove_mat
        first_person_pistol.add_child(support_finger)
    for side in [-1.0, 1.0]:
        for groove in range(4):
            var serration := MeshInstance3D.new()
            var serration_mesh := BoxMesh.new()
            serration_mesh.size = Vector3(0.006, 0.045, 0.008)
            serration.mesh = serration_mesh
            serration.position = Vector3(side * 0.048, 0.045, 0.035 + float(groove) * 0.022)
            serration.material_override = dark_mat
            first_person_pistol.add_child(serration)
    first_person_pistol.visible = false


func create_first_person_melee():
    first_person_melee = Node3D.new()
    first_person_melee.name = "MacheteView"
    first_person_melee.position = Vector3(0.42, -0.30, -0.58)
    camera.add_child(first_person_melee)
    var handle = MeshInstance3D.new()
    var handle_mesh = BoxMesh.new()
    handle_mesh.size = Vector3(0.075, 0.28, 0.08)
    handle.mesh = handle_mesh
    handle.position = Vector3(0, -0.12, 0)
    var handle_mat = StandardMaterial3D.new()
    handle_mat.albedo_color = Color(0.12, 0.08, 0.045)
    handle.material_override = handle_mat
    first_person_melee.add_child(handle)
    var blade = MeshInstance3D.new()
    var blade_mesh = BoxMesh.new()
    blade_mesh.size = Vector3(0.10, 0.62, 0.045)
    blade.mesh = blade_mesh
    blade.position = Vector3(0, 0.30, -0.015)
    var blade_mat = StandardMaterial3D.new()
    blade_mat.albedo_color = Color(0.68, 0.72, 0.76)
    blade_mat.metallic = 0.8
    blade.material_override = blade_mat
    first_person_melee.add_child(blade)
    first_person_melee.visible = false

func _process(delta):
    fire_cooldown = maxf(fire_cooldown - delta, 0.0)
    firing_pose_timer = maxf(firing_pose_timer - delta, 0.0)
    headshot_streak_timer = maxf(headshot_streak_timer - delta, 0.0)
    if headshot_streak_timer <= 0.0:
        headshot_streak = 0
    kill_streak_timer = maxf(kill_streak_timer - delta, 0.0)
    if kill_streak_timer <= 0.0:
        kill_streak = 0
    if fire_held and weapon_index != 3 and fire_cooldown <= 0.0:
        fire_once()
    body_animation_time += delta
    var view_speed = Vector2(velocity.x, velocity.z).length()
    var view_moving = view_speed > 0.25 and is_on_floor() and is_alive and not sliding
    if view_moving:
        weapon_bob_phase += delta * 9.0 * clampf(view_speed / SPEED, 0.5, 1.4)
    weapon_recoil = move_toward(weapon_recoil, 0.0, delta * 0.8)
    weapon_recoil_side = move_toward(weapon_recoil_side, 0.0, delta * 1.8)
    weapon_recoil_roll = move_toward(weapon_recoil_roll, 0.0, delta * 2.2)
    aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 7.0)
    _apply_aim_assist(delta)
    var target_fov = (42.0 if first_person else 52.0) if aiming else base_camera_fov
    camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 8.0, 0.0, 1.0))
    if not first_person:
        update_camera()
    if collimator_dot:
        var dot_scale = lerpf(1.0, 0.68, aim_blend)
        collimator_dot.scale = Vector3.ONE * dot_scale
    if first_person_weapon:
        var bob_x = sin(weapon_bob_phase * 0.5) * 0.018 if view_moving and aim_blend < 0.1 else 0.0
        var bob_y = absf(sin(weapon_bob_phase)) * 0.022 if view_moving and aim_blend < 0.1 else 0.0
        var weapon_x = lerpf(0.30, 0.0, aim_blend)
        var weapon_y = lerpf(-0.28, -0.16, aim_blend)
        var weapon_z = lerpf(-0.62, -0.48, aim_blend)
        first_person_weapon.position = Vector3(weapon_x + bob_x + weapon_recoil_side * 0.035, weapon_y + bob_y, weapon_z + weapon_recoil)
        first_person_weapon.rotation.x = -weapon_recoil * 0.8
        first_person_weapon.rotation.y = weapon_recoil_side * 0.16
        first_person_weapon.rotation.z = weapon_recoil_roll
    if first_person_pistol:
        var pistol_bob_x: float = sin(weapon_bob_phase * 0.5) * 0.012 if view_moving and aim_blend < 0.1 else 0.0
        var pistol_bob_y: float = absf(sin(weapon_bob_phase)) * 0.014 if view_moving and aim_blend < 0.1 else 0.0
        var pistol_x: float = lerpf(0.25, 0.0, aim_blend)
        var pistol_y: float = lerpf(-0.30, -0.153, aim_blend)
        var pistol_z: float = lerpf(-0.58, -0.43, aim_blend)
        first_person_pistol.position = Vector3(pistol_x + pistol_bob_x + weapon_recoil_side * 0.018, pistol_y + pistol_bob_y, pistol_z + weapon_recoil)
        first_person_pistol.rotation.x = -weapon_recoil * 0.55
        first_person_pistol.rotation.y = weapon_recoil_side * 0.10
        first_person_pistol.rotation.z = weapon_recoil_roll * 0.65
    var visual = get_node_or_null("PlayerVisual")
    if not visual:
        return
    if sliding:
        visual.position.y = -0.38
        # Keep the rifle aligned forward while the soldier model is in its slide pose.
        var slide_rifle = visual.get_node_or_null("VisibleRifle")
        if slide_rifle:
            slide_rifle.rotation.x = PI / 2.0
        var slide_left_arm = visual.get_node_or_null("LeftArm")
        var slide_right_arm = visual.get_node_or_null("RightArm")
        if slide_left_arm:
            slide_left_arm.rotation.x = -0.28
            slide_left_arm.rotation.z = -0.10
        if slide_right_arm:
            slide_right_arm.rotation.x = -0.28
            slide_right_arm.rotation.z = 0.10
        return
    var move_speed = Vector2(velocity.x, velocity.z).length()
    var moving = move_speed > 0.25 and is_on_floor() and not sliding and is_alive
    var running = moving and move_speed > SPEED * 0.78
    if moving:
        gait_phase += delta * (11.0 if running else 7.5) * clampf(move_speed / SPEED, 0.5, 1.4)
    var swing_size = 0.62 if running else 0.38
    var swing = sin(gait_phase) * swing_size if moving else 0.0
    var side_speed = velocity.dot(global_transform.basis.x)
    var torso = visual.get_node_or_null("Torso")
    if torso:
        var forward_speed = velocity.dot(-global_transform.basis.z)
        var side_lean = clampf(-side_speed / SPEED, -1.0, 1.0) * 0.12
        var forward_lean = -0.035 - clampf(forward_speed / SPEED, 0.0, 1.4) * 0.055 if moving else 0.0
        var walking_sway = sin(gait_phase * 0.5) * 0.018 if moving else sin(body_animation_time * 1.8) * 0.006
        var breathing = sin(body_animation_time * 2.2) * 0.006
        torso.rotation.z = lerpf(torso.rotation.z, side_lean + walking_sway, delta * 6.5)
        torso.rotation.x = lerpf(torso.rotation.x, forward_lean + breathing, delta * 5.5)
        torso.rotation.y = lerpf(torso.rotation.y, (sin(gait_phase) * 0.018 if moving else 0.0), delta * 5.0)
    var head = visual.get_node_or_null("Head")
    if head:
        var head_turn: float = clampf(camera_yaw - rotation.y, -0.28, 0.28)
        var head_nod: float = (sin(gait_phase * 2.0) * 0.025 if moving else sin(body_animation_time * 1.6) * 0.008)
        var head_breath: float = sin(body_animation_time * 2.2) * 0.006
        head.rotation.y = lerpf(head.rotation.y, head_turn, delta * 5.0)
        head.rotation.x = lerpf(head.rotation.x, head_nod + head_breath, delta * 6.0)
        head.rotation.z = lerpf(head.rotation.z, -side_speed / SPEED * 0.025 if moving else 0.0, delta * 5.0)
    var left_leg = visual.get_node_or_null("LeftLegPivot")
    var right_leg = visual.get_node_or_null("RightLegPivot")
    var left_knee = visual.get_node_or_null("LeftKneePivot")
    var right_knee = visual.get_node_or_null("RightKneePivot")
    var left_foot = visual.get_node_or_null("LeftLegPivot/LeftKneePivot/LeftFootPivot")
    var right_foot = visual.get_node_or_null("RightLegPivot/RightKneePivot/RightFootPivot")
    var left_arm = visual.get_node_or_null("LeftArm")
    var right_arm = visual.get_node_or_null("RightArm")
    var left_elbow = visual.get_node_or_null("LeftArm/ElbowPivot")
    var right_elbow = visual.get_node_or_null("RightArm/ElbowPivot")
    if left_leg:
        left_leg.rotation.x = lerpf(left_leg.rotation.x, swing, delta * 12.0)
    if right_leg:
        right_leg.rotation.x = lerpf(right_leg.rotation.x, -swing, delta * 12.0)
    var left_knee_bend = 0.88 if crouched else (maxf(0.0, sin(gait_phase + PI)) * 0.72 if moving else 0.0)
    var right_knee_bend = 0.88 if crouched else (maxf(0.0, sin(gait_phase)) * 0.72 if moving else 0.0)
    if left_knee:
        left_knee.rotation.x = lerpf(left_knee.rotation.x, left_knee_bend, delta * 11.0)
    if right_knee:
        right_knee.rotation.x = lerpf(right_knee.rotation.x, right_knee_bend, delta * 11.0)
    var left_foot_roll: float = (-sin(gait_phase + 0.35) * 0.22 if moving else 0.0)
    var right_foot_roll: float = (sin(gait_phase + 0.35) * 0.22 if moving else 0.0)
    if crouched:
        left_foot_roll = 0.08
        right_foot_roll = 0.08
    if left_foot:
        left_foot.rotation.x = lerpf(left_foot.rotation.x, left_foot_roll, delta * 10.0)
    if right_foot:
        right_foot.rotation.x = lerpf(right_foot.rotation.x, right_foot_roll, delta * 10.0)
    if left_arm:
        left_arm.rotation.x = lerpf(left_arm.rotation.x, -swing * (0.62 if running else 0.42), delta * 10.0)
    var aim_arm_blend: float = aim_blend
    var reload_pose: float = 1.0 if reloading else 0.0
    var fire_pose: float = clampf(firing_pose_timer / 0.12, 0.0, 1.0)
    if left_arm:
        var left_target_x: float = -swing * (0.62 if running else 0.42)
        left_target_x = lerpf(left_target_x, -0.34, aim_arm_blend)
        left_target_x = lerpf(left_target_x, -0.82, reload_pose)
        var left_sleeve_sway: float = -0.08 - (0.035 if moving else 0.0)
        left_arm.rotation.x = lerpf(left_arm.rotation.x, left_target_x, delta * 12.0)
        left_arm.rotation.z = lerpf(left_arm.rotation.z, lerpf(left_sleeve_sway, -0.22, reload_pose), delta * 10.0)
    if right_arm:
        var right_target_x: float = swing * (0.62 if running else 0.42)
        right_target_x = lerpf(right_target_x, -0.28, aim_arm_blend)
        right_target_x -= fire_pose * 0.16
        right_target_x = lerpf(right_target_x, -0.58, reload_pose)
        var right_sleeve_sway: float = 0.08 + (0.025 if moving else 0.0)
        right_arm.rotation.x = lerpf(right_arm.rotation.x, right_target_x, delta * 12.0)
        right_arm.rotation.z = lerpf(right_arm.rotation.z, lerpf(right_sleeve_sway, 0.16, reload_pose), delta * 10.0)
    var elbow_bend: float = 0.12 + (0.30 if running else 0.0)
    elbow_bend = lerpf(elbow_bend, 0.34, aim_arm_blend)
    elbow_bend = lerpf(elbow_bend, 0.48, reload_pose)
    if left_elbow:
        left_elbow.rotation.x = lerpf(left_elbow.rotation.x, elbow_bend, delta * 10.0)
    if right_elbow:
        right_elbow.rotation.x = lerpf(right_elbow.rotation.x, elbow_bend * 0.82, delta * 10.0)
    var body_bob = 0.045 if running else 0.022
    var walk_bob: float = body_bob * absf(sin(gait_phase * 2.0)) if moving else 0.0
    var idle_breath: float = sin(body_animation_time * 2.2) * 0.008 if not moving else 0.0
    var target_visual_y: float = -0.20 if crouched else walk_bob + idle_breath
    visual.position.y = lerpf(visual.position.y, target_visual_y, delta * 8.0)

func _physics_process(delta):
    var match_manager = get_parent()
    if match_manager and not match_manager.match_started:
        velocity = Vector3.ZERO
        return
    if match_manager and match_manager.match_over:
        velocity = Vector3.ZERO
        return
    if not is_alive:
        velocity = Vector3.ZERO
        return
    if global_position.y < -8.0:
        is_alive = false
        velocity = Vector3.ZERO
        var fall_manager = get_parent()
        if fall_manager and fall_manager.has_method("register_death"):
            var fall_name: String = str(get("bot_name")) if get("bot_name") != null else player_name
            fall_manager.register_death(str(team), fall_name)
        if fall_manager and fall_manager.has_method("play_fall_death_sound"):
            fall_manager.play_fall_death_sound()
        play_death_fall()
        respawn_player()
        return
    if not is_on_floor():
        velocity.y -= 9.8 * delta

    var input_dir = Vector2(
        Input.get_action_strength("ui_right") - Input.get_action_strength("ui_left"),
        Input.get_action_strength("ui_down") - Input.get_action_strength("ui_up")
    )
    if mobile_direction.length() > 0.1:
        input_dir = mobile_direction

    var direction = Vector3(input_dir.x, 0, input_dir.y).normalized()
    var movement_yaw: float = rotation.y if overview_active else camera_yaw
    direction = direction.rotated(Vector3.UP, movement_yaw)

    if sliding:
        slide_time -= delta
        velocity.x = slide_direction.x * SLIDE_SPEED
        velocity.z = slide_direction.z * SLIDE_SPEED
        if slide_time <= 0.0:
            sliding = false
            set_slide_pose(false)
            update_camera()
    elif direction.length() > 0.01:
        var move_speed := SPEED * (0.52 if crouched else 1.0)
        velocity.x = direction.x * move_speed
        velocity.z = direction.z * move_speed
        step_timer += delta
        if step_timer >= 0.42 and is_on_floor():
            play_effect_sound(90.0, 0.06)
            step_timer = 0.0
    else:
        velocity.x = move_toward(velocity.x, 0, SPEED)
        velocity.z = move_toward(velocity.z, 0, SPEED)
        step_timer = 0.0

    if not overview_active:
        rotation.y = lerp_angle(rotation.y, camera_yaw, clampf(delta * 14.0, 0.0, 1.0))

    if slide_requested:
        start_slide(direction)
        slide_requested = false

    if (Input.is_action_just_pressed("ui_accept") or mobile_jump) and is_on_floor() and not sliding:
        velocity.y = JUMP_VELOCITY

    mobile_jump = false
    move_and_slide()

func start_slide(direction: Vector3):
    if sliding or not is_on_floor():
        return
    if crouched:
        toggle_crouch()
    slide_direction = direction
    if slide_direction.length() < 0.1:
        slide_direction = -global_transform.basis.z
    slide_direction.y = 0.0
    slide_direction = slide_direction.normalized()
    sliding = true
    slide_time = SLIDE_DURATION
    play_effect_sound(72.0, 0.16)
    rotation.y = camera_yaw
    set_slide_pose(true)
    update_camera()

func toggle_crouch():
    if sliding or not is_on_floor():
        return
    crouched = not crouched
    var collision = get_node_or_null("CollisionShape3D")
    if collision and collision.shape is CapsuleShape3D:
        collision.shape.height = 1.2 if crouched else 1.8
        collision.position.y = -0.30 if crouched else 0.0
    var visual = get_node_or_null("PlayerVisual")
    if visual:
        visual.scale.y = 0.78 if crouched else 1.0
        visual.position.y = -0.20 if crouched else 0.0
    update_camera()

func set_slide_pose(enabled: bool):
    var visual = get_node_or_null("PlayerVisual")
    if visual:
        visual.rotation.x = PI / 2.0 if enabled else 0.0
        visual.position.y = -0.38 if enabled else 0.0
        if not enabled:
            var rifle = visual.get_node_or_null("VisibleRifle")
            if rifle:
                rifle.rotation.x = 0.0
            var left_arm = visual.get_node_or_null("LeftArm")
            var right_arm = visual.get_node_or_null("RightArm")
            if left_arm:
                left_arm.rotation.z = 0.0
            if right_arm:
                right_arm.rotation.z = 0.0
    var collision = get_node_or_null("CollisionShape3D")
    if collision and collision.shape is CapsuleShape3D:
        collision.shape.height = 1.0 if enabled else 1.8
        collision.position.y = -0.40 if enabled else 0.0

func apply_look(delta: Vector2):
    camera_yaw -= delta.x * LOOK_SENSITIVITY
    var vertical_input = -delta.y if first_person else delta.y
    camera_pitch = clamp(camera_pitch + vertical_input * LOOK_SENSITIVITY, -0.65, 0.45)
    if not overview_active:
        rotation.y = camera_yaw
    update_camera()


func set_overview_active(active: bool) -> void:
    overview_active = active


func update_camera():
    var low = 0.35 if sliding else (0.22 if crouched else 0.0)
    if first_person:
        camera.position = Vector3(0.0, 1.48 - low, 0.05)
        camera.rotation = Vector3(camera_pitch, 0.0, 0.0)
    else:
        var distance = lerpf(4.6, 2.8, aim_blend)
        var target_height = lerpf(1.55, 1.85, aim_blend)
        var shoulder_width = lerpf(0.38, 0.72, aim_blend)
        var target = global_position + Vector3(0.0, target_height - low, 0.0)
        var horizontal = Vector3(sin(camera_yaw), 0.0, cos(camera_yaw))
        var shoulder = Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw)) * shoulder_width
        camera.global_position = target + horizontal * distance + shoulder + Vector3(0.0, 1.05 + camera_pitch * 2.0, 0.0)
        camera.look_at(target + shoulder * 0.35, Vector3.UP)

func set_aim_assist_enabled(enabled: bool):
    aim_assist_enabled = enabled

func _apply_aim_assist(delta: float):
    if not aim_assist_enabled or not aiming or not is_alive or weapon_index == 3:
        return
    var manager = get_parent()
    if not manager:
        return
    var best_target: Node3D = null
    var best_angle := 0.18
    var best_distance := 24.0
    var origin: Vector3 = camera.global_position
    var forward: Vector3 = -camera.global_transform.basis.z.normalized()
    for candidate in manager.get_children():
        if candidate == self or not candidate is Node3D:
            continue
        if candidate.get("team") == null or str(candidate.get("team")) == team:
            continue
        if candidate.get("is_alive") != true:
            continue
        var target_point: Vector3 = candidate.global_position + Vector3.UP * 1.25
        var head := candidate.get_node_or_null("EnemyVisual/Head")
        if not head:
            head = candidate.get_node_or_null("PlayerVisual/Head")
        if head:
            target_point = head.global_position
        var offset := target_point - origin
        var distance := offset.length()
        if distance <= 0.1 or distance > best_distance:
            continue
        var angle := acos(clampf(forward.dot(offset.normalized()), -1.0, 1.0))
        if angle < best_angle:
            best_angle = angle
            best_distance = distance
            best_target = candidate
    if not best_target:
        return
    var aim_point: Vector3 = best_target.global_position + Vector3.UP * 1.25
    var target_head := best_target.get_node_or_null("EnemyVisual/Head")
    if not target_head:
        target_head = best_target.get_node_or_null("PlayerVisual/Head")
    if target_head:
        aim_point = target_head.global_position
    var direction := aim_point - origin
    var desired_yaw := atan2(-direction.x, -direction.z)
    var horizontal_distance := Vector2(direction.x, direction.z).length()
    var desired_pitch := -atan2(direction.y, horizontal_distance)
    camera_yaw = lerp_angle(camera_yaw, desired_yaw, clampf(delta * 2.2, 0.0, 0.10))
    camera_pitch = lerpf(camera_pitch, desired_pitch, clampf(delta * 1.8, 0.0, 0.08))
    rotation.y = camera_yaw
    if first_person:
        camera.rotation.x = camera_pitch

func toggle_aim():
    aiming = not aiming
    if aiming:
        camera_pitch = -0.12
        rotation.y = camera_yaw
    update_camera()

func toggle_camera():
    first_person = not first_person
    aiming = false
    var visual = get_node_or_null("PlayerVisual")
    if visual:
        visual.visible = not first_person
    if first_person_weapon:
        first_person_weapon.visible = first_person and weapon_index <= 1
    if first_person_pistol:
        first_person_pistol.visible = first_person and weapon_index == 2
    if first_person_melee:
        first_person_melee.visible = first_person and weapon_index == 3
    update_camera()

func switch_weapon():
    fire_held = false
    if reloading or not is_alive:
        return
    weapon_index = (weapon_index + 1) % weapon_names.size()
    update_weapon()
    play_weapon_switch_animation()

func play_weapon_switch_animation():
    if weapon_switch_tween and weapon_switch_tween.is_running():
        weapon_switch_tween.kill()
    weapon_switch_tween = create_tween()
    weapon_switch_tween.set_parallel(true)

    if first_person_weapon and weapon_index <= 1:
        first_person_weapon.scale = Vector3.ONE * 0.78
        weapon_switch_tween.tween_property(first_person_weapon, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    if first_person_pistol and weapon_index == 2:
        first_person_pistol.scale = Vector3.ONE * 0.78
        weapon_switch_tween.tween_property(first_person_pistol, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    if first_person_melee and weapon_index == 3:
        first_person_melee.scale = Vector3.ONE * 0.72
        weapon_switch_tween.tween_property(first_person_melee, "scale", Vector3.ONE, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    var world_rifle = get_node_or_null("PlayerVisual/VisibleRifle")
    var world_pistol = get_node_or_null("PlayerVisual/VisiblePistol")
    var world_machete = get_node_or_null("PlayerVisual/VisibleMachete")
    if world_rifle and weapon_index <= 1:
        var rifle_target_scale = Vector3(1.35, 1.15, 1.2) if weapon_index == 1 else Vector3.ONE
        world_rifle.scale = rifle_target_scale * 0.78
        weapon_switch_tween.tween_property(world_rifle, "scale", rifle_target_scale, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    if world_pistol and weapon_index == 2:
        world_pistol.scale = Vector3.ONE * 0.78
        weapon_switch_tween.tween_property(world_pistol, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    if world_machete and weapon_index == 3:
        world_machete.scale = Vector3.ONE * 0.72
        weapon_switch_tween.tween_property(world_machete, "scale", Vector3.ONE, 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    play_effect_sound(520.0, 0.045)

func update_weapon():
    if weapon:
        weapon.damage = weapon_damage[weapon_index]
        weapon.fire_rate = weapon_rates[weapon_index]
    if first_person_weapon:
        first_person_weapon.visible = first_person and weapon_index <= 1
    if first_person_pistol:
        first_person_pistol.visible = first_person and weapon_index == 2
    if first_person_melee:
        first_person_melee.visible = first_person and weapon_index == 3
    var shotgun: bool = weapon_index == 1
    if first_person_sight:
        first_person_sight.visible = weapon_index <= 1 and selected_sight != 2
        first_person_sight.scale = Vector3.ONE * (0.82 if shotgun else 1.0)
        first_person_sight.position = Vector3(0.0, 0.012, 0.0) if shotgun else Vector3.ZERO
    if weapon_body_mesh and weapon_barrel_mesh:
        weapon_body_mesh.mesh.size = Vector3(0.16, 0.16, 0.55) if shotgun else Vector3(0.12, 0.13, 0.48)
        weapon_barrel_mesh.mesh.top_radius = 0.032 if shotgun else 0.018
        weapon_barrel_mesh.mesh.bottom_radius = 0.032 if shotgun else 0.018
        weapon_barrel_mesh.mesh.height = 0.42 if shotgun else 0.34
    var world_rifle = get_node_or_null("PlayerVisual/VisibleRifle")
    if world_rifle:
        world_rifle.visible = weapon_index <= 1
        world_rifle.scale = Vector3(1.35, 1.15, 1.2) if shotgun else Vector3.ONE
        var world_optic = world_rifle.get_node_or_null("RifleCollimator")
        if world_optic:
            world_optic.visible = selected_sight != 2
            world_optic.scale = Vector3.ONE * (0.82 if shotgun else 1.0)
            world_optic.position = Vector3(0.0, 0.145, 0.02) if shotgun else Vector3(0.0, 0.16, 0.02)
    var world_pistol = get_node_or_null("PlayerVisual/VisiblePistol")
    if world_pistol:
        world_pistol.visible = weapon_index == 2
    var world_machete = get_node_or_null("PlayerVisual/VisibleMachete")
    if world_machete:
        world_machete.visible = weapon_index == 3

func set_mobile_direction(direction):
    mobile_direction = direction

func mobile_shoot():
    var match_manager = get_parent()
    if match_manager and match_manager.match_over:
        return
    if not is_alive or reloading:
        return
    if weapon_index == 3:
        melee_attack()
        return
    fire_held = true
    fire_once()

func mobile_fire_released():
    fire_held = false

func fire_once():
    if not is_alive or reloading or fire_cooldown > 0.0:
        return
    if weapon_index == 3:
        return
    if ammo_by_weapon[weapon_index] <= 0:
        fire_held = false
        reload_weapon()
        return
    ammo_by_weapon[weapon_index] -= 1
    weapon.shoot(camera)
    var scene := get_tree().current_scene
    if scene and scene.has_method("broadcast_network_shot"):
        var shot_direction: Vector3 = -camera.global_transform.basis.z.normalized()
        scene.broadcast_network_shot(camera.global_position, shot_direction, weapon_index)
    firing_pose_timer = 0.12
    fire_cooldown = weapon_rates[weapon_index]
    if first_person:
        weapon_recoil = 0.12 if weapon_index == 1 else (0.06 if weapon_index == 2 else 0.075)
        weapon_recoil_side = randf_range(-0.65, 0.65) * (1.0 if weapon_index == 1 else 0.55)
        weapon_recoil_roll = -weapon_recoil_side * 0.11

func reload_weapon():
    if reloading or weapon_index == 3 or not is_alive:
        return
    if ammo_by_weapon[weapon_index] >= max_ammo_by_weapon[weapon_index]:
        return
    reloading = true
    if first_person and weapon_index == 2 and first_person_pistol:
        var pistol_tween := create_tween()
        pistol_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        pistol_tween.tween_property(pistol_slide, "position:z", -0.055, 0.12)
        pistol_tween.parallel().tween_property(pistol_slide, "position:y", 0.035, 0.12)
        pistol_tween.tween_property(pistol_magazine, "position:y", -0.30, 0.18)
        pistol_tween.tween_interval(0.10)
        pistol_tween.tween_property(pistol_magazine, "position:y", -0.19, 0.18)
        pistol_tween.tween_property(pistol_slide, "position:z", -0.10, 0.12)
        pistol_tween.parallel().tween_property(pistol_slide, "position:y", 0.055, 0.12)
    elif first_person and first_person_weapon:
        var tween = create_tween()
        tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        tween.tween_property(first_person_weapon, "rotation:z", -0.52, 0.22)
        tween.parallel().tween_property(first_person_weapon, "rotation:x", 0.16, 0.22)
        tween.parallel().tween_property(first_person_weapon, "position:y", -0.48, 0.22)
        if reload_magazine:
            tween.tween_property(reload_magazine, "position", Vector3(-0.09, -0.42, 0.10), 0.18)
            tween.parallel().tween_property(reload_magazine, "rotation:z", -0.35, 0.18)
            tween.tween_interval(0.10)
            tween.tween_property(reload_magazine, "position", Vector3(0.0, -0.15, 0.08), 0.22)
            tween.parallel().tween_property(reload_magazine, "rotation:z", 0.0, 0.22)
        tween.tween_property(first_person_weapon, "rotation:z", 0.0, 0.20)
        tween.parallel().tween_property(first_person_weapon, "rotation:x", 0.0, 0.20)
        tween.parallel().tween_property(first_person_weapon, "position:y", -0.28, 0.20)
    elif not first_person:
        var world_rifle = get_node_or_null("PlayerVisual/VisibleRifle")
        var world_magazine = world_rifle.get_node_or_null("RifleMagazine") if world_rifle else null
        if world_rifle:
            var reload_tween = create_tween()
            reload_tween.tween_property(world_rifle, "rotation:x", -0.48, 0.24)
            reload_tween.parallel().tween_property(world_rifle, "rotation:z", -0.18, 0.24)
            reload_tween.parallel().tween_property(world_rifle, "position:y", 0.58, 0.24)
            if world_magazine:
                reload_tween.tween_property(world_magazine, "position", Vector3(0.0, -0.42, 0.12), 0.20)
                reload_tween.parallel().tween_property(world_magazine, "rotation:z", -0.28, 0.20)
                reload_tween.tween_interval(0.10)
                reload_tween.tween_property(world_magazine, "position", Vector3(0.0, -0.17, 0.12), 0.24)
                reload_tween.parallel().tween_property(world_magazine, "rotation:z", 0.0, 0.24)
            reload_tween.tween_interval(0.10)
            reload_tween.tween_property(world_rifle, "rotation:x", 0.0, 0.24)
            reload_tween.parallel().tween_property(world_rifle, "rotation:z", 0.0, 0.24)
            reload_tween.parallel().tween_property(world_rifle, "position:y", 0.38, 0.24)
    var reload_duration := 0.95 if weapon_index == 0 else (0.90 if weapon_index == 2 else 1.15)
    await get_tree().create_timer(reload_duration).timeout
    if not is_inside_tree():
        return
    ammo_by_weapon[weapon_index] = max_ammo_by_weapon[weapon_index]
    reloading = false

func melee_attack():
    if first_person_melee:
        var tween = create_tween()
        first_person_melee.rotation.x = 0.0
        tween.tween_property(first_person_melee, "rotation:x", -1.1, 0.10)
        tween.tween_property(first_person_melee, "rotation:x", 0.0, 0.18)
    var origin = camera.global_position
    var end = origin + (-camera.global_transform.basis.z * 2.2)
    var query = PhysicsRayQueryParameters3D.create(origin, end)
    query.exclude = [get_rid()]
    var result = get_world_3d().direct_space_state.intersect_ray(query)
    if result:
        var target = result.collider
        if target and target.has_method("take_damage"):
            target.take_damage(weapon_damage[2], team, player_name)
    play_effect_sound(240.0, 0.09)

func mobile_jump_pressed():
    mobile_jump = true

func mobile_slide_pressed():
    slide_requested = true

func mobile_crouch_pressed():
    toggle_crouch()


func confirm_kill() -> void:
    if kill_streak_timer > 0.0:
        kill_streak += 1
    else:
        kill_streak = 1
    kill_streak_timer = 4.0
    var notice_text := ""
    if kill_streak == 2:
        notice_text = "ДВОЙНОЕ УБИЙСТВО"
    elif kill_streak == 3:
        notice_text = "ТРОЙНОЕ УБИЙСТВО"
    elif kill_streak == 4:
        notice_text = "МОЗГОЛОМ ×4"
    elif kill_streak >= 5:
        notice_text = "НЕОСТАНОВИМ ×%d" % kill_streak
    if notice_text != "":
        var scene = get_tree().current_scene
        var hud = scene.get_node_or_null("HUD") if scene else null
        if hud and hud.has_method("show_combat_notice"):
            hud.show_combat_notice(player_name, notice_text, mini(kill_streak, 3))

func take_damage(amount, attacker_team = "red", attacker_name = "Противник", hit_zone = "body", attacker = null) -> bool:
    if not is_alive or attacker_team == team:
        return false
    var incoming: float = maxf(float(amount), 0.0)
    var armor_hit := false
    if hit_zone == "head" and helmet_armor > 0.0:
        var absorbed: float = minf(helmet_armor, incoming * 0.65)
        helmet_armor -= absorbed
        incoming -= absorbed
        armor_hit = absorbed > 0.0
    elif hit_zone == "chest" and vest_armor > 0.0:
        var absorbed: float = minf(vest_armor, incoming * 0.55)
        vest_armor -= absorbed
        incoming -= absorbed
        armor_hit = absorbed > 0.0
    if armor_hit:
        play_armor_impact(hit_zone)
        var scene = get_tree().current_scene
        var hud = scene.get_node_or_null("HUD") if scene else null
        if hud and hud.get("player_ref") == self and hud.has_method("show_armor_hit"):
            hud.show_armor_hit(hit_zone, helmet_armor if hit_zone == "head" else vest_armor)
    health = clampi(health - int(ceil(incoming)), 0, 100)
    var local_hud_scene = get_tree().current_scene
    var local_hud = local_hud_scene.get_node_or_null("HUD") if local_hud_scene else null
    if local_hud and local_hud.get("player_ref") == self:
        if local_hud.has_method("show_damage_flash"):
            local_hud.show_damage_flash()
        if attacker and is_instance_valid(attacker) and attacker is Node3D and local_hud.has_method("show_damage_direction"):
            local_hud.show_damage_direction(attacker.global_position)
    var visual = get_node_or_null("PlayerVisual")
    var torso = visual.get_node_or_null("Torso") if visual else null
    if torso and health > 0:
        var hit_tween = create_tween()
        hit_tween.tween_property(torso, "rotation:x", -0.20, 0.06)
        hit_tween.tween_property(torso, "rotation:x", 0.0, 0.20)
        var left_arm = visual.get_node_or_null("LeftArm") if visual else null
        var right_arm = visual.get_node_or_null("RightArm") if visual else null
        if left_arm:
            hit_tween.parallel().tween_property(left_arm, "rotation:z", 0.12, 0.08)
            hit_tween.tween_property(left_arm, "rotation:z", 0.0, 0.16)
        if right_arm:
            hit_tween.parallel().tween_property(right_arm, "rotation:z", -0.12, 0.08)
            hit_tween.tween_property(right_arm, "rotation:z", 0.0, 0.16)
    if health <= 0:
        is_alive = false
        velocity = Vector3.ZERO
        var manager = get_parent()
        if manager and manager.has_method("register_death"):
            var victim_name: String = str(get("bot_name")) if get("bot_name") != null else player_name
            manager.register_death(str(team), victim_name)
        if manager and manager.has_method("register_kill"):
            manager.register_kill(attacker_team, attacker_name)
        if attacker and is_instance_valid(attacker) and attacker.has_method("confirm_kill"):
            attacker.confirm_kill()
        play_death_fall()
        respawn_player()
        return true
    return false


func play_armor_impact(hit_zone: String) -> void:
    var rate := 11025
    var duration := 0.20
    var count := int(rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    var is_helmet := hit_zone == "head"
    var base_frequency := 920.0 if is_helmet else 185.0
    for i in range(count):
        var t := float(i) / float(rate)
        var fade := exp(-t * (17.0 if is_helmet else 11.0))
        var tone := sin(TAU * base_frequency * t) * (0.62 if is_helmet else 0.72)
        var overtone := sin(TAU * (base_frequency * 1.53) * t) * 0.20
        var noise := randf_range(-1.0, 1.0) * exp(-t * 35.0) * 0.22
        var sample := (tone + overtone) * fade + noise
        bytes.encode_s16(i * 2, int(clampf(sample * 0.48, -1.0, 1.0) * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound := AudioStreamPlayer3D.new()
    sound.stream = stream
    sound.bus = "Character"
    sound.volume_db = -4.0
    sound.max_distance = 24.0
    sound.position = Vector3.ZERO
    add_child(sound)
    sound.finished.connect(sound.queue_free)
    sound.play()

func play_death_fall():
    var visual = get_node_or_null("PlayerVisual")
    var collision = get_node_or_null("CollisionShape3D")
    if collision:
        collision.set_deferred("disabled", true)
    if visual:
        var tween = create_tween()
        tween.set_parallel(true)
        tween.tween_property(visual, "rotation:z", -PI / 2.0, 0.35)
        tween.tween_property(visual, "position:y", -0.55, 0.35)
    if first_person_weapon:
        first_person_weapon.visible = false
    if first_person_pistol:
        first_person_pistol.visible = false
    if first_person_melee:
        first_person_melee.visible = false

func respawn_player():
    await get_tree().create_timer(3.0).timeout
    if not is_inside_tree():
        return
    var manager = get_parent()
    if manager and manager.match_over:
        return
    global_position = spawn_position
    velocity = Vector3.ZERO
    var visual = get_node_or_null("PlayerVisual")
    if visual:
        visual.rotation = Vector3.ZERO
        visual.position = Vector3.ZERO
    var collision = get_node_or_null("CollisionShape3D")
    if collision:
        collision.set_deferred("disabled", false)
    if first_person_weapon:
        first_person_weapon.visible = first_person and weapon_index <= 1
    if first_person_pistol:
        first_person_pistol.visible = first_person and weapon_index == 2
    if first_person_melee:
        first_person_melee.visible = first_person and weapon_index == 3
    health = 100
    helmet_armor = 40.0
    vest_armor = 70.0
    is_alive = true

func throw_grenade():
    if grenade_count <= 0:
        return
    grenade_count -= 1
    var grenade = RigidBody3D.new()
    grenade.name = "Grenade"
    grenade.position = camera.global_position + (-camera.global_transform.basis.z * 0.8)
    var grenade_visual = Node3D.new()
    grenade_visual.name = "GrenadeVisual"
    grenade.add_child(grenade_visual)
    var body_mesh = MeshInstance3D.new()
    var body_shape = CylinderMesh.new()
    body_shape.top_radius = 0.105
    body_shape.bottom_radius = 0.12
    body_shape.height = 0.22
    body_mesh.mesh = body_shape
    var body_mat = StandardMaterial3D.new()
    body_mat.albedo_color = Color(0.16, 0.25, 0.11)
    body_mat.metallic = 0.25
    body_mat.roughness = 0.72
    body_mesh.material_override = body_mat
    grenade_visual.add_child(body_mesh)
    var cap = MeshInstance3D.new()
    var cap_shape = CylinderMesh.new()
    cap_shape.top_radius = 0.055
    cap_shape.bottom_radius = 0.075
    cap_shape.height = 0.055
    cap.mesh = cap_shape
    cap.position.y = 0.135
    var cap_mat = StandardMaterial3D.new()
    cap_mat.albedo_color = Color(0.08, 0.10, 0.07)
    cap.material_override = cap_mat
    grenade_visual.add_child(cap)
    var base = MeshInstance3D.new()
    var base_shape = CylinderMesh.new()
    base_shape.top_radius = 0.11
    base_shape.bottom_radius = 0.11
    base_shape.height = 0.035
    base.mesh = base_shape
    base.position.y = -0.12
    base.material_override = cap_mat
    grenade_visual.add_child(base)
    for rib_index in range(5):
        var rib = MeshInstance3D.new()
        var rib_shape = BoxMesh.new()
        rib_shape.size = Vector3(0.205, 0.018, 0.205)
        rib.mesh = rib_shape
        rib.position.y = -0.08 + float(rib_index) * 0.04
        var rib_mat = StandardMaterial3D.new()
        rib_mat.albedo_color = Color(0.10, 0.17, 0.08)
        rib.material_override = rib_mat
        grenade_visual.add_child(rib)
    var collision = CollisionShape3D.new()
    var shape = SphereShape3D.new()
    shape.radius = 0.13
    collision.shape = shape
    grenade.add_child(collision)
    get_tree().current_scene.add_child(grenade)
    grenade.apply_central_impulse((-camera.global_transform.basis.z + Vector3.UP * 0.35).normalized() * GRENADE_FORCE)
    play_effect_sound(170.0, 0.20)
    explode_grenade(grenade)

func explode_grenade(grenade):
    await get_tree().create_timer(2.0).timeout
    if not is_instance_valid(grenade):
        return
    create_grenade_blast(grenade.global_position)
    create_smoke(grenade.global_position)
    play_grenade_explosion_sound()
    var query = PhysicsShapeQueryParameters3D.new()
    var sphere = SphereShape3D.new()
    sphere.radius = 4.0
    query.shape = sphere
    query.transform = Transform3D(Basis.IDENTITY, grenade.global_position)
    query.exclude = [grenade.get_rid(), get_rid()]
    var hits = get_world_3d().direct_space_state.intersect_shape(query, 32)
    var grenade_kills := 0
    var counted_targets: Array[Node] = []
    for hit in hits:
        var target = hit.collider
        if target and target.has_method("take_damage") and not counted_targets.has(target):
            counted_targets.append(target)
            var was_alive: bool = target.get("is_alive") == true
            target.take_damage(100, team, player_name)
            if was_alive and target.get("is_alive") != true:
                grenade_kills += 1
    if grenade_kills >= 3:
        var hud = get_parent().get_node_or_null("HUD") if get_parent() else null
        if hud and hud.has_method("show_combat_notice"):
            hud.show_combat_notice(player_name, "МУЛЬТИКИЛЛ ×%d" % grenade_kills)
    grenade.queue_free()

func play_grenade_explosion_sound() -> void:
    var rate := 22050
    var duration := 0.95
    var count := int(rate * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var t := float(i) / rate
        var progress := float(i) / float(count)
        var decay := exp(-t * 4.8)
        var bass := sin(TAU * (72.0 - 42.0 * progress) * t) * 0.72
        var mid := sin(TAU * (118.0 - 68.0 * progress) * t) * 0.22
        var noise := randf_range(-1.0, 1.0) * exp(-t * 13.0) * 0.58
        var transient := noise if t < 0.24 else 0.0
        var rumble := sin(TAU * 38.0 * t) * exp(-t * 2.8) * 0.24
        var sample := (bass + mid) * decay + transient + rumble
        bytes.encode_s16(i * 2, int(clamp(sample * 0.72, -1.0, 1.0) * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound := AudioStreamPlayer.new()
    sound.stream = stream
    sound.bus = "Effects"
    sound.volume_db = 1.5
    get_tree().current_scene.add_child(sound)
    sound.finished.connect(sound.queue_free)
    sound.play()


func create_grenade_blast(pos: Vector3):
    var blast = Node3D.new()
    blast.name = "GrenadeBlastEffect"
    blast.global_position = pos
    get_tree().current_scene.add_child(blast)

    var flash = MeshInstance3D.new()
    var flash_mesh = SphereMesh.new()
    flash_mesh.radius = 0.35
    flash_mesh.height = 0.7
    flash.mesh = flash_mesh
    var flash_mat = StandardMaterial3D.new()
    flash_mat.albedo_color = Color(1.0, 0.55, 0.12, 0.8)
    flash_mat.emission_enabled = true
    flash_mat.emission = Color(1.0, 0.35, 0.06)
    flash_mat.emission_energy_multiplier = 3.0
    flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    flash.material_override = flash_mat
    blast.add_child(flash)

    var ring = MeshInstance3D.new()
    var ring_mesh = TorusMesh.new()
    ring_mesh.inner_radius = 0.22
    ring_mesh.outer_radius = 0.34
    ring.mesh = ring_mesh
    ring.position.y = 0.08
    var ring_mat = StandardMaterial3D.new()
    ring_mat.albedo_color = Color(1.0, 0.48, 0.12, 0.85)
    ring_mat.emission_enabled = true
    ring_mat.emission = Color(1.0, 0.25, 0.04)
    ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ring.material_override = ring_mat
    blast.add_child(ring)

    var light = OmniLight3D.new()
    light.light_color = Color(1.0, 0.48, 0.16)
    light.light_energy = 4.0
    light.omni_range = 7.0
    blast.add_child(light)

    var tween = create_tween()
    tween.set_parallel(true)
    tween.tween_property(flash, "scale", Vector3(7.0, 7.0, 7.0), 0.28)
    tween.tween_property(flash_mat, "albedo_color:a", 0.0, 0.28)
    tween.tween_property(ring, "scale", Vector3(12.0, 12.0, 12.0), 0.42)
    tween.tween_property(ring_mat, "albedo_color:a", 0.0, 0.42)
    tween.tween_property(light, "light_energy", 0.0, 0.32)
    await get_tree().create_timer(0.55).timeout
    if is_instance_valid(blast):
        blast.queue_free()


func play_effect_sound(frequency: float, duration: float):
    var rate = 22050
    var count = int(rate * duration)
    var bytes = PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var t = float(i) / rate
        var fade = 1.0 - float(i) / count
        var wave = sin(TAU * frequency * t) * fade
        bytes.encode_s16(i * 2, int(clamp(wave * 0.6, -1.0, 1.0) * 32767.0))
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound = AudioStreamPlayer.new()
    sound.stream = stream
    sound.bus = "Effects"
    get_tree().current_scene.add_child(sound)
    sound.play()
    sound.finished.connect(sound.queue_free)

func create_smoke(pos: Vector3):
    var smoke = GPUParticles3D.new()
    smoke.position = pos
    smoke.amount = 28
    smoke.lifetime = 2.4
    smoke.one_shot = true
    smoke.explosiveness = 0.82
    var particle = SphereMesh.new()
    particle.radius = 0.30
    particle.height = 0.42
    particle.radial_segments = 8
    particle.rings = 4
    var smoke_mat = StandardMaterial3D.new()
    smoke_mat.albedo_color = Color(0.24, 0.25, 0.25, 0.22)
    smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    particle.material = smoke_mat
    var material = ParticleProcessMaterial.new()
    material.direction = Vector3.UP
    material.spread = 42.0
    material.initial_velocity_min = 0.35
    material.initial_velocity_max = 1.25
    material.gravity = Vector3(0.0, 0.35, 0.0)
    material.scale_min = 2.2
    material.scale_max = 4.0
    material.color = Color(0.75, 0.76, 0.76, 0.45)
    smoke.process_material = material
    smoke.draw_pass_1 = particle
    get_tree().current_scene.add_child(smoke)
    smoke.emitting = true
    await get_tree().create_timer(2.0).timeout
    if is_instance_valid(smoke):
        smoke.queue_free()
