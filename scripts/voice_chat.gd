extends Node

signal status_changed(message: String)
signal mic_level_changed(level: float)

const CAPTURE_BUS_NAME := "VoiceCapture"
const MAX_CAPTURE_FRAMES := 1024

var capture_player: AudioStreamPlayer
var capture_effect: AudioEffectCapture
var capture_bus_index: int = -1
var push_to_talk_active := false

func _ready() -> void:
    _setup_capture()
    status_changed.emit("ГОЛОС: МИКРОФОН ВЫКЛЮЧЕН")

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
    status_changed.emit("МИКРОФОН: ПРОВЕРКА — УДЕРЖИВАЙ КНОПКУ")

func stop_push_to_talk() -> void:
    if not push_to_talk_active:
        return
    push_to_talk_active = false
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
