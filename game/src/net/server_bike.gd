class_name ServerBike
extends Node3D
## Um piloto do lado do servidor (ADR-76), sem desenho: recebe as fotos do cliente, confere, e
## refaz no relógio do árbitro a posição (entre duas fotos), a lança, a aura, a espada e a munição.
## Aura, carga, cadência e pente são contados AQUI: o cliente diz o que apertou, não o que valeu.
## Tem os campos que o JoustReferee.Fighter espera de uma moto.

const TOLERANCE := 0.07  ## s de folga entre os relógios para cadência e recarga
const MAX_SPEED := 115.0  ## m/s: nem boost com explosão passa disso
const MAX_AHEAD := 0.6  ## s que uma foto pode vir adiantada
const MAX_QUEUE := 90

var sim: ServerSim
var rules: JoustRules
var run: PvpRun
var lance_state := LanceState.new()
var sword := SwordState.new()
var guard := ShieldState.new()  ## ADR-136
var gun := GunState.new()
var machine_gun := MachineGunState.new()
var bazooka := BazookaState.new()
var shotgun := ShotgunState.new()
var nuke := NukeState.new()
var flash := FlashState.new()  ## ADR-142
var crossbow := CrossbowState.new()
var drone := DroneState.new()
var blind := false
var _last_bolt := -10.0
var weapon := WeaponCatalog.LANCE
var boosting := false
var flame_wanted := false
var flame_on := false
var eliminated := false
var swapped := false  ## trocou de arma neste passo (TROCA RÁPIDA)
var aim_locked := false
var sample: BikeSample  ## a última foto que já valeu
var ready_shots: Array[Dictionary] = []  ## tiros aceitos neste passo
var last_t := -1.0  ## relógio da foto mais nova
var impacts: Array[Array] = []  ## [efeito, de onde], para os clientes sacudirem
var fall_push := Vector3.ZERO
var _rules := {}
var _queue: Array[BikeSample] = []
var _shots: Array[Dictionary] = []
var _tokens := 3.0  ## balas de metralhadora que a cadência permite agora
var _since_mg := 1.0
var _wave_ready := false
var _last_gun := -1.0
var _last_damage := 1.0


func setup(track: RingTrack, stats: BikeStats, p_rules: JoustRules, p_run: PvpRun, spawn: Array) -> void:
	rules = p_rules
	run = p_run
	sim = ServerSim.new(run.bike_stats(stats), track)
	sim.s = spawn[0]
	sim.x = spawn[1]
	sim.direction = spawn[2]
	sim.float_on()  # ADR-182
	sim.recording = true
	sim.respawn = false
	for id in run.weapons:
		_rules[id] = WeaponStats.rules_for(rules, id, run.weapon_mods(id))
	weapon = run.weapons[0]
	gun.owned = true
	gun.tops_up = true
	shotgun.tops_up = true
	gun.ammo = rules_of(WeaponCatalog.GUN).gun_ammo
	machine_gun.refill(rules_of(WeaponCatalog.MACHINE_GUN))
	bazooka.refill(rules_of(WeaponCatalog.BAZOOKA))
	shotgun.refill(rules_of(WeaponCatalog.SHOTGUN))
	nuke.refill(rules_of(WeaponCatalog.NUKE))
	flash.refill(rules_of(WeaponCatalog.FLASH))
	drone.refill(rules_of(WeaponCatalog.DRONE))
	_place()


func rules_of(id: StringName) -> JoustRules:
	return _rules.get(id, rules)


func held_weapon() -> StringName:
	return weapon


func melee_id() -> StringName:
	return weapon if WeaponCatalog.is_swung(weapon) else WeaponCatalog.SWORD


func has_heavy() -> bool:
	return run.weapon_in(WeaponCatalog.HEAVY) != &""


func on_impact(effect: EncounterResolver.Effect, from: Vector3 = Vector3.ZERO) -> void:
	impacts.append([effect, from])


func fall(push: Vector3) -> void:
	eliminated = true
	fall_push = push


func throw_rider(push: Vector3) -> void:
	fall(push)


func flame_ground() -> Vector3:
	return sim.world_position() - sim.hull_vector() * 1.9 + sim.surface_up() * 0.05


## Guarda uma foto nova. Falso: não passou na conferência e foi ignorada.
func receive(p: BikeSample, now: float) -> bool:
	if p.t <= last_t or p.t > now + MAX_AHEAD or _queue.size() >= MAX_QUEUE or not run.weapons.has(p.weapon):
		return false
	var track := sim.track
	p.speed = minf(p.speed, MAX_SPEED)
	p.vel = p.vel.limit_length(MAX_SPEED)
	if p.mode == BikeSim.Mode.TRACK:
		p.s = track.wrap_s(p.s)
		p.x = clampf(p.x, -track.half_width, track.limit_at(p.s))
	elif p.mode == BikeSim.Mode.FIELD and track.field == null:
		return false
	else:
		var q := track.project(p.pos, _near())
		p.s = q.x
		p.x = q.y
	var before: BikeSample = _queue.back() if not _queue.is_empty() else sample
	var from := before.world_position(track) if before != null else sim.world_position()
	var since := p.t - (before.t if before != null else 0.0)
	var back_to_track := p.events & (1 << BikeSample.EVENTS.find(&"respawn")) != 0 and before != null and before.mode != BikeSim.Mode.TRACK
	if not back_to_track and from.distance_to(p.world_position(track)) > MAX_SPEED * maxf(since, 0.0) + 5.0 + sim.stats.dash_distance:
		return false  # andou mais do que qualquer moto anda
	_check_dodge(p)
	last_t = p.t
	_queue.append(p)
	return true


const DODGE_SLACK := 0.4  ## s de folga na carga da esquiva
var _dodged_at := -INF  ## quando começou a última esquiva que valeu


## Ninguém fica intocável além da esquiva, nem esquiva antes de carregar (ADR-182).
func _check_dodge(p: BikeSample) -> void:
	if p.dodge <= 0.0:
		return
	if p.t - _dodged_at > sim.stats.dash_wait - DODGE_SLACK:
		_dodged_at = p.t
	p.dodge = clampf(sim.stats.dash_safe + 0.03 - (p.t - _dodged_at), 0.0, p.dodge)


## Onde a moto estava na última foto: na fita torcida (ADR-103) diz de que andar ela voou.
func _near() -> float:
	return (_queue.back() as BikeSample).s if not _queue.is_empty() else (sample.s if sample != null else sim.s)


## Leva a moto até o instante `t` do relógio do árbitro.
func advance(t: float, dt: float) -> void:
	var events := 0
	var fresh := false
	swapped = false
	while not _queue.is_empty() and _queue[0].t <= t:
		var p: BikeSample = _queue.pop_front()
		events |= p.events
		_shots.append_array(p.shots)
		_edges(p)
		sample = p
		fresh = true
	if sample != null:
		var next: BikeSample = _queue[0] if not _queue.is_empty() else null
		if next != null and next.mode == sample.mode and next.direction == sample.direction:
			sample.apply_sim(sim)
			_blend(next, clampf((t - sample.t) / maxf(next.t - sample.t, 0.001), 0.0, 1.0))
		else:
			if fresh:
				sample.apply_sim(sim)
			# Faltou foto (rede lenta): segue com os últimos comandos até a próxima chegar.
			sim.recording = false
			sim.step(sample.intent(), minf(dt, t - sample.t) if fresh else dt)
			sim.recording = true
			sim.hit_wall = sample.hit_wall
		_step_weapons(dt)
	sim.events.clear()
	for i in BikeSample.EVENTS.size():
		if events & (1 << i):
			sim.events.append(BikeSample.EVENTS[i])
	_place()
	_step_shots(t)


func _blend(next: BikeSample, k: float) -> void:
	match sample.mode:
		BikeSim.Mode.TRACK:
			var length := sim.track.length()
			sim.s = sim.track.wrap_s(sample.s + wrapf(next.s - sample.s, -length * 0.5, length * 0.5) * k)
			sim.x = lerpf(sample.x, next.x, k)
		BikeSim.Mode.FIELD:
			sim.field_pos = sample.pos.lerp(next.pos, k)
			sim.yaw = lerp_angle(sample.yaw, next.yaw, k)
		_:
			sim.air_pos = sample.pos.lerp(next.pos, k)
			sim.air_vel = sample.vel.lerp(next.vel, k)
	if sample.mode != BikeSim.Mode.TRACK:
		var q := sim.track.project(sim.world_position(), sample.s)
		sim.s = q.x
		sim.x = q.y
	sim.speed = lerpf(sample.speed, next.speed, k)
	sim.heading = lerp_angle(sample.heading, next.heading, k)
	sim.lean = lerpf(sample.roll, next.roll, k)
	sim.nose = lerp_angle(sample.nose, next.nose, k)
	sim.aim = sample.body.lerp(next.body, k).normalized() if sample.body.dot(next.body) > -0.9 else next.body


## O que muda na chegada de uma foto: arma na mão, golpe e estocada (contadores).
func _edges(p: BikeSample) -> void:
	aim_locked = p.aim_locked
	if p.weapon != weapon:
		weapon = p.weapon
		swapped = true
	var primary := WeaponCatalog.slot_of(weapon) == WeaponCatalog.PHYSICAL
	if sample != null and p.thrusts != sample.thrusts and weapon == WeaponCatalog.LANCE and not boosting:
		lance_state.start_thrust(rules_of(WeaponCatalog.LANCE))
	if sample != null and p.swings != sample.swings and primary and weapon != WeaponCatalog.LANCE and not boosting:
		var own := rules_of(weapon)
		var almost := sword.cooldown if sword.phase == SwordState.Phase.IDLE else (own.sword_recover - sword.time + own.sword_cooldown if sword.phase == SwordState.Phase.RECOVER and not sword.parried else INF)
		if almost <= TOLERANCE:
			sword.phase = SwordState.Phase.IDLE
			sword.cooldown = 0.0
			sword.charge = minf(p.swing_charge, sword.charge + 0.2)
			sword.swing()
			_wave_ready = true


func _step_weapons(dt: float) -> void:
	var p := sample
	var primary := WeaponCatalog.slot_of(weapon) == WeaponCatalog.PHYSICAL
	var grounded := sim.mode == BikeSim.Mode.TRACK or sim.mode == BikeSim.Mode.FIELD
	var lance := weapon == WeaponCatalog.LANCE
	lance_state.holstered = not lance
	lance_state.step(p.attack and lance and not boosting, p.shield and primary and weapon != WeaponCatalog.SHIELD and not boosting and not sword.is_swinging(), dt, rules_of(WeaponCatalog.LANCE))
	lance_state.free_aim = p.free_aim
	lance_state.free_dir = LanceState.clamp_reach(p.free_dir, rules)
	lance_state.assist_yaw = p.assist_yaw
	lance_state.aim_pitch = p.aim_pitch
	lance_state.magnet = p.magnet
	var own := rules_of(melee_id())
	var alone := WeaponCatalog.self_charging(weapon)
	var holding := WeaponCatalog.is_swung(weapon) and not boosting
	sword.step(dt, own, holding, grounded and not alone, sim.speed, p.attack)
	if alone and holding and sword.phase == SwordState.Phase.IDLE:
		sword.charge = minf(1.0, sword.charge + dt / own.sword_charge_time)
	guard.step(dt, rules_of(WeaponCatalog.SHIELD), p.attack and weapon == WeaponCatalog.SHIELD and not boosting)
	gun.drawn = weapon == WeaponCatalog.GUN
	gun.step(dt, rules_of(WeaponCatalog.GUN))
	var mg := rules_of(WeaponCatalog.MACHINE_GUN)
	_since_mg += dt
	_tokens = minf(4.0, _tokens + dt * mg.mg_rate * 1.05)
	machine_gun.step(dt, mg, _since_mg < 0.15)
	bazooka.step(dt, rules_of(WeaponCatalog.BAZOOKA), weapon == WeaponCatalog.BAZOOKA and not boosting)
	shotgun.step(dt, rules_of(WeaponCatalog.SHOTGUN), weapon == WeaponCatalog.SHOTGUN and not boosting)
	nuke.step(dt)
	flash.step(dt, rules_of(WeaponCatalog.FLASH))
	crossbow.step(dt, rules_of(WeaponCatalog.CROSSBOW), false)
	drone.step(dt)
	flame_wanted = p.flame and weapon == WeaponCatalog.FIRE and not boosting


## Confere os tiros que já chegaram na hora: arma, pente, cadência e de onde saiu.
func _step_shots(t: float) -> void:
	ready_shots.clear()
	while not _shots.is_empty() and float(_shots[0].t) <= t:
		var shot: Dictionary = _shots.pop_front()
		if eliminated or boosting:
			continue
		var damage := _spend(int(shot.kind), float(shot.t), float(shot.get("power", 1.0)))
		if damage <= 0.0:
			continue
		var origin: Vector3 = shot.origin
		if int(shot.kind) == BikeSample.Shot.NUKE:
			# O alvo no chão: no máximo até onde a mira alcança.
			var to := origin - sim.world_position()
			origin = sim.world_position() + to.limit_length(NukeState.REACH_MAX + 10.0)
		elif origin.distance_to(sim.world_position()) > 5.0 + sim.speed * 0.05:
			origin = sim.world_position() + sim.surface_up() * 1.1
		ready_shots.append({"kind": shot.kind, "origin": origin, "dir": shot.dir, "damage": damage})


## Gasta a munição do tiro e devolve o dano dele (0 = não podia atirar).
func _spend(kind: int, at: float, power: float = 1.0) -> float:
	match kind:
		BikeSample.Shot.GUN:
			var own := rules_of(WeaponCatalog.GUN)
			if weapon != WeaponCatalog.GUN:
				return 0.0
			if gun.reload_left > 0.0 and gun.reload_left <= TOLERANCE:
				gun.step(TOLERANCE, own)
			if gun.cooldown <= TOLERANCE:
				gun.cooldown = 0.0
			if not gun.fire(own):
				return 0.0
			_last_gun = at
			_last_damage = 3.0 if run.perks().has(&"ultima_bala") and gun.ammo <= 0 else 1.0
			return _last_damage
		BikeSample.Shot.GUN_TWIN:
			if absf(at - _last_gun) > 0.02 or not run.perks().has(&"tiro_duplo"):
				return 0.0
			_last_gun = -1.0
			return _last_damage * GunState.TWIN
		BikeSample.Shot.MACHINE_GUN:
			var own := rules_of(WeaponCatalog.MACHINE_GUN)
			if weapon != WeaponCatalog.MACHINE_GUN or _tokens < 1.0:
				return 0.0
			if machine_gun.reload_left > 0.0 and machine_gun.reload_left <= TOLERANCE:
				machine_gun.step(TOLERANCE, own, false)
			if machine_gun.ammo <= 0 or machine_gun.reload_left > 0.0:
				return 0.0
			_tokens -= 1.0
			_since_mg = 0.0
			machine_gun.ammo -= 1
			machine_gun.start_reload(own)
			return own.mg_damage * (1.0 + machine_gun.heat if run.perks().has(&"moedor") else 1.0)
		BikeSample.Shot.ROCKET:
			if weapon != WeaponCatalog.BAZOOKA:
				return 0.0
			if bazooka.reload_left > 0.0 and bazooka.reload_left <= TOLERANCE:
				bazooka.step(TOLERANCE, rules_of(WeaponCatalog.BAZOOKA), true)
			return 1.0 if bazooka.fire() else 0.0
		BikeSample.Shot.SHOTGUN:
			var own := rules_of(WeaponCatalog.SHOTGUN)
			if weapon != WeaponCatalog.SHOTGUN:
				return 0.0
			if shotgun.reload_left > 0.0 and shotgun.reload_left <= TOLERANCE:
				shotgun.step(TOLERANCE, own, true)
			if shotgun.cooldown <= TOLERANCE:
				shotgun.cooldown = 0.0
			return 1.0 if shotgun.fire(own) else 0.0
		BikeSample.Shot.SHOTGUN_AIR:
			if weapon != WeaponCatalog.SHOTGUN or not run.perks().has(&"disparo_ar"):
				return 0.0
			return 1.0 if shotgun.air_shot(rules_of(WeaponCatalog.SHOTGUN), TOLERANCE) else 0.0
		BikeSample.Shot.NUKE:
			if weapon != WeaponCatalog.NUKE:
				return 0.0
			if nuke.cooldown <= TOLERANCE:
				nuke.cooldown = 0.0
			return 1.0 if nuke.fire(rules_of(WeaponCatalog.NUKE)) else 0.0
		BikeSample.Shot.SHIELD:
			return guard.launch(rules_of(WeaponCatalog.SHIELD), 0.05) if weapon == WeaponCatalog.SHIELD else 0.0
		BikeSample.Shot.FLASH:
			if weapon != WeaponCatalog.FLASH:
				return 0.0
			var own := rules_of(WeaponCatalog.FLASH)
			if flash.ammo < own.flash_ammo and flash.back_in <= TOLERANCE:
				flash.step(TOLERANCE, own)
			if flash.cooldown <= TOLERANCE:
				flash.cooldown = 0.0
			return 1.0 if flash.throw(own) else 0.0
		BikeSample.Shot.BOLT:
			var own := rules_of(WeaponCatalog.CROSSBOW)
			if weapon != WeaponCatalog.CROSSBOW or crossbow.cooldown > TOLERANCE:
				return 0.0
			crossbow.cooldown = own.xb_reload
			# A carga cabe no tempo desde o último virote: ninguém carrega antes de rearmar.
			var could := (at - _last_bolt - own.xb_reload + TOLERANCE * 2.0) / own.xb_charge
			_last_bolt = at
			return CrossbowState.power(own, minf(power, could))
		BikeSample.Shot.DRONE:
			if weapon != WeaponCatalog.DRONE:
				return 0.0
			if drone.cooldown <= TOLERANCE:
				drone.cooldown = 0.0
			return 1.0 if drone.launch(rules_of(WeaponCatalog.DRONE)) else 0.0
		BikeSample.Shot.WAVE:
			if not _wave_ready or not sword.is_swinging() or sword.swing_charge < 0.95 or not run.perks().has(&"onda"):
				return 0.0
			_wave_ready = false
			return 1.2
	return 0.0


## Caixa de munição: falso se não coube nada.
func take_crate() -> bool:
	var took := false
	if run.weapons.has(WeaponCatalog.BAZOOKA):
		took = bazooka.add_rocket(rules_of(WeaponCatalog.BAZOOKA)) or took
	if run.weapons.has(WeaponCatalog.MACHINE_GUN):
		took = machine_gun.add_mags(rules_of(WeaponCatalog.MACHINE_GUN)) or took
	if run.weapons.has(WeaponCatalog.NUKE):
		took = nuke.add_bomb(rules_of(WeaponCatalog.NUKE)) or took
	if run.weapons.has(WeaponCatalog.DRONE):
		took = drone.add(rules_of(WeaponCatalog.DRONE)) or took
	return took


## Para onde o jogador olha: a mira que ele manda.
func gaze() -> Vector3:
	return sample.aim_dir if sample != null else sim.forward_vector()


func _place() -> void:
	if is_inside_tree():
		global_transform = sim.pose()
	else:
		transform = sim.pose()
