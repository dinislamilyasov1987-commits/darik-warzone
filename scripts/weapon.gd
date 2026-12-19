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
    var muzzle = get_muzzle_position(camera)
    var owner = get_parent()
    var compact_flash = owner and owner.get("first_person")
    create_muzzle_flash(muzzle, compact_flash)
    create_shell_casing(camera, compact_flash)
    create_tracer(muzzle, hit_point)
    play_shot_sound()
    var shooter = get_parent()
    var killed_by_shot := 0
    var first_target = null
    if result:
        first_target = result.collider
        var scene := get_tree().current_scene
        var is_network_player := scene and multiplayer.has_multiplayer_peer() and (first_target.has_meta("network_peer_id") or first_target == scene.get("player"))
        if is_network_player:
            scene.broadcast_network_player_hit(origin, -camera.global_transform.basis.z.normalized(), int(shooter.get("weapon_index")))
        elif first_target and first_target.has_method("take_damage"):
            if _apply_shot_hit(result, shooter, 1.0):
                killed_by_shot += 1
            var second_origin: Vector3 = result.position + (-camera.global_transform.basis.z * 0.08)
            var second_query = PhysicsRayQueryParameters3D.create(second_origin, end)
            second_query.exclude = [shooter.get_rid(), first_target.get_rid()]
            var second_result = get_world_3d().direct_space_state.intersect_ray(second_query)
            if second_result:
                var second_target = second_result.collider
                var second_is_network_player := scene and multiplayer.has_multiplayer_peer() and (second_target.has_meta("network_peer_id") or second_target == scene.get("player"))
                if second_is_network_player:
                    scene.broadcast_network_player_hit(origin, -camera.global_transform.basis.z.normalized(), int(shooter.get("weapon_index")))
                elif second_target and second_target != first_target and second_target.has_method("take_damage"):
                    if _apply_shot_hit(second_result, shooter, 0.55):
                        killed_by_shot += 1
    if killed_by_shot >= 2 and shooter:
        var scene = get_tree().current_scene
        var hud = scene.get_node_or_null("HUD") if scene else null
        if hud and hud.has_method("show_combat_notice"):
            hud.show_combat_notice(str(shooter.get("player_name")), "МУЛЬТИКИЛЛ ×2", 2)
    await get_tree().create_timer(fire_rate).timeout
    can_shoot = true


func _apply_shot_hit(hit: Dictionary, shooter: Node, damage_scale: float) -> bool:
    var target = hit.collider
    if not target or not target.has_method("take_damage"):
        return false
    var head = target.get_node_or_null("EnemyVisual/Head")
    if not head:
        head = target.get_node_or_null("PlayerVisual/Head")
    var hit_zone := "body"
    if head and hit.position.distance_to(head.global_position) <= 0.43:
        hit_zone = "head"
    else:
        var local_hit_y: float = target.to_local(hit.position).y
        if local_hit_y >= 0.65:
            hit_zone = "chest"
        elif local_hit_y <= 0.35:
            hit_zone = "legs"
    var multiplier := 2.0 if hit_zone == "head" else (1.0 if hit_zone == "chest" else (0.65 if hit_zone == "legs" else 0.85))
    var dealt_damage: float = float(damage) * multiplier * damage_scale
    var was_kill: bool = target.take_damage(dealt_damage, str(shooter.get("team")), str(shooter.get("player_name")), hit_zone, shooter)
    show_hit_marker(hit_zone == "head")
    return was_kill

func get_muzzle_position(camera: Camera3D) -> Vector3:
    var owner = get_parent()
    if owner and not owner.get("first_person"):
        var barrel = owner.get_node_or_null("PlayerVisual/VisibleRifle/RifleBarrel")
        if barrel and barrel.visible:
            return barrel.global_position + (-owner.global_transform.basis.z * 0.18)
        return owner.global_position + Vector3.UP * 1.0 + (-owner.global_transform.basis.z * 0.75)
    if owner and owner.get("first_person"):
        # Use the live first-person weapon transform so the tracer follows
        # the weapon's actual position during aiming and recoil.
        var view_weapon = owner.get_node_or_null("FirstPersonWeapon")
        if view_weapon:
            return view_weapon.global_transform * Vector3(0.0, 0.0, -0.56)
        return camera.global_position + (-camera.global_transform.basis.z * 0.65)
    return camera.global_position + (-camera.global_transform.basis.z * 0.85)


func create_muzzle_flash(flash_position: Vector3, compact: bool = false):
    var flash := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.022 if compact else 0.08
    mesh.height = 0.045 if compact else 0.16
    flash.mesh = mesh
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.72, 0.18, 1.0)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.emission_enabled = true
    mat.emission = Color(1.0, 0.42, 0.06)
    mat.emission_energy_multiplier = 0.7 if compact else 3.0
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    flash.material_override = mat
    get_tree().current_scene.add_child(flash)
    flash.global_position = flash_position
    flash.scale = Vector3(0.55, 0.75, 0.55)

    var light := OmniLight3D.new()
    light.light_color = Color(1.0, 0.55, 0.16)
    light.light_energy = 0.0 if compact else 1.2
    light.omni_range = 0.0 if compact else 1.2
    flash.add_child(light)

    var duration := 0.055 if compact else 0.075
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(flash, "scale", Vector3.ONE, duration * 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(mat, "albedo_color:a", 0.0, duration)
    if not compact:
        tween.tween_property(light, "light_energy", 0.0, duration)
    tween.set_parallel(false)
    tween.tween_callback(flash.queue_free)


func create_shell_casing(camera: Camera3D, compact: bool = false):
    var casing := MeshInstance3D.new()
    casing.name = "EjectedCasing"
    var casing_mesh := CylinderMesh.new()
    casing_mesh.top_radius = 0.012 if compact else 0.018
    casing_mesh.bottom_radius = casing_mesh.top_radius
    casing_mesh.height = 0.055 if compact else 0.075
    casing.mesh = casing_mesh
    var casing_material := StandardMaterial3D.new()
    casing_material.albedo_color = Color(0.62, 0.43, 0.16)
    casing_material.metallic = 0.72
    casing_material.roughness = 0.3
    casing.material_override = casing_material
    get_tree().current_scene.add_child(casing)

    var basis := camera.global_transform.basis
    casing.global_position = camera.global_position + basis.x * 0.20 + basis.y * -0.12 + basis.z * -0.32
    casing.global_rotation = camera.global_rotation + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))

    # Короткая дуга, отскок и затухание делают гильзу заметнее.
    var side_distance := randf_range(0.32, 0.48) if compact else randf_range(0.42, 0.62)
    var forward_distance := randf_range(-0.10, 0.08)
    var start_position := casing.global_position
    var middle_position := start_position + basis.x * side_distance + basis.y * randf_range(0.12, 0.22) + basis.z * forward_distance
    var landing_position := middle_position + basis.x * randf_range(0.08, 0.16) + basis.y * -randf_range(0.18, 0.28)

    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(casing, "global_position", middle_position, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
    tween.tween_property(casing, "global_rotation", casing.global_rotation + Vector3(3.0, 2.5, 4.0), 0.16)
    tween.chain().set_parallel(true)
    tween.tween_property(casing, "global_position", landing_position, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tween.tween_property(casing, "global_rotation", casing.global_rotation + Vector3(5.0, 4.0, 6.0), 0.20)
    tween.chain().tween_interval(0.28)
    tween.tween_property(casing_material, "albedo_color:a", 0.0, 0.16)
    tween.tween_callback(casing.queue_free)


func show_headshot_marker():
    var layer = CanvasLayer.new()
    layer.name = "HeadshotMarker"
    get_tree().current_scene.add_child(layer)
    var marker = Label.new()
    marker.text = "✕"
    marker.add_theme_font_size_override("font_size", 30)
    marker.add_theme_color_override("font_color", Color(1.0, 0.08, 0.08, 1.0))
    marker.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(-10.0, -20.0)
    marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(marker)
    await get_tree().create_timer(0.22).timeout
    if is_instance_valid(layer):
        layer.queue_free()


func show_hit_marker(is_headshot: bool = false):
    var layer := CanvasLayer.new()
    layer.name = "HitMarker"
    get_tree().current_scene.add_child(layer)

    var marker := Label.new()
    marker.text = "✕"
    marker.add_theme_font_size_override("font_size", 34 if is_headshot else 27)
    marker.add_theme_color_override("font_color", Color(1.0, 0.72, 0.18, 1.0) if is_headshot else Color.WHITE)
    marker.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
    marker.add_theme_constant_override("shadow_offset_x", 2)
    marker.add_theme_constant_override("shadow_offset_y", 2)
    marker.position = get_viewport().get_visible_rect().size * 0.5 + Vector2(-18.0, -27.0)
    marker.size = Vector2(36.0, 40.0)
    marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    marker.pivot_offset = marker.size * 0.5
    marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
    marker.modulate.a = 0.0
    marker.scale = Vector2(0.55, 0.55)
    layer.add_child(marker)

    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(marker, "modulate:a", 1.0, 0.045)
    tween.tween_property(marker, "scale", Vector2(1.18, 1.18) if is_headshot else Vector2.ONE, 0.075).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.set_parallel(false)
    tween.tween_property(marker, "scale", Vector2.ONE, 0.055).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tween.tween_interval(0.07 if is_headshot else 0.035)
    tween.tween_property(marker, "modulate:a", 0.0, 0.10)
    tween.tween_callback(layer.queue_free)

func show_headshot_popup():
    var layer = CanvasLayer.new()
    layer.name = "HeadshotPopup"
    get_tree().current_scene.add_child(layer)
    var label = Label.new()
    label.text = "★  HEADSHOT!  ★"
    label.add_theme_font_size_override("font_size", 30)
    label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22, 1.0))
    label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
    label.add_theme_constant_override("shadow_offset_x", 3)
    label.add_theme_constant_override("shadow_offset_y", 3)
    label.add_theme_constant_override("outline_size", 3)
    label.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.015, 1.0))
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    label.position = Vector2(get_viewport().get_visible_rect().size.x * 0.5 - 155.0, get_viewport().get_visible_rect().size.y * 0.5 + 42.0)
    label.size = Vector2(310.0, 48.0)
    label.modulate.a = 0.0
    label.scale = Vector2(0.82, 0.82)
    label.pivot_offset = label.size * 0.5
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(label)
    var tween = create_tween()
    tween.set_parallel(true)
    tween.tween_property(label, "modulate:a", 1.0, 0.10)
    tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.chain().tween_interval(0.45)
    tween.tween_property(label, "modulate:a", 0.0, 0.25)
    tween.tween_callback(layer.queue_free)

func create_tracer(start: Vector3, finish: Vector3):
    var length = start.distance_to(finish)
    if length > 80.0:
        length = 80.0
        finish = start.lerp(finish, length / start.distance_to(finish))
    var tracer = MeshInstance3D.new()
    var mesh = BoxMesh.new()
    var owner = get_parent()
    var first_person_shot = owner and owner.get("first_person")
    mesh.size = Vector3(0.025, 0.025, maxf(length, 0.05)) if first_person_shot else Vector3(0.045, 0.045, maxf(length, 0.05))
    tracer.mesh = mesh
    var mat = StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.78, 0.28, 1.0)
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.emission_enabled = true
    mat.emission = Color(1.0, 0.55, 0.12)
    mat.emission_energy_multiplier = 1.2 if first_person_shot else 2.5
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tracer.material_override = mat
    get_tree().current_scene.add_child(tracer)
    tracer.global_position = start.lerp(finish, 0.5)
    tracer.look_at(finish, Vector3.UP)

    var fade_time := 0.07 if first_person_shot else 0.10
    await get_tree().create_timer(fade_time * 0.55).timeout
    if not is_instance_valid(tracer):
        return
    var fade := create_tween()
    fade.tween_property(mat, "albedo_color:a", 0.0, fade_time * 0.45)
    fade.tween_callback(tracer.queue_free)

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
    sound.bus = "Effects"
    sound.volume_db = 3.0
    get_tree().current_scene.add_child(sound)
    sound.finished.connect(sound.queue_free)
    sound.play()
