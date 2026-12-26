class_name AvessoBoss
extends "res://src/vehicle/rival_bike.gd"
## O AVESSO (ADR-168): o chefe final, o seu reflexo. A sua moto em preto espelhado, mais rápida, com um rastro de
## luz vermelha. Não dá meia-volta: MERGULHA no asfalto e emerge noutro ponto da fita, onde um rasgo de luz avisa.
## - INVESTIDA de frente com a lâmina; COMBO de três cortes por trás; TIROS de outra parte da fita;
## - fase 2: a arma física que você escolheu passa para a mão dele;
## - fase 3: dois dele. O falso (`decoy`) não tem sombra e some com um golpe;
## - aparado, ele cai do avesso logo à sua frente, sem guarda (`fall_out`).

enum Dive { RIDE, SINK, UNDER, RISE }

signal surfaced

const SINK := 0.22  ## s
const UNDER := 0.55  ## s de aviso no lugar em que ele vai sair
const RISE := 0.16
const DEPTH := 2.6  ## m
const PAUSE := Vector2(0.35, 0.12)  ## s de pista entre o fim de um ataque e o mergulho: fase 1, fases 2 e 3
const FALLEN := Vector2(1.7, 2.6)  ## s sem guarda: aparada comum, perfeita
const OPEN := 1.8  ## × no dano que ele leva caído
const MEET := 1.15  ## s da saída até o encontro, na investida
const BEHIND := 17.0  ## m atrás de você, no combo
const SHOTS := 5
const AIM := 0.55  ## s de laser antes de cada rajada
const SHOT_GAP := 0.13
const GUN_RANGE := Vector2(16.0, 95.0)
const DECOY_DAMAGE := 0.35
const RED := Color(1.0, 0.07, 0.06)

var dive := Dive.RIDE
var marker := {}  ## o rasgo: {"at", "up", "forward", "k": 0 a 1}
var stage := 1
var decoy := false
var fallen_until := 0.0  ## s que faltam sem guarda
var arms: StringName = WeaponCatalog.SWORD  ## a arma da mão
var fighter: Object  ## a ficha dele no árbitro: a lança dispensa a lâmina
var dives := 0
var _dive_t := 0.0
var _rest := 1.4
var _next := AvessoBrain.Act.CHARGE
var _bag: Array[int] = []
var _land := Vector3.ZERO  ## s, x, direção
var _from := Transform3D.IDENTITY
var _aim_t := 0.0
var _shots := 0
var _blade: SwordState


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	super(track, quick_stats(stats), target, blade_rules(p_rules), start_s, start_x, direction, palette, seed_value)
	bullet_damage = 0.32  # são cinco por rajada
	brain = AvessoBrain.new(sim, target, rules, seed_value)
	brain.lance = lance_state
	_rng.seed = seed_value


static func quick_stats(stats: BikeStats) -> BikeStats:
	var out: BikeStats = stats.duplicate()
	out.max_speed *= 1.3
	return out


## A lâmina dele: preparo que dá para ler, três cortes seguidos.
static func blade_rules(base: JoustRules) -> JoustRules:
	var r: JoustRules = WeaponStats.rules_for(base, WeaponCatalog.SWORD)
	r.sword_windup = 0.3
	r.sword_active = 0.22
	r.sword_recover = 0.16
	r.sword_cooldown = 0.04
	r.sword_reach_out = 3.9
	r.sword_reach_front = 4.4
	r.sword_helmet_rider = 32.0
	r.sword_chest_rider = 25.0
	r.sword_chest_machine = 12.0
	r.sword_bike_machine = 26.0
	return r


func _make_model() -> Node3D:
	var m: Node3D = load("res://src/characters/avesso_model.gd").new()
	m.set("style", &"avesso")
	return m


func rules_of(_id: StringName) -> JoustRules:
	return rules


func melee_id() -> StringName:
	return arms if arms != WeaponCatalog.LANCE else WeaponCatalog.SWORD


func held_weapon() -> StringName:
	return arms


func stance() -> int:
	return EncounterResolver.Stance.NONE if eliminated or fallen_until > 0.0 else EncounterResolver.Stance.ATTACK


func arm_sword(chance: float) -> void:
	sword = SwordState.new()
	_blade = sword
	sword_chance = chance
	lance_state.holstered = true
	_build_blade(WeaponCatalog.SWORD)


func _build_blade(id: StringName) -> void:
	if server_side:
		return
	if _sword != null:
		_sword.queue_free()
	match id:
		WeaponCatalog.BAT:
			_sword = load("res://src/weapons/bat_model.gd").new()
		WeaponCatalog.AXE:
			_sword = load("res://src/weapons/void_axe_model.gd").new()
			_sword.set("tint", RED)
		_:
			_sword = SwordModel.new()
	_sword.set("length", rules.sword_length)
	_sword.set("glow_color", RED)  # antes de entrar na árvore: a lâmina se monta com a cor
	_sword.set("core_color", Color(1.0, 0.75, 0.65))
	_sword.set("edge_color", Color(1.0, 0.4, 0.1))
	add_child(_sword)


## Fase 2: a arma física que está na sua mão passa para a dele.
func mirror(id: StringName) -> void:
	stage = 2
	if not [WeaponCatalog.LANCE, WeaponCatalog.BAT, WeaponCatalog.AXE].has(id):
		return
	arms = id
	if id == WeaponCatalog.LANCE:
		return
	var own: JoustRules = WeaponStats.rules_for(rules, id)
	own.sword_windup = maxf(own.sword_windup * 1.5, 0.32)
	own.sword_cooldown = 0.08
	own.sword_pierce = 0.0
	if id == WeaponCatalog.AXE:
		own.sword_helmet_rider = 40.0
		own.sword_chest_rider = 32.0
	rules = own
	brain.rules = own
	_build_blade(id)


## Aparado: some e cai de pé, sem guarda, logo à sua frente.
func fall_out(perfect: bool) -> void:
	if eliminated or fallen_until > 0.0 or decoy:
		return
	fallen_until = FALLEN.y if perfect else FALLEN.x
	(brain as AvessoBrain).fall_time = fallen_until
	_next = AvessoBrain.Act.FALLEN
	_sink()


func is_open() -> bool:
	return fallen_until > 0.0 and dive == Dive.RIDE


# --- Mergulho ------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if sim == null:
		return
	if eliminated:
		if sim.flip_up != Vector3.ZERO:
			sim.flip_land(_land.x, _land.y, int(_land.z))
		marker = {}
		gun_aim = 0.0
	else:
		_step_dive(delta)
	super(delta)
	if server_side:
		return
	var out := dive != Dive.UNDER
	(model as Node3D).visible = (model as Node3D).visible and out
	if _sword != null and is_instance_valid(_sword):
		_sword.visible = _sword.visible and out and sword != null and fallen_until <= 0.0
	if decoy and is_instance_valid(model.get("_shadow")):
		(model.get("_shadow") as Node3D).visible = false


func _step_dive(dt: float) -> void:
	_dive_t += dt
	var b := brain as AvessoBrain
	b.hold = dive != Dive.RIDE
	match dive:
		Dive.RIDE:
			if fallen_until > 0.0:
				fallen_until -= dt
			if sim.mode != BikeSim.Mode.TRACK:
				return
			if b.done:
				_rest -= dt
				if _rest <= 0.0 and not (sword != null and sword.is_swinging()):
					_next = _draw()
					_sink()
		Dive.SINK:
			var u := clampf(_dive_t / SINK, 0.0, 1.0)
			_hover(_from, -DEPTH * u * u, 14.0 * _dive_t)
			if u >= 1.0:
				_choose_exit()
				dive = Dive.UNDER
				_dive_t = 0.0
				var up := sim.track.up_at(_land.x)
				var at := sim.track.to_world(_land.x, _land.y)
				_from = Transform3D(Basis.looking_at(sim.track.tangent(_land.x) * _land.z, up), at)
				marker = {"at": at, "up": up, "forward": -_from.basis.z, "k": 0.0}
				if is_inside_tree() and not server_side:
					Sfx.play_at(get_parent(), &"warp", at, 2.0, 0.7)
		Dive.UNDER:
			_hover(_from, -DEPTH, 0.0)
			marker.k = clampf(_dive_t / UNDER, 0.0, 1.0)
			if _dive_t >= UNDER:
				dive = Dive.RISE
				_dive_t = 0.0
		Dive.RISE:
			var u := clampf(_dive_t / RISE, 0.0, 1.0)
			_hover(_from, -DEPTH * (1.0 - u) * (1.0 - u), 0.0)
			if u >= 1.0:
				_surface()


func _hover(at: Transform3D, high: float, along: float) -> void:
	sim.flip_to(at.origin + at.basis.y * high - at.basis.z * along, -at.basis.z, at.basis.y, Vector3.ZERO)
	sim.ghost = 0.1  # lá embaixo nada pega


func _sink() -> void:
	dive = Dive.SINK
	_dive_t = 0.0
	dives += 1
	_from = sim.pose(0.0)
	gun_aim = 0.0
	gun_locked = false
	if sword != null:
		sword.phase = SwordState.Phase.IDLE
	if is_inside_tree() and not server_side:
		Sfx.play_at(get_parent(), &"whoosh", global_position, 2.0, 0.6)


func _surface() -> void:
	dive = Dive.RIDE
	marker = {}
	sim.ghost = 0.0
	sim.flip_land(_land.x, _land.y, int(_land.z))
	_rest = PAUSE.x if stage == 1 else PAUSE.y
	var t: BikeSim = brain.target
	var b := brain as AvessoBrain
	b.begin(_next, 3 if stage == 1 else 4)
	match _next:
		AvessoBrain.Act.CHARGE:
			sim.speed = sim.stats.max_speed * 0.8
		AvessoBrain.Act.COMBO:
			sim.speed = minf(sim.stats.max_speed, t.speed + 14.0)
		AvessoBrain.Act.GUNS:
			sim.speed = 26.0
			_aim_t = 0.0
			_shots = 0
		AvessoBrain.Act.FALLEN:
			sim.speed = t.speed * 0.6
			sim.apply_impact(0.0, 0.7, fallen_until * 0.7, 1.0)
	# A lança só na investida; nos outros ataques, a lâmina.
	var use_lance := arms == WeaponCatalog.LANCE and _next == AvessoBrain.Act.CHARGE
	sword = null if use_lance else _blade
	lance_state.holstered = not use_lance
	if fighter != null:
		fighter.set("sword", sword)
	surfaced.emit()


## Os três ataques se alternam; a investida é a que mais aparece.
func _draw() -> int:
	if _bag.is_empty():
		_bag = [AvessoBrain.Act.COMBO, AvessoBrain.Act.CHARGE, AvessoBrain.Act.GUNS, AvessoBrain.Act.CHARGE]
		if stage > 1:
			_bag.append(AvessoBrain.Act.COMBO)
		for i in range(_bag.size() - 1, 0, -1):
			var j := _rng.randi() % (i + 1)
			var c := _bag[i]
			_bag[i] = _bag[j]
			_bag[j] = c
	return _bag.pop_back()


func _choose_exit() -> void:
	var t: BikeSim = brain.target
	var track := sim.track
	var pace := t.direction * t.speed * cos(t.heading)
	var there := t.s + pace * (UNDER + RISE)  # onde você vai estar quando ele sair
	var edge := track.half_width - 2.0
	match _next:
		AvessoBrain.Act.COMBO:
			_land = Vector3(track.wrap_s(there - t.direction * BEHIND), clampf(t.x + t.direction * AvessoBrain.SIDE, -edge, edge), t.direction)
			return
		AvessoBrain.Act.FALLEN:
			_land = Vector3(track.wrap_s(there + t.direction * clampf(t.speed * 0.7, 12.0, 26.0)), clampf(t.x + t.direction * 1.2, -edge, edge), t.direction)
			return
		AvessoBrain.Act.GUNS:
			if _find_perch(track.wrap_s(there), t):
				return
			_next = AvessoBrain.Act.CHARGE
	var gap := maxf(45.0, (t.speed + sim.stats.max_speed * 0.85) * MEET)
	_land = Vector3(track.wrap_s(there + t.direction * gap), clampf(t.x - t.direction * AvessoBrain.SIDE, -edge, edge), -t.direction)


## Outro trecho da fita (parede ou teto, para você) com a mira livre. Sem outro andar, à sua frente.
func _find_perch(there: float, t: BikeSim) -> bool:
	var track := sim.track
	var length := track.length()
	var chest := track.to_world(there, t.x) + track.up_at(there) * LanceState.CHEST_HEIGHT
	var ahead := track.tangent(there) * t.direction
	var best := INF
	for k in 48:
		var s := track.wrap_s(there + length * (k + 0.5) / 48.0)
		if absf(wrapf(s - there, -length * 0.5, length * 0.5)) < 60.0:
			continue
		var from := track.to_world(s, 0.0) + track.up_at(s) * 1.2
		var to := from - chest
		if to.length() < GUN_RANGE.x or to.length() > GUN_RANGE.y or track.blocks(from, chest):
			continue
		var score := to.length() - 50.0 * to.normalized().dot(ahead) + _rng.randf() * 14.0
		if score < best:
			best = score
			_land = Vector3(s, 0.0, 1.0 if _rng.randf() < 0.5 else -1.0)
	if best < INF:
		return true
	_land = Vector3(track.wrap_s(there + t.direction * 48.0), clampf(-t.x, -5.0, 5.0), t.direction)
	return not track.twisted


# --- Armas ---------------------------------------------------------------------------------------

func _update_sword(delta: float) -> void:
	if sword == null:
		lance_state.holstered = false
		return
	lance_state.holstered = true
	sword.step(delta, rules, dive == Dive.RIDE and not boosting and fallen_until <= 0.0, true, sim.speed)
	sword.charge = 0.55  # sempre o mesmo dano
	var b := brain as AvessoBrain
	var t: BikeSim = brain.target
	if t == null or blind or dive != Dive.RIDE or b.done or not sword.can_swing() or t.untouchable():
		return
	var ahead := RivalBrain.along_distance(sim, t)
	var closing := sim.speed * cos(sim.heading) - t.speed * cos(t.heading) * t.direction * sim.direction
	var at := Vector3((t.x - sim.x) * sim.direction, 0.0, -(ahead - closing * (rules.sword_windup + rules.sword_active * 0.4)))
	var go := false
	match b.act:
		AvessoBrain.Act.CHARGE:
			go = b.cuts_left > 2 and SwordState.in_reach(at, rules, 0.8)
		AvessoBrain.Act.COMBO:
			go = b.cuts_left > 0 and SwordState.in_reach(at, rules, 0.5)
	if go and sword.swing():
		b.cuts_left -= 1
		if b.act == AvessoBrain.Act.CHARGE:
			b.cuts_left = 0
		if is_inside_tree() and not server_side:
			Sfx.play_at(get_parent(), &"slash", global_position + sim.surface_up() * 1.5, -2.0, 0.75)


## Rajadas curtas de outra parte da fita: o laser avisa e trava; a curva ou a aura salvam.
func _update_gun(delta: float) -> void:
	var b := brain as AvessoBrain
	var t: BikeSim = brain.target
	if dive != Dive.RIDE or b.act != AvessoBrain.Act.GUNS or b.done or t == null or blind or t.untouchable():
		gun_aim = 0.0
		gun_locked = false
		model.call("show_gun", false, Vector3.FORWARD)
		return
	var xf := sim.pose()
	var muzzle := xf * (LanceState.HAND + Vector3(0.0, 0.05, -0.3))
	var chest := t.pose() * Vector3(0.0, LanceState.CHEST_HEIGHT, 0.0)
	_aim_t += delta
	if _shots == 0:
		var lead := chest + t.forward_vector() * t.speed * t.pace * (muzzle.distance_to(chest) / rules.bullet_speed)
		gun_aim = clampf(_aim_t / AIM, 0.01, 1.0)
		gun_locked = _aim_t > AIM * 0.7
		if not gun_locked:
			gun_aim_to = lead
		else:  # travada, a mira anda com você, mas não corrige
			gun_aim_to += t.forward_vector() * t.speed * t.pace * delta
		gun_miss = t.pose().basis.x.dot(gun_aim_to - lead)
	else:
		gun_aim_to += t.forward_vector() * t.speed * t.pace * delta
	gun_aim_from = muzzle
	var dir := (gun_aim_to - muzzle).normalized()
	model.call("show_gun", true, xf.basis.inverse() * dir)
	if _aim_t < AIM + SHOT_GAP * _shots:
		return
	_shots += 1
	model.call("gun_kick")
	if is_inside_tree() and not server_side:
		Sfx.play_at(get_parent(), &"shot", muzzle, -4.0, 0.75)
		ImpactFx.light_flash(get_parent(), muzzle, RED, 3.0, 6.0, 0.06)
	fired.emit(muzzle, dir.rotated(xf.basis.y, _rng.randf_range(-0.012, 0.012)))
	if _shots >= SHOTS:
		_shots = 0
		_aim_t = -0.35
