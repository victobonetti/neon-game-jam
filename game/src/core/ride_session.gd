extends Node3D
## Cena do protótipo de pilotagem do M1: arena cinza + moto em primeira pessoa + controles.
## Composição em código por ser greybox; vira cena montada no editor quando a arte chegar.

const RingArena := preload("res://src/tracks/ring_arena.gd")
const Bike := preload("res://src/vehicle/bike.gd")
const PlayerInput := preload("res://src/controls/player_input.gd")
const TiltReader := preload("res://src/controls/tilt_reader.gd")
const TouchControls := preload("res://src/controls/touch_controls.gd")
const RideHud := preload("res://src/ui/ride_hud.gd")
const BIKE_STATS := preload("res://src/vehicle/bike_stats_default.tres")

var track: RingTrack
var bike_stats_override: BikeStats  ## moto do jogador com as melhorias (ADR-73)
var arena: Node3D
var bike: Node3D
var controller: Node
var tilt: Node
var ui: CanvasLayer
var hud: Control


func _ready() -> void:
	track = _make_track()
	_build_environment()
	arena = MatchLoader.take_arena(map_id())  # pronto, da tela de carga (ADR-99)
	if arena != null:
		add_child(arena)
	else:
		arena = _make_arena()
		add_child(arena)
		arena.call("build", track)

	tilt = TiltReader.new()
	add_child(tilt)
	ui = CanvasLayer.new()
	add_child(ui)
	var touch := TouchControls.new()
	ui.add_child(touch)
	controller = PlayerInput.new()
	controller.touch_controls = touch
	controller.tilt_reader = tilt
	add_child(controller)

	bike = Bike.new()
	bike.stats = bike_stats_override if bike_stats_override != null else BIKE_STATS
	add_child(bike)
	bike.setup(track, controller, 0.0, -4.0)

	hud = RideHud.new()
	hud.bike = bike
	hud.tilt_reader = tilt
	ui.add_child(hud)


## Mapa da sessão (ADR-50): o anel por padrão; a campanha troca pela Serra.
func _make_track() -> RingTrack:
	return RingTrack.new()


func map_id() -> StringName:
	return &"anel"


func _make_arena() -> Node3D:
	return RingArena.new()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		hud.call("open_settings")  # sair fica lá dentro: um Esc não joga a corrida fora (ADR-117)


func _build_environment() -> void:
	# Noite de chuva sob o teto de ferro (ADR-30): fundo azul-petróleo escuro, névoa fria ao longe
	# e luz quente vinda dos painéis do teto para as motos e pilotos (o cenário tem luz pintada).
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.76, 0.76, 0.84)  # céu lilás claro, nublado (ADR-83)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.7, 0.78)
	env.ambient_light_energy = 0.8
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.74, 0.82)
	env.fog_density = 0.0036
	env.fog_sky_affect = 0.0
	SceneLook.reflect_sky(env, Color(0.7, 0.68, 0.8), Color(0.95, 0.85, 0.78), Color(0.26, 0.25, 0.3))
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var ceiling := DirectionalLight3D.new()
	ceiling.rotation_degrees = Vector3(-75.0, -20.0, 0.0)
	ceiling.light_color = Color(1.0, 0.86, 0.72)
	ceiling.light_energy = 1.15
	add_child(ceiling)
	var city := DirectionalLight3D.new()
	city.rotation_degrees = Vector3(-15.0, 140.0, 0.0)
	city.light_color = Color(0.35, 0.65, 0.75)
	city.light_energy = 0.35
	add_child(city)
	add_child(RenderQuality.new())
