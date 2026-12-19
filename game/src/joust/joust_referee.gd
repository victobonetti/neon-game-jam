extends Node
## Árbitro da justa (M2): acompanha jogador e rival, detecta cada cruzamento de frente,
## resolve com o EncounterResolver (ADR-17), aplica a vida dupla e avisa o feedback.
## Fica por último na árvore para rodar depois das duas motos no mesmo tick.

signal encounter(player_effect: EncounterResolver.Effect, rival_effect: EncounterResolver.Effect, lateral_left: float)
signal finished(player_won: bool)

const MAX_HEALTH := 100.0

var rules: JoustRules
var player_bike: Node3D  ## bike.gd
var player_input: Node  ## player_input.gd
var rival: Node3D  ## rival_bike.gd

var player_rider := MAX_HEALTH
var player_machine := MAX_HEALTH
var rival_rider := MAX_HEALTH
var rival_machine := MAX_HEALTH
var over := false

var _last_along := INF


func player_sim() -> BikeSim:
	return player_bike.get("sim")


func rival_sim() -> BikeSim:
	return rival.get("sim")


## Postura atual do jogador (ADR-17: acelerar = ataque, frear = escudo).
func player_stance() -> int:
	var sim := player_sim()
	if over or sim.is_u_turning():
		return EncounterResolver.Stance.NONE
	var intent: BikeIntent = player_input.call("get_intent")
	return EncounterResolver.stance_from(intent.throttle, intent.brake, rules)


## Distância ao rival à frente do jogador (positiva = à frente), só quando de frente.
func approach_distance() -> float:
	if player_sim().direction == rival_sim().direction:
		return INF
	var d := RivalBrain.along_distance(player_sim(), rival_sim())
	return d if d > 0.0 else INF


## Distância lateral do rival medida para a esquerda do jogador.
func lateral_left() -> float:
	return (rival_sim().x - player_sim().x) * -player_sim().direction


func closing_speed() -> float:
	return player_sim().speed + rival_sim().speed


func in_decision_window() -> bool:
	var d := approach_distance()
	return d != INF and rules.in_decision(d, closing_speed())


## A HUD da aproximação aparece um pouco antes da decisão.
func in_warning_window() -> bool:
	var d := approach_distance()
	return d != INF and rules.in_warning(d, closing_speed())


func _physics_process(delta: float) -> void:
	if over or player_bike == null or rival == null:
		return
	var p := player_sim()
	var r := rival_sim()
	# Muro: raspar em velocidade danifica a moto (ADR-17: vida dupla).
	if p.hit_wall and p.speed > 15.0:
		player_machine -= rules.wall_damage_per_second * delta
	if r.hit_wall and r.speed > 15.0:
		rival_machine -= rules.wall_damage_per_second * delta
	rival.set("aim_world", player_bike.global_position + Vector3.UP * 1.3 if in_warning_window() else null)
	var along := RivalBrain.along_distance(p, r) if p.direction != r.direction else INF
	if _last_along != INF and along != INF and _last_along > 0.0 and along <= 0.0 and absf(along) < 12.0:
		_resolve()
	_last_along = along
	_check_end()


func _resolve() -> void:
	var p := player_sim()
	var r := rival_sim()
	var lateral := lateral_left()
	var me := EncounterResolver.Rider.new(p.speed / p.stats.max_speed, player_stance())
	var them := EncounterResolver.Rider.new(r.speed / r.stats.max_speed, rival.call("stance"))
	var result := EncounterResolver.resolve(me, them, lateral, rules)
	player_rider -= result.a.rider_damage
	player_machine -= result.a.bike_damage
	rival_rider -= result.b.rider_damage
	rival_machine -= result.b.bike_damage
	# Colisão: os dois perdem velocidade e se afastam.
	if result.a.outcome == EncounterResolver.Outcome.COLLISION:
		p.speed *= 0.45
		r.speed *= 0.45
	encounter.emit(result.a, result.b, lateral)


func _check_end() -> void:
	var player_down := player_rider <= 0.0 or player_machine <= 0.0
	var rival_down := rival_rider <= 0.0 or rival_machine <= 0.0
	if not (player_down or rival_down):
		return
	over = true
	if rival_down:
		rival.set("eliminated", true)
	finished.emit(rival_down and not player_down)
