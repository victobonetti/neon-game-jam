class_name PvpBot
extends RefCounted
## Um jogador de mentira numa sala fechada (ADR-155). Joga como gente: pilota a própria moto, manda as mesmas
## fotos e os mesmos tiros (`PvpRoom.sample`), e o servidor confere pente, cadência e carga dele como os de
## qualquer um. Escolhe cartas, usa a skill e pega o que está na pista. Não tem vida nem dano a mais ou a menos.
## Dirige com o `RivalBrain` da campanha; a escolha da arma e a mira são daqui.

const NAMES: Array[String] = ["BOT KAI", "BOT MEI", "BOT JUN"]
const DT := 1.0 / 60.0
const CARD_WAIT := Vector2(1.0, 2.5)  ## s para escolher cada carta
const AIM_ERROR := 1.3  ## graus que a mira passeia em volta do alvo
const AIM_START := 2.5  ## × isso a mais logo que põe alguém na mira
const DRAW := 0.35  ## s com a arma na mão antes do primeiro tiro
const FRONT := 0.25  ## cosseno: só atira em quem está à frente
const SWITCH := 0.5  ## s entre uma troca de arma e outra

var _room: PvpRoom
var _i := 0
var _rng := RandomNumberGenerator.new()
var _pick_at := 0.0
var sim: BikeSim
var _brain: RivalBrain
var _lance := LanceState.new()
var _clock := 0.0
var _target := -1
var _look_at := 0.0  ## quando escolher alvo de novo
var weapon := WeaponCatalog.LANCE
var _drawn_at := 0.0
var _switch_at := 0.0
var _aim := Vector3.FORWARD
var _seen := 0.0  ## s com o alvo na mira
var _fire_at := 0.0
var _burst_until := 0.0
var _flash_at := 0.0
var _swings := 0
var _swing_at := 0.0
var _charging := 0.0  ## s carregando a besta
var _skill_at := 0.0
var _phase := 0.0


func _init() -> void:
	_rng.randomize()


## A sala fala com ele como com qualquer conexão; ele lê tudo direto da sala.
func send_json(_d: Dictionary) -> void:
	pass


func send_bytes(_b: PackedByteArray) -> void:
	pass


## Classe e moto sorteadas; metade das vezes com o kit recomendado, metade com um qualquer.
func dress(seat: PvpRoom.Seat) -> void:
	seat.skill = SkillCatalog.IDS[_rng.randi() % SkillCatalog.IDS.size()]
	seat.bike = BikeCatalog.IDS[_rng.randi() % BikeCatalog.IDS.size()]
	seat.kit = []
	if _rng.randf() < 0.5:
		for slot in SkillCatalog.KIT_SLOTS:
			var options := WeaponCatalog.DATA.keys().filter(func(w: StringName) -> bool: return WeaponCatalog.slot_of(w) == slot)
			seat.kit.append(str(options[_rng.randi() % options.size()]))


# --- Cartas -------------------------------------------------------------------------------------

func open_cards(now: float) -> void:
	_pick_at = now + _rng.randf_range(CARD_WAIT.x, CARD_WAIT.y)


func choose_cards(room: PvpRoom, i: int, now: float) -> void:
	if now < _pick_at or room.game.picks_left[i] <= 0:
		return
	open_cards(now)
	var run := room.game.runs[i]
	room.handle(i, {"m": "pick", "i": 0 if run.choosing_heavy() and _rng.randf() < 0.5 else _rng.randi() % maxi(1, run.cards.size())}, now)


# --- A luta -------------------------------------------------------------------------------------

func enter(room: PvpRoom, i: int) -> void:
	_room = room
	_i = i
	var spawn := room._spawn(i)
	sim = BikeSim.new(room.game.runs[i].bike_stats(PvpRoom.STATS), room.track)
	sim.s = spawn[0]
	sim.x = spawn[1]
	sim.direction = spawn[2]
	sim.float_on()
	room.bikes[i].sim.twin = sim
	room.referee.get("fighters")[i].set("aim_help", false)  # a mira dele já é a de um bot
	_lance = LanceState.new()
	_brain = RivalBrain.new(sim, room.bikes[(i + 1) % room.bikes.size()].sim, room.rules, _rng.randi())
	_brain.lance = room.bikes[i].lance_state
	_brain.cruise_ratio = _rng.randf_range(0.85, 1.0)
	_brain.fire_owned = room.game.runs[i].weapons.has(WeaponCatalog.FIRE)
	_brain.fire_chance = 0.8
	_brain.dodge_chance = 0.4
	_clock = 0.0
	_target = -1
	_look_at = 0.0
	weapon = room.game.runs[i].weapons[0]
	_drawn_at = 0.0
	_switch_at = 0.0
	_aim = sim.aim
	_seen = 0.0
	_fire_at = 0.0
	_burst_until = 0.0
	_flash_at = _rng.randf_range(1.0, 4.0)
	_swing_at = 0.0
	_charging = 0.0
	_skill_at = _rng.randf_range(2.0, 5.0)
	_phase = _rng.randf() * TAU


## Joga até o instante `clock` da luta, uma foto por passo.
func play(clock: float) -> void:
	var steps := 0
	while _clock + DT <= clock and steps < PvpRoom.MAX_STEPS:
		steps += 1
		_clock += DT
		if _room.bikes[_i].eliminated:
			return
		_step()


func _step() -> void:
	var me: Object = _room.referee.get("fighters")[_i]
	var bike := _room.bikes[_i]
	var blind: bool = me.call("blinded", _room.t)
	var boosting: bool = me.call("boosted", _room.t)
	for key: StringName in [&"pace", &"boost_speed", &"boost_accel", &"brake_scale"]:  # o que o árbitro pôs na moto dele
		sim.set(key, bike.sim.get(key))
	_find_target()
	var want := _drive(me, blind, boosting)
	var p := BikeSample.new()
	if not blind and not boosting and _target >= 0:
		_choose_weapon(bike)
		_fight(p, bike)
	else:
		_seen = 0.0
		_charging = 0.0
	if not blind:
		_use_skill()
	if p.attack or p.shield or not p.shots.is_empty() or _bike_swings():
		sim.square_up()
	sim.step(want, DT)
	_write(p, want, blind or boosting)
	_room.sample(_i, p.write(), _room.now)


func _bike_swings() -> bool:
	return _room.bikes[_i].sword.is_swinging()


func _find_target() -> void:
	if _clock < _look_at and _target >= 0 and not _room.referee.get("fighters")[_target].get("down"):
		return
	_look_at = _clock + 0.3
	var f: Object = _room.referee.call("choose_target", _i)
	var next: int = (_room.referee.get("fighters") as Array).find(f) if f != null else -1
	if next != _target:
		_seen = 0.0
	_target = next
	if f != null:
		_brain.set_target(f.get("sim"), f.get("lance"))


func _drive(me: Object, blind: bool, boosting: bool) -> BikeIntent:
	var trails: FireTrails = _room.referee.call("fires")
	_brain.boosting = boosting
	_brain.fire_fuel = me.get("fuel")
	_brain.fire_block_x = NAN if trails.flames.is_empty() else trails.blocking_x(sim, _i, 40.0, 2.4)
	_brain.pass_distance = 0.0 if weapon == WeaponCatalog.SHIELD else NAN
	_brain.seek_x = _loot_x()
	_stay_in_zone()
	_brain.train = _room.train
	_brain.time = _clock
	var want := _brain.think(DT)
	if blind:
		_brain.grope()
		want.steer = 0.0
		want.brake = 0.0
	else:
		_brain.update_fire(DT)
	return want


## Esfera de boost ou, para quem tem pesada, caixa de munição logo à frente: o x dela.
func _loot_x() -> Variant:
	var spots: Array[Vector2] = []
	if _room._orb != Vector2.INF:
		spots.append(_room._orb)
	if _room.bikes[_i].has_heavy():
		for at: Vector3 in _room._crates.values():
			spots.append(_room.track.project(at))
	var length := _room.track.length()
	for q in spots:
		var ahead := wrapf(q.x - sim.s, -length * 0.5, length * 0.5) * sim.direction
		if ahead > 4.0 and ahead < 90.0:
			return q.y
	return null


## Vai ficar fora da zona: volta para o centro dela.
func _stay_in_zone() -> void:
	_brain.pull = 0
	if sim.is_off_track() or not _room.zone.outside(sim.s, _clock + 2.0):
		return
	_brain.pull = -1 if _room.zone.offset(sim.s) > 0.0 else 1


# --- Armas --------------------------------------------------------------------------------------

func _far() -> float:
	return sim.world_position().distance_to((_brain.target as BikeSim).world_position())


## s até cruzar com o alvo; INF se não vêm um para o outro.
func _meets_in() -> float:
	var ahead := RivalBrain.ahead_of(sim, _brain.target)
	return JoustRules.time_to_contact(ahead, _brain.closing()) if _brain.head_on() and ahead > -2.0 else INF


func _choose_weapon(bike: ServerBike) -> void:
	if _brain.flame_now:
		_draw_weapon(WeaponCatalog.FIRE, true)
		return
	if _clock < _switch_at:
		return
	var run := bike.run
	var far := _far()
	var heavy := run.weapon_in(WeaponCatalog.HEAVY)
	var light := run.weapon_in(WeaponCatalog.LIGHT)
	var close := far < 16.0 or _meets_in() < (1.1 if weapon == WeaponCatalog.LANCE or run.weapon_in(WeaponCatalog.PHYSICAL) == WeaponCatalog.LANCE else 0.6)
	if close and not (light == WeaponCatalog.SHOTGUN and _ready_to_use(light, bike, far)):
		_draw_weapon(run.weapon_in(WeaponCatalog.PHYSICAL))
	elif heavy != &"" and _ready_to_use(heavy, bike, far):
		_draw_weapon(heavy)
	elif light != &"" and _ready_to_use(light, bike, far):
		_draw_weapon(light)
	else:
		_draw_weapon(run.weapon_in(WeaponCatalog.PHYSICAL))


func _draw_weapon(id: StringName, now: bool = false) -> void:
	if id == weapon or id == &"":
		return
	weapon = id
	_drawn_at = _clock
	_switch_at = _clock + (0.0 if now else SWITCH)
	_seen = 0.0
	_charging = 0.0


## Tem munição e o alvo está à distância em que ela serve?
func _ready_to_use(id: StringName, bike: ServerBike, far: float) -> bool:
	if not _in_front():
		return false
	match id:
		WeaponCatalog.GUN:
			return far < 110.0 and (bike.gun.ammo > 0 or bike.gun.reload_left > 0.0 and weapon == id)
		WeaponCatalog.SHOTGUN:
			return far < 20.0 and bike.shotgun.ammo > 0
		WeaponCatalog.CROSSBOW:
			return far > 14.0 and far < 100.0
		WeaponCatalog.FLASH:
			return far > 12.0 and far < 45.0 and bike.flash.ammo > 0 and _clock > _flash_at
		WeaponCatalog.MACHINE_GUN:
			return far < 90.0 and (bike.machine_gun.ammo > 0 or bike.machine_gun.reload_left > 0.0)
		WeaponCatalog.BAZOOKA:
			return far > 20.0 and far < 80.0 and (bike.bazooka.loaded or bike.bazooka.reserve > 0)
		WeaponCatalog.NUKE:
			return far > 45.0 and far < 100.0 and bike.nuke.can_fire()
		WeaponCatalog.DRONE:
			return far > 20.0 and far < 130.0 and bike.drone.charges > 0 and bike.drone.cooldown <= 0.0
	return false


func _in_front() -> bool:
	var to := _brain.target.world_position() - sim.world_position()
	return to.length() > 1.0 and to.normalized().dot(sim.aim) > FRONT \
			and not _room.track.blocks(sim.pose() * Vector3(0.0, 1.5, 0.0), _brain.target.pose() * Vector3(0.0, 1.5, 0.0))


func _fight(p: BikeSample, bike: ServerBike) -> void:
	var own := bike.rules_of(weapon)
	if WeaponCatalog.slot_of(weapon) == WeaponCatalog.PHYSICAL:
		_melee(p, bike, own)
		return
	if weapon == WeaponCatalog.FIRE:
		p.flame = _brain.flame_now
		return
	var hand := sim.pose() * LanceState.HAND
	_take_aim(hand, own)
	if not _in_front():
		_seen = 0.0
		_charging = 0.0
		return
	_seen += DT
	var up := sim.world_up()
	match weapon:
		WeaponCatalog.GUN:
			if bike.gun.ammo > 0 and bike.gun.reload_left <= 0.0 and _can_fire():
				var dir := _scatter(_aim, own.player_gun_spread)
				_shoot(p, BikeSample.Shot.GUN, hand, dir)
				if bike.run.perks().has(&"tiro_duplo"):
					_shoot(p, BikeSample.Shot.GUN_TWIN, hand, _scatter(_aim, own.player_gun_spread + 0.5))
				_fire_at = _clock + own.gun_cooldown + _rng.randf_range(0.12, 0.35)
		WeaponCatalog.SHOTGUN:
			if bike.shotgun.ammo > 0 and _can_fire():
				_shoot(p, BikeSample.Shot.SHOTGUN, hand, _aim)
				_fire_at = _clock + own.sg_cooldown + _rng.randf_range(0.1, 0.3)
		WeaponCatalog.CROSSBOW:
			if bike.crossbow.cooldown <= 0.0:
				p.attack = true
				_charging += DT
				if _charging >= own.xb_charge and _can_fire():
					_shoot(p, BikeSample.Shot.BOLT, hand, _aim)
					_charging = 0.0
					_fire_at = _clock + own.xb_reload + 0.1
		WeaponCatalog.MACHINE_GUN:
			if _clock > _burst_until + 0.6:
				_burst_until = _clock + _rng.randf_range(0.7, 1.5)
			if bike.machine_gun.ammo > 0 and bike.machine_gun.reload_left <= 0.0 and _clock < _burst_until and _can_fire():
				_shoot(p, BikeSample.Shot.MACHINE_GUN, hand, _scatter(_aim, own.mg_spread))
				_fire_at = maxf(_fire_at, _clock - DT) + 1.0 / own.mg_rate
		WeaponCatalog.BAZOOKA:
			if bike.bazooka.loaded and _can_fire():
				_shoot(p, BikeSample.Shot.ROCKET, hand, _aim)
				_fire_at = _clock + 0.5
		WeaponCatalog.FLASH:
			if _can_fire():
				_shoot(p, BikeSample.Shot.FLASH, hand, (_aim + up * 0.12).normalized())
				_flash_at = _clock + _rng.randf_range(4.0, 8.0)
				_fire_at = _clock + 0.5
				_switch_at = 0.0
		WeaponCatalog.DRONE:
			if _can_fire():
				_shoot(p, BikeSample.Shot.DRONE, hand, _aim)
				_fire_at = _clock + 0.5
				_switch_at = 0.0
		WeaponCatalog.NUKE:
			if _can_fire():
				var spot := _where_in(own.nuke_delay) + _brain.target.forward_vector() * _rng.randf_range(-8.0, 8.0)
				var to := spot - sim.world_position()
				if to.length() > 40.0:  # perto demais pega ele também
					_shoot(p, BikeSample.Shot.NUKE, NukeState.ground(_room.track, sim.world_position() + to.limit_length(NukeState.REACH_MAX)), Vector3.DOWN)
					_switch_at = 0.0
				_fire_at = _clock + 0.5


func _can_fire() -> bool:
	return _clock >= _fire_at and _clock - _drawn_at >= DRAW and _seen >= 0.3


func _shoot(p: BikeSample, kind: int, from: Vector3, dir: Vector3) -> void:
	p.shots.append({"kind": kind, "t": _clock, "origin": from, "dir": dir.normalized(), "power": 1.0})


## Onde o alvo vai estar daqui a `seconds`.
func _where_in(seconds: float) -> Vector3:
	var t: BikeSim = _brain.target
	var way := t.air_vel if t.mode == BikeSim.Mode.AIR else t.forward_vector() * t.speed
	return t.world_position() + way * t.pace * (seconds + maxf(0.0, _clock - _room.t))


## A mira persegue o peito do alvo com o adiantamento certo, atrasa um pouco e passeia em volta dele.
func _take_aim(hand: Vector3, own: JoustRules) -> void:
	var t: BikeSim = _brain.target
	var speed := _room.rules.bullet_speed
	if weapon == WeaponCatalog.BAZOOKA:
		speed = own.rocket_speed
	elif weapon == WeaponCatalog.CROSSBOW:
		speed = own.xb_speed
	var flight := hand.distance_to(t.world_position()) / speed
	var goal := _where_in(flight) + t.world_up() * LanceState.CHEST_HEIGHT
	if weapon == WeaponCatalog.CROSSBOW:
		goal += sim.world_up() * 0.5 * own.xb_drop * flight * flight
	var up := sim.world_up()
	var dir := (goal - hand).normalized()
	var off := deg_to_rad(AIM_ERROR) * (1.0 + AIM_START * exp(-_seen / 0.5))
	var side := dir.cross(up)
	dir = dir.rotated(up, off * sin(_clock * 2.3 + _phase))
	if side.length() > 0.1:
		dir = dir.rotated(side.normalized(), off * 0.6 * sin(_clock * 3.1 + _phase * 2.0))
	_aim = _aim.slerp(dir, 1.0 - exp(-DT * 14.0)).normalized() if _aim.dot(dir) > -0.95 else dir


func _scatter(dir: Vector3, degrees: float) -> Vector3:
	var side := dir.cross(sim.world_up())
	var out := dir.rotated(sim.world_up(), deg_to_rad(_rng.randf_range(-degrees, degrees)))
	return out.rotated(side.normalized(), deg_to_rad(_rng.randf_range(-degrees, degrees))) if side.length() > 0.1 else out


func _melee(p: BikeSample, bike: ServerBike, own: JoustRules) -> void:
	_aim = sim.aim
	var meets := _meets_in()
	if weapon == WeaponCatalog.LANCE:
		p.attack = _brain.lance_down
		p.shield = _brain.shield_up
		return
	if weapon == WeaponCatalog.SHIELD:
		p.attack = meets < 0.6 or _far() < 9.0
		if not p.attack and meets > 1.2 and _far() > 15.0 and _far() < 55.0 and bike.guard.reserve > 0.7 and not bike.guard.away and _in_front() and _clock >= _fire_at:
			var hand := sim.pose() * LanceState.HAND
			var goal := _where_in(_far() / own.disc_speed) + _brain.target.world_up()
			_shoot(p, BikeSample.Shot.SHIELD, hand, _scatter(goal - hand, 2.0))
			_fire_at = _clock + 2.0
		return
	p.shield = _brain.shield_up
	if bike.sword.is_swinging() and bike.sword.swing_charge >= 0.95 and _clock - _swing_at < 0.4 and bike.run.perks().has(&"onda"):
		_shoot(p, BikeSample.Shot.WAVE, sim.pose() * LanceState.HAND, sim.aim)
	if not bike.sword.can_swing() or _clock < _swing_at + 0.3:
		return
	var t: BikeSim = _brain.target
	var inv := sim.pose().affine_inverse()
	var closing := inv.basis * (t.forward_vector() * t.speed * t.pace - sim.forward_vector() * sim.speed * sim.pace)
	var there := inv * _where_in(0.0) + closing * (own.sword_windup + own.sword_active * 0.25 + _rng.randf_range(-0.04, 0.04))
	if SwordState.in_reach(there, own, 0.0):
		_swings = (_swings + 1) & 255
		_swing_at = _clock


## Aperta a skill quando ela serve: Fantasma e Pulso de perto, a parada de tempo com arma de tiro na mão.
func _use_skill() -> void:
	if _clock < _skill_at or _target < 0:
		return
	_skill_at = _clock + 0.5
	var run := _room.game.runs[_i]
	if _room.focus[_i] < float(run.stats.skill_cost):
		return
	var far := _far()
	var good := false
	match run.skill:
		SkillCatalog.FANTASMA:
			good = far < 45.0
		SkillCatalog.PULSO:
			good = far < SkillCatalog.pulse_radius(run.perks()) * 0.8
		_:
			good = far < 60.0 and WeaponCatalog.slot_of(weapon) != WeaponCatalog.PHYSICAL
	if good and _rng.randf() < 0.5:
		_room.handle(_i, {"m": "skill"}, _room.now)


func _write(p: BikeSample, want: BikeIntent, idle: bool) -> void:
	p.capture_sim(sim)
	p.t = _clock
	p.weapon = weapon
	p.events = BikeSample.event_bits(sim.events)
	p.swings = _swings
	p.swing_charge = 1.0
	p.throttle = want.throttle
	p.brake = want.brake
	p.steer = want.steer
	if idle:
		p.attack = false
		p.shield = false
	# O braço do bastonete procura o alvo como o de quem joga.
	var aim: Variant = null
	if _target >= 0 and _brain.head_on() and RivalBrain.ahead_of(sim, _brain.target) > 0.0:
		aim = sim.passes_left(_brain.target)
	_lance.lowered = _room.bikes[_i].lance_state.lowered
	_lance.aim_assist(aim, _room.rules, DT)
	p.assist_yaw = _lance.assist_yaw
	p.aim_pitch = _lance.aim_pitch
	p.magnet = _lance.magnet
	p.aim_dir = _aim
