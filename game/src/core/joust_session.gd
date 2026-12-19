extends "res://src/core/ride_session.gd"
## Justa 1v1 do M2: a pilotagem do M1 + um rival (Aoi) controlado pelo bot, o árbitro que
## resolve cada golpe pela física da lança (ADR-27) e a camada de tela sem texto.
## Último de pé vence (ADR-16).

const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const JoustReferee := preload("res://src/joust/joust_referee.gd")
const JoustHud := preload("res://src/ui/joust_hud.gd")
const LanceRack := preload("res://src/tracks/lance_rack.gd")
const LED_RANGE := 70.0  ## m: rival fora da visão mais perto que isso acende o LED do painel

var rules := JoustRules.new()
var rival: Node3D
var referee: Node
var racks: Array[Node3D] = []


func _ready() -> void:
	super()
	bike.set("rules", rules)
	bike.set("combat", true)
	rival = RivalBike.new()
	add_child(rival)
	rival.setup(track, BIKE_STATS, bike.get("sim"), rules, track.length() * 0.5, 4.0)
	(rival.get("brain") as RivalBrain).target_lance = bike.get("lance_state")
	referee = JoustReferee.new()
	referee.rules = rules
	referee.player_bike = bike
	referee.player_input = controller
	referee.rival = rival
	add_child(referee)
	referee.connect("struck", _on_struck)
	referee.connect("collided", _on_collided)
	referee.connect("rearmed", _on_rearmed)
	_build_racks()
	var joust_hud := JoustHud.new()
	joust_hud.referee = referee
	joust_hud.camera_owner = bike
	ui.add_child(joust_hud)
	# A HUD de pilotagem fica só com os botões: nada de texto na justa.
	hud.set("compact", true)


func _build_racks() -> void:
	var x: float = track.half_width - 0.3
	for s: float in referee.call("rack_positions", track):
		var rack: Node3D = LanceRack.new()
		add_child(rack)
		var forward := track.tangent(s)
		var up := track.surface_normal(s, x)
		var basis := Basis.looking_at(forward, up)
		rack.global_transform = Transform3D(basis, track.to_world(s, x))
		racks.append(rack)


func _physics_process(_delta: float) -> void:
	if referee == null:
		return
	var head_on: bool = referee.call("in_warning_window")
	bike.set("aim_lateral", referee.call("lateral_left") if head_on else null)
	bike.set("helmet_line", referee.get("player_helmet_line"))
	var broken: bool = (bike.get("lance_state") as LanceState).broken
	for rack in racks:
		rack.set("highlight", broken)
	_update_leds()


## LEDs do painel: rival perto e fora da visão, do lado em que ele está (cor = postura dele).
func _update_leds() -> void:
	var camera: Camera3D = bike.get("camera")
	if camera == null or bool(referee.get("over")):
		bike.call("set_rival_leds", false, false, Color.RED)
		return
	var target := rival.global_position + Vector3.UP
	var near := camera.global_position.distance_to(target) < LED_RANGE
	var visible := camera.is_position_in_frustum(target)
	var side := (camera.global_transform.affine_inverse() * target).x
	var color := Color(1.0, 0.2, 0.15)
	match int(rival.call("stance")):
		EncounterResolver.Stance.SHIELD:
			color = Color(0.3, 0.95, 1.0)
		EncounterResolver.Stance.NONE:
			color = Color(1.0, 0.95, 0.85)
	bike.call("set_rival_leds", near and not visible and side < 0.0, near and not visible and side >= 0.0, color)


func _on_struck(attacker_is_player: bool, result: EncounterResolver.Result, point: Vector3) -> void:
	var team := Color(0.6, 0.1, 0.12) if attacker_is_player else Color(0.16, 0.18, 0.55)
	match result.attacker.outcome:
		EncounterResolver.Outcome.PARRIED, EncounterResolver.Outcome.PERFECT_PARRY:
			ImpactFx.burst(self, point, ImpactFx.PARRY_CYAN, 40, 8.0, 0.04, 0.5, 2.0)
		EncounterResolver.Outcome.SHAFT:
			ImpactFx.burst(self, point, ImpactFx.SPARK, 12, 5.0, 0.03, 0.3)
		EncounterResolver.Outcome.CRIT:
			ImpactFx.burst(self, point, ImpactFx.CRIT_GOLD, 36, 9.0, 0.05, 0.8)
		EncounterResolver.Outcome.BIKE, EncounterResolver.Outcome.WHEEL:
			ImpactFx.burst(self, point, ImpactFx.SPARK, 30, 7.0, 0.03, 0.5)
		_:
			ImpactFx.burst(self, point, ImpactFx.SPARK, 16, 6.0, 0.03, 0.4)
	if result.attacker.lance_breaks:
		ImpactFx.splinters(self, point, team)
	if attacker_is_player:
		bike.call("feel_strike", 0.12 if result.attacker.lance_breaks else 0.05)


func _on_collided(point: Vector3) -> void:
	ImpactFx.burst(self, point, ImpactFx.SPARK, 50, 9.0, 0.035, 0.6)


func _on_rearmed(_is_player: bool, point: Vector3) -> void:
	ImpactFx.burst(self, point, Color(1.0, 0.66, 0.24), 20, 3.0, 0.04, 0.6, 1.0)
