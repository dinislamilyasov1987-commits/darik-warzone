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

func _ready():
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

func _process(delta):
    var visual = get_node_or_null("PlayerVisual")
    if not visual:
        return
    var move_speed = Vector2(velocity.x, velocity.z).length()
    var moving = move_speed > 0.2
    var running = move_speed > speed * 0.78
    if moving:
        var gait_rate = 11.0 if running else 7.0
        gait_phase += delta * gait_rate * clampf(move_speed / maxf(speed, 0.1), 0.5, 1.4)
    var gait_amount = 0.62 if running else 0.38
    var swing = sin(gait_phase) * gait_amount if moving else 0.0
    head_scan_time += delta
    var head = visual.get_node_or_null("Head")
    var helmet = visual.get_node_or_null("Helmet")
    var head_turn = sin(head_scan_time * 0.85) * 0.16
    if head:
        head.rotation.y = head_turn
    if helmet:
        helmet.rotation.y = head_turn
    var rifle = visual.get_node_or_null("VisibleRifle")
    reload_cooldown -= delta
    if reload_cooldown <= 0.0 and reload_time <= 0.0 and not moving:
        reload_time = 0.9
        reload_cooldown = 6.5
    if reload_time > 0.0:
        reload_time = maxf(reload_time - delta, 0.0)
    var reload_blend = 0.0
    if reload_time > 0.0:
        reload_blend = sin((1.0 - reload_time / 0.9) * PI)
    if rifle:
        rifle.rotation.x = -0.22 * reload_blend
        rifle.position.y = 0.38 + 0.10 * reload_blend
    var left_arm = visual.get_node_or_null("LeftArmPivot")
    var right_arm = visual.get_node_or_null("RightArmPivot")
    if left_arm:
        left_arm.rotation.x = -0.18 * reload_blend
    if right_arm:
        right_arm.rotation.x = 0.28 * reload_blend
    var torso = visual.get_node_or_null("Torso")
    if torso:
        var side_speed = velocity.dot(global_transform.basis.x)
        torso.rotation.z = lerpf(torso.rotation.z, clampf(-side_speed / maxf(speed, 0.1), -1.0, 1.0) * 0.12, delta * 7.0)
    for side in ["Left", "Right"]:
        var sign_value = 1.0 if side == "Left" else -1.0
        var leg = visual.get_node_or_null(side + "LegPivot")
        var arm = visual.get_node_or_null(side + "ArmPivot")
        if leg:
            leg.rotation.x = swing * sign_value
        if arm:
            var arm_swing = -swing * sign_value * (0.72 if running else 0.48)
            var reload_pose = (-0.18 if side == "Left" else 0.28) * reload_blend
            arm.rotation.x = arm_swing + reload_pose
    var body_bob = 0.045 if running else 0.022
    visual.position.y = body_bob * absf(sin(gait_phase * 2.0)) if moving else move_toward(visual.position.y, 0.0, delta * 0.08)

func _physics_process(delta):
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
    target_scan_timer -= delta
    if target_scan_timer <= 0.0 or not is_instance_valid(cached_target):
        cached_target = find_target() as Node3D
        target_scan_timer = 0.30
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
        look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
    elif direction.length() > 2.0:
        direction = direction.normalized()
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
        look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
    else:
        velocity.x = 0
        velocity.z = 0
        if attack_timer <= 0.0 and target.has_method("take_damage"):
            target.take_damage(8, team, bot_name, "body", self)
            attack_timer = attack_interval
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

    var walk_direction = to_point.normalized()
    velocity.x = walk_direction.x * speed * patrol_speed_scale
    velocity.z = walk_direction.z * speed * patrol_speed_scale
    look_at(Vector3(patrol_point.x, global_position.y, patrol_point.z))


func choose_cover(target: Node3D):
    var covers = get_tree().get_nodes_in_group("bot_cover")
    var best_cover: Node3D = null
    var best_distance = INF
    for cover in covers:
        if not is_instance_valid(cover):
            continue
        var distance = global_position.distance_to(cover.global_position)
        if distance < best_distance and distance < 13.0:
            best_distance = distance
            best_cover = cover
    if best_cover:
        cover_target = best_cover
        var away_from_target = global_position - target.global_position
        away_from_target.y = 0
        if away_from_target.length() < 0.1:
            away_from_target = Vector3.RIGHT
        cover_position = best_cover.global_position + away_from_target.normalized() * 2.0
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
