extends Node3D
## Rival na pista (M2): mesma simulação do jogador (ADR-12: um modelo de moto para todos),
## controlada pelo RivalBrain, com o modelo 3D da Aoi e a mesma lança física (ADR-27).

const RivalModel := preload("res://src/characters/rival_model.gd")
const SwordModel := preload("res://src/weapons/sword_model.gd")

## Tiro da pistola (ADR-46): a sessão repassa ao árbitro. Mundo.
signal fired(origin: Vector3, direction: Vector3)
## O chão estourou na machadada (o Antípoda, ADR-115): (s, x) na pista e até onde a onda vai, em m.
signal quaked(s: float, x: float, reach: float)
signal impacted(effect: EncounterResolver.Effect, from: Vector3)

const BotStub := preload("res://src/vehicle/bot_stub.gd")

## No servidor online (ADR-78): sem desenho nem som; quem dá os passos é a sala.
var server_side := false

var bullet_damage := 0.75  ## a pistola de quem joga subiu e a couraça segura menos; a dos rivais fere quase como antes (ADR-124)
var sim: BikeSim
var floats := true  ## a moto sem rodas (ADR-182); o Blindado e o Antípoda seguem no chão
var brain: RivalBrain
var rules: JoustRules
var model: Node3D
var model_style: StringName = &""  ## visual de chefe (ADR-69), lido pelo modelo
var lance_state := LanceState.new()
var intent := BikeIntent.new()
## Mira do pistoleiro para o laser (BulletFx): 0 a 1 até o tiro, e de onde para onde (mundo).
var gun_aim := 0.0
var gun_aim_from := Vector3.ZERO
var gun_aim_to := Vector3.ZERO
## ADR-53: a mira travou (últimos instantes antes do tiro) e o quanto ela erra o peito do alvo,
## de lado, em metros (+ = direita do alvo). Lidos pelo aviso de tiro na tela.
var gun_locked := false
var gun_miss := 0.0
var _aim_x := NAN  ## lateral (x da pista) do alvo que a mira está seguindo, com atraso
var _rng := RandomNumberGenerator.new()
var eliminated := false
var flame_wanted := false  ## rastro de fogo (ADR-51): o cérebro decide, o árbitro solta
var flame_on := false  ## o árbitro diz se o fogo está saindo (ADR-54: lança-chamas na mão)
## Boost (ADR-49): o árbitro liga e desliga; esconde as armas e acende a aura dourada.
var boosting := false:
	set(value):
		boosting = value
		if brain != null:
			brain.boosting = value
		_set_boost_look(value)
var blind := false  ## cego pelo clarão (ADR-142): segue reto, sem atacar nem aparar
var _boost_aura: Node3D
var spectral := false  ## o Fantasma é dele: pisca
## Espada de neon (ADR-63): só o espadachim tem. `sword_chance`: chance de cortar em cada passada.
var sword: SwordState = null
var sword_chance := 0.0
var gun_kind := WeaponCatalog.GUN  ## pistola ou escopeta (ADR-170)
var bat := false  ## no lugar da lâmina, um bastão (Sahur, palhaços)
var _sword: Node3D
var _sword_roll := false  ## já sorteou se corta nesta passada
var _sword_go := false
## Escolhe o alvo a cada tick: Callable() → [BikeSim, LanceState] ou [] (árbitro).
var target_chooser: Callable
var _down_time := 0.0
var _spin := 0.0  ## rad: rodopio da moto caída em volta da vertical (ADR-35)
var _spin_rate := 0.0
var _tilt := 0.0  ## rad: moto deitando de lado
var _rider_thrown := false
const SLIDE_DECEL := 7.0  ## m/s²: moto deitada arrastando no chão
const HIDE_AFTER := 9.0
const SHOTGUN_REACH := Vector2(9.0, 34.0)  ## m: mais perto que isso, bastão


## A arma na mão: decide a couraça (ADR-109).
func held_weapon() -> StringName:
	if brain != null and brain.gun != null and brain.gun.drawn:
		return gun_kind
	return WeaponCatalog.SWORD if sword != null else WeaponCatalog.LANCE


## `palette`: cores da equipe (RivalModel.PALETTES). `seed_value` varia o estilo de cada bot.
func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	rules = p_rules
	sim = BikeSim.new(stats, track)
	sim.s = start_s
	sim.x = start_x
	sim.direction = direction
	if floats:
		sim.float_on()
	brain = RivalBrain.new(sim, target, rules, seed_value)
	brain.lance = lance_state
	model = BotStub.new() if server_side else _make_model()
	if not palette.is_empty():
		model.set("palette", palette)
	model.set("sim", sim)
	add_child(model)
	_apply_transform()


func _make_model() -> Node3D:
	var m: Node3D = RivalModel.new()
	m.set("style", model_style)
	return m


func team_color() -> Color:
	return model.get("palette").get("blue", Color.BLUE)


func stance() -> int:
	if eliminated:
		return EncounterResolver.Stance.NONE
	if lance_state.shielding:
		return EncounterResolver.Stance.SHIELD
	return EncounterResolver.Stance.ATTACK if lance_state.is_lowered() else EncounterResolver.Stance.NONE


func _physics_process(delta: float) -> void:
	if sim == null:
		return
	if not eliminated and target_chooser.is_valid():
		var pick: Array = target_chooser.call()
		if pick.size() == 2:
			brain.set_target(pick[0], pick[1])
	if eliminated:
		sim.respawn = false  # moto sem piloto que cair do mapa não volta (ADR-62)
		if sim.mode == BikeSim.Mode.FALLEN and sim.fall_time > 1.0:
			visible = false
		# Caído (ADR-35): a moto deita e arrasta; devagar ela rodopia. Some depois de um tempo.
		_down_time += delta
		if _down_time > HIDE_AFTER:
			visible = false
		intent.throttle = 0.0
		intent.brake = 0.0
		intent.steer = 0.0
		flame_wanted = false
		sim.speed = move_toward(sim.speed, 0.0, SLIDE_DECEL * delta)
		_spin += _spin_rate * delta
		_spin_rate *= exp(-0.9 * delta)
		_tilt = move_toward(_tilt, 1.35, delta * 4.0)
		lance_state.step(false, false, delta, rules)
	else:
		intent = brain.think(delta)
		if blind:
			brain.grope()
			intent.steer = 0.0
			intent.brake = 0.0
		else:
			brain.update_gun(delta)
			brain.update_fire(delta)
		flame_wanted = brain.flame_now
		_update_gun(delta)
		model.call("show_torch", false, false)  # o fogo sai do escapamento, não da mão (ADR-72)
		_update_sword(delta)
		lance_state.step(brain.lance_down and sword == null, brain.shield_up, delta, rules)
	var aim: Variant = null
	if brain.head_on() and RivalBrain.ahead_of(sim, brain.target) > 0.0:
		aim = sim.passes_left(brain.target)
	lance_state.aim_assist(aim, rules, delta)
	if lance_state.lowered > 0.02 or lance_state.shielding or gun_aim > 0.0 or brain.fire_now or sword != null and sword.is_swinging():
		sim.square_up()
	sim.step(intent, delta)
	_apply_transform()
	if server_side:
		return
	model.call("show_lance", lance_state, rules, sim.speed / sim.stats.max_speed)
	var lance_pivot: Variant = model.get("lance_pivot")  # some junto com o corpo de quem já caiu
	if (boosting or sword != null) and is_instance_valid(lance_pivot):
		(lance_pivot as Node3D).visible = false
	if brain.target != null and model.has_method("look_toward"):
		model.call("look_toward", brain.target.world_position() + brain.target.world_up() * 1.3)
	if _sword != null:
		_sword.visible = not eliminated and not boosting and not (brain.gun != null and brain.gun.drawn)
		var b := sword.blade(rules)
		_sword.call("pose", b[0], b[1])
		if _sword.visible and model.has_method("hold"):
			model.call("hold", _sword.transform, 1.0, SwordState.elbow(rules))
		_sword.set("charge", sword.swing_charge if sword.is_swinging() else sword.charge)
		_sword.set("swinging", sword.phase in [SwordState.Phase.WINDUP, SwordState.Phase.ACTIVE])
		_sword.set("scraping", sword.scraping and _sword.visible)
	# Queda do mapa (ADR-62): some no abismo e volta piscando enquanto está imune.
	(model as Node3D).visible = not (sim.mode == BikeSim.Mode.FALLEN and sim.fall_time > 0.6) \
			and not (sim.ghost > 0.0 and fmod(sim.ghost, 0.16) < 0.06)


## Dá ao rival uma pistola (ADR-46).
func arm_gun(spread: float, lead: float = 0.7, telegraph_scale: float = 1.0) -> void:
	brain.gun = GunState.new(rules)
	brain.gun.owned = true
	brain.gun_spread = spread
	brain.gun_lead = lead
	brain.gun_telegraph_scale = telegraph_scale
	if gun_kind == WeaponCatalog.SHOTGUN:
		brain.gun_reach = SHOTGUN_REACH
		brain.gun_rest = 0.8
		if not server_side:
			model.call("carry_shotgun")


## Dá a espada de neon ao rival (ADR-63): a lança fica no coldre e a lâmina raspa à esquerda.
func arm_sword(chance: float) -> void:
	sword = SwordState.new()
	sword_chance = chance
	lance_state.holstered = true
	if server_side:
		return
	# O Tung Tung Tung Sahur usa o bastão dele, com a mesma mecânica (ADR-71).
	_sword = (load("res://src/weapons/bat_model.gd").new() if bat or model_style == &"sahur" else SwordModel.new()) as Node3D
	_sword.set("length", rules.sword_length)
	if not (bat or model_style == &"sahur"):
		var pal: Dictionary = model.get("palette")
		_sword.set("glow_color", pal.get("blue", Color(0.25, 1.0, 0.95)).lerp(Color(0.3, 1.0, 0.95), 0.4))
	add_child(_sword)


## O espadachim corta quando o alvo vai estar na faixa da esquerda no fim do preparo.
func _update_sword(delta: float) -> void:
	if sword == null:
		return
	lance_state.holstered = true
	var grounded := sim.mode == BikeSim.Mode.TRACK or sim.mode == BikeSim.Mode.FIELD
	sword.step(delta, rules, not boosting, grounded, sim.speed)
	var t: BikeSim = brain.target
	if t == null or blind:
		return
	var inv := sim.pose().affine_inverse()
	var local := inv * t.world_position()
	if local.length() > 40.0 or sim.hover and brain.pilot.act == FloatPilot.Act.ORBIT:
		_sword_roll = false  # passada nova
		return
	if not _sword_roll:
		_sword_roll = true
		_sword_go = _rng.randf() < sword_chance
	if not _sword_go or not sword.can_swing() or brain.gun != null and brain.gun.drawn:
		return
	var rel_v := inv.basis * (t.forward_vector() * t.speed * t.pace - sim.forward_vector() * sim.speed * sim.pace)
	var ahead := local + rel_v * (rules.sword_windup + rules.sword_active * 0.25)
	if SwordState.in_reach(ahead, rules, -0.2) and sword.swing():
		_sword_go = false
		if is_inside_tree() and not server_side:
			Sfx.play_at(get_parent(), &"slash", global_position + Vector3.UP * 1.5, -4.0, 0.9)


func _update_gun(delta: float) -> void:
	var drawn := brain.gun != null and brain.gun.drawn and not eliminated
	lance_state.holstered = drawn or sword != null
	gun_aim = brain.gun_aim_ratio() if drawn else 0.0
	if not drawn or (gun_aim <= 0.0 and not brain.fire_now):  # no tick do tiro a mira ainda vale
		_aim_x = NAN
		gun_locked = false
	if not drawn or brain.target == null:
		model.call("show_gun", false, Vector3.FORWARD)
		return
	var xf := global_transform if is_inside_tree() else transform  # fora da árvore só nos testes
	var muzzle: Vector3 = xf * (LanceState.HAND + Vector3(0.0, 0.05, -0.3))
	var chest := brain.target.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)
	var flight := muzzle.distance_to(chest) / rules.bullet_speed
	var lead := chest + brain.target.forward_vector() * brain.target.speed * brain.target.pace * flight * brain.gun_lead
	lead = _track_aim(lead, delta)
	gun_aim_from = muzzle
	gun_aim_to = lead
	model.call("show_gun", true, sim.pose().basis.inverse() * (lead - muzzle).normalized())
	if brain.fire_now:
		var spread := deg_to_rad(brain.gun_spread)
		var dir := (lead - muzzle).normalized()
		dir = dir.rotated(Vector3.UP, _rng.randf_range(-spread, spread)).rotated(xf.basis.x, _rng.randf_range(-spread, spread))
		model.call("gun_kick")
		if is_inside_tree() and not server_side:
			Sfx.play_at(get_parent(), &"shotgun" if gun_kind == WeaponCatalog.SHOTGUN else &"shot", muzzle, -6.0, 0.9)
			ImpactFx.light_flash(get_parent(), muzzle, Color(1.0, 0.8, 0.4), 3.0, 6.0, 0.06)
		fired.emit(muzzle, dir.normalized())


## ADR-53: a mira segue a lateral do alvo com atraso (`gun_track_lag`) e trava nos últimos
## `gun_lock_time` s. Na frente/atrás ela continua exata (a bala é rápida); só o lado atrasa.
## Fora da pista (no platô, no ar) não há lateral de pista: a mira só trava.
func _track_aim(lead: Vector3, delta: float) -> Vector3:
	var t: BikeSim = brain.target
	gun_locked = brain.fire_now or brain.gun_time_left() <= rules.gun_lock_time
	if t.is_off_track() or t.track == null:
		_aim_x = NAN
		gun_miss = 0.0
		return lead
	# Quem segue reto de lado é adiantado (ADR-182): escapa quem muda de rumo ou esquiva com a mira já travada.
	var goes := t.x + t.course().y * (rules.gun_track_lag + rules.gun_lock_time) * brain.gun_lead
	if is_nan(_aim_x):
		_aim_x = t.x
	elif not gun_locked:
		_aim_x = lerpf(_aim_x, goes, 1.0 - exp(-delta / maxf(rules.gun_track_lag, 0.001)))
	var outward := t.track.outward(t.s)
	var shifted := lead + outward * (_aim_x - t.x)
	var right := t.pose().basis.x
	gun_miss = right.dot(outward) * (_aim_x - t.x)
	return shifted


## Piloto arrancado (ADR-35): o corpo voa com `push` (m/s no mundo) e a moto começa a rodopiar,
## mais rápido quanto mais devagar ela vinha.
func throw_rider(push: Vector3) -> void:
	if _rider_thrown:
		return
	_rider_thrown = true
	eliminated = true
	sim.hover = false  # sem piloto, só arrasta
	sim.nose = 0.0
	var slow := 1.0 - clampf(sim.speed / 30.0, 0.0, 1.0)
	var side := 1.0 if (get_instance_id() % 2) == 0 else -1.0
	_spin_rate = side * lerpf(1.2, 7.5, slow)
	if is_inside_tree() and not server_side:
		Sfx.play_at(get_parent(), &"crash", global_position, 0.0)
	var body: Node3D = model.call("detach_rider")
	if body == null or get_parent() == null:
		return
	var right := global_transform.basis.x
	var backflip := right * (4.0 + 3.0 * clampf(push.length() / 15.0, 0.0, 1.0)) + Vector3.UP * side * 1.5
	RiderTumble.throw(body, get_parent(), sim.tumble_track(), push, backflip)


func on_impact(effect: EncounterResolver.Effect, from: Vector3 = Vector3.ZERO) -> void:
	impacted.emit(effect, from)
	# Lado do golpe no espaço da moto (+x = direita do piloto).
	var side := 0.0
	if from != Vector3.ZERO and is_inside_tree():
		side = signf((global_transform.affine_inverse() * from).x)
	model.call("knock", maxf(effect.knockback, 0.2 if effect.rider_damage + effect.bike_damage > 0.0 else 0.0), side)
	if effect.outcome == EncounterResolver.Outcome.PARRIED or effect.outcome == EncounterResolver.Outcome.PERFECT_PARRY:
		model.call("flash", Color(0.35, 0.95, 1.0), 0.8)
	elif effect.rider_damage > 0.0:
		model.call("flash", Color(1.0, 0.15, 0.1), 1.0)
	elif effect.bike_damage > 0.0:
		model.call("flash", Color(1.0, 0.95, 0.85), 0.8)


func set_health(rider_ratio: float, bike_ratio: float) -> void:
	model.call("set_damage", 1.0 - rider_ratio, 1.0 - bike_ratio)
	if eliminated and not _rider_thrown:
		throw_rider(sim.forward_vector() * sim.speed * 0.6 + sim.world_up() * 2.0)


## Pós-combustor (ADR-72): o fogo fica na pista atrás da roda de trás.
func flame_ground() -> Vector3:
	return sim.world_position() - sim.hull_vector() * 1.9 + sim.surface_up() * 0.05


func flame_origin() -> Vector3:
	return sim.world_position() - sim.hull_vector() * 1.15 + sim.surface_up() * 0.55


func _apply_transform() -> void:
	global_transform = sim.hull_pose() * Transform3D(Basis(Vector3.UP, _spin) * Basis(Vector3.FORWARD, _tilt), Vector3.ZERO)


func _set_boost_look(on: bool) -> void:
	if server_side:
		return
	if on and _boost_aura == null:
		_boost_aura = preload("res://src/fx/shield_aura.gd").new()
		_boost_aura.set("tint", Color(1.0, 0.7, 0.2))
		_boost_aura.set("shell_alpha", 0.12)
		_boost_aura.scale = Vector3(1.15, 1.1, 1.25)
		add_child(_boost_aura)
	if _boost_aura != null:
		_boost_aura.call("set_active", on)
	if model != null and not on and is_instance_valid(model.get("lance_pivot")):
		(model.get("lance_pivot") as Node3D).visible = sword == null
