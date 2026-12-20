extends Node
## Trilha sonora (ADR-36): uma faixa em loop que atravessa as cenas (autoload `Music`).
## A câmera lenta deixa a música mais grave e abafada (pitch e passa-baixa seguem a escala de
## tempo, suavizados para o hit-stop curto quase não mexer). M liga e desliga o som da música.

const TRACK := preload("res://assets/audio/music/synthtrack.mp3")
const BUS := &"Music"
const VOLUME_DB := -6.0
const SLOW_PITCH := 0.78  ## pitch com a câmera lenta (escala de tempo 0,3)
const OPEN_CUTOFF := 20000.0
const SLOW_CUTOFF := 900.0
const FOLLOW_RATE := 6.0  ## 1/s, em tempo real

var player: AudioStreamPlayer
var _filter: AudioEffectLowPassFilter
var _slow := 0.0  ## 0 = tempo normal, 1 = câmera lenta cheia
var _last_usec := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_make_bus()
	var stream: AudioStreamMP3 = TRACK.duplicate()
	stream.loop = true
	player = AudioStreamPlayer.new()
	player.stream = stream
	player.bus = BUS
	player.volume_db = VOLUME_DB
	add_child(player)
	player.play()
	_last_usec = Time.get_ticks_usec()


func _make_bus() -> void:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, &"Master")
	var bus := AudioServer.get_bus_index(BUS)
	_filter = AudioEffectLowPassFilter.new()
	_filter.cutoff_hz = OPEN_CUTOFF
	AudioServer.add_bus_effect(bus, _filter)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var real_dt := clampf((now - _last_usec) / 1e6, 0.0, 0.1)
	_last_usec = now
	_slow = lerpf(_slow, slow_amount(Engine.time_scale), 1.0 - exp(-FOLLOW_RATE * real_dt))
	player.pitch_scale = lerpf(1.0, SLOW_PITCH, _slow)
	_filter.cutoff_hz = lerpf(OPEN_CUTOFF, SLOW_CUTOFF, _slow * _slow)


## Quanto da câmera lenta a música sente para uma escala de tempo (1 = normal, 0,3 = lenta).
static func slow_amount(time_scale: float) -> float:
	return clampf((1.0 - time_scale) / 0.7, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).physical_keycode == KEY_M:
		toggle_mute()


func toggle_mute() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	AudioServer.set_bus_mute(bus, not AudioServer.is_bus_mute(bus))
