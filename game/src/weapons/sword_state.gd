class_name SwordState
extends RefCounted
## Espada de neon (ADR-63). Segura na mão ESQUERDA, com a lâmina enorme (3,2 m) raspando no chão
## à esquerda e atrás da moto. Raspar no chão em velocidade CARREGA a lâmina (0 a 100% em
## `sword_charge_time` s); a carga aumenta o dano do próximo golpe e o brilho da lâmina.
##
## A lâmina raspa À FRENTE e à esquerda, onde o piloto vê a ponta riscar o chão e soltar faíscas.
## O clique dá um GOLPE VERTICAL pela esquerda: a lâmina sobe e vai por cima do ombro (preparo),
## desce cortando pela frente (corte ativo) e volta a raspar (recuperação). O corte pega quem
## estiver na faixa à esquerda (`in_reach`), e a zona depende de QUANDO a lâmina chega:
## no começo do corte ela vem do alto (capacete), no meio (peito), no fim já está baixa (moto).
## Uma vez por golpe em cada adversário. A aura apara e trava quem bateu.
##
## Espaço da moto: −Z à frente, +X à direita, +Y para cima (como HitZones).

## GIRO (ADR-106): com o ataque seguro, o corte emenda numa roda. Depois de `sword_spin_turns` voltas o
## braço cansa e a arma demora mais a voltar (ADR-124). A lâmina dá a volta pela
## esquerda (o machado varre de um lado ao outro) e pega quem entrar no alcance, uma vez por volta. Sem
## carga e sem poder aparar: o golpe carregado, na hora certa, continua o mais forte.
enum Phase { IDLE, WINDUP, ACTIVE, RECOVER, SPIN }

## Mão esquerda raspando (repouso) e no alto do golpe.
const HAND_REST := Vector3(-0.45, 0.85, -0.4)
## No golpe o braço inteiro roda em volta do ombro, e a mão vai junto com a lâmina (ADR-110).
const SHOULDER := Vector3(-0.35, 1.29, -0.12)
const ARM := 0.45  ## m do centro da roda até a mão
const ARM_LEAN := 0.35
## Ângulo da lâmina no plano vertical da esquerda: 0 = para baixo, 90 = para trás,
## 180 = para cima, 270 = para a frente.
const ANGLE_REST := 288.0  ## raspando: para a frente e para baixo, a ponta no chão
const ANGLE_TOP := 150.0  ## fim do preparo: passou por cima, atrás do ombro
const ANGLE_END := 292.0  ## fim do corte: na frente, um pouco para baixo
const SPIN_FRONT := 1.0 - (ANGLE_END - ANGLE_TOP) / 360.0  ## parte da volta em que a lâmina torna a descer pela frente
const LEAN_REST := 0.5  ## quanto a lâmina abre para fora (x) em repouso
const LEAN_SWING := 0.72  ## e no golpe: o corte passa a ~2,3 m, na linha do rival

## Varrida (ADR-94, `sword_sweep`): a arma vai para trás do ombro esquerdo, passa deitada por toda a
## frente e termina baixa, à direita. Guinada em graus: −90 = esquerda, 0 = frente, +90 = direita.
const SWEEP_BACK := -138.0  ## fim do preparo
const SWEEP_END := 112.0  ## fim do corte
const SWEEP_OVER := 128.0  ## o peso ainda leva a arma até aqui
const SWEEP_LEAD := 50.0  ## graus à frente da lâmina que já contam: passadas são rápidas
const SWEEP_BEHIND := 0.6  ## m atrás do centro que ainda pegam (quem está bem ao lado)
const SWEEP_FRONT := 40.0  ## até aqui para cada lado é "na frente": lâmina na altura do capacete

var phase := Phase.IDLE
var time := 0.0  ## s na fase atual
var cooldown := 0.0
var charge := 0.0  ## 0 a 1
var swing_charge := 0.0  ## carga travada no começo do golpe (o dano usa esta)
var scraping := false  ## a ponta está raspando no chão agora (faíscas, rastro no chão)
var parried := false  ## este golpe foi aparado
var turn := 0.0  ## 0 a 1 na volta do giro
var turns := 0  ## voltas completas (o som de cada uma)
var tired := false  ## o giro acabou por cansaço
var _in_row := 0  ## voltas deste giro
var _spared := {}  ## índice → s até poder ser cortado de novo
var _from := NAN  ## ângulo em que o giro foi solto; NAN = a volta é de um golpe comum
var _extra_recover := 0.0
var _stopped := 1.0  ## em que ponto do corte a volta começou (aparado, para no meio)


## `in_hand`: espada na mão e livre (sem boost, sem cair). `grounded`: rodas no chão. `held`: ataque seguro.
func step(dt: float, rules: JoustRules, in_hand: bool, grounded: bool, speed: float, held: bool = false) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	for i: int in _spared.keys():
		_spared[i] -= dt
		if _spared[i] <= 0.0:
			_spared.erase(i)
	if not in_hand:
		phase = Phase.IDLE
		time = 0.0
		scraping = false
		charge = maxf(0.0, charge - dt * 0.5)  # guardada, a carga escorre devagar
		return
	time += dt
	match phase:
		Phase.WINDUP:
			if time >= rules.sword_windup:
				phase = Phase.ACTIVE
				time -= rules.sword_windup
		Phase.ACTIVE:
			if time >= rules.sword_active:
				time -= rules.sword_active
				_stopped = 1.0
				if held:
					phase = Phase.SPIN
					turn = time / rules.sword_spin_time
					swing_charge = 0.0
				else:
					phase = Phase.RECOVER
		Phase.SPIN:
			turn += dt / rules.sword_spin_time
			if turn >= 1.0:
				turn -= 1.0
				turns += 1
				_in_row += 1
			tired = _in_row >= rules.sword_spin_turns
			if tired:
				turn = 0.0
			if tired or not held:
				_let_go()
				_extra_recover = rules.sword_spin_rest if tired else 0.0
		Phase.RECOVER:
			if time >= rules.sword_recover + _extra_recover:
				phase = Phase.IDLE
				time = 0.0
				cooldown = rules.sword_cooldown
				_extra_recover = 0.0
	scraping = phase == Phase.IDLE and grounded and speed >= rules.sword_charge_min_speed
	if scraping:
		charge = minf(1.0, charge + dt / maxf(rules.sword_charge_time, 0.01))


func can_swing() -> bool:
	return phase == Phase.IDLE and cooldown <= 0.0


## Começa o golpe. Falso se ainda não pode.
func swing() -> bool:
	if not can_swing():
		return false
	phase = Phase.WINDUP
	time = 0.0
	swing_charge = charge
	charge = 0.0
	parried = false
	tired = false
	_in_row = 0
	_from = NAN
	_spared.clear()
	return true


## A lâmina fere agora?
func is_active() -> bool:
	return phase == Phase.ACTIVE or phase == Phase.SPIN


## A lâmina está na frente do piloto, onde corta as balas? No giro, só em parte da volta, e o machado não
## corta: deitado e girando, ele tapava tudo (ADR-124).
func is_guarding(rules: JoustRules) -> bool:
	return phase == Phase.ACTIVE or (phase == Phase.SPIN and not rules.sword_sweep and turn >= SPIN_FRONT)


## Pode cortar o lutador `i` agora? Uma vez por golpe, ou por volta do giro.
func can_cut(i: int) -> bool:
	return is_active() and not _spared.has(i)


func mark_cut(i: int, rules: JoustRules) -> void:
	_spared[i] = rules.sword_spin_time


## Soltou o giro (ou a aura parou): volta ao repouso de onde a lâmina está.
func _let_go() -> void:
	_from = ANGLE_END + 360.0 * turn
	_stopped = spin_ratio()
	phase = Phase.RECOVER
	time = 0.0


## Onde a varrida está no vaivém do giro: 1 = fim, à direita; 0 = atrás do ombro esquerdo.
func spin_ratio() -> float:
	return 0.5 + 0.5 * cos(turn * TAU)


func is_swinging() -> bool:
	return phase != Phase.IDLE


## 0 a 1 dentro do corte ativo.
func active_ratio(rules: JoustRules) -> float:
	return clampf(time / maxf(rules.sword_active, 0.001), 0.0, 1.0) if phase == Phase.ACTIVE else 0.0


## A aura aparou: o golpe acaba e a mão fica travada mais um tempo.
func parry(rules: JoustRules) -> void:
	if phase == Phase.SPIN:
		_let_go()
	else:
		_stopped = active_ratio(rules)
	parried = true
	phase = Phase.RECOVER
	time = 0.0
	_extra_recover = rules.sword_parried_recover


func damage_mult(rules: JoustRules) -> float:
	if phase == Phase.SPIN:
		return rules.sword_spin_mult
	return lerpf(rules.sword_charge_min_mult, rules.sword_charge_max_mult, swing_charge)


## Zona do corte em quem está em `local`: pelo momento (corte vertical) ou pelo lado (varrida: na frente
## a lâmina passa na altura do capacete; à esquerda vem subindo, no peito; à direita já desce, na moto).
static func zone_at(local: Vector3, ratio: float, rules: JoustRules) -> int:
	if not rules.sword_sweep:
		return zone_for(ratio)
	var yaw := yaw_of(local)
	if absf(yaw) <= SWEEP_FRONT:
		return HitZones.Zone.HELMET
	return HitZones.Zone.CHEST if yaw < 0.0 else HitZones.Zone.BIKE


## A mesma coisa para o golpe em curso. No giro da lâmina: desce pela frente como o corte, passa rente
## ao chão (moto) e sobe por trás (peito).
func zone_now(local: Vector3, rules: JoustRules) -> int:
	if phase != Phase.SPIN or rules.sword_sweep:
		return zone_at(local, active_ratio(rules), rules)
	if turn >= SPIN_FRONT:
		return zone_for((turn - SPIN_FRONT) / (1.0 - SPIN_FRONT))
	return HitZones.Zone.BIKE if turn < 0.2 else HitZones.Zone.CHEST


## O golpe já chegou nele? O giro não para: pega em qualquer ponto da volta.
func reaches(local: Vector3, rules: JoustRules) -> bool:
	return phase == Phase.SPIN or swept(local, active_ratio(rules), rules)


## Graus do ponto no plano do chão: 0 = frente, + = direita.
static func yaw_of(local: Vector3) -> float:
	return rad_to_deg(atan2(local.x, -local.z))


## A varrida já chegou no lado em que ele está? (O corte vertical pega a faixa toda.)
static func swept(local: Vector3, ratio: float, rules: JoustRules) -> bool:
	return not rules.sword_sweep or yaw_of(local) <= sweep_yaw(ratio) + SWEEP_LEAD


## Guinada da lâmina no corte: sai pesada e estala na frente.
static func sweep_yaw(ratio: float) -> float:
	return lerpf(SWEEP_BACK, SWEEP_END, pow(clampf(ratio, 0.0, 1.0), 1.3))


## Zona do corte pelo momento em que a lâmina chega: alto, meio, baixo.
static func zone_for(ratio: float) -> int:
	if ratio < 0.34:
		return HitZones.Zone.HELMET
	if ratio < 0.7:
		return HitZones.Zone.CHEST
	return HitZones.Zone.BIKE


## O centro (no chão) da moto adversária, no espaço do atacante, está na faixa do corte?
## A lâmina enorme varre um meio-disco vertical à esquerda; `grow` é a ajuda do celular.
static func in_reach(local: Vector3, rules: JoustRules, grow: float = 0.0) -> bool:
	if rules.sword_sweep:
		return Vector2(local.x, local.z).length() <= rules.sword_reach_out + grow \
				and local.z <= SWEEP_BEHIND + grow and absf(local.y) < 3.0
	return local.x <= -rules.sword_reach_in + grow and local.x >= -rules.sword_reach_out - grow \
			and local.z >= -rules.sword_reach_front - grow and local.z <= rules.sword_reach_back + grow \
			and absf(local.y) < 3.0


## Pose da lâmina para o desenho: [mão, direção da lâmina] no espaço da moto.
func blade(rules: JoustRules) -> Array:
	if rules.sword_sweep:
		return _sweep_blade(rules)
	var rest: float = rules.sword_rest_angle
	var a := rest
	var lean := LEAN_REST
	var hand := HAND_REST
	match phase:
		Phase.WINDUP:
			var k := _ease(time / maxf(rules.sword_windup, 0.001))
			a = lerpf(rest, ANGLE_TOP, k)
			lean = lerpf(LEAN_REST, LEAN_SWING, k)
			hand = HAND_REST.lerp(hand_at(a), smoothstep(0.0, 0.6, k))
		Phase.ACTIVE:
			var k := active_ratio(rules)
			a = lerpf(ANGLE_TOP, ANGLE_END, k * k * (3.0 - 2.0 * k))
			lean = LEAN_SWING
			hand = hand_at(a + 26.0 * sin(PI * k))  # a mão puxa, a lâmina vem atrás e estala no fim
		Phase.SPIN:
			a = ANGLE_END + 360.0 * turn
			lean = LEAN_SWING
			hand = hand_at(a + 16.0 * sin(TAU * turn))
		Phase.RECOVER:
			var k := _ease(time / maxf(rules.sword_recover + _extra_recover, 0.001))
			if is_nan(_from):
				a = lerpf(ANGLE_END, rest, k)
			else:  # segue a volta até o próximo repouso
				a = lerpf(_from, rest + 360.0 * ceilf((_from - rest) / 360.0), k)
			lean = lerpf(LEAN_SWING, LEAN_REST, k)
			hand = hand_at(a).lerp(HAND_REST, smoothstep(0.25, 1.0, k))
	return [hand, _above_ground(hand, dir_at(a, lean), rules.sword_length)]


func _sweep_blade(rules: JoustRules) -> Array:
	var rest := dir_at(rules.sword_rest_angle, LEAN_REST)
	match phase:
		Phase.WINDUP:
			# Arranca para trás de uma vez e ainda estica no fim, tomando impulso. Vai por cima do ombro.
			var t := clampf(time / maxf(rules.sword_windup, 0.001), 0.0, 1.0)
			var k := _ease(minf(1.0, t * 1.7)) * 0.9 + 0.1 * t
			var top := sweep_pose(0.0)
			return [HAND_REST.lerp(top[0], k), rest.slerp(top[1], k)]
		Phase.ACTIVE:
			return sweep_pose(active_ratio(rules))
		Phase.SPIN:
			return sweep_pose(spin_ratio())
		Phase.RECOVER:
			# O peso passa do ponto (ou, aparado, quica de volta) e só depois a arma é puxada para o repouso.
			var t := clampf(time / maxf(rules.sword_recover + _extra_recover, 0.001), 0.0, 1.0)
			var from := sweep_pose(_stopped)
			var over := from
			if parried:
				over = sweep_pose(_stopped * 0.55)
			elif is_nan(_from):
				over = [Vector3(0.32, 0.98, -0.56), sweep_dir(SWEEP_OVER, -24.0)]
			var carry := _ease(t / 0.28)
			var haul := smoothstep(0.24, 1.0, t)
			var hand: Vector3 = (from[0] as Vector3).lerp(over[0], carry).lerp(HAND_REST, haul)
			var dir: Vector3 = (from[1] as Vector3).slerp(over[1], carry)
			# Volta passando pela frente do corpo, erguida, e não por trás da cabeça.
			var lift := sweep_dir(28.0, 48.0)
			return [hand, dir.slerp(lift, smoothstep(0.0, 0.55, haul)).slerp(rest, smoothstep(0.45, 1.0, haul))]
	return [HAND_REST, rest]


## Mão e lâmina em cada ponto da varrida: alta atrás, deitada na frente (na altura das cabeças), baixa à direita.
static func sweep_pose(ratio: float) -> Array:
	var yaw := sweep_yaw(ratio)
	var u := inverse_lerp(SWEEP_BACK, SWEEP_END, yaw)
	var hand := Vector3(-0.62, 1.4, -0.16).lerp(Vector3(-0.22, 1.12, -0.74), smoothstep(0.0, 0.58, u)).lerp(Vector3(0.24, 1.0, -0.62), smoothstep(0.55, 1.0, u))
	return [hand, sweep_dir(yaw, lerpf(lerpf(40.0, 24.0, smoothstep(0.0, 0.5, u)), -14.0, smoothstep(0.55, 1.0, u)))]


static func sweep_dir(yaw_deg: float, pitch_deg: float) -> Vector3:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	return Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


## Direção da lâmina para o ângulo `deg` no plano da esquerda, aberta `lean` para fora.
static func dir_at(deg: float, lean: float) -> Vector3:
	var r := deg_to_rad(deg)
	return Vector3(-lean, -cos(r), sin(r)).normalized()


## A mão no golpe vertical, com o braço apontado para o ângulo `deg`.
static func hand_at(deg: float) -> Vector3:
	return SHOULDER + dir_at(deg, ARM_LEAN) * ARM


## Para onde aponta o cotovelo: para fora no golpe vertical, para baixo na varrida. Nunca na linha do braço.
static func elbow(rules: JoustRules) -> Vector3:
	return Vector3(-0.4, -0.9, 0.2) if rules.sword_sweep else Vector3(-1.0, -0.12, 0.2)


## A ponta nunca afunda no chão: no máximo encosta (é ali que ela raspa).
static func _above_ground(hand: Vector3, d: Vector3, length: float) -> Vector3:
	var min_y := (0.04 - hand.y) / length
	if d.y >= min_y:
		return d
	var flat := Vector2(d.x, d.z)
	var keep := sqrt(maxf(0.0, 1.0 - min_y * min_y))
	flat = flat.normalized() * keep if flat.length() > 0.001 else Vector2(-keep, 0.0)
	return Vector3(flat.x, min_y, flat.y)


## Pontos da lâmina (mão até a ponta) no espaço da moto, para o rastro de luz.
func blade_points(rules: JoustRules) -> PackedVector3Array:
	var b := blade(rules)
	var hand: Vector3 = b[0]
	var d: Vector3 = b[1]
	return PackedVector3Array([hand + d * 0.35, hand + d * rules.sword_length])


static func _ease(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 - (1.0 - t) * (1.0 - t)
