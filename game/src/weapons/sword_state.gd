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

enum Phase { IDLE, WINDUP, ACTIVE, RECOVER }

## Mão esquerda raspando (repouso) e no alto do golpe.
const HAND_REST := Vector3(-0.45, 0.85, -0.4)
const HAND_SWING := Vector3(-0.6, 1.3, -0.35)
## Ângulo da lâmina no plano vertical da esquerda: 0 = para baixo, 90 = para trás,
## 180 = para cima, 270 = para a frente.
const ANGLE_REST := 288.0  ## raspando: para a frente e para baixo, a ponta no chão
const ANGLE_TOP := 150.0  ## fim do preparo: passou por cima, atrás do ombro
const ANGLE_END := 292.0  ## fim do corte: na frente, um pouco para baixo
const LEAN_REST := 0.5  ## quanto a lâmina abre para fora (x) em repouso
const LEAN_SWING := 0.72  ## e no golpe: o corte passa a ~2,3 m, na linha do rival

var phase := Phase.IDLE
var time := 0.0  ## s na fase atual
var cooldown := 0.0
var charge := 0.0  ## 0 a 1
var swing_charge := 0.0  ## carga travada no começo do golpe (o dano usa esta)
var scraping := false  ## a ponta está raspando no chão agora (faíscas, rastro no chão)
var parried := false  ## este golpe foi aparado
var struck: Array[int] = []  ## índices já cortados neste golpe
var _extra_recover := 0.0


## `in_hand`: espada na mão e livre (sem boost, sem cair). `grounded`: rodas no chão.
func step(dt: float, rules: JoustRules, in_hand: bool, grounded: bool, speed: float, charge_scale: float = 1.0) -> void:
	cooldown = maxf(0.0, cooldown - dt)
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
				phase = Phase.RECOVER
				time -= rules.sword_active
		Phase.RECOVER:
			if time >= rules.sword_recover + _extra_recover:
				phase = Phase.IDLE
				time = 0.0
				cooldown = rules.sword_cooldown
				_extra_recover = 0.0
	scraping = phase == Phase.IDLE and grounded and speed >= rules.sword_charge_min_speed
	if scraping:
		charge = minf(1.0, charge + dt * charge_scale / maxf(rules.sword_charge_time, 0.01))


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
	struck.clear()
	return true


func is_active() -> bool:
	return phase == Phase.ACTIVE


func is_swinging() -> bool:
	return phase != Phase.IDLE


## 0 a 1 dentro do corte ativo.
func active_ratio(rules: JoustRules) -> float:
	return clampf(time / maxf(rules.sword_active, 0.001), 0.0, 1.0) if phase == Phase.ACTIVE else 0.0


## A aura aparou: o golpe acaba e a mão fica travada mais um tempo.
func parry(rules: JoustRules) -> void:
	parried = true
	phase = Phase.RECOVER
	time = 0.0
	_extra_recover = rules.sword_parried_recover


func damage_mult(rules: JoustRules) -> float:
	return lerpf(rules.sword_charge_min_mult, rules.sword_charge_max_mult, swing_charge)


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
	return local.x <= -rules.sword_reach_in + grow and local.x >= -rules.sword_reach_out - grow \
			and local.z >= -rules.sword_reach_front - grow and local.z <= rules.sword_reach_back + grow \
			and absf(local.y) < 3.0


## Pose da lâmina para o desenho: [mão, direção da lâmina] no espaço da moto.
func blade(rules: JoustRules) -> Array:
	var a := ANGLE_REST
	var lean := LEAN_REST
	var hand := HAND_REST
	match phase:
		Phase.WINDUP:
			var k := _ease(time / maxf(rules.sword_windup, 0.001))
			a = lerpf(ANGLE_REST, ANGLE_TOP, k)
			lean = lerpf(LEAN_REST, LEAN_SWING, k)
			hand = HAND_REST.lerp(HAND_SWING, k)
		Phase.ACTIVE:
			var k := active_ratio(rules)
			a = lerpf(ANGLE_TOP, ANGLE_END, k * k * (3.0 - 2.0 * k))
			lean = LEAN_SWING
			hand = HAND_SWING
		Phase.RECOVER:
			var k := _ease(time / maxf(rules.sword_recover + _extra_recover, 0.001))
			a = lerpf(ANGLE_END, ANGLE_REST, k)
			lean = lerpf(LEAN_SWING, LEAN_REST, k)
			hand = HAND_SWING.lerp(HAND_REST, k)
	return [hand, _above_ground(hand, dir_at(a, lean), rules.sword_length)]


## Direção da lâmina para o ângulo `deg` no plano da esquerda, aberta `lean` para fora.
static func dir_at(deg: float, lean: float) -> Vector3:
	var r := deg_to_rad(deg)
	return Vector3(-lean, -cos(r), sin(r)).normalized()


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
