extends Node3D

var damage = 25
var fire_rate = 0.3
var can_shoot = true

func shoot(camera):
    if not can_shoot:
        return
    can_shoot = false
    var origin = camera.global_position
    var end = origin + (-camera.global_transform.basis.z * 100.0)
    var query = PhysicsRayQueryParameters3D.create(origin, end)
    query.exclude = [get_parent().get_rid()]
    var result = get_world_3d().direct_space_state.intersect_ray(query)
    var hit_point = result.position if result else end
    create_muzzle_flash(camera)
    create_tracer(origin, hit_point)
    play_shot_sound()
    if result:
        var target = result.collider
        if target and target.has_method("take_damage"):
            target.take_damage(damage, get_parent().team)
    await get_tree().create_timer(fire_rate).timeout
    can_shoot = true

func create_muzzle_flash(camera):
    var flash = MeshInstance3D.new()
    var mesh = SphereMesh.new()
    mesh.radius = 0.14
    mesh.height = 0.28
    flash.mesh = mesh
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.72, 0.18)
    mat.emission_enabled = true
    mat.emission = Color(1.0, 0.42, 0.06)
    mat.emission_energy_multiplier = 7.0
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flash.material_override = mat
    get_tree().current_scene.add_child(flash)
    var owner = get_parent()
    if owner and owner.get("first_person"):
        flash.global_position = camera.global_position + (-camera.global_transform.basis.z * 0.85)
    elif owner:
        var forward = -camera.global_transform.basis.z
        forward.y = 0.0
        forward = forward.normalized()
        var right = camera.global_transform.basis.x
        right.y = 0.0
        right = right.normalized()
        flash.global_position = owner.global_position + Vector3.UP * 1.18 + forward * 0.82 + right * 0.22
    else:
        flash.global_position = camera.global_position + (-camera.global_transform.basis.z * 0.85)
    var light = OmniLight3D.new()
    light.light_color = Color(1.0, 0.55, 0.16)
    light.light_energy = 3.5
    light.omni_range = 3.5
    flash.add_child(light)
    await get_tree().create_timer(0.10).timeout
    if is_instance_valid(flash):
        flash.queue_free()

func create_tracer(start: Vector3, finish: Vector3):
    var length = start.distance_to(finish)
    if length > 80.0:
        length = 80.0
        finish = start.lerp(finish, length / start.distance_to(finish))
    var tracer = MeshInstance3D.new()
    var mesh = BoxMesh.new()
    mesh.size = Vector3(0.018, 0.018, maxf(length, 0.05))
    tracer.mesh = mesh
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.78, 0.28)
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tracer.material_override = mat
    get_tree().current_scene.add_child(tracer)
    tracer.global_position = start.lerp(finish, 0.5)
    tracer.look_at(finish, Vector3.UP)
    await get_tree().create_timer(0.045).timeout
    if is_instance_valid(tracer):
        tracer.queue_free()

func play_shot_sound():
    var rate = 22050
    var duration = 0.20
    var count = int(rate * duration)
    var bytes = PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var t = float(i) / rate
        var fade = 1.0 - float(i) / count
        var low = sin(TAU * (95.0 - 35.0 * t) * t) * 0.55
        var noise = randf_range(-1.0, 1.0) * 0.45
        var wave = (low + noise) * fade
        bytes.encode_s16(i * 2, int(clamp(wave * 0.85, -1.0, 1.0) * 32767.0))
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound = AudioStreamPlayer.new()
    sound.stream = stream
    sound.volume_db = 3.0
    get_tree().current_scene.add_child(sound)
    sound.finished.connect(sound.queue_free)
    sound.play()
