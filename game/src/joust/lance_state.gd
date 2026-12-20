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
var aim_pitch := 0.0  ## rad: correção vertical (altura escolhida + ímã), já suavizada (ADR-31)
var magnet := 0.0  ## força do ímã na ponta: 0 longe, 1 na reta final, mais na câmera lenta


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
	c.aim_pitch = aim_pitch
	c.magnet = magnet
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
	shake *= 1.0 - rules.magnet_wobble_damping * clampf(magnet, 0.0, 1.0)
	var pitch := raised - droop + sin(time * 9.3) * shake + sin(time * 23.1) * shake * 0.4
	var yaw := sin(time * 7.7 + 1.1) * shake * 0.7
	return Vector2(deg_to_rad(pitch), deg_to_rad(yaw))


## Direção nivelada da lança no espaço da moto: da mão até o peito de um rival na linha ideal.
static func level_direction(rules: JoustRules) -> Vector3:
	var dx := -rules.ideal_distance - HAND.x
	var dy := CHEST_HEIGHT - HAND.y
	var dz := sqrt(maxf(0.01, rules.lance_length * rules.lance_length - dx * dx - dy * dy))
	return Vector3(dx, dy, -dz).normalized()


## Altura-alvo (m, no espaço do rival) para a escolha do piloto: −1 moto, 0 peito, +1 capacete.
## A escolha encaixa em três faixas: o polegar não precisa ser preciso (ADR-31).
static func target_height(choice: float, rules: JoustRules) -> float:
	if choice > 0.4:
		return rules.aim_helmet_height
	if choice < -0.4:
		return rules.aim_bike_height
	return CHEST_HEIGHT


## Mira da lança (ADR-27 revisado pelo ADR-31). Gira a lança para que a ponta passe pela zona
## escolhida (`choice`: −1 moto, 0 peito, +1 capacete) do alvo que vem de frente.
## `lateral_left`: a quantos m à esquerda ele vai passar (medido no anel), ou null.
## `strength`: força do ímã (0 longe, 1 na reta final, mais na câmera lenta); limita a correção
## lateral a `yaw_limit` graus × força, compensa parte do peso da fadiga e amortece o tremor.
## `vertical` = false mantém a altura nivelada (bot: mira pelo tempo de descida).
## `side` (−1..1): Q/E ou analógico direito, ponta para a esquerda/direita (ADR-33).
## `own_roll` e `target_lean` (rad, positivo = inclinado para a própria direita): a moto de quem
## ataca leva a lança junto quando inclina, e o rival inclinado desloca o peito para o lado.
func aim(lateral_left: Variant, choice: float, strength: float, yaw_limit: float, rules: JoustRules, dt: float,
		vertical: bool = true, own_roll: float = 0.0, target_lean: float = 0.0, side: float = 0.0) -> void:
	magnet = strength if lateral_left is float else 0.0
	var yaw_goal := 0.0
	var pitch_goal := 0.0
	if lowered > 0.0 and not broken:
		var lateral: float = float(lateral_left) if lateral_left is float else rules.ideal_distance
		var l := level_direction(rules)
		var height := target_height(choice, rules) if vertical else CHEST_HEIGHT
		# A lança chega na diagonal: mirar o centro faz a haste bater antes no braço do rival,
		# que fica à frente do peito. Mira um palmo mais fundo, para o lado de lá do corpo.
		if lateral_left is float and height > rules.aim_bike_height:
			lateral += signf(lateral) * rules.aim_depth
		# Alvo de pé no anel → espaço da moto inclinada. O rival vem de frente: a direita dele é
		# a nossa esquerda.
		var upright := Vector3(-(lateral + sin(target_lean) * height), cos(target_lean) * height, 0.0)
		var p := Basis(Vector3.FORWARD, -own_roll) * upright
		var tx := p.x - HAND.x
		var ty := p.y - HAND.y
		var tz := -sqrt(maxf(0.01, rules.lance_length * rules.lance_length - tx * tx - ty * ty))
		if lateral_left is float:
			var limit := deg_to_rad(yaw_limit) * clampf(strength, 0.4, 1.5)
			yaw_goal = clampf(atan2(-tx, -tz) - atan2(-l.x, -l.z), -limit, limit)
		if vertical:
			var pitch_of := func(x: float, y: float, z: float) -> float: return atan2(y, Vector2(x, z).length())
			pitch_goal = float(pitch_of.call(tx, ty, tz)) - float(pitch_of.call(l.x, l.y, l.z))
			# O ímã segura parte do peso do braço cansado.
			pitch_goal += deg_to_rad(fatigue_ratio(rules) * rules.lance_max_droop) * rules.magnet_droop_compensation * clampf(magnet, 0.0, 1.5)
			var vlimit := deg_to_rad(rules.aim_pitch_limit)
			pitch_goal = clampf(pitch_goal, -vlimit, vlimit)
		# Q/E (ADR-33): o piloto empurra a ponta para os lados, por cima do ímã. Yaw positivo = esquerda.
		yaw_goal -= deg_to_rad(rules.aim_side_range) * clampf(side, -1.0, 1.0)
		yaw_goal *= lowered
		pitch_goal *= lowered
	var rate := 6.0 + 4.0 * clampf(magnet, 0.0, 1.5)
	assist_yaw = lerpf(assist_yaw, yaw_goal, 1.0 - exp(-rate * dt))
	aim_pitch = lerpf(aim_pitch, pitch_goal, 1.0 - exp(-rate * dt))


## Correção leve do braço do bot (ADR-27): só para os lados, mirando o peito.
func aim_assist(lateral_left: Variant, rules: JoustRules, dt: float) -> void:
	aim(lateral_left, 0.0, 1.0, rules.ai_lance_assist, rules, dt, false)


## Base da lança (−Z = para onde aponta) no espaço da moto, com postura e correção do braço.
func basis(rules: JoustRules, speed_ratio: float) -> Basis:
	var rest := Basis.looking_at(level_direction(rules), Vector3.UP)
	var a := angles(rules, speed_ratio)
	return rest * Basis.from_euler(Vector3(a.x + aim_pitch, a.y + assist_yaw, 0.0))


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
