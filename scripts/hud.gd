
extends CanvasLayer

var blue_score = 0
var red_score = 0
var health = 100

var score_label
var health_label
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

    create_crosshair()
    update_hud()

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
    update_hud()

func add_blue_point():
    blue_score += 1
    update_hud()

func add_red_point():
    red_score += 1
    update_hud()
