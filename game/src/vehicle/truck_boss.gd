extends "res://src/vehicle/rival_bike.gd"
## O BLINDADO (ADR-68, refeito no ADR-116): o chefe do 3º ato. A mesma simulação dos rivais, mas:
## - quem dirige é o `TruckBrain`: derrapa, bate nos muros de propósito, atravessa na pista e espreme;
## - sem lança: o golpe dele é o casco (`crusher`; espinhos e peso, `JoustReferee._crush`), e `hull` gira com
##   o corpo (`BikeSim.slip`): atravessado, ele fecha a pista;
## - METRALHADORA na torre do teto: laser de aviso (o mesmo das pistolas, ADR-53), trava e solta
##   uma rajada; cada bala bate `bullet_damage` de uma bala de pistola;
## - grande: as zonas de acerto crescem (`hit_scale`); a torre é o "capacete" (crítico);
## - na metade da vida, SOBRECARGA (`overdrive`): mais rápido, rajadas mais longas, espinhos em brasa.

const TruckModel := preload("res://src/vehicle/truck_model.gd")
const TruckFx := preload("res://src/fx/truck_fx.gd")

enum Turret { COOL, AIM, FIRE }

const LOCK_DISTANCE := TruckBrain.LOCK_DISTANCE
const HIT_SCALE := Vector3(3.8, 1.5, 2.9)
const HULL := Vector2(1.35, 2.35)  ## m: meia largura e meio comprimento
var hit_scale := HIT_SCALE
var body_reach := 0.9
var hull := HULL
var crusher := true
var turret_state := Turret.COOL
var fx: Node3D
var _turret_t := 4.0
var _shot_t := 0.0
var _overdrive := false

const AIM_TIME := 0.9
const LOCK_TIME := 0.3
const BURST_TIME := 0.85  ## ADR-72: 1,1 → 0,85
const COOL_TIME := 2.6  ## ADR-72: 2,6 → 3,4; ADR-131: 2,6
const SHOT_EVERY := 0.09
const SPREAD := 2.2  ## graus
const RANGE := Vector2(10.0, 110.0)


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	super(track, truck_stats(stats), target, p_rules, start_s, start_x, direction, palette, seed_value)
	bullet_damage = 0.14  ## a rajada da torre não muda com a pistola (ADR-119, ADR-124)
	brain = TruckBrain.new(sim, target, rules, seed_value)
	brain.lance = lance_state
	lance_state.holstered = true
	brain.read_chance = 0.0
	if not server_side:
		fx = TruckFx.new()
		fx.sim = sim
		add_child(fx)
		fx.slammed.connect(func(side: float, power: float) -> void: model.call("thump", side, power))


static func truck_stats(stats: BikeStats) -> BikeStats:
	var fast: BikeStats = stats.duplicate()
	# Pesado: não gira no lugar (ADR-74); o cavalo de pau dele é do `TruckBrain`.
	fast.pivot_turn = 0.0
	fast.turn_rate_slow = 1.45  # o freio e as curvas novas (ADR-113) não são dele
	fast.turn_rate_fast = 0.38
	fast.brake_deceleration = 38.0
	fast.drift_turn_slow = 3.4
	fast.drift_turn_fast = 0.9
	fast.max_speed *= 1.15  # ADR-72: 1,3 → 1,15 (ainda mais rápido que você)
	fast.acceleration *= 1.2
	fast.wall_margin = 1.35  # encosta a lataria no muro, não o meio dela
	fast.head_height = 0.1
	fast.max_lean = 0.0  # quem inclina é a suspensão, no modelo
	fast.min_lean = 0.0
	return fast


func _make_model() -> Node3D:
	return TruckModel.new()


## Sem couraça de arma: ele já é uma parede (ADR-109).
func held_weapon() -> StringName:
	return &""


func stance() -> int:
	return EncounterResolver.Stance.NONE


## Sobrecarga (fase 2): mais rápido, persegue quase sempre, rajadas longas.
func overdrive() -> void:
	_overdrive = true
	var b := brain as TruckBrain
	b.furious = true
	b.chase_chance = 0.85
	b.ram_chance = 0.45
	b.broadside_chance = 0.42
	sim.stats.max_speed *= 1.06
	model.call("set_overdrive", true)


## Quanto a mais ele leva agora (atravessado ou zonzo); 1 = guarda normal.
func exposed() -> float:
	return (brain as TruckBrain).exposed()


## Para o BulletFx/IncomingFire saberem que este rival atira (laser e aviso).
func fire_burst() -> bool:
	return turret_state == Turret.FIRE


## O árbitro avisa: passou por cima de alguém.
func run_over() -> void:
	var b := brain as TruckBrain
	b.landed = true
	if server_side:
		return
	if b.move == TruckBrain.Move.LUNGE:
		model.call("thump", -b.side * sim.direction, 0.8)
	else:
		model.call("run_over")


func _physics_process(delta: float) -> void:
	super(delta)
	lance_state.holstered = true  # nunca baixa lança: o golpe dele é o casco
	lance_state.shielding = false
	if eliminated:
		sim.slip *= exp(-0.4 * delta)
		gun_aim = 0.0
		gun_locked = false
		return
	_update_turret(delta)


func _update_turret(delta: float) -> void:
	var t: BikeSim = brain.target
	if t == null:
		return
	var muzzle: Vector3 = model.call("muzzle_world")
	var chest := t.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)
	var dist := muzzle.distance_to(chest)
	var flight := dist / rules.bullet_speed
	var lead := chest + t.forward_vector() * t.speed * t.pace * flight * 0.8
	var xf := global_transform if is_inside_tree() else transform
	model.call("aim_turret", xf.basis.inverse() * (lead - muzzle))
	_turret_t -= delta
	gun_aim_from = muzzle
	gun_aim_to = lead
	gun_miss = 0.0
	if blind or (brain as TruckBrain).busy() and turret_state != Turret.FIRE:
		# Um perigo de cada vez: no cavalo de pau e na espremida a torre espera.
		turret_state = Turret.COOL
		_turret_t = maxf(_turret_t, 0.8)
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
