extends "res://src/vehicle/rival_bike.gd"
## O BLINDADO (ADR-68): chefe final, só no 3º ato do roguelike. A mesma simulação e o mesmo
## cérebro dos rivais, mas:
## - muito rápido (30% mais velocidade, 50% mais aceleração) e sem inclinar;
## - sem lança: na maioria das passadas mira o jogador de frente para ATROPELAR (`crusher`;
##   espinhos e peso, `JoustReferee._crush`); nas outras passa de lado e metralha;
## - METRALHADORA na torre do teto: laser de aviso (o mesmo das pistolas, ADR-53), trava e solta
##   uma rajada; cada bala bate `bullet_damage` de uma bala de pistola;
## - grande: as zonas de acerto crescem (`hit_scale`); a torre é o "capacete" (crítico);
## - na metade da vida, SOBRECARGA (`overdrive`): mais rápido, rajadas mais longas, espinhos em brasa.

const TruckModel := preload("res://src/vehicle/truck_model.gd")

enum Turret { COOL, AIM, FIRE }

var hit_scale := Vector3(3.6, 1.4, 2.7)
var body_reach := 0.9
var crusher := true
var bullet_damage := 0.1  ## ADR-72: 0,25 → 0,16; ADR-98: 0,1, porque a bala da pistola subiu
var ram_chance := 0.55  ## ADR-72: 0,7 → 0,55
var turret_state := Turret.COOL
var _turret_t := 4.0
var _shot_t := 0.0
var _overdrive := false
var _rolled := false
var _ramming := false
var _lock_x := NAN
const LOCK_DISTANCE := 40.0  ## ADR-72: 30 → 40, mais tempo para sair da frente  ## m: daqui em diante o atropelo não corrige mais a mira

const AIM_TIME := 0.9
const LOCK_TIME := 0.3
const BURST_TIME := 0.85  ## ADR-72: 1,1 → 0,85
const COOL_TIME := 3.4  ## ADR-72: 2,6 → 3,4
const SHOT_EVERY := 0.09
const SPREAD := 2.2  ## graus
const RANGE := Vector2(10.0, 110.0)


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	super(track, truck_stats(stats), target, p_rules, start_s, start_x, direction, palette, seed_value)
	lance_state.holstered = true
	brain.read_chance = 0.0


static func truck_stats(stats: BikeStats) -> BikeStats:
	var fast: BikeStats = stats.duplicate()
	# Pesado: não gira no lugar nem dá cavalo de pau (ADR-74).
	fast.pivot_turn = 0.0
	fast.turn_rate_slow = 1.45  # o freio e as curvas novas (ADR-113) não são dele
	fast.turn_rate_fast = 0.38
	fast.brake_deceleration = 38.0
	fast.drift_turn_slow = 3.4
	fast.drift_turn_fast = 0.9
	fast.max_speed *= 1.15  # ADR-72: 1,3 → 1,15 (ainda mais rápido que você)
	fast.acceleration *= 1.2
	fast.max_lean = 0.04
	fast.min_lean = 0.0
	return fast


func _make_model() -> Node3D:
	return TruckModel.new()


## Sem couraça de arma: ele já é uma parede (ADR-109).
func held_weapon() -> StringName:
	return &""


func stance() -> int:
	return EncounterResolver.Stance.NONE


## Sobrecarga (fase 2): mais rápido, atropela quase sempre, rajadas longas.
func overdrive() -> void:
	_overdrive = true
	ram_chance = 0.75
	sim.stats.max_speed *= 1.06
	model.call("set_overdrive", true)


## Para o BulletFx/IncomingFire saberem que este rival atira (laser e aviso).
func fire_burst() -> bool:
	return turret_state == Turret.FIRE


func _physics_process(delta: float) -> void:
	_roll_pass()
	super(delta)
	lance_state.holstered = true  # nunca baixa lança: o golpe dele é o atropelo
	lance_state.shielding = false
	model.set("speed", sim.speed)
	if eliminated:
		gun_aim = 0.0
		gun_locked = false
		return
	_update_turret(delta * time_rate)


## A cada passada sorteia: atropelar (mira o jogador de frente) ou passar de lado metralhando.
func _roll_pass() -> void:
	if brain == null or brain.target == null:
		return
	var along := RivalBrain.along_distance(sim, brain.target)
	if absf(along) > 70.0 or along < 0.0:
		_rolled = false
		return
	if not _rolled:
		_rolled = true
		_ramming = _rng.randf() < ram_chance
		_lock_x = NAN
		brain.pass_distance = 0.0 if _ramming else 3.2
	# Nos últimos metros o caminhão trava a linha onde você estava: dá para sair da frente.
	if _ramming and along < LOCK_DISTANCE:
		if is_nan(_lock_x):
			_lock_x = brain.target.x
		brain.pass_distance = (_lock_x - brain.target.x) * sim.direction


func _update_turret(delta: float) -> void:
	var t: BikeSim = brain.target
	if t == null:
		return
	var muzzle: Vector3 = model.call("muzzle_world")
	var chest := t.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)
	var dist := muzzle.distance_to(chest)
	var flight := dist / rules.bullet_speed
	var lead := chest + t.forward_vector() * t.speed * flight * 0.8
	var xf := global_transform if is_inside_tree() else transform
	model.call("aim_turret", xf.basis.inverse() * (lead - muzzle))
	_turret_t -= delta
	gun_aim_from = muzzle
	gun_aim_to = lead
	gun_miss = 0.0
	match turret_state:
		Turret.COOL:
			gun_aim = 0.0
			gun_locked = false
			if _turret_t <= 0.0 and dist >= RANGE.x and dist <= RANGE.y and not t.untouchable():
				turret_state = Turret.AIM
				_turret_t = AIM_TIME * (0.7 if _overdrive else 1.0)
		Turret.AIM:
			gun_aim = clampf(1.0 - _turret_t / AIM_TIME, 0.0, 1.0)
			gun_locked = _turret_t <= LOCK_TIME
			if _turret_t <= 0.0:
				turret_state = Turret.FIRE
				_turret_t = BURST_TIME * (1.6 if _overdrive else 1.0)
				_shot_t = 0.0
		Turret.FIRE:
			gun_aim = 1.0
			gun_locked = true
			_shot_t -= delta
			while _shot_t <= 0.0:
				_shot_t += SHOT_EVERY
				_shoot(muzzle, lead, xf)
			if _turret_t <= 0.0:
				turret_state = Turret.COOL
				_turret_t = COOL_TIME * (0.6 if _overdrive else 1.0)


func _shoot(muzzle: Vector3, lead: Vector3, xf: Transform3D) -> void:
	var spread := deg_to_rad(SPREAD)
	var dir := (lead - muzzle).normalized()
	dir = dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread)).rotated(xf.basis.x, _rng.randf_range(-spread, spread))
	model.call("gun_kick")
	if is_inside_tree() and not server_side:
		Sfx.play_at(get_parent(), &"shot", muzzle, -12.0, 1.35)
	fired.emit(muzzle, dir.normalized())


## Destruído: a torre voa e o casco pega fogo (não há piloto para arremessar).
func throw_rider(push: Vector3) -> void:
	super(push)
	_spin_rate *= 0.25
	model.call("wreck")
