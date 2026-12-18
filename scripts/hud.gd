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

func _ready():
    score_label = Label.new()
    score_label.position = Vector2(25, 20)
    score_label.add_theme_font_size_override("font_size", 28)
    score_label.add_theme_color_override("font_color", Color.WHITE)
    add_child(score_label)

    health_label = Label.new()
    health_label.position = Vector2(25, 65)
    health_label.add_theme_font_size_override("font_size", 24)
    health_label.add_theme_color_override("font_color", Color.LIGHT_GREEN)
    add_child(health_label)

    create_health_bar()
    create_crosshair()
    update_hud()

func set_player(value: Node):
    player_ref = value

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

func _notification(what):
    if what == NOTIFICATION_WM_SIZE_CHANGED:
        var center = get_viewport().get_visible_rect().size * 0.5
        var pieces = [Vector2(-2, -15), Vector2(-2, 9), Vector2(-15, -2), Vector2(9, -2), Vector2(-2, -2)]
        for i in range(crosshair_parts.size()):
            crosshair_parts[i].position = center + pieces[i]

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
