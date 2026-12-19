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
var bike: Node3D
var controller: Node
var tilt: Node
var ui: CanvasLayer
var hud: Control


func _ready() -> void:
	track = RingTrack.new()
	_build_environment()
	var arena := RingArena.new()
	add_child(arena)
	arena.build(track)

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
	bike.stats = BIKE_STATS
	add_child(bike)
	bike.setup(track, controller, 0.0, -4.0)

	hud = RideHud.new()
	hud.bike = bike
	hud.tilt_reader = tilt
	ui.add_child(hud)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_tree().change_scene_to_file("res://src/boot/boot.tscn")


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.05, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.5, 0.7)
	env.ambient_light_energy = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.2, 0.12, 0.25)
	env.fog_density = 0.006
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.light_color = Color(1.0, 0.85, 0.7)
	sun.light_energy = 0.9
	add_child(sun)
