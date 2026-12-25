extends "res://src/vehicle/rival_bike.gd"
## O rival de carne e osso (ADR-76): o mesmo visual dos bots, movido pelas fotos que chegam da
## rede. Cada foto já nasce velha (o tempo do caminho); a simulação a leva até o agora com os
## últimos comandos dele, e a diferença para o que está na tela some aos poucos. Assim os dois
## jogadores se veem onde de fato estão, e a lança encosta quando parece encostar.

const MAX_AHEAD := 0.4  ## s que a previsão aceita andar
const SNAP := 7.0  ## m: diferença maior que isso pula em vez de deslizar
const PROBE_DT := 1.0 / 60.0

var _drift := 0.0
var run: PvpRun
var weapon := WeaponCatalog.LANCE
var sample: BikeSample
var fire_fuel := 1.0
var moving := false  ## a luta começou
var _probe: BikeSim
var _events: Array[StringName] = []
var _rules := {}
var _held: HeldArms
var _crossbow := CrossbowState.new()
var _bolt_at := 10.0  ## s desde o último virote
var guard := ShieldState.new()  ## ADR-136: a reserva que vale é a do servidor, que avisa a cada golpe
var _shotgun := ShotgunState.new()  ## só para o malabarismo da recarga aparecer (ADR-91)
var _cloth := Color(0.12, 0.3, 0.85)


func setup_remote(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, p_run: PvpRun, spawn: Array, palette: Dictionary) -> void:
	run = p_run
	setup(track, run.bike_stats(stats), target, p_rules, float(spawn[0]), float(spawn[1]), int(spawn[2]), palette)
	_probe = BikeSim.new(sim.stats, track)
	for id in run.weapons:
		_rules[id] = WeaponStats.rules_for(rules, id, run.weapon_mods(id))
	weapon = run.weapons[0]
	_cloth = palette.get("blue", _cloth)
	sword = SwordState.new()
	lance_state.shield_cooldown_scale = run.stats.cooldown_scale
	lance_state.shield_bonus = run.stats.shield_bonus
	_build_arms()


func rules_of(id: StringName) -> JoustRules:
	return _rules.get(id, rules)


func held_weapon() -> StringName:
	return weapon


func melee_id() -> StringName:
	return weapon if WeaponCatalog.is_swung(weapon) else WeaponCatalog.SWORD


## As armas do arsenal dele, escondidas até irem para a mão.
func _build_arms() -> void:
	_held = HeldArms.new(self, model, run.weapons, rules_of, _cloth)
	if run.weapons.has(WeaponCatalog.SHOTGUN):
		_shotgun.refill(rules_of(WeaponCatalog.SHOTGUN))
		_shotgun.tops_up = true


## Foto nova do rival. `clock`: agora, no relógio da luta.
func receive(p: BikeSample, clock: float) -> void:
	if eliminated:
		return
	if sample != null:
		if p.swings != sample.swings:
			sword.phase = SwordState.Phase.IDLE
			sword.cooldown = 0.0
			sword.charge = p.swing_charge
			if sword.swing() and is_inside_tree():
				Sfx.play_at(get_parent(), &"slash", global_position + Vector3.UP * 1.5, -4.0, 0.95)
		if p.thrusts != sample.thrusts:
			lance_state.start_thrust(rules_of(WeaponCatalog.LANCE))
	sample = p
	weapon = p.weapon
	_events.append_array(p.event_names())
	p.apply_sim(_probe)
	_probe.respawn = false
	_probe.pace = sim.pace
	_probe.brake_scale = sim.brake_scale
	var left := clampf(clock - p.t, 0.0, MAX_AHEAD)
	var want := p.intent()
	while left > 0.001:
		_probe.step(want, minf(PROBE_DT, left))
		left -= PROBE_DT
	_correct()


## Aproxima a moto da tela de onde ela deveria estar.
func _correct() -> void:
	var gap := sim.world_position().distance_to(_probe.world_position())
	if sim.mode != _probe.mode or gap > SNAP:
		sim.s = _probe.s
		sim.x = _probe.x
		sim.field_pos = _probe.field_pos
		sim.air_pos = _probe.air_pos
	else:
		var k := 0.25
		var length := sim.track.length()
		sim.s = sim.track.wrap_s(sim.s + wrapf(_probe.s - sim.s, -length * 0.5, length * 0.5) * k)
		sim.x = lerpf(sim.x, _probe.x, k)
		sim.field_pos = sim.field_pos.lerp(_probe.field_pos, k)
		sim.air_pos = sim.air_pos.lerp(_probe.air_pos, k)
	var turned := sim.direction != _probe.direction or sim.mode != _probe.mode
	sim.mode = _probe.mode
	sim.direction = _probe.direction
	sim.heading = _probe.heading if turned else lerp_angle(sim.heading, _probe.heading, 0.4)
	sim.lean = lerpf(sim.lean, _probe.lean, 0.4)
	sim.speed = _probe.speed
	sim.steering = _probe.steering
	sim.slide = _probe.slide
	sim.yaw = _probe.yaw
	sim.ghost = _probe.ghost
	sim.fall_time = _probe.fall_time
	sim.fall_point = _probe.fall_point
	sim.air_vel = _probe.air_vel
	sim.lateral_velocity = _probe.lateral_velocity
	sim.stagger = _probe.stagger
	sim.wobble = 0.0
	sim.grip = _probe.grip
	sim.hit_wall = _probe.hit_wall


func _physics_process(delta: float) -> void:
	if eliminated:
		_held.hide()
		sword = null  # o que segue é o tombo dos bots
		super(delta)
		return
	if moving and sample != null:
		sim.respawn = false
		sim.step(sample.intent(), delta)
	sim.events.clear()
	sim.events.append_array(_events)
	_events.clear()
	_apply_transform()
	_step_arms(delta)
	(model as Node3D).visible = not (sim.mode == BikeSim.Mode.FALLEN and sim.fall_time > 0.6) \
			and not (sim.ghost > 0.0 and fmod(sim.ghost, 0.16) < 0.06) \
			and not (spectral and Engine.get_physics_frames() % 6 < 2)


## A derrapada dos outros aparece igual à sua (ADR-122).
func _apply_transform() -> void:
	super()
	_drift = sim.drift_yaw() if not eliminated else 0.0
	global_transform = global_transform * RiderOutside.drifted(_drift, sim.lean + sim.wobble_angle())


func _step_arms(delta: float) -> void:
	var p := sample if sample != null else BikeSample.new()
	var lance := weapon == WeaponCatalog.LANCE
	var primary := WeaponCatalog.slot_of(weapon) == WeaponCatalog.PHYSICAL
	lance_state.holstered = not lance
	lance_state.step(p.attack and lance and not boosting, p.shield and primary and weapon != WeaponCatalog.SHIELD and not boosting, delta, rules_of(WeaponCatalog.LANCE))
	lance_state.free_aim = p.free_aim
	lance_state.free_dir = LanceState.clamp_reach(p.free_dir, rules)
	lance_state.assist_yaw = p.assist_yaw
	lance_state.aim_pitch = p.aim_pitch
	lance_state.magnet = p.magnet
	flame_wanted = p.flame and weapon == WeaponCatalog.FIRE and not boosting
	var blade_out := WeaponCatalog.is_swung(weapon) and not boosting
	var grounded := sim.mode == BikeSim.Mode.TRACK or sim.mode == BikeSim.Mode.FIELD
	var own := rules_of(melee_id())
	sword.step(delta, own, blade_out, grounded and not WeaponCatalog.self_charging(weapon), sim.speed, p.attack)
	guard.step(delta, rules_of(WeaponCatalog.SHIELD), p.attack and weapon == WeaponCatalog.SHIELD and not boosting)
	if guard.opened_now and is_inside_tree():
		Sfx.play_at(get_parent(), &"void_on", global_position + Vector3.UP, -4.0, 1.9)
	model.call("show_lance", lance_state, rules_of(WeaponCatalog.LANCE), sim.speed / sim.stats.max_speed)
	if _drift != 0.0:
		RiderOutside.aim_lance(model, RiderOutside.drifted(_drift, sim.lean + sim.wobble_angle()).basis)
	if run.weapons.has(WeaponCatalog.SHOTGUN):
		_shotgun.step(delta, rules_of(WeaponCatalog.SHOTGUN), weapon == WeaponCatalog.SHOTGUN)
	model.call("look_toward", global_position + p.aim_dir * 40.0 if p.aim_dir.length() > 0.1 else null)
	_held.guard = guard
	_held.pace = sim.speed
	if run.weapons.has(WeaponCatalog.CROSSBOW):  # a corda puxada avisa que vem virote
		var xb := rules_of(WeaponCatalog.CROSSBOW)
		_bolt_at += delta
		_crossbow.cooldown = maxf(0.0, xb.xb_reload - _bolt_at)
		_crossbow.charge = minf(1.0, _crossbow.charge + delta / xb.xb_charge) if p.attack and _crossbow.cooldown <= 0.0 else 0.0
		_held.feed(true, _crossbow, true)
	_held.show(weapon, sword, _shotgun, boosting, global_transform.basis.inverse() * p.aim_dir)


## O rival atirou: coice, clarão e som.
func show_shot(kind: int, _dir: Vector3) -> void:
	if not is_inside_tree() or eliminated:
		return
	var at := global_transform * (LanceState.HAND + Vector3(0.0, 0.1, -0.5))
	match kind:
		BikeSample.Shot.MACHINE_GUN:
			Sfx.play_at(get_parent(), &"mg", at, -5.0, _rng.randf_range(0.92, 1.08))
			if _rng.randf() < 0.4:
				ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.8, 0.4), 2.5, 5.0, 0.04)
			_held.kick(WeaponCatalog.MACHINE_GUN)
		BikeSample.Shot.ROCKET:
			Sfx.play_at(get_parent(), &"rocket", at, 0.0)
			ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.75, 0.35), 5.0, 8.0, 0.1)
			_held.kick(WeaponCatalog.BAZOOKA)
		BikeSample.Shot.SHOTGUN, BikeSample.Shot.SHOTGUN_AIR:
			if kind == BikeSample.Shot.SHOTGUN:
				_shotgun.reload_left = 0.0
				_shotgun.cooldown = 0.0
				if _shotgun.ammo <= 0:
					_shotgun.ammo = rules_of(WeaponCatalog.SHOTGUN).sg_ammo
				_shotgun.fire(rules_of(WeaponCatalog.SHOTGUN))
			Sfx.play_at(get_parent(), &"shotgun", at, 0.0, _rng.randf_range(0.92, 1.05))
			ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.75, 0.35), 6.0, 10.0, 0.08)
			_held.kick(WeaponCatalog.SHOTGUN)
		BikeSample.Shot.NUKE:
			Sfx.play_at(get_parent(), &"button", at, 0.0)
			_held.kick(WeaponCatalog.NUKE)
		BikeSample.Shot.FLASH:
			Sfx.play_at(get_parent(), &"mag_out", at, 0.0, 1.2)
			_held.kick(WeaponCatalog.FLASH)
		BikeSample.Shot.BOLT:
			_bolt_at = 0.0
			Sfx.play_at(get_parent(), &"xb_shot", at, 0.0, _rng.randf_range(0.95, 1.1))
			ImpactFx.light_flash(get_parent(), at, CrossbowModel.PINK, 4.0, 7.0, 0.08)
			_held.kick(WeaponCatalog.CROSSBOW)
		BikeSample.Shot.DRONE:
			Sfx.play_at(get_parent(), &"drone_up", at, 2.0)
			_held.kick(WeaponCatalog.DRONE)
		BikeSample.Shot.SHIELD:
			_held.kick(WeaponCatalog.SHIELD)
		BikeSample.Shot.WAVE:
			Sfx.play_at(get_parent(), &"zap", at, -4.0, 0.7)
		BikeSample.Shot.GUN:
			Sfx.play_at(get_parent(), &"shot", at, -4.0, 0.95)
			ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.8, 0.4), 3.0, 6.0, 0.06)
			_held.kick(WeaponCatalog.GUN)
