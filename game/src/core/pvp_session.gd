extends "res://src/core/map_session.gd"
## Um round online (ADR-76, ADR-77, ADR-78). A mesma justa de sempre com três trocas: o árbitro é o
## espelho do servidor (NetReferee), os outros são gente (RemoteBike) ou chefes que o servidor pilota
## (RemoteBoss), e a esfera e as caixas de munição vêm da rede. A moto daqui é simulada aqui, sem atraso, e mandada 60 vezes por segundo.

const NetReferee := preload("res://src/net/net_referee.gd")
const RemoteBike := preload("res://src/vehicle/remote_bike.gd")
const RemoteBoss := preload("res://src/vehicle/remote_boss.gd")
const Campaign := preload("res://src/core/campaign_session.gd")
const NameTags := preload("res://src/ui/name_tags.gd")
const Spectator := preload("res://src/core/spectator.gd")
## Cor da moto de cada lugar da sala: todos veem a mesma pessoa da mesma cor.
const PLAYER_PALETTES: Array[Dictionary] = [
	{"frame": MechBike.Frame.LEAO, "white": Color(0.88, 0.85, 0.76), "blue": Color(0.12, 0.3, 0.85), "navy": Color(0.08, 0.13, 0.36), "gold": Color(0.88, 0.7, 0.25)},
	{"frame": MechBike.Frame.JAVALI, "white": Color(0.16, 0.17, 0.18), "blue": Color(0.03, 0.7, 0.24), "navy": Color(0.05, 0.18, 0.09), "gold": Color(0.75, 0.78, 0.8)},
	{"frame": MechBike.Frame.ESTRELA, "white": Color(0.85, 0.82, 0.9), "blue": Color(0.6, 0.15, 0.75), "navy": Color(0.24, 0.07, 0.34), "gold": Color(0.95, 0.6, 0.9)},
	{"frame": MechBike.Frame.LEAO, "white": Color(0.2, 0.18, 0.16), "blue": Color(0.95, 0.5, 0.08), "navy": Color(0.34, 0.17, 0.05), "gold": Color(1.0, 0.85, 0.4)},
]
const SEND_EVERY := 1.0 / 60.0
const ORB_UP := 1.3

var client: PvpClient
var run: PvpRun
var remotes: Array[Node3D] = []  ## os outros jogadores, na ordem do cliente
var bosses: Array[Node3D] = []  ## chefes e lacaios da caçada
var spectator: Node
var zone: ArenaZone  ## ADR-124; null = o servidor não mandou
var _zone_told := false
var _robot_told := {}  ## truques do Antípoda já explicados
var _next_send := 0.0
var _swings := 0
var _thrusts := 0
var _was_swinging := false
var _was_thrusting := false
var _swing_charge := 0.0
var _events := 0
var _hit_wall := false
var _shots: Array[Dictionary] = []
var _crate_nodes := {}  ## número da caixa → nó
var _crate_maker: Node3D
var _hazards := {}  ## chefe → HazardFx


func _ready() -> void:
	client = PvpClient.get_client(get_tree())
	run = client.run
	overlay = client.overlay
	rules = PvpRun.base_rules(client.mode)
	player_weapons = run.weapons.duplicate()
	bike_stats_override = run.bike_stats(BIKE_STATS)
	arena_fire_rival = -1
	orb_enabled = false
	local_pickups = false
	slow_speeds_lance = false  # a lança do servidor anda no relógio de todos
	super()
	bike.set("outside_palette", PLAYER_PALETTES[client.slots[0] % PLAYER_PALETTES.size()])
	_place_bike()
	bike.set("perks", run.perks())
	bike.call("build_weapon_rules", run.weapon_mods)
	bike.call("refill_ammo")
	bike.set("can_spin", client.can_spin)
	if not client.can_spin:
		rules.lance_regen = 10.0  # o servidor antigo ainda demora isso
	var hunting := client.mode == PvpMatch.HUNT
	for i in client.runs.size():
		var f: Object = referee.get("fighters")[i]
		client.runs[i].apply_to_fighter(f)
		AimHelp.apply(f, true)  # o servidor decide; aqui é para o risco da bala sair igual
		f.set("rider", client.runs[i].stats.max_rider)
		f.set("machine", client.runs[i].stats.max_machine)
		f.set("fire_owned", client.runs[i].weapons.has(WeaponCatalog.FIRE))
		f.set("side", 0 if hunting else -1)
		if not bool(client.round_data.here[i]):
			f.set("down", true)
	for b in bosses:
		_aims(b)
	client.slowed.connect(_on_slowed)
	hud.set("menu_action", func() -> void: overlay.call("ask_leave"))
	for child in ui.get_children():
		if child.get_script() == JoustHud:
			child.set("end_button_enabled", false)
	bike.connect("fired", func(o: Vector3, d: Vector3, _k: float) -> void:
		var twin: bool = not _shots.is_empty() and _shots.back().kind == BikeSample.Shot.GUN and _shots.back().t == float(referee.get("clock"))
		_shoot(BikeSample.Shot.GUN_TWIN if twin else BikeSample.Shot.GUN, o, d))
	bike.connect("mg_fired", func(o: Vector3, d: Vector3, _k: float) -> void: _shoot(BikeSample.Shot.MACHINE_GUN, o, d))
	bike.connect("rocket_fired", func(o: Vector3, d: Vector3) -> void: _shoot(BikeSample.Shot.ROCKET, o, d))
	bike.connect("volley_fired", func(o: Vector3, d: Vector3, air: bool) -> void:
		if air:
			d = air_shot_direction(o)
		if d != Vector3.ZERO:
			_shoot(BikeSample.Shot.SHOTGUN_AIR if air else BikeSample.Shot.SHOTGUN, o, d))
	bike.connect("shield_thrown", func(o: Vector3, d: Vector3, _k: float) -> void: _shoot(BikeSample.Shot.SHIELD, o, d))
	bike.connect("nuke_pressed", func(p: Vector3) -> void: _shoot(BikeSample.Shot.NUKE, p, Vector3.DOWN))
	bike.connect("wave_fired", func(o: Vector3, d: Vector3) -> void: _shoot(BikeSample.Shot.WAVE, o, d))
	bike.connect("flash_thrown", func(o: Vector3, d: Vector3) -> void: _shoot(BikeSample.Shot.FLASH, o, d))
	bike.connect("bolt_fired", func(o: Vector3, d: Vector3, k: float) -> void:
		var least: float = bike.call("rules_of", WeaponCatalog.CROSSBOW).xb_min
		_shoot(BikeSample.Shot.BOLT, o, d, inverse_lerp(least, 1.0, k)))
	bike.connect("drone_sent", func(o: Vector3, d: Vector3) -> void: _shoot(BikeSample.Shot.DRONE, o, d))
	bike.set_physics_process(false)
	referee.connect("perk_fired", _on_perk_fired)
	referee.connect("pickup", _on_pickup)
	referee.connect("boss_event", _on_boss_event)
	referee.connect("eliminated", _on_eliminated)
	referee.connect("stepped", _after_step)
	client.events_received.connect(_on_events)
	client.snapshot_received.connect(_on_snapshot)
	client.sample_received.connect(_on_sample)
	client.round_ended.connect(_on_round_ended)
	overlay.set("in_fight", true)
	overlay.set("fight", self)
	var tags := NameTags.new()
	tags.session = self
	feedback.bar_range = NameTags.RANGE
	ui.add_child(tags)
	ui.move_child(tags, 0)
	spectator = Spectator.new()
	spectator.session = self
	add_child(spectator)
	if client.round_data.has("zone"):  # o servidor antigo não tem
		_add_zone(client.round_data.zone)
	setup_map()
	var warmups := get_children().filter(func(c: Node) -> bool: return c is FxWarmup)
	if warmups.is_empty():
		_say_ready.call_deferred()
	else:
		(warmups[0] as FxWarmup).finished.connect(_say_ready)


func _add_zone(data: Array) -> void:
	zone = ArenaZone.make(float(data[0]), track.length(), float(data[1]))
	var walls := ZoneWalls.new()
	walls.zone = zone
	walls.track = track
	walls.clock = func() -> float: return referee.get("clock")
	add_child(walls)
	var show := ZoneHud.new()
	show.zone = zone
	show.referee = referee
	ui.add_child(show)
	ui.move_child(show, 0)


## O aviso grande, uma vez só.
func _warn_zone() -> void:
	if zone == null or _zone_told or not zone.warned(float(referee.get("clock"))):
		return
	_zone_told = true
	overlay.call("banner", "A ZONA VAI FECHAR", "Fique dentro das cortinas roxas: fora delas a tempestade fere.")
	Sfx.play(self, &"wind", 0.0)


func map_id() -> StringName:
	var id := StringName(str(PvpClient.get_client(get_tree()).round_data.get("map", "anel")))
	return id if CampaignRun.MAPS.has(id) else &"anel"


func train_seed() -> int:
	return int(client.round_data.get("train", 0))


func _make_referee() -> Node:
	var r := NetReferee.new()
	r.client = client
	r.skills_allowed = client.skills_on()
	return r


func _say_ready() -> void:
	client.send({"m": "ready", "n": client.round_index})


func _place_bike() -> void:
	var spawn: Array = client.round_data.spawns[0]
	var sim: BikeSim = bike.get("sim")
	sim.s = float(spawn[0])
	sim.x = float(spawn[1])
	sim.direction = int(spawn[2])
	sim.face_forward()
	bike.call("sync_visuals", 0.0)


func _spawn_rivals() -> void:
	for i in range(1, client.runs.size()):
		var palette := PLAYER_PALETTES[client.slots[i] % PLAYER_PALETTES.size()]
		var other: Node3D = RemoteBike.new()
		add_child(other)
		other.call("setup_remote", track, BIKE_STATS, bike.get("sim"), rules, client.runs[i], client.round_data.spawns[i], palette)
		remotes.append(other)
		rivals.append(other)
		referee.call("add_fighter", other, palette.blue)
		if not bool(client.round_data.here[i]):
			other.set("eliminated", true)
			other.set_physics_process(false)
			other.visible = false
	for data: Dictionary in client.round_data.bots:
		_add_boss(data)


## Um chefe ou lacaio da lista do servidor (`Hunt.roster`), no começo ou no meio da luta.
func _add_boss(data: Dictionary) -> void:
	var profile := StringName(str(data.p))
	var palette: Dictionary = Campaign.BOSS_PALETTES.get(profile, Campaign.MINION_PALETTE)
	var boss: Node3D = RemoteBoss.new()
	add_child(boss)
	boss.call("setup_boss", track, BIKE_STATS, bike.get("sim"), rules, data, palette)
	boss.set("moving", referee.get("started"))
	bosses.append(boss)
	rivals.append(boss)
	var index: int = referee.call("add_fighter", boss, palette.blue)
	if profile == &"antipoda":
		var fx: Node3D = Campaign.QuakeFx.new()
		fx.set("referee", referee)
		fx.set("boss", boss)
		add_child(fx)
	referee.call("set_max_health", index, float(data.hp), float(data.hp))
	var f: Object = referee.get("fighters")[index]
	f.set("side", 1)
	f.set("is_boss", data.boss)
	f.set("fire_owned", true)
	if referee.is_inside_tree():
		move_child(boss, referee.get_index())  # antes do árbitro na árvore
		_aims(boss)
		if is_brejo():
			Headlights.attach(boss, false)


## Laser e aviso de tiro de quem atira.
func _aims(boss: Node3D) -> void:
	if [&"rainha", &"blindado"].has(boss.get("profile")) and not bullet_fx.shooters.has(boss):
		bullet_fx.shooters.append(boss)


## O clima só age na moto daqui: a do rival já vem com o que ele sentiu.
func weather_fighters() -> Array:
	return [referee.get("fighters")[0]]


func _physics_process(delta: float) -> void:
	if referee == null:
		return
	if not bool(referee.get("started")) and client.now() >= client.t0:
		referee.set("started", true)
		for other in rivals:
			other.set("moving", true)
		bike.set_physics_process(true)
		(bike.get("sim") as BikeSim).speed = 0.0
	if not bike.is_physics_processing():
		bike.call("sync_visuals", delta)
	super(delta)
	if bool(referee.get("started")) and not bool(referee.get("over")):
		_update_weather(delta)
		_warn_zone()


## Rival de verdade não usa o cérebro dos bots.
func _update_rival_fire() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		# A luta não para, mas as configurações abrem (ADR-123); a saída fica dentro delas.
		if not overlay.call("cancel_leave"):
			hud.call("open_settings")


# --- O que vai ----------------------------------------------------------------------------------

func _shoot(kind: int, origin: Vector3, dir: Vector3, power: float = 1.0) -> void:
	_shots.append({"kind": kind, "t": float(referee.get("clock")), "origin": origin, "dir": dir, "power": power})


## Depois de cada passo: junta o que aconteceu e, no ritmo do envio, manda a foto.
func _after_step() -> void:
	var sim: BikeSim = bike.get("sim")
	var sword: SwordState = bike.get("sword")
	var lance: LanceState = bike.get("lance_state")
	_events |= BikeSample.event_bits(sim.events)
	_hit_wall = _hit_wall or sim.hit_wall
	if sword.is_swinging() and not _was_swinging:
		_swings = (_swings + 1) & 255
		_swing_charge = sword.swing_charge
	_was_swinging = sword.is_swinging()
	if lance.thrust_time >= 0.0 and not _was_thrusting:
		_thrusts = (_thrusts + 1) & 255
	_was_thrusting = lance.thrust_time >= 0.0
	var clock: float = referee.get("clock")
	if clock < _next_send or bool(referee.get("over")) or bool(referee.get("fighters")[0].get("down")):
		return
	_next_send = maxf(_next_send + SEND_EVERY * minf(1.0, Engine.time_scale), clock)  # no ritmo de verdade
	client.send_sample(make_sample(clock))
	_events = 0
	_hit_wall = false
	_shots.clear()


func make_sample(clock: float) -> BikeSample:
	var p := BikeSample.new()
	var sim: BikeSim = bike.get("sim")
	var lance: LanceState = bike.get("lance_state")
	p.capture_sim(sim)
	p.hit_wall = _hit_wall
	p.t = clock
	p.weapon = (bike.get("loadout") as Loadout).active
	p.events = _events
	p.swings = _swings
	p.thrusts = _thrusts
	p.swing_charge = _swing_charge
	p.throttle = bike.get("_throttle")
	p.brake = bike.get("_brake")
	p.steer = _steer()
	p.attack = lance.attack_held or bool(bike.get("swing_held")) or bool(bike.get("guard_held")) or bool(bike.get("_xb_held"))
	p.shield = lance.shielding
	p.flame = bike.get("flame_wanted")
	p.free_aim = lance.free_aim
	p.free_dir = lance.free_dir
	p.assist_yaw = lance.assist_yaw
	p.aim_pitch = lance.aim_pitch
	p.magnet = lance.magnet
	p.aim_locked = locked > 0
	var hand: Vector3 = bike.global_transform * LanceState.HAND
	var aim: Vector3 = bike.call("_aim_point", hand)
	p.aim_dir = (aim - hand).normalized() if aim.distance_to(hand) > 0.5 else sim.forward_vector()
	p.shots = _shots.duplicate()
	return p


func _steer() -> float:
	return bike.get("stick_x")


# --- O que chega --------------------------------------------------------------------------------

func _on_sample(data: Dictionary) -> void:
	var fighters: Array = referee.get("fighters")
	var i := int(data.index)
	if i <= 0 or i >= fighters.size():
		return
	var node: Node3D = fighters[i].get("node")
	if data.has("aim"):
		if node.has_method("receive_boss"):
			var target: Object = fighters[mini(int(data.target), fighters.size() - 1)]
			node.call("receive_boss", data, client.clock(), target.get("sim"), target.get("down"))
	elif node.has_method("receive"):
		node.call("receive", data.sample, client.clock())


func _on_snapshot(snap: Dictionary) -> void:
	if bool(referee.get("started")):
		referee.call("apply_snapshot", snap)


func _on_events(list: Array) -> void:
	referee.call("apply_events", list)


func _on_round_ended(winner: int) -> void:
	referee.call("finish", winner == 0)
	(controller as Node).call("release_mouse")


func _exit_tree() -> void:
	if overlay != null and is_instance_valid(overlay) and overlay.get("fight") == self:
		overlay.set("fight", null)


func _on_slowed(who: int) -> void:
	overlay.call("flash_note", "PARADA DE TEMPO" if who == 0 else "PARADA DE TEMPO DE %s" % client.nicks[who])


func _on_eliminated(index: int) -> void:
	if index < client.nicks.size() and client.nicks.size() > 2 or client.mode == PvpMatch.HUNT and index < client.nicks.size():
		overlay.call("note_fall", index)


func _on_boss_event(e: Array) -> void:
	match str(e[0]):
		"spawn":
			_add_boss(e[1])
		"guard":
			overlay.call("banner", "GUARDA ABERTA!", "Ataquem o Aríete agora: dano ×2,5")
		"hazard":
			_hazard_fx(int(e[1])).add(int(e[2]), StringName(str(e[3])), PvpWire.vector(e[4]), float(e[5]), float(e[6]))
		"hazard_gone":
			_hazard_fx(int(e[1])).remove(int(e[2]))
		"cue":
			var model: Object = referee.get("fighters")[int(e[1])].get("node").get("model")
			model.call("open_bay" if str(e[2]) == "bay" else "light_turbine", float(e[3]))
		"robot":
			var fighters: Array = referee.get("fighters")
			var prey := int(e[2])
			fighters[int(e[1])].get("node").call("cue", StringName(str(e[3])), fighters[prey].get("sim") if prey >= 0 else null, PvpWire.vector(e[4]), float(e[5]))
			var tip: Array = {"wind": Campaign.ROBOT_TIPS[RobotBoss.Act.WIND], "pull": Campaign.ROBOT_TIPS[RobotBoss.Act.PULL] if prey == 0 else [],
					"daze": Campaign.ROBOT_TIPS[RobotBoss.Act.DAZED]}.get(str(e[3]), [])
			if not tip.is_empty() and not _robot_told.has(str(e[3])):
				_robot_told[str(e[3])] = true
				overlay.call("banner", tip[0], tip[1])
		"part":
			var text: Array = [["LIMPA-TRILHO QUEBRADO!", "A couraça dele acabou."], ["O NÚCLEO APARECEU!", "Todo golpe dói mais agora."],
					["A TORRE VOOU!", "Sem metralhadora, ele despeja mísseis."]][clampi(int(e[2]) - 1, 0, 2)]
			overlay.call("banner", text[0], text[1])
		"phase":
			var node: Node3D = referee.get("fighters")[int(e[1])].get("node")
			node.call("second_phase")
			var text: Array = {"ariete": ["AS PLACAS CAÍRAM!", "Ele chamou um bando."], "rainha": ["A RAINHA PEGOU FOGO!", "Cuidado com o rastro atrás dela."],
					"sahur": ["TUNG TUNG TUNG!", "São dois agora, e o bastão explode."], "blindado": ["SOBRECARGA!", "Mais rápido e em chamas."],
					"antipoda": ["ELE JOGOU A MOTO!", "A grade abriu: o núcleo está exposto."]}.get(str(e[2]), ["", ""])
			overlay.call("banner", text[0], text[1])
			if str(e[2]) == "sahur":
				Sfx.play(self, &"tung", 2.0)


## Cada chefe tem o seu desenhista: os números dos avisos são dele.
func _hazard_fx(index: int) -> HazardFx:
	if not _hazards.has(index):
		var fx := HazardFx.new()
		fx.track = track
		add_child(fx)
		_hazards[index] = fx
	return _hazards[index]


func _on_perk_fired(id: StringName, point: Vector3) -> void:
	overlay.call("banner", str(UpgradeCatalog.find(id).get("name", "")) + "!")
	if id == &"colapso":
		_collapse_fx(point)
		return
	Sfx.play_at(self, &"tung" if id == &"tungtung" else &"crit", point, -2.0, 1.0)


## Esfera e caixas: o servidor diz onde nascem e quem pegou.
func _on_pickup(e: Array) -> void:
	match str(e[0]):
		"orb":
			if orb != null:
				orb.queue_free()
			orb = BoostOrb.new()
			add_child(orb)
			orb.global_position = track.to_world(float(e[1]), float(e[2])) + track.surface_normal(float(e[1]), float(e[2])) * ORB_UP
			NukeFx.stand(orb, track, float(e[1]))
		"orb_taken":
			if orb != null:
				Sfx.play_at(self, &"pickup", orb.global_position, -4.0)
				ImpactFx.light_flash(self, orb.global_position, Color(1.0, 0.75, 0.3), 6.0, 10.0, 0.25)
				orb.queue_free()
				orb = null
		"crate":
			if _crate_maker == null:
				_crate_maker = AmmoCrates.new()
				add_child(_crate_maker)
			var crate: Node3D = _crate_maker.call("_make_crate", run.weapons.has(WeaponCatalog.MACHINE_GUN))
			_crate_maker.add_child(crate)
			crate.global_position = PvpWire.vector(e[2])
			NukeFx.stand(crate, track, track.project(crate.global_position).x)
			_crate_maker.get("crates").append(crate)
			_crate_nodes[int(e[1])] = crate
		"crate_taken":
			var crate: Node3D = _crate_nodes.get(int(e[2]))
			if crate != null:
				Sfx.play_at(self, &"crate", crate.global_position, -2.0)
				ImpactFx.light_flash(self, crate.global_position, AmmoCrates.BEAM, 5.0, 8.0, 0.2)
				ImpactFx.burst(self, crate.global_position, AmmoCrates.BEAM, 18, 4.0)
				_crate_maker.get("crates").erase(crate)
				_crate_nodes.erase(int(e[2]))
				crate.queue_free()
			if int(e[1]) == 0:
				if run.weapons.has(WeaponCatalog.BAZOOKA):
					(bike.get("bazooka") as BazookaState).add_rocket(bike.call("rules_of", WeaponCatalog.BAZOOKA))
				if run.weapons.has(WeaponCatalog.MACHINE_GUN):
					(bike.get("machine_gun") as MachineGunState).add_mags(bike.call("rules_of", WeaponCatalog.MACHINE_GUN))
				if run.weapons.has(WeaponCatalog.NUKE):
					(bike.get("nuke") as NukeState).add_bomb(bike.call("rules_of", WeaponCatalog.NUKE))
				if run.weapons.has(WeaponCatalog.DRONE):
					(bike.get("drone") as DroneState).add(bike.call("rules_of", WeaponCatalog.DRONE))
