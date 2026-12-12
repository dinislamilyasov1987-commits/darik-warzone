
extends Node3D

var damage = 25
var fire_rate = 0.3
var can_shoot = true

func shoot(camera):
    if not can_shoot:
        return

    can_shoot = false

    var space = get_world_3d().direct_space_state
    var origin = camera.global_position
    var end = origin + (-camera.global_transform.basis.z * 100)

    var query = PhysicsRayQueryParameters3D.create(origin, end)
    query.exclude = [get_parent().get_rid()]

    var result = space.intersect_ray(query)

    if result:
        var target = result.collider
        if target.has_method("take_damage"):
            target.take_damage(damage)

    await get_tree().create_timer(fire_rate).timeout
    can_shoot = true
