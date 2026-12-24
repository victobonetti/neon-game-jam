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
var cracks := 0  ## golpes no peito que ela já aguentou (ADR-106)
var time := 0.0
var shield_time := 0.0  ## s com a aura acesa (para a aparada perfeita)
var shielding := false
## ADR-42: a aura é um pulso. Apertar acende por `shield_duration`; segurar não estende.
## Depois ela recarrega por `shield_cooldown` antes de poder acender de novo.
var shield_cooldown := 0.0
var shield_cooldown_scale := 1.0  ## melhoria "aura ligeira" (ADR-45)
var shield_bonus := 0.0  ## s a mais de aura acesa (AURA LONGA, ADR-73)
var guard_lock := 0.0  ## s sem poder acender a aura (PULSO, ADR-97)
var holstered := false  ## no coldre: a pistola está na mão (ADR-46); não baixa nem golpeia
var _shield_was_held := false
## ADR-43: a aparada é um golpe da lança para cima e para dentro, como quem rebate a lança do
## outro. s desde o aperto; < 0 = parada. Só visual: não muda o golpe nem a mira.
const PARRY_ANIM := 0.5
const PARRY_RISE := 0.06  ## s até o alto: rápido, um tapa
const PARRY_HOLD := 0.2  ## s em que segura lá em cima
var parry_anim := -1.0
var attack_held := false
var assist_yaw := 0.0  ## rad: correção lateral do braço, já limitada
var aim_pitch := 0.0  ## rad: correção vertical (altura escolhida + ímã), já suavizada (ADR-31)
var magnet := 0.0  ## força do ímã na ponta: 0 longe, 1 na reta final, mais na câmera lenta
## Mira livre (ADR-34): a lança aponta para `free_dir` (espaço da moto), sem ímã.
var free_aim := false
var free_dir := Vector3.FORWARD
var thrust := 0.0  ## m que a estocada leva a lança à frente
var thrust_time := -1.0  ## s desde o início da estocada; < 0 = parada


## Cópia para prever o golpe sem mexer no estado real.
func clone() -> LanceState:
	var c := LanceState.new()
	c.lowered = lowered
	c.fatigue = fatigue
	c.broken = broken
	c.time = time
	c.shield_time = shield_time
	c.shielding = shielding
	c.shield_cooldown = shield_cooldown
	c.shield_cooldown_scale = shield_cooldown_scale
	c.shield_bonus = shield_bonus
	c.guard_lock = guard_lock
	c.holstered = holstered
	c._shield_was_held = _shield_was_held
	c.parry_anim = parry_anim
	c.attack_held = attack_held
	c.assist_yaw = assist_yaw
	c.aim_pitch = aim_pitch
	c.magnet = magnet
	c.free_aim = free_aim
	c.free_dir = free_dir
	c.thrust = thrust
	c.thrust_time = thrust_time
	return c


func break_lance() -> void:
	broken = true
	cracks = 0


## Lança nova do escudeiro: erguida e descansada.
func rearm() -> void:
	broken = false
	cracks = 0
	lowered = 0.0
	fatigue = 0.0


## `shield_dt`: relógio da aura, se diferente de `dt`. O jogador usa o mesmo relógio do braço
## (tempo real na câmera lenta, ADR-43): a janela é sempre curta; a câmera lenta só ajuda a ver.
func step(attack: bool, shield_held: bool, dt: float, rules: JoustRules, shield_dt: float = -1.0) -> void:
	time += dt
	attack_held = attack
	_step_shield(shield_held, dt if shield_dt < 0.0 else shield_dt, rules)
	_step_thrust(dt, rules)
	var thrusting := thrust_time >= 0.0
	var wants_down := (attack or thrusting) and not shielding and not broken and not holstered
	var lower_time := rules.free_lower_time if free_aim else rules.lance_lower_time
	if thrusting:
		lower_time = rules.thrust_out
	if wants_down:
		lowered = minf(1.0, lowered + dt / lower_time)
	else:
		lowered = maxf(0.0, lowered - dt / (rules.free_raise_time if free_aim else rules.lance_raise_time))
	# Cansa nivelada; erguida, o braço descansa rápido (soltar antes do encontro recupera).
	if lowered >= 0.999:
		fatigue = minf(fatigue + dt, rules.lance_fatigue_start + rules.lance_fatigue_span)
	elif lowered < 0.5:
		fatigue = maxf(0.0, fatigue - dt * 6.0)


## O PULSO apaga a aura e não deixa acender por `seconds`.
func drop_guard(seconds: float) -> void:
	guard_lock = maxf(guard_lock, seconds)
	shielding = false
	shield_time = 0.0


func _step_shield(held: bool, dt: float, rules: JoustRules) -> void:
	guard_lock = maxf(0.0, guard_lock - dt)
	var pressed := held and not _shield_was_held
	_shield_was_held = held
	if not shielding:
		shield_cooldown = maxf(0.0, shield_cooldown - dt)
		if pressed and shield_cooldown <= 0.0 and guard_lock <= 0.0:
			shielding = true
			shield_time = 0.0
			parry_anim = 0.0
	if shielding:
		shield_time += dt
		if shield_time >= rules.shield_duration + shield_bonus:
			shielding = false
			shield_time = 0.0
			shield_cooldown = rules.shield_cooldown * shield_cooldown_scale
	if parry_anim >= 0.0:
		parry_anim += dt
		if parry_anim > PARRY_ANIM:
			parry_anim = -1.0


## 0 a 1: quanto a lança está no alto do golpe de aparar (sobe num tapa, segura, volta).
func parry_swing() -> float:
	if parry_anim < 0.0:
		return 0.0
	if parry_anim < PARRY_RISE:
		return sin(parry_anim / PARRY_RISE * PI * 0.5)
	if parry_anim < PARRY_HOLD:
		# Um quique pequeno no alto, como o tranco de bater na lança do outro.
		return 1.0 - 0.08 * sin((parry_anim - PARRY_RISE) / (PARRY_HOLD - PARRY_RISE) * PI)
	return 1.0 - smoothstep(PARRY_HOLD, PARRY_ANIM, parry_anim)


## Rotação extra da lança no golpe de aparar (local da lança): ponta para cima, para dentro
## (por cima da moto) e um giro do punho.
func parry_basis() -> Basis:
	var s := parry_swing()
	if s <= 0.0:
		return Basis.IDENTITY
	return Basis.from_euler(Vector3(deg_to_rad(55.0) * s, deg_to_rad(-28.0) * s, deg_to_rad(-25.0) * s))


## 0 = pronta, 1 = acabou de apagar (para a interface).
func shield_recharge(rules: JoustRules) -> float:
	return clampf(shield_cooldown / maxf(rules.shield_cooldown * shield_cooldown_scale, 0.001), 0.0, 1.0)


## Estocada (ADR-34): a lança dispara à frente, segura um instante e volta. Cansa o braço.
func start_thrust(rules: JoustRules) -> void:
	if broken or thrust_time >= 0.0:
		return
	thrust_time = 0.0
	fatigue = minf(fatigue + rules.thrust_fatigue, rules.lance_fatigue_start + rules.lance_fatigue_span)


func _step_thrust(dt: float, rules: JoustRules) -> void:
	if thrust_time < 0.0:
		thrust = 0.0
		return
	thrust_time += dt
	var t := thrust_time
	if t < rules.thrust_out:
		thrust = rules.thrust_reach * t / rules.thrust_out
	elif t < rules.thrust_out + rules.thrust_hold:
		thrust = rules.thrust_reach
	elif t < rules.thrust_out + rules.thrust_hold + rules.thrust_back:
		thrust = rules.thrust_reach * (1.0 - (t - rules.thrust_out - rules.thrust_hold) / rules.thrust_back)
	else:
		thrust = 0.0
		thrust_time = -1.0
	if broken:
		thrust = 0.0
		thrust_time = -1.0


## Mira livre (ADR-34): `look_from` e `look_dir` (espaço da moto) são o olho e o olhar do piloto.
## A ponta vai para o ponto do olhar a um comprimento de lança da mão, dentro do alcance do braço
## esquerdo; o braço tem peso, então a lança segue com algum atraso.
## `lateral_left` e `strength`: por onde o rival vai passar e a força do ímã (ADR-98). Olhando perto da linha do golpe,
## a ponta encaixa nela, na altura (moto, peito, capacete) mais perto do olhar.
func free_aim_at(look_from: Vector3, look_dir: Vector3, rules: JoustRules, dt: float, lateral_left: Variant = null, strength: float = 0.0) -> void:
	free_aim = true
	magnet = 0.0
	assist_yaw = 0.0
	aim_pitch = 0.0
	var want := free_target(look_from, look_dir, rules)
	if lateral_left is float:
		want = snap_to_line(want, lateral_left, strength, rules)
	free_dir = free_dir.slerp(want, 1.0 - exp(-rules.free_aim_rate * dt)).normalized()


static func snap_to_line(want: Vector3, lateral_left: float, strength: float, rules: JoustRules) -> Vector3:
	var best := want
	var best_angle := deg_to_rad(AimHelp.LANCE_ANGLE)
	for height: float in [rules.aim_bike_height, CHEST_HEIGHT, rules.aim_helmet_height]:
		var lateral := lateral_left + (signf(lateral_left) * rules.aim_depth if height > rules.aim_bike_height else 0.0)
		var x := -lateral - HAND.x
		var y := height - HAND.y
		var line := clamp_reach(Vector3(x, y, -sqrt(maxf(0.01, rules.lance_length * rules.lance_length - x * x - y * y))).normalized(), rules)
		var angle := want.angle_to(line)
		if angle < best_angle:
			best_angle = angle
			best = line
	var near := 1.0 - smoothstep(0.6, 1.0, best_angle / deg_to_rad(AimHelp.LANCE_ANGLE))
	return want.slerp(best, clampf(strength, 0.0, 1.2) * AimHelp.LANCE_PULL * near).normalized()


## Direção da mão até onde o olhar cruza a esfera do comprimento da lança, limitada pelo braço.
static func free_target(look_from: Vector3, look_dir: Vector3, rules: JoustRules) -> Vector3:
	var d := look_dir.normalized()
	var m := look_from - HAND
	var b := d.dot(m)
	var c := m.length_squared() - rules.lance_length * rules.lance_length
	var t := -b + sqrt(maxf(0.0, b * b - c))
	return clamp_reach((m + d * t).normalized(), rules)


## A direção mais perto de `dir` que o braço alcança.
static func clamp_reach(dir: Vector3, rules: JoustRules) -> Vector3:
	var yaw := clampf(atan2(-dir.x, -dir.z), -deg_to_rad(rules.free_yaw_right), deg_to_rad(rules.free_yaw_left))
	var pitch := clampf(asin(clampf(dir.y, -1.0, 1.0)), -deg_to_rad(rules.free_pitch_down), deg_to_rad(rules.free_pitch_up))
	return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))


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
	if not free_aim:
		return rest * Basis.from_euler(Vector3(a.x + aim_pitch, a.y + assist_yaw, 0.0))
	# Mira livre: erguida na postura de sempre; baixando, gira para onde o piloto olha.
	var k := _ease(lowered)
	var raised := deg_to_rad((1.0 - k) * rules.lance_raised_angle)
	var up_pose := rest * Basis.from_euler(Vector3(deg_to_rad(rules.lance_raised_angle), 0.0, 0.0))
	var aimed := Basis.looking_at(free_dir, Vector3.UP) * Basis.from_euler(Vector3(a.x - raised, a.y, 0.0))
	return Basis(up_pose.get_rotation_quaternion().slerp(aimed.get_rotation_quaternion(), k))


## Pontos da lança no espaço da moto, da ponta para trás: [ponta, …, início da haste].
## Com a lança quebrada sobra só o toco (um ponto, que conta como haste).
func sample_points(rules: JoustRules, speed_ratio: float) -> PackedVector3Array:
	var forward := -basis(rules, speed_ratio).z
	var points := PackedVector3Array()
	if broken:
		points.append(HAND + forward * BROKEN_LENGTH)
		return points
	for along: float in SAMPLE_ALONG:
		points.append(HAND + forward * (rules.lance_length + thrust - along))
	return points


## Índice da amostra conta como ponta?
func is_tip_sample(index: int, rules: JoustRules) -> bool:
	return not broken and SAMPLE_ALONG[index] <= rules.scoring_length


static func _ease(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)
