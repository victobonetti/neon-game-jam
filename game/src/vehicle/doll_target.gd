extends "res://src/vehicle/rival_bike.gd"
## Boneco parado do sandbox (ADR-153): para o árbitro é um rival como os outros, com vida, couraça e zonas de
## acerto, mas não pensa nem anda. Empurrado, puxado ou jogado longe, volta sozinho para o lugar.

const DollModel := preload("res://src/characters/doll_model.gd")
const WAIT := 1.6  ## s parado longe do lugar antes de voltar
const BACK := 14.0  ## m/s da volta

var _home := Vector2.ZERO
var _away := 0.0


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	floats = false  # não anda
	super(track, stats, target, p_rules, start_s, start_x, direction, palette, seed_value)
	_home = Vector2(start_s, start_x)
	sim.speed = 0.0
	lance_state.holstered = true


func _make_model() -> Node3D:
	return DollModel.new()


func _physics_process(delta: float) -> void:
	if eliminated or sim == null:
		super(delta)
		return
	intent.throttle = 0.0
	intent.brake = 1.0 if sim.speed > 0.0 else 0.0
	intent.steer = 0.0
	sim.step(intent, delta)
	if sim.mode == BikeSim.Mode.TRACK:
		sim.speed = move_toward(sim.speed, 0.0, 30.0 * delta)
		sim.heading = move_toward(sim.heading, 0.0, 3.0 * delta)
		var length := sim.track.length()
		var gap := Vector2(wrapf(_home.x - sim.s, -length * 0.5, length * 0.5), _home.y - sim.x)
		_away = _away + delta if gap.length() > 0.02 else 0.0
		if _away > WAIT:
			gap = gap.limit_length(BACK * delta)
			sim.s = sim.track.wrap_s(sim.s + gap.x)
			sim.x += gap.y
	elif sim.mode == BikeSim.Mode.FIELD and sim.speed < 0.5:
		# Parou fora da pista (platô da Serra, túnel da LINHA ZERO): de lá não há como deslizar, então reaparece.
		_away += delta
		if _away > WAIT:
			sim.mode = BikeSim.Mode.TRACK
			sim.s = _home.x
			sim.x = _home.y
			sim.heading = 0.0
			_away = 0.0
	else:
		_away = 0.0
	_apply_transform()
	(model as Node3D).visible = sim.mode != BikeSim.Mode.FALLEN
