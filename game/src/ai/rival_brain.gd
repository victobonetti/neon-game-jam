class_name RivalBrain
extends RefCounted
## Bot de justa (M2; regras completas da IA ficam para o ADR-25).
## Controlador intercambiável (ADR-12): lê o estado e devolve um BikeIntent, como o jogador,
## mais os dois comandos de combate (ADR-27): baixar a lança e acender a aura.
##
## Ciclo: vem de frente → alinha para passar com o jogador à SUA esquerda, perto da linha
## ideal (às vezes finta e troca de linha) → escolhe um plano: baixar a lança cedo (peito),
## no tempo do capacete, cedo demais (cansa e cai na moto) ou escudo em algum momento →
## cruza → depois de um tempo faz meia-volta. Com a lança quebrada vai ao escudeiro.

enum Plan { NONE, CHEST, HELMET, EARLY, SHIELD }

var me: BikeSim
var target: BikeSim
var rules: JoustRules
var lance: LanceState  ## a própria lança (para saber se quebrou); pode ser null nos testes
var target_lance: LanceState  ## a lança do jogador: lê o telegrafar (baixada cedo = escudo)
var rng := RandomNumberGenerator.new()

## Peso de cada plano no encontro.
var weights := {Plan.CHEST: 0.4, Plan.HELMET: 0.15, Plan.EARLY: 0.1, Plan.SHIELD: 0.25, Plan.NONE: 0.1}
var cruise_ratio := 0.8  ## fração da velocidade máxima na aproximação
var line_error := 0.35  ## m de erro na linha escolhida (habilidade)
var feint_chance := 0.2
var read_chance := 0.5  ## chance de responder com a aura a uma lança baixada cedo
## s antes do contato em que acende a aura (mín, máx). Faixa estreita e curta = apara melhor.
var shield_timing := Vector2(0.08, 0.6)

## Pistoleiro (ADR-46): com a pistola, atira de longe e guarda a lança para perto.
var gun: GunState = null
var gun_spread := 2.5  ## graus de erro
var gun_lead := 0.7  ## quanto adianta a mira no movimento do alvo (0 = mira onde está)
var gun_telegraph_scale := 1.0  ## < 1 = laser mais curto (mais difícil de reagir)
var fire_now := false  ## atirar neste tick
var _gun_aim := 0.0  ## s mirando com o laser; negativo = pausa entre tiros

var plan: int = Plan.NONE
var decided := false
var lance_down := false
var shield_up := false
## Boost (ADR-49): sem armas, vai para cima do alvo para atropelar.
var boosting := false
## x (no anel) de uma esfera de boost logo à frente, para desviar até ela; null = nenhuma.
var seek_x: Variant = null

var _line_offset := 0.0
var _lower_at := 1.0  ## s antes do contato para começar a baixar
var _shield_at := 0.3  ## s antes do contato para acender a aura
var _feinted := false
var _read := false
var _turn_cooldown := 0.0
var _intent := BikeIntent.new()


func _init(p_me: BikeSim, p_target: BikeSim, p_rules: JoustRules, seed_value: int = 7) -> void:
	me = p_me
	target = p_target
	rules = p_rules
	rng.seed = seed_value
	_pick_line()


## Distância ao alvo medida ao longo do anel, positiva se ele está à frente no meu sentido.
static func along_distance(from: BikeSim, to: BikeSim) -> float:
	var length := from.track.length()
	var d := wrapf(to.s - from.s, -length * 0.5, length * 0.5)
	return d * from.direction


## Troca de alvo (vários rivais no anel, ADR-29). Um alvo novo recomeça o encontro.
func set_target(p_target: BikeSim, p_lance: LanceState) -> void:
	if p_target == target:
		return
	target = p_target
	target_lance = p_lance
	_reset_encounter()


func head_on() -> bool:
	return me.direction != target.direction


## Postura visível agora (para o chevron e testes).
func stance() -> int:
	if shield_up:
		return EncounterResolver.Stance.SHIELD
	if lance_down:
		return EncounterResolver.Stance.ATTACK
	return EncounterResolver.Stance.NONE


func think(dt: float) -> BikeIntent:
	_turn_cooldown = maxf(0.0, _turn_cooldown - dt)
	_intent.throttle = 0.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	lance_down = false
	shield_up = false
	if me.is_u_turning():
		return _intent
	if boosting:
		# Berserk: mira o x do alvo e acelera tudo; quem estiver na frente leva o choque.
		_cruise(target.x)
		_intent.throttle = 1.0
		return _intent
	var broken := lance != null and lance.broken
	var ahead := along_distance(me, target)
	if broken:
		# Sem lança: corre rente ao muro externo até o escudeiro; se cruzar com o jogador
		# no caminho, acende a aura perto do contato.
		_cruise(me.track.half_width - 1.5)
		if head_on() and ahead > 0.0:
			if not decided:
				decided = true
				plan = Plan.SHIELD
				_shield_at = rng.randf_range(shield_timing.x, shield_timing.y)
			shield_up = JoustRules.time_to_contact(ahead, me.speed + target.speed) <= _shield_at
		else:
			_reset_encounter()
		return _intent
	if not head_on() or ahead < -2.0:
		# Mesmo sentido, ou já cruzou: segue e dá meia-volta para o próximo encontro.
		_reset_encounter()
		if _turn_cooldown <= 0.0 and me.speed > 8.0 and (not head_on() or ahead < -25.0):
			_intent.brake = 1.0
			_intent.steer = 1.0 if rng.randf() < 0.5 else -1.0
			_turn_cooldown = 3.0
			return _intent
		_cruise(seek_x if seek_x != null else target.x)
		return _intent
	var ttc := JoustRules.time_to_contact(ahead, me.speed + target.speed)
	if seek_x != null and ttc > 2.6:
		_cruise(seek_x)  # esfera de boost no caminho, encontro ainda longe: vai pegar
		return _intent
	if not _feinted and ttc < 1.7 and ttc > 1.0:
		_feinted = true
		if rng.randf() < feint_chance:
			_line_offset = clampf(_line_offset + rng.randf_range(-0.8, 0.8), -1.0, 1.0)
	# De frente: alinha para o alvo passar à minha esquerda (esquerda = −x no meu sentido).
	_cruise(target.x + me.direction * (rules.ideal_distance + _line_offset))
	if not decided and ttc <= 3.2:
		_decide()
	# Lê o jogador (ADR-17: telegrafar honesto): lança já baixada a 1,2-1,5 s do contato pede a
	# aura. Baixar mais tarde não dá tempo de reagir.
	if not _read and ttc < 1.5 and ttc > 1.2:
		_read = true
		if target_lance != null and target_lance.is_lowered() and rng.randf() < read_chance:
			plan = Plan.SHIELD
	match plan:
		Plan.CHEST, Plan.HELMET, Plan.EARLY:
			lance_down = ttc <= _lower_at
		Plan.SHIELD:
			shield_up = ttc <= _shield_at
	return _intent


## Depois de `think`: de longe, com o alvo à frente, saca a pistola, mira com o laser por
## `gun_telegraph` s e atira; de perto (ou dando meia-volta) guarda e volta para a lança.
func update_gun(dt: float) -> void:
	fire_now = false
	if boosting and gun != null:
		gun.drawn = false
		_gun_aim = 0.0
		return
	if gun == null or not gun.owned:
		return
	gun.step(dt, rules)
	var ahead := along_distance(me, target) if target != null else INF
	var in_range := ahead >= rules.gun_min_distance and ahead <= rules.gun_max_distance and not me.is_u_turning()
	if head_on() and in_range:
		# De frente a aproximação é rápida: atira até ~0,8 s do contato e então troca para a lança.
		in_range = JoustRules.time_to_contact(ahead, me.speed + target.speed) > 0.8
	if not in_range:
		gun.drawn = false
		_gun_aim = 0.0
		return
	gun.drawn = true
	lance_down = false
	if gun.reload_left > 0.0:
		_gun_aim = minf(_gun_aim, 0.0)
		return
	_gun_aim += dt
	if _gun_aim >= rules.gun_telegraph * gun_telegraph_scale:
		fire_now = gun.fire(rules)
		_gun_aim = -rng.randf_range(0.15, 0.4)


## 0 a 1: quanto falta para o tiro (laser na tela). 0 = não está mirando.
func gun_aim_ratio() -> float:
	if gun == null or not gun.drawn or _gun_aim <= 0.0:
		return 0.0
	return clampf(_gun_aim / (rules.gun_telegraph * gun_telegraph_scale), 0.0, 1.0)


func _decide() -> void:
	decided = true
	plan = _roll_plan()
	match plan:
		Plan.CHEST:
			_lower_at = rng.randf_range(0.75, 1.4)
		Plan.HELMET:
			_lower_at = rng.randf_range(0.36, 0.45)
		Plan.EARLY:
			_lower_at = rng.randf_range(2.4, 3.1)
	# A aura dura pouco (ADR-42): cedo demais ela apaga antes do contato e o golpe entra;
	# no tempo, aparada comum ou perfeita.
	_shield_at = rng.randf_range(shield_timing.x, shield_timing.y)


func _roll_plan() -> int:
	var total := 0.0
	for w: float in weights.values():
		total += w
	var roll := rng.randf() * total
	for key: int in weights:
		roll -= float(weights[key])
		if roll <= 0.0:
			return key
	return Plan.NONE


func _cruise(desired_x: float) -> void:
	var limit := me.track.half_width - 1.2
	var goal := clampf(desired_x, -limit, limit)
	var error_right := (goal - me.x) * me.direction
	# Velocidade lateral desejada → rumo desejado → direção (sem oscilar perto da linha).
	var lateral_speed := clampf(error_right * 1.6, -7.0, 7.0)
	var desired_heading := asin(clampf(lateral_speed / maxf(me.speed, 1.0), -0.9, 0.9))
	_intent.steer = clampf((desired_heading - me.heading) * 5.0, -1.0, 1.0)
	_intent.throttle = 1.0 if me.speed < me.stats.max_speed * cruise_ratio else 0.3


func _reset_encounter() -> void:
	if decided:
		decided = false
		plan = Plan.NONE
		_feinted = false
		_read = false
		_pick_line()


func _pick_line() -> void:
	_line_offset = rng.randf_range(-line_error, line_error)
