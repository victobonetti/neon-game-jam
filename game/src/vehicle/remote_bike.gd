extends "res://src/vehicle/rival_bike.gd"
## O rival de carne e osso (ADR-76): o mesmo visual dos bots, movido pelas fotos que chegam da
## rede. Cada foto já nasce velha (o tempo do caminho); a simulação a leva até o agora com os
## últimos comandos dele, e a diferença para o que está na tela some aos poucos. Assim os dois
## jogadores se veem onde de fato estão, e a lança encosta quando parece encostar.

const MachineGunModel := preload("res://src/weapons/machine_gun_model.gd")
const BazookaModel := preload("res://src/weapons/bazooka_model.gd")
const VoidAxeModel := preload("res://src/weapons/void_axe_model.gd")
const BatModel := preload("res://src/weapons/bat_model.gd")
const MAX_AHEAD := 0.4  ## s que a previsão aceita andar
const SNAP := 7.0  ## m: diferença maior que isso pula em vez de deslizar
const PROBE_DT := 1.0 / 60.0

var run: PvpRun
var weapon := WeaponCatalog.LANCE
var sample: BikeSample
var fire_fuel := 1.0
var moving := false  ## a luta começou
var _probe: BikeSim
var _events: Array[StringName] = []
var _rules := {}
var _swords := {}  ## arma → modelo
var _heavies := {}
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


func melee_id() -> StringName:
	return weapon if WeaponCatalog.is_swung(weapon) else WeaponCatalog.SWORD


## As armas do arsenal dele, escondidas até irem para a mão.
func _build_arms() -> void:
	for id: StringName in [WeaponCatalog.SWORD, WeaponCatalog.BAT, WeaponCatalog.AXE]:
		if not run.weapons.has(id):
			continue
		var blade: Node3D = SwordModel.new() if id == WeaponCatalog.SWORD else (BatModel.new() if id == WeaponCatalog.BAT else VoidAxeModel.new())
		blade.set("length", rules_of(id).sword_length)
		if id == WeaponCatalog.AXE:
			blade.set("grow", rules_of(id).sword_reach_out / rules.sword_reach_out)
		blade.visible = false
		add_child(blade)
		_swords[id] = blade
	var body: Node3D = model.get("_rider_body")
	for id: StringName in [WeaponCatalog.MACHINE_GUN, WeaponCatalog.BAZOOKA, WeaponCatalog.SHOTGUN, WeaponCatalog.NUKE]:
		if not run.weapons.has(id):
			continue
		var gun: Node3D
		match id:
			WeaponCatalog.MACHINE_GUN:
				gun = MachineGunModel.new()
			WeaponCatalog.BAZOOKA:
				gun = BazookaModel.new()
			WeaponCatalog.SHOTGUN:
				gun = ShotgunModel.new()
				gun.set("cloth", _cloth)
				_shotgun.refill(rules_of(id))
			_:
				gun = NukeBoxModel.new()
		gun.scale = Vector3.ONE * (1.0 if id == WeaponCatalog.BAZOOKA else 1.25)
		gun.position = LanceState.HAND + (Vector3(0.05, 0.25, 0.0) if id == WeaponCatalog.BAZOOKA else Vector3.ZERO)
		gun.visible = false
		body.add_child(gun)
		_heavies[id] = gun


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
		for blade: Node3D in _swords.values():
			blade.visible = false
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
			and not (sim.ghost > 0.0 and fmod(sim.ghost, 0.16) < 0.06)


func _step_arms(delta: float) -> void:
	var p := sample if sample != null else BikeSample.new()
	var lance := weapon == WeaponCatalog.LANCE
	var primary := WeaponCatalog.slot_of(weapon) == WeaponCatalog.PHYSICAL
	lance_state.holstered = not lance
	lance_state.step(p.attack and lance and not boosting, p.shield and primary and not boosting, delta, rules_of(WeaponCatalog.LANCE))
	lance_state.free_aim = p.free_aim
	lance_state.free_dir = LanceState.clamp_reach(p.free_dir, rules)
	lance_state.assist_yaw = p.assist_yaw
	lance_state.aim_pitch = p.aim_pitch
	lance_state.magnet = p.magnet
	flame_wanted = p.flame and weapon == WeaponCatalog.FIRE and not boosting
	var blade_out := WeaponCatalog.is_swung(weapon) and not boosting
	var grounded := sim.mode == BikeSim.Mode.TRACK or sim.mode == BikeSim.Mode.FIELD
	var own := rules_of(melee_id())
	sword.step(delta, own, blade_out, grounded and not WeaponCatalog.self_charging(weapon), sim.speed)
	model.call("show_lance", lance_state, rules_of(WeaponCatalog.LANCE), sim.speed / sim.stats.max_speed)
	model.call("show_torch", false, false)
	var local_aim := global_transform.basis.inverse() * p.aim_dir
	model.call("show_gun", weapon == WeaponCatalog.GUN and not boosting, local_aim)
	model.call("look_toward", global_position + p.aim_dir * 40.0 if p.aim_dir.length() > 0.1 else null)
	var pivot: Variant = model.get("lance_pivot")
	if is_instance_valid(pivot):
		(pivot as Node3D).visible = lance and not boosting
	for id: StringName in _swords:
		var blade: Node3D = _swords[id]
		blade.visible = blade_out and weapon == id
		if not blade.visible:
			continue
		var at := sword.blade(own)
		blade.call("pose", at[0], at[1])
		model.call("hold", blade.transform)
		blade.set("charge", sword.swing_charge if sword.is_swinging() else sword.charge)
		blade.set("swinging", sword.phase in [SwordState.Phase.WINDUP, SwordState.Phase.ACTIVE])
		blade.set("scraping", sword.scraping)
	if run.weapons.has(WeaponCatalog.SHOTGUN):
		_shotgun.step(delta, rules_of(WeaponCatalog.SHOTGUN), weapon == WeaponCatalog.SHOTGUN)
	for id: StringName in _heavies:
		if not is_instance_valid(_heavies[id]):
			continue
		var gun: Node3D = _heavies[id]
		gun.visible = weapon == id and not boosting
		if gun.visible and local_aim.length() > 0.1:
			gun.basis = Basis.looking_at(local_aim, Vector3.UP).scaled(gun.scale)
			if id == WeaponCatalog.SHOTGUN:
				gun.position = LanceState.HAND
			model.call("hold", gun.transform, gun.scale.x)
			if id == WeaponCatalog.SHOTGUN and _shotgun.reload_left > 0.0:
				_juggle(gun, _shotgun.reload_progress(rules_of(id)))


## O malabarismo visto de fora: a escopeta voa por cima da cabeça dele, girando.
func _juggle(gun: Node3D, p: float) -> void:
	var u := clampf((p - ShotgunAnim.TOSS) / (ShotgunAnim.BACK - ShotgunAnim.TOSS), 0.0, 1.0)
	var turn := Basis(Vector3.RIGHT, TAU * 3.0 * u)
	var center := gun.transform * ShotgunAnim.MASS + Vector3.UP * 4.0 * 1.1 * u * (1.0 - u)
	gun.basis = turn * gun.basis
	gun.position = center - gun.basis * ShotgunAnim.MASS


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
			_kick(WeaponCatalog.MACHINE_GUN)
		BikeSample.Shot.ROCKET:
			Sfx.play_at(get_parent(), &"rocket", at, 0.0)
			ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.75, 0.35), 5.0, 8.0, 0.1)
			_kick(WeaponCatalog.BAZOOKA)
		BikeSample.Shot.SHOTGUN, BikeSample.Shot.SHOTGUN_AIR:
			if kind == BikeSample.Shot.SHOTGUN:
				_shotgun.reload_left = 0.0
				_shotgun.cooldown = 0.0
				if _shotgun.ammo <= 0:
					_shotgun.ammo = rules_of(WeaponCatalog.SHOTGUN).sg_ammo
				_shotgun.fire(rules_of(WeaponCatalog.SHOTGUN))
			Sfx.play_at(get_parent(), &"shotgun", at, 0.0, _rng.randf_range(0.92, 1.05))
			ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.75, 0.35), 6.0, 10.0, 0.08)
			_kick(WeaponCatalog.SHOTGUN)
		BikeSample.Shot.NUKE:
			Sfx.play_at(get_parent(), &"button", at, 0.0)
			_kick(WeaponCatalog.NUKE)
		BikeSample.Shot.WAVE:
			Sfx.play_at(get_parent(), &"zap", at, -4.0, 0.7)
		BikeSample.Shot.GUN:
			Sfx.play_at(get_parent(), &"shot", at, -4.0, 0.95)
			ImpactFx.light_flash(get_parent(), at, Color(1.0, 0.8, 0.4), 3.0, 6.0, 0.06)
			model.call("gun_kick")


func _kick(id: StringName) -> void:
	if _heavies.has(id) and is_instance_valid(_heavies[id]):
		(_heavies[id] as Node).call("kick")
		model.call("kick_body", 0.35 if id == WeaponCatalog.MACHINE_GUN else 2.5)
