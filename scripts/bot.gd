extends CharacterBody3D

var health = 100
var helmet_armor := 40.0
var vest_armor := 70.0
var speed = 3.0
var team = "red"
var bot_name := "Боец"
var attack_timer = 0.0
var spawn_position = Vector3.ZERO
var respawn_queued = false
var gait_phase = 0.0
var head_scan_time = 0.0
var reload_cooldown = 5.0
var reload_time = 0.0
var cover_target: Node3D = null
var cover_position = Vector3.ZERO
var cover_timer = 0.0
var cover_check_timer = 0.0
var needs_cover = false
var patrol_point = Vector3.ZERO
var patrol_pause = 0.0
var patrol_waiting = false
var personality = "balanced"
var patrol_radius = 10.0
var patrol_speed_scale = 0.65
var patrol_pause_min = 1.0
var patrol_pause_max = 2.8
var attack_interval = 1.2
var target_scan_timer := 0.0
var cached_target: Node3D = null
var last_attacker: Node3D = null
var cached_cover_nodes: Array[Node] = []
var avoidance_side := 0.0
var avoidance_check_timer := 0.0
var cached_avoidance_direction := Vector3.ZERO
var cached_avoidance_input := Vector3.ZERO
var combat_strafe_timer := 0.0
var combat_strafe_side := 1.0

func _ready():
    # Spread bot target scans across frames to avoid synchronized CPU spikes.
    target_scan_timer = randf_range(0.0, 0.30)
    cached_cover_nodes = get_tree().get_nodes_in_group("bot_cover")
    var roll = randf()
    if roll < 0.34:
        personality = "active"
        speed = 3.5
        patrol_radius = 12.0
        patrol_speed_scale = 0.82
        patrol_pause_min = 0.6
        patrol_pause_max = 1.5
        attack_interval = 1.0
    elif roll < 0.67:
        personality = "cautious"
        speed = 2.6
        patrol_radius = 7.0
        patrol_speed_scale = 0.55
        patrol_pause_min = 2.0
        patrol_pause_max = 3.8
        attack_interval = 1.5
    else:
        personality = "scout"
        speed = 3.0
        patrol_radius = 14.0
        patrol_speed_scale = 0.72
        patrol_pause_min = 1.0
        patrol_pause_max = 2.2
        attack_interval = 1.2

var animation_accumulator := 0.0
var cached_visual: Node3D
var cached_head: Node3D
var cached_helmet: Node3D
var cached_rifle: Node3D
var cached_left_arm: Node3D
var cached_right_arm: Node3D
var cached_torso: Node3D
var cached_left_leg: Node3D
var cached_right_leg: Node3D

func _process(delta: float) -> void:
    # Update cosmetic bot animation at 20 Hz instead of every rendered frame.
    animation_accumulator += delta
    if animation_accumulator < 0.05:
        return
    var anim_delta := minf(animation_accumulator, 0.15)
    animation_accumulator = 0.0
    if not is_instance_valid(cached_visual):
        cached_visual = get_node_or_null("PlayerVisual") as Node3D
        if cached_visual == null:
            return
        cached_head = cached_visual.get_node_or_null("Head") as Node3D
        cached_helmet = cached_visual.get_node_or_null("Helmet") as Node3D
        cached_rifle = cached_visual.get_node_or_null("VisibleRifle") as Node3D
        cached_left_arm = cached_visual.get_node_or_null("LeftArmPivot") as Node3D
        cached_right_arm = cached_visual.get_node_or_null("RightArmPivot") as Node3D
        cached_torso = cached_visual.get_node_or_null("Torso") as Node3D
        cached_left_leg = cached_visual.get_node_or_null("LeftLegPivot") as Node3D
        cached_right_leg = cached_visual.get_node_or_null("RightLegPivot") as Node3D
    var move_speed := Vector2(velocity.x, velocity.z).length()
    var moving := move_speed > 0.2
    var running: bool = move_speed > float(speed) * 0.78
    if moving:
        var gait_rate := 11.0 if running else 7.0
        gait_phase += anim_delta * gait_rate * clampf(move_speed / maxf(speed, 0.1), 0.5, 1.4)
    head_scan_time += anim_delta
    var swing := sin(gait_phase) * (0.62 if running else 0.38) if moving else 0.0
    var head_turn := sin(head_scan_time * 0.85) * 0.16
    if is_instance_valid(cached_head):
        cached_head.rotation.y = head_turn
    if is_instance_valid(cached_helmet):
        cached_helmet.rotation.y = head_turn
    reload_cooldown -= anim_delta
    if reload_cooldown <= 0.0 and reload_time <= 0.0 and not moving:
        reload_time = 0.9
        reload_cooldown = 6.5
    if reload_time > 0.0:
        reload_time = maxf(reload_time - anim_delta, 0.0)
    var reload_blend := sin((1.0 - reload_time / 0.9) * PI) if reload_time > 0.0 else 0.0
    if is_instance_valid(cached_rifle):
        cached_rifle.rotation.x = -0.22 * reload_blend
        cached_rifle.position.y = 0.38 + 0.10 * reload_blend
    if is_instance_valid(cached_left_arm):
        cached_left_arm.rotation.x = -swing * (0.72 if running else 0.48) - 0.18 * reload_blend
    if is_instance_valid(cached_right_arm):
        cached_right_arm.rotation.x = swing * (0.72 if running else 0.48) + 0.28 * reload_blend
    if is_instance_valid(cached_torso):
        var side_speed := velocity.dot(global_transform.basis.x)
        cached_torso.rotation.z = lerpf(cached_torso.rotation.z, clampf(-side_speed / maxf(speed, 0.1), -1.0, 1.0) * 0.12, anim_delta * 7.0)
    if is_instance_valid(cached_left_leg):
        cached_left_leg.rotation.x = swing
    if is_instance_valid(cached_right_leg):
        cached_right_leg.rotation.x = -swing
    var body_bob := 0.045 if running else 0.022
    cached_visual.position.y = body_bob * absf(sin(gait_phase * 2.0)) if moving else move_toward(cached_visual.position.y, 0.0, anim_delta * 0.08)

func _physics_process(delta):
    avoidance_check_timer = maxf(avoidance_check_timer - delta, 0.0)
    var manager = get_parent()
    if manager and manager.match_over:
        velocity = Vector3.ZERO
        return
    if global_position.y < -8.0 and not respawn_queued:
        respawn_queued = true
        velocity = Vector3.ZERO
        set_physics_process(false)
        var fall_manager = get_parent()
        if fall_manager and fall_manager.has_method("play_fall_death_sound"):
            fall_manager.play_fall_death_sound()
        if fall_manager and fall_manager.has_method("respawn_bot"):
            fall_manager.respawn_bot(team, spawn_position, bot_name)
        play_death_fall()
        return
    attack_timer = maxf(attack_timer - delta, 0.0)
    var target_invalid := not is_instance_valid(cached_target)
    if not target_invalid and cached_target is CharacterBody3D:
        target_invalid = cached_target.get("is_alive") == false or cached_target.get("respawn_queued") == true
    target_scan_timer -= delta
    if target_invalid or target_scan_timer <= 0.0:
        cached_target = find_target() as Node3D
        target_scan_timer = randf_range(1.0, 1.4) if is_instance_valid(cached_target) else 0.45
    var target: Node3D = cached_target
    if not is_instance_valid(target):
        patrol(delta)
        if not is_on_floor():
            velocity.y -= 9.8 * delta
        move_and_slide()
        return
    var direction = target.global_position - global_position
    direction.y = 0
    cover_check_timer -= delta
    cover_timer = maxf(cover_timer - delta, 0.0)

    if needs_cover or (direction.length() < 9.0 and cover_check_timer <= 0.0):
        if not is_instance_valid(cover_target):
            choose_cover(target)
        needs_cover = false
        cover_check_timer = 2.0

    if is_instance_valid(cover_target) and cover_timer > 0.0:
        var to_cover = cover_position - global_position
        to_cover.y = 0
        if to_cover.length() > 0.75:
            var cover_dir = to_cover.normalized()
            velocity.x = cover_dir.x * speed * 0.85
            velocity.z = cover_dir.z * speed * 0.85
        else:
            velocity.x = 0
            velocity.z = 0
            cover_timer = 0.0
            cover_check_timer = 3.0
        turn_towards(Vector3(target.global_position.x, global_position.y, target.global_position.z), delta)
    elif direction.length() > 2.0:
        var approach_direction: Vector3 = direction.normalized()
        if direction.length() < 6.0:
            combat_strafe_timer -= delta
            if combat_strafe_timer <= 0.0:
                combat_strafe_side = 1.0 if randf() < 0.5 else -1.0
                combat_strafe_timer = randf_range(0.8, 1.5)
            var approach_strafe := Vector3(-approach_direction.z, 0.0, approach_direction.x)
            approach_direction = (approach_direction + approach_strafe * combat_strafe_side * 0.28).normalized()
        approach_direction = get_obstacle_avoidance(approach_direction)
        velocity.x = approach_direction.x * speed
        velocity.z = approach_direction.z * speed
        turn_towards(global_position + approach_direction, delta)
    else:
        combat_strafe_timer -= delta
        if combat_strafe_timer <= 0.0:
            combat_strafe_side = 1.0 if randf() < 0.5 else -1.0
            combat_strafe_timer = randf_range(0.65, 1.25)
        var to_target := direction.normalized()
        var strafe_direction := Vector3(-to_target.z, 0.0, to_target.x) * combat_strafe_side
        velocity.x = strafe_direction.x * speed * 0.28
        velocity.z = strafe_direction.z * speed * 0.28
        turn_towards(target.global_position, delta)
        if attack_timer <= 0.0 and direction.length() <= 2.2 and target.has_method("take_damage"):
            target.take_damage(8, team, bot_name, "body", self)
            attack_timer = attack_interval * randf_range(0.88, 1.16)
    if not is_on_floor():
        velocity.y -= 9.8 * delta
    move_and_slide()

func patrol(delta: float):
    patrol_pause = maxf(patrol_pause - delta, 0.0)
    if patrol_waiting:
        velocity.x = 0.0
        velocity.z = 0.0
        if patrol_pause <= 0.0:
            patrol_waiting = false
        return

    var to_point = patrol_point - global_position
    to_point.y = 0.0
    if patrol_point == Vector3.ZERO or to_point.length() < 0.8:
        velocity.x = 0.0
        velocity.z = 0.0
        var angle = randf() * TAU
        var radius = randf_range(3.0, patrol_radius)
        patrol_point = spawn_position + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
        patrol_point.y = global_position.y
        patrol_waiting = true
        patrol_pause = randf_range(patrol_pause_min, patrol_pause_max)
        return

    var walk_direction: Vector3 = get_obstacle_avoidance(to_point.normalized())
    velocity.x = walk_direction.x * speed * patrol_speed_scale
    velocity.z = walk_direction.z * speed * patrol_speed_scale
    turn_towards(global_position + walk_direction, delta)


func turn_towards(target_position: Vector3, delta: float) -> void:
    var flat_direction := target_position - global_position
    flat_direction.y = 0.0
    if flat_direction.length_squared() < 0.001:
        return
    var target_yaw := atan2(-flat_direction.x, -flat_direction.z)
    rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * 8.0, 0.0, 1.0))


func get_obstacle_avoidance(direction: Vector3) -> Vector3:
    var desired := direction
    desired.y = 0.0
    if desired.length_squared() < 0.001:
        return Vector3.ZERO
    desired = desired.normalized()
    if avoidance_check_timer > 0.0 and cached_avoidance_input.dot(desired) > 0.92:
        return cached_avoidance_direction

    var result := desired
    var space := get_world_3d().direct_space_state
    var origin := global_position + Vector3.UP * 0.8
    var query := PhysicsRayQueryParameters3D.create(origin, origin + desired * 1.5)
    query.exclude = [get_rid()]
    query.collision_mask = 1
    var hit := space.intersect_ray(query)
    if hit.is_empty():
        avoidance_side = 0.0
    else:
        var side := Vector3(-desired.z, 0.0, desired.x)
        var left_clear := _is_bot_direction_clear(origin, side)
        var right_clear := _is_bot_direction_clear(origin, -side)
        if left_clear and right_clear:
            if is_zero_approx(avoidance_side):
                avoidance_side = 1.0 if randf() < 0.5 else -1.0
            result = (desired + side * avoidance_side * 0.85).normalized()
        elif left_clear:
            avoidance_side = 1.0
            result = (desired + side * 0.85).normalized()
        elif right_clear:
            avoidance_side = -1.0
            result = (desired - side * 0.85).normalized()

    cached_avoidance_input = desired
    cached_avoidance_direction = result
    avoidance_check_timer = 0.12
    return result

func _is_bot_direction_clear(origin: Vector3, direction: Vector3) -> bool:
    var query := PhysicsRayQueryParameters3D.create(origin, origin + direction.normalized() * 1.25)
    query.exclude = [get_rid()]
    query.collision_mask = 1
    return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func choose_cover(target: Node3D):
    var best_cover: Node3D = null
    var best_score := INF
    var away_from_target := global_position - target.global_position
    away_from_target.y = 0.0
    if away_from_target.length_squared() < 0.01:
        away_from_target = Vector3.RIGHT
    away_from_target = away_from_target.normalized()

    for cover in cached_cover_nodes:
        if not is_instance_valid(cover) or not cover is Node3D:
            continue
        var cover_node := cover as Node3D
        var offset := cover_node.global_position - global_position
        offset.y = 0.0
        var distance := offset.length()
        if distance < 0.5 or distance > 13.0:
            continue

        # Prefer cover that lies away from the opponent, not between the bot and target.
        var away_alignment := offset.normalized().dot(away_from_target)
        var side_penalty := (1.0 - away_alignment) * 3.0
        var score := distance + side_penalty
        if score < best_score:
            best_score = score
            best_cover = cover_node

    if is_instance_valid(best_cover):
        cover_target = best_cover
        cover_position = best_cover.global_position + away_from_target * 2.0
        cover_position.y = global_position.y
        cover_timer = 4.0
    else:
        cover_target = null
        cover_timer = 0.0


func find_target():
    var group_name = "red_team" if team == "blue" else "blue_team"
    var candidates = get_tree().get_nodes_in_group(group_name)
    var nearest = null
    var nearest_distance = INF
    for candidate in candidates:
        if candidate == self or not is_instance_valid(candidate):
            continue
        if candidate is CharacterBody3D and candidate.get("is_alive") == false:
            continue
        var distance = global_position.distance_to(candidate.global_position)
        if distance < nearest_distance:
            nearest_distance = distance
            nearest = candidate
    return nearest

func take_damage(amount, attacker_team = "blue", attacker_name = "Игрок", hit_zone = "body", attacker = null) -> bool:
    if attacker_team == team or respawn_queued:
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
    health -= int(ceil(incoming))
    needs_cover = true
    if is_instance_valid(attacker) and attacker is Node3D:
        last_attacker = attacker as Node3D
        cached_target = last_attacker
        target_scan_timer = randf_range(1.0, 1.4)
        cover_target = null
        cover_timer = 0.0
        cover_check_timer = 0.0
    var visual = get_node_or_null("PlayerVisual")
    var torso = visual.get_node_or_null("Torso") if visual else null
    if torso and health > 0:
        var hit_tween = create_tween()
        hit_tween.tween_property(torso, "rotation:x", -0.16, 0.06)
        hit_tween.tween_property(torso, "rotation:x", 0.0, 0.16)
    var hit_head = visual.get_node_or_null("Head") if visual else null
    if hit_head and health > 0:
        var head_tween = create_tween()
        head_tween.tween_property(hit_head, "rotation:z", 0.12, 0.05)
        head_tween.tween_property(hit_head, "rotation:z", 0.0, 0.14)
    if health <= 0:
        respawn_queued = true
        var manager = get_parent()
        if manager and manager.has_method("register_kill"):
            manager.register_kill(attacker_team, attacker_name)
        if attacker and is_instance_valid(attacker) and attacker.has_method("confirm_kill"):
            attacker.confirm_kill()
        if manager and manager.has_method("respawn_bot"):
            manager.respawn_bot(team, spawn_position)
        play_death_fall()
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
    sound.volume_db = -4.0
    sound.max_distance = 24.0
    sound.position = Vector3.ZERO
    add_child(sound)
    sound.finished.connect(sound.queue_free)
    sound.play()

func play_death_fall():
    set_physics_process(false)
    velocity = Vector3.ZERO
    var collision = get_node_or_null("CollisionShape3D")
    if collision:
        collision.set_deferred("disabled", true)
    var visual = get_node_or_null("PlayerVisual")
    if visual:
        var tween = create_tween()
        tween.set_parallel(true)
        tween.tween_property(visual, "rotation:z", PI / 2.0, 0.35)
        tween.tween_property(visual, "position:y", -0.55, 0.35)
    await get_tree().create_timer(1.0).timeout
    if is_instance_valid(self):
        queue_free()
