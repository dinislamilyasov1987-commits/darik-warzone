
extends Node3D

var player: CharacterBody3D
var blue_score = 0
var red_score = 0
var match_time_left = 300.0
var match_over = false
var match_started = false
var intro_music_player: AudioStreamPlayer
var animated_grass: Array[Node3D] = []
var scenery_time = 0.0
var network_sync_timer := 0.0
var hud_update_timer := 0.0
var remote_players: Dictionary = {}
var voice_chat: Node
var player_stats: Dictionary = {}
var bot_name_counters := {"blue": 0, "red": 0}
var map_environment: Environment
var map_sky_material: ProceduralSkyMaterial
var map_sun_light: DirectionalLight3D


func play_intro_christmas_music():
    var notes = [
        [659.25, 0.55], [783.99, 0.55], [880.0, 0.75], [783.99, 0.55],
        [698.46, 0.55], [659.25, 0.75], [587.33, 0.65], [659.25, 0.95],
        [523.25, 0.55], [659.25, 0.55], [783.99, 0.75], [698.46, 0.55],
        [659.25, 0.65], [587.33, 0.65], [523.25, 1.0]
    ]
    var rate = 22050
    var bytes = PackedByteArray()
    for note in notes:
        var frequency: float = note[0]
        var duration: float = note[1]
        var count = int(rate * duration)
        var start = bytes.size()
        bytes.resize(start + count * 2)
        for i in range(count):
            var t = float(i) / rate
            var edge = minf(1.0, t / 0.035) * minf(1.0, (duration - t) / 0.16)
            var bell = sin(TAU * frequency * t) * 0.62
            bell += sin(TAU * frequency * 2.01 * t) * 0.20
            bell += sin(TAU * frequency * 3.98 * t) * 0.07
            var warm = sin(TAU * (frequency * 0.5) * t) * 0.11
            var sample = (bell + warm) * edge * 0.24
            bytes.encode_s16(start + i * 2, int(clamp(sample, -1.0, 1.0) * 32767.0))
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    intro_music_player = AudioStreamPlayer.new()
    intro_music_player.name = "ChristmasIntroMusic"
    intro_music_player.stream = stream
    intro_music_player.bus = "Music"
    intro_music_player.volume_db = -19.0
    add_child(intro_music_player)
    intro_music_player.play()
    intro_music_player.finished.connect(intro_music_player.queue_free)


func fade_intro_music():
    if is_instance_valid(intro_music_player) and intro_music_player.playing:
        var fade = create_tween()
        fade.tween_property(intro_music_player, "volume_db", -60.0, 1.8)
        fade.tween_callback(intro_music_player.queue_free)


func _ready():
    randomize()
    create_environment()
    create_ground()
    create_ocean()
    create_scenery()
    create_distant_hills()
    create_cover()
    create_industrial_details()
    create_enterable_building()
    create_map_lighting()
    create_bases()
    create_player()
    create_bots()
    create_allies()

    var hud = CanvasLayer.new()
    hud.name = "HUD"
    hud.set_script(load("res://scripts/hud.gd"))
    add_child(hud)
    hud.set_player(player)
    hud.set_match_manager(self)
    hud.set_voice_chat(voice_chat)
    var mobile_controls = get_node_or_null("MobileControls")
    if mobile_controls:
        mobile_controls.quit_match_pressed.connect(hud.show_quit_confirmation)
    play_intro_christmas_music()
    start_match_countdown()
    if multiplayer.has_multiplayer_peer():
        NetworkManager.player_connected.connect(_on_network_peer_connected)
        NetworkManager.player_disconnected.connect(_on_network_peer_disconnected)
        NetworkManager.connection_established.connect(_request_network_players)
        if not multiplayer.is_server():
            _request_network_players()


func start_match_countdown():
    var hud = get_node_or_null("HUD")
    if hud:
        hud.set_countdown("ПРИГОТОВЬТЕСЬ")
    await get_tree().create_timer(0.65).timeout
    for number in [3, 2, 1]:
        if not is_inside_tree():
            return
        if hud:
            hud.set_countdown(str(number))
        play_countdown_beep(number)
        await get_tree().create_timer(1.0).timeout
    if not is_inside_tree():
        return
    match_started = true
    fade_intro_music()
    if hud:
        hud.set_countdown("БОЙ!")
    play_countdown_beep(0)
    await get_tree().create_timer(0.9).timeout
    if is_instance_valid(hud):
        hud.set_countdown("")

func play_character_event_sound(frequency: float, duration: float, bright: bool = false):
    var rate = 22050
    var count = int(rate * duration)
    var bytes = PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var t = float(i) / rate
        var fade = pow(1.0 - float(i) / count, 1.7)
        var wave = sin(TAU * frequency * t) * 0.72
        if bright:
            wave += sin(TAU * frequency * 2.0 * t) * 0.20
        else:
            wave += sin(TAU * frequency * 0.5 * t) * 0.25
        bytes.encode_s16(i * 2, int(clamp(wave * fade * 0.35, -1.0, 1.0) * 32767.0))
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound = AudioStreamPlayer.new()
    sound.stream = stream
    sound.bus = "Effects"
    sound.volume_db = -7.0
    add_child(sound)
    sound.play()
    sound.finished.connect(sound.queue_free)


func play_fall_death_sound():
    var rate = 22050
    var duration = 0.48
    var count = int(rate * duration)
    var bytes = PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var t = float(i) / rate
        var progress = float(i) / count
        var frequency = lerpf(125.0, 42.0, progress)
        var fade = (1.0 - progress) * minf(1.0, t / 0.012)
        var wave = sin(TAU * frequency * t) * 0.62
        wave += sin(TAU * frequency * 1.7 * t) * 0.18
        bytes.encode_s16(i * 2, int(clamp(wave * fade * 0.48, -1.0, 1.0) * 32767.0))
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound = AudioStreamPlayer.new()
    sound.stream = stream
    sound.bus = "Effects"
    sound.volume_db = -3.0
    add_child(sound)
    sound.play()
    sound.finished.connect(sound.queue_free)


func play_countdown_beep(number: int):
    var frequency = 660.0 if number == 0 else 440.0 + float(3 - number) * 90.0
    var rate = 22050
    var duration = 0.18 if number != 0 else 0.42
    var count = int(rate * duration)
    var bytes = PackedByteArray()
    bytes.resize(count * 2)
    for i in range(count):
        var fade = 1.0 - float(i) / count
        var wave = sin(TAU * frequency * float(i) / rate) * fade
        bytes.encode_s16(i * 2, int(clamp(wave * 0.55, -1.0, 1.0) * 32767.0))
    var stream = AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = rate
    stream.stereo = false
    stream.data = bytes
    var sound = AudioStreamPlayer.new()
    sound.stream = stream
    sound.bus = "Effects"
    add_child(sound)
    sound.play()
    sound.finished.connect(sound.queue_free)

func _process(delta):
    _animate_scenery(delta)
    _process_network_sync(delta)
    _update_day_cycle()
    if not match_started or match_over:
        return
    match_time_left = maxf(match_time_left - delta, 0.0)
    if match_time_left <= 0.0:
        match_over = true
    # The HUD does not need a full scoreboard/statistics rebuild every rendered frame.
    hud_update_timer -= delta
    if hud_update_timer <= 0.0 or match_over:
        hud_update_timer = 0.25
        var hud = get_node_or_null("HUD")
        if hud:
            hud.set_match_state(blue_score, red_score, match_time_left, match_over, get_player_stats())

func _is_bot_in_team(team_name: String, nickname: String) -> bool:
    var group_name := "blue_team" if team_name == "blue" else "red_team"
    for actor in get_tree().get_nodes_in_group(group_name):
        if actor.get("bot_name") != null and str(actor.get("bot_name")) == nickname:
            return true
    return false


func register_kill(team_name: String, attacker_name: String = "Боец") -> void:
    if match_over:
        return
    if team_name == "blue":
        blue_score += 1
    else:
        red_score += 1
    var clean_name := attacker_name.strip_edges()
    if clean_name.is_empty():
        clean_name = "Боец"
    var is_bot := _is_bot_in_team(team_name, clean_name)
    var kind := "bot" if is_bot else "player"
    var stat_key := team_name + "|" + kind + "|" + clean_name
    if not player_stats.has(stat_key):
        player_stats[stat_key] = {"name": clean_name, "team": team_name, "kind": kind, "kills": 0, "deaths": 0}
    player_stats[stat_key]["kills"] = int(player_stats[stat_key]["kills"]) + 1


func register_death(team_name: String, victim_name: String = "Боец") -> void:
    var clean_name := victim_name.strip_edges()
    if clean_name.is_empty():
        clean_name = "Боец"
    var is_bot := _is_bot_in_team(team_name, clean_name)
    var kind := "bot" if is_bot else "player"
    var stat_key := team_name + "|" + kind + "|" + clean_name
    if not player_stats.has(stat_key):
        player_stats[stat_key] = {"name": clean_name, "team": team_name, "kind": kind, "kills": 0, "deaths": 0}
    player_stats[stat_key]["deaths"] = int(player_stats[stat_key].get("deaths", 0)) + 1


func _ensure_player_stat(team_name: String, nickname: String, kind: String = "player") -> void:
    var clean_name := nickname.strip_edges()
    if clean_name.is_empty():
        clean_name = "Боец"
    var stat_key := team_name + "|" + kind + "|" + clean_name
    if not player_stats.has(stat_key):
        player_stats[stat_key] = {"name": clean_name, "team": team_name, "kind": kind, "kills": 0, "deaths": 0}


func get_player_stats() -> Array:
    if is_instance_valid(player):
        _ensure_player_stat("blue", str(player.player_name), "player")
    for actor in get_tree().get_nodes_in_group("blue_team"):
        if actor != player and actor.get("bot_name") != null:
            _ensure_player_stat("blue", str(actor.get("bot_name")), "bot")
    for actor in get_tree().get_nodes_in_group("red_team"):
        if actor.get("bot_name") != null:
            _ensure_player_stat("red", str(actor.get("bot_name")), "bot")
    for peer_id in remote_players.keys():
        var remote = remote_players[peer_id]
        if is_instance_valid(remote):
            _ensure_player_stat(str(remote.get_meta("network_team", "red")), str(remote.get_meta("network_name", "Игрок %d" % int(peer_id))), "player")
    var result: Array = []
    for stat in player_stats.values():
        result.append(stat.duplicate(true))
    return result

func respawn_bot(team_name: String, spawn: Vector3, bot_name: String = ""):
    await get_tree().create_timer(3.0).timeout
    if match_over or not is_inside_tree():
        return
    spawn_bot(team_name, spawn, bot_name)
    play_character_event_sound(620.0, 0.22, true)

func create_bases():
    create_cover_piece(Vector3(-19, 0.15, 0), Vector3(5, 0.3, 8), Color(0.05, 0.22, 0.75))
    create_cover_piece(Vector3(19, 0.15, 0), Vector3(5, 0.3, 8), Color(0.75, 0.08, 0.06))

func create_environment():
    var env = WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY

    # Clear daytime sky for maximum visibility.
    var sky = Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.20, 0.38, 0.58)
    sky_material.sky_horizon_color = Color(0.72, 0.80, 0.86)
    sky_material.ground_bottom_color = Color(0.12, 0.15, 0.14)
    sky_material.ground_horizon_color = Color(0.38, 0.43, 0.42)
    sky_material.sun_angle_max = 18.0
    sky_material.sun_curve = 0.12
    sky.sky_material = sky_material
    environment.sky = sky
    map_sky_material = sky_material

    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.78, 0.82, 0.88)
    environment.ambient_light_energy = 1.0
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.tonemap_exposure = 1.05
    environment.tonemap_white = 1.15
    # Expensive screen-space effects are disabled on phones to keep frame time stable.
    var mobile_rendering := OS.has_feature("mobile")
    environment.ssao_enabled = not mobile_rendering
    environment.ssao_radius = 1.0
    environment.ssao_intensity = 0.8
    environment.glow_enabled = not mobile_rendering
    environment.glow_intensity = 0.25
    environment.glow_strength = 0.45
    environment.glow_bloom = 0.04
    environment.adjustment_enabled = true
    environment.adjustment_brightness = 1.02
    environment.adjustment_contrast = 1.08
    environment.adjustment_saturation = 1.12

    # Fog disabled: keep distant enemies and map details clearly visible.
    environment.fog_enabled = false
    env.environment = environment
    map_environment = environment
    add_child(env)

    var light = DirectionalLight3D.new()
    light.rotation_degrees = Vector3(-50, -30, 0)
    light.light_color = Color(1.0, 0.91, 0.78)
    light.light_energy = 1.2
    # Four-split directional shadows are costly on mobile GPUs.
    light.shadow_enabled = not mobile_rendering
    light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    light.shadow_bias = 0.06
    map_sun_light = light
    add_child(light)


func _update_day_cycle() -> void:
    if map_environment == null or map_sky_material == null or map_sun_light == null:
        return

    # Keep the map in bright daytime; disable the evening/night transition.
    map_sky_material.sky_top_color = Color(0.20, 0.38, 0.58)
    map_sky_material.sky_horizon_color = Color(0.72, 0.80, 0.86)
    map_sky_material.ground_bottom_color = Color(0.12, 0.15, 0.14)
    map_sky_material.ground_horizon_color = Color(0.38, 0.43, 0.42)

    map_environment.ambient_light_color = Color(0.78, 0.82, 0.88)
    map_environment.ambient_light_energy = 1.0
    map_environment.fog_enabled = false

    map_sun_light.light_color = Color(1.0, 0.91, 0.78)
    map_sun_light.light_energy = 1.2


func create_ground():
    var ground = StaticBody3D.new()
    ground.position.y = -0.5
    add_child(ground)

    var mesh = BoxMesh.new()
    mesh.size = Vector3(50, 1, 50)

    var visual = MeshInstance3D.new()
    visual.mesh = mesh
    var ground_shader := Shader.new()
    ground_shader.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

float hash_noise(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 local_uv = fract(p);
    local_uv = local_uv * local_uv * (3.0 - 2.0 * local_uv);
    float a = hash_noise(cell);
    float b = hash_noise(cell + vec2(1.0, 0.0));
    float c = hash_noise(cell + vec2(0.0, 1.0));
    float d = hash_noise(cell + vec2(1.0, 1.0));
    return mix(mix(a, b, local_uv.x), mix(c, d, local_uv.x), local_uv.y);
}

void fragment() {
    vec2 detail_uv = UV * 52.0;
    float broad = value_noise(detail_uv * 0.16);
    float grain = value_noise(detail_uv * 2.8);
    float fine_grain = hash_noise(floor(detail_uv * 18.0));
    float variation = (broad - 0.5) * 0.16 + (grain - 0.5) * 0.075 + (fine_grain - 0.5) * 0.025;
    vec3 earth = vec3(0.235, 0.285, 0.225);
    ALBEDO = clamp(earth + vec3(variation, variation * 1.02, variation * 0.82), vec3(0.0), vec3(1.0));
    ROUGHNESS = 0.94;
    METALLIC = 0.0;
}
"""
    var ground_material := ShaderMaterial.new()
    ground_material.shader = ground_shader
    visual.material_override = ground_material
    ground.add_child(visual)

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()
    shape.size = Vector3(50, 1, 50)
    collision.shape = shape
    ground.add_child(collision)



func create_weather_effects() -> void:
    # Clear weather: no rain, lightning, thunder or visibility-reducing effects.
    pass



func create_ocean():
    var ocean := MeshInstance3D.new()
    ocean.name = "SurroundingOcean"
    var water_mesh := PlaneMesh.new()
    water_mesh.size = Vector2(500.0, 500.0)
    water_mesh.subdivide_width = 48
    water_mesh.subdivide_depth = 48
    ocean.mesh = water_mesh
    ocean.position = Vector3(0.0, -0.72, 0.0)

    var water_shader := Shader.new()
    water_shader.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.025, 0.19, 0.29, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.055, 0.34, 0.42, 1.0);

void vertex() {
    float wave_a = sin(VERTEX.x * 0.10 + TIME * 0.8) * 0.035;
    float wave_b = cos(VERTEX.z * 0.13 + TIME * 0.65) * 0.025;
    VERTEX.y += wave_a + wave_b;
}

void fragment() {
    float wave = sin(UV.x * 95.0 + TIME * 0.7) * cos(UV.y * 78.0 - TIME * 0.55);
    float highlight = smoothstep(0.72, 0.98, wave) * 0.16;
    vec3 water = mix(deep_color.rgb, shallow_color.rgb, clamp(0.35 + wave * 0.12, 0.0, 1.0));
    ALBEDO = water + vec3(highlight * 0.55, highlight * 0.75, highlight);
    ROUGHNESS = 0.24;
    METALLIC = 0.12;
}
"""
    var water_material := ShaderMaterial.new()
    water_material.shader = water_shader
    ocean.material_override = water_material
    add_child(ocean)


func create_scenery():
    # Decorative low-poly rocks and grass add detail around the map edges.
    var rock_material = StandardMaterial3D.new()
    rock_material.albedo_color = Color(0.30, 0.32, 0.30)
    rock_material.roughness = 1.0
    var grass_material = StandardMaterial3D.new()
    grass_material.albedo_color = Color(0.19, 0.27, 0.16)
    grass_material.roughness = 1.0

    var rock_positions = [
        Vector3(-23, -0.05, -20), Vector3(-19, -0.12, -22),
        Vector3(-8, -0.08, -22), Vector3(5, -0.10, -22),
        Vector3(18, -0.05, -21), Vector3(23, -0.10, -14),
        Vector3(-23, -0.08, 12), Vector3(-21, -0.10, 20),
        Vector3(-12, -0.08, 22), Vector3(1, -0.10, 22),
        Vector3(14, -0.06, 21), Vector3(22, -0.10, 17)
    ]
    for i in range(rock_positions.size()):
        var rock = MeshInstance3D.new()
        rock.name = "SceneryRock" + str(i)
        var rock_mesh = SphereMesh.new()
        rock_mesh.radius = 1.0
        rock_mesh.height = 1.4
        rock.mesh = rock_mesh
        rock.position = rock_positions[i]
        rock.scale = Vector3(1.0 + float(i % 3) * 0.25, 0.45 + float(i % 2) * 0.18, 0.75)
        rock.rotation.y = float(i) * 0.71
        rock.material_override = rock_material
        add_child(rock)

    var grass_positions = [
        Vector3(-22, 0.02, -10), Vector3(-20, 0.02, 14),
        Vector3(-12, 0.02, -20), Vector3(-4, 0.02, 20),
        Vector3(8, 0.02, -20), Vector3(12, 0.02, 19),
        Vector3(20, 0.02, -8), Vector3(22, 0.02, 8)
    ]
    for i in range(grass_positions.size()):
        for blade in range(3):
            var tuft = MeshInstance3D.new()
            tuft.name = "GrassTuft" + str(i) + "_" + str(blade)
            var blade_mesh = BoxMesh.new()
            blade_mesh.size = Vector3(0.07, 0.34, 0.07)
            tuft.mesh = blade_mesh
            tuft.position = grass_positions[i] + Vector3(float(blade - 1) * 0.12, 0.17, float(blade % 2) * 0.08)
            tuft.rotation.z = float(blade - 1) * 0.22
            tuft.material_override = grass_material
            tuft.set_meta("base_rotation", tuft.rotation.z)
            tuft.set_meta("sway_phase", float(i) * 0.83 + float(blade) * 0.47)
            animated_grass.append(tuft)
            add_child(tuft)


    # Low-poly shrubs add natural cover at the outer edges without cluttering combat lanes.
    var shrub_mesh = SphereMesh.new()
    shrub_mesh.radial_segments = 8
    shrub_mesh.rings = 4
    var shrub_material = StandardMaterial3D.new()
    shrub_material.albedo_color = Color(0.13, 0.20, 0.12)
    shrub_material.roughness = 1.0
    var shrub_positions = [
        Vector3(-22.0, 0.25, -16.0), Vector3(-23.0, 0.25, 2.0),
        Vector3(-20.5, 0.25, 17.0), Vector3(-7.0, 0.25, 23.0),
        Vector3(8.0, 0.25, 23.0), Vector3(21.5, 0.25, 16.0),
        Vector3(23.0, 0.25, -3.0), Vector3(20.5, 0.25, -17.0)
    ]
    for i in range(shrub_positions.size()):
        for clump in range(3):
            var shrub = MeshInstance3D.new()
            shrub.name = "MapShrub" + str(i) + "_" + str(clump)
            shrub.mesh = shrub_mesh
            shrub.position = shrub_positions[i] + Vector3(float(clump - 1) * 0.48, float(clump % 2) * 0.08, float(clump % 2) * 0.28)
            shrub.scale = Vector3(0.62, 0.48, 0.58) * (1.0 + float((i + clump) % 3) * 0.12)
            shrub.material_override = shrub_material
            add_child(shrub)

    # Small weathered concrete fragments are decorative and stay outside main routes.
    var debris_material = StandardMaterial3D.new()
    debris_material.albedo_color = Color(0.31, 0.33, 0.31)
    debris_material.roughness = 1.0
    var debris_positions = [
        Vector3(-22.5, -0.22, -7.0), Vector3(-21.0, -0.22, 8.5),
        Vector3(-11.0, -0.22, 22.5), Vector3(11.0, -0.22, -22.5),
        Vector3(22.0, -0.22, 7.0), Vector3(21.5, -0.22, -10.0)
    ]
    for i in range(debris_positions.size()):
        var debris = MeshInstance3D.new()
        debris.name = "ConcreteDebris" + str(i)
        var debris_mesh = BoxMesh.new()
        debris_mesh.size = Vector3(0.45 + float(i % 2) * 0.25, 0.28, 0.38 + float(i % 3) * 0.12)
        debris.mesh = debris_mesh
        debris.position = debris_positions[i]
        debris.rotation.y = float(i) * 0.63
        debris.rotation.z = float(i % 2) * 0.16
        debris.material_override = debris_material
        add_child(debris)


func _animate_scenery(delta: float):
    scenery_time += delta
    for tuft in animated_grass:
        if is_instance_valid(tuft):
            var base_rotation: float = float(tuft.get_meta("base_rotation", 0.0))
            var phase: float = float(tuft.get_meta("sway_phase", 0.0))
            tuft.rotation.z = base_rotation + sin(scenery_time * 1.5 + phase) * 0.075


func create_distant_hills():
    # Soft low-poly hills sit beyond the playable area and are visual-only.
    var hill_colors = [
        Color(0.20, 0.27, 0.27),
        Color(0.24, 0.30, 0.29),
        Color(0.18, 0.24, 0.25),
        Color(0.28, 0.31, 0.29)
    ]
    var hill_positions = [
        Vector3(-29, -1.0, -31), Vector3(-15, -1.4, -35),
        Vector3(2, -1.2, -36), Vector3(20, -1.0, -33),
        Vector3(31, -1.3, -20), Vector3(-32, -1.2, 8),
        Vector3(31, -1.1, 13)
    ]
    for i in range(hill_positions.size()):
        var hill = MeshInstance3D.new()
        hill.name = "DistantHill" + str(i)
        var hill_mesh = SphereMesh.new()
        hill_mesh.radial_segments = 8
        hill_mesh.rings = 4
        hill.mesh = hill_mesh
        hill.position = hill_positions[i]
        hill.scale = Vector3(7.0 + float(i % 3) * 1.8, 3.2 + float(i % 2), 5.0)
        hill.rotation.y = float(i) * 0.61
        var hill_material = StandardMaterial3D.new()
        hill_material.albedo_color = hill_colors[i % hill_colors.size()]
        hill_material.roughness = 1.0
        hill.material_override = hill_material
        add_child(hill)


func create_industrial_details():
    # Industrial combat zone: containers and crates sit on the outer flanks,
    # keeping the central sightlines and both team spawn areas open.
    create_container(Vector3(-18.0, 0.0, -12.0), Color(0.20, 0.27, 0.29), Color(0.78, 0.48, 0.12), "A-07")
    create_container(Vector3(18.0, 0.0, 12.0), Color(0.31, 0.19, 0.16), Color(0.76, 0.16, 0.10), "B-12")

    # Small stacks of supply crates create extra flank cover.
    create_cover_piece(Vector3(-12.5, 0.62, 15.0), Vector3(1.45, 1.24, 1.35), Color(0.27, 0.30, 0.22))
    create_cover_piece(Vector3(12.5, 0.62, -15.0), Vector3(1.45, 1.24, 1.35), Color(0.27, 0.30, 0.22))
    add_box_part(self, "BlueSideCrateStrap", Vector3(-12.5, 1.28, 15.0), Vector3(0.92, 0.08, 1.40), Color(0.12, 0.15, 0.12))
    add_box_part(self, "RedSideCrateStrap", Vector3(12.5, 1.28, -15.0), Vector3(0.92, 0.08, 1.40), Color(0.12, 0.15, 0.12))

    # Weathered fuel drums are visual landmarks beside the outer cover.
    create_barrel(Vector3(-21.0, 0.0, -10.0), Color(0.36, 0.25, 0.12))
    create_barrel(Vector3(-15.0, 0.0, 17.0), Color(0.30, 0.32, 0.29))
    create_barrel(Vector3(21.0, 0.0, 10.0), Color(0.36, 0.25, 0.12))
    create_barrel(Vector3(15.0, 0.0, -17.0), Color(0.30, 0.32, 0.29))

    # Abandoned vehicles decorate the outer lanes without blocking team spawns.
    create_abandoned_vehicle(Vector3(-20.5, 0.0, 7.5), Color(0.25, 0.30, 0.25), false)
    create_abandoned_vehicle(Vector3(20.5, 0.0, -7.5), Color(0.30, 0.25, 0.20), true)
    create_map_defenses()

    # Faded lane markings make the central route read more clearly.
    var road_material = Color(0.43, 0.43, 0.35)
    for mark_index in range(7):
        var mark_z := -15.0 + float(mark_index) * 5.0
        add_box_part(self, "RoadDash" + str(mark_index), Vector3(0.0, 0.012, mark_z), Vector3(0.16, 0.018, 2.0), road_material)
    # Yellow-black warning paint near the two container approaches.
    for side in [-1.0, 1.0]:
        for stripe_index in range(3):
            var stripe_x: float = float(side) * (15.2 + float(stripe_index) * 0.42)
            add_box_part(self, "WarningStripe", Vector3(stripe_x, 0.014, side * 12.0), Vector3(0.20, 0.02, 1.8), Color(0.72, 0.52, 0.16))


func create_map_lighting() -> void:
    var pole_positions := [
        Vector3(-22.0, 0.0, -2.0),
        Vector3(22.0, 0.0, 2.0),
        Vector3(0.0, 0.0, 22.0)
    ]
    for index in range(pole_positions.size()):
        var pole_pos: Vector3 = pole_positions[index]
        add_box_part(self, "FloodlightPole%d" % index, pole_pos + Vector3(0.0, 2.7, 0.0), Vector3(0.18, 5.4, 0.18), Color(0.16, 0.19, 0.19))
        add_box_part(self, "FloodlightArm%d" % index, pole_pos + Vector3(0.0, 5.25, -0.42), Vector3(0.18, 0.16, 0.95), Color(0.18, 0.21, 0.20))
        add_box_part(self, "FloodlightHead%d" % index, pole_pos + Vector3(0.0, 5.18, -0.78), Vector3(0.82, 0.42, 0.20), Color(0.24, 0.28, 0.27))
        add_box_part(self, "FloodlightLens%d" % index, pole_pos + Vector3(0.0, 5.18, -0.895), Vector3(0.62, 0.25, 0.025), Color(0.78, 0.83, 0.70))

        var lamp := OmniLight3D.new()
        lamp.name = "MapFloodlight%d" % index
        lamp.position = pole_pos + Vector3(0.0, 4.95, -0.95)
        lamp.light_color = Color(0.78, 0.86, 1.0)
        lamp.light_energy = 1.15
        lamp.omni_range = 13.0
        lamp.shadow_enabled = false
        add_child(lamp)

    # Warm entrance light makes the service building readable at night.
    var entrance_light := SpotLight3D.new()
    entrance_light.name = "BuildingEntranceLight"
    entrance_light.position = Vector3(-7.0, 2.65, -14.45)
    entrance_light.rotation_degrees = Vector3(-48.0, 0.0, 0.0)
    entrance_light.light_color = Color(1.0, 0.72, 0.42)
    entrance_light.light_energy = 1.6
    entrance_light.spot_range = 9.0
    entrance_light.spot_angle = 52.0
    entrance_light.shadow_enabled = false
    add_child(entrance_light)

    # Small illuminated warning beacons on the side checkpoints.
    for side in [-1.0, 1.0]:
        var beacon := OmniLight3D.new()
        beacon.name = "CheckpointBeacon"
        beacon.position = Vector3(side * 14.0, 1.65, -side * 2.8)
        beacon.light_color = Color(1.0, 0.58, 0.22) if side < 0.0 else Color(0.30, 0.58, 1.0)
        beacon.light_energy = 0.75
        beacon.omni_range = 4.5
        beacon.shadow_enabled = false
        add_child(beacon)


func create_enterable_building() -> void:
    # A compact, enterable two-room service building on the left flank.
    var building := StaticBody3D.new()
    building.name = "EnterableServiceBuilding"
    building.position = Vector3(-7.0, 0.0, -18.0)
    add_child(building)

    var concrete := Color(0.30, 0.33, 0.32)
    var dark_concrete := Color(0.19, 0.22, 0.22)
    var trim := Color(0.72, 0.48, 0.18)
    var floor_mesh := BoxMesh.new()
    floor_mesh.size = Vector3(8.5, 0.16, 7.0)
    var floor_visual := MeshInstance3D.new()
    floor_visual.name = "InteriorFloor"
    floor_visual.mesh = floor_mesh
    floor_visual.position = Vector3(0.0, 0.02, 0.0)
    var floor_material := StandardMaterial3D.new()
    floor_material.albedo_color = dark_concrete
    floor_material.roughness = 0.96
    floor_visual.material_override = floor_material
    building.add_child(floor_visual)
    var floor_collision := CollisionShape3D.new()
    var floor_shape := BoxShape3D.new()
    floor_shape.size = floor_mesh.size
    floor_collision.shape = floor_shape
    floor_collision.position = floor_visual.position
    building.add_child(floor_collision)

    # Back and side walls; the front is split to leave a wide doorway.
    _add_building_wall(building, "BackWall", Vector3(0.0, 1.5, -3.38), Vector3(8.5, 3.0, 0.28), concrete)
    _add_building_wall(building, "LeftWall", Vector3(-4.12, 1.5, 0.0), Vector3(0.28, 3.0, 6.8), concrete)
    _add_building_wall(building, "RightWall", Vector3(4.12, 1.5, 0.0), Vector3(0.28, 3.0, 6.8), concrete)
    _add_building_wall(building, "FrontLeftWall", Vector3(-3.0, 1.5, 3.38), Vector3(2.5, 3.0, 0.28), concrete)
    _add_building_wall(building, "FrontRightWall", Vector3(3.0, 1.5, 3.38), Vector3(2.5, 3.0, 0.28), concrete)
    _add_building_wall(building, "DoorLintel", Vector3(0.0, 2.72, 3.38), Vector3(3.5, 0.55, 0.28), dark_concrete)

    # A partial roof leaves the entrance and front room visible from above.
    _add_building_wall(building, "RearRoof", Vector3(0.0, 3.12, -1.72), Vector3(8.35, 0.18, 3.25), dark_concrete)
    _add_building_wall(building, "InteriorDivider", Vector3(0.0, 1.15, -1.0), Vector3(0.18, 2.3, 2.1), dark_concrete)

    # Industrial trim and a clearly marked entrance.
    add_box_part(building, "DoorLeftTrim", Vector3(-1.32, 1.35, 3.22), Vector3(0.10, 2.7, 0.10), trim)
    add_box_part(building, "DoorRightTrim", Vector3(1.32, 1.35, 3.22), Vector3(0.10, 2.7, 0.10), trim)
    add_box_part(building, "BuildingSign", Vector3(0.0, 2.42, 3.18), Vector3(1.45, 0.34, 0.08), trim)
    add_box_part(building, "WindowFrameLeft", Vector3(-4.0, 1.95, -0.75), Vector3(0.10, 0.85, 1.55), trim)
    add_box_part(building, "WindowFrameRight", Vector3(4.0, 1.95, -0.75), Vector3(0.10, 0.85, 1.55), trim)

    # Ground-floor cover, storage shelves and a small control desk.
    _add_building_prop(building, "SupplyCrateA", Vector3(-2.75, 0.48, 0.55), Vector3(1.0, 0.96, 0.95), Color(0.27, 0.31, 0.23))
    _add_building_prop(building, "SupplyCrateB", Vector3(-2.55, 0.48, -0.75), Vector3(0.85, 0.96, 0.85), Color(0.32, 0.29, 0.20))
    _add_building_prop(building, "ControlDesk", Vector3(1.15, 0.58, -2.55), Vector3(1.8, 1.16, 0.72), Color(0.16, 0.20, 0.20))
    _add_building_prop(building, "StorageCabinet", Vector3(3.35, 0.85, -2.55), Vector3(0.55, 1.7, 0.75), Color(0.24, 0.27, 0.26))
    add_box_part(building, "DeskScreen", Vector3(1.15, 1.22, -2.78), Vector3(0.72, 0.42, 0.06), Color(0.07, 0.22, 0.25))
    add_box_part(building, "DeskScreenGlow", Vector3(1.15, 1.22, -2.815), Vector3(0.58, 0.28, 0.012), Color(0.10, 0.48, 0.52))

    # Raised open mezzanine on the front half, with walkable steps.
    _add_building_prop(building, "UpperFloorPlatform", Vector3(2.05, 1.62, 1.48), Vector3(3.9, 0.22, 3.55), dark_concrete)
    for step_index in range(8):
        var step_y: float = 0.20 + float(step_index) * 0.19
        var step_z: float = 2.92 - float(step_index) * 0.34
        _add_building_prop(building, "StairStep" + str(step_index + 1), Vector3(2.95, step_y, step_z), Vector3(0.92, 0.22, 0.48), Color(0.28, 0.31, 0.30))
    add_box_part(building, "UpperRailLeft", Vector3(2.42, 1.95, 1.45), Vector3(0.09, 0.62, 3.25), trim)
    add_box_part(building, "UpperRailBack", Vector3(2.95, 1.95, -0.24), Vector3(1.85, 0.62, 0.09), trim)
    _add_building_prop(building, "UpperAmmoCrate", Vector3(3.15, 2.12, 1.25), Vector3(0.78, 0.78, 0.78), Color(0.25, 0.30, 0.22))
    _add_building_prop(building, "UpperStorageBox", Vector3(1.05, 2.00, 2.35), Vector3(0.9, 0.54, 0.72), Color(0.34, 0.29, 0.19))

    var lamp := OmniLight3D.new()
    lamp.name = "InteriorLamp"
    lamp.position = Vector3(0.0, 2.55, 0.0)
    lamp.light_color = Color(1.0, 0.78, 0.48)
    lamp.light_energy = 0.65
    lamp.omni_range = 6.0
    building.add_child(lamp)


func _add_building_prop(parent: Node3D, prop_name: String, local_pos: Vector3, prop_size: Vector3, prop_color: Color) -> void:
    var prop := StaticBody3D.new()
    prop.name = prop_name
    prop.position = local_pos
    parent.add_child(prop)
    var mesh := BoxMesh.new()
    mesh.size = prop_size
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = prop_color
    material.roughness = 0.88
    visual.material_override = material
    prop.add_child(visual)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = prop_size
    collision.shape = shape
    prop.add_child(collision)


func _add_building_wall(parent: Node3D, wall_name: String, local_pos: Vector3, wall_size: Vector3, wall_color: Color) -> void:
    var wall := StaticBody3D.new()
    wall.name = wall_name
    wall.position = local_pos
    parent.add_child(wall)
    var mesh := BoxMesh.new()
    mesh.size = wall_size
    var visual := MeshInstance3D.new()
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = wall_color
    material.roughness = 0.92
    visual.material_override = material
    wall.add_child(visual)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = wall_size
    collision.shape = shape
    wall.add_child(collision)


func create_container(pos: Vector3, container_color: Color, accent_color: Color, code: String) -> void:
    var size := Vector3(4.6, 2.4, 1.9)
    create_cover_piece(pos + Vector3(0.0, size.y * 0.5, 0.0), size, container_color)
    var container := get_child(get_child_count() - 1) as StaticBody3D
    container.name = "CargoContainer_" + code.replace("-", "_")

    var rib_color := container_color.darkened(0.22)
    for rib_index in range(11):
        var rib_x := -2.05 + float(rib_index) * 0.41
        add_box_part(container, "VerticalRib", Vector3(rib_x, 0.0, -0.965), Vector3(0.055, 2.18, 0.045), rib_color)
        add_box_part(container, "VerticalRibBack", Vector3(rib_x, 0.0, 0.965), Vector3(0.055, 2.18, 0.045), rib_color)

    # Reinforced corner posts and a simple identification panel.
    for corner_x in [-2.18, 2.18]:
        for corner_z in [-0.98, 0.98]:
            add_box_part(container, "CornerPost", Vector3(corner_x, 0.0, corner_z), Vector3(0.13, 2.35, 0.13), accent_color.darkened(0.28))
    add_box_part(container, "ContainerIDPlate", Vector3(0.0, 0.58, -0.995), Vector3(0.72, 0.28, 0.035), accent_color)
    add_box_part(container, "ContainerBottomRail", Vector3(0.0, -1.12, -0.99), Vector3(4.35, 0.10, 0.07), rib_color)
    add_box_part(container, "ContainerTopRail", Vector3(0.0, 1.12, -0.99), Vector3(4.35, 0.10, 0.07), rib_color)


func create_map_defenses() -> void:
    var concrete := Color(0.34, 0.36, 0.34)
    var chipped := Color(0.22, 0.25, 0.24)
    var warning := Color(0.72, 0.48, 0.14)

    # Broken wall sections: gaps remain wide enough to move through.
    create_cover_piece(Vector3(-10.5, 0.78, -8.0), Vector3(2.8, 1.55, 0.48), concrete)
    create_cover_piece(Vector3(-7.0, 0.48, -8.0), Vector3(1.45, 0.95, 0.48), chipped)
    create_cover_piece(Vector3(10.5, 0.78, 8.0), Vector3(2.8, 1.55, 0.48), concrete)
    create_cover_piece(Vector3(7.0, 0.48, 8.0), Vector3(1.45, 0.95, 0.48), chipped)

    # Uneven broken tops and exposed concrete blocks.
    add_box_part(self, "BrokenWallCapA", Vector3(-11.1, 1.62, -8.0), Vector3(1.1, 0.16, 0.54), chipped)
    add_box_part(self, "BrokenWallCapB", Vector3(10.0, 1.60, 8.0), Vector3(1.0, 0.14, 0.54), chipped)
    add_box_part(self, "WallDebrisA", Vector3(-8.1, 0.18, -7.2), Vector3(0.9, 0.32, 0.72), concrete)
    add_box_part(self, "WallDebrisB", Vector3(8.0, 0.16, 8.8), Vector3(0.75, 0.28, 0.62), concrete)

    # Low concrete checkpoint barriers on the side routes.
    create_cover_piece(Vector3(-14.0, 0.48, 2.8), Vector3(3.0, 0.95, 0.72), concrete)
    create_cover_piece(Vector3(14.0, 0.48, -2.8), Vector3(3.0, 0.95, 0.72), concrete)
    add_box_part(self, "CheckpointStripeBlue", Vector3(-14.0, 0.98, 2.8), Vector3(2.7, 0.06, 0.74), warning)
    add_box_part(self, "CheckpointStripeRed", Vector3(14.0, 0.98, -2.8), Vector3(2.7, 0.06, 0.74), warning)

    # Short side barricades add cover without sealing the routes.
    create_cover_piece(Vector3(-5.0, 0.42, 15.5), Vector3(2.2, 0.82, 0.62), chipped)
    create_cover_piece(Vector3(5.0, 0.42, -15.5), Vector3(2.2, 0.82, 0.62), chipped)
    add_box_part(self, "BarricadeReflectorA", Vector3(-5.0, 0.86, 15.5), Vector3(1.7, 0.07, 0.65), warning)
    add_box_part(self, "BarricadeReflectorB", Vector3(5.0, 0.86, -15.5), Vector3(1.7, 0.07, 0.65), warning)


func create_abandoned_vehicle(pos: Vector3, paint: Color, truck: bool) -> void:
    var vehicle := Node3D.new()
    vehicle.name = "AbandonedMilitaryTruck" if truck else "AbandonedArmoredVehicle"
    vehicle.position = pos
    vehicle.rotation.y = -0.32 if truck else 0.24
    add_child(vehicle)

    var dark_metal := Color(0.12, 0.15, 0.14)
    var worn_paint := paint.darkened(0.22)
    var body_length: float = 4.4 if truck else 3.5
    var body_width: float = 1.9 if truck else 2.15
    var body_height: float = 1.05 if truck else 1.28

    add_box_part(vehicle, "LowerChassis", Vector3(0.0, 0.72, 0.0), Vector3(body_width, 0.42, body_length), dark_metal)
    add_box_part(vehicle, "MainBody", Vector3(0.0, 1.18, 0.0), Vector3(body_width, body_height, body_length * 0.78), paint)
    add_box_part(vehicle, "FrontArmor", Vector3(0.0, 1.20, -body_length * 0.40), Vector3(body_width * 0.92, 0.72, 0.22), worn_paint)

    if truck:
        add_box_part(vehicle, "CargoBed", Vector3(0.0, 1.52, body_length * 0.20), Vector3(body_width * 0.88, 0.75, body_length * 0.42), worn_paint)
        add_box_part(vehicle, "CabinRoof", Vector3(0.0, 2.35, -body_length * 0.25), Vector3(body_width * 0.92, 0.16, 1.45), dark_metal)
    else:
        add_box_part(vehicle, "TurretBase", Vector3(0.0, 1.98, 0.15), Vector3(1.35, 0.28, 1.45), dark_metal)
        add_box_part(vehicle, "Turret", Vector3(0.0, 2.22, 0.15), Vector3(1.12, 0.48, 1.0), worn_paint)
        add_box_part(vehicle, "Hatch", Vector3(0.0, 2.49, 0.15), Vector3(0.55, 0.08, 0.55), dark_metal)

    # Large dark wheels, slightly sunk into the ground for a weathered look.
    for side in [-1.0, 1.0]:
        for axle in range(3 if truck else 2):
            var z_pos: float = -body_length * 0.32 + float(axle) * body_length * 0.30
            var wheel := MeshInstance3D.new()
            wheel.name = "DamagedWheel"
            var wheel_mesh := CylinderMesh.new()
            wheel_mesh.top_radius = 0.43
            wheel_mesh.bottom_radius = 0.43
            wheel_mesh.height = 0.24
            wheel_mesh.radial_segments = 12
            wheel.mesh = wheel_mesh
            wheel.position = Vector3(side * (body_width * 0.52), 0.48, z_pos)
            wheel.rotation.z = PI / 2.0
            var wheel_material := StandardMaterial3D.new()
            wheel_material.albedo_color = dark_metal
            wheel_material.roughness = 1.0
            wheel.material_override = wheel_material
            vehicle.add_child(wheel)

    # Broken windows and faded warning markings.
    add_box_part(vehicle, "CrackedWindshield", Vector3(0.0, 1.72, -body_length * 0.34), Vector3(1.35, 0.38, 0.035), Color(0.08, 0.13, 0.14))
    add_box_part(vehicle, "WarningMark", Vector3(0.0, 0.88, -body_length * 0.405), Vector3(0.68, 0.10, 0.035), Color(0.72, 0.48, 0.16))


func create_barrel(pos: Vector3, barrel_color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = "IndustrialBarrel"
    body.position = pos + Vector3(0.0, 0.48, 0.0)
    add_child(body)

    var barrel_mesh := CylinderMesh.new()
    barrel_mesh.top_radius = 0.36
    barrel_mesh.bottom_radius = 0.36
    barrel_mesh.height = 0.96
    barrel_mesh.radial_segments = 12
    var visual := MeshInstance3D.new()
    visual.mesh = barrel_mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = barrel_color
    material.roughness = 0.88
    visual.material_override = material
    body.add_child(visual)

    var cap_material := StandardMaterial3D.new()
    cap_material.albedo_color = barrel_color.lightened(0.18)
    cap_material.metallic = 0.35
    cap_material.roughness = 0.55
    for cap_y in [-0.38, 0.38]:
        var cap := MeshInstance3D.new()
        var cap_mesh := CylinderMesh.new()
        cap_mesh.top_radius = 0.365
        cap_mesh.bottom_radius = 0.365
        cap_mesh.height = 0.045
        cap_mesh.radial_segments = 12
        cap.mesh = cap_mesh
        cap.position.y = cap_y
        cap.material_override = cap_material
        body.add_child(cap)

    var collision := CollisionShape3D.new()
    var shape := CylinderShape3D.new()
    shape.radius = 0.36
    shape.height = 0.96
    collision.shape = shape
    body.add_child(collision)


func create_cover():
    create_cover_piece(Vector3(-10, 1, 0), Vector3(3, 2, 1), Color(0.35, 0.38, 0.36))
    create_cover_piece(Vector3(10, 1, 0), Vector3(3, 2, 1), Color(0.35, 0.38, 0.36))
    create_cover_piece(Vector3(-7, 0.8, 7), Vector3(1.6, 1.6, 1.6), Color(0.35, 0.23, 0.1))
    create_cover_piece(Vector3(7, 0.8, 7), Vector3(1.6, 1.6, 1.6), Color(0.35, 0.23, 0.1))
    create_cover_piece(Vector3(-14, 0.8, -8), Vector3(2, 1.6, 2), Color(0.35, 0.23, 0.1))
    create_cover_piece(Vector3(14, 0.8, -8), Vector3(2, 1.6, 2), Color(0.35, 0.23, 0.1))
    create_cover_piece(Vector3(-15, 0.6, 5), Vector3(1, 1.2, 4), Color(0.4, 0.42, 0.4))
    create_cover_piece(Vector3(15, 0.6, 5), Vector3(1, 1.2, 4), Color(0.4, 0.42, 0.4))


func create_cover_piece(pos: Vector3, size: Vector3, color: Color):
    var body = StaticBody3D.new()
    body.position = pos
    body.add_to_group("bot_cover")
    add_child(body)

    var mesh = BoxMesh.new()
    mesh.size = size

    var visual = MeshInstance3D.new()
    visual.mesh = mesh

    var material = StandardMaterial3D.new()
    material.albedo_color = color
    visual.material_override = material
    body.add_child(visual)

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)


func create_player():
    player = CharacterBody3D.new()
    player.name = "Player"
    player.set_script(load("res://scripts/player.gd"))
    player.position = Vector3(-18, 1, 0)
    player.spawn_position = Vector3(-18, 1, 0)
    var local_team := str(NetworkManager.player_teams.get(multiplayer.get_unique_id(), "blue")) if multiplayer.has_multiplayer_peer() else "blue"
    player.team = local_team
    if local_team == "red":
        player.position = Vector3(18, 1, 0)
        player.spawn_position = player.position
    
    var player_config := ConfigFile.new()
    if player_config.load("user://player.cfg") == OK:
        player.player_name = str(player_config.get_value("player", "name", "Игрок"))
    player.add_to_group("blue_team" if local_team == "blue" else "red_team")
    var loadout = ConfigFile.new()
    if loadout.load("user://loadout.cfg") == OK:
        player.weapon_index = clampi(int(loadout.get_value("loadout", "weapon", 0)), 0, 3)
        player.selected_sight = clampi(int(loadout.get_value("loadout", "sight", 0)), 0, 2)
        player.selected_uniform = clampi(int(loadout.get_value("loadout", "uniform", 0)), 0, 2)
        player.selected_helmet = clampi(int(loadout.get_value("loadout", "helmet", 0)), 0, 2)
        player.selected_pack = clampi(int(loadout.get_value("loadout", "pack", 0)), 0, 2)
        player.selected_gloves = clampi(int(loadout.get_value("loadout", "gloves", 0)), 0, 2)
        player.selected_vest = clampi(int(loadout.get_value("loadout", "vest", 0)), 0, 2)
        player.selected_camo = clampi(int(loadout.get_value("loadout", "camo", 0)), 0, 2)

    var camera = Camera3D.new()
    camera.name = "Camera3D"
    camera.position = Vector3(0, 3, 6)
    player.add_child(camera)

    add_child(player)
    camera.look_at(Vector3(0, 1, 0))
    camera.current = true

    add_character_body(player, Color(0.05, 0.25, 0.9) if local_team == "blue" else Color(0.85, 0.08, 0.08))

    var controls = CanvasLayer.new()
    controls.name = "MobileControls"
    controls.set_script(load("res://scripts/mobile_controls.gd"))
    add_child(controls)

    controls.move_input.connect(player.set_mobile_direction)
    controls.fire_pressed.connect(player.mobile_shoot)
    controls.fire_released.connect(player.mobile_fire_released)
    controls.jump_pressed.connect(player.mobile_jump_pressed)
    controls.grenade_pressed.connect(player.throw_grenade)
    controls.camera_pressed.connect(player.toggle_camera)
    controls.overview_pressed.connect(player.set_overview_active.bind(true))
    controls.overview_released.connect(player.set_overview_active.bind(false))
    controls.weapon_pressed.connect(player.switch_weapon)
    controls.aim_pressed.connect(player.toggle_aim)
    controls.slide_pressed.connect(player.mobile_slide_pressed)
    controls.crouch_pressed.connect(player.mobile_crouch_pressed)
    controls.reload_pressed.connect(player.reload_weapon)
    controls.look_input.connect(player.apply_look)
    controls.aim_assist_changed.connect(player.set_aim_assist_enabled)
    player.set_aim_assist_enabled(controls.aim_assist_enabled)

    voice_chat = Node.new()
    voice_chat.name = "VoiceChat"
    voice_chat.set_script(load("res://scripts/voice_chat.gd"))
    add_child(voice_chat)
    controls.voice_pressed.connect(voice_chat.start_push_to_talk)
    controls.voice_released.connect(voice_chat.stop_push_to_talk)
    voice_chat.status_changed.connect(controls.set_voice_status)
    voice_chat.mic_level_changed.connect(controls.set_voice_level)


func create_bots():
    for i in range(5):
        spawn_bot("red", Vector3(16 + (i % 3) * 2, 1, -5 + i * 2))

func create_allies():
    for i in range(2):
        spawn_bot("blue", Vector3(-16, 1, -3 + i * 6))

func spawn_bot(team_name: String, spawn: Vector3, preserved_name: String = ""):
    bot_name_counters[team_name] = int(bot_name_counters.get(team_name, 0)) + 1
    var bot = CharacterBody3D.new()
    bot.name = ("Blue_" if team_name == "blue" else "Enemy_") + str(randi() % 100000)
    bot.set_script(load("res://scripts/bot.gd"))
    bot.bot_name = preserved_name if not preserved_name.is_empty() else (("Синий боец " if team_name == "blue" else "Красный боец ") + str(bot_name_counters[team_name]))
    bot.team = team_name
    bot.spawn_position = spawn
    bot.position = spawn
    bot.add_to_group("blue_team" if team_name == "blue" else "red_team")
    add_child(bot)
    add_character_body(bot, Color(0.05, 0.25, 0.9) if team_name == "blue" else Color(0.85, 0.08, 0.08))


func add_character_body(body: CharacterBody3D, team_color: Color):
    var collision = CollisionShape3D.new()
    var shape = CapsuleShape3D.new()
    shape.radius = 0.45
    shape.height = 1.8
    collision.shape = shape
    body.add_child(collision)

    if body.name == "Player":
        create_soldier(body, team_color)
    else:
        create_enemy_visual(body, team_color)


func create_enemy_visual(body: CharacterBody3D, team_color: Color):
    # Keep the detailed shared soldier, but reduce per-bot render cost.
    create_soldier(body, team_color)
    var soldier := body.get_node_or_null("PlayerVisual") as Node3D
    if soldier == null:
        return
    var variant := int(abs(body.name.hash())) % 5
    var uniform_tints := [
        Color(0.92, 1.0, 0.88),
        Color(0.82, 0.90, 0.78),
        Color(1.0, 0.94, 0.80),
        Color(0.84, 0.90, 0.98),
        Color(0.92, 0.86, 0.76)
    ]
    # Reuse existing meshes instead of creating extra geometry for each variant.
    var meshes: Array[MeshInstance3D] = []
    _collect_bot_meshes(soldier, meshes)
    for mesh_instance in meshes:
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        var part_name := mesh_instance.name.to_lower()
        if part_name.contains("forearm") or part_name.contains("thigh") or part_name.contains("helmetcrown"):
            if mesh_instance.material_override is StandardMaterial3D:
                var mat := (mesh_instance.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
                mat.albedo_color = mat.albedo_color * uniform_tints[variant]
                mesh_instance.material_override = mat


func _collect_bot_meshes(node: Node, result: Array[MeshInstance3D]) -> void:
    for child in node.get_children():
        if child is MeshInstance3D:
            result.append(child as MeshInstance3D)
        _collect_bot_meshes(child, result)

func add_box_part(parent: Node3D, part_name: String, pos: Vector3, size: Vector3, color: Color):
    var part = MeshInstance3D.new()
    part.name = part_name

    var mesh = BoxMesh.new()
    mesh.size = size
    part.mesh = mesh
    part.position = pos

    var material = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.72
    material.metallic = 0.08
    part.material_override = material

    parent.add_child(part)


func add_ellipsoid_part(parent: Node3D, part_name: String, pos: Vector3, size: Vector3, color: Color):
    var part = MeshInstance3D.new()
    part.name = part_name
    var mesh = SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 16
    mesh.rings = 12
    part.mesh = mesh
    part.position = pos
    part.scale = size
    var material = StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.78
    material.metallic = 0.04
    part.material_override = material
    parent.add_child(part)


func add_sphere_part(parent: Node3D, part_name: String, pos: Vector3, radius: float, color: Color):
    var part = MeshInstance3D.new()
    part.name = part_name

    var mesh = SphereMesh.new()
    mesh.radius = radius
    mesh.height = radius * 2.0
    part.mesh = mesh
    part.position = pos

    var material = StandardMaterial3D.new()
    material.albedo_color = color
    part.material_override = material

    parent.add_child(part)


func create_arm(soldier: Node3D, arm_name: String, side: float, uniform: Color, dark: Color):
    var pivot = Node3D.new()
    pivot.name = arm_name
    pivot.position = Vector3(side * 0.38, 0.48, -0.04)
    soldier.add_child(pivot)

    # Separate upper arm, elbow and forearm create a more natural silhouette.
    add_ellipsoid_part(pivot, "UpperArmMesh", Vector3(-side * 0.08, -0.13, -0.12), Vector3(0.29, 0.43, 0.31), uniform)
    add_ellipsoid_part(pivot, "ShoulderMuscle", Vector3(-side * 0.08, 0.015, -0.015), Vector3(0.34, 0.30, 0.34), uniform)

    var elbow_pivot := Node3D.new()
    elbow_pivot.name = "ElbowPivot"
    elbow_pivot.position = Vector3(-side * 0.08, -0.32, -0.13)
    pivot.add_child(elbow_pivot)
    add_ellipsoid_part(elbow_pivot, "ElbowJoint", Vector3.ZERO, Vector3(0.25, 0.23, 0.25), uniform)
    add_ellipsoid_part(elbow_pivot, "ElbowPad", Vector3(0, -0.005, -0.13), Vector3(0.25, 0.19, 0.11), dark)
    add_ellipsoid_part(elbow_pivot, "ForearmMesh", Vector3(0, -0.17, -0.035), Vector3(0.25, 0.36, 0.27), uniform)
    add_box_part(elbow_pivot, "ForearmGuard", Vector3(0, -0.18, -0.16), Vector3(0.22, 0.17, 0.07), Color(0.11, 0.14, 0.10))
    add_box_part(elbow_pivot, "WristCuff", Vector3(0, -0.33, -0.10), Vector3(0.20, 0.07, 0.09), Color(0.045, 0.06, 0.045))
    add_ellipsoid_part(elbow_pivot, "GlovePalm", Vector3(0, -0.40, -0.15), Vector3(0.18, 0.14, 0.14), Color(0.045, 0.055, 0.04))
    add_ellipsoid_part(elbow_pivot, "GloveThumb", Vector3(-side * 0.105, -0.37, -0.18), Vector3(0.075, 0.15, 0.09), Color(0.035, 0.045, 0.035))


func create_soldier(body: CharacterBody3D, team_color: Color):
    var soldier = Node3D.new()
    soldier.name = "PlayerVisual"
    body.add_child(soldier)

    var uniform = Color(0.16, 0.23, 0.15)
    var dark = Color(0.08, 0.12, 0.08)
    var helmet = Color(0.12, 0.19, 0.12)
    match int(body.get("selected_uniform") if body.get("selected_uniform") != null else 0):
        1:
            uniform = Color(0.48, 0.39, 0.25)
            dark = Color(0.20, 0.17, 0.12)
            helmet = Color(0.34, 0.29, 0.19)
        2:
            uniform = Color(0.12, 0.14, 0.15)
            dark = Color(0.045, 0.055, 0.06)
            helmet = Color(0.09, 0.11, 0.12)
    match int(body.get("selected_camo") if body.get("selected_camo") != null else 0):
        1:
            uniform = Color(0.48, 0.39, 0.25)
            dark = Color(0.20, 0.17, 0.12)
        2:
            uniform = Color(0.25, 0.28, 0.29)
            dark = Color(0.10, 0.12, 0.13)
    var skin = Color(0.72, 0.52, 0.38)

    add_ellipsoid_part(soldier, "Torso", Vector3(0, 0.15, 0), Vector3(0.78, 0.90, 0.47), uniform)
    var camo_style := int(body.get("selected_camo") if body.get("selected_camo") != null else 0)
    var camo_patch := Color(0.25, 0.30, 0.16) if camo_style == 0 else (Color(0.64, 0.53, 0.34) if camo_style == 1 else Color(0.38, 0.41, 0.42))
    var camo_shadow := Color(0.08, 0.13, 0.08) if camo_style == 0 else (Color(0.30, 0.25, 0.17) if camo_style == 1 else Color(0.13, 0.16, 0.17))
    for patch_data in [
        [Vector3(-0.22, 0.43, -0.235), Vector3(0.16, 0.10, 0.025), camo_patch],
        [Vector3(0.18, 0.25, -0.235), Vector3(0.13, 0.08, 0.025), camo_shadow],
        [Vector3(-0.10, 0.02, -0.215), Vector3(0.18, 0.07, 0.025), camo_shadow],
        [Vector3(0.24, -0.12, -0.19), Vector3(0.11, 0.09, 0.025), camo_patch],
        [Vector3(-0.28, -0.22, -0.17), Vector3(0.10, 0.07, 0.025), camo_patch]
    ]:
        add_ellipsoid_part(soldier, "CamoPattern", patch_data[0], patch_data[1], patch_data[2])
    # Anatomical layers under the tactical vest: chest, waist and pelvis.
    add_ellipsoid_part(soldier, "UpperChestShape", Vector3(0, 0.39, -0.015), Vector3(0.76, 0.48, 0.47), uniform)
    add_ellipsoid_part(soldier, "AbdomenShape", Vector3(0, -0.015, -0.005), Vector3(0.62, 0.42, 0.43), uniform)
    add_ellipsoid_part(soldier, "PelvisShape", Vector3(0, -0.29, 0.005), Vector3(0.68, 0.34, 0.45), uniform)
    add_ellipsoid_part(soldier, "LeftDeltoid", Vector3(-0.40, 0.39, 0.005), Vector3(0.34, 0.34, 0.36), uniform)
    add_ellipsoid_part(soldier, "RightDeltoid", Vector3(0.40, 0.39, 0.005), Vector3(0.34, 0.34, 0.36), uniform)
    add_ellipsoid_part(soldier, "Vest", Vector3(0, 0.18, -0.23), Vector3(0.70, 0.70, 0.23), dark)
    add_ellipsoid_part(soldier, "ChestPlate", Vector3(0, 0.30, -0.34), Vector3(0.46, 0.36, 0.11), Color(0.10, 0.14, 0.10))
    var vest_style := int(body.get("selected_vest") if body.get("selected_vest") != null else 0)
    if vest_style == 0:
        # Lightweight rig: slimmer silhouette, fewer pouches and a clear fabric chest panel.
        add_box_part(soldier, "LightVestPanel", Vector3(0, 0.24, -0.385), Vector3(0.38, 0.30, 0.045), Color(0.25, 0.29, 0.20))
        add_box_part(soldier, "LightVestCenterZip", Vector3(0, 0.24, -0.414), Vector3(0.025, 0.29, 0.018), Color(0.48, 0.45, 0.31))
        add_ellipsoid_part(soldier, "LightVestSidePouchLeft", Vector3(-0.34, 0.03, -0.31), Vector3(0.13, 0.22, 0.11), Color(0.18, 0.23, 0.15))
        add_ellipsoid_part(soldier, "LightVestSidePouchRight", Vector3(0.34, 0.03, -0.31), Vector3(0.13, 0.22, 0.11), Color(0.18, 0.23, 0.15))
    elif vest_style == 2:
        # Heavy armor gets a broader dark plate and visibly reinforced shoulders.
        add_ellipsoid_part(soldier, "HeavyVestShoulderLeft", Vector3(-0.43, 0.43, -0.08), Vector3(0.35, 0.34, 0.36), Color(0.045, 0.065, 0.055))
        add_ellipsoid_part(soldier, "HeavyVestShoulderRight", Vector3(0.43, 0.43, -0.08), Vector3(0.35, 0.34, 0.36), Color(0.045, 0.065, 0.055))
        add_box_part(soldier, "HeavyChestPlate", Vector3(0, 0.30, -0.405), Vector3(0.50, 0.40, 0.055), Color(0.035, 0.045, 0.04))
        add_box_part(soldier, "HeavyPlateRidge", Vector3(0, 0.30, -0.44), Vector3(0.36, 0.035, 0.018), Color(0.25, 0.29, 0.22))
        add_ellipsoid_part(soldier, "HeavySideArmorLeft", Vector3(-0.39, 0.13, -0.19), Vector3(0.17, 0.32, 0.20), Color(0.045, 0.06, 0.05))
        add_ellipsoid_part(soldier, "HeavySideArmorRight", Vector3(0.39, 0.13, -0.19), Vector3(0.17, 0.32, 0.20), Color(0.045, 0.06, 0.05))
    else:
        add_box_part(soldier, "AssaultVestCenterPanel", Vector3(0, 0.25, -0.405), Vector3(0.42, 0.30, 0.045), Color(0.12, 0.17, 0.12))
        add_box_part(soldier, "AssaultVestTopSeam", Vector3(0, 0.43, -0.43), Vector3(0.40, 0.035, 0.025), Color(0.31, 0.34, 0.24))
    # Layered tactical clothing: collar, neck gaiter and reinforced side armor.
    add_ellipsoid_part(soldier, "Neck", Vector3(0, 0.70, 0), Vector3(0.20, 0.25, 0.22), skin)
    add_ellipsoid_part(soldier, "NeckGaiter", Vector3(0, 0.70, -0.105), Vector3(0.23, 0.19, 0.18), dark)
    add_box_part(soldier, "UniformCollar", Vector3(0, 0.59, -0.20), Vector3(0.38, 0.10, 0.12), uniform)
    add_ellipsoid_part(soldier, "LeftSideArmor", Vector3(-0.34, 0.15, -0.12), Vector3(0.15, 0.38, 0.20), dark)
    add_ellipsoid_part(soldier, "RightSideArmor", Vector3(0.34, 0.15, -0.12), Vector3(0.15, 0.38, 0.20), dark)
    for pouch_x in [-0.22, 0.0, 0.22]:
        add_ellipsoid_part(soldier, "RoundedChestPouch", Vector3(pouch_x, 0.02, -0.38), Vector3(0.17, 0.19, 0.10), Color(0.12, 0.17, 0.11))
    add_box_part(soldier, "Belt", Vector3(0, -0.20, -0.23), Vector3(0.68, 0.12, 0.10), dark)
    add_ellipsoid_part(soldier, "Backpack", Vector3(0, 0.22, 0.28), Vector3(0.48, 0.60, 0.26), dark)
    add_ellipsoid_part(soldier, "LeftShoulderPad", Vector3(-0.43, 0.43, 0), Vector3(0.32, 0.28, 0.37), dark)
    add_ellipsoid_part(soldier, "RightShoulderPad", Vector3(0.43, 0.43, 0), Vector3(0.32, 0.28, 0.37), dark)
    # Tactical vest details: front pouches, straps, radio and utility belt.
    for pouch_x in [-0.22, 0.0, 0.22]:
        add_box_part(soldier, "VestPouch", Vector3(pouch_x, 0.02, -0.315), Vector3(0.17, 0.19, 0.075), Color(0.12, 0.17, 0.11))
        add_box_part(soldier, "PouchFlap", Vector3(pouch_x, 0.115, -0.36), Vector3(0.16, 0.035, 0.018), Color(0.20, 0.24, 0.16))
    # Extra MOLLE-style webbing and pouch buckles add readable fabric detail to the vest.
    for strap_y in [0.43, 0.34, 0.25]:
        add_box_part(soldier, "VestWebbing", Vector3(0, strap_y, -0.397), Vector3(0.53, 0.025, 0.018), Color(0.22, 0.25, 0.17))
    for pouch_x in [-0.22, 0.0, 0.22]:
        add_box_part(soldier, "PouchBuckle", Vector3(pouch_x, 0.105, -0.382), Vector3(0.055, 0.035, 0.018), Color(0.42, 0.39, 0.27))
    add_box_part(soldier, "LeftVestStrap", Vector3(-0.25, 0.42, -0.30), Vector3(0.075, 0.48, 0.035), Color(0.17, 0.20, 0.13))
    add_box_part(soldier, "RightVestStrap", Vector3(0.25, 0.42, -0.30), Vector3(0.075, 0.48, 0.035), Color(0.17, 0.20, 0.13))
    add_box_part(soldier, "ShoulderRadio", Vector3(-0.34, 0.56, -0.16), Vector3(0.13, 0.22, 0.10), Color(0.035, 0.045, 0.035))
    add_box_part(soldier, "RadioAntenna", Vector3(-0.36, 0.72, -0.16), Vector3(0.018, 0.18, 0.018), Color(0.025, 0.03, 0.025))
    add_box_part(soldier, "BeltBuckle", Vector3(0, -0.20, -0.295), Vector3(0.16, 0.09, 0.035), Color(0.30, 0.31, 0.25))

    add_sphere_part(soldier, "Head", Vector3(0, 0.85, 0), 0.23, skin)
    # Face details: brow, eyes, nose and a fabric lower-face covering.
    add_ellipsoid_part(soldier, "LeftEar", Vector3(-0.218, 0.86, -0.005), Vector3(0.07, 0.12, 0.09), skin)
    add_ellipsoid_part(soldier, "RightEar", Vector3(0.218, 0.86, -0.005), Vector3(0.07, 0.12, 0.09), skin)
    add_ellipsoid_part(soldier, "LeftEyebrow", Vector3(-0.085, 0.925, -0.194), Vector3(0.10, 0.035, 0.025), dark)
    add_ellipsoid_part(soldier, "RightEyebrow", Vector3(0.085, 0.925, -0.194), Vector3(0.10, 0.035, 0.025), dark)
    add_ellipsoid_part(soldier, "LeftEye", Vector3(-0.082, 0.885, -0.207), Vector3(0.045, 0.035, 0.022), Color(0.035, 0.045, 0.04))
    add_ellipsoid_part(soldier, "RightEye", Vector3(0.082, 0.885, -0.207), Vector3(0.045, 0.035, 0.022), Color(0.035, 0.045, 0.04))
    add_ellipsoid_part(soldier, "NoseBridge", Vector3(0, 0.84, -0.218), Vector3(0.07, 0.12, 0.07), skin)
    add_ellipsoid_part(soldier, "FaceCover", Vector3(0, 0.755, -0.15), Vector3(0.19, 0.13, 0.13), dark)
    add_ellipsoid_part(soldier, "HelmetEarLeft", Vector3(-0.24, 0.99, 0.02), Vector3(0.10, 0.16, 0.16), dark)
    add_ellipsoid_part(soldier, "HelmetEarRight", Vector3(0.24, 0.99, 0.02), Vector3(0.10, 0.16, 0.16), dark)
    add_ellipsoid_part(soldier, "HelmetCrown", Vector3(0, 1.07, 0.01), Vector3(0.38, 0.20, 0.38), helmet)
    add_sphere_part(soldier, "Helmet", Vector3(0, 1.04, 0), 0.27, helmet)
    add_box_part(soldier, "HelmetFrontMount", Vector3(0, 1.02, -0.255), Vector3(0.16, 0.07, 0.045), Color(0.045, 0.055, 0.04))
    add_box_part(soldier, "EyeProtection", Vector3(0, 0.91, -0.205), Vector3(0.34, 0.075, 0.045), Color(0.035, 0.055, 0.05))
    add_box_part(soldier, "HelmetLeftRail", Vector3(-0.245, 1.02, 0), Vector3(0.045, 0.10, 0.22), Color(0.045, 0.055, 0.04))
    add_box_part(soldier, "HelmetRightRail", Vector3(0.245, 1.02, 0), Vector3(0.045, 0.10, 0.22), Color(0.045, 0.055, 0.04))
    add_box_part(soldier, "HelmetChinStrapLeft", Vector3(-0.15, 0.78, -0.08), Vector3(0.035, 0.18, 0.035), dark)
    add_box_part(soldier, "HelmetChinStrapRight", Vector3(0.15, 0.78, -0.08), Vector3(0.035, 0.18, 0.035), dark)
    add_box_part(soldier, "HelmetRearBand", Vector3(0, 0.99, 0.19), Vector3(0.30, 0.055, 0.035), dark)
    var helmet_style := int(body.get("selected_helmet") if body.get("selected_helmet") != null else 0)
    if helmet_style == 1:
        add_ellipsoid_part(soldier, "HelmetCommsLeft", Vector3(-0.27, 0.98, 0.01), Vector3(0.12, 0.15, 0.13), Color(0.035, 0.045, 0.04))
        add_ellipsoid_part(soldier, "HelmetCommsRight", Vector3(0.27, 0.98, 0.01), Vector3(0.12, 0.15, 0.13), Color(0.035, 0.045, 0.04))
        add_box_part(soldier, "CommsMicrophone", Vector3(-0.19, 0.82, -0.18), Vector3(0.035, 0.035, 0.18), Color(0.055, 0.065, 0.055))
        add_box_part(soldier, "CommsHelmetTopRail", Vector3(0, 1.245, 0.015), Vector3(0.25, 0.035, 0.10), Color(0.035, 0.045, 0.04))
    elif helmet_style == 2:
        add_box_part(soldier, "HelmetVisor", Vector3(0, 0.91, -0.235), Vector3(0.40, 0.11, 0.045), Color(0.08, 0.19, 0.20))
        add_box_part(soldier, "VisorTopRim", Vector3(0, 0.975, -0.24), Vector3(0.43, 0.025, 0.04), dark)
        add_box_part(soldier, "VisorSideLeft", Vector3(-0.205, 0.91, -0.21), Vector3(0.035, 0.13, 0.06), Color(0.035, 0.045, 0.04))
        add_box_part(soldier, "VisorSideRight", Vector3(0.205, 0.91, -0.21), Vector3(0.035, 0.13, 0.06), Color(0.035, 0.045, 0.04))

    # Extra field gear: radio pouch, shoulder straps, backpack pockets and fabric panels.
    add_ellipsoid_part(soldier, "BackpackTopPocket", Vector3(0, 0.48, 0.43), Vector3(0.34, 0.25, 0.12), Color(0.10, 0.14, 0.09))
    add_ellipsoid_part(soldier, "BackpackLowerPocket", Vector3(0, 0.02, 0.43), Vector3(0.38, 0.25, 0.12), Color(0.11, 0.15, 0.10))
    var pack_style := int(body.get("selected_pack") if body.get("selected_pack") != null else 0)
    if pack_style == 1:
        add_ellipsoid_part(soldier, "AssaultPackLeft", Vector3(-0.30, 0.22, 0.32), Vector3(0.20, 0.42, 0.22), dark)
        add_ellipsoid_part(soldier, "AssaultPackRight", Vector3(0.30, 0.22, 0.32), Vector3(0.20, 0.42, 0.22), dark)
        add_box_part(soldier, "AssaultPackTopFlap", Vector3(0, 0.53, 0.45), Vector3(0.43, 0.13, 0.10), Color(0.17, 0.21, 0.14))
        add_ellipsoid_part(soldier, "AssaultPackSideRollLeft", Vector3(-0.42, 0.18, 0.31), Vector3(0.12, 0.34, 0.13), Color(0.13, 0.17, 0.11))
        add_ellipsoid_part(soldier, "AssaultPackSideRollRight", Vector3(0.42, 0.18, 0.31), Vector3(0.12, 0.34, 0.13), Color(0.13, 0.17, 0.11))
    elif pack_style == 2:
        add_box_part(soldier, "BackpackRadioCase", Vector3(0, 0.36, 0.48), Vector3(0.30, 0.34, 0.18), Color(0.07, 0.10, 0.08))
        add_box_part(soldier, "BackpackRadioAntenna", Vector3(0.16, 0.62, 0.48), Vector3(0.025, 0.40, 0.025), Color(0.035, 0.045, 0.035))
        add_ellipsoid_part(soldier, "RadioSidePouch", Vector3(-0.30, 0.20, 0.34), Vector3(0.16, 0.25, 0.18), dark)
        add_box_part(soldier, "RadioPackControlPanel", Vector3(0, 0.31, 0.585), Vector3(0.20, 0.16, 0.025), Color(0.16, 0.21, 0.15))
        add_box_part(soldier, "RadioPackDisplay", Vector3(0, 0.34, 0.603), Vector3(0.10, 0.055, 0.012), Color(0.12, 0.48, 0.30))
    add_box_part(soldier, "BackpackLeftStrap", Vector3(-0.25, 0.30, 0.24), Vector3(0.075, 0.54, 0.055), Color(0.20, 0.22, 0.15))
    add_box_part(soldier, "BackpackRightStrap", Vector3(0.25, 0.30, 0.24), Vector3(0.075, 0.54, 0.055), Color(0.20, 0.22, 0.15))
    add_box_part(soldier, "ChestUtilityPanel", Vector3(0, 0.27, -0.415), Vector3(0.24, 0.12, 0.035), Color(0.16, 0.20, 0.13))
    add_box_part(soldier, "LeftShoulderSeam", Vector3(-0.43, 0.31, -0.17), Vector3(0.20, 0.045, 0.045), Color(0.25, 0.28, 0.20))
    add_box_part(soldier, "RightShoulderSeam", Vector3(0.43, 0.31, -0.17), Vector3(0.20, 0.045, 0.045), Color(0.25, 0.28, 0.20))

    create_arm(soldier, "LeftArm", -1.0, uniform, dark)
    create_arm(soldier, "RightArm", 1.0, uniform, dark)
    var glove_color := Color(0.045, 0.055, 0.04)
    if int(body.get("selected_gloves") if body.get("selected_gloves") != null else 0) == 1:
        glove_color = Color(0.025, 0.035, 0.03)
    elif int(body.get("selected_gloves") if body.get("selected_gloves") != null else 0) == 2:
        glove_color = Color(0.30, 0.25, 0.18)
    for glove_path in ["LeftArm/ElbowPivot/GlovePalm", "LeftArm/ElbowPivot/GloveThumb", "RightArm/ElbowPivot/GlovePalm", "RightArm/ElbowPivot/GloveThumb"]:
        var glove_mesh = soldier.get_node_or_null(glove_path)
        if glove_mesh and glove_mesh.material_override is StandardMaterial3D:
            glove_mesh.material_override.albedo_color = glove_color
    # Reinforced gloves get raised knuckle guards; fingerless gloves expose the fingertips.
    if int(body.get("selected_gloves") if body.get("selected_gloves") != null else 0) == 1:
        for side in [-1.0, 1.0]:
            var glove_side := "Left" if side < 0.0 else "Right"
            add_box_part(soldier, glove_side + "KnuckleGuard", Vector3(side * 0.38, 0.105, -0.405), Vector3(0.19, 0.075, 0.045), Color(0.16, 0.19, 0.15))
            add_box_part(soldier, glove_side + "GloveRidge", Vector3(side * 0.38, 0.055, -0.405), Vector3(0.14, 0.025, 0.035), Color(0.25, 0.28, 0.21))
    elif int(body.get("selected_gloves") if body.get("selected_gloves") != null else 0) == 2:
        for side in [-1.0, 1.0]:
            var glove_side := "Left" if side < 0.0 else "Right"
            for finger_index in range(4):
                var finger_x: float = side * 0.38 + (float(finger_index) - 1.5) * 0.045
                add_ellipsoid_part(soldier, glove_side + "ExposedFingertip" + str(finger_index), Vector3(finger_x, 0.015, -0.405), Vector3(0.045, 0.075, 0.045), Color(0.62, 0.43, 0.32))
    # Clear team identifiers on both sleeves, visible on every player and bot.
    add_box_part(soldier, "LeftTeamPatch", Vector3(-0.48, 0.43, -0.205), Vector3(0.16, 0.13, 0.045), team_color)
    add_box_part(soldier, "RightTeamPatch", Vector3(0.48, 0.43, -0.205), Vector3(0.16, 0.13, 0.045), team_color)
    add_box_part(soldier, "ChestIDPatch", Vector3(0, 0.48, -0.405), Vector3(0.23, 0.09, 0.025), Color(0.20, 0.23, 0.18))
    add_box_part(soldier, "LeftUtilityStrap", Vector3(-0.34, -0.19, -0.25), Vector3(0.10, 0.23, 0.08), dark)
    add_box_part(soldier, "RightUtilityStrap", Vector3(0.34, -0.19, -0.25), Vector3(0.10, 0.23, 0.08), dark)
    create_rifle(soldier)
    create_pistol(soldier)
    create_machete(soldier)
    var equipped_index := int(body.get("weapon_index") if body.get("weapon_index") != null else 0)
    soldier.get_node("VisibleRifle").visible = equipped_index <= 1
    soldier.get_node("VisiblePistol").visible = equipped_index == 2
    soldier.get_node("VisibleMachete").visible = equipped_index == 3

    for side in [-1.0, 1.0]:
        var leg_pivot = Node3D.new()
        leg_pivot.name = ("Left" if side < 0.0 else "Right") + "LegPivot"
        leg_pivot.position = Vector3(side * 0.23, -0.25, 0)
        soldier.add_child(leg_pivot)
        # Separate thigh and shin pivots let the knee bend naturally while walking and crouching.
        add_ellipsoid_part(leg_pivot, "ThighMesh", Vector3(0, -0.23, 0), Vector3(0.34, 0.52, 0.38), uniform)
        add_box_part(leg_pivot, "ThighPocket", Vector3(0, -0.25, -0.19), Vector3(0.25, 0.24, 0.10), Color(0.13, 0.17, 0.11))
        # Layered utility pouch and retention straps on the outer thigh.
        var leg_side_name := "Left" if side < 0.0 else "Right"
        add_box_part(leg_pivot, leg_side_name + "ThighPouchFlap", Vector3(side * 0.045, -0.19, -0.247), Vector3(0.22, 0.075, 0.025), Color(0.19, 0.23, 0.15))
        add_box_part(leg_pivot, leg_side_name + "ThighPouchSeam", Vector3(side * 0.045, -0.31, -0.247), Vector3(0.19, 0.018, 0.022), Color(0.29, 0.31, 0.22))
        add_box_part(leg_pivot, leg_side_name + "ThighRetentionStrap", Vector3(side * 0.045, -0.39, -0.205), Vector3(0.31, 0.055, 0.035), dark)
        add_box_part(leg_pivot, leg_side_name + "ThighStrapBuckle", Vector3(side * 0.045, -0.39, -0.229), Vector3(0.065, 0.06, 0.025), Color(0.38, 0.36, 0.27))
        var knee_pivot = Node3D.new()
        knee_pivot.name = ("Left" if side < 0.0 else "Right") + "KneePivot"
        knee_pivot.position = Vector3(0, -0.48, 0)
        leg_pivot.add_child(knee_pivot)
        add_ellipsoid_part(knee_pivot, "KneeJoint", Vector3(0, -0.015, -0.015), Vector3(0.25, 0.25, 0.25), dark)
        add_ellipsoid_part(knee_pivot, "KneePad", Vector3(0, -0.02, -0.19), Vector3(0.31, 0.23, 0.14), Color(0.16, 0.19, 0.13))
        # Small fasteners make the articulated knee protection read as a separate armor piece.
        for fastener_x in [-0.105, 0.105]:
            add_sphere_part(knee_pivot, "KneePadFastener", Vector3(fastener_x, -0.02, -0.265), 0.018, Color(0.43, 0.43, 0.34))
        add_ellipsoid_part(knee_pivot, "ShinMesh", Vector3(0, -0.22, 0), Vector3(0.29, 0.43, 0.34), uniform)
        add_box_part(knee_pivot, "ShinUpperStrap", Vector3(0, -0.12, -0.18), Vector3(0.28, 0.055, 0.045), dark)
        add_box_part(knee_pivot, "ShinLowerStrap", Vector3(0, -0.32, -0.16), Vector3(0.27, 0.045, 0.04), dark)
        add_ellipsoid_part(knee_pivot, "AnkleGuard", Vector3(0, -0.39, -0.06), Vector3(0.36, 0.16, 0.35), Color(0.09, 0.12, 0.08))
        var foot_pivot = Node3D.new()
        foot_pivot.name = ("Left" if side < 0.0 else "Right") + "FootPivot"
        foot_pivot.position = Vector3(0, -0.35, -0.06)
        knee_pivot.add_child(foot_pivot)
        add_ellipsoid_part(foot_pivot, "BootMesh", Vector3(0, -0.08, -0.04), Vector3(0.38, 0.24, 0.52), Color(0.04, 0.05, 0.04))
        add_box_part(foot_pivot, "BootToe", Vector3(0, -0.10, -0.24), Vector3(0.30, 0.10, 0.12), Color(0.025, 0.03, 0.025))
        # Raised lace loops and a reinforced heel panel add detail without changing the boot silhouette.
        for lace_index in range(3):
            var lace_y: float = -0.015 - float(lace_index) * 0.045
            add_box_part(foot_pivot, "BootLace" + str(lace_index), Vector3(0, lace_y, -0.205 + float(lace_index) * 0.045), Vector3(0.17, 0.018, 0.035), Color(0.30, 0.31, 0.27))
        add_box_part(foot_pivot, "BootHeelReinforcement", Vector3(0, -0.075, 0.17), Vector3(0.27, 0.13, 0.07), Color(0.07, 0.085, 0.065))
        add_box_part(foot_pivot, "BootSole", Vector3(0, -0.19, -0.04), Vector3(0.34, 0.055, 0.43), Color(0.025, 0.03, 0.025))


func create_rifle(soldier: Node3D):
    var rifle = Node3D.new()
    rifle.name = "VisibleRifle"
    rifle.position = Vector3(0.16, 0.38, -0.48)
    rifle.rotation.y = PI
    soldier.add_child(rifle)

    var metal = Color(0.08, 0.09, 0.08)
    var dark_metal = Color(0.035, 0.04, 0.035)

    add_box_part(rifle, "RifleBody", Vector3(0, 0, 0), Vector3(0.18, 0.17, 0.62), metal)
    add_box_part(rifle, "RifleStock", Vector3(0, 0, -0.43), Vector3(0.14, 0.14, 0.34), dark_metal)
    add_box_part(rifle, "RifleGrip", Vector3(0, -0.17, 0.16), Vector3(0.12, 0.28, 0.14), dark_metal)
    add_box_part(rifle, "RifleHandguard", Vector3(0, 0, 0.42), Vector3(0.15, 0.14, 0.28), dark_metal)
    add_box_part(rifle, "TopRail", Vector3(0, 0.105, 0.20), Vector3(0.055, 0.035, 0.66), Color(0.025, 0.03, 0.025))
    add_box_part(rifle, "FrontGrip", Vector3(0, -0.14, 0.43), Vector3(0.09, 0.22, 0.11), dark_metal)
    add_box_part(rifle, "Muzzle", Vector3(0, 0, 0.99), Vector3(0.085, 0.085, 0.12), Color(0.025, 0.03, 0.025))
    # Small cosmetic collimator mounted on top of the rifle.
    var optic = Node3D.new()
    optic.name = "RifleCollimator"
    optic.position = Vector3(0, 0.16, 0.02)
    rifle.add_child(optic)
    add_box_part(optic, "OpticMount", Vector3(0, -0.025, 0), Vector3(0.10, 0.06, 0.14), dark_metal)
    var optic_ring = MeshInstance3D.new()
    optic_ring.name = "OpticRing"
    var optic_ring_mesh = TorusMesh.new()
    optic_ring_mesh.inner_radius = 0.045
    optic_ring_mesh.outer_radius = 0.055
    optic_ring.mesh = optic_ring_mesh
    optic_ring.position = Vector3(0, 0.055, -0.015)
    var optic_material = StandardMaterial3D.new()
    optic_material.albedo_color = Color(0.12, 0.15, 0.13)
    optic_material.metallic = 0.75
    optic_material.roughness = 0.28
    optic_ring.material_override = optic_material
    optic.add_child(optic_ring)
    var optic_dot = MeshInstance3D.new()
    optic_dot.name = "OpticCenterDot"
    var optic_dot_mesh = SphereMesh.new()
    optic_dot_mesh.radius = 0.007
    optic_dot_mesh.height = 0.014
    optic_dot.mesh = optic_dot_mesh
    optic_dot.position = Vector3(0, 0.055, -0.065)
    var optic_dot_material = StandardMaterial3D.new()
    optic_dot_material.albedo_color = Color(1.0, 0.12, 0.08)
    optic_dot_material.emission_enabled = true
    optic_dot_material.emission = Color(1.0, 0.04, 0.02)
    optic_dot_material.emission_energy_multiplier = 1.8
    optic_dot.material_override = optic_dot_material
    optic.add_child(optic_dot)
    add_box_part(rifle, "RifleMagazine", Vector3(0, -0.17, 0.12), Vector3(0.12, 0.25, 0.16), dark_metal)

    var barrel = MeshInstance3D.new()
    barrel.name = "RifleBarrel"
    var barrel_mesh = CylinderMesh.new()
    barrel_mesh.top_radius = 0.035
    barrel_mesh.bottom_radius = 0.035
    barrel_mesh.height = 0.48
    barrel.mesh = barrel_mesh
    barrel.rotation.x = PI / 2.0
    barrel.position = Vector3(0, 0, 0.76)
    var barrel_material = StandardMaterial3D.new()
    barrel_material.albedo_color = dark_metal
    barrel.material_override = barrel_material
    rifle.add_child(barrel)

func create_pistol(soldier: Node3D) -> void:
    var pistol := Node3D.new()
    pistol.name = "VisiblePistol"
    pistol.position = Vector3(0.28, 0.30, -0.48)
    pistol.rotation.y = PI
    pistol.visible = false
    soldier.add_child(pistol)
    var dark := Color(0.035, 0.045, 0.04)
    var steel := Color(0.075, 0.085, 0.075)
    var grip := Color(0.075, 0.09, 0.075)
    var metal_mat := StandardMaterial3D.new()
    metal_mat.albedo_color = steel
    metal_mat.metallic = 0.72
    metal_mat.roughness = 0.30
    var grip_mat := StandardMaterial3D.new()
    grip_mat.albedo_color = grip
    grip_mat.roughness = 0.86
    # Rounded slide silhouette with a flatter upper rail.
    var slide_mesh := CapsuleMesh.new()
    slide_mesh.radius = 0.052
    slide_mesh.height = 0.34
    var slide := MeshInstance3D.new()
    slide.name = "PistolSlide"
    slide.mesh = slide_mesh
    slide.rotation.x = PI / 2.0
    slide.position = Vector3(0, 0.065, -0.015)
    slide.material_override = metal_mat
    pistol.add_child(slide)
    add_box_part(pistol, "PistolTopRail", Vector3(0, 0.112, -0.035), Vector3(0.052, 0.018, 0.20), dark)
    # Small stylized reflex optic matching the first-person pistol.
    add_box_part(pistol, "PistolOpticBase", Vector3(0, 0.132, -0.055), Vector3(0.075, 0.018, 0.105), dark)
    add_box_part(pistol, "PistolOpticLeftPost", Vector3(-0.034, 0.17, -0.055), Vector3(0.012, 0.075, 0.012), dark)
    add_box_part(pistol, "PistolOpticRightPost", Vector3(0.034, 0.17, -0.055), Vector3(0.012, 0.075, 0.012), dark)
    add_box_part(pistol, "PistolOpticTop", Vector3(0, 0.208, -0.055), Vector3(0.078, 0.012, 0.012), dark)
    var optic_glass := MeshInstance3D.new()
    optic_glass.name = "PistolOpticGlass"
    var optic_glass_mesh := BoxMesh.new()
    optic_glass_mesh.size = Vector3(0.058, 0.052, 0.004)
    optic_glass.mesh = optic_glass_mesh
    optic_glass.position = Vector3(0, 0.17, -0.055)
    var optic_glass_mat := StandardMaterial3D.new()
    optic_glass_mat.albedo_color = Color(0.12, 0.42, 0.38, 0.42)
    optic_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    optic_glass_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    optic_glass.material_override = optic_glass_mat
    pistol.add_child(optic_glass)
    add_box_part(pistol, "PistolOpticDot", Vector3(0, 0.17, -0.049), Vector3(0.008, 0.008, 0.003), Color(1.0, 0.12, 0.08))
    add_box_part(pistol, "PistolFrame", Vector3(0, 0.005, 0.025), Vector3(0.105, 0.065, 0.22), dark)
    # Angled, textured polymer grip and separate magazine floorplate.
    var grip_mesh := CapsuleMesh.new()
    grip_mesh.radius = 0.043
    grip_mesh.height = 0.22
    var grip_piece := MeshInstance3D.new()
    grip_piece.name = "PistolGrip"
    grip_piece.mesh = grip_mesh
    grip_piece.position = Vector3(0, -0.125, 0.105)
    grip_piece.rotation.x = -0.16
    grip_piece.material_override = grip_mat
    pistol.add_child(grip_piece)
    add_box_part(pistol, "PistolMagazineBase", Vector3(0, -0.245, 0.105), Vector3(0.085, 0.025, 0.085), dark)
    add_box_part(pistol, "PistolGripPanelL", Vector3(-0.044, -0.13, 0.105), Vector3(0.008, 0.13, 0.065), grip)
    add_box_part(pistol, "PistolGripPanelR", Vector3(0.044, -0.13, 0.105), Vector3(0.008, 0.13, 0.065), grip)
    # Barrel, recessed muzzle and compact iron sights.
    var barrel_mesh := CylinderMesh.new()
    barrel_mesh.top_radius = 0.014
    barrel_mesh.bottom_radius = 0.014
    barrel_mesh.height = 0.22
    var barrel := MeshInstance3D.new()
    barrel.name = "PistolBarrel"
    barrel.mesh = barrel_mesh
    barrel.rotation.x = PI / 2.0
    barrel.position = Vector3(0, 0.055, -0.19)
    barrel.material_override = metal_mat
    pistol.add_child(barrel)
    add_box_part(pistol, "PistolMuzzle", Vector3(0, 0.055, -0.285), Vector3(0.045, 0.045, 0.018), dark)
    add_box_part(pistol, "PistolSightFront", Vector3(0, 0.125, -0.13), Vector3(0.018, 0.018, 0.026), steel)
    add_box_part(pistol, "PistolSightRear", Vector3(0, 0.125, 0.105), Vector3(0.055, 0.022, 0.028), steel)
    # Short slide serrations add definition without making the model bulky.
    for side in [-1.0, 1.0]:
        for groove in range(4):
            add_box_part(pistol, "SlideSerration_%d_%d" % [int(side), groove], Vector3(side * 0.053, 0.055, 0.035 + float(groove) * 0.022), Vector3(0.006, 0.052, 0.008), Color(0.018, 0.024, 0.02))


func create_machete(soldier: Node3D):
    var machete = Node3D.new()
    machete.name = "VisibleMachete"
    machete.position = Vector3(0.42, 0.10, -0.48)
    machete.rotation.x = -0.25
    machete.visible = false
    soldier.add_child(machete)
    add_box_part(machete, "MacheteHandle", Vector3(0, -0.08, 0), Vector3(0.09, 0.25, 0.09), Color(0.12, 0.08, 0.045))
    add_box_part(machete, "MacheteBlade", Vector3(0, 0.25, 0), Vector3(0.11, 0.48, 0.035), Color(0.68, 0.72, 0.76))


func _on_network_peer_connected(peer_id: int) -> void:
    if multiplayer.is_server():
        var assigned_team := str(NetworkManager.player_teams.get(peer_id, "red"))
        var spawn_point := Vector3(-18, 1, 0) if assigned_team == "blue" else Vector3(18, 1, 0)
        _spawn_remote_player(peer_id, spawn_point, assigned_team, "Игрок %d" % peer_id)
        rpc("sync_spawn_remote_player", peer_id, spawn_point, assigned_team, "Игрок %d" % peer_id)


func _on_network_peer_disconnected(peer_id: int) -> void:
    if remote_players.has(peer_id):
        remote_players[peer_id].queue_free()
        remote_players.erase(peer_id)


func _request_network_players() -> void:
    if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
        rpc_id(1, "request_network_players", str(player.player_name))


@rpc("any_peer", "call_remote", "reliable")
func request_network_players(requester_name: String = "Игрок") -> void:
    if not multiplayer.is_server():
        return
    var requester := multiplayer.get_remote_sender_id()
    var clean_name := requester_name.strip_edges().substr(0, 20)
    if clean_name.is_empty():
        clean_name = "Игрок %d" % requester
    if remote_players.has(requester) and is_instance_valid(remote_players[requester]):
        var old_name := str(remote_players[requester].get_meta("network_name", ""))
        remote_players[requester].set_meta("network_name", clean_name)
        if not old_name.is_empty() and player_stats.has("red|" + old_name):
            var old_stat = player_stats["red|" + old_name]
            player_stats.erase("red|" + old_name)
            old_stat["name"] = clean_name
            player_stats["red|" + clean_name] = old_stat
    rpc("sync_remote_player_name", requester, clean_name)
    for peer_id in remote_players.keys():
        var remote = remote_players[peer_id]
        if is_instance_valid(remote):
            rpc_id(requester, "sync_spawn_remote_player", int(peer_id), remote.global_position, str(remote.get_meta("network_team", "red")), str(remote.get_meta("network_name", "Игрок %d" % int(peer_id))))
    var host_name := str(player.player_name) if is_instance_valid(player) else "Хост"
    var host_team := str(NetworkManager.player_teams.get(1, "blue"))
    rpc_id(requester, "sync_spawn_remote_player", 1, player.global_position, host_team, host_name)


@rpc("authority", "call_local", "reliable")
func sync_spawn_remote_player(peer_id: int, spawn: Vector3, team_name: String, nickname: String = "Игрок") -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    _spawn_remote_player(peer_id, spawn, team_name, nickname)


@rpc("authority", "call_local", "reliable")
func sync_remote_player_name(peer_id: int, nickname: String) -> void:
    if remote_players.has(peer_id) and is_instance_valid(remote_players[peer_id]):
        remote_players[peer_id].set_meta("network_name", nickname)


func _spawn_remote_player(peer_id: int, spawn: Vector3 = Vector3(18, 1, 0), team_name: String = "red", nickname: String = "Игрок") -> void:
    if remote_players.has(peer_id) and is_instance_valid(remote_players[peer_id]):
        remote_players[peer_id].set_meta("network_name", nickname)
        return
    var remote := CharacterBody3D.new()
    remote.name = "RemotePlayer_%d" % peer_id
    remote.position = spawn
    remote.set_meta("network_peer_id", peer_id)
    remote.set_meta("target_position", spawn)
    remote.set_meta("network_team", team_name)
    remote.set_meta("network_name", nickname)
    remote.add_to_group("blue_team" if team_name == "blue" else "red_team")
    add_child(remote)
    add_character_body(remote, Color(0.05, 0.25, 0.9) if team_name == "blue" else Color(0.85, 0.08, 0.08))
    remote_players[peer_id] = remote


func _process_network_sync(delta: float) -> void:
    if not multiplayer.has_multiplayer_peer() or not is_instance_valid(player):
        return
    network_sync_timer += delta
    if network_sync_timer >= 0.05:
        network_sync_timer = 0.0
        var moving_velocity: Vector3 = player.velocity
        if multiplayer.is_server():
            rpc("sync_remote_transform", 1, player.global_position, player.rotation.y, moving_velocity, player.crouched, player.sliding, player.weapon_index)
        else:
            rpc_id(1, "submit_remote_transform", player.global_position, player.rotation.y, moving_velocity, player.crouched, player.sliding, player.weapon_index)
    for peer_id in remote_players.keys():
        var remote = remote_players[peer_id]
        if is_instance_valid(remote):
            var target: Vector3 = remote.get_meta("target_position", remote.global_position)
            remote.global_position = remote.global_position.lerp(target, clampf(delta * 14.0, 0.0, 1.0))
            _animate_remote_player(remote, delta)


func _animate_remote_player(remote: CharacterBody3D, delta: float) -> void:
    var visual := remote.get_node_or_null("EnemyVisual") as Node3D
    if not visual:
        return
    var remote_velocity: Vector3 = remote.get_meta("network_velocity", Vector3.ZERO)
    var moving := Vector2(remote_velocity.x, remote_velocity.z).length() > 0.25
    var crouched_state := bool(remote.get_meta("network_crouched", false))
    var sliding_state := bool(remote.get_meta("network_sliding", false))
    var phase := float(remote.get_meta("network_gait_phase", 0.0))
    if moving and not sliding_state:
        phase += delta * 8.0
    remote.set_meta("network_gait_phase", phase)
    visual.scale.y = lerpf(visual.scale.y, 0.78 if crouched_state else 1.0, clampf(delta * 9.0, 0.0, 1.0))
    visual.position.y = lerpf(visual.position.y, -0.20 if crouched_state else 0.0, clampf(delta * 9.0, 0.0, 1.0))
    visual.rotation.x = lerpf(visual.rotation.x, PI / 2.0 if sliding_state else 0.0, clampf(delta * 10.0, 0.0, 1.0))
    var swing := sin(phase) * (0.62 if remote_velocity.length() > 4.5 else 0.38) if moving and not sliding_state else 0.0
    var left_leg := visual.get_node_or_null("LeftLegPivot") as Node3D
    var right_leg := visual.get_node_or_null("RightLegPivot") as Node3D
    var left_arm := visual.get_node_or_null("LeftArmPivot") as Node3D
    var right_arm := visual.get_node_or_null("RightArmPivot") as Node3D
    if left_leg:
        left_leg.rotation.x = lerpf(left_leg.rotation.x, swing, clampf(delta * 10.0, 0.0, 1.0))
    if right_leg:
        right_leg.rotation.x = lerpf(right_leg.rotation.x, -swing, clampf(delta * 10.0, 0.0, 1.0))
    if left_arm:
        left_arm.rotation.x = lerpf(left_arm.rotation.x, -swing * 0.55, clampf(delta * 10.0, 0.0, 1.0))
    if right_arm:
        right_arm.rotation.x = lerpf(right_arm.rotation.x, swing * 0.55, clampf(delta * 10.0, 0.0, 1.0))


func broadcast_network_player_hit(origin: Vector3, direction: Vector3, weapon_state: int) -> void:
    if not multiplayer.has_multiplayer_peer():
        return
    if multiplayer.is_server():
        _server_process_network_player_hit(1, origin, direction, weapon_state)
    else:
        rpc_id(1, "submit_network_player_hit", origin, direction, weapon_state)


@rpc("any_peer", "call_remote", "reliable")
func submit_network_player_hit(origin: Vector3, direction: Vector3, weapon_state: int) -> void:
    if not multiplayer.is_server():
        return
    _server_process_network_player_hit(multiplayer.get_remote_sender_id(), origin, direction, weapon_state)


func _server_process_network_player_hit(attacker_peer: int, origin: Vector3, direction: Vector3, weapon_state: int) -> void:
    var attacker: Node3D = player if attacker_peer == 1 else remote_players.get(attacker_peer) as Node3D
    if not is_instance_valid(attacker) or match_over:
        return
    if attacker_peer != 1 and not remote_players.has(attacker_peer):
        return
    if attacker.global_position.distance_to(origin) > 3.5:
        return
    var clean_direction := direction.normalized()
    if clean_direction.length_squared() < 0.9:
        return
    var query := PhysicsRayQueryParameters3D.create(origin, origin + clean_direction * 100.0)
    query.exclude = [attacker.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        return
    var target: Node3D = hit.get("collider") as Node3D
    if not is_instance_valid(target) or target == attacker:
        return
    var target_peer := -1
    if target == player:
        target_peer = 1
    else:
        for peer_id in remote_players.keys():
            if remote_players[peer_id] == target:
                target_peer = int(peer_id)
                break
    if target_peer < 1:
        return
    var attacker_team := str(attacker.get("team")) if attacker_peer == 1 else str(attacker.get_meta("network_team", "red"))
    var target_team := str(target.get("team")) if target_peer == 1 else str(target.get_meta("network_team", "red"))
    if attacker_team == target_team:
        return
    var hit_zone := "body"
    var visual := target.get_node_or_null("PlayerVisual")
    if visual == null:
        visual = target.get_node_or_null("EnemyVisual")
    var head := visual.get_node_or_null("Head") if visual else null
    if head and hit.position.distance_to(head.global_position) <= 0.43:
        hit_zone = "head"
    else:
        var local_hit_y: float = target.to_local(hit.position).y
        if local_hit_y >= 0.65:
            hit_zone = "chest"
        elif local_hit_y <= 0.35:
            hit_zone = "legs"
    var base_damage: float = [25.0, 55.0, 22.0][clampi(weapon_state, 0, 2)]
    var multiplier := 2.0 if hit_zone == "head" else (1.0 if hit_zone == "chest" else (0.65 if hit_zone == "legs" else 0.85))
    var final_damage := base_damage * multiplier
    var attacker_name := str(attacker.get("player_name")) if attacker_peer == 1 else str(attacker.get_meta("network_name", "Игрок"))
    if target_peer == 1:
        player.take_damage(final_damage, attacker_team, attacker_name, hit_zone, attacker)
    else:
        rpc_id(target_peer, "receive_network_player_damage", final_damage, hit_zone, attacker_team, attacker_name)


@rpc("authority", "call_remote", "reliable")
func receive_network_player_damage(amount: float, hit_zone: String, attacker_team: String, attacker_name: String) -> void:
    if not is_instance_valid(player) or not player.is_alive:
        return
    player.take_damage(amount, attacker_team, attacker_name, hit_zone)


func broadcast_network_shot(origin: Vector3, direction: Vector3, weapon_state: int) -> void:
    if not multiplayer.has_multiplayer_peer():
        return
    var clean_direction := direction.normalized()
    if clean_direction.length_squared() < 0.9:
        return
    if multiplayer.is_server():
        rpc("sync_network_shot", 1, origin, clean_direction, clampi(weapon_state, 0, 2))
    else:
        rpc_id(1, "submit_network_shot", origin, clean_direction, clampi(weapon_state, 0, 2))


@rpc("any_peer", "call_remote", "unreliable")
func submit_network_shot(origin: Vector3, direction: Vector3, weapon_state: int) -> void:
    if not multiplayer.is_server():
        return
    var sender := multiplayer.get_remote_sender_id()
    if not remote_players.has(sender) or not is_instance_valid(remote_players[sender]):
        return
    var remote: Node3D = remote_players[sender] as Node3D
    if remote.global_position.distance_to(origin) > 4.0:
        return
    var clean_direction := direction.normalized()
    if clean_direction.length_squared() < 0.9:
        return
    rpc("sync_network_shot", sender, origin, clean_direction, clampi(weapon_state, 0, 2))


@rpc("authority", "call_local", "unreliable")
func sync_network_shot(peer_id: int, origin: Vector3, direction: Vector3, weapon_state: int) -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    if not remote_players.has(peer_id):
        return
    var remote := remote_players[peer_id] as Node3D
    if not is_instance_valid(remote):
        return
    var shot_end := origin + direction.normalized() * 32.0
    var tracer := MeshInstance3D.new()
    var tracer_mesh := BoxMesh.new()
    tracer_mesh.size = Vector3(0.025, 0.025, 32.0)
    tracer.mesh = tracer_mesh
    var tracer_mat := StandardMaterial3D.new()
    tracer_mat.albedo_color = Color(1.0, 0.78, 0.28, 0.9)
    tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    tracer_mat.emission_enabled = true
    tracer_mat.emission = Color(1.0, 0.48, 0.10)
    tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    tracer.material_override = tracer_mat
    add_child(tracer)
    tracer.global_position = origin.lerp(shot_end, 0.5)
    tracer.look_at(shot_end, Vector3.UP)
    var fade := create_tween()
    fade.tween_property(tracer_mat, "albedo_color:a", 0.0, 0.11)
    fade.tween_callback(tracer.queue_free)
    var visual := remote.get_node_or_null("EnemyVisual") as Node3D
    if visual:
        var arm := visual.get_node_or_null("RightArmPivot") as Node3D
        if arm:
            var kick := create_tween()
            kick.tween_property(arm, "rotation:x", -0.22, 0.035)
            kick.tween_property(arm, "rotation:x", 0.0, 0.10)


@rpc("any_peer", "call_remote", "unreliable")
func submit_remote_transform(pos: Vector3, yaw: float, movement_velocity: Vector3, crouched_state: bool, sliding_state: bool, weapon_state: int) -> void:
    if not multiplayer.is_server():
        return
    var sender := multiplayer.get_remote_sender_id()
    rpc("sync_remote_transform", sender, pos, yaw, movement_velocity, crouched_state, sliding_state, weapon_state)


@rpc("authority", "call_local", "unreliable")
func sync_remote_transform(peer_id: int, pos: Vector3, yaw: float, movement_velocity: Vector3, crouched_state: bool, sliding_state: bool, weapon_state: int) -> void:
    if peer_id == multiplayer.get_unique_id():
        return
    if not remote_players.has(peer_id):
        var assigned_team := str(NetworkManager.player_teams.get(peer_id, "red" if peer_id != 1 else "blue"))
        _spawn_remote_player(peer_id, pos, assigned_team)
    var remote = remote_players.get(peer_id)
    if is_instance_valid(remote):
        remote.set_meta("target_position", pos)
        remote.set_meta("network_velocity", movement_velocity)
        remote.set_meta("network_crouched", crouched_state)
        remote.set_meta("network_sliding", sliding_state)
        remote.set_meta("network_weapon_index", clampi(weapon_state, 0, 3))
        var remote_visual: Node3D = remote.get_node_or_null("EnemyVisual") as Node3D
        if remote_visual:
            var remote_rifle := remote_visual.get_node_or_null("VisibleRifle")
            var remote_pistol := remote_visual.get_node_or_null("VisiblePistol")
            if remote_rifle:
                remote_rifle.visible = weapon_state <= 1
            if remote_pistol:
                remote_pistol.visible = weapon_state == 2
        remote.rotation.y = yaw

