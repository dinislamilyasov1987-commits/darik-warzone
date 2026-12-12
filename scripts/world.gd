
extends Node3D

var player

func _ready():
    create_environment()
    create_ground()
    create_walls()
    create_player()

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
    var ground = MeshInstance3D.new()
    var mesh = BoxMesh.new()
    mesh.size = Vector3(50, 1, 50)
    ground.mesh = mesh
    ground.position.y = -0.5

    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.25, 0.32, 0.25)
    ground.material_override = material
    add_child(ground)

func create_walls():
    for i in range(8):
        var wall = MeshInstance3D.new()
        var mesh = BoxMesh.new()
        mesh.size = Vector3(4, 3, 1)
        wall.mesh = mesh
        wall.position = Vector3(
            randf_range(-18, 18),
            1.5,
            randf_range(-18, 18)
        )

        var material = StandardMaterial3D.new()
        material.albedo_color = Color(0.35, 0.38, 0.4)
        wall.material_override = material
        add_child(wall)

func create_player():
    var body = CharacterBody3D.new()
    body.name = "Player"
    body.position = Vector3(0, 1, 0)
    add_child(body)
    player = body

    var mesh = MeshInstance3D.new()
    var capsule = CapsuleMesh.new()
    capsule.radius = 0.45
    capsule.height = 1.8
    mesh.mesh = capsule

    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.05, 0.25, 0.9)
    mesh.material_override = material
    body.add_child(mesh)

    var camera = Camera3D.new()
    camera.position = Vector3(0, 3, 6)
    camera.look_at(Vector3(0, 1, 0))
    body.add_child(camera)
    camera.current = true
