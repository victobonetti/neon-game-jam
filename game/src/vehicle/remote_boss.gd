extends "res://src/vehicle/remote_bike.gd"
## Chefe ou lacaio da Caçada visto daqui (ADR-78): quem pensa é o servidor; chegam 30 fotos por
## segundo, como as de um jogador, mais a mira dele (laser e aviso de tiro).

const TruckModel := preload("res://src/vehicle/truck_model.gd")
const RobotModel := preload("res://src/characters/robot_model.gd")
const TruckBoss := preload("res://src/vehicle/truck_boss.gd")

## Lidos pelo árbitro, como no Blindado do roguelike.
var hit_scale := Vector3.ONE
var body_reach := 0.0
var crusher := false
var hull := Vector2.ZERO
var prey: BikeSim = null  ## quem o Antípoda está puxando
var pulling := false
var _rig: RobotRig
var _slip := 0.0  ## o corpo atravessado que veio na última foto
var profile: StringName
var title := ""
var is_boss := false


## `data`: um item da lista que o servidor manda (`Hunt.roster`).
func setup_boss(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, data: Dictionary, palette: Dictionary) -> void:
	profile = StringName(str(data.p))
	is_boss = bool(data.boss)
	title = CampaignRun.BOSSES[profile].name if CampaignRun.BOSSES.has(profile) else ""
	model_style = profile
	var arms := PvpRun.new()
	if profile == &"sahur":
		arms.weapons.append(WeaponCatalog.BAT)
	if profile == &"blindado":
		hit_scale = TruckBoss.HIT_SCALE
		body_reach = 0.9
		hull = TruckBoss.HULL
		crusher = true
		floats = false
		stats = TruckBoss.truck_stats(stats)
	elif profile == &"antipoda":
		hit_scale = RobotBoss.STANDING
		body_reach = 0.7
		stats = RobotBoss.heavy_stats(stats)
		arms.weapons.append(WeaponCatalog.AXE)
	setup_remote(track, stats, target, p_rules, arms, data.at, palette)
	if profile == &"antipoda":
		_rules[WeaponCatalog.AXE] = RobotBoss.axe_rules(p_rules)
		_rig = RobotRig.new(self, sim, model, rules_of(WeaponCatalog.AXE).sword_length)
	if profile == &"blindado":
		var fx := TruckBoss.TruckFx.new()
		fx.sim = sim
		add_child(fx)
		fx.slammed.connect(func(side: float, power: float) -> void: model.call("thump", side, power))


func _make_model() -> Node3D:
	if profile == &"antipoda":
		return RobotModel.new()
	return TruckModel.new() if profile == &"blindado" else super()


## Aviso de um truque do Antípoda. `victim`: quem ele puxa.
func cue(what: StringName, victim: BikeSim, point: Vector3, seconds: float) -> void:
	if eliminated:
		return
	prey = victim if what == &"pull" else null
	_rig.cue(what, point, seconds)


func _step_arms(delta: float) -> void:
	super(delta)
	if _rig == null:
		return
	for blade: Node3D in _held.swords.values():
		blade.visible = false
	lance_state.holstered = true
	_rig.tick(delta)
	pulling = prey != null and _rig.pulling()
	if pulling and prey == brain.target:  # cada um puxa a própria moto: é daqui que ela é conduzida
		RobotBoss.tug(sim, prey, delta)
	_rig.show(delta, sword, rules_of(WeaponCatalog.AXE))


func receive_boss(data: Dictionary, clock: float, target: BikeSim, target_down: bool) -> void:
	var turned := (data.sample as BikeSample).direction != sim.direction
	receive(data.sample, clock)
	gun_aim = 0.0 if target_down else float(data.aim)
	gun_locked = data.locked
	gun_miss = data.miss
	brain.target = target
	if profile == &"blindado":
		_slip = (data.sample as BikeSample).yaw
		if turned:
			sim.slip = _slip  # meia-volta: o rumo pulou, o corpo não


func _physics_process(delta: float) -> void:
	if profile == &"blindado":
		sim.slip = lerp_angle(sim.slip, _slip, 1.0 - exp(-18.0 * delta))
	super(delta)
	if eliminated:
		gun_aim = 0.0
		pulling = false
		if _rig != null:
			_rig.hide()
		return
	if profile == &"blindado":
		lance_state.holstered = true
	if gun_aim > 0.0 and brain.target != null:
		var chest := brain.target.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)
		gun_aim_from = model.call("muzzle_world") if profile == &"blindado" else global_transform * (LanceState.HAND + Vector3(0.0, 0.05, -0.3))
		var flight := gun_aim_from.distance_to(chest) / rules.bullet_speed
		gun_aim_to = chest + brain.target.forward_vector() * brain.target.speed * brain.target.pace * flight * 0.8 + brain.target.pose().basis.x * gun_miss
	if profile == &"blindado" and brain.target != null:
		model.call("aim_turret", global_transform.basis.inverse() * (brain.target.world_position() - global_position))


func second_phase() -> void:
	if model.has_method("set_phase"):
		model.call("set_phase", 2)
	if profile == &"blindado":
		model.call("set_overdrive", true)
	elif profile == &"antipoda":
		hit_scale = RobotBoss.SKATING
		RobotBoss.quicken(rules_of(WeaponCatalog.AXE))


func throw_rider(push: Vector3) -> void:
	super(push)
	if profile == &"blindado":
		_spin_rate *= 0.25
		model.call("wreck")
