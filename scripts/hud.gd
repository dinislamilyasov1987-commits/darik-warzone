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
var crosshair_parts = []
var third_person_dot: ColorRect
var third_person_dot_outline: ColorRect
var match_label
var match_manager
var ammo_label
var countdown_label: Label
var end_screen_shown := false
var end_overlay: ColorRect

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

func set_countdown(message: String):
    if is_instance_valid(countdown_label):
        countdown_label.text = message

func set_player(value: Node):
    player_ref = value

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
    end_overlay.color = Color(0.015, 0.025, 0.04, 0.88)
    end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    end_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(end_overlay)

    var panel = PanelContainer.new()
    panel.anchor_left = 0.04
    panel.anchor_top = 0.04
    panel.anchor_right = 0.96
    panel.anchor_bottom = 0.96
    panel.offset_left = 0
    panel.offset_top = 0
    panel.offset_right = 0
    panel.offset_bottom = 0
    var style = StyleBoxFlat.new()
    style.bg_color = Color(0.055, 0.075, 0.095, 0.98)
    style.border_color = Color(0.35, 0.48, 0.58, 1.0)
    style.set_border_width_all(2)
    style.set_corner_radius_all(16)
    style.content_margin_left = 24
    style.content_margin_right = 24
    style.content_margin_top = 18
    style.content_margin_bottom = 18
    panel.add_theme_stylebox_override("panel", style)
    end_overlay.add_child(panel)

    var layout = VBoxContainer.new()
    layout.add_theme_constant_override("separation", 10)
    panel.add_child(layout)

    var title = Label.new()
    title.text = "МАТЧ ОКОНЧЕН"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 30)
    title.add_theme_color_override("font_color", Color(1.0, 0.83, 0.38))
    layout.add_child(title)

    var result = Label.new()
    result.text = "НИЧЬЯ" if blue == red else ("СИНЯЯ КОМАНДА ПОБЕДИЛА" if blue > red else "КРАСНАЯ КОМАНДА ПОБЕДИЛА")
    result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    result.add_theme_font_size_override("font_size", 21)
    result.add_theme_color_override("font_color", Color.WHITE)
    result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    layout.add_child(result)

    var score = Label.new()
    score.text = "СИНИЕ  %d  :  %d  КРАСНЫЕ" % [blue, red]
    score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    score.add_theme_font_size_override("font_size", 25)
    score.add_theme_color_override("font_color", Color(0.75, 0.86, 1.0))
    layout.add_child(score)

    var results_scroll = ScrollContainer.new()
    results_scroll.name = "ResultsScroll"
    results_scroll.custom_minimum_size = Vector2(0, 150)
    results_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    results_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    layout.add_child(results_scroll)

    var teams_row = HBoxContainer.new()
    teams_row.add_theme_constant_override("separation", 18)
    teams_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    results_scroll.add_child(teams_row)

    var blue_column = _create_result_team_column("СИНЯЯ КОМАНДА", Color(0.30, 0.65, 1.0))
    var red_column = _create_result_team_column("КРАСНАЯ КОМАНДА", Color(1.0, 0.38, 0.38))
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
        var row := Label.new()
        row.text = "%s     %d" % [str(stat.get("name", "Боец")), int(stat.get("kills", 0))]
        row.add_theme_font_size_override("font_size", 17)
        row.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
        row.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
        group_list.add_child(row)

    var menu_button = Button.new()
    menu_button.text = "В ГЛАВНОЕ МЕНЮ"
    menu_button.custom_minimum_size = Vector2(0, 54)
    menu_button.add_theme_font_size_override("font_size", 20)
    menu_button.pressed.connect(_return_to_menu)
    layout.add_child(menu_button)

    var replay_button = Button.new()
    replay_button.text = "ИГРАТЬ СНОВА"
    replay_button.custom_minimum_size = Vector2(0, 54)
    replay_button.add_theme_font_size_override("font_size", 20)
    replay_button.pressed.connect(_restart_match)
    layout.add_child(replay_button)

func _create_result_team_column(column_title: String, title_color: Color) -> VBoxContainer:
    var column := VBoxContainer.new()
    column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    column.add_theme_constant_override("separation", 7)
    var heading := Label.new()
    heading.text = column_title
    heading.add_theme_font_size_override("font_size", 18)
    heading.add_theme_color_override("font_color", title_color)
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    column.add_child(heading)
    column.add_child(HSeparator.new())

    var players_heading := Label.new()
    players_heading.text = "РЕАЛЬНЫЕ ИГРОКИ"
    players_heading.add_theme_font_size_override("font_size", 15)
    players_heading.add_theme_color_override("font_color", Color(0.95, 0.88, 0.62))
    column.add_child(players_heading)
    var players_list := VBoxContainer.new()
    players_list.name = "PlayersList"
    players_list.add_theme_constant_override("separation", 4)
    column.add_child(players_list)

    var bots_heading := Label.new()
    bots_heading.text = "БОТЫ"
    bots_heading.add_theme_font_size_override("font_size", 15)
    bots_heading.add_theme_color_override("font_color", Color(0.66, 0.75, 0.82))
    column.add_child(bots_heading)
    var bots_list := VBoxContainer.new()
    bots_list.name = "BotsList"
    bots_list.add_theme_constant_override("separation", 4)
    column.add_child(bots_list)
    return column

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

func _process(_delta):
    if is_instance_valid(player_ref):
        set_health(player_ref.health)
        var show_third_person_dot = not player_ref.first_person
        var hide_center_crosshair = player_ref.first_person and player_ref.aiming
        for mark in crosshair_parts:
            mark.visible = not show_third_person_dot and not hide_center_crosshair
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
            ammo_label.text = weapon_name + "  |  %d / %d" % [player_ref.ammo_by_weapon[weapon_index], player_ref.max_ammo_by_weapon[weapon_index]]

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
