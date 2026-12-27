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
var jump_chance := 0.35
var _ramp_choice := 0  ## 0 = ainda não decidiu nesta aproximação, 1 = vai saltar, −1 = não
var _lane_goal: Variant = null
var _lane_min := -INF
var _leave_inside := false  ## pode passar da borda de dentro (vai para o platô saltar, ADR-62)
var _start_side := 0  ## margem da fenda em que entrou no platô (0 = ainda na pista)

var plan: int = Plan.NONE
var decided := false
var hold := false  ## parado no lugar, sem golpe (O AVESSO mergulhado, ADR-168)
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
## O trem da LINHA ZERO (ADR-164) e o relógio dele; null nos outros mapas.
var train: MetroTrain
var time := 0.0
var _tunnel := -1  ## boca em que vai entrar
var _exit := -1  ## por dentro: a boca por onde vai sair, o nó à frente e o que ficou para trás
var _next := -1
var _last := -1
var _mouth_seen := -1  ## boca para a qual já decidiu
var _wall := -1  ## parede de subir que está à frente ou embaixo (ADR-172)
var _wall_up := false  ## vai subir nela
var _turn_sign := 0  ## curva de volta em andamento: lado da direção (ADR-72)
var _turn_from := 1
var _intent := BikeIntent.new()
var pilot := FloatPilot.new()  ## a moto sem rodas (ADR-182)
var pull := 0  ## sentido em que tem de andar já (a zona do online); 0 = livre


func _init(p_me: BikeSim, p_target: BikeSim, p_rules: JoustRules, seed_value: int = 7) -> void:
	me = p_me
	target = p_target
	rules = p_rules
	rng.seed = seed_value
	_dodge_rng.seed = seed_value * 31 + 5
	_pick_line()


## Distância ao alvo medida ao longo do anel, positiva se ele está à frente no meu sentido.
static func along_distance(from: BikeSim, to: BikeSim) -> float:
	var length := from.track.length()
	var d := wrapf(to.s - from.s, -length * 0.5, length * 0.5)
	return d * from.direction


## O mesmo, pela mira de quem encara (ADR-182): positivo se `to` está à frente dela, ande a moto para onde andar.
static func ahead_of(from: BikeSim, to: BikeSim) -> float:
	return -from.local_of(to).z if from.hover else along_distance(from, to)


## Troca de alvo (vários rivais no anel, ADR-29). Um alvo novo recomeça o encontro.
func set_target(p_target: BikeSim, p_lance: LanceState) -> void:
	if p_target == target:
		return
	target = p_target
	target_lance = p_lance
	_reset_encounter()


func head_on() -> bool:
	if me.hover:
		return me.gap_to(target).length() * FACE < ahead_of(me, target)
	return me.direction != target.direction


const FACE := 0.6  ## cosseno: até onde, para os lados da mira, ele está encarando


## m/s com que os dois se aproximam.
func closing() -> float:
	if not me.hover:
		return me.speed + target.speed
	var gap := me.gap_to(target)
	return (me.course() - target.course()).dot(gap) / maxf(gap.length(), 0.1)


func armed() -> bool:
	return gun != null and gun.owned


## Acabou o encontro: no próximo escolhe tudo de novo.
func release() -> void:
	_reset_encounter()


func clear_of_fire(want: float) -> float:
	if is_nan(fire_block_x) or absf(want - fire_block_x) >= 2.6:
		return want
	return fire_block_x + (3.0 if want >= fire_block_x else -3.0)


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
	if me.hover:
		_turn_sign = 0  # não precisa de curva para voltar
		return
	_intent.steer = float(_turn_sign)
	_intent.brake = 1.0 if me.speed > 14.0 else 0.0
	_intent.throttle = 0.6 if me.speed < 9.0 else 0.0
	if me.direction != _turn_from and absf(me.heading) < 0.35:
		_turn_sign = 0


var dodge_chance := 0.0  ## de esquivar quando alguém o segura na mira
var _watched := 0.0
var _dodge_rest := 0.0
var _dodge_rng := RandomNumberGenerator.new()
const WATCH_TIME := 0.45  ## s na mira até notar
const WATCH_RANGE := Vector2(9.0, 75.0)  ## m


## O alvo aponta para mim há tempo bastante, e desta vez eu esquivo?
func watched(dt: float) -> bool:
	_dodge_rest = maxf(0.0, _dodge_rest - dt)
	if dodge_chance <= 0.0 or _dodge_rest > 0.0 or boosting or target == null or not target.hover or me.is_off_track() or me.dash_wait > 0.0:
		_watched = 0.0
		return false
	var to := me.world_position() - target.world_position()
	var far := to.length()
	if far < WATCH_RANGE.x or far > WATCH_RANGE.y or to.normalized().dot(target.aim) < 0.985:
		_watched = 0.0
		return false
	_watched += dt
	if _watched < WATCH_TIME:
		return false
	_watched = 0.0
	_dodge_rest = _dodge_rng.randf_range(2.0, 5.0)
	return _dodge_rng.randf() < dodge_chance


func think(dt: float) -> BikeIntent:
	_intent.dash = false
	pilot.reset()
	_plan(dt)
	if me.hover:
		pilot.fly(me, _intent, dt)
		if not hold and watched(dt):  # está na mira de alguém: às vezes salta de lado
			_intent.steer = pilot.side if me.on_wall() < 0.5 else 0.0
			var there := me.x + me.surface_up().cross(me.aim).dot(me.track.side_at(me.s, me.x)) * -_intent.steer * me.stats.dash_distance
			if absf(there) > me.track.half_width - 1.0:
				_intent.steer = -_intent.steer
			_intent.throttle = 0.0
			_intent.brake = 0.0
			_intent.dash = true
	return _intent


func _plan(dt: float) -> BikeIntent:
	_turn_cooldown = maxf(0.0, _turn_cooldown - dt)
	_intent.throttle = 0.0
	_intent.brake = 0.0
	_intent.steer = 0.0
	lance_down = false
	shield_up = false
	if hold:
		_intent.brake = 1.0
		return _intent
	if me.track.field is NetField and me.mode != BikeSim.Mode.AIR and _drive_paths():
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
	if boosting and me.hover:
		pilot.go = FloatPilot.world(me, me.gap_to(target)).normalized()
		_intent.throttle = 1.0
		return _intent
	if boosting:
		# Berserk: mira o x do alvo e acelera tudo; quem estiver na frente leva o choque.
		_cruise(target.x)
		_intent.throttle = 1.0
		return _intent
	var broken := lance != null and lance.broken
	var ahead := ahead_of(me, target)
	if _ride_wall(ahead):
		return _intent
	if broken:
		# Sem lança: corre rente ao muro externo até o escudeiro; se cruzar com o jogador
		# no caminho, acende a aura perto do contato.
		_cruise(me.track.half_width - 1.5)
		if head_on() and ahead > 0.0:
			if not decided:
				decided = true
				plan = Plan.SHIELD
				_shield_at = rng.randf_range(shield_timing.x, shield_timing.y)
			shield_up = JoustRules.time_to_contact(ahead, closing()) <= _shield_at
		else:
			_reset_encounter()
		return _intent
	if me.hover:
		_intent.throttle = maxf(cruise_ratio, 0.8)
		pilot.duel(self, dt)
		if head_on() and ahead < DUEL_RANGE:
			_fence(JoustRules.time_to_contact(ahead, closing()))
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
	_fence(ttc)
	return _intent


const DUEL_RANGE := 90.0  ## m


## A lança e a aura no encontro: escolhe um plano e o cumpre pelo tempo que falta.
func _fence(ttc: float) -> void:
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


var gun_reach := Vector2.ZERO  ## m: de onde até onde atira
const FLOAT_REST := 0.7  ## s: contornando, ele tem você na mira o tempo todo (ADR-182)
var gun_rest := 0.0  ## s a mais entre um tiro e outro (escopeta)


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
	if gun_reach == Vector2.ZERO:
		gun_reach = Vector2(rules.gun_min_distance, rules.gun_max_distance)
	var ahead := ahead_of(me, target) if target != null else INF
	var in_range := ahead >= gun_reach.x and ahead <= gun_reach.y and (head_on() if me.hover else not me.is_u_turning())
	if head_on() and in_range:
		# De frente a aproximação é rápida. ADR-53: só começa a mirar se o tiro sai com folga
		# antes do contato; mira começada vai até o tiro (o aviso na tela nunca é falso), salvo
		# se o contato ficar a menos de 0,35 s.
		var ttc := JoustRules.time_to_contact(ahead, closing())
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
		_gun_aim = -rng.randf_range(0.15, 0.4) - gun_rest - (FLOAT_REST if me.hover else 0.0)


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


const WALL_CHANCE := 0.5
const WALL_AHEAD := 40.0  ## m

## Parede de subir (ADR-172): às vezes passa por ela, e sempre que o alvo está lá em cima. Só com
## velocidade, e nunca em cima da hora do encontro.
func _ride_wall(ahead: float) -> bool:
	var track := me.track
	if track.walls.is_empty() or not me.climbs:
		return false
	var i := track.wall_index(track.wrap_s(me.s + me.direction * WALL_AHEAD))
	if i < 0:
		i = track.wall_index(me.s)
	if i != _wall:
		_wall = i
		_wall_up = i >= 0 and rng.randf() < WALL_CHANCE
	if i < 0 or me.speed < BikeSim.WALL_SPEED + 3.0:
		return false
	if head_on() and ahead > 0.0 and JoustRules.time_to_contact(ahead, me.speed + target.speed) < 2.2:
		return false
	_wall_up = _wall_up or target.on_wall() > 0.5  # decidiu seguir: vai até o fim do trecho
	if not _wall_up:
		return false
	_cruise(me.track.half_width * 3.0, 14.0)
	_intent.throttle = 1.0
	return true


func _cruise(desired_x: float, side_speed: float = 7.0) -> void:
	if me.hover:
		pilot.travel(me, me.direction, clear_of_fire(desired_x))
		_intent.throttle = cruise_ratio
		return
	var limit := me.track.half_width - 1.2
	if me.climbs and me.speed > BikeSim.WALL_SPEED:
		limit = maxf(limit, me.track.limit_at(me.s) - 1.4)
	var want := desired_x
	# Fogo no caminho (ADR-51): sai da linha pelo lado em que já está.
	if not is_nan(fire_block_x) and absf(want - fire_block_x) < 2.6:
		want = fire_block_x + (3.0 if want >= fire_block_x else -3.0)
	var goal := clampf(want, -INF if _leave_inside else maxf(-limit, _lane_min), limit)
	var error_right := (goal - me.x) * me.direction
	# Velocidade lateral desejada → rumo desejado → direção (sem oscilar perto da linha).
	var lateral_speed := clampf(error_right * 1.6, -side_speed, side_speed)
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
	if me.hover:
		pilot.go = (goal - p).normalized()
		return
	var desired := BikeSim.vector_yaw(goal - p)
	_intent.steer = clampf(wrapf(desired - me.yaw, -PI, PI) * 2.2, -1.0, 1.0)


## Chegando à fenda numa reta da Serra: decide uma vez se salta. Quem salta sai pela borda de
## dentro entre 165 e 25 m antes (a moto rápida só desliza de lado devagar) e entra no platô.
func _update_ramp_plan() -> void:
	_lane_goal = null
	_lane_min = -INF
	_leave_inside = false
	var field := me.track.field
	if field == null or not field.banks:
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


# --- Caminhos por dentro: LINHA ZERO (ADR-164) e a passarela do Brejo (ADR-166) ------------------

const TUNNEL_CHANCE := 0.22  ## de cortar caminho ao passar na boca
const TUNNEL_SPEED := 21.0  ## m/s


## Os túneis e a passarela são atalhos como os do jogador: às vezes entra, e sai por outra boca. Verdadeiro = já dirigiu.
func _drive_paths() -> bool:
	var f := me.track.field as NetField
	if me.mode == BikeSim.Mode.FIELD:
		_drive_tunnel(f)
		return true
	_next = -1
	_exit = -1
	if _dodge_train():
		return true
	if boosting or _turn_sign != 0:
		_tunnel = -1
		return false
	var length := me.track.length()
	for k in f.mouths():
		var ahead := wrapf(f.mouth_s(k) - me.s, -length * 0.5, length * 0.5) * me.direction
		if ahead < -14.0 or ahead > 45.0:
			if _mouth_seen == k:
				_mouth_seen = -1
				_tunnel = -1
			continue
		if _mouth_seen != k:
			_mouth_seen = k
			var rushed := target != null and head_on() and ahead_of(me, target) > 0.0 and ahead_of(me, target) < 60.0
			_tunnel = k if not rushed and not _line_busy(k, f.neighbours(k)[0]) and rng.randf() < TUNNEL_CHANCE else -1
		if _tunnel != k:
			continue
		if ahead > 13.0:
			_cruise(minf(me.track.half_width, 7.0) - 1.5)  # abre a curva
			_hold_speed(lerpf(12.0, 30.0, clampf((ahead - 13.0) / 25.0, 0.0, 1.0)))
		else:
			_aim_at(f.at3(k).move_toward(f.at3(f.neighbours(k)[0]), 12.0), 12.0 if me.track.walled else 10.0)
		return true
	return false


func _drive_tunnel(f: NetField) -> void:
	_turn_sign = 0
	var p := me.field_pos
	var flat := Vector2(p.x, p.z)
	var room := f.room_of(flat)
	var k := train.pass_at(time) if train != null else -1
	if k >= 0 and train.in_line(p, k, 1.5) and train.eta(p, k, time) > -MetroTrain.LENGTH / MetroTrain.SPEED:
		_leave_rail(f, k, room)
		return
	var here := f.links[f.link_at(flat)]
	if _exit < 0 or room < 0 and here != Vector2i(_last, _next) and here != Vector2i(_next, _last):
		_choose_way(f, flat)  # acabou de entrar, ou foi empurrado para outro corredor
	var goal := f.nodes[_next]
	var left := flat.distance_to(goal)
	if left < maxf(4.0, f.rooms[_next] * 0.4) and _next != _exit:
		_last = _next
		_next = f.next_hop(_next, _exit)
		goal = f.nodes[_next]
		left = flat.distance_to(goal)
	if k >= 0:
		# Trem a caminho: não entra na linha dele nem chega na sala por onde ele passa.
		if (_line_busy(_last, _next) or f.rooms[_next] > 0.0 and train.in_line(f.at3(_next), k, 1.0) and left < f.rooms[_next] + 8.0) \
				and not _beats_train(f.at3(_next), k, left, f.rooms[_next]):
			_aim_at(p + me.forward_vector(), 0.0)
			return
	var from := f.nodes[_last]
	var way := (goal - from).normalized()
	var carrot := from + way * ((flat - from).dot(way) + 9.0)
	if _next == _exit:
		if left < 9.0:
			carrot = goal + way * 9.0  # sai reto; a pista vira a moto depois
		_aim_at(Vector3(carrot.x, 0.0, carrot.y), TUNNEL_SPEED if left > 14.0 else 14.0)
		return
	if left < 9.0:
		carrot = goal
	var after := (f.nodes[f.next_hop(_next, _exit)] - goal).normalized()
	_aim_at(Vector3(carrot.x, 0.0, carrot.y), TUNNEL_SPEED if left > 16.0 or way.dot(after) > 0.9 else 13.0)


## De onde está, por qual boca sai (de preferência a do lado do alvo) e por onde começa.
func _choose_way(f: NetField, flat: Vector2) -> void:
	var link := f.links[f.link_at(flat)]
	var ends: Array[int] = [link.x, link.y]
	if f.nodes[ends[1]].distance_to(flat) < f.nodes[ends[0]].distance_to(flat):
		ends.reverse()
	_last = ends[0]  # a ponta por onde entrou
	_next = ends[1]
	var to := Vector2.ZERO
	if target != null:
		var there := target.world_position()
		to = Vector2(there.x, there.z)
	var best := -INF
	for m in f.mouths():
		if m == _last:
			continue
		var score := rng.randf() * 40.0 - f.nodes[m].distance_to(to)
		if score > best:
			best = score
			_exit = m
	if f.room_of(flat) == _last:
		_next = f.next_hop(_last, _exit)  # caiu numa sala
	elif f.next_hop(_next, _exit) == _last:
		_next = _last  # a saída é para o outro lado: volta por este corredor
		_last = ends[1]


## Em cima do trilho com o trem vindo: na sala, vai para o canto; no túnel, para a ponta a que chega antes dele.
func _leave_rail(f: NetField, k: int, room: int) -> void:
	var p := me.field_pos
	_exit = -1
	if room >= 0:
		var w := train.way(k)
		var side := Vector3(-w.z, 0.0, w.x)
		var c := f.at3(room)
		_aim_at(c + side * (f.rooms[room] - 2.0) * (1.0 if (p - c).dot(side) >= 0.0 else -1.0) + me.forward_vector() * 2.0, 24.0)
		return
	var link := f.links[f.link_at(Vector2(p.x, p.z))]
	var best := link.x
	var best_time := -INF
	for n: int in [link.x, link.y]:
		var gap := p.distance_to(f.at3(n)) - f.rooms[n]
		var facing := me.forward_vector().dot((f.at3(n) - p).normalized())
		var spare := train.eta(f.at3(n), k, time) - gap / 28.0 - (0.0 if facing > 0.0 else 1.6)
		if spare > best_time:
			best_time = spare
			best = n
	var goal := f.at3(best)
	if f.rooms[best] <= 0.0:
		var out := (goal - f.at3(f.neighbours(best)[0])).normalized()
		goal += out * 8.0 + Vector3(-out.z, 0.0, out.x) * 14.0 * me.direction * smoothstep(20.0, 6.0, p.distance_to(goal))
	_aim_at(goal, 60.0)


## Chega a `goal` depois que a cauda passou, ou atravessa a sala dele com folga antes do bico?
func _beats_train(goal: Vector3, k: int, left: float, room: float) -> bool:
	var comes := train.eta(goal, k, time)
	var pace := maxf(me.speed, 14.0)
	return comes + MetroTrain.LENGTH / MetroTrain.SPEED + 0.2 < maxf(0.0, left - room) / pace or comes > (left + maxf(room, 8.0)) / pace + 1.0


## O trem vai passar (ou está passando) pelo corredor entre os nós `a` e `b`?
func _line_busy(a: int, b: int) -> bool:
	if train == null:
		return false
	var k := train.pass_at(time)
	if k < 0:
		return false
	for i: int in MetroField.LINE_LINKS[train.line(k)]:
		var l: Vector2i = MetroField.LINKS[i]
		if l == Vector2i(a, b) or l == Vector2i(b, a):
			return true
	return false


## No corredor, chegando ao cruzamento com o trem a caminho: para antes, ou passa se dá tempo.
func _dodge_train() -> bool:
	var k := train.pass_at(time) if train != null else -1
	if k < 0:
		return false
	var length := me.track.length()
	var f := me.track.field as NetField
	for mouth: int in MetroField.LINES[train.line(k)]:
		var cross_s := f.mouth_s(mouth)
		var ahead := wrapf(cross_s - me.s, -length * 0.5, length * 0.5) * me.direction
		var comes := train.eta(me.track.to_world(cross_s, 0.0), k, time)
		var ends := comes + MetroTrain.LENGTH / MetroTrain.SPEED + 0.3
		var room := MetroTrain.HALF + 3.0
		if ends < 0.0 or ahead < -room or ahead > 60.0:
			continue
		if ahead < room - 1.0 or (ahead + room) / maxf(me.speed, 6.0) < comes - 0.6:
			if ahead < room + 2.0:
				_turn_sign = 0
				_cruise(me.x)
				_intent.throttle = 1.0
				return true
			continue  # passa antes dele com folga
		if (ahead - room) / maxf(me.speed, 1.0) > ends:
			continue  # quando chegar, ele já passou
		var stop := ahead - room - 5.0
		if me.speed * me.speed / (2.0 * me.stats.brake_deceleration) > stop - 6.0 or stop < 3.0:
			_turn_sign = 0
			_cruise(me.x)
			_intent.throttle = 0.0
			_intent.brake = 1.0
			return true
	return false


## Vira para um ponto do mundo e procura a velocidade `speed`.
func _aim_at(goal: Vector3, speed: float) -> void:
	var way := goal - me.world_position()
	if me.hover:
		pilot.go = way.normalized()
		_intent.throttle = clampf(speed / me.stats.max_speed, 0.0, 1.0)
		return
	var now := BikeSim.vector_yaw(me.forward_vector())
	var off := wrapf(BikeSim.vector_yaw(way) - now, -PI, PI)
	_intent.steer = clampf(off * 2.4, -1.0, 1.0)
	_hold_speed(speed if absf(off) < 0.9 else minf(speed, 11.0))


func _hold_speed(speed: float) -> void:
	_intent.throttle = 1.0 if me.speed < speed else 0.0
	_intent.brake = 1.0 if me.speed > speed + 2.0 or speed <= 0.0 else 0.0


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
	var ahead := ahead_of(me, target)
	if head_on() and ahead > 25.0 and ahead < 90.0 and not _fire_rolled:
		_fire_rolled = true
		if rng.randf() < fire_chance:
			_flame_left = rng.randf_range(0.6, 1.3)
	elif _behind_me(ahead) and _chase_fire_cooldown <= 0.0:
		_chase_fire_cooldown = 2.5
		if rng.randf() < fire_chance:
			_flame_left = 0.9


## O alvo vem no meu rastro?
func _behind_me(ahead: float) -> bool:
	if me.hover:
		var gap := me.gap_to(target)
		return me.speed > 8.0 and gap.length() < 30.0 and gap.normalized().dot(me.course().normalized()) < -0.8
	return not head_on() and ahead < -3.0 and ahead > -30.0 and absf(target.x - me.x) < 3.0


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
