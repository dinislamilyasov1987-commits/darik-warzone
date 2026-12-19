extends Node

signal status_changed(message: String)
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal connection_established
signal connection_failed
signal server_disconnected

const DEFAULT_PORT := 24560
const MAX_CLIENTS := 10

var peer: ENetMultiplayerPeer
var is_host := false
var player_teams: Dictionary = {}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func host_game(port: int = DEFAULT_PORT, max_clients: int = MAX_CLIENTS) -> Error:
	disconnect_from_game()
	peer = ENetMultiplayerPeer.new()
	var result := peer.create_server(port, max_clients)
	if result != OK:
		peer = null
		status_changed.emit("Не удалось создать комнату. Код ошибки: %s" % error_string(result))
		return result
	multiplayer.multiplayer_peer = peer
	is_host = true
	status_changed.emit("Комната создана. Ожидание игроков…")
	return OK

func join_game(address: String, port: int = DEFAULT_PORT) -> Error:
	var clean_address := address.strip_edges()
	if clean_address.is_empty():
		status_changed.emit("Введите адрес сервера.")
		return ERR_INVALID_PARAMETER
	disconnect_from_game()
	peer = ENetMultiplayerPeer.new()
	var result := peer.create_client(clean_address, port)
	if result != OK:
		peer = null
		status_changed.emit("Не удалось начать подключение. Код ошибки: %s" % error_string(result))
		return result
	multiplayer.multiplayer_peer = peer
	is_host = false
	status_changed.emit("Подключение к комнате…")
	return OK

func disconnect_from_game() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	peer = null
	is_host = false
	status_changed.emit("Не в сети.")

func get_connected_player_ids() -> PackedInt32Array:
	return multiplayer.get_peers()

func get_player_count() -> int:
	return multiplayer.get_peers().size() + (1 if multiplayer.has_multiplayer_peer() and multiplayer.is_server() else 0)

func _on_peer_connected(peer_id: int) -> void:
	player_connected.emit(peer_id)
	status_changed.emit("Игрок подключился: %d" % peer_id)

func _on_peer_disconnected(peer_id: int) -> void:
	player_disconnected.emit(peer_id)
	status_changed.emit("Игрок отключился: %d" % peer_id)

func _on_connected_to_server() -> void:
	connection_established.emit()
	status_changed.emit("Подключение установлено.")

func _on_connection_failed() -> void:
	connection_failed.emit()
	status_changed.emit("Не удалось подключиться к серверу.")

func _on_server_disconnected() -> void:
	server_disconnected.emit()
	status_changed.emit("Соединение с сервером потеряно.")
