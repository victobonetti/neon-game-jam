extends "res://src/core/ride_session.gd"
## Justa 1v1 do M2: a pilotagem do M1 + um rival (Aoi) controlado pelo bot, o árbitro que
## resolve cada cruzamento (ADR-17) e a HUD da justa (ADR-19). Último de pé vence (ADR-16).

const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const JoustReferee := preload("res://src/joust/joust_referee.gd")
const JoustHud := preload("res://src/ui/joust_hud.gd")

var rules := JoustRules.new()
var rival: Node3D
var referee: Node


func _ready() -> void:
	super()
	rival = RivalBike.new()
	add_child(rival)
	rival.setup(track, BIKE_STATS, bike.get("sim"), rules, track.length() * 0.5, 4.0)
	referee = JoustReferee.new()
	referee.rules = rules
	referee.player_bike = bike
	referee.player_input = controller
	referee.rival = rival
	add_child(referee)
	var joust_hud := JoustHud.new()
	joust_hud.referee = referee
	joust_hud.camera_owner = bike
	ui.add_child(joust_hud)
	# A HUD de pilotagem fica, mas sem a linha de depuração cobrindo a da justa.
	hud.set("compact", true)


func _physics_process(_delta: float) -> void:
	if referee == null:
		return
	var aim: Variant = rival.global_position + Vector3.UP * 1.25 if referee.call("in_warning_window") else null
	bike.call("show_combat", referee.call("player_stance") if referee.call("in_warning_window") else EncounterResolver.Stance.NONE, aim)
