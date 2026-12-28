class_name RobotBoss
extends "res://src/vehicle/rival_bike.gd"
## O ANTÍPODA (ADR-115, ADR-169): sucata grande demais para a moto dele. Mesma simulação dos rivais, mas:
## - quem dirige é o `RobotBrain` (ADR-131): persegue, emparelha e bate; nenhum golpe o arranca da moto;
## - MACHADO de duas lâminas: varre a frente inteira, 2 ou 3 golpes seguidos. Aparado, a série acaba;
## - ARREMESSO: o machado vai girando pela pista e volta para a mão. Aparar o derruba no chão por um instante;
## - PUXÃO: a fornalha do peito arrasta você para o machado. Ganhe distância ou apare para romper;
## - na metade da vida (`overdrive`) arremessa a própria moto e segue a pé, patinando: mais rápido, mais golpes,
##   cada série termina com uma onda no chão, e a grade do peito abre: o núcleo exposto leva mais dano.

const RobotModel := preload("res://src/characters/robot_model.gd")

enum Act { RIDE, WIND, FLYING, PULL, LIFT, DAZED }

signal cued(what: StringName, point: Vector3, seconds: float)  ## a Caçada conta aos outros o que se vê (`RobotRig.cue`)

const FIRST := 5.0  ## s até o primeiro truque
const REST := Vector2(4.2, 2.8)  ## s entre um truque e outro: na moto, a pé
const WIND := 0.6  ## s erguendo o machado antes de arremessar
const OUT := 0.72  ## s de ida; a volta leva o mesmo
const AXE_RANGE := Vector2(16.0, 62.0)  ## m até você
const AXE_REACH := 2.5  ## m do meio da moto
const PULL_WARN := 0.5
const PULL_TIME := 2.3
const PULL_RANGE := Vector2(9.0, 58.0)
const PULL_FORCE := 13.0  ## m/s
const PULL_BREAK := 9.0  ## m a mais do que no começo: rompe
const LIFT := 0.9  ## s erguendo a moto
const HURL := 1.15  ## s da moto no ar
const HURL_RADIUS := 7.0
const HURL_POWER := 0.95
const DAZE := Vector2(0.7, 1.6)  ## s zonzo: aparada comum, perfeita
const DAZED_OPEN := 1.6
const CORE := 1.25  ## × no dano que ele leva com a grade aberta
const SLAM := 13.0  ## m da onda no fim da série, na fase 2
const AGAIN := 0.45  ## s entre uma série e a próxima no mesmo encontro
const STANDING := Vector3(3.2, 2.05, 2.0)  ## escala das zonas de acerto (HitZones)
const SKATING := Vector3(2.8, 1.75, 1.9)  ## a pé, curvado
const SWING_FROM := 80.0  ## m: daqui para dentro é uma passada

var hit_scale := STANDING
var body_reach := 0.7
var act := Act.RIDE
var prey: BikeSim = null  ## quem ele está puxando
var pulling := false
var on_foot := false
var referee: Object  ## quem o põe na luta preenche: sem árbitro o machado não fere longe da mão
var hazards := BossHazards.new()  ## a moto arremessada
var axe_at := Vector3.ZERO  ## no mundo, voando
var _act_t := 0.0
var _rest := FIRST
var _gap := 0.0
var _swing_wait := 0.0
var _series := 0  ## golpes que faltam nesta série
var _was_active := false
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _struck: Array[int] = []
var rig: RobotRig  ## o que se vê; o servidor não tem
var _last_trick := Act.PULL


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	super(track, heavy_stats(stats), target, axe_rules(p_rules), start_s, start_x, direction, palette, seed_value)
	sim.climbs = false
	lance_state.holstered = true
	brain = RobotBrain.new(sim, target, rules, seed_value)
	brain.lance = lance_state


static func heavy_stats(stats: BikeStats) -> BikeStats:
	var slow: BikeStats = stats.duplicate()
	slow.pivot_turn = 3.6  # apoia o pé e gira: sem isto não cabia na pista (ADR-131)
	slow.turn_rate_fast = 0.46
	slow.max_speed *= 1.25  # alcança quem foge
	slow.hover_rate *= 0.62  # pesado: arranca e muda de rumo devagar, e a esquiva o deixa para trás
	slow.hover_side = 0.8
	slow.hover_lean *= 0.5
	slow.max_lean *= 0.35
	slow.min_lean *= 0.35
	return slow


## O Machado do Vazio, maior, mais lento e sem atravessar a aura.
static func axe_rules(base: JoustRules) -> JoustRules:
	var r: JoustRules = WeaponStats.rules_for(base, &"machado")
	r.sword_length = 4.4
	r.sword_reach_out = 6.0
	r.sword_windup = 0.5
	r.sword_active = 0.26
	r.sword_recover = 0.3
	r.sword_cooldown = 0.05
	r.sword_helmet_rider = 42.0
	r.sword_chest_rider = 34.0
	r.sword_chest_machine = 18.0
	r.sword_bike_machine = 36.0
	r.sword_impact_bonus = 0.0  # os números dele já são os de um choque em corrida
	r.sword_push = 8.0
	r.sword_pierce = 0.0
	return r


## A pé, golpeia mais depressa.
static func quicken(r: JoustRules) -> void:
	r.sword_windup = 0.4
	r.sword_recover = 0.22


func rules_of(_id: StringName) -> JoustRules:
	return rules


func melee_id() -> StringName:
	return WeaponCatalog.AXE


func held_weapon() -> StringName:
	return WeaponCatalog.AXE


func _make_model() -> Node3D:
	return RobotModel.new()


func arm_sword(chance: float) -> void:
	sword = SwordState.new()
	sword_chance = chance
	if server_side:
		return
	rig = RobotRig.new(self, sim, model, rules.sword_length)
	_sword = rig.axe


## Fase 2: arremessa a moto e segue a pé.
func overdrive() -> void:
	if act == Act.PULL:
		_let_prey_go()
	_enter(Act.LIFT)
	_tell(&"lift", Vector3.ZERO, LIFT)
	(brain as RobotBrain).furious = true


func stance() -> int:
	return EncounterResolver.Stance.ATTACK if sword != null and sword.is_swinging() else EncounterResolver.Stance.NONE


## Quanto a mais ele leva agora.
func exposed() -> float:
	return (DAZED_OPEN if act == Act.DAZED else 1.0) * (CORE if on_foot else 1.0)


## Um golpe dele foi aparado: a série acaba e ele cambaleia; perfeita, por mais tempo.
func daze(perfect: bool) -> void:
	if eliminated or act == Act.LIFT:
		return
	if act == Act.PULL:
		_let_prey_go()
	_series = 0
	_enter(Act.DAZED)
	_gap = DAZE.y if perfect else DAZE.x
	_tell(&"daze", Vector3.ZERO, _gap)
	sim.apply_impact(0.0, 0.6, _gap * 0.7, 0.7)


# --- Golpe ---------------------------------------------------------------------------------------

func _update_sword(delta: float) -> void:
	if sword == null:
		return
	lance_state.holstered = true
	sword.step(delta, rules, act in [Act.RIDE, Act.PULL, Act.DAZED] and not boosting, true, sim.speed)
	var active := sword.phase == SwordState.Phase.ACTIVE
	if _was_active and not active and _series <= 0 and on_foot and act == Act.RIDE and sim.mode == BikeSim.Mode.TRACK:
		quaked.emit(sim.track.wrap_s(sim.s + sim.aim.dot(sim.track.tangent(sim.s)) * 3.0), sim.x, SLAM)
	_was_active = active
	_swing_wait -= delta
	var t: BikeSim = brain.target
	if t == null or blind or not (act == Act.RIDE or act == Act.PULL and _act_t > PULL_WARN):
		return
	if sim.gap_to(t).length() > SWING_FROM or t.is_off_track() or sim.is_off_track():
		_series = 0
		return
	if not sword.can_swing():
		return
	# Prepara a tempo de a lâmina passar pela frente quando você chegar. A conta é na pista, não em linha
	# reta: na fita quase tudo é curva.
	var wait := rules.sword_windup + rules.sword_active * 0.5
	var ahead := sim.local_of(t, wait if sim.gap_to(t).length() > 5.0 else 0.0)  # colados, ele anda com você
	if _series <= 0:
		if _swing_wait > 0.0 or (brain as RobotBrain).spent() or not SwordState.in_reach(ahead, rules, -0.4):
			return
		if _rng.randf() > sword_chance:
			_swing_wait = 1.0
			return
		_series = 3 if on_foot else _rng.randi_range(2, 3)
	elif not SwordState.in_reach(ahead, rules, 1.5):  # você saiu do alcance no meio da série
		_series = 0
		_swing_wait = AGAIN
		return
	if sword.swing():
		_series -= 1
		if _series <= 0:
			_swing_wait = rules.sword_windup + rules.sword_active + rules.sword_recover + AGAIN
			(brain as RobotBrain).blows += 1
		if is_inside_tree() and not server_side:
			Sfx.play_at(get_parent(), &"void_on", global_position + sim.surface_up() * 2.0, 0.0, 0.62)


# --- Truques -------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if sim == null:
		return
	sim.turns_hull = false  # ele sempre encara
	if eliminated:
		if act == Act.PULL:
			_let_prey_go()
		act = Act.RIDE
		hazards.clear()
		if rig != null:
			rig.hide()
	else:
		_step_act(delta)
	super(delta)
	if eliminated or rig == null:
		return
	rig.act = act
	rig.time = _act_t
	rig.from = _from
	rig.to = _to
	rig.show(delta, sword, rules)


func _step_act(dt: float) -> void:
	_act_t += dt
	hit_scale = SKATING if on_foot else STANDING
	if referee != null:
		hazards.step(dt, referee, _my_index())
	var t: BikeSim = brain.target
	match act:
		Act.RIDE:
			_rest -= dt
			if _rest <= 0.0 and t != null and not blind and sword != null and not sword.is_swinging():
				_pick_trick(t)
		Act.WIND:
			if _act_t >= WIND:
				_loose(t)
		Act.FLYING:
			_fly()
		Act.PULL:
			_pull_step(dt)
		Act.LIFT:
			if _act_t >= LIFT:
				_hurl(t)
		Act.DAZED:
			if _act_t >= _gap:
				_enter(Act.RIDE)


func _my_index() -> int:
	return (referee.get("fighters") as Array).find_custom(func(f: Object) -> bool: return f.get("node") == self)


func _enter(next: int) -> void:
	act = next as Act
	_act_t = 0.0
	(brain as RobotBrain).keep = sim.gap_to(brain.target).length() if next == Act.WIND and brain.target != null else ((brain as RobotBrain).keep if next == Act.FLYING else 0.0)
	if next == Act.RIDE:
		_rest = (REST.y if on_foot else REST.x) * _rng.randf_range(0.85, 1.15)


## O arremesso serve para longe e de frente; o puxão, para quem corre ao lado ou na frente dele.
func _pick_trick(t: BikeSim) -> void:
	_rest = 0.4
	if t.untouchable() or sim.mode != BikeSim.Mode.TRACK or t.mode != BikeSim.Mode.TRACK:
		return
	var along := sim.gap_to(t).length()
	var throw_ok := along > AXE_RANGE.x and along < AXE_RANGE.y
	var pull_ok := absf(along) > PULL_RANGE.x and absf(along) < PULL_RANGE.y and brain.closing() < 12.0
	if throw_ok and (not pull_ok or _last_trick == Act.PULL):
		_last_trick = Act.WIND
		_enter(Act.WIND)
		_tell(&"wind", Vector3.ZERO, WIND)
	elif pull_ok:
		_last_trick = Act.PULL
		prey = t
		_gap = absf(along)
		_enter(Act.PULL)
		_tell(&"pull", Vector3.ZERO, PULL_TIME)


func _tell(what: StringName, point: Vector3, seconds: float) -> void:
	cued.emit(what, point, seconds)
	if rig != null:
		rig.hear(what, point)


## Solta o machado na direção de onde você vai estar, um pouco além.
func _loose(t: BikeSim) -> void:
	_struck.clear()
	_from = sim.pose() * Vector3(-1.1, 2.0, -1.8)
	axe_at = _from
	var track := sim.track
	var gap := sim.gap_to(t)
	var goes := t.course()
	var past := gap.normalized() * clampf(gap.length() * 0.2, 4.0, 12.0)
	var s := track.wrap_s(t.s + goes.x * OUT * 0.8 + past.x)
	_to = track.to_world(s, clampf(t.x + goes.y * OUT * 0.6 + past.y * 0.5, -track.half_width + 1.0, track.half_width - 1.0)) + track.up_at(s) * 1.1
	_enter(Act.FLYING)
	_tell(&"axe", _to, OUT)


func _fly() -> void:
	var u := _act_t / OUT
	var was := axe_at
	axe_at = RobotRig.flight(sim, _from, _to, _act_t)
	if referee != null:
		_cut_along(was, axe_at, u <= 1.0)
	if u >= 2.0:
		_enter(Act.RIDE)


func _cut_along(a: Vector3, b: Vector3, going: bool) -> void:
	var fighters: Array = referee.get("fighters")
	var me := _my_index()
	for i in fighters.size():
		var other: BikeSim = fighters[i].get("sim")
		var key := i if going else i + 100  # uma vez na ida, outra na volta
		if _struck.has(key) or referee.call("allied", i, me) or fighters[i].get("down") or other.untouchable():
			continue
		var chest := other.world_position() + other.surface_up() * 1.0
		if Geometry3D.get_closest_point_to_segment(chest, a, b).distance_to(chest) > AXE_REACH:
			continue
		_struck.append(key)
		referee.call("blade_hit", me, i, HitZones.Zone.CHEST, chest)
		if act != Act.FLYING:
			return  # aparado


func _pull_step(dt: float) -> void:
	pulling = _act_t > PULL_WARN
	if not pulling:
		return
	var gone := prey == null or prey.untouchable() or prey.is_off_track() or sim.is_off_track()
	var gap := INF if gone else sim.gap_to(prey).length()
	if gone or _act_t > PULL_TIME or gap > _gap + PULL_BREAK or gap > PULL_RANGE.y + 8.0:
		_let_prey_go()
		_enter(Act.RIDE)
		return
	if not server_side:
		tug(sim, prey, dt)


## Arrasta `who` para perto de `me`, pela pista. Online, cada um faz isto com a própria moto.
static func tug(me: BikeSim, who: BikeSim, dt: float) -> void:
	var length := who.track.length()
	var along := wrapf(me.s - who.s, -length * 0.5, length * 0.5)
	if absf(along) < 3.5 or who.mode != BikeSim.Mode.TRACK:
		return
	who.drift(who.track.tangent(who.s) * signf(along) * PULL_FORCE * dt + who.track.outward(who.s) * clampf(me.x - who.x, -1.0, 1.0) * 2.0 * dt)


func _let_prey_go() -> void:
	pulling = false
	prey = null
	cued.emit(&"free", Vector3.ZERO, 0.0)


## A moto voa para onde você vai estar; ele segue a pé.
func _hurl(t: BikeSim) -> void:
	on_foot = true
	hit_scale = SKATING
	sim.stats.max_speed *= 1.12
	quicken(rules)
	var at := BossHazards.ahead_of(t, HURL) if t != null else sim.world_position() + sim.forward_vector() * 30.0
	if referee != null:
		hazards.mark(at, HURL, HURL_RADIUS, HURL_POWER, &"bike")
	_tell(&"hurl", at, HURL)
	if rig != null:
		rig.throw_bike(at)
	_enter(Act.RIDE)
	sim.speed = maxf(sim.speed, 30.0)
