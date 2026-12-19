extends CanvasLayer

var blue_score = 0
var red_score = 0
var health = 100
var player_ref: Node

var score_label
var health_label
var health_bar_bg
var health_bar_fill
var health_percent
var helmet_bar_fill: ColorRect
var vest_bar_fill: ColorRect
var helmet_label: Label
var vest_label: Label
var crosshair_parts = []
var third_person_dot: ColorRect
var third_person_dot_outline: ColorRect
var match_label
var team_label: Label
var match_manager
var ammo_label
var countdown_label: Label
var end_screen_shown := false
var end_overlay: ColorRect
var hud_animation_time := 0.0
var health_warning_phase := 0.0
var crosshair_gap := 0.0
var ally_panel: PanelContainer
var ally_list: VBoxContainer
var ally_count_label: Label
var ally_refresh_timer := 0.0
var minimap: TacticalMiniMap
var damage_direction_indicator: DamageDirectionIndicator
var radar_ping_player: AudioStreamPlayer

func _ready():
    score_label = Label.new()
    score_label.position = Vector2(25, 20)
    score_label.add_theme_font_size_override("font_size", 28)
    score_label.add_theme_color_override("font_color", Color.WHITE)
    score_label.visible = false
    add_child(score_label)

    health_label = Label.new()
    health_label.position = Vector2(25, 65)
    health_label.add_theme_font_size_override("font_size", 24)
    health_label.add_theme_color_override("font_color", Color.LIGHT_GREEN)
    health_label.visible = false
    add_child(health_label)

    var score_panel = PanelContainer.new()
    score_panel.anchor_left = 0.5
    score_panel.anchor_right = 0.5
    score_panel.offset_left = -205
    score_panel.offset_right = 205
    score_panel.offset_top = 12
    score_panel.offset_bottom = 66
    score_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var score_style = StyleBoxFlat.new()
    score_style.bg_color = Color(0.025, 0.035, 0.045, 0.88)
    score_style.border_color = Color(0.35, 0.42, 0.48, 0.85)
    score_style.set_border_width_all(1)
    score_style.set_corner_radius_all(9)
    score_style.content_margin_left = 12
    score_style.content_margin_right = 12
    score_style.content_margin_top = 5
    score_style.content_margin_bottom = 5
    score_panel.add_theme_stylebox_override("panel", score_style)
    add_child(score_panel)

    match_label = RichTextLabel.new()
    match_label.bbcode_enabled = true
    match_label.fit_content = true
    match_label.scroll_active = false
    match_label.custom_minimum_size = Vector2(380, 40)
    match_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    match_label.add_theme_font_size_override("normal_font_size", 21)
    match_label.add_theme_color_override("default_color", Color.WHITE)
    match_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    score_panel.add_child(match_label)

    var team_panel := PanelContainer.new()
    team_panel.anchor_left = 0.5
    team_panel.anchor_right = 0.5
    team_panel.offset_left = -105
    team_panel.offset_right = 105
    team_panel.offset_top = 72
    team_panel.offset_bottom = 101
    team_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var team_style := StyleBoxFlat.new()
    team_style.bg_color = Color(0.025, 0.035, 0.045, 0.82)
    team_style.border_color = Color(0.28, 0.38, 0.48, 0.8)
    team_style.set_border_width_all(1)
    team_style.set_corner_radius_all(7)
    team_style.content_margin_left = 9
    team_style.content_margin_right = 9
    team_style.content_margin_top = 2
    team_style.content_margin_bottom = 2
    team_panel.add_theme_stylebox_override("panel", team_style)
    add_child(team_panel)

    team_label = Label.new()
    team_label.text = "КОМАНДА: СИНИЕ"
    team_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    team_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    team_label.add_theme_font_size_override("font_size", 14)
    team_label.add_theme_color_override("font_color", Color(0.40, 0.68, 1.0))
    team_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    team_panel.add_child(team_label)

    _create_ally_panel()
    _create_minimap()
    radar_ping_player = AudioStreamPlayer.new()
    radar_ping_player.name = "RadarPingPlayer"
    radar_ping_player.stream = _create_radar_ping_stream()
    radar_ping_player.bus = "Effects"
    radar_ping_player.volume_db = _load_radar_ping_volume_db()
    add_child(radar_ping_player)
    minimap.enemy_detected.connect(_play_radar_ping)
    damage_direction_indicator = DamageDirectionIndicator.new()
    damage_direction_indicator.name = "DamageDirectionIndicator"
    damage_direction_indicator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    damage_direction_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
    damage_direction_indicator.z_index = 90
    add_child(damage_direction_indicator)

    ammo_label = Label.new()
    ammo_label.anchor_left = 1.0
    ammo_label.anchor_right = 1.0
    ammo_label.anchor_top = 1.0
    ammo_label.anchor_bottom = 1.0
    ammo_label.offset_left = -245
    ammo_label.offset_right = -24
    ammo_label.offset_top = -82
    ammo_label.offset_bottom = -42
    ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    ammo_label.add_theme_font_size_override("font_size", 25)
    ammo_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
    ammo_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
    ammo_label.add_theme_constant_override("shadow_offset_x", 2)
    ammo_label.add_theme_constant_override("shadow_offset_y", 2)
    ammo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(ammo_label)

    countdown_label = Label.new()
    countdown_label.anchor_left = 0.5
    countdown_label.anchor_right = 0.5
    countdown_label.anchor_top = 0.5
    countdown_label.anchor_bottom = 0.5
    countdown_label.offset_left = -240
    countdown_label.offset_right = 240
    countdown_label.offset_top = -90
    countdown_label.offset_bottom = 20
    countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    countdown_label.add_theme_font_size_override("font_size", 76)
    countdown_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
    countdown_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 1))
    countdown_label.add_theme_constant_override("shadow_offset_x", 4)
    countdown_label.add_theme_constant_override("shadow_offset_y", 4)
    countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(countdown_label)

    create_health_bar()
    create_crosshair()
    update_hud()

func show_damage_direction(attacker_position: Vector3) -> void:
    if not is_instance_valid(player_ref) or not is_instance_valid(damage_direction_indicator):
        return
    var relative: Vector3 = attacker_position - player_ref.global_position
    relative.y = 0.0
    if relative.length_squared() < 0.001:
        return
    var right_3d: Vector3 = player_ref.global_transform.basis.x
    var forward_3d: Vector3 = -player_ref.global_transform.basis.z
    var right := Vector2(right_3d.x, right_3d.z).normalized()
    var forward := Vector2(forward_3d.x, forward_3d.z).normalized()
    var local_right := relative.x * right.x + relative.z * right.y
    var local_forward := relative.x * forward.x + relative.z * forward.y
    damage_direction_indicator.show_direction(atan2(local_right, local_forward))


func _load_radar_ping_volume_db() -> float:
    var config := ConfigFile.new()
    var level := 0.65
    if config.load("user://audio.cfg") == OK:
        level = clampf(float(config.get_value("audio", "radar_ping", 0.65)), 0.0, 1.0)
    return -13.0 + linear_to_db(maxf(level, 0.0001))


func _create_radar_ping_stream() -> AudioStreamWAV:
    var sample_rate := 22050
    var duration := 0.16
    var sample_count := int(sample_rate * duration)
    var samples := PackedByteArray()
    samples.resize(sample_count * 2)
    for i in range(sample_count):
        var time := float(i) / float(sample_rate)
        var progress := float(i) / float(sample_count)
        var frequency := lerpf(720.0, 1120.0, progress)
        var envelope := sin(PI * progress) * (1.0 - progress * 0.35)
        var wave := sin(TAU * frequency * time) * envelope * 0.42
        samples.encode_s16(i * 2, int(clampf(wave, -1.0, 1.0) * 32767.0))
    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = samples
    return stream


func _play_radar_ping() -> void:
    if is_instance_valid(radar_ping_player) and not radar_ping_player.playing:
        radar_ping_player.play()


func set_countdown(message: String):
    if is_instance_valid(countdown_label):
        countdown_label.text = message

func set_player(value: Node):
    player_ref = value
    if is_instance_valid(minimap):
        minimap.tracked_player = value
    if is_instance_valid(team_label) and is_instance_valid(player_ref):
        var assigned_team := str(player_ref.get("team"))
        if assigned_team == "red":
            team_label.text = "КОМАНДА: КРАСНЫЕ"
            team_label.add_theme_color_override("font_color", Color(1.0, 0.43, 0.43))
        else:
            team_label.text = "КОМАНДА: СИНИЕ"
            team_label.add_theme_color_override("font_color", Color(0.40, 0.68, 1.0))


func show_combat_notice(nickname: String, message: String, head_count: int = 1) -> void:
    var old_notice = get_node_or_null("CombatNotice")
    if old_notice:
        old_notice.free()

    var notice := Control.new()
    notice.name = "CombatNotice"
    notice.position = Vector2(-330.0, 155.0)
    notice.size = Vector2(310.0, 58.0)
    notice.z_index = 100
    notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(notice)

    var stack := VBoxContainer.new()
    stack.position = Vector2.ZERO
    stack.size = Vector2(310.0, 58.0)
    stack.add_theme_constant_override("separation", 1)
    notice.add_child(stack)

    var name_label := Label.new()
    name_label.text = nickname
    name_label.add_theme_font_size_override("font_size", 16)
    name_label.add_theme_color_override("font_color", Color(0.90, 0.94, 1.0))
    stack.add_child(name_label)

    var result_row := HBoxContainer.new()
    result_row.add_theme_constant_override("separation", 7)
    stack.add_child(result_row)

    var result_label := Label.new()
    result_label.text = message
    result_label.add_theme_font_size_override("font_size", 22)
    result_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
    result_row.add_child(result_label)

    var shown_heads := clampi(head_count, 1, 3)
    for i in range(shown_heads):
        var head_icon := Label.new()
        head_icon.text = "☠"
        head_icon.add_theme_font_size_override("font_size", 28)
        head_icon.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28))
        result_row.add_child(head_icon)

    var tween := create_tween()
    tween.tween_property(notice, "position:x", 22.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_interval(2.0)
    tween.tween_property(notice, "modulate:a", 0.0, 0.30)
    tween.tween_callback(notice.queue_free)

func set_match_manager(value: Node):
    match_manager = value

func set_match_state(blue: int, red: int, time_left: float, finished: bool, stats: Array = []):
    var seconds = int(ceil(time_left))
    var time_text = "%02d:%02d" % [int(seconds / 60), seconds % 60]
    if finished:
        var winner = "НИЧЬЯ" if blue == red else ("СИНЯЯ КОМАНДА ПОБЕДИЛА" if blue > red else "КРАСНАЯ КОМАНДА ПОБЕДИЛА")
        match_label.text = "[center][b][color=#55aaff]%d[/color]  :  [color=#ff6262]%d[/color][/b]\\n[color=#ffffff][b]%s[/b][/color][/center]" % [blue, red, winner]
    else:
        match_label.text = "[center][b][color=#55aaff]СИНИЕ  %d[/color]  [color=#dce5ed]—[/color]  [color=#ff6262]%d  КРАСНЫЕ[/color][/b]   [color=#ffffff]|[/color]   [color=#ffd36a]%s[/color][/center]" % [blue, red, time_text]
    if finished and not end_screen_shown:
        end_screen_shown = true
        create_end_screen(blue, red, stats)

func create_end_screen(blue: int, red: int, stats: Array = []) -> void:
    end_overlay = ColorRect.new()
    end_overlay.name = "MatchResultsOverlay"
    end_overlay.color = Color(0.008, 0.015, 0.027, 0.94)
    end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    end_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(end_overlay)
    end_overlay.modulate.a = 0.0

    var panel = PanelContainer.new()
    panel.anchor_left = 0.035
    panel.anchor_top = 0.035
    panel.anchor_right = 0.965
    panel.anchor_bottom = 0.965
    var panel_style = StyleBoxFlat.new()
    panel_style.bg_color = Color(0.035, 0.055, 0.078, 0.99)
    panel_style.border_color = Color(0.20, 0.31, 0.42, 1.0)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(18)
    panel_style.content_margin_left = 16
    panel_style.content_margin_right = 16
    panel_style.content_margin_top = 14
    panel_style.content_margin_bottom = 14
    panel.add_theme_stylebox_override("panel", panel_style)
    end_overlay.add_child(panel)
    panel.modulate.a = 0.0
    panel.scale = Vector2(0.96, 0.96)

    var layout = VBoxContainer.new()
    layout.add_theme_constant_override("separation", 6)
    panel.add_child(layout)

    var top_line = Label.new()
    top_line.text = "D A R I K   /   W A R Z O N E"
    top_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    top_line.add_theme_font_size_override("font_size", 13)
    top_line.add_theme_color_override("font_color", Color(0.48, 0.66, 0.79))
    layout.add_child(top_line)

    var title = Label.new()
    title.text = "ИТОГИ МАТЧА"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 29)
    title.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
    layout.add_child(title)

    var winner_text := "НИЧЬЯ" if blue == red else ("ПОБЕДА СИНИХ" if blue > red else "ПОБЕДА КРАСНЫХ")
    var winner_color := Color(0.42, 0.70, 1.0) if blue > red else (Color(1.0, 0.43, 0.43) if red > blue else Color(1.0, 0.82, 0.40))
    var result = Label.new()
    result.text = winner_text
    result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    result.add_theme_font_size_override("font_size", 19)
    result.add_theme_color_override("font_color", winner_color)
    layout.add_child(result)

    var score_panel = PanelContainer.new()
    var score_style = StyleBoxFlat.new()
    score_style.bg_color = Color(0.065, 0.09, 0.12, 1.0)
    score_style.border_color = Color(0.22, 0.32, 0.42, 0.9)
    score_style.set_border_width_all(1)
    score_style.set_corner_radius_all(12)
    score_style.content_margin_left = 8
    score_style.content_margin_right = 8
    score_style.content_margin_top = 8
    score_style.content_margin_bottom = 8
    score_panel.add_theme_stylebox_override("panel", score_style)
    layout.add_child(score_panel)

    var score_row = HBoxContainer.new()
    score_row.alignment = BoxContainer.ALIGNMENT_CENTER
    score_row.add_theme_constant_override("separation", 18)
    score_panel.add_child(score_row)

    var blue_score_label = Label.new()
    blue_score_label.text = "СИНИЕ  %d" % blue
    blue_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    blue_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    blue_score_label.add_theme_font_size_override("font_size", 23)
    blue_score_label.add_theme_color_override("font_color", Color(0.40, 0.68, 1.0))
    score_row.add_child(blue_score_label)

    var versus_label = Label.new()
    versus_label.text = "—"
    versus_label.add_theme_font_size_override("font_size", 22)
    versus_label.add_theme_color_override("font_color", Color(0.65, 0.72, 0.79))
    score_row.add_child(versus_label)

    var red_score_label = Label.new()
    red_score_label.text = "%d  КРАСНЫЕ" % red
    red_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    red_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    red_score_label.add_theme_font_size_override("font_size", 23)
    red_score_label.add_theme_color_override("font_color", Color(1.0, 0.43, 0.43))
    score_row.add_child(red_score_label)

    var section_title = Label.new()
    section_title.text = "ТАБЛИЦА ИГРОКОВ"
    section_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    section_title.add_theme_font_size_override("font_size", 16)
    section_title.add_theme_color_override("font_color", Color(0.83, 0.89, 0.95))
    layout.add_child(section_title)

    var results_scroll = ScrollContainer.new()
    results_scroll.name = "ResultsScroll"
    results_scroll.custom_minimum_size = Vector2(0, 110)
    results_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    results_scroll.size_flags_stretch_ratio = 1.0
    results_scroll.clip_contents = true
    results_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    layout.add_child(results_scroll)

    var teams_row = HBoxContainer.new()
    teams_row.add_theme_constant_override("separation", 10)
    teams_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    results_scroll.add_child(teams_row)

    var blue_column = _create_result_team_column("СИНИЕ", Color(0.30, 0.65, 1.0))
    var red_column = _create_result_team_column("КРАСНЫЕ", Color(1.0, 0.38, 0.38))
    teams_row.add_child(blue_column)
    teams_row.add_child(red_column)

    var sorted_stats := stats.duplicate(true)
    sorted_stats.sort_custom(func(a, b): return int(a.get("kills", 0)) > int(b.get("kills", 0)))
    for stat in sorted_stats:
        var team_column: VBoxContainer = blue_column if str(stat.get("team", "blue")) == "blue" else red_column
        var group_name := "BotsList" if str(stat.get("kind", "player")) == "bot" else "PlayersList"
        var group_list := team_column.get_node_or_null(group_name) as VBoxContainer
        if group_list == null:
            continue
        group_list.add_child(_create_result_stat_row(str(stat.get("name", "Боец")), int(stat.get("kills", 0)), int(stat.get("deaths", 0))))

    var action_row := HBoxContainer.new()
    action_row.name = "ResultsActionRow"
    action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    action_row.add_theme_constant_override("separation", 10)
    layout.add_child(action_row)

    var menu_button := Button.new()
    menu_button.text = "↩  В ГЛАВНОЕ МЕНЮ"
    menu_button.custom_minimum_size = Vector2(0, 48)
    menu_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    menu_button.add_theme_font_size_override("font_size", 16)
    _style_result_button(menu_button, Color(0.13, 0.19, 0.25), Color(0.24, 0.34, 0.43))
    menu_button.pressed.connect(_return_to_menu)
    action_row.add_child(menu_button)

    var replay_button := Button.new()
    replay_button.text = "▶  ИГРАТЬ СНОВА"
    replay_button.custom_minimum_size = Vector2(0, 48)
    replay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    replay_button.add_theme_font_size_override("font_size", 16)
    _style_result_button(replay_button, Color(0.10, 0.34, 0.27), Color(0.16, 0.52, 0.39))
    replay_button.pressed.connect(_restart_match)
    action_row.add_child(replay_button)
    call_deferred("_animate_results_screen", panel)

func _animate_results_screen(panel: Control) -> void:
    await get_tree().process_frame
    if not is_instance_valid(panel) or not is_instance_valid(end_overlay):
        return
    panel.pivot_offset = panel.size * 0.5
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(end_overlay, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tween.tween_property(panel, "modulate:a", 1.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
    tween.tween_property(panel, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _create_result_team_column(column_title: String, title_color: Color) -> VBoxContainer:
    var card := VBoxContainer.new()
    card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    card.add_theme_constant_override("separation", 6)

    var heading_panel := PanelContainer.new()
    var heading_style := StyleBoxFlat.new()
    heading_style.bg_color = Color(title_color.r, title_color.g, title_color.b, 0.13)
    heading_style.border_color = Color(title_color.r, title_color.g, title_color.b, 0.65)
    heading_style.set_border_width_all(1)
    heading_style.set_corner_radius_all(7)
    heading_style.content_margin_top = 6
    heading_style.content_margin_bottom = 6
    heading_panel.add_theme_stylebox_override("panel", heading_style)
    card.add_child(heading_panel)

    var heading := Label.new()
    heading.text = column_title
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 17)
    heading.add_theme_color_override("font_color", title_color)
    heading_panel.add_child(heading)

    var players_heading := Label.new()
    players_heading.text = "ИГРОКИ"
    players_heading.add_theme_font_size_override("font_size", 13)
    players_heading.add_theme_color_override("font_color", Color(0.91, 0.84, 0.62))
    card.add_child(players_heading)
    var players_list := VBoxContainer.new()
    players_list.name = "PlayersList"
    players_list.add_theme_constant_override("separation", 4)
    card.add_child(players_list)

    var bots_heading := Label.new()
    bots_heading.text = "БОТЫ"
    bots_heading.add_theme_font_size_override("font_size", 13)
    bots_heading.add_theme_color_override("font_color", Color(0.62, 0.73, 0.82))
    card.add_child(bots_heading)
    var bots_list := VBoxContainer.new()
    bots_list.name = "BotsList"
    bots_list.add_theme_constant_override("separation", 4)
    card.add_child(bots_list)
    return card

func _create_result_stat_row(nickname: String, kills: int, deaths: int = 0) -> PanelContainer:
    var row_panel := PanelContainer.new()
    var row_style := StyleBoxFlat.new()
    row_style.bg_color = Color(0.075, 0.10, 0.13, 1.0)
    row_style.border_color = Color(0.18, 0.25, 0.31, 1.0)
    row_style.set_border_width_all(1)
    row_style.set_corner_radius_all(5)
    row_style.content_margin_left = 7
    row_style.content_margin_right = 7
    row_style.content_margin_top = 4
    row_style.content_margin_bottom = 4
    row_panel.add_theme_stylebox_override("panel", row_style)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 5)
    row_panel.add_child(row)

    var name_label := Label.new()
    name_label.text = nickname
    name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    name_label.add_theme_font_size_override("font_size", 14)
    name_label.add_theme_color_override("font_color", Color(0.91, 0.94, 0.97))
    name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    row.add_child(name_label)

    var stats_label := Label.new()
    stats_label.text = "УБ %d  •  СМ %d" % [kills, deaths]
    stats_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    stats_label.add_theme_font_size_override("font_size", 13)
    stats_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.42))
    row.add_child(stats_label)
    return row_panel

func _style_result_button(button: Button, normal_color: Color, hover_color: Color) -> void:
    var normal := StyleBoxFlat.new()
    normal.bg_color = normal_color
    normal.border_color = Color(0.34, 0.45, 0.54, 0.9)
    normal.set_border_width_all(1)
    normal.set_corner_radius_all(9)
    normal.content_margin_top = 8
    normal.content_margin_bottom = 8
    var hover := normal.duplicate() as StyleBoxFlat
    hover.bg_color = hover_color
    var pressed := normal.duplicate() as StyleBoxFlat
    pressed.bg_color = hover_color.darkened(0.18)
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", hover)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
    button.add_theme_color_override("font_hover_color", Color.WHITE)

func show_quit_confirmation() -> void:
    var dialog := ConfirmationDialog.new()
    dialog.title = "ПОКИНУТЬ МАТЧ?"
    dialog.dialog_text = "Вы уверены, что хотите выйти из текущего матча?"
    dialog.ok_button_text = "ПОКИНУТЬ"
    dialog.cancel_button_text = "ОСТАТЬСЯ"
    add_child(dialog)
    dialog.confirmed.connect(func(): _return_to_menu())
    dialog.close_requested.connect(dialog.queue_free)
    dialog.confirmed.connect(dialog.queue_free)
    dialog.popup_centered(Vector2i(420, 180))

func _return_to_menu() -> void:
    if has_node("/root/NetworkManager"):
        NetworkManager.disconnect_from_game()
    get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _restart_match() -> void:
    get_tree().change_scene_to_file("res://scenes/main.tscn")

func create_health_bar():
    health_bar_bg = ColorRect.new()
    health_bar_bg.anchor_left = 0.5
    health_bar_bg.anchor_right = 0.5
    health_bar_bg.anchor_top = 1.0
    health_bar_bg.anchor_bottom = 1.0
    health_bar_bg.offset_left = -105
    health_bar_bg.offset_right = 105
    health_bar_bg.offset_top = -27
    health_bar_bg.offset_bottom = -18
    health_bar_bg.color = Color(0.08, 0.10, 0.12, 0.9)
    health_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(health_bar_bg)

    health_bar_fill = ColorRect.new()
    health_bar_fill.position = Vector2.ZERO
    health_bar_fill.size = Vector2(210, 9)
    health_bar_fill.color = Color(0.2, 0.85, 0.35, 1.0)
    health_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    health_bar_bg.add_child(health_bar_fill)

    health_percent = Label.new()
    health_percent.anchor_left = 0.5
    health_percent.anchor_right = 0.5
    health_percent.anchor_top = 1.0
    health_percent.anchor_bottom = 1.0
    health_percent.offset_left = -30
    health_percent.offset_right = 30
    health_percent.offset_top = -52
    health_percent.offset_bottom = -29
    health_percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    health_percent.add_theme_font_size_override("font_size", 16)
    health_percent.add_theme_color_override("font_color", Color.WHITE)
    health_percent.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(health_percent)

    helmet_label = Label.new()
    helmet_label.anchor_left = 0.5
    helmet_label.anchor_right = 0.5
    helmet_label.anchor_top = 1.0
    helmet_label.anchor_bottom = 1.0
    helmet_label.offset_left = -105
    helmet_label.offset_right = 105
    helmet_label.offset_top = -91
    helmet_label.offset_bottom = -75
    helmet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    helmet_label.add_theme_font_size_override("font_size", 12)
    helmet_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.94))
    helmet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(helmet_label)

    var helmet_bg := ColorRect.new()
    helmet_bg.anchor_left = 0.5
    helmet_bg.anchor_right = 0.5
    helmet_bg.anchor_top = 1.0
    helmet_bg.anchor_bottom = 1.0
    helmet_bg.offset_left = -85
    helmet_bg.offset_right = 85
    helmet_bg.offset_top = -74
    helmet_bg.offset_bottom = -68
    helmet_bg.color = Color(0.06, 0.08, 0.10, 0.9)
    helmet_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(helmet_bg)
    helmet_bar_fill = ColorRect.new()
    helmet_bar_fill.size = Vector2(170, 6)
    helmet_bar_fill.color = Color(0.35, 0.75, 1.0)
    helmet_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    helmet_bg.add_child(helmet_bar_fill)

    vest_label = Label.new()
    vest_label.anchor_left = 0.5
    vest_label.anchor_right = 0.5
    vest_label.anchor_top = 1.0
    vest_label.anchor_bottom = 1.0
    vest_label.offset_left = -105
    vest_label.offset_right = 105
    vest_label.offset_top = -116
    vest_label.offset_bottom = -100
    vest_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    vest_label.add_theme_font_size_override("font_size", 12)
    vest_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42))
    vest_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(vest_label)

    var vest_bg := ColorRect.new()
    vest_bg.anchor_left = 0.5
    vest_bg.anchor_right = 0.5
    vest_bg.anchor_top = 1.0
    vest_bg.anchor_bottom = 1.0
    vest_bg.offset_left = -85
    vest_bg.offset_right = 85
    vest_bg.offset_top = -99
    vest_bg.offset_bottom = -93
    vest_bg.color = Color(0.06, 0.08, 0.10, 0.9)
    vest_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(vest_bg)
    vest_bar_fill = ColorRect.new()
    vest_bar_fill.size = Vector2(170, 6)
    vest_bar_fill.color = Color(0.95, 0.68, 0.25)
    vest_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    vest_bg.add_child(vest_bar_fill)

func _process(delta):
    hud_animation_time += delta
    ally_refresh_timer += delta
    if ally_refresh_timer >= 0.4:
        ally_refresh_timer = 0.0
        _refresh_ally_panel()
    if is_instance_valid(player_ref):
        set_health(player_ref.health)
        update_armor_display()
        if health <= 25 and health > 0:
            health_warning_phase += delta * 5.5
            var warning_strength := 0.5 + absf(sin(health_warning_phase)) * 0.5
            health_percent.add_theme_color_override("font_color", Color(1.0, 0.22, 0.16).lerp(Color(1.0, 0.78, 0.68), warning_strength * 0.45))
            health_bar_fill.modulate = Color(1.0, 0.55, 0.48, 0.72 + warning_strength * 0.28)
        else:
            health_warning_phase = 0.0
            health_percent.add_theme_color_override("font_color", Color.WHITE)
            health_bar_fill.modulate = Color.WHITE
        var show_third_person_dot = not player_ref.first_person
        var hide_center_crosshair = player_ref.first_person and player_ref.aiming
        for mark in crosshair_parts:
            mark.visible = not show_third_person_dot and not hide_center_crosshair
        var horizontal_speed := Vector2(player_ref.velocity.x, player_ref.velocity.z).length()
        var target_gap := clampf(horizontal_speed * 1.15, 0.0, 10.0)
        if player_ref.aiming:
            target_gap *= 0.35
        crosshair_gap = lerpf(crosshair_gap, target_gap, clampf(delta * 10.0, 0.0, 1.0))
        var screen_center := get_viewport().get_visible_rect().size * 0.5
        var crosshair_offsets := [
            Vector2(-2, -15 - crosshair_gap),
            Vector2(-2, 9 + crosshair_gap),
            Vector2(-15 - crosshair_gap, -2),
            Vector2(9 + crosshair_gap, -2),
            Vector2(-2, -2)
        ]
        for i in range(crosshair_parts.size()):
            crosshair_parts[i].position = screen_center + crosshair_offsets[i]
        if is_instance_valid(third_person_dot):
            third_person_dot.visible = show_third_person_dot
            third_person_dot_outline.visible = show_third_person_dot
        var weapon_index = player_ref.weapon_index
        var weapon_name = player_ref.weapon_names[weapon_index]
        if weapon_index == 2:
            ammo_label.text = weapon_name + "  |  БЛИЖНИЙ БОЙ"
        elif player_ref.reloading:
            ammo_label.text = weapon_name + "  |  ПЕРЕЗАРЯДКА..."
        else:
            var current_ammo: int = int(player_ref.ammo_by_weapon[weapon_index])
            var max_ammo: int = int(player_ref.max_ammo_by_weapon[weapon_index])
            ammo_label.text = weapon_name + "  |  %d / %d" % [current_ammo, max_ammo]
            if current_ammo <= 6:
                ammo_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.22))
                var pulse := 1.0 + absf(sin(hud_animation_time * 5.0)) * 0.07
                ammo_label.scale = Vector2.ONE * pulse
            else:
                ammo_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
                ammo_label.scale = Vector2.ONE
        if weapon_index == 2 or player_ref.reloading:
            ammo_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
            ammo_label.scale = Vector2.ONE



func _create_minimap() -> void:
    minimap = TacticalMiniMap.new()
    minimap.name = "TacticalMiniMap"
    minimap.anchor_left = 1.0
    minimap.anchor_right = 1.0
    minimap.anchor_top = 0.0
    minimap.anchor_bottom = 0.0
    minimap.offset_left = -178.0
    minimap.offset_right = -16.0
    minimap.offset_top = 112.0
    minimap.offset_bottom = 274.0
    minimap.custom_minimum_size = Vector2(162, 162)
    minimap.mouse_filter = Control.MOUSE_FILTER_STOP
    minimap.tracked_player = player_ref
    minimap.world_manager = match_manager
    add_child(minimap)

func _create_ally_panel() -> void:
    ally_panel = PanelContainer.new()
    ally_panel.name = "AllyStatusPanel"
    ally_panel.position = Vector2(16, 116)
    ally_panel.custom_minimum_size = Vector2(190, 0)
    ally_panel.size = Vector2(190, 150)
    ally_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.018, 0.028, 0.04, 0.78)
    panel_style.border_color = Color(0.28, 0.42, 0.52, 0.72)
    panel_style.set_border_width_all(1)
    panel_style.set_corner_radius_all(8)
    panel_style.content_margin_left = 8
    panel_style.content_margin_right = 8
    panel_style.content_margin_top = 6
    panel_style.content_margin_bottom = 6
    ally_panel.add_theme_stylebox_override("panel", panel_style)
    add_child(ally_panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 5)
    ally_panel.add_child(content)

    var header := HBoxContainer.new()
    content.add_child(header)
    var title := Label.new()
    title.text = "СОЮЗНИКИ"
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.add_theme_font_size_override("font_size", 13)
    title.add_theme_color_override("font_color", Color(0.86, 0.91, 0.96))
    header.add_child(title)
    ally_count_label = Label.new()
    ally_count_label.text = "0"
    ally_count_label.add_theme_font_size_override("font_size", 13)
    ally_count_label.add_theme_color_override("font_color", Color(0.55, 0.78, 1.0))
    header.add_child(ally_count_label)

    var separator := ColorRect.new()
    separator.custom_minimum_size = Vector2(0, 1)
    separator.color = Color(0.30, 0.43, 0.53, 0.65)
    content.add_child(separator)

    var scroll := ScrollContainer.new()
    scroll.name = "AllyScroll"
    scroll.custom_minimum_size = Vector2(0, 105)
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE
    content.add_child(scroll)
    ally_list = VBoxContainer.new()
    ally_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    ally_list.add_theme_constant_override("separation", 4)
    ally_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
    scroll.add_child(ally_list)


func _refresh_ally_panel() -> void:
    if not is_instance_valid(ally_list) or not is_instance_valid(player_ref):
        return
    for child in ally_list.get_children():
        child.free()

    var team_name := str(player_ref.get("team"))
    var group_name := "blue_team" if team_name == "blue" else "red_team"
    var allies: Array[Node] = []
    for actor in get_tree().get_nodes_in_group(group_name):
        if actor == player_ref or not is_instance_valid(actor):
            continue
        allies.append(actor)
    allies.sort_custom(func(a: Node, b: Node) -> bool:
        return _ally_display_name(a).naturalcasecmp_to(_ally_display_name(b)) < 0
    )
    ally_count_label.text = str(allies.size())

    if allies.is_empty():
        var empty_label := Label.new()
        empty_label.text = "Пока нет союзников"
        empty_label.add_theme_font_size_override("font_size", 11)
        empty_label.add_theme_color_override("font_color", Color(0.62, 0.69, 0.76))
        ally_list.add_child(empty_label)
        return

    for actor in allies:
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 5)
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        ally_list.add_child(row)

        var dot := ColorRect.new()
        dot.custom_minimum_size = Vector2(6, 6)
        dot.color = Color(0.35, 0.78, 1.0) if actor.has_meta("network_peer_id") else Color(0.48, 0.82, 0.48)
        dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(dot)

        var name_label := Label.new()
        name_label.text = _ally_display_name(actor)
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        name_label.add_theme_font_size_override("font_size", 11)
        name_label.add_theme_color_override("font_color", Color(0.90, 0.94, 0.97))
        name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(name_label)

        var health_value: Variant = null
        for property_info in actor.get_property_list():
            if str(property_info.get("name", "")) == "health":
                health_value = actor.get("health")
                break
        var status := Label.new()
        if actor.has_meta("network_peer_id"):
            status.text = "В СЕТИ"
            status.add_theme_color_override("font_color", Color(0.45, 0.78, 1.0))
        elif health_value != null:
            status.text = "%d%%" % clampi(int(health_value), 0, 100)
            status.add_theme_color_override("font_color", Color(0.45, 0.86, 0.52) if int(health_value) > 30 else Color(1.0, 0.55, 0.35))
        else:
            status.text = "ЖИВ"
            status.add_theme_color_override("font_color", Color(0.55, 0.82, 0.55))
        status.add_theme_font_size_override("font_size", 10)
        status.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_child(status)


func _ally_display_name(actor: Node) -> String:
    if actor.has_meta("network_name"):
        return str(actor.get_meta("network_name"))
    var bot_name: Variant = actor.get("bot_name")
    if bot_name != null and not str(bot_name).is_empty():
        return str(bot_name)
    return "Союзник"


func create_crosshair():
    var pieces = [Vector2(-2, -15), Vector2(-2, 9), Vector2(-15, -2), Vector2(9, -2), Vector2(-2, -2)]
    var sizes = [Vector2(4, 10), Vector2(4, 10), Vector2(10, 4), Vector2(10, 4), Vector2(4, 4)]
    for i in range(pieces.size()):
        var mark = ColorRect.new()
        mark.position = get_viewport().get_visible_rect().size * 0.5 + pieces[i]
        mark.size = sizes[i]
        mark.color = Color(0.75, 1.0, 0.85, 0.95)
        mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(mark)
        crosshair_parts.append(mark)

    third_person_dot_outline = ColorRect.new()
    third_person_dot_outline.size = Vector2(10, 10)
    third_person_dot_outline.color = Color(0.02, 0.025, 0.03, 0.95)
    third_person_dot_outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(third_person_dot_outline)

    third_person_dot = ColorRect.new()
    third_person_dot.size = Vector2(4, 4)
    third_person_dot.color = Color(1.0, 0.92, 0.55, 1.0)
    third_person_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(third_person_dot)
    third_person_dot.visible = false
    third_person_dot_outline.visible = false
    position_crosshair()

func position_crosshair():
    var center = get_viewport().get_visible_rect().size * 0.5
    var pieces = [Vector2(-2, -15), Vector2(-2, 9), Vector2(-15, -2), Vector2(9, -2), Vector2(-2, -2)]
    for i in range(crosshair_parts.size()):
        crosshair_parts[i].position = center + pieces[i]
    if is_instance_valid(third_person_dot_outline):
        third_person_dot_outline.position = center - Vector2(5, 5)
    if is_instance_valid(third_person_dot):
        third_person_dot.position = center - Vector2(2, 2)

func _notification(what):
    if what == NOTIFICATION_WM_SIZE_CHANGED:
        position_crosshair()

func update_hud():
    score_label.text = "BLUE  %d  :  %d  RED" % [blue_score, red_score]
    health_label.text = "HEALTH: %d / 100" % health


func update_armor_display() -> void:
    if not is_instance_valid(player_ref):
        return
    var helmet_value: float = clampf(float(player_ref.get("helmet_armor")), 0.0, 40.0)
    var vest_value: float = clampf(float(player_ref.get("vest_armor")), 0.0, 70.0)
    if is_instance_valid(helmet_bar_fill):
        helmet_bar_fill.size.x = 170.0 * helmet_value / 40.0
        helmet_bar_fill.color = Color(0.35, 0.75, 1.0) if helmet_value > 12.0 else Color(1.0, 0.35, 0.25)
    if is_instance_valid(vest_bar_fill):
        vest_bar_fill.size.x = 170.0 * vest_value / 70.0
        vest_bar_fill.color = Color(0.95, 0.68, 0.25) if vest_value > 20.0 else Color(1.0, 0.35, 0.25)
    if is_instance_valid(helmet_label):
        helmet_label.text = "ШЛЕМ  %d / 40" % int(ceil(helmet_value))
    if is_instance_valid(vest_label):
        vest_label.text = "БРОНЯ  %d / 70" % int(ceil(vest_value))


func show_damage_flash() -> void:
    var old = get_node_or_null("DamageFlash")
    if old:
        old.queue_free()

    var frame := Control.new()
    frame.name = "DamageFlash"
    frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
    frame.modulate.a = 0.0
    add_child(frame)

    var edge_color := Color(0.85, 0.035, 0.025, 0.62)
    var top := ColorRect.new()
    top.anchor_right = 1.0
    top.offset_bottom = 30.0
    top.color = edge_color
    frame.add_child(top)

    var bottom := ColorRect.new()
    bottom.anchor_left = 0.0
    bottom.anchor_top = 1.0
    bottom.anchor_right = 1.0
    bottom.offset_top = -30.0
    bottom.color = edge_color
    frame.add_child(bottom)

    var left := ColorRect.new()
    left.anchor_bottom = 1.0
    left.offset_right = 30.0
    left.color = edge_color
    frame.add_child(left)

    var right := ColorRect.new()
    right.anchor_left = 1.0
    right.anchor_bottom = 1.0
    right.offset_left = -30.0
    right.color = edge_color
    frame.add_child(right)

    var tween := create_tween()
    tween.tween_property(frame, "modulate:a", 0.85, 0.06)
    tween.tween_interval(0.08)
    tween.tween_property(frame, "modulate:a", 0.0, 0.32)
    tween.tween_callback(frame.queue_free)


func show_armor_hit(hit_zone: String, armor_left: float) -> void:
    var old = get_node_or_null("ArmorHitNotice")
    if old:
        old.queue_free()
    var notice := Label.new()
    notice.name = "ArmorHitNotice"
    notice.text = ("ШЛЕМ ПРИНЯЛ УДАР" if hit_zone == "head" else "БРОНЯ ПРИНЯЛА УДАР") + "   " + str(int(ceil(armor_left)))
    notice.anchor_left = 0.5
    notice.anchor_right = 0.5
    notice.anchor_top = 0.5
    notice.anchor_bottom = 0.5
    notice.offset_left = -190
    notice.offset_right = 190
    notice.offset_top = 74
    notice.offset_bottom = 108
    notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    notice.add_theme_font_size_override("font_size", 19)
    notice.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0) if hit_zone == "head" else Color(1.0, 0.76, 0.34))
    notice.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
    notice.add_theme_constant_override("shadow_offset_x", 2)
    notice.add_theme_constant_override("shadow_offset_y", 2)
    notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(notice)
    notice.modulate.a = 0.0
    notice.scale = Vector2(0.88, 0.88)
    notice.pivot_offset = Vector2(190, 17)
    var tween := create_tween()
    tween.set_parallel(true)
    tween.tween_property(notice, "modulate:a", 1.0, 0.08)
    tween.tween_property(notice, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.set_parallel(false)
    tween.tween_interval(0.38)
    tween.tween_property(notice, "modulate:a", 0.0, 0.22)
    tween.tween_callback(notice.queue_free)

func set_health(value):
    health = clampi(value, 0, 100)
    if is_instance_valid(health_bar_fill):
        health_bar_fill.size.x = 210.0 * float(health) / 100.0
        health_bar_fill.color = Color(0.2, 0.85, 0.35) if health > 50 else (Color(1.0, 0.65, 0.12) if health > 25 else Color(0.9, 0.15, 0.12))
    if is_instance_valid(health_percent):
        health_percent.text = str(health) + "%"
    update_hud()

func add_blue_point():
    blue_score += 1
    update_hud()

func add_red_point():
    red_score += 1
    update_hud()


class TacticalMiniMap:
    extends Control

    signal enemy_detected

    var tracked_player: Node3D
    var zoom_levels: Array[float] = [35.0, 25.0, 16.0]
    var zoom_index: int = 1
    var map_extent: float = 25.0
    var marker_states: Dictionary = {}

    func _ready() -> void:
        map_extent = zoom_levels[zoom_index]

    func _gui_input(event: InputEvent) -> void:
        if event is InputEventScreenTouch and event.pressed:
            _cycle_zoom()
            accept_event()
        elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
            _cycle_zoom()
            accept_event()

    func _cycle_zoom() -> void:
        zoom_index = (zoom_index + 1) % zoom_levels.size()
        map_extent = zoom_levels[zoom_index]
        queue_redraw()

    func _process(delta: float) -> void:
        for marker_key in marker_states.keys():
            var existing_state: Dictionary = marker_states[marker_key]
            existing_state["target"] = 0.0
            marker_states[marker_key] = existing_state
        if is_instance_valid(tracked_player):
            var own_team := str(tracked_player.get("team"))
            var friendly_group := "blue_team" if own_team == "blue" else "red_team"
            var enemy_group := "red_team" if own_team == "blue" else "blue_team"
            var inset := Rect2(Vector2(8, 8), size - Vector2(16, 16))
            for actor in get_tree().get_nodes_in_group(enemy_group):
                _update_actor_marker(actor, inset, Color(1.0, 0.27, 0.25), 4.2)
            for actor in get_tree().get_nodes_in_group(friendly_group):
                if actor != tracked_player:
                    _update_actor_marker(actor, inset, Color(0.25, 0.76, 1.0), 3.8)
        for marker_key in marker_states.keys():
            var state: Dictionary = marker_states[marker_key]
            var alpha := float(state.get("alpha", 0.0))
            var target := float(state.get("target", 0.0))
            alpha = move_toward(alpha, target, delta * 4.5)
            state["alpha"] = alpha
            if alpha <= 0.01 and target <= 0.0:
                marker_states.erase(marker_key)
            else:
                marker_states[marker_key] = state
        queue_redraw()

    func _draw() -> void:
        var map_rect := Rect2(Vector2.ZERO, size)
        draw_rect(map_rect, Color(0.018, 0.035, 0.045, 0.88), true)
        draw_rect(map_rect, Color(0.42, 0.57, 0.62, 0.95), false, 2.0)
        var inset := Rect2(Vector2(8, 8), size - Vector2(16, 16))
        var center := inset.position + inset.size * 0.5
        draw_rect(inset, Color(0.10, 0.16, 0.16, 0.55), true)
        for division in range(1, 4):
            var fraction := float(division) / 4.0
            var gx := inset.position.x + inset.size.x * fraction
            var gy := inset.position.y + inset.size.y * fraction
            draw_line(Vector2(gx, inset.position.y), Vector2(gx, inset.end.y), Color(0.42, 0.57, 0.54, 0.20), 1.0)
            draw_line(Vector2(inset.position.x, gy), Vector2(inset.end.x, gy), Color(0.42, 0.57, 0.54, 0.20), 1.0)
        draw_line(Vector2(center.x, inset.position.y), Vector2(center.x, inset.end.y), Color(0.55, 0.72, 0.68, 0.28), 1.0)
        draw_line(Vector2(inset.position.x, center.y), Vector2(inset.end.x, center.y), Color(0.55, 0.72, 0.68, 0.28), 1.0)
        if not is_instance_valid(tracked_player):
            return
        for marker_state_value in marker_states.values():
            var marker_state: Dictionary = marker_state_value
            var marker_alpha := float(marker_state.get("alpha", 0.0))
            if marker_alpha <= 0.01:
                continue
            var marker_point: Vector2 = marker_state.get("point", Vector2.ZERO)
            var marker_color: Color = marker_state.get("color", Color.WHITE)
            var marker_radius: float = float(marker_state.get("radius", 4.0))
            var shadow_color := Color(0.015, 0.025, 0.03, 0.9 * marker_alpha)
            marker_color.a *= marker_alpha
            draw_circle(marker_point, marker_radius + 1.2, shadow_color)
            draw_circle(marker_point, marker_radius, marker_color)
        var player_point := center
        var triangle := PackedVector2Array([player_point + Vector2(0, -7), player_point + Vector2(4.5, 5), player_point + Vector2(-4.5, 5)])
        draw_colored_polygon(triangle, Color(1.0, 0.91, 0.48))
        draw_polyline(PackedVector2Array([triangle[0], triangle[1], triangle[2], triangle[0]]), Color(0.035, 0.045, 0.04), 1.2)
        var zoom_text := "РАДАР  x%d" % (zoom_index + 1)
        draw_string(ThemeDB.fallback_font, Vector2(10, size.y - 7), zoom_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.82, 0.89, 0.84, 0.9))

    func _update_actor_marker(actor: Node, inset: Rect2, marker_color: Color, radius: float) -> void:
        if not is_instance_valid(actor) or not actor is Node3D:
            return
        var actor_key := actor.get_instance_id()
        var state: Dictionary = marker_states.get(actor_key, {
            "point": Vector2.ZERO,
            "color": marker_color,
            "radius": radius,
            "alpha": 0.0,
            "target": 0.0
        })
        var alive_value: Variant = null
        for property_info in actor.get_property_list():
            if str(property_info.get("name", "")) == "is_alive":
                alive_value = actor.get("is_alive")
                break
        var point := _world_to_map((actor as Node3D).global_position, inset)
        var is_visible := (alive_value == null or bool(alive_value)) and inset.has_point(point)
        var was_detected := bool(state.get("detected", false))
        if is_visible:
            state["point"] = point
            state["color"] = marker_color
            state["radius"] = radius
            state["target"] = 1.0
            if marker_color.r > marker_color.b and not was_detected:
                enemy_detected.emit()
            state["detected"] = true
        else:
            state["target"] = 0.0
            state["detected"] = false
        marker_states[actor_key] = state

    func _world_to_map(world_position: Vector3, inset: Rect2) -> Vector2:
        if not is_instance_valid(tracked_player):
            return inset.position + inset.size * 0.5
        var relative := world_position - tracked_player.global_position
        var right_3d := tracked_player.global_transform.basis.x
        var forward_3d := -tracked_player.global_transform.basis.z
        var right := Vector2(right_3d.x, right_3d.z).normalized()
        var forward := Vector2(forward_3d.x, forward_3d.z).normalized()
        var local_x := relative.x * right.x + relative.z * right.y
        var local_forward := relative.x * forward.x + relative.z * forward.y
        var normalized_x := 0.5 + local_x / (map_extent * 2.0)
        var normalized_y := 0.5 - local_forward / (map_extent * 2.0)
        return Vector2(inset.position.x + normalized_x * inset.size.x, inset.position.y + normalized_y * inset.size.y)


class DamageDirectionIndicator:
    extends Control

    var direction_angle: float = 0.0
    var remaining_time: float = 0.0
    const DISPLAY_TIME: float = 0.85

    func show_direction(angle: float) -> void:
        direction_angle = angle
        remaining_time = DISPLAY_TIME
        queue_redraw()

    func _process(delta: float) -> void:
        if remaining_time > 0.0:
            remaining_time = maxf(remaining_time - delta, 0.0)
            queue_redraw()

    func _draw() -> void:
        if remaining_time <= 0.0:
            return
        var fade := clampf(remaining_time / DISPLAY_TIME, 0.0, 1.0)
        var direction := Vector2(sinf(direction_angle), -cosf(direction_angle))
        var perpendicular := Vector2(-direction.y, direction.x)
        var center := size * 0.5
        var marker_center := center + direction * 116.0
        var tip := marker_center + direction * 12.0
        var base_left := marker_center - direction * 9.0 + perpendicular * 9.0
        var base_right := marker_center - direction * 9.0 - perpendicular * 9.0
        var points := PackedVector2Array([tip, base_left, base_right])
        draw_colored_polygon(points, Color(0.10, 0.015, 0.015, 0.92 * fade))
        draw_polyline(PackedVector2Array([tip, base_left, base_right, tip]), Color(1.0, 0.25, 0.18, fade), 2.0, true)

