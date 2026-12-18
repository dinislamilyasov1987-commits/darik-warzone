
extends CharacterBody3D

var health = 100
var speed = 3.0
var target: Node3D
var attack_timer = 0.0

func _physics_process(delta):
    attack_timer = maxf(attack_timer - delta, 0.0)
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
            target.take_damage(8)
            attack_timer = 1.2

    if not is_on_floor():
        velocity.y -= 9.8 * delta

    move_and_slide()

func take_damage(amount):
    health -= amount
    if health <= 0:
        queue_free()
