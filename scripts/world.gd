
func create_player():
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(load("res://scripts/player.gd"))
    player.position = Vector3(0, 1, 0)
    add_child(player)

    add_character_body(player, Color(0.05, 0.25, 0.9))

    var camera = Camera3D.new()
    camera.name = "Camera3D"
    camera.position = Vector3(0, 3, 6)
    camera.look_at(Vector3(0, 1, 0))
    player.add_child(camera)
    camera.current = true

    var controls = CanvasLayer.new()
    controls.name = "MobileControls"
    controls.set_script(load("res://scripts/mobile_controls.gd"))
    add_child(controls)

    controls.move_input.connect(player.set_mobile_direction)
    controls.fire_pressed.connect(player.mobile_shoot)
    controls.jump_pressed.connect(player.mobile_jump_pressed)
