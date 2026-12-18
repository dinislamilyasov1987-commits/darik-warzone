extends CharacterBody3D

var health = 100
var speed = 3.0
var team = "red"
var attack_timer = 0.0
var spawn_position = Vector3.ZERO
var respawn_queued = false

func _physics_process(delta):
    var manager = get_parent()
    if manager and manager.match_over:
        velocity = Vector3.ZERO
        return
    attack_timer = maxf(attack_timer - delta, 0.0)
    var target = find_target()
    if not is_instance_valid(target):
        return
    var direction = target.global_position - global_position
    direction.y = 0
    if direction.length() > 2.0:
        direction = direction.normalized()
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
        look_at(Vector3(target.global_position.x, global_position.y, target.global_position.z))
    else:
        velocity.x = 0
        velocity.z = 0
        if attack_timer <= 0.0 and target.has_method("take_damage"):
            target.take_damage(8, team)
            attack_timer = 1.2
    if not is_on_floor():
        velocity.y -= 9.8 * delta
    move_and_slide()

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

func take_damage(amount, attacker_team = "blue"):
    if attacker_team == team or respawn_queued:
        return
    health -= amount
    if health <= 0:
        respawn_queued = true
        var manager = get_parent()
        if manager and manager.has_method("register_kill"):
            manager.register_kill(attacker_team)
        if manager and manager.has_method("respawn_bot"):
            manager.respawn_bot(team, spawn_position)
        play_death_fall()

func play_death_fall():
    set_physics_process(false)
    velocity = Vector3.ZERO
    var collision = get_node_or_null("CollisionShape3D")
    if collision:
        collision.set_deferred("disabled", true)
    var visual = get_node_or_null("EnemyVisual")
    if visual:
        var tween = create_tween()
        tween.set_parallel(true)
        tween.tween_property(visual, "rotation:z", PI / 2.0, 0.35)
        tween.tween_property(visual, "position:y", -0.55, 0.35)
    await get_tree().create_timer(1.0).timeout
    if is_instance_valid(self):
        queue_free()
