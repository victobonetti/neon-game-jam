extends Node3D
## Derrapada (ADR-74): fumaça de pneu na roda de trás de qualquer moto virando com o freio e
## o canto do pneu na moto do jogador.

const SMOKE_EVERY := 0.03  ## s
const SQUEAL_EVERY := 0.34
const REAR := 0.85  ## m atrás do centro da moto

var referee: Node  ## joust_referee.gd
var _smoke: PuffCloud
var _timer := 0.0
var _squeal := 0.0


func _ready() -> void:
	_smoke = PuffCloud.new()
	_smoke.max_puffs = 240
	add_child(_smoke)


func _process(delta: float) -> void:
	if referee == null:
		return
	_timer -= delta
	_squeal -= delta
	var puff := _timer <= 0.0
	if puff:
		_timer = SMOKE_EVERY
	var fighters: Array = referee.get("fighters")
	for i in fighters.size():
		var sim: BikeSim = fighters[i].get("sim")
		if fighters[i].get("down") or fighters[i].get("crusher") or sim.slide < 0.25 or sim.mode != BikeSim.Mode.TRACK:
			continue
		var back := -sim.forward_vector()
		var wheel := sim.world_position() + back * REAR + sim.surface_up() * 0.15
		if puff:
			var side := back.cross(sim.world_up()) * signf(sim.steering)
			_smoke.emit(wheel, back * 1.5 + side * 2.5 + sim.world_up() * 0.6, randf_range(0.6, 1.0), 0.35, randf_range(1.5, 2.4),
					Color(0.78, 0.74, 0.8, 0.5 * sim.slide), Color(0.5, 0.48, 0.56, 0.0), 2.0, 0.6)
		if i == 0 and _squeal <= 0.0:
			_squeal = SQUEAL_EVERY
			Sfx.play_at(self, &"skid", wheel, -9.0, randf_range(0.95, 1.1))
