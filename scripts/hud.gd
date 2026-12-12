
extends CanvasLayer

var blue_score = 0
var red_score = 0
var health = 100

var score_label
var health_label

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

    update_hud()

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
