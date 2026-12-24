extends "res://src/vehicle/rival_bike.gd"
## O ANTÍPODA (ADR-115): chefe do Universo Torcido. Um robô grande demais para a moto dele. Mesma
## simulação e mesmo cérebro dos rivais, mas:
## - quem dirige é o `RobotBrain` (ADR-131): persegue, emparelha e bate; nenhum golpe o arranca da moto;
## - MACHADO de duas lâminas: varre a frente inteira, longe (`rules` próprias). Preparo longo: dá para
##   aparar ou passar por fora;
## - VIRADA: o anel do peito carrega (`CHARGE`), a gravidade dele inverte e ele cai em outro andar da
##   fita, na frente de você. O alvo no chão (`marker`) aparece quando ele decola. O pouso solta uma onda
##   no asfalto (`quaked`) e o deixa dobrado sobre o machado por `STUCK` s: a hora de bater;
## - na metade da vida (`overdrive`) salta mais, a onda vai longe e cada machadada racha o chão.

const RobotModel := preload("res://src/characters/robot_model.gd")
const TwinAxe := preload("res://src/weapons/twin_axe_model.gd")

enum Leap { RIDE, CHARGE, FLIGHT, STUCK }

const CHARGE := 1.0  ## s de aviso antes de decolar
const FLIGHT := 1.55  ## s de um andar ao outro
const STUCK := 1.8  ## s preso no chão depois de pousar
const FIRST := 7.0  ## s até o primeiro salto: depois do aviso do mapa
const REST := Vector2(4.5, 3.2)  ## s entre um salto e outro: fase 1, fase 2
const REACH := Vector2(16.0, 34.0)  ## m da onda: fase 1, fase 2
const SLAM := 13.0  ## m da onda de cada machadada na fase 2
const KICK := 16.0  ## m/s² a mais ao se soltar do chão, por `KICK_TIME` s
const KICK_TIME := 1.3
const AGAIN := 0.5  ## s entre uma machadada e a próxima no mesmo encontro
## Onde ele cai, em s de estrada à frente de você. Perto: você chega com ele preso. Longe: ele já se
## soltou e recebe você com o machado. Em cima: você passa pelo pouso, a
## não ser que freie, acelere ou apare. Dois em cima, um perto; longe só quando não há outro lugar.
const ONTO: Array[float] = [0.35, 0.5, 0.2]
const CLOSE: Array[float] = [1.5, 1.8, 1.25, 2.1]
const AWAY: Array[float] = [3.4, 3.8, 3.1, 4.2]
const PACE := Vector2(30.0, 42.0)  ## m/s: entre estes a conta acima usa a sua velocidade
const NEAR := 14.0  ## m: mais perto que isto não é outro andar
const FAR := 120.0
const STANDING := Vector3(3.2, 2.05, 2.0)  ## escala das zonas de acerto (HitZones)
const BOWED := Vector3(3.2, 1.45, 2.3)  ## dobrado, a cabeça desce até a altura de uma lança
const SWING_FROM := 80.0  ## m: daqui para dentro é uma passada
const HANDS := Vector3(1.9, 1.85, 1.9)  ## a mão de quem pilota → a mão do robô

var hit_scale := STANDING
var body_reach := 0.7
var leap := Leap.RIDE
var marker := {}  ## onde ele vai cair: {"s", "x", "reach", "k": 0 a 1}; vazio = em lugar nenhum
var flips := 0
var _leap_t := 0.0
var _rest := FIRST
var _furious := false
var _swing_wait := 0.0
var _was_active := false
var _from := Transform3D.IDENTITY
var _to := Transform3D.IDENTITY
var _bend := [Vector3.ZERO, Vector3.ZERO]  ## tangentes do arco
var _land := Vector2.ZERO
var _axe_at := [Vector3(-0.9, 1.6, -0.8), Vector3.FORWARD]


func setup(track: RingTrack, stats: BikeStats, target: BikeSim, p_rules: JoustRules, start_s: float, start_x: float,
		direction: int = -1, palette: Dictionary = {}, seed_value: int = 7) -> void:
	super(track, heavy_stats(stats), target, axe_rules(p_rules), start_s, start_x, direction, palette, seed_value)
	lance_state.holstered = true
	brain = RobotBrain.new(sim, target, rules, seed_value)
	brain.lance = lance_state


static func heavy_stats(stats: BikeStats) -> BikeStats:
	var slow: BikeStats = stats.duplicate()
	slow.pivot_turn = 3.2  # apoia o pé e gira: sem isto não cabia na pista (ADR-131)
	slow.turn_rate_fast = 0.42
	slow.max_speed *= 1.15  # alcança quem foge
	slow.max_lean *= 0.35
	slow.min_lean *= 0.35
	return slow


## O Machado do Vazio, maior, mais lento e sem atravessar a aura.
static func axe_rules(base: JoustRules) -> JoustRules:
	var r: JoustRules = WeaponStats.rules_for(base, &"machado")
	r.sword_length = 4.4
	r.sword_reach_out = 6.0
	r.sword_windup = 0.55
	r.sword_active = 0.26
	r.sword_recover = 0.55
	r.sword_cooldown = 0.35
	r.sword_helmet_rider = 46.0
	r.sword_chest_rider = 38.0
	r.sword_chest_machine = 20.0
	r.sword_bike_machine = 40.0
	r.sword_impact_bonus = 0.0  # os números dele já são os de um choque em corrida
	r.sword_push = 8.0
	r.sword_pierce = 0.0
	return r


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
	_sword = TwinAxe.new()
	_sword.call("set_reach", rules.sword_length)
	add_child(_sword)


## Fase 2: mais saltos, onda comprida e o anel aceso de vez.
func overdrive() -> void:
	_furious = true
	(brain as RobotBrain).furious = true
	_rest = minf(_rest, 1.0)


func stance() -> int:
	return EncounterResolver.Stance.NONE


# --- Golpe ---------------------------------------------------------------------------------------

func _update_sword(delta: float) -> void:
	if sword == null:
		return
	lance_state.holstered = true
	sword.step(delta, rules, leap == Leap.RIDE and not boosting, true, sim.speed)
	var active := sword.phase == SwordState.Phase.ACTIVE
	if _was_active and not active and _furious and leap == Leap.RIDE:
		quaked.emit(sim.track.wrap_s(sim.s + sim.direction * 3.0), sim.x, SLAM)
	_was_active = active
	_swing_wait -= delta
	var t: BikeSim = brain.target
	if t == null or leap != Leap.RIDE:
		return
	var along := RivalBrain.along_distance(sim, t)
	if absf(along) > SWING_FROM or t.mode != BikeSim.Mode.TRACK:
		_sword_roll = false
		return
	if not _sword_roll and _swing_wait <= 0.0:
		_sword_roll = true
		_sword_go = _rng.randf() < sword_chance
	if not _sword_go or not sword.can_swing() or (brain as RobotBrain).spent():
		return
	# Prepara a tempo de a lâmina passar pela frente quando você chegar. A conta é na pista, não em linha
	# reta: na fita quase tudo é curva.
	var closing := sim.speed * cos(sim.heading) - t.speed * cos(t.heading) * t.direction * sim.direction
	var wait := rules.sword_windup + rules.sword_active * 0.5
	var ahead := Vector3((t.x - sim.x) * sim.direction, 0.0, -(along - closing * wait))
	if SwordState.in_reach(ahead, rules, -0.4) and sword.swing():
		_sword_go = false
		_sword_roll = false
		if not brain.head_on():
			(brain as RobotBrain).blows += 1
		_swing_wait = rules.sword_windup + rules.sword_active + rules.sword_recover + AGAIN
		if is_inside_tree() and not server_side:
			Sfx.play_at(get_parent(), &"void_on", global_position + sim.surface_up() * 2.0, 0.0, 0.7)


## Mão e lâmina no tamanho dele: a pose do Machado do Vazio, com o golpe descendo até a altura de quem
## pilota. Voando, o machado vai erguido; no pouso, está cravado no chão.
static func axe_pose(hand: Vector3, dir: Vector3, swinging: bool, flying: float, stuck: float) -> Array:
	hand *= HANDS
	if swinging:
		dir = (dir + Vector3(0, -0.48, 0)).normalized()
	else:
		dir = Vector3(-0.5, 0.42, -0.75).normalized()  # em repouso, erguido ao lado
		hand = Vector3(-1.35, 1.75, -0.85)
	hand = hand.lerp(Vector3(-0.9, 4.0, 0.0), flying).lerp(Vector3(-0.75, 1.35, -1.5), stuck)
	dir = dir.slerp(Vector3(-0.15, 0.75, 0.6).normalized(), flying).slerp(Vector3(-0.1, -0.24, -1.0).normalized(), stuck)
	return [hand, dir]


# --- Virada de gravidade -------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if sim == null:
		return
	if eliminated:
		if sim.flip_up != Vector3.ZERO:  # vencido no ar: cai no andar para onde ia
			sim.flip_up = Vector3.ZERO
			sim.s = _land.x
			sim.x = _land.y
		marker = {}
		model.set("gravity", 0.0)
	else:
		_step_leap(delta * time_rate)
	super(delta)
	if eliminated or server_side or _sword == null:
		return
	var swinging := sword.is_swinging()
	var b := sword.blade(rules)
	var fly := 1.0 if leap == Leap.FLIGHT else 0.0
	var want := axe_pose(b[0], b[1], swinging, fly, 1.0 if leap == Leap.STUCK else 0.0)
	var k := 1.0 - exp(-delta * (60.0 if swinging else (30.0 if leap == Leap.STUCK else 7.0)))
	_axe_at[0] = (_axe_at[0] as Vector3).lerp(want[0], k)
	_axe_at[1] = (_axe_at[1] as Vector3).slerp(want[1], k)
	_sword.call("pose", _axe_at[0], _axe_at[1])
	model.call("hold", _sword.transform)


func _step_leap(dt: float) -> void:
	_leap_t += dt
	hit_scale = STANDING
	match leap:
		Leap.RIDE:
			_rest -= dt
			if (brain as RobotBrain).spent():
				_rest = minf(_rest, 0.0)
			if flips > 0 and _leap_t < KICK_TIME and sim.mode == BikeSim.Mode.TRACK:
				sim.speed = minf(sim.stats.max_speed * 0.6, sim.speed + KICK * dt)
			if _rest <= 0.0 and sim.mode == BikeSim.Mode.TRACK and not (sword != null and sword.is_swinging()) and _far_enough():
				if _find_landing(CHARGE):
					_enter(Leap.CHARGE)
					if is_inside_tree() and not server_side:
						Sfx.play_at(get_parent(), &"warp", global_position, 4.0, 0.55)
				else:
					_rest = 0.4
		Leap.CHARGE:
			if _leap_t >= CHARGE:
				if _find_landing(0.0):
					_enter(Leap.FLIGHT)
					flips += 1
					if is_inside_tree() and not server_side:
						Sfx.play_at(get_parent(), &"boost", global_position, 4.0, 0.6)
				else:
					_enter(Leap.RIDE)
					_rest = 0.6
		Leap.FLIGHT:
			_fly(clampf(_leap_t / FLIGHT, 0.0, 1.0))
		Leap.STUCK:
			hit_scale = BOWED
			if _leap_t >= STUCK:
				_enter(Leap.RIDE)
				_rest = REST.y if _furious else REST.x
	brain.hold = leap != Leap.RIDE
	model.set("gravity", clampf(_leap_t / CHARGE, 0.0, 1.0) if leap == Leap.CHARGE else (1.0 if leap == Leap.FLIGHT else 0.0))
	model.set("bow", 1.0 if leap == Leap.STUCK else 0.0)


func _enter(state: int) -> void:
	leap = state as Leap
	_leap_t = 0.0
	if state == Leap.STUCK:
		(brain as RobotBrain).fresh()


## Com o encontro em cima, ele fica e bate. Atrás de você e sem fôlego, salta por cima.
func _far_enough() -> bool:
	var t: BikeSim = brain.target
	if t == null or t.mode != BikeSim.Mode.TRACK or not sim.track.twisted:
		return false
	return (brain as RobotBrain).spent() or absf(RivalBrain.along_distance(sim, t)) > 90.0


## Procura, à frente de onde o alvo vai estar no pouso (`wait` s de carga mais o voo), um lugar num
## trecho longe deste pela pista e com o caminho livre pelo ar.
func _find_landing(wait: float) -> bool:
	var t: BikeSim = brain.target
	if t == null:
		return false
	var track := sim.track
	var length := track.length()
	_from = sim.pose()
	var meet := t.s + t.direction * t.speed * cos(t.heading) * (wait + FLIGHT)
	for gap: float in _gaps():
		var at := track.wrap_s(meet + t.direction * gap * clampf(t.speed, PACE.x, PACE.y))
		var side := clampf(t.x, -6.0, 6.0)
		var spot := track.to_world(at, side)
		var dist := spot.distance_to(_from.origin)
		if dist < NEAR or dist > FAR or absf(wrapf(at - sim.s, -length * 0.5, length * 0.5)) < 70.0:
			continue
		var up := track.up_at(at)
		_to = Transform3D(Basis.looking_at(-track.tangent(at) * t.direction, up), spot)
		_bend = [_from.basis.y * dist * 0.9 + sim.forward_vector() * sim.speed * 0.6, -up * dist * 1.15]
		if not _clear_path():
			continue
		_land = Vector2(at, side)
		return true
	return false


func _gaps() -> Array[float]:
	match flips % 3:
		0, 1:
			return ONTO + CLOSE + AWAY
	return CLOSE + AWAY


## O arco não atravessa nenhum piso da fita.
func _clear_path() -> bool:
	var last := _arc(0.04)
	for i in range(1, 17):
		var next := _arc(lerpf(0.04, 0.96, i / 16.0))
		if sim.track.blocks(last, next):
			return false
		last = next
	return true


func _arc(u: float) -> Vector3:
	var u2 := u * u
	var u3 := u2 * u
	return _from.origin * (2.0 * u3 - 3.0 * u2 + 1.0) + (_bend[0] as Vector3) * (u3 - 2.0 * u2 + u) \
			+ _to.origin * (3.0 * u2 - 2.0 * u3) + (_bend[1] as Vector3) * (u3 - u2)


func _fly(u: float) -> void:
	var at := _arc(u)
	var turn := _from.basis.get_rotation_quaternion().slerp(_to.basis.get_rotation_quaternion(), smoothstep(0.12, 0.8, u))
	var pose := Basis(turn)
	sim.flip_to(at, -pose.z, pose.y, (_arc(minf(1.0, u + 0.02)) - at) / (0.02 * FLIGHT))
	marker = {"s": _land.x, "x": _land.y, "reach": REACH.x, "k": u}
	if u < 1.0:
		return
	marker = {}
	sim.flip_land(_land.x, _land.y, -1 if (-_to.basis.z).dot(sim.track.tangent(_land.x)) < 0.0 else 1)
	_enter(Leap.STUCK)
	quaked.emit(_land.x, _land.y, REACH.y if _furious else REACH.x)


## Grande demais para rodopiar: tomba da moto e fica.
func throw_rider(push: Vector3) -> void:
	super(push * 0.45)
	_spin_rate *= 0.6
