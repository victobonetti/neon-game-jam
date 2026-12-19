class_name LanceState
extends RefCounted
## Estado físico da lança de um piloto (ADR-27): erguida ↔ nivelada, fadiga, tremor e quebra.
## Puro: quem desenha (bike.gd, rival_model.gd) e quem testa o golpe (referee) leem os ângulos daqui.

## Mão e alvo de referência no espaço da moto (origem no chão, −Z à frente, +X à direita).
const HAND := Vector3(-0.5, 0.9, -0.46)
const CHEST_HEIGHT := 1.22
## Pontos amostrados, em m a partir da ponta (os primeiros, até `scoring_length`, são a ponta).
const SAMPLE_ALONG: Array[float] = [0.0, 0.25, 0.5, 0.8, 1.4, 2.2, 3.0]
const BROKEN_LENGTH := 1.2

var lowered := 0.0  ## 0 = erguida, 1 = nivelada
var fatigue := 0.0  ## s nivelada
var broken := false
var time := 0.0
var shield_time := 0.0  ## s com a aura acesa (para a aparada perfeita)
var shielding := false
var attack_held := false
var assist_yaw := 0.0  ## rad: correção lateral do braço, já limitada


## Cópia para prever o golpe sem mexer no estado real.
func clone() -> LanceState:
	var c := LanceState.new()
	c.lowered = lowered
	c.fatigue = fatigue
	c.broken = broken
	c.time = time
	c.shield_time = shield_time
	c.shielding = shielding
	c.attack_held = attack_held
	c.assist_yaw = assist_yaw
	return c


func break_lance() -> void:
	broken = true


## Lança nova do escudeiro: erguida e descansada.
func rearm() -> void:
	broken = false
	lowered = 0.0
	fatigue = 0.0


func step(attack: bool, shield_held: bool, dt: float, rules: JoustRules) -> void:
	time += dt
	attack_held = attack
	shielding = shield_held
	shield_time = shield_time + dt if shield_held else 0.0
	var wants_down := attack and not shield_held and not broken
	if wants_down:
		lowered = minf(1.0, lowered + dt / rules.lance_lower_time)
	else:
		lowered = maxf(0.0, lowered - dt / rules.lance_raise_time)
	# Cansa nivelada; erguida, o braço descansa rápido (soltar antes do encontro recupera).
	if lowered >= 0.999:
		fatigue = minf(fatigue + dt, rules.lance_fatigue_start + rules.lance_fatigue_span)
	elif lowered < 0.5:
		fatigue = maxf(0.0, fatigue - dt * 6.0)


func is_lowered() -> bool:
	return lowered > 0.5 and not broken


func fatigue_ratio(rules: JoustRules) -> float:
	return clampf((fatigue - rules.lance_fatigue_start) / rules.lance_fatigue_span, 0.0, 1.0)


## Ângulos (rad) relativos à linha nivelada: x = arfagem (positivo = ponta para cima), y = guinada.
func angles(rules: JoustRules, speed_ratio: float) -> Vector2:
	var tired := fatigue_ratio(rules)
	var raised := (1.0 - _ease(lowered)) * rules.lance_raised_angle
	var droop := tired * rules.lance_max_droop
	var shake := rules.lance_wobble * (0.4 + tired * 3.0 + speed_ratio * 0.6) * lowered
	var pitch := raised - droop + sin(time * 9.3) * shake + sin(time * 23.1) * shake * 0.4
	var yaw := sin(time * 7.7 + 1.1) * shake * 0.7
	return Vector2(deg_to_rad(pitch), deg_to_rad(yaw))


## Direção nivelada da lança no espaço da moto: da mão até o peito de um rival na linha ideal.
static func level_direction(rules: JoustRules) -> Vector3:
	var dx := -rules.ideal_distance - HAND.x
	var dy := CHEST_HEIGHT - HAND.y
	var dz := sqrt(maxf(0.01, rules.lance_length * rules.lance_length - dx * dx - dy * dy))
	return Vector3(dx, dy, -dz).normalized()


## Correção leve do braço (ADR-27): gira a lança no máximo `lance_assist` graus para o peito
## do alvo que vem de frente. `lateral_left`: a quantos m à esquerda ele vai passar (medido no
## anel, não no espaço local: na curva um rival distante parece estar de lado), ou null.
## Só age com a lança descendo.
func aim_assist(lateral_left: Variant, rules: JoustRules, dt: float) -> void:
	var goal := 0.0
	if lateral_left is float and lowered > 0.0 and not broken:
		# Só o desvio lateral importa: o alvo vem de frente até a ponta. Compara onde a ponta
		# nivelada passa com onde o alvo vai passar, no plano da ponta.
		var l := level_direction(rules)
		var t := Vector3(-float(lateral_left) - HAND.x, 0.0, l.z * rules.lance_length)
		var limit := deg_to_rad(rules.lance_assist)
		goal = clampf(atan2(-t.x, -t.z) - atan2(-l.x, -l.z), -limit, limit) * lowered
	assist_yaw = lerpf(assist_yaw, goal, 1.0 - exp(-6.0 * dt))


## Base da lança (−Z = para onde aponta) no espaço da moto, com postura e correção do braço.
func basis(rules: JoustRules, speed_ratio: float) -> Basis:
	var rest := Basis.looking_at(level_direction(rules), Vector3.UP)
	var a := angles(rules, speed_ratio)
	return rest * Basis.from_euler(Vector3(a.x, a.y + assist_yaw, 0.0))


## Pontos da lança no espaço da moto, da ponta para trás: [ponta, …, início da haste].
## Com a lança quebrada sobra só o toco (um ponto, que conta como haste).
func sample_points(rules: JoustRules, speed_ratio: float) -> PackedVector3Array:
	var forward := -basis(rules, speed_ratio).z
	var points := PackedVector3Array()
	if broken:
		points.append(HAND + forward * BROKEN_LENGTH)
		return points
	for along: float in SAMPLE_ALONG:
		points.append(HAND + forward * (rules.lance_length - along))
	return points


## Índice da amostra conta como ponta?
func is_tip_sample(index: int, rules: JoustRules) -> bool:
	return not broken and SAMPLE_ALONG[index] <= rules.scoring_length


static func _ease(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)
