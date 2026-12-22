extends "res://src/core/map_session.gd"
## Um round do duelo online (ADR-76, ADR-77). A mesma justa de sempre com três trocas: o árbitro é
## o espelho do servidor (NetReferee), o rival é outra pessoa (RemoteBike) e a esfera e as caixas
## de munição vêm da rede. A moto daqui é simulada aqui, sem atraso, e mandada 60 vezes por segundo.

const NetReferee := preload("res://src/net/net_referee.gd")
const RemoteBike := preload("res://src/vehicle/remote_bike.gd")
const SEND_EVERY := 1.0 / 60.0
const ORB_UP := 1.3

var client: PvpClient
var run: PvpRun
var remote: Node3D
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


func _ready() -> void:
	client = PvpClient.get_client(get_tree())
	run = client.run
	overlay = client.overlay
	rules = PvpRun.base_rules()
	player_weapons = run.weapons.duplicate()
	bike_stats_override = run.bike_stats(BIKE_STATS)
	arena_fire_rival = -1
	orb_enabled = false
	local_pickups = false
	mobile_assisted = true  # sem ajuda de dano: no duelo os dois jogam com os mesmos números
	super()
	_place_bike()
	bike.set("perks", run.perks())
	if MobileMode.active():
		# No toque só a mira ajuda (ADR-77); quem decide o acerto é o servidor, igual para os dois.
		rules.lance_assist *= MobileAssist.LANCE_ASSIST
		rules.player_gun_spread *= MobileAssist.GUN_SPREAD
	bike.call("build_weapon_rules", run.weapon_mods)
	bike.call("refill_ammo")
	var runs: Array[PvpRun] = [run, client.rival_run]
	for i in 2:
		var f: Object = referee.get("fighters")[i]
		runs[i].apply_to_fighter(f)
		f.set("rider", runs[i].stats.max_rider)
		f.set("machine", runs[i].stats.max_machine)
		f.set("fire_owned", runs[i].weapons.has(WeaponCatalog.FIRE))
	controller.get("touch_controls").set("slow_available", false)
	hints.slow_available = false
	hud.set("menu_action", func() -> void: overlay.call("ask_leave"))
	for child in ui.get_children():
		if child.get_script() == JoustHud:
			child.set("end_button_enabled", false)
	bike.connect("fired", func(o: Vector3, d: Vector3, _k: float) -> void:
		var twin: bool = not _shots.is_empty() and _shots.back().kind == BikeSample.Shot.GUN and _shots.back().t == float(referee.get("clock"))
		_shoot(BikeSample.Shot.GUN_TWIN if twin else BikeSample.Shot.GUN, o, d))
	bike.connect("mg_fired", func(o: Vector3, d: Vector3, _k: float) -> void: _shoot(BikeSample.Shot.MACHINE_GUN, o, d))
	bike.connect("rocket_fired", func(o: Vector3, d: Vector3) -> void: _shoot(BikeSample.Shot.ROCKET, o, d))
	bike.connect("wave_fired", func(o: Vector3, d: Vector3) -> void: _shoot(BikeSample.Shot.WAVE, o, d))
	bike.set_physics_process(false)
	referee.connect("perk_fired", _on_perk_fired)
	referee.connect("pickup", _on_pickup)
	referee.connect("sudden_death", func() -> void:
		overlay.call("banner", "MORTE SÚBITA", "A arena machuca os dois até alguém cair.")
		Sfx.play(self, &"wind", 0.0))
	referee.connect("stepped", _after_step)
	client.events_received.connect(_on_events)
	client.snapshot_received.connect(_on_snapshot)
	client.sample_received.connect(_on_sample)
	client.round_ended.connect(_on_round_ended)
	overlay.set("in_fight", true)
	setup_map()
	var warmups := get_children().filter(func(c: Node) -> bool: return c is FxWarmup)
	if warmups.is_empty():
		_say_ready.call_deferred()
	else:
		(warmups[0] as FxWarmup).finished.connect(_say_ready)


func map_id() -> StringName:
	var id := StringName(str(PvpClient.get_client(get_tree()).round_data.get("map", "anel")))
	return id if CampaignRun.MAPS.has(id) else &"anel"


func _make_referee() -> Node:
	var r := NetReferee.new()
	r.client = client
	return r


func _say_ready() -> void:
	client.send({"m": "ready", "n": client.round_index})


func _place_bike() -> void:
	var spawn: Array = client.round_data.spawn
	var sim: BikeSim = bike.get("sim")
	sim.s = float(spawn[0])
	sim.x = float(spawn[1])
	sim.direction = int(spawn[2])
	bike.call("sync_visuals", 0.0)


func _spawn_rivals() -> void:
	remote = RemoteBike.new()
	add_child(remote)
	remote.call("setup_remote", track, BIKE_STATS, bike.get("sim"), rules, client.rival_run, client.round_data.rival_spawn, RivalModel.PALETTES[0])
	rivals.append(remote)
	referee.call("add_fighter", remote, RivalModel.PALETTES[0].blue)


## O clima só age na moto daqui: a do rival já vem com o que ele sentiu.
func weather_fighters() -> Array:
	return [referee.get("fighters")[0]]


func _physics_process(delta: float) -> void:
	if referee == null:
		return
	if not bool(referee.get("started")) and client.now() >= client.t0:
		referee.set("started", true)
		remote.set("moving", true)
		bike.set_physics_process(true)
		(bike.get("sim") as BikeSim).speed = 0.0
	if not bike.is_physics_processing():
		bike.call("sync_visuals", delta)
	super(delta)
	if bool(referee.get("started")) and not bool(referee.get("over")):
		_update_weather(delta)


## Rival de verdade não usa o cérebro dos bots.
func _update_rival_fire() -> void:
	pass


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		overlay.call("ask_leave")


# --- O que vai ----------------------------------------------------------------------------------

func _shoot(kind: int, origin: Vector3, dir: Vector3) -> void:
	_shots.append({"kind": kind, "t": float(referee.get("clock")), "origin": origin, "dir": dir})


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
	_next_send = maxf(_next_send + SEND_EVERY, clock)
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
	p.attack = lance.attack_held
	p.shield = lance.shielding
	p.flame = bike.get("flame_wanted")
	p.free_aim = lance.free_aim
	p.free_dir = lance.free_dir
	p.assist_yaw = lance.assist_yaw
	p.aim_pitch = lance.aim_pitch
	p.magnet = lance.magnet
	var hand: Vector3 = bike.global_transform * LanceState.HAND
	var aim: Vector3 = bike.call("_aim_point", hand)
	p.aim_dir = (aim - hand).normalized() if aim.distance_to(hand) > 0.5 else sim.forward_vector()
	p.shots = _shots.duplicate()
	return p


func _steer() -> float:
	return clampf((bike.get("sim") as BikeSim).steering, -1.0, 1.0)


# --- O que chega --------------------------------------------------------------------------------

func _on_sample(p: BikeSample) -> void:
	if is_instance_valid(remote):
		remote.call("receive", p, client.now() - client.t0)


func _on_snapshot(snap: Dictionary) -> void:
	if bool(referee.get("started")):
		referee.call("apply_snapshot", snap)


func _on_events(list: Array) -> void:
	referee.call("apply_events", list)


func _on_round_ended(winner: int) -> void:
	referee.call("finish", winner == 0)
	(controller as Node).call("release_mouse")


func _on_perk_fired(id: StringName, point: Vector3) -> void:
	overlay.call("banner", str(UpgradeCatalog.find(id).get("name", "")) + "!")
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
			var crate: Node3D = _crate_maker.call("_make_crate", not run.weapons.has(WeaponCatalog.BAZOOKA))
			_crate_maker.add_child(crate)
			crate.global_position = PvpWire.vector(e[2])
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
