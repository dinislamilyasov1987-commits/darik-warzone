
extends Node3D

var player

var player

func _ready():
    randomize()
    create_environment()
    create_ground()
    create_player()
    create_bots()

    var hud = CanvasLayer.new()
    hud.name = "HUD"
    hud.set_script(load("res://scripts/hud.gd"))
    add_child(hud)

func create_environment():
    var env = WorldEnvironment.new()
    var environment = Environment.new()
    environment.background_mode = Environment.BG_SKY
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.65, 0.7, 0.8)
    environment.ambient_light_energy = 0.8
    env.environment = environment
    add_child(env)

    var light = DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-50, -30, 0)
    light.light_energy = 1.2
    add_child(light)

func create_ground():
    var ground = StaticBody3D.new()
    ground.position.y = -0.5
    add_child(ground)

    var mesh = BoxMesh.new()
    mesh.size = Vector3(50, 1, 50)

    var visual = MeshInstance3D.new()
    visual.mesh = mesh
    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.25, 0.32, 0.25)
    visual.material_override = material
    ground.add_child(visual)

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()
    shape.size = Vector3(50, 1, 50)
    collision.shape = shape
    ground.add_child(collision)

func create_player():
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(load("res://scripts/player.gd"))
    player.position = Vector3(0, 1, 0)
    add_child(player)

    add_character_body(player, Color(0.05, 0.25, 0.9))

    var camera = Camera3D.new()
    camera.position = Vector3(0, 3, 6)
    camera.look_at(Vector3(0, 1, 0))
    player.add_child(camera)
    camera.current = true

func create_bots():
    for i in range(5):
        var bot = CharacterBody3D.new()
        bot.name = "Enemy_" + str(i + 1)
        bot.set_script(load("res://scripts/bot.gd"))
        bot.position = Vector3(-8 + i * 4, 1, -10)
        bot.target = player
        add_child(bot)

        add_character_body(bot, Color(0.85, 0.08, 0.08))

func add_character_body(body, team_color):
    var visual = MeshInstance3D.new()
    var capsule = CapsuleMesh.new()
    capsule.radius = 0.45
    capsule.height = 1.8
    visual.mesh = capsule

    var material = StandardMaterial3D.new()
    material.albedo_color = team_color
    visual.material_override = material
    body.add_child(visual)

    var collision = CollisionShape3D.new()
    var shape = CapsuleShape3D.new()
    shape.radius = 0.45
    shape.height = 1.8
    collision.shape = shape
    body.add_child(collision)
