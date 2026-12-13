
extends Control

func _ready():
	_create_menu()


func _create_menu():
	var background = ColorRect.new()
	background.color = Color(0.06, 0.09, 0.07)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var title = Label.new()
	title.text = "DARIK WARZONE"
	title.position = Vector2(0, 130)
	title.size = Vector2(1280, 100)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Color(0.8, 0.85, 0.7))
	add_child(title)

	var subtitle = Label.new()
	subtitle.text = "TACTICAL COMBAT"
	subtitle.position = Vector2(0, 225)
	subtitle.size = Vector2(1280, 40)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 24)
	subtitle.add_theme_color_override("font_color", Color.GRAY)
	add_child(subtitle)

	var play_button = _create_button("ИГРАТЬ", 330)
	play_button.pressed.connect(_start_game)
	add_child(play_button)

	var settings_button = _create_button("НАСТРОЙКИ", 420)
	settings_button.pressed.connect(_show_settings)
	add_child(settings_button)

	var exit_button = _create_button("ВЫХОД", 510)
	exit_button.pressed.connect(_exit_game)
	add_child(exit_button)


func _create_button(button_text: String, y: float) -> Button:
	var button = Button.new()
	button.text = button_text
	button.position = Vector2(440, y)
	button.size = Vector2(400, 65)
	button.add_theme_font_size_override("font_size", 28)
	return button


func _start_game():
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _show_settings():
	var dialog = AcceptDialog.new()
	dialog.title = "НАСТРОЙКИ"
	dialog.dialog_text = "Настройки игры появятся здесь."
	add_child(dialog)
	dialog.popup_centered()


func _exit_game():
	get_tree().quit()

