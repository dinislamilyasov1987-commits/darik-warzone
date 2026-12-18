extends Control

var address_input: LineEdit
var status_label: Label
var players_label: Label
var create_button: Button
var join_button: Button
var start_button: Button

func _ready() -> void:
	_build_ui()
	NetworkManager.status_changed.connect(_on_network_status)
	NetworkManager.player_connected.connect(_refresh_players)
	NetworkManager.player_disconnected.connect(_refresh_players)
	NetworkManager.connection_established.connect(_refresh_players)
	_refresh_players()

func _exit_tree() -> void:
	if NetworkManager.status_changed.is_connected(_on_network_status):
		NetworkManager.status_changed.disconnect(_on_network_status)
	if NetworkManager.player_connected.is_connected(_refresh_players):
		NetworkManager.player_connected.disconnect(_refresh_players)
	if NetworkManager.player_disconnected.is_connected(_refresh_players):
		NetworkManager.player_disconnected.disconnect(_refresh_players)
	if NetworkManager.connection_established.is_connected(_refresh_players):
		NetworkManager.connection_established.disconnect(_refresh_players)

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color(0.018, 0.027, 0.03)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var title := Label.new()
	title.text = "DARIK WARZONE  /  ONLINE"
	title.position = Vector2(70, 48)
	title.size = Vector2(900, 55)
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.78, 0.84, 0.57))
	add_child(title)

	var subtitle := Label.new()
	subtitle.text = "СЕТЕВАЯ КОМНАТА"
	subtitle.position = Vector2(74, 105)
	subtitle.size = Vector2(600, 30)
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color(0.62, 0.68, 0.64))
	add_child(subtitle)

	var panel := Panel.new()
	panel.position = Vector2(70, 165)
	panel.size = Vector2(760, 420)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.075, 0.075, 0.97)
	style.border_color = Color(0.22, 0.29, 0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var section := Label.new()
	section.text = "ПОДКЛЮЧЕНИЕ"
	section.position = Vector2(32, 28)
	section.size = Vector2(650, 34)
	section.add_theme_font_size_override("font_size", 22)
	section.add_theme_color_override("font_color", Color(0.9, 0.93, 0.86))
	panel.add_child(section)

	create_button = Button.new()
	create_button.text = "СОЗДАТЬ КОМНАТУ"
	create_button.position = Vector2(32, 90)
	create_button.size = Vector2(320, 58)
	create_button.add_theme_font_size_override("font_size", 19)
	create_button.pressed.connect(_create_room)
	panel.add_child(create_button)

	var address_title := Label.new()
	address_title.text = "АДРЕС СЕРВЕРА"
	address_title.position = Vector2(32, 178)
	address_title.size = Vector2(650, 28)
	address_title.add_theme_font_size_override("font_size", 15)
	address_title.add_theme_color_override("font_color", Color(0.78, 0.84, 0.57))
	panel.add_child(address_title)

	address_input = LineEdit.new()
	address_input.position = Vector2(32, 215)
	address_input.size = Vector2(440, 48)
	address_input.placeholder_text = "Например: 192.168.1.10"
	address_input.text = "127.0.0.1"
	address_input.add_theme_font_size_override("font_size", 18)
	panel.add_child(address_input)

	join_button = Button.new()
	join_button.text = "ПОДКЛЮЧИТЬСЯ"
	join_button.position = Vector2(490, 215)
	join_button.size = Vector2(235, 48)
	join_button.add_theme_font_size_override("font_size", 17)
	join_button.pressed.connect(_join_room)
	panel.add_child(join_button)

	status_label = Label.new()
	status_label.position = Vector2(32, 290)
	status_label.size = Vector2(680, 38)
	status_label.text = "Не в сети. Создайте комнату или введите адрес сервера."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 16)
	status_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.84))
	panel.add_child(status_label)

	start_button = Button.new()
	start_button.text = "НАЧАТЬ МАТЧ"
	start_button.position = Vector2(32, 390)
	start_button.size = Vector2(320, 52)
	start_button.add_theme_font_size_override("font_size", 19)
	start_button.pressed.connect(_start_online_match)
	start_button.disabled = true
	panel.add_child(start_button)

	players_label = Label.new()
	players_label.position = Vector2(32, 340)
	players_label.size = Vector2(680, 42)
	players_label.text = "ИГРОКОВ В КОМНАТЕ: 0"
	players_label.add_theme_font_size_override("font_size", 18)
	players_label.add_theme_color_override("font_color", Color(0.78, 0.84, 0.57))
	panel.add_child(players_label)

	var back_button := Button.new()
	back_button.text = "←  НАЗАД В МЕНЮ"
	back_button.position = Vector2(70, 620)
	back_button.size = Vector2(260, 48)
	back_button.add_theme_font_size_override("font_size", 17)
	back_button.pressed.connect(_back_to_menu)
	add_child(back_button)

func _create_room() -> void:
	var result: Error = NetworkManager.host_game()
	if result == OK:
		_refresh_players()

func _join_room() -> void:
	var result: Error = NetworkManager.join_game(address_input.text)
	if result == OK:
		status_label.text = "Подключаемся к " + address_input.text.strip_edges() + "…"

func _on_network_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message
	_refresh_players()

func _refresh_players(_peer_id: int = 0) -> void:
	if not is_instance_valid(players_label):
		return
	var count := NetworkManager.get_player_count()
	players_label.text = "ИГРОКОВ В КОМНАТЕ: %d / %d" % [count, NetworkManager.MAX_CLIENTS + 1]
	if is_instance_valid(start_button):
		start_button.disabled = not multiplayer.is_server() or count < 2

func _back_to_menu() -> void:
	NetworkManager.disconnect_from_game()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")


func _start_online_match() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	rpc("begin_online_match")


@rpc("authority", "call_local", "reliable")
func begin_online_match() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
