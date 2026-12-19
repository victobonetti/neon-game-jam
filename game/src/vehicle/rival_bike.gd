extends Node3D
## Rival na pista (M2): mesma simulação do jogador (ADR-12: um modelo de moto para todos),
## controlada pelo RivalBrain, com o modelo 3D da Aoi.

const RivalModel := preload("res://src/characters/rival_model.gd")

var sim: BikeSim
var brain: RivalBrain
var model: Node3D
var intent := BikeIntent.new()
var eliminated := false
## Onde a lança deve mirar (mundo), definido pelo árbitro durante a aproximação.
var aim_world: Variant = null


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, rules: JoustRules, start_s: float, start_x: float) -> void:
	sim = BikeSim.new(stats, track)
	sim.s = start_s
	sim.x = start_x
	sim.direction = -1
	brain = RivalBrain.new(sim, target, rules)
	model = RivalModel.new()
	add_child(model)
	_apply_transform()


func stance() -> int:
	if eliminated or sim.is_u_turning():
		return EncounterResolver.Stance.NONE
	return brain.stance if brain.decided else EncounterResolver.Stance.NONE


func _physics_process(delta: float) -> void:
	if sim == null:
		return
	if eliminated:
		intent.throttle = 0.0
		intent.brake = 1.0
		intent.steer = 0.0
	else:
		intent = brain.think(delta)
	sim.step(intent, delta)
	_apply_transform()
	var aim_local: Variant = to_local(aim_world) if aim_world is Vector3 else null
	model.call("show_stance", stance(), aim_local, delta)


func _apply_transform() -> void:
	var forward := sim.forward_vector()
	var up := sim.track.surface_normal(sim.s, sim.x)
	var look := Basis.looking_at(forward, up)
	global_transform = Transform3D(look.rotated(forward, sim.lean), sim.track.to_world(sim.s, sim.x))
