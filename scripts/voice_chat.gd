extends Node

signal status_changed(message: String)
signal mic_level_changed(level: float)
signal speaking_changed(peer_id: int, active: bool)

const CAPTURE_BUS_NAME := "VoiceCapture"
const MAX_CAPTURE_FRAMES := 1024
const VOICE_VOLUME_DB := -2.0

var capture_player: AudioStreamPlayer
var capture_effect: AudioEffectCapture
var capture_bus_index: int = -1
var push_to_talk_active := false
var remote_voice_players: Dictionary = {}
var remote_voice_playbacks: Dictionary = {}


func _ready() -> void:
    _setup_capture()
    status_changed.emit("ГОЛОС: МИКРОФОН ВЫКЛЮЧЕН")
    if NetworkManager.player_disconnected.is_connected(_on_peer_disconnected) == false:
        NetworkManager.player_disconnected.connect(_on_peer_disconnected)
    if NetworkManager.server_disconnected.is_connected(_on_server_disconnected) == false:
        NetworkManager.server_disconnected.connect(_on_server_disconnected)


func _setup_capture() -> void:
    capture_bus_index = AudioServer.get_bus_index(CAPTURE_BUS_NAME)
    if capture_bus_index < 0:
        capture_bus_index = AudioServer.bus_count
        AudioServer.add_bus(capture_bus_index)
        AudioServer.set_bus_name(capture_bus_index, CAPTURE_BUS_NAME)
    AudioServer.set_bus_send(capture_bus_index, "Master")
    # Keep microphone monitoring silent; the capture effect reads the input before bus output.
    AudioServer.set_bus_volume_db(capture_bus_index, -80.0)

    capture_effect = null
    for effect_index in range(AudioServer.get_bus_effect_count(capture_bus_index)):
        var existing_effect = AudioServer.get_bus_effect(capture_bus_index, effect_index)
        if existing_effect is AudioEffectCapture:
            capture_effect = existing_effect
            break
    if capture_effect == null:
        capture_effect = AudioEffectCapture.new()
        capture_effect.buffer_length = 0.25
        AudioServer.add_bus_effect(capture_bus_index, capture_effect)

    capture_player = AudioStreamPlayer.new()
    capture_player.name = "MicrophoneInput"
    capture_player.stream = AudioStreamMicrophone.new()
    capture_player.bus = CAPTURE_BUS_NAME
    add_child(capture_player)


func start_push_to_talk() -> void:
    if push_to_talk_active:
        return
    if not bool(ProjectSettings.get_setting("audio/driver/enable_input", false)):
        status_changed.emit("МИКРОФОН: ВКЛЮЧИ AUDIO INPUT В ПРОЕКТЕ")
        return
    if OS.has_feature("android"):
        var granted_permissions: PackedStringArray = OS.get_granted_permissions()
        if not granted_permissions.has("android.permission.RECORD_AUDIO"):
            OS.request_permissions()
            status_changed.emit("МИКРОФОН: РАЗРЕШИ ДОСТУП И НАЖМИ ЕЩЁ РАЗ")
            return
    if not is_instance_valid(capture_player) or capture_effect == null:
        status_changed.emit("МИКРОФОН: НЕ УДАЛОСЬ ЗАПУСТИТЬ")
        return
    capture_effect.clear_buffer()
    capture_player.play()
    push_to_talk_active = true
    _set_local_speaking(true)
    status_changed.emit("МИКРОФОН: ПЕРЕДАЧА ГОЛОСА")


func stop_push_to_talk() -> void:
    if not push_to_talk_active:
        return
    push_to_talk_active = false
    _set_local_speaking(false)
    if is_instance_valid(capture_player):
        capture_player.stop()
    if capture_effect != null:
        capture_effect.clear_buffer()
    mic_level_changed.emit(0.0)
    status_changed.emit("ГОЛОС: МИКРОФОН ВЫКЛЮЧЕН")


func _process(_delta: float) -> void:
    if not push_to_talk_active or capture_effect == null:
        return
    var available_frames: int = capture_effect.get_frames_available()
    if available_frames <= 0:
        return
    var frame_count: int = mini(available_frames, MAX_CAPTURE_FRAMES)
    var samples: PackedVector2Array = capture_effect.get_buffer(frame_count)
    if samples.is_empty():
        return

    var sum_squares := 0.0
    for sample in samples:
        var mono_sample: float = (sample.x + sample.y) * 0.5
        sum_squares += mono_sample * mono_sample
    var rms: float = sqrt(sum_squares / float(samples.size()))
    mic_level_changed.emit(clampf(rms * 5.0, 0.0, 1.0))

    if _has_network_connection():
        _send_voice_packet(samples)



func _set_local_speaking(active: bool) -> void:
    var local_id := multiplayer.get_unique_id() if _has_network_connection() else 1
    speaking_changed.emit(local_id, active)
    if not _has_network_connection():
        return
    if multiplayer.is_server():
        _broadcast_speaking_state(local_id, active)
    else:
        rpc_id(1, "_server_set_speaking", active)


@rpc("any_peer", "call_remote", "reliable")
func _server_set_speaking(active: bool) -> void:
    if not multiplayer.is_server():
        return
    var sender_id := multiplayer.get_remote_sender_id()
    if sender_id <= 0:
        return
    speaking_changed.emit(sender_id, active)
    _broadcast_speaking_state(sender_id, active)


func _broadcast_speaking_state(peer_id: int, active: bool) -> void:
    for other_peer in multiplayer.get_peers():
        if other_peer != peer_id:
            rpc_id(other_peer, "_receive_speaking_state", peer_id, active)


@rpc("authority", "call_remote", "reliable")
func _receive_speaking_state(peer_id: int, active: bool) -> void:
    speaking_changed.emit(peer_id, active)

func _has_network_connection() -> bool:
    var peer := multiplayer.multiplayer_peer
    return peer != null and not (peer is OfflineMultiplayerPeer)


func _send_voice_packet(samples: PackedVector2Array) -> void:
    if multiplayer.is_server():
        _broadcast_voice_packet(multiplayer.get_unique_id(), samples)
    else:
        rpc_id(1, "_server_relay_voice", samples)


@rpc("any_peer", "call_remote", "unreliable", 0)
func _server_relay_voice(samples: PackedVector2Array) -> void:
    if not multiplayer.is_server():
        return
    var sender_id := multiplayer.get_remote_sender_id()
    if sender_id <= 0:
        return
    _broadcast_voice_packet(sender_id, samples)


func _broadcast_voice_packet(sender_id: int, samples: PackedVector2Array) -> void:
    for peer_id in multiplayer.get_peers():
        if peer_id != sender_id:
            rpc_id(peer_id, "_receive_voice_packet", sender_id, samples)


@rpc("authority", "call_remote", "unreliable", 0)
func _receive_voice_packet(sender_id: int, samples: PackedVector2Array) -> void:
    if sender_id == multiplayer.get_unique_id() or samples.is_empty():
        return
    var playback: AudioStreamGeneratorPlayback = _get_remote_playback(sender_id)
    if playback == null:
        return
    var available_space := playback.get_frames_available()
    if available_space < samples.size():
        return
    playback.push_buffer(samples)


func _get_remote_playback(peer_id: int) -> AudioStreamGeneratorPlayback:
    if remote_voice_playbacks.has(peer_id):
        return remote_voice_playbacks[peer_id] as AudioStreamGeneratorPlayback

    var generator := AudioStreamGenerator.new()
    generator.mix_rate = AudioServer.get_mix_rate()
    generator.buffer_length = 0.25

    var player := AudioStreamPlayer.new()
    player.name = "RemoteVoice_%d" % peer_id
    player.stream = generator
    player.volume_db = VOICE_VOLUME_DB
    player.bus = "Master"
    add_child(player)
    player.play()

    var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
    if playback == null:
        player.queue_free()
        return null

    remote_voice_players[peer_id] = player
    remote_voice_playbacks[peer_id] = playback
    return playback


func _on_peer_disconnected(peer_id: int) -> void:
    _remove_remote_voice(peer_id)


func _on_server_disconnected() -> void:
    for peer_id in remote_voice_players.keys():
        _remove_remote_voice(int(peer_id))


func _remove_remote_voice(peer_id: int) -> void:
    if remote_voice_players.has(peer_id):
        var player := remote_voice_players[peer_id] as AudioStreamPlayer
        if is_instance_valid(player):
            player.stop()
            player.queue_free()
    remote_voice_players.erase(peer_id)
    remote_voice_playbacks.erase(peer_id)
