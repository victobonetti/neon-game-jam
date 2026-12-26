class_name Hunt
extends RefCounted
## Os chefes da Caçada, no servidor (ADR-78). São os do roguelike, com o mesmo cérebro, mais vida e
## um golpe novo cada um:
## - ARÍETE: investidas de boost; na metade, perde as placas e chama um lacaio por jogador;
## - RAINHA: já começa com a pistola; na metade, solta rastro de fogo;
## - SAHUR: na metade, chama outro Sahur e cada bastonada explode;
## - ANTÍPODA: machado que vai e volta e puxão (ADR-169); na metade, arremessa a moto e segue a pé;
## - BLINDADO: mísseis, minas e turbina (ADR-167); na metade, sobrecarga e fogo.
## Os clientes só desenham: recebem uma foto de cada um 30 vezes por segundo, como a de um jogador.

const RivalBike := preload("res://src/vehicle/rival_bike.gd")
const TruckBoss := preload("res://src/vehicle/truck_boss.gd")
const SEND_EVERY := 1.0 / 30.0
const STUN_TIME := 2.5
const CHARGE_TIME := 3.0  ## s da investida do Aríete
const CHARGE_EVERY := Vector2(11.0, 15.0)
const MAX_BOTS := 12
const HEALTH := {&"ariete": 0.65, &"blindado": 0.8}  ## as placas do Aríete já cortam metade do dano; o Blindado cresceu para o roguelike (ADR-167)
const UNSEAT_BELOW := 0.5  ## fração da vida em que um golpe forte já tira o chefe da moto: antes, ele se segura


class Bot:
	var node: Node3D
	var index := 0
	var fighter: Object
	var profile: StringName
	var seed_value := 0
	var spawn: Array = []
	var boss := false
	var phase := 1
	var armor := 1.0
	var stun_until := -1.0
	var next_trick := 8.0
	var target := -1
	var events := 0
	var swings := 0
	var was_swinging := false
	var hit_wall := false


var room: PvpRoom
var bots: Array[Bot] = []
var _health := 1.0
var _damage := 1.0
var _next_send := 0.0
var _rng := RandomNumberGenerator.new()


func _init(p_room: PvpRoom) -> void:
	room = p_room
	_rng.randomize()


func open(bosses: Array, health: float, damage: float) -> void:
	_health = health
	_damage = damage
	var length := room.track.length()
	for k in bosses.size():
		var bot := _add(bosses[k], length * (0.5 + 0.12 * k), 3.0 - 6.0 * k, -1)
		bot.boss = true
		bot.fighter.set("is_boss", true)
		bot.fighter.set("unseat_scale", 0.0)
		bot.next_trick = 8.0 + 4.0 * k
		if bot.profile == &"rainha":
			bot.node.call("arm_gun", 1.8, 0.85, 0.9)
	room.referee.connect("struck", _on_struck)
	room.referee.connect("slashed", _on_slashed)
	room.referee.connect("slash_parried", _on_slash_parried)


func close() -> void:
	for b in bots:
		b.node.queue_free()
	bots.clear()
	room = null


func _add(profile: StringName, s: float, x: float, direction: int, share: float = 1.0) -> Bot:
	var p: Dictionary = CampaignRun.RIVALS[profile]
	var bot := Bot.new()
	bot.profile = profile
	bot.seed_value = _rng.randi() % 10000
	bot.spawn = [snappedf(room.track.wrap_s(s), 0.01), x, direction]
	match profile:
		&"blindado":
			bot.node = TruckBoss.new()
		&"antipoda":
			bot.node = RobotBoss.new()
		_:
			bot.node = RivalBike.new()
	bot.node.set("server_side", true)
	bot.node.set("model_style", profile)
	room.add_child(bot.node)
	bot.node.set_physics_process(false)
	bot.node.call("setup", room.track, PvpRoom.STATS, room.bikes[0].sim, room.rules, bot.spawn[0], x, direction, {}, bot.seed_value)
	bot.index = room.referee.call("add_fighter", bot.node, Color.WHITE)
	bot.fighter = room.referee.get("fighters")[bot.index]
	bot.fighter.set("side", 1)
	BossKit.configure(bot.fighter, p, p.health * _health * share * float(HEALTH.get(profile, 1.0)))
	bot.fighter.set("dmg_out", float(p.dmg) * _damage)
	bot.armor = p.get("armor", 1.0)
	bot.node.set("target_chooser", _choose.bind(bot))
	bot.node.connect("fired", _on_fired.bind(bot))
	bot.node.connect("impacted", func(e: EncounterResolver.Effect, from: Vector3) -> void:
		room._push(["impact", bot.index, PvpWire.pack(e), PvpWire.pack(from)], 1))
	if profile == &"blindado":
		_arm_truck(bot)
	elif profile == &"antipoda":
		_arm_robot(bot)
	bots.append(bot)
	return bot


## Os truques do Antípoda: aqui valem; cada jogador recebe o que se vê, e puxa a própria moto (ADR-169).
func _arm_robot(bot: Bot) -> void:
	_send_hazards(bot)
	bot.node.connect("quaked", func(s: float, x: float, reach: float) -> void:
		room.referee.call("quake", bot.index, s, x, reach)
		room._push(["quake", bot.index, snappedf(s, 0.01), snappedf(x, 0.01), reach], 1))
	bot.node.connect("cued", func(what: StringName, point: Vector3, seconds: float) -> void:
		var prey := -1
		if what == &"pull":
			prey = (room.referee.get("fighters") as Array).find_custom(func(f: Object) -> bool: return f.get("sim") == bot.node.get("prey"))
		room._push(["robot", bot.index, prey, str(what), PvpWire.pack(point), snappedf(seconds, 0.01)], 2))


## Os perigos do Blindado: aqui eles contam o tempo e explodem; cada jogador recebe o aviso (ADR-167).
func _arm_truck(bot: Bot) -> void:
	_send_hazards(bot)
	bot.node.connect("cued", func(what: StringName, seconds: float) -> void: room._push(["cue", bot.index, str(what), seconds], 1))
	bot.node.connect("broke", func(part: int) -> void: room._push(["part", bot.index, part], 1))


func _send_hazards(bot: Bot) -> void:
	bot.node.set("referee", room.referee)
	var hazards: BossHazards = bot.node.get("hazards")
	hazards.placed.connect(func(id: int, kind: StringName, point: Vector3, delay: float, radius: float) -> void:
		room._push(["hazard", bot.index, id, str(kind), PvpWire.pack(point), snappedf(delay, 0.01), radius], 0))
	hazards.cleared.connect(func(id: int) -> void: room._push(["hazard_gone", bot.index, id], 0))


func _choose(bot: Bot) -> Array:
	var f: Object = room.referee.call("choose_target", bot.index)
	if f == null:
		return []
	bot.target = room.referee.get("fighters").find(f)
	return [f.get("sim"), f.get("lance")]


func roster() -> Array:
	return bots.map(_describe)


func _describe(b: Bot) -> Dictionary:
	return {"i": b.index, "p": str(b.profile), "at": b.spawn, "hp": snappedf(b.fighter.get("max_rider"), 0.1), "boss": b.boss}


## Quem derrubou cada chefe e lacaio.
func killers(players: int) -> Array:
	var out := []
	for b in bots:
		if b.fighter.get("down") and int(b.fighter.get("last_hit_by")) < players:
			out.append(int(b.fighter.get("last_hit_by")))
	return out


func step(dt: float) -> void:
	var trails: FireTrails = room.referee.call("fires")
	for b: Bot in bots.duplicate():
		if b.fighter.get("down") and float(b.node.get("_down_time")) > 3.0:
			continue
		var brain: RivalBrain = b.node.get("brain")
		brain.fire_fuel = b.fighter.get("fuel")
		brain.fire_block_x = NAN if trails.flames.is_empty() else trails.blocking_x(b.node.get("sim"), b.index, 40.0, 2.4)
		b.node.call("_physics_process", dt)
		var sim: BikeSim = b.node.get("sim")
		b.events |= BikeSample.event_bits(sim.events)
		b.hit_wall = b.hit_wall or sim.hit_wall
		var sword: SwordState = b.node.get("sword")
		if sword != null:
			if sword.is_swinging() and not b.was_swinging:
				b.swings = (b.swings + 1) & 255
			b.was_swinging = sword.is_swinging()
		if b.profile == &"antipoda":
			b.fighter.set("hit_scale", b.node.get("hit_scale"))
		if [&"blindado", &"antipoda"].has(b.profile) and float(b.node.call("exposed")) > 1.0:
			b.fighter.set("open_mult", b.node.call("exposed"))
			b.fighter.set("open_until", room.t + 0.1)
		if b.boss and not b.fighter.get("down"):
			_tricks(b)


func _tricks(b: Bot) -> void:
	var f := b.fighter
	var clock := room.t
	if b.profile == &"ariete":
		f.set("dmg_in", (1.0 if f.call("opened", clock) else b.armor) * (2.5 if clock <= b.stun_until else 1.0))
	var left := minf(float(f.get("rider")) / float(f.get("max_rider")), float(f.get("machine")) / float(f.get("max_machine")))
	f.set("unseat_scale", 0.8 if left <= UNSEAT_BELOW and b.profile != &"antipoda" else 0.0)
	if b.profile == &"blindado":
		b.node.call("wear", left, f)
	if b.phase == 1 and left <= 0.5:
		_phase_two(b)
	if clock < b.next_trick:
		return
	match b.profile:
		&"ariete":
			b.next_trick = clock + _rng.randf_range(CHARGE_EVERY.x, CHARGE_EVERY.y)
			if clock > b.stun_until:
				room.referee.call("grant_boost", b.index)
				f.set("boost_until", clock + CHARGE_TIME)
				room._push(["boost", b.index, CHARGE_TIME], 1)


func _phase_two(b: Bot) -> void:
	b.phase = 2
	room._push(["phase", b.index, str(b.profile)], 1)
	var brain: RivalBrain = b.node.get("brain")
	brain.cruise_ratio = 1.0
	var length := room.track.length()
	var near := room.bikes[maxi(0, b.target) % room.bikes.size()].sim
	match b.profile:
		&"ariete":
			b.armor = 0.75
			for k in room.seats.size():
				_reinforce(&"lacaio", near.s + length * (0.3 + 0.12 * k), -4.0 + 2.6 * k, 1 if k % 2 == 0 else -1, 0.7)
		&"rainha":
			b.fighter.set("dmg_out", float(b.fighter.get("dmg_out")) * 1.25)
			brain.feint_chance = 0.75
			b.node.call("arm_gun", 1.4, 0.9, 0.75)
			BossKit.give_fire(b.fighter, 0.8)
		&"sahur":
			_reinforce(&"sahur", near.s + length * 0.45, 0.0, -near.direction, 0.45)
		&"antipoda":
			b.node.call("overdrive")
		&"blindado":
			b.node.call("overdrive")
			BossKit.give_fire(b.fighter, 0.6)


func _reinforce(profile: StringName, s: float, x: float, direction: int, share: float) -> void:
	if bots.size() < MAX_BOTS:
		room._push(["spawn", _describe(_add(profile, s, x, direction, share))], 0)


## Aparado, o Antípoda perde a série e cambaleia.
func _on_slash_parried(attacker: int, _target: int, perfect: bool, _point: Vector3) -> void:
	for b in bots:
		if b.index == attacker and b.profile == &"antipoda":
			b.node.call("daze", perfect)


## Aparada perfeita na carga do Aríete: guarda aberta.
func _on_struck(attacker: int, _defender: int, result: EncounterResolver.Result, _point: Vector3) -> void:
	if result.defender.outcome != EncounterResolver.Outcome.PERFECT_PARRY:
		return
	for b in bots:
		if b.index == attacker and b.boss and b.profile == &"ariete":
			b.stun_until = room.t + STUN_TIME
			(b.node.get("sim") as BikeSim).apply_impact(0.0, 0.5, STUN_TIME * 0.6, 0.6)
			room._push(["guard", b.index], 1)


## Bastonada do Sahur na segunda fase: pega também quem está perto.
func _on_slashed(attacker: int, _target: int, _result: EncounterResolver.Result, point: Vector3) -> void:
	for b in bots:
		if b.index == attacker and b.profile == &"sahur" and b.phase == 2:
			room.referee.get("_pending_blasts").append({"t": 0.05, "owner": b.index, "point": point, "power": 0.3, "radius": 9.0})


func _on_fired(origin: Vector3, dir: Vector3, b: Bot) -> void:
	room.referee.call("fire", b.index, origin, dir)
	_tell_shot(b, BikeSample.Shot.MACHINE_GUN if b.profile == &"blindado" else BikeSample.Shot.GUN, origin, dir)


func _tell_shot(b: Bot, kind: int, origin: Vector3, dir: Vector3) -> void:
	room._push(["shot", b.index, kind, PvpWire.pack(origin), [snappedf(dir.x, 0.0001), snappedf(dir.y, 0.0001), snappedf(dir.z, 0.0001)], snappedf(room.t, 0.001)], 1)


## Uma foto de cada um para cada jogador.
func send() -> void:
	if room.now < _next_send:
		return
	_next_send = room.now + SEND_EVERY  # tempo de verdade: na câmera lenta as fotos não rareiam
	for b in bots:
		if b.fighter.get("down"):
			continue
		var data := _sample(b).write()
		b.events = 0
		b.hit_wall = false
		for i in room.seats.size():
			if room.seats[i].peer != null:
				room.seats[i].peer.call("send_bytes", PvpWire.write_bot(b.index, b.node.get("gun_aim"), b.node.get("gun_locked"),
						PvpWire.index_for(maxi(0, b.target), i), b.node.get("gun_miss"), data))


func _sample(b: Bot) -> BikeSample:
	var p := BikeSample.new()
	var sim: BikeSim = b.node.get("sim")
	var lance: LanceState = b.node.get("lance_state")
	var brain: RivalBrain = b.node.get("brain")
	var want: BikeIntent = b.node.get("intent")
	var sword: SwordState = b.node.get("sword")
	p.capture_sim(sim)
	p.hit_wall = b.hit_wall
	if b.profile == &"blindado":
		p.yaw = sim.slip  # na pista o rumo do platô está livre: leva o corpo atravessado (ADR-116)
	p.t = room.t
	p.events = b.events
	p.swings = b.swings
	if brain.gun != null and brain.gun.drawn:
		p.weapon = WeaponCatalog.GUN
	elif sword != null:
		p.weapon = {&"sahur": WeaponCatalog.BAT, &"antipoda": WeaponCatalog.AXE}.get(b.profile, WeaponCatalog.SWORD)
		p.swing_charge = sword.swing_charge
	p.throttle = want.throttle
	p.brake = want.brake
	p.steer = want.steer
	p.attack = lance.attack_held
	p.shield = lance.shielding
	p.flame = b.node.get("flame_wanted")
	p.free_aim = lance.free_aim
	p.free_dir = lance.free_dir if lance.free_dir.length() > 0.5 else Vector3.FORWARD
	p.assist_yaw = lance.assist_yaw
	p.aim_pitch = lance.aim_pitch
	p.magnet = lance.magnet
	var aim: Vector3 = (b.node.get("gun_aim_to") as Vector3) - (b.node.get("gun_aim_from") as Vector3)
	p.aim_dir = aim.normalized() if aim.length() > 0.5 else sim.forward_vector()
	return p
