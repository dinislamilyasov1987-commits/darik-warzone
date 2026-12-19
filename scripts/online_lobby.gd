extends Control

var address_input: LineEdit
var status_label: Label
var players_label: Label
var blue_roster_list: VBoxContainer
var red_roster_list: VBoxContainer
var blue_header: Label
var red_header: Label
var create_button: Button
var join_button: Button
var start_button: Button
var room_players: Dictionary = {}
var room_teams: Dictionary = {}
var selected_team := "red"
var blue_button: Button
var red_button: Button
var local_player_name := "Игрок"

const PANEL_COLOR := Color(0.055, 0.075, 0.075, 0.98)
const ACCENT := Color(0.78, 0.84, 0.57)
const MUTED := Color(0.62, 0.68, 0.64)

func _ready() -> void:
	local_player_name = _load_local_player_name()
	_build_ui()
	NetworkManager.status_changed.connect(_on_network_status)
	NetworkManager.player_connected.connect(_on_network_peer_connected)
	NetworkManager.player_disconnected.connect(_on_network_peer_disconnected)
	NetworkManager.connection_established.connect(_on_connection_established)
	NetworkManager.connection_failed.connect(_refresh_players)
	NetworkManager.server_disconnected.connect(_on_server_disconnected)
	_refresh_players()
	_refresh_roster()
	_update_team_buttons()

func _exit_tree() -> void:
	if NetworkManager.status_changed.is_connected(_on_network_status):
		NetworkManager.status_changed.disconnect(_on_network_status)
	if NetworkManager.player_connected.is_connected(_on_network_peer_connected):
		NetworkManager.player_connected.disconnect(_on_network_peer_connected)
	if NetworkManager.player_disconnected.is_connected(_on_network_peer_disconnected):
		NetworkManager.player_disconnected.disconnect(_on_network_peer_disconnected)
	if NetworkManager.connection_established.is_connected(_on_connection_established):
		NetworkManager.connection_established.disconnect(_on_connection_established)
	if NetworkManager.connection_failed.is_connected(_refresh_players):
		NetworkManager.connection_failed.disconnect(_refresh_players)
	if NetworkManager.server_disconnected.is_connected(_on_server_disconnected):
		NetworkManager.server_disconnected.disconnect(_on_server_disconnected)

func _load_local_player_name() -> String:
	var config := ConfigFile.new()
	var result := config.load("user://player.cfg")
	var nickname := "Игрок"
	if result == OK:
		nickname = str(config.get_value("player", "name", "Игрок"))
	nickname = nickname.strip_edges().substr(0, 20)
	return nickname if not nickname.is_empty() else "Игрок"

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
	title.add_theme_color_override("font_color", ACCENT)
	add_child(title)

	var subtitle := Label.new()
	subtitle.text = "СЕТЕВАЯ КОМНАТА"
	subtitle.position = Vector2(74, 105)
	subtitle.size = Vector2(600, 30)
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", MUTED)
	add_child(subtitle)

	var panel := Panel.new()
	panel.position = Vector2(70, 165)
	panel.size = Vector2(760, 480)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL_COLOR
	panel_style.border_color = Color(0.22, 0.29, 0.25)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var section := Label.new()
	section.text = "ПОДКЛЮЧЕНИЕ"
	section.position = Vector2(28, 24)
	section.size = Vector2(320, 34)
	section.add_theme_font_size_override("font_size", 21)
	section.add_theme_color_override("font_color", Color(0.9, 0.93, 0.86))
	panel.add_child(section)

	create_button = Button.new()
	create_button.text = "СОЗДАТЬ КОМНАТУ"
	create_button.position = Vector2(28, 72)
	create_button.size = Vector2(320, 54)
	create_button.add_theme_font_size_override("font_size", 18)
	create_button.pressed.connect(_create_room)
	panel.add_child(create_button)

	var address_title := Label.new()
	address_title.text = "АДРЕС СЕРВЕРА"
	address_title.position = Vector2(28, 145)
	address_title.size = Vector2(320, 24)
	address_title.add_theme_font_size_override("font_size", 14)
	address_title.add_theme_color_override("font_color", ACCENT)
	panel.add_child(address_title)

	address_input = LineEdit.new()
	address_input.position = Vector2(28, 176)
	address_input.size = Vector2(320, 44)
	address_input.placeholder_text = "IP-адрес комнаты"
	address_input.text = "127.0.0.1"
	address_input.add_theme_font_size_override("font_size", 16)
	panel.add_child(address_input)

	join_button = Button.new()
	join_button.text = "ПОДКЛЮЧИТЬСЯ"
	join_button.position = Vector2(28, 232)
	join_button.size = Vector2(320, 48)
	join_button.add_theme_font_size_override("font_size", 16)
	join_button.pressed.connect(_join_room)
	panel.add_child(join_button)

	status_label = Label.new()
	status_label.position = Vector2(28, 285)
	status_label.size = Vector2(320, 54)
	status_label.text = "Создай комнату или введи адрес сервера."
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.add_theme_color_override("font_color", Color(0.86, 0.9, 0.84))
	panel.add_child(status_label)

	var team_title := Label.new()
	team_title.text = "ВЫБЕРИ КОМАНДУ"
	team_title.position = Vector2(28, 334)
	team_title.size = Vector2(320, 22)
	team_title.add_theme_font_size_override("font_size", 13)
	team_title.add_theme_color_override("font_color", ACCENT)
	panel.add_child(team_title)

	blue_button = Button.new()
	blue_button.text = "СИНИЕ"
	blue_button.position = Vector2(28, 357)
	blue_button.size = Vector2(150, 40)
	blue_button.pressed.connect(_select_team.bind("blue"))
	panel.add_child(blue_button)

	red_button = Button.new()
	red_button.text = "КРАСНЫЕ"
	red_button.position = Vector2(190, 357)
	red_button.size = Vector2(158, 40)
	red_button.pressed.connect(_select_team.bind("red"))
	panel.add_child(red_button)

	start_button = Button.new()
	start_button.text = "НАЧАТЬ БОЙ"
	start_button.position = Vector2(28, 405)
	start_button.size = Vector2(320, 48)
	start_button.add_theme_font_size_override("font_size", 18)
	start_button.pressed.connect(_start_online_match)
	start_button.disabled = true
	panel.add_child(start_button)

	var roster_panel := Panel.new()
	roster_panel.position = Vector2(376, 24)
	roster_panel.size = Vector2(354, 378)
	var roster_style := StyleBoxFlat.new()
	roster_style.bg_color = Color(0.025, 0.04, 0.04, 0.96)
	roster_style.border_color = Color(0.20, 0.27, 0.23)
	roster_style.set_border_width_all(1)
	roster_style.set_corner_radius_all(8)
	roster_panel.add_theme_stylebox_override("panel", roster_style)
	panel.add_child(roster_panel)

	var roster_title := Label.new()
	roster_title.text = "СОСТАВ КОМНАТЫ"
	roster_title.position = Vector2(18, 15)
	roster_title.size = Vector2(310, 28)
	roster_title.add_theme_font_size_override("font_size", 17)
	roster_title.add_theme_color_override("font_color", ACCENT)
	roster_panel.add_child(roster_title)

	players_label = Label.new()
	players_label.position = Vector2(18, 47)
	players_label.size = Vector2(310, 24)
	players_label.text = "ИГРОКОВ: 0 / 11"
	players_label.add_theme_font_size_override("font_size", 13)
	players_label.add_theme_color_override("font_color", MUTED)
	roster_panel.add_child(players_label)

	var roster_divider := ColorRect.new()
	roster_divider.position = Vector2(18, 78)
	roster_divider.size = Vector2(318, 1)
	roster_divider.color = Color(0.25, 0.32, 0.27)
	roster_panel.add_child(roster_divider)

	var teams_row := HBoxContainer.new()
	teams_row.position = Vector2(12, 88)
	teams_row.size = Vector2(330, 274)
	teams_row.add_theme_constant_override("separation", 10)
	roster_panel.add_child(teams_row)

	var blue_column := VBoxContainer.new()
	blue_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blue_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	blue_column.add_theme_constant_override("separation", 6)
	teams_row.add_child(blue_column)

	blue_header = Label.new()
	blue_header.text = "СИНИЕ  •  0"
	blue_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	blue_header.add_theme_font_size_override("font_size", 14)
	blue_header.add_theme_color_override("font_color", Color(0.35, 0.62, 1.0))
	blue_column.add_child(blue_header)

	var blue_scroll := ScrollContainer.new()
	blue_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	blue_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blue_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	blue_column.add_child(blue_scroll)

	blue_roster_list = VBoxContainer.new()
	blue_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	blue_roster_list.add_theme_constant_override("separation", 6)
	blue_scroll.add_child(blue_roster_list)

	var red_column := VBoxContainer.new()
	red_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	red_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	red_column.add_theme_constant_override("separation", 6)
	teams_row.add_child(red_column)

	red_header = Label.new()
	red_header.text = "КРАСНЫЕ  •  0"
	red_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	red_header.add_theme_font_size_override("font_size", 14)
	red_header.add_theme_color_override("font_color", Color(1.0, 0.38, 0.34))
	red_column.add_child(red_header)

	var red_scroll := ScrollContainer.new()
	red_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	red_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	red_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	red_column.add_child(red_scroll)

	red_roster_list = VBoxContainer.new()
	red_roster_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	red_roster_list.add_theme_constant_override("separation", 6)
	red_scroll.add_child(red_roster_list)

	var back_button := Button.new()
	back_button.text = "←  НАЗАД В МЕНЮ"
	back_button.position = Vector2(70, 620)
	back_button.size = Vector2(260, 48)
	back_button.add_theme_font_size_override("font_size", 17)
	back_button.pressed.connect(_back_to_menu)
	add_child(back_button)

func _select_team(team: String) -> void:
	selected_team = "red" if team == "red" else "blue"
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		rpc_id(1, "request_team_change", selected_team)
	elif multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		room_teams[1] = selected_team
		NetworkManager.player_teams = room_teams.duplicate(true)
		_broadcast_room_players()
		_update_team_buttons()
	_update_team_buttons()

func _update_team_buttons() -> void:
	if is_instance_valid(blue_button):
		blue_button.disabled = selected_team == "blue"
	if is_instance_valid(red_button):
		red_button.disabled = selected_team == "red"

@rpc("any_peer", "call_remote", "reliable")
func request_team_change(team: String) -> void:
	if not multiplayer.is_server():
		return
	var sender := multiplayer.get_remote_sender_id()
	if not room_players.has(sender):
		return
	room_teams[sender] = "red" if team == "red" else "blue"
	_broadcast_room_players()

func _create_room() -> void:
	var result: Error = NetworkManager.host_game()
	if result == OK:
		room_players.clear()
		room_teams.clear()
		selected_team = "blue"
		room_players[1] = local_player_name
		room_teams[1] = selected_team
		NetworkManager.player_teams = room_teams.duplicate(true)
		_broadcast_room_players()
		_on_network_status("Комната создана. Ожидаем участников.")

func _join_room() -> void:
	var result: Error = NetworkManager.join_game(address_input.text)
	if result == OK:
		status_label.text = "Подключаемся к " + address_input.text.strip_edges() + "…"

func _on_connection_established() -> void:
	if multiplayer.has_multiplayer_peer() and not multiplayer.is_server():
		rpc_id(1, "submit_player_name", local_player_name, selected_team)
		status_label.text = "Связь установлена. Получаем список игроков…"
	_refresh_players()

func _on_network_peer_connected(peer_id: int) -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		room_players[peer_id] = "Игрок %d" % peer_id
		var blue_count := 0
		var red_count := 0
		for assigned_team in room_teams.values():
			if str(assigned_team) == "blue":
				blue_count += 1
			else:
				red_count += 1
		var default_team := "red"
		if blue_count < red_count:
			default_team = "blue"
		elif blue_count == red_count:
			var last_peer_id := 1
			for existing_id in room_teams.keys():
				if int(existing_id) > last_peer_id:
					last_peer_id = int(existing_id)
			var last_team := str(room_teams.get(last_peer_id, "blue"))
			default_team = "red" if last_team == "blue" else "blue"
		room_teams[peer_id] = default_team
		_broadcast_room_players()
	_refresh_players()

func _on_network_peer_disconnected(peer_id: int) -> void:
	if room_players.has(peer_id):
		room_players.erase(peer_id)
		room_teams.erase(peer_id)
		_broadcast_room_players()
	_refresh_players()

func _on_server_disconnected() -> void:
	room_players.clear()
	room_teams.clear()
	NetworkManager.player_teams.clear()
	_refresh_roster()
	_refresh_players()
	if is_instance_valid(status_label):
		status_label.text = "Связь с комнатой потеряна."

func _on_network_status(message: String) -> void:
	if is_instance_valid(status_label):
		status_label.text = message
	_refresh_players()

func _refresh_players(_peer_id: int = 0) -> void:
	if not is_instance_valid(players_label):
		return
	var count := NetworkManager.get_player_count()
	players_label.text = "ИГРОКОВ: %d / %d" % [count, NetworkManager.MAX_CLIENTS + 1]
	if is_instance_valid(start_button):
		var is_host := multiplayer.has_multiplayer_peer() and multiplayer.is_server()
		start_button.disabled = not is_host or count < 2

func _refresh_roster() -> void:
	if not is_instance_valid(blue_roster_list) or not is_instance_valid(red_roster_list):
		return
	for child in blue_roster_list.get_children():
		child.queue_free()
	for child in red_roster_list.get_children():
		child.queue_free()
	var ids: Array = room_players.keys()
	ids.sort()
	var blue_count := 0
	var red_count := 0
	for peer_id in ids:
		var team_name := str(room_teams.get(peer_id, "blue"))
		var target_list: VBoxContainer = blue_roster_list if team_name == "blue" else red_roster_list
		if team_name == "blue":
			blue_count += 1
		else:
			red_count += 1
		var row := PanelContainer.new()
		var row_style := StyleBoxFlat.new()
		row_style.bg_color = Color(0.09, 0.12, 0.105)
		row_style.set_corner_radius_all(5)
		row.add_theme_stylebox_override("panel", row_style)
		row.custom_minimum_size = Vector2(0, 38)
		var name_label := Label.new()
		var role := "  •  ХОСТ" if int(peer_id) == 1 else ""
		name_label.text = str(room_players[peer_id]) + role
		name_label.add_theme_font_size_override("font_size", 13)
		name_label.add_theme_color_override("font_color", ACCENT if int(peer_id) == 1 else Color(0.88, 0.91, 0.85))
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(name_label)
		target_list.add_child(row)
	if is_instance_valid(blue_header):
		blue_header.text = "СИНИЕ  •  %d" % blue_count
	if is_instance_valid(red_header):
		red_header.text = "КРАСНЫЕ  •  %d" % red_count
	if ids.is_empty():
		var empty_blue := Label.new()
		empty_blue.text = "Ожидание…"
		empty_blue.add_theme_color_override("font_color", MUTED)
		blue_roster_list.add_child(empty_blue)
		var empty_red := Label.new()
		empty_red.text = "Ожидание…"
		empty_red.add_theme_color_override("font_color", MUTED)
		red_roster_list.add_child(empty_red)

func _broadcast_room_players() -> void:
	_refresh_roster()
	_refresh_players()
	if multiplayer.has_multiplayer_peer() and multiplayer.is_server():
		rpc("receive_room_players", room_players, room_teams)

@rpc("any_peer", "call_remote", "reliable")
func submit_player_name(nickname: String, preferred_team: String = "red") -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var clean_name := nickname.strip_edges().substr(0, 20)
	if clean_name.is_empty():
		clean_name = "Игрок %d" % sender_id
	room_players[sender_id] = clean_name
	var team := "red" if preferred_team == "red" else "blue"
	room_teams[sender_id] = team
	_broadcast_room_players()

@rpc("authority", "call_remote", "reliable")
func receive_room_players(players: Dictionary, teams: Dictionary) -> void:
	room_players = players.duplicate(true)
	room_teams = teams.duplicate(true)
	NetworkManager.player_teams = room_teams.duplicate(true)
	selected_team = str(room_teams.get(multiplayer.get_unique_id(), "red"))
	_update_team_buttons()
	_refresh_roster()
	_refresh_players()

func _back_to_menu() -> void:
	NetworkManager.disconnect_from_game()
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

func _start_online_match() -> void:
	if not multiplayer.has_multiplayer_peer() or not multiplayer.is_server():
		return
	if NetworkManager.get_player_count() < 2:
		return
	rpc("begin_online_match", room_teams)

@rpc("authority", "call_local", "reliable")
func begin_online_match(teams: Dictionary) -> void:
	NetworkManager.player_teams = teams.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/main.tscn")
