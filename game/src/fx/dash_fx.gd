extends Node3D
## O rastro da esquiva (ADR-182): um sopro claro do lado oposto ao do impulso, na moto de qualquer um.

var referee: Node  ## joust_referee.gd
var _puffs: PuffCloud
var _was := {}  ## índice → quanto faltava da esquiva no quadro anterior


func _ready() -> void:
	_puffs = PuffCloud.new()
	_puffs.max_puffs = 160
	add_child(_puffs)


func _process(_delta: float) -> void:
	if referee == null:
		return
	var fighters: Array = referee.get("fighters")
	for i in fighters.size():
		var sim: BikeSim = fighters[i].get("sim")
		var now := sim.dodge if not fighters[i].get("down") else 0.0
		if now > float(_was.get(i, 0.0)) + 0.05:
			_burst(sim, i)
		_was[i] = now


func _burst(sim: BikeSim, i: int) -> void:
	var up := sim.surface_up()
	var at := sim.world_position() + up * 0.35
	var way := sim.hull_vector()
	var side := way.cross(up)
	for k in 14:
		var out := side * randf_range(-3.0, 3.0) - way * randf_range(2.0, 7.0) + up * randf_range(0.2, 1.4)
		_puffs.emit(at + side * randf_range(-0.4, 0.4), out, randf_range(0.3, 0.55), 0.25, randf_range(0.9, 1.6),
				Color(0.95, 0.96, 1.0, 0.5), Color(0.75, 0.8, 0.95, 0.0), 3.0, 0.3)
	ImpactFx.light_flash(self, at, Color.WHITE, 4.0, 6.0, 0.12)
	if i > 0:
		Sfx.play_at(self, &"whoosh", at, -3.0, 1.15)
