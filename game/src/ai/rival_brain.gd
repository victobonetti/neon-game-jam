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

## Rastro de fogo (ADR-51). A sessão informa se tem e quanto há no tanque; `fire_block_x` é o x
## de uma chama no caminho (NAN = livre), para desviar.
var fire_owned := false
var fire_fuel := 1.0
var fire_chance := 0.5  ## chance de fechar a linha com fogo num encontro de frente
var flame_now := false
var fire_block_x := NAN
var _flame_left := 0.0
var _fire_rolled := false
var _chase_fire_cooldown := 0.0
## Salto da represa (ADR-52): chance de pegar o desvio em cada aproximação da junção.
var jump_chance := 0.5
var _ramp_choice := 0  ## 0 = ainda não decidiu nesta aproximação, 1 = vai saltar, −1 = não
var _lane_goal: Variant = null
var _lane_min := -INF
var _leave_inside := false  ## pode passar da borda de dentro (vai para o platô saltar, ADR-62)
var _start_side := 0  ## margem da fenda em que entrou no platô (0 = ainda na pista)

var plan: int = Plan.NONE
var decided := false
var hold := false  ## parado no lugar, sem golpe (o Antípoda antes e depois do salto, ADR-115)
var lance_down := false
var shield_up := false
## Boost (ADR-49): sem armas, vai para cima do alvo para atropelar.
var boosting := false
## x (no anel) de uma esfera de boost logo à frente, para desviar até ela; null = nenhuma.
var seek_x: Variant = null

var _line_offset := 0.0
## Distância lateral da passada; NAN = `rules.ideal_distance`. O Blindado usa 0 para atropelar (ADR-68).
var pass_distance := NAN
var _lower_at := 1.0  ## s antes do contato para começar a baixar
var _shield_at := 0.3  ## s antes do contato para acender a aura
var _feinted := false
var _read := false
var _turn_cooldown := 0.0
var _turn_sign := 0  ## curva de volta em andamento: lado da direção (ADR-72)
var _turn_from := 1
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


## Curva para voltar (ADR-72): freia até caber na pista, direção toda, e solta quando já
## anda no outro sentido e quase alinhado.
func _steer_around() -> void:
	_intent.steer = float(_turn_sign)
	_intent.brake = 1.0 if me.speed > 14.0 else 0.0
	_intent.throttle = 0.6 if me.speed < 9.0 else 0.0
	if me.direction != _turn_from and absf(me.heading) < 0.35:
		_turn_sign = 0


func think(dt: float) -> BikeIntent:
	_turn_cooldown = maxf(0.0, _turn_cooldown - dt)
	_intent.throttle = 0.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	lance_down = false
	shield_up = false
	if hold:
		_intent.brake = 1.0
		return _intent
	if me.is_off_track():
		# No platô: vai reto para a crista e acelera tudo; depois do salto, volta para a pista.
		if me.mode == BikeSim.Mode.FIELD:
			_drive_field()
			_intent.throttle = 1.0
		return _intent
	_start_side = 0
	if _turn_sign != 0:
		_steer_around()
		return _intent
	_update_ramp_plan()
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
			# Volta com uma curva de verdade (ADR-72): para o lado com mais pista.
			_turn_sign = 1 if me.x * me.direction < 0.0 else -1
			_turn_from = me.direction
			_turn_cooldown = 3.0
			_steer_around()
			return _intent
		if _lane_goal != null:
			_cruise(_lane_goal)
			_intent.throttle = 1.0
		else:
			_cruise(seek_x if seek_x != null else target.x)
		return _intent
	var ttc := JoustRules.time_to_contact(ahead, me.speed + target.speed)
	if _lane_goal != null and ttc > 1.5:
		_cruise(_lane_goal)  # vai saltar: segura a faixa de dentro até a junção
		_intent.throttle = 1.0
		return _intent
	if seek_x != null and ttc > 2.6:
		_cruise(seek_x)  # esfera de boost no caminho, encontro ainda longe: vai pegar
		return _intent
	if not _feinted and ttc < 1.7 and ttc > 1.0:
		_feinted = true
		if rng.randf() < feint_chance:
			_line_offset = clampf(_line_offset + rng.randf_range(-0.8, 0.8), -1.0, 1.0)
	# De frente: alinha para o alvo passar à minha esquerda (esquerda = −x no meu sentido).
	var gap := rules.ideal_distance if is_nan(pass_distance) else pass_distance
	_cruise(target.x + me.direction * (gap + _line_offset))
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
		# De frente a aproximação é rápida. ADR-53: só começa a mirar se o tiro sai com folga
		# antes do contato; mira começada vai até o tiro (o aviso na tela nunca é falso), salvo
		# se o contato ficar a menos de 0,35 s.
		var ttc := JoustRules.time_to_contact(ahead, me.speed + target.speed)
		var aiming := _gun_aim > 0.0
		in_range = ttc > 0.35 if aiming else ttc > rules.gun_telegraph * gun_telegraph_scale + 0.3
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


## s até o tiro, ou INF se não está mirando (ADR-53: trava da mira).
func gun_time_left() -> float:
	if gun == null or not gun.drawn or _gun_aim <= 0.0:
		return INF
	return maxf(0.0, rules.gun_telegraph * gun_telegraph_scale - _gun_aim)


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
	var want := desired_x
	# Fogo no caminho (ADR-51): sai da linha pelo lado em que já está.
	if not is_nan(fire_block_x) and absf(want - fire_block_x) < 2.6:
		want = fire_block_x + (3.0 if want >= fire_block_x else -3.0)
	var goal := clampf(want, -INF if _leave_inside else maxf(-limit, _lane_min), limit)
	var error_right := (goal - me.x) * me.direction
	# Velocidade lateral desejada → rumo desejado → direção (sem oscilar perto da linha).
	var lateral_speed := clampf(error_right * 1.6, -7.0, 7.0)
	var desired_heading := asin(clampf(lateral_speed / maxf(me.speed, 1.0), -0.9, 0.9))
	_intent.steer = clampf((desired_heading - me.heading) * 5.0, -1.0, 1.0)
	_intent.throttle = 1.0 if me.speed < me.stats.max_speed * cruise_ratio else 0.3


## No platô (ADR-62): quem decidiu saltar mira a fenda de frente, na mesma altura em x (de
## través, o salto mais curto); quem já saltou, ou não quer, mira um ponto da pista à frente.
func _drive_field() -> void:
	var f := me.track.field
	var p := me.field_pos
	var side := f.bank_side(p.x, p.z)
	if _start_side == 0:
		_start_side = side
	var goal: Vector3
	if _ramp_choice > 0 and side == _start_side:
		var gx := clampf(p.x, -me.track.half_width - 10.0, me.track.half_width + 10.0)
		goal = Vector3(gx, 0.0, f.center_z(gx))
	else:
		# Um ponto da pista à frente que não seja atrás de mureta (boca da fenda).
		var ahead := me.s + me.direction * 35.0
		for k in 20:
			if not f.guarded(me.track.wrap_s(ahead)):
				break
			ahead += me.direction * 10.0
		goal = me.track.to_world(ahead, -4.0)
	var desired := BikeSim.vector_yaw(goal - p)
	_intent.steer = clampf(wrapf(desired - me.yaw, -PI, PI) * 2.2, -1.0, 1.0)


## Chegando à fenda numa reta da Serra: decide uma vez se salta. Quem salta sai pela borda de
## dentro entre 165 e 25 m antes (a moto rápida só desliza de lado devagar) e entra no platô.
func _update_ramp_plan() -> void:
	_lane_goal = null
	_lane_min = -INF
	_leave_inside = false
	var field := me.track.field
	if field == null:
		return
	var d := INF
	for side: float in [1.0, -1.0]:
		var at := me.track.project(Vector3(side * me.track.radius, 0.0, field.center_z(side * (me.track.radius - me.track.half_width))))
		var ahead := wrapf(at.x - me.s, -me.track.length() * 0.5, me.track.length() * 0.5) * me.direction
		if ahead > 0.0:
			d = minf(d, ahead)
	if d > 175.0:
		_ramp_choice = 0
		return
	if _ramp_choice == 0:
		# Mais vontade de saltar quando o alvo está longe na pista.
		var far := absf(along_distance(me, target)) > me.track.length() * 0.3 if target != null else false
		_ramp_choice = 1 if rng.randf() < (jump_chance * (1.8 if far else 1.0)) else -1
	if _ramp_choice > 0 and not boosting and d > 25.0 and d < 165.0:
		_lane_goal = -me.track.half_width - 6.0
		_leave_inside = true


## Cego pelo clarão (ADR-142): larga a arma, a aura e o gatilho.
func grope() -> void:
	lance_down = false
	shield_up = false
	fire_now = false
	flame_now = false
	_flame_left = 0.0
	_gun_aim = minf(_gun_aim, 0.0)
	if gun != null:
		gun.drawn = false


## Depois de `think`: rastro de fogo. De frente, um pouco antes do encontro, fecha a própria
## linha (quem vem tem de desviar); com alguém colado atrás na mesma linha, queima o perseguidor.
func update_fire(dt: float) -> void:
	flame_now = false
	_chase_fire_cooldown = maxf(0.0, _chase_fire_cooldown - dt)
	if not fire_owned or boosting or target == null or me.mode == BikeSim.Mode.AIR or me.mode == BikeSim.Mode.FALLEN:
		_flame_left = 0.0
		return
	if _flame_left > 0.0:
		_flame_left -= dt
		flame_now = fire_fuel > 0.0
		return
	if fire_fuel < 0.5:
		return
	var ahead := along_distance(me, target)
	if head_on() and ahead > 25.0 and ahead < 90.0 and not _fire_rolled:
		_fire_rolled = true
		if rng.randf() < fire_chance:
			_flame_left = rng.randf_range(0.6, 1.3)
	elif not head_on() and ahead < -3.0 and ahead > -30.0 and absf(target.x - me.x) < 3.0 and _chase_fire_cooldown <= 0.0:
		_chase_fire_cooldown = 2.5
		if rng.randf() < fire_chance:
			_flame_left = 0.9


func _reset_encounter() -> void:
	_fire_rolled = false
	if decided:
		decided = false
		plan = Plan.NONE
		_feinted = false
		_read = false
		_pick_line()


func _pick_line() -> void:
	_line_offset = rng.randf_range(-line_error, line_error)
