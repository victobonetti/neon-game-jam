extends Node3D
## Rival na pista (M2): mesma simulação do jogador (ADR-12: um modelo de moto para todos),
## controlada pelo RivalBrain, com o modelo 3D da Aoi e a mesma lança física (ADR-27).

const RivalModel := preload("res://src/characters/rival_model.gd")

var sim: BikeSim
var brain: RivalBrain
var rules: JoustRules
var model: Node3D
var lance_state := LanceState.new()
var intent := BikeIntent.new()
var eliminated := false
## Escolhe o alvo a cada tick: Callable() → [BikeSim, LanceState] ou [] (árbitro).
var target_chooser: Callable
var _down_time := 0.0


## `palette`: cores da equipe (RivalModel.PALETTES). `seed_value` varia o estilo de cada bot.
func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	rules = p_rules
	sim = BikeSim.new(stats, track)
	sim.s = start_s
	sim.x = start_x
	sim.direction = direction
	brain = RivalBrain.new(sim, target, rules, seed_value)
	brain.lance = lance_state
	model = RivalModel.new()
	if not palette.is_empty():
		model.set("palette", palette)
	add_child(model)
	_apply_transform()


func team_color() -> Color:
	return model.get("palette").get("blue", Color.BLUE)


func stance() -> int:
	if eliminated:
		return EncounterResolver.Stance.NONE
	if lance_state.shielding:
		return EncounterResolver.Stance.SHIELD
	return EncounterResolver.Stance.ATTACK if lance_state.is_lowered() else EncounterResolver.Stance.NONE


func _physics_process(delta: float) -> void:
	if sim == null:
		return
	if not eliminated and target_chooser.is_valid():
		var pick: Array = target_chooser.call()
		if pick.size() == 2:
			brain.set_target(pick[0], pick[1])
	if eliminated:
		# Caído: escorrega até parar e some depois de um tempo (não atrapalha os outros).
		_down_time += delta
		if _down_time > 5.0:
			visible = false
		intent.throttle = 0.0
		intent.brake = 1.0
		intent.steer = 0.0
		lance_state.step(false, false, delta, rules)
	else:
		intent = brain.think(delta)
		lance_state.step(brain.lance_down, brain.shield_up, delta, rules)
	var aim: Variant = null
	if brain.head_on() and RivalBrain.along_distance(sim, brain.target) > 0.0:
		aim = (brain.target.x - sim.x) * -sim.direction
	lance_state.aim_assist(aim, rules, delta)
	sim.step(intent, delta)
	_apply_transform()
	model.call("show_lance", lance_state, rules, sim.speed / sim.stats.max_speed)


func on_impact(effect: EncounterResolver.Effect) -> void:
	model.call("knock", effect.knockback)


func set_health(rider_ratio: float, bike_ratio: float) -> void:
	model.call("set_damage", 1.0 - rider_ratio, 1.0 - bike_ratio)
	if eliminated:
		model.call("fall")


func _apply_transform() -> void:
	global_transform = sim.pose()
