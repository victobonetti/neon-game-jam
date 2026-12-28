class_name BikeSim
extends RefCounted
## Simulação pura da moto em coordenadas do anel (ADR-21). Sem nós e determinística.
##
## Estado: `s`, `x` (ver RingTrack), `speed` ≥ 0, `direction` (+1 ou −1) e
## `heading` (rad; positivo = apontando para a direita do piloto).
## Deslocamento por tick:  ds = direction·v·cos(heading)·dt,  dx = direction·v·sin(heading)·dt.

var stats: BikeStats
var track: RingTrack

var s: float = 0.0
var x: float = 0.0
var speed: float = 0.0
var direction: int = 1
var heading: float = 0.0
var steering: float = 0.0  ## −1 a 1: posição do guidão, atrás do intent (suaviza)
var lean: float = 0.0  ## rad; positivo = inclinada para a direita
var hit_wall: bool = false
var lateral_velocity: float = 0.0  ## m/s de empurrão lateral (colisões e golpes, ADR-27); +x
var stagger: float = 0.0  ## s com a direção sem resposta total
var boost_speed: float = 0.0  ## m/s; > 0 = boost ligado (ADR-48): acelera até ela, sem frear
var boost_accel: float = 30.0
var grip: float = 1.0  ## 0 a 1: aderência do piso (gelo da Serra, ADR-50); < 1 tira direção e freio
## Virar rápido (ADR-74).
var slide := 0.0  ## 0 a 1: derrapando (freio + direção); o visual e o som usam
## A moto sem rodas (ADR-182), de quem joga e dos bots. Falso só nas pesadas e em quem já caiu.
var hover := false
var lift := 0.0  ## m acima do piso
var aim := Vector3.FORWARD  ## mundo, no plano do piso: para onde quem joga olha. WASD é em relação a isto
var nose := 0.0  ## rad: a moto e o piloto em relação a `aim`, + = direita (ADR-184)
var turns_hull := true  ## falso: chefes que sempre encaram, e o espelho de quem joga em outro aparelho
var free_hull := false  ## CÂMERA SOLTA (sandbox, ADR-185): o casco só segue o WASD, e atacar não o vira para a mira
var bursting := false  ## no turbo
var _burst_spent := false  ## acabou a carga: só liga de novo se soltar o botão
var _nose_v := 0.0
var _square := 0.0  ## s que ainda fica de frente para a mira
var rush := 0.0  ## 0 a 1: embalo de quem segura em frente
var surge := 0.0  ## 0 a 1: o que resta do impulso da esquiva para a frente
var dash_wait := 0.0  ## s até ter esquiva de novo
var dodge := 0.0  ## s sem levar nada, no começo da esquiva
var _dash_t := INF
var _dash_dir := Vector3.ZERO  ## zero: ainda não esquivou neste aparelho
var _dash := Vector3.ZERO  ## m/s da esquiva neste passo
var _aim_up := Vector3.UP
var follow := 1.0  ## quanto a moto acompanha sozinha a curva da pista (ADR-175): 0 = reto é reto, 1 = colada
var agility := 1.0  ## SENSIBILIDADE da direção (ADR-125): com que rapidez a moto muda de rumo
var loose := 0.0  ## pneu solto depois da derrapada: 1 = acelera pouco, 0 = tração inteira (ADR-82)
var _slide_turned := 0.0  ## rad girados na derrapada atual
var _align_left := 0.0  ## s de ajuda para alinhar depois de inverter o sentido
var wobble: float = 0.0  ## rad de balanço que decai (somado à inclinação)
var _wobble_time := 0.0

const SIDE_PULL := 0.18  ## s: m/s de deriva por m/s² de puxão lateral na fita torcida (ADR-103)
const SIDE_EASE := 3.0  ## m: perto da borda o puxão lateral some, para não prender a moto nela (ADR-108)
const CLIMB_KEEP := Vector2(6.0, 18.0)  ## m/s: a subida segura menos quem está devagar, e não para ninguém
const BEND_SHARE := 0.15  ## parte da curva que o piloto precisa fazer, nas pistas de traçado livre (ADR-166)
const SCRAPE_KEEP := Vector2(4.0, 14.0)  ## m/s: o mesmo para raspar no muro
const DROP := 7.0  ## m abaixo da fita: caiu dela

## Fora da pista (ADR-52, revisado pelo ADR-62): solta no platô da Serra, no ar ou caída do mapa.
## Parede de subir (ADR-172).
## Aderência de velódromo (ADR-173): a curva aperta a moto contra a parede com v²/R, e o pneu segura o resto.
## Quanto mais rápido, mais em pé ela para; perdendo embalo, desce aos poucos até onde ainda segura.
const WALL_CURVE := 45.0  ## m: raio da conta (menor que o das pistas, para a parede caber no jogo)
const WALL_GRIP := 0.62  ## rad: o que o pneu segura parado
const WALL_SPEED := 25.0  ## m/s: a partir daqui segura até em pé (sai da conta)
const WALL_SINK := Vector3(7.0, 5.0, 7.0)  ## descida: m/s por rad que falta, m/s no máximo, m/s² para chegar lá
const WALL_STEEP := Vector2(0.72, 1.15)  ## rad: onde o piso começa a ser parede, e onde já é
const SOFT_LANDING := 1.8  ## × HARD_LANDING: quem foi arrancado da parede pousa sem se quebrar
enum Mode { TRACK, FIELD, AIR, FALLEN }
const FALL_TIME := 1.3  ## s caindo no abismo antes de voltar para a pista
const RESPAWN_GHOST := 1.6  ## s depois de voltar sem bater em ninguém nem levar golpe (pisca)
const CROOKED := 1.0  ## rad: pousar na pista mais atravessado que isso desequilibra
const HARD_LANDING := 8.0  ## m/s de queda: acima disso o pouso é duro
var mode: int = Mode.TRACK
var yaw := 0.0  ## no platô: rumo no mundo (0 = −z; positivo vira para +x)
var field_pos := Vector3.ZERO
var air_pos := Vector3.ZERO
var air_vel := Vector3.ZERO
var air_time := 0.0
var fall_time := 0.0
var flip_up := Vector3.ZERO  ## virando a própria gravidade (O AVESSO, ADR-168): o "para cima" dele no mergulho; zero = não está
var slip := 0.0  ## rad: o corpo atravessado em relação ao rumo, + = nariz para a direita (o Blindado derrapando, ADR-116)
var brake_scale := 1.0  ## × o freio: quem usou o Pulso para mais depressa (ADR-139)
var pace := 1.0  ## ritmo da moto: < 1 presa no Pulso de alguém (ADR-138)
var ghost := 0.0  ## s de imunidade depois de voltar da queda
var landing_impact := 0.0  ## m/s verticais no último pouso
var respawn := true  ## falso: caída fica caída (moto de piloto já eliminado)
## Último ponto seguro na pista (para onde volta quem cai do mapa).
var safe_s := 0.0
var safe_x := 0.0
var safe_dir := 1
var fall_point := Vector3.ZERO  ## onde caiu (para o efeito)
## O que aconteceu neste passo: &"field_in", &"field_out", &"scrub", &"launch", &"land",
## &"hard_land", &"crooked_land", &"smash", &"fall", &"respawn". Limpo a cada `step`.
var events: Array[StringName] = []
var _last_forward := Vector3.FORWARD
var _surface_vy := 0.0
var climbs := true  ## sobe pelas paredes (o Blindado não)
var _sink := 0.0  ## m/s: descendo da parede por falta de velocidade
var _left_up := Vector3.UP  ## "para cima" de onde a moto decolou: no ar ela se endireita aos poucos
var _from_wall := false  ## o voo começou na parede (explosão)
var _smashed := false  ## já bateu na parede da fenda neste voo
var _air_from_field := false  ## o voo começou no platô (para a mureta segurar do lado certo)

## Direção livre (ADR-72): o rumo não tem limite. Passou de 90° da pista, o sentido inverte
## sozinho e a curva continua; não existe mais meia-volta automática no freio.
const TURNING_ANGLE := 1.0  ## rad: acima disso a moto está "virando" (HUD e IA)


func _init(p_stats: BikeStats, p_track: RingTrack) -> void:
	stats = p_stats
	track = p_track


## A moto aponta muito para o lado da pista: está no meio de uma curva para voltar.
func is_u_turning() -> bool:
	return mode == Mode.TRACK and absf(heading) > TURNING_ANGLE


## Impacto físico (ADR-27): empurrão lateral em +x, balanço, perda de controle e velocidade.
func apply_impact(push_x: float, wobble_amount: float, stagger_time: float, speed_keep: float = 1.0) -> void:
	lateral_velocity += push_x
	wobble = maxf(wobble, wobble_amount)
	stagger = maxf(stagger, stagger_time)
	speed *= speed_keep


## Arrastada `by` metros sem mudar de rumo nem de velocidade (o buraco negro da granada, ADR-152).
func drift(by: Vector3) -> void:
	match mode:
		Mode.TRACK:
			s = track.wrap_s(s + by.dot(track.tangent(s)))
			x = clampf(x + by.dot(track.outward(s)), -track.half_width, track.half_width)
		Mode.FIELD:
			field_pos = track.keep(field_pos, field_pos + Vector3(by.x, 0.0, by.z), stats.wall_margin)
		Mode.AIR:
			air_pos = track.keep(air_pos, air_pos + by, stats.wall_margin)


## "Para cima" da gravidade onde a moto está: o do mundo, menos na fita torcida (ADR-103).
func world_up() -> Vector3:
	if flip_up != Vector3.ZERO:
		return flip_up
	var steep := on_wall()
	if steep > 0.0:
		return Vector3.UP.slerp(track.surface_normal(s, x), steep)  # na parede, o chão é ela
	return track.up_at(s) if track.twisted else Vector3.UP


## Quanto o piso da moto é parede: 0 = chão, 1 = em pé (ADR-172).
func on_wall() -> float:
	if mode != Mode.TRACK or x <= track.wall_from:
		return 0.0
	return smoothstep(WALL_STEEP.x, WALL_STEEP.y, track.wall_angle(s, x)) if track.lift_at(s) > 0.0 else 0.0


## A inclinação em que a moto se segura a `v` m/s (rad).
static func hold_angle(v: float) -> float:
	return minf(PI * 0.5, atan(v * v / (WALL_CURVE * 9.8)) + WALL_GRIP)


func is_off_track() -> bool:
	return mode != Mode.TRACK


## A pista onde o corpo de quem cai agora vai rolar; null = não há piso embaixo.
func tumble_track() -> RingTrack:
	if track.twisted:
		return track if mode != Mode.FALLEN else null
	if track.walled:
		return track
	return null if is_off_track() else track


func step(intent: BikeIntent, dt: float) -> void:
	hit_wall = false
	events.clear()
	if hover:
		_step_dash(intent, dt)
	if hover:
		stagger = maxf(0.0, stagger - dt)
		_carry_aim()
	if stagger > 0.0 and not hover:
		# Desequilibrada: a direção do piloto quase não responde.
		stagger = maxf(0.0, stagger - dt)
		var control := 0.25
		intent = BikeIntent.new(intent.throttle * control, intent.brake, intent.steer * control)
	if grip < 1.0 and not hover:
		# Gelo: o pneu patina; acelerar, frear e virar respondem pouco (a curva fechada não sai).
		intent = BikeIntent.new(intent.throttle * lerpf(0.4, 1.0, grip), intent.brake * grip, intent.steer * grip)
	ghost = maxf(0.0, ghost - dt)
	if mode != Mode.FALLEN:
		dt *= pace
	if flip_up != Vector3.ZERO:
		return  # quem conduz o salto é `flip_to`
	match mode:
		Mode.FIELD:
			if hover:
				_step_float(intent, dt)
			else:
				_step_ride(intent, dt, true)
			_move_field(dt)
			return
		Mode.AIR:
			_step_air(dt)
			return
		Mode.FALLEN:
			_step_fallen(dt)
			return
	safe_s = s
	safe_x = x
	safe_dir = direction
	if hover:
		_step_float(intent, dt)
	else:
		_step_ride(intent, dt)
	_move(dt)


## Direção para onde a moto aponta, no plano horizontal do mundo.
func forward_vector() -> Vector3:
	match mode:
		Mode.FIELD:
			return yaw_vector(yaw)
		Mode.AIR, Mode.FALLEN:
			return _last_forward  # no ar o nariz segue a trajetória aos poucos (`_step_air`)
	var right := track.side_at(s, x) * direction
	return (track.tangent(s) * direction * cos(heading) + right * sin(heading)).normalized()


## Para onde o nariz aponta no visual: no ar ele segue a trajetória (sobe e mergulha).
func visual_forward() -> Vector3:
	if flip_up != Vector3.ZERO:
		return _last_forward
	if hover:
		return aim
	if mode == Mode.AIR and air_vel.length() > 1.0:
		var flat := forward_vector()
		if track.twisted:
			var up := world_up()
			var rise := air_vel.dot(up)
			var tilt := clampf(atan2(rise, (air_vel - up * rise).length()) * 0.8, -0.6, 0.5)
			flat = _flat(flat, up).normalized()
			return (flat * cos(tilt) + up * sin(tilt)).normalized()
		var pitch := clampf(atan2(air_vel.y, Vector2(air_vel.x, air_vel.z).length()) * 0.8, -0.6, 0.5)
		return (flat * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
	return forward_vector()


## Ponto da moto no chão (ou no ar), no mundo.
func world_position() -> Vector3:
	match mode:
		Mode.FIELD:
			return field_pos
		Mode.AIR, Mode.FALLEN:
			return air_pos
	return track.to_world(s, x)


## "Para cima" do piso sob a moto.
func surface_up() -> Vector3:
	match mode:
		Mode.FIELD:
			return track.field.normal(field_pos.x, field_pos.z)
		Mode.AIR, Mode.FALLEN:
			if _left_up != Vector3.UP and mode == Mode.AIR:
				return _left_up.slerp(Vector3.UP, smoothstep(0.0, 0.5, air_time))
			return world_up()
	return track.surface_normal(s, x)


## Rumo no mundo → direção no plano (0 = −z, como `angle_at` da pista).
static func yaw_vector(a: float) -> Vector3:
	return Vector3(sin(a), 0.0, -cos(a))


static func vector_yaw(v: Vector3) -> float:
	return atan2(v.x, -v.z)


## Tira as rodas (ADR-182): anda pelo WASD em relação à mira.
func float_on() -> void:
	hover = true
	lift = stats.hover_lift
	face_forward()


## A mira volta para o sentido em que a moto está na pista (largada, volta de uma queda).
func face_forward() -> void:
	aim = forward_vector()
	nose = 0.0
	_nose_v = 0.0
	_aim_up = surface_up()


## Metros até `other` pela pista: x à frente em +s, y para fora.
func gap_to(other: BikeSim) -> Vector2:
	var length := track.length()
	return Vector2(wrapf(other.s - s, -length * 0.5, length * 0.5), other.x - x)


## Velocidade na pista, nos mesmos eixos (m/s).
func course() -> Vector2:
	return Vector2(cos(heading), sin(heading)) * speed * pace * direction + Vector2(0.0, lateral_velocity)


## Onde `other` vai estar daqui a `wait` s, no espaço da moto (−z = à frente, +x = à direita). Segue a curva da pista.
func local_of(other: BikeSim, wait: float = 0.0) -> Vector3:
	var gap := gap_to(other) + (other.course() - course()) * wait
	var n := Vector2(direction, 0.0)
	if hover:
		n = Vector2(aim.dot(track.tangent(s)), aim.dot(track.side_at(s, x))).normalized()
	return Vector3(gap.dot(Vector2(-n.y, n.x)), 0.0, -gap.dot(n))


## A que distância, para a esquerda da mira, `other` vai passar no ponto mais perto do encontro.
func passes_left(other: BikeSim) -> float:
	var vel := other.course() - course()
	var wait := clampf(-gap_to(other).dot(vel) / vel.length_squared(), 0.0, 1.5) if vel.length() > 4.0 else 0.0
	return -local_of(other, wait).x


## Sentido da pista para onde o corpo está virado.
func facing() -> int:
	return (1 if aim.dot(track.tangent(s)) >= 0.0 else -1) if hover else direction


## Gira a mira (rad, + = esquerda, como o olhar). O casco fica onde estava no mundo.
func turn_aim(by: float) -> void:
	aim = aim.rotated(surface_up(), by).normalized()
	if turns_hull:
		nose = wrapf(nose + by, -PI, PI)


## Vai atacar: a moto volta para a mira num instante e fica assim por um momento (ADR-184).
func square_up() -> void:
	_square = stats.hull_hold


## Atacou agora há pouco?
func attacking() -> bool:
	return _square > 0.0


## A moto e quem está nela, viradas para onde andam. É a pose de quem leva o golpe e a do desenho; `pose` é a de
## quem ataca, sempre na mira.
func hull_pose() -> Transform3D:
	return pose() * Transform3D(Basis(Vector3.UP, -nose), Vector3.ZERO) if hover else pose()


func hull_vector() -> Vector3:
	return aim.rotated(surface_up(), -nose) if hover else visual_forward()


## Para a frente e para os lados a moto vira para onde vai; de ré, só recua. Mola sem balanço: arranca e assenta macio.
func _turn_hull(stick: Vector2, dt: float) -> void:
	_square = maxf(0.0, _square - dt)
	if not turns_hull:
		return
	var goal := clampf(nose, -1.75, 1.75)
	var w := stats.hull_ease
	if free_hull:
		goal = atan2(stick.x, stick.y) if stick.length() > 0.1 else nose
	elif _square > 0.0:
		goal = 0.0
		w = stats.hull_snap
	elif stick.length() > 0.1:
		goal = atan2(stick.x, maxf(stick.y, 0.0)) if absf(stick.x) > 0.05 else 0.0
	var off := wrapf(nose - goal, -PI, PI)
	var pull := _nose_v + w * off
	var fade := exp(-w * dt)
	nose = wrapf(goal + (off + pull * dt) * fade, -PI, PI)
	_nose_v = (_nose_v - w * pull * dt) * fade


## Para onde vai a esquiva. No espelho de outro jogador só dá para ver o rumo em que ele anda.
func dash_way() -> Vector3:
	if dodge > 0.0 and _dash_dir != Vector3.ZERO:
		return _dash_dir
	return forward_vector() if speed > 4.0 else visual_forward()


## 0 a 1: quanto da esquiva já carregou.
func dash_ready() -> float:
	return 1.0 - clampf(dash_wait / stats.dash_wait, 0.0, 1.0)


## A mira é um rumo no mundo: numa parede ou na fita torcida ela dobra junto com o piso.
func _carry_aim() -> void:
	var up := surface_up()
	var same := _aim_up.dot(up)
	if same < 0.99999 and same > -0.99:
		aim = Quaternion(_aim_up, up) * aim
	_aim_up = up
	var flat := aim - up * aim.dot(up)
	aim = flat.normalized() if flat.length() > 0.01 else forward_vector()


## Esquiva (ADR-182): um empurrão curto para o lado do WASD, ou para a frente. No começo nada acerta a moto.
func _step_dash(intent: BikeIntent, dt: float) -> void:
	_step_burst(intent, dt)
	dodge = maxf(0.0, dodge - dt)
	var grounded := mode == Mode.TRACK or mode == Mode.FIELD
	surge = maxf(0.0, surge - dt / stats.surge_time)
	if intent.dash and grounded and dash_wait <= 0.0 and stagger <= 0.0:
		var stick := intent.stick()
		_dash_dir = (aim * stick.y + aim.cross(surface_up()) * stick.x).normalized() if stick.length() > 0.2 else hull_vector() if free_hull else aim
		_dash_t = 0.0
		dash_wait = stats.dash_wait
		dodge = stats.dash_safe
		events.append(&"dash")
		if stick.y > 0.5 or stick.length() <= 0.2 or free_hull:  # para a frente, sai dela embalado
			surge = 1.0
			_go((forward_vector() * speed + _dash_dir * stats.surge_kick).limit_length(maxf(speed, stats.max_speed * (1.0 + stats.surge_top))))
	_dash = Vector3.ZERO
	if _dash_t >= stats.dash_time or not grounded:
		_dash_t = INF
		return
	var before := _dash_ease(_dash_t / stats.dash_time)
	_dash_t += dt
	_dash = _dash_dir * stats.dash_distance * (_dash_ease(_dash_t / stats.dash_time) - before) / dt


## O turbo (ADR-185): segurar o botão gasta a carga da esquiva aos poucos e a moto corre mais, para qualquer lado.
func _step_burst(intent: BikeIntent, dt: float) -> void:
	if not intent.burst:
		_burst_spent = false
	var able := intent.burst and not _burst_spent and stagger <= 0.0 and (mode == Mode.TRACK or mode == Mode.FIELD)
	if able and not bursting:
		able = dash_ready() >= stats.burst_least
		if able:
			events.append(&"burst")
	bursting = able
	if not bursting:
		dash_wait = maxf(0.0, dash_wait - dt)
		return
	dash_wait += dt * stats.dash_wait / stats.burst_time
	if dash_wait >= stats.dash_wait:
		dash_wait = stats.dash_wait
		bursting = false
		_burst_spent = true


## Sai forte e assenta.
static func _dash_ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * (2.0 - k)


## A moto de quem joga (ADR-182): WASD diz para onde ela vai em relação à mira, e o casco vira para lá.
func _step_float(intent: BikeIntent, dt: float) -> void:
	var side := aim.cross(surface_up()).normalized()
	var stick := intent.stick()
	if bursting and stick.length() <= 0.1:  # turbo sem direção: para a frente
		var ahead := hull_vector() if free_hull else aim
		stick = Vector2(ahead.dot(side), ahead.dot(aim))
	var holding := stick.length() > 0.1
	var forth := stick.length() if free_hull else stick.y  # com a câmera solta, todo lado é a frente dela
	var vel := forward_vector() * speed
	var top := stats.max_speed if mode != Mode.FIELD else minf(stats.max_speed, track.field.top_speed())
	rush = move_toward(rush, 1.0 if forth > 0.6 and speed > stats.max_speed * 0.7 else 0.0, dt / (stats.rush_time if forth > 0.6 else 0.6))
	if mode != Mode.FIELD:
		top *= 1.0 + maxf(rush * stats.rush_top, surge * stats.surge_top)
	if bursting:
		top *= 1.0 + stats.burst_top * (0.5 if mode == Mode.FIELD else 1.0)
	var want := (aim * stick.y * (1.0 if stick.y > 0.0 or free_hull else stats.hover_back) + side * stick.x * (1.0 if free_hull else stats.hover_side)) * top
	want = want.limit_length(top)
	var rate := stats.hover_rate * stats.acceleration / 15.0 * lerpf(stats.hover_punch, 1.0, clampf(vel.dot(want) / maxf(want.length_squared(), 0.01), 0.0, 1.0))
	if bursting:
		rate *= stats.burst_punch
	if boost_speed > 0.0:
		want = (want.normalized() if holding else aim) * boost_speed
	elif not holding:
		rate = stats.hover_halt * brake_scale
	rate *= agility * lerpf(0.35, 1.0, grip) * (0.25 if stagger > 0.0 else 1.0)
	var next := vel.lerp(want, 1.0 - exp(-rate * dt))
	if not holding and boost_speed <= 0.0 and next.length() < 0.2:
		next = Vector3.ZERO
	_go(next)
	var across := (want - vel).dot(side) / (top * stats.hover_side)
	_turn_hull(stick, dt)
	steering = lerpf(steering, clampf(_nose_v * 0.12, -0.6, 0.6), 1.0 - exp(-12.0 * dt))
	var tilt := clampf(across * 0.7 + vel.dot(side) / top * 0.35 + _dash.dot(side) * 0.02, -1.0, 1.0)
	tilt *= absf(cos(nose))  # virada para onde vai, ela não deita de lado: acelera
	if free_hull:
		tilt = clampf(_nose_v * 0.22, -1.0, 1.0) * clampf(speed / 25.0, 0.0, 1.0)  # deita para dentro da curva
	lean = lerpf(lean, tilt * stats.hover_lean, 1.0 - exp(-9.0 * dt))


## Põe a velocidade `v` (mundo) no rumo e no sentido da pista.
func _go(v: Vector3) -> void:
	speed = v.length()
	if speed < 0.01:
		return
	if mode == Mode.FIELD:
		yaw = vector_yaw(v)
		return
	var a := atan2(v.dot(track.side_at(s, x)), v.dot(track.tangent(s)))
	if cos(a) * direction < -0.15:  # de través, o sentido não fica trocando
		direction = -direction
	heading = wrapf(a - (0.0 if direction > 0 else PI), -PI, PI)


## Encostou em algo do lado `n`: perde só o que ia contra ele, e escorrega.
func _cut(n: Vector3) -> void:
	var v := forward_vector() * speed
	_go(v - n * maxf(0.0, v.dot(n)))


func _step_ride(intent: BikeIntent, dt: float, free: bool = false) -> void:
	var ratio := clampf(speed / stats.max_speed, 0.0, 1.0)
	var accel := 0.0
	var drift := drift_rate(intent, ratio)
	_update_slide(drift, dt)
	if intent.throttle > 0.0 and speed < stats.max_speed:
		accel += stats.acceleration * intent.throttle * (1.0 - ratio * ratio) * lerpf(1.0, stats.regrip_accel, loose)
	elif intent.throttle <= 0.0:
		accel -= stats.coast_drag * speed
	accel -= stats.brake_deceleration * brake_scale * intent.brake
	if speed > stats.max_speed:
		accel -= stats.overspeed_decay * (speed - stats.max_speed)
	if boost_speed > 0.0:
		accel = maxf(accel, 0.0)  # no boost não freia nem perde embalo
	# Derrapando, o freio só vai até `slide_speed`: a moto gira andando, não para atravessada.
	var least := minf(speed, stats.slide_speed) if drift > 0.0 and intent.brake > 0.0 else 0.0
	speed = maxf(least, speed + accel * dt)
	if boost_speed > 0.0 and speed < boost_speed:
		speed = minf(boost_speed, speed + boost_accel * dt)

	if free:
		_steer_free(intent, dt)
	else:
		_steer_and_lean(intent.steer, ratio, dt, drift)


## No platô (ADR-62) não há pista para seguir: o guidão gira o rumo no mundo, sem limite e sem
## voltar sozinho. A neve deixa a moto virar mais fechado que no asfalto (senão o miolo não cabe
## uma curva), e freio + direção toda ainda gira no lugar.
func _steer_free(intent: BikeIntent, dt: float) -> void:
	var ratio := clampf(speed / SerraField.MAX_SPEED, 0.0, 1.0)
	var input := intent.steer
	var holding := absf(input) > 0.01
	_turn_bars(input, ratio, dt)
	var cap := minf(maxf(speed, 3.0) * tan(stats.max_steer_angle) / stats.wheelbase, lerpf(SerraField.TURN_SLOW, SerraField.TURN_FAST, ratio))
	cap = _with_slide(pivot_cap(cap), drift_rate(intent, ratio))
	yaw = wrapf(yaw + steer_curve(steering) * cap * dt, -PI, PI)
	var target := steering * max_lean_at(speed)
	var rate := _lean_rate(ratio, holding)
	lean = lerpf(lean, target, 1.0 - exp(-rate * dt))


## Guidão, rumo e inclinação dependem da velocidade (curvas do legado, ADR-21 revisão).
## Devagar: guidão rápido, curva fechada, moto quase em pé. Rápido: guidão pesado,
## curva aberta, moto bem inclinada.
func _steer_and_lean(input: float, ratio: float, dt: float, drift: float = 0.0) -> void:
	var holding := absf(input) > 0.01
	_turn_bars(input, ratio, dt)

	var turn_cap := minf(maxf(speed, stats.min_turn_speed) * tan(stats.max_steer_angle) / stats.wheelbase,
			lerpf(stats.turn_rate_slow, stats.turn_rate_fast, pow(ratio, 0.52)))
	turn_cap = _with_slide(pivot_cap(turn_cap), drift)
	if absf(steering) > 0.02:
		heading += steer_curve(steering) * turn_cap * dt
	elif _align_left > 0.0:
		# Acabou de inverter o sentido e soltou a direção: a moto termina de alinhar (ADR-74).
		heading *= exp(-stats.align_rate * follow * dt)
	elif absf(heading) < max_heading():
		# Perto do rumo da pista, solto, a moto se alinha sozinha (como antes). Mais virada que
		# isso, fica para onde o piloto deixou: a direção é livre (ADR-72).
		var back := lerpf(stats.heading_return_slow, stats.heading_return_fast, ratio)
		heading *= exp(-back * follow * dt)
	_wrap_heading()

	var target := steering * maxf(max_lean_at(speed), slide * stats.slide_lean)
	var rate := _lean_rate(ratio, holding)
	lean = lerpf(lean, target, 1.0 - exp(-rate * dt))


func _lean_rate(ratio: float, holding: bool) -> float:
	return lerpf(stats.lean_rate_slow, stats.lean_rate_fast, ratio) if holding else stats.lean_rate_release


func _wrap_heading() -> void:
	if absf(heading) > PI * 0.5:
		# Passou da perpendicular: agora anda no outro sentido da pista. Mesma direção no mundo.
		direction = -direction
		heading = wrapf(heading - signf(heading) * PI, -PI, PI)
		_align_left = stats.align_time


## O guidão anda até o pedido, sem pulo (ADR-84). Voltar ao meio é sempre rápido.
func _turn_bars(input: float, ratio: float, dt: float) -> void:
	var entering := absf(input) > 0.01 and input * steering >= 0.0
	var response := lerpf(stats.steer_response_slow, stats.steer_response_fast, sqrt(ratio)) if entering else stats.steer_release
	steering = move_toward(steering, input, response * dt)


## Quanto da curva o guidão pede: pouco no começo do curso, tudo no fim (ADR-84).
func steer_curve(value: float) -> float:
	return value * lerpf(stats.steer_soft, 1.0, absf(value))


## O cavalo de pau entra junto com a derrapada, em vez de trocar a curva de uma vez (ADR-84).
func _with_slide(cap: float, drift: float) -> float:
	return maxf(cap, lerpf(cap, drift, smoothstep(0.0, 1.0, slide)))


## Inclinação máxima na velocidade dada (legado: freios.gd::bank_max).
func max_lean_at(v: float) -> float:
	var ratio := clampf(v / stats.max_speed, 0.0, 1.0)
	return smoothstep(0.0, 1.0, v) * lerpf(stats.min_lean, stats.max_lean, pow(ratio, stats.lean_speed_curve))


## Devagar, só a direção já gira a moto (ADR-74): `pivot_turn` até `pivot_full_speed`, sumindo aos
## poucos até `pivot_end_speed`. `cap` = a curva normal (rad/s).
func pivot_cap(cap: float) -> float:
	var k := 1.0 - smoothstep(stats.pivot_full_speed, stats.pivot_end_speed, speed)
	return maxf(cap, lerpf(cap, stats.pivot_turn, k))


## Conta a derrapada: quanto girou, e devolve a tração aos poucos na saída (ADR-82): devagar
## enquanto o piloto ainda acerta a direção, mais rápido com a moto reta.
func _update_slide(drift: float, dt: float) -> void:
	_align_left = maxf(0.0, _align_left - dt)
	var sliding := drift > 0.0 and speed > 2.0
	slide = move_toward(slide, 1.0 if sliding else 0.0, dt * stats.slide_rate)
	if sliding:
		_slide_turned += absf(steer_curve(steering)) * _with_slide(0.0, drift) * dt
		loose = maxf(loose, minf(1.0, _slide_turned / stats.regrip_turn))
		return
	_slide_turned = 0.0
	var crooked := absf(steering)
	if mode == Mode.TRACK:
		crooked = maxf(crooked, absf(heading) / stats.max_heading_slow)
	loose = maxf(0.0, loose - dt / stats.regrip_time * lerpf(1.0, stats.regrip_turning, minf(1.0, crooked)))


## Freio + direção: cavalo de pau (ADR-72, ADR-74), mais fechado quanto mais devagar. É assim
## que se volta numa pista estreita, sem giro automático.
func drift_rate(intent: BikeIntent, ratio: float) -> float:
	var amount := clampf(intent.brake, 0.0, 1.0) * clampf(absf(intent.steer), 0.0, 1.0)
	if amount < 0.2:
		return 0.0
	return amount * lerpf(stats.drift_turn_slow, stats.drift_turn_fast, ratio)


## Quanto o piloto pode apontar para os lados agora: menos em alta (deriva lateral contida).
func max_heading() -> float:
	return lerpf(stats.max_heading_slow, stats.max_heading_fast, clampf(speed / stats.max_speed, 0.0, 1.0))


func _move(dt: float) -> void:
	var old_height := track.rise(s, x)
	var bend := track.bend_at(s)
	var s0 := s
	if bend != 0.0:
		# Pista de traçado livre (ADR-166): por dentro a curva é mais curta, e a moto não vira sozinha toda ela.
		s = track.wrap_s(s + direction * speed * cos(heading) * dt / maxf(0.4, 1.0 + bend * x))
		heading = clampf(heading + direction * bend * speed * BEND_SHARE * follow * dt, -PI, PI)
	else:
		s = track.wrap_s(s + direction * speed * cos(heading) * dt)
	s = track.wrap_s(s + _dash.dot(track.tangent(s0)) * dt / maxf(0.4, 1.0 + bend * x))
	_keep_course(s0)
	var new_x := x + direction * speed * sin(heading) * dt + (lateral_velocity + _dash.dot(track.outward(s))) * dt
	lateral_velocity *= exp(-3.0 * dt)
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	if track.twisted:
		# O que sobra da gravidade do mundo (ADR-103): segura na subida, empurra na descida e, na
		# parede, leva devagar para o lado de baixo.
		var pull := track.pull_at(s)
		var along := pull.x * direction * cos(heading)
		var held := smoothstep(CLIMB_KEEP.x, CLIMB_KEEP.y, speed) if along < 0.0 else smoothstep(0.0, 6.0, speed)
		speed = maxf(0.0, speed + along * held * dt)
		var room := track.half_width - stats.wall_margin - x * signf(pull.y)
		new_x += pull.y * SIDE_PULL * smoothstep(0.0, 6.0, speed) * smoothstep(0.0, SIDE_EASE, room) * dt
	var limit := track.half_width - stats.wall_margin
	var top := track.limit_at(s)
	if not climbs:
		limit = minf(limit, track.wall_from)
	elif top > track.half_width:
		new_x = _ride_wall(new_x, top - stats.wall_margin, dt)
		limit = maxf(limit, new_x)
	var inner_open := track.field != null and not track.field.guarded(s)
	if inner_open and new_x < -track.half_width:
		# Borda de dentro aberta (ADR-62): sai da pista para o platô.
		x = new_x
		_enter_field()
		return
	if new_x > limit or (new_x < -limit and not inner_open):
		# Quem vinha rente à borda aberta e chega à mureta é levado para dentro, não teletransportado.
		new_x = minf(-limit, maxf(new_x, x + 5.0 * dt)) if new_x < 0.0 else limit
		hit_wall = true
		lateral_velocity = -lateral_velocity * 0.3  # quica no muro
		if hover:
			_cut(track.side_at(s, x) * signf(new_x))
		elif absf(heading) < max_heading():
			heading = move_toward(heading, 0.0, 7.0 * dt)  # de raspão: alinha com o muro. De bico, raspa e segue virando (ADR-72).
		speed = maxf(0.0, speed - _scrape() * (0.4 if hover else 1.0) * dt)
	x = new_x
	_keep_head_inside()
	# Parede inclinada: subir custa energia; descer devolve com bônus (ADR-16, ADR-21).
	var dh := track.rise(s, x) - old_height
	if not is_zero_approx(dh):
		var factor := 1.0 if dh > 0.0 else stats.descent_bonus
		speed = sqrt(maxf(0.0, speed * speed - 2.0 * stats.gravity * dh * factor))


## Solta, a moto segue reto no mundo e é a pista que vira debaixo dela (ADR-175). Quem vira para dentro da
## curva recebe a curva de graça: o guidão rende tanto quanto rendia com a moto colada. Numa parede em pé
## não há curva a fazer, só o caminho reto em volta dela.
func _keep_course(from: float) -> void:
	if hover and follow > 0.0:
		aim = aim.rotated(surface_up(), track.tangent(from).signed_angle_to(track.tangent(s), surface_up()) * follow * cos(track.wall_angle(s, x)))
	if follow >= 1.0:
		return
	var fwd := track.tangent(from) * cos(heading) + track.outward(from) * sin(heading)
	var turn := wrapf(atan2(fwd.dot(track.outward(s)), fwd.dot(track.tangent(s))) - heading, -PI, PI)
	if turn * steering < 0.0 and not hover:
		turn *= 1.0 - absf(steering)
	heading += turn * (1.0 - follow) * cos(track.wall_angle(s, x))


## Na parede (ADR-173): acima de onde a velocidade segura, desce aos poucos até lá; no alto e no fim do trecho, ela mesma traz a moto.
func _ride_wall(new_x: float, top: float, dt: float) -> float:
	var over := track.wall_angle(s, x) - hold_angle(speed) if x > track.wall_from else 0.0
	_sink = move_toward(_sink, clampf(over * WALL_SINK.x, 0.0, WALL_SINK.y), WALL_SINK.z * dt)
	if x > track.wall_from:
		new_x -= _sink * dt
	if new_x > top:
		new_x = top
		lateral_velocity = minf(lateral_velocity, 0.0)
		if hover:
			_cut(track.side_at(s, x))
		elif absf(heading) < max_heading():
			heading = move_toward(heading, 0.0, 7.0 * dt)
	return new_x


## m/s²: quanto o muro freia. Devagar, quase nada: o atrito nunca vence o acelerador (ADR-108).
func _scrape() -> float:
	return stats.wall_scrape_deceleration * smoothstep(SCRAPE_KEEP.x, SCRAPE_KEEP.y, speed)


## Inclinada contra o muro, a cabeça do piloto passaria através dele (playtest 2026-12-19).
## O muro limita a inclinação: perto dele, a moto só inclina o que cabe (ADR-21 §8).
func _keep_head_inside() -> void:
	if x > 0.0 and climbs and track.lift_at(s) > 0.0:
		return  # ali o muro é piso
	var slope_angle := atan(track.slope(x))  # a parede inclinada tomba a moto para dentro (−x)
	var way := _lean_way()
	if absf(way) < 0.3:
		return
	var tilt := way * lean - slope_angle  # inclinação no mundo, positiva para +x
	var head_x := x + stats.head_height * sin(tilt)
	var limit := track.half_width - stats.head_margin
	if absf(head_x) <= limit or (head_x < 0.0 and track.field != null and not track.field.guarded(s)):
		return
	var room := clampf((signf(head_x) * limit - x) / stats.head_height, -1.0, 1.0)
	lean = clampf((asin(room) + slope_angle) / way, -absf(lean), absf(lean)) if hover else (asin(room) + slope_angle) * way
	hit_wall = true


## Para que lado da pista a moto cai quando inclina para a direita dela.
func _lean_way() -> float:
	return aim.cross(surface_up()).dot(track.outward(s)) if hover else float(direction)


## Posição lateral da cabeça do piloto (para testes e câmera).
func head_x() -> float:
	return x + stats.head_height * sin(_lean_way() * lean - atan(track.slope(x)))


## Balanço atual (rad) para o visual: oscila e decai depois de um impacto.
func wobble_angle() -> float:
	return wobble * sin(_wobble_time * 16.0)


## Posição e orientação da moto no mundo (inclinação + balanço do impacto).
## `lean_override`: inclinação a usar no lugar da simulada (o visual suaviza a dele).
func pose(lean_override: float = NAN) -> Transform3D:
	var forward := visual_forward()
	var up := surface_up()
	if slip != 0.0:
		forward = forward.rotated(up, -slip)
	var look := Basis.looking_at(forward, up)
	var roll := (lean if is_nan(lean_override) else lean_override) + wobble_angle()
	return Transform3D(look.rotated(forward, roll), world_position() + up * lift)


## Pose prevista daqui a `ahead` s, mantendo a linha (previsão do golpe). O rumo de correção
## é ignorado: perto do contato o piloto segura a linha que escolheu.
func pose_ahead(ahead: float) -> Transform3D:
	if mode != Mode.TRACK:
		return pose()  # fora da pista não há previsão de linha
	if hover:
		var there := pose()
		there.origin += (forward_vector() * speed + track.outward(s) * lateral_velocity) * pace * ahead
		return there
	var keep_s := s
	var keep_x := x
	var keep_heading := heading
	s = track.wrap_s(s + direction * speed * pace * cos(heading) * ahead)
	x = clampf(x + lateral_velocity * pace * ahead, -track.half_width, track.limit_at(s))
	heading = 0.0
	var result := pose()
	s = keep_s
	x = keep_x
	heading = keep_heading
	return result




# --- Platô livre, salto da fenda e queda do mapa (ADR-62) ---------------------------------------

## No ar, a mureta da borda de dentro (boca da fenda, túnel) segura dos dois lados: quem saiu
## do platô não pousa na pista atravessando a rocha, e quem saiu da pista não cai no platô.
func _air_guard(dt: float) -> void:
	var f := track.field
	if f == null or air_pos.y > 2.6:
		return
	var t := track.project(air_pos)
	if not f.guarded(t.x):
		return
	var out := track.outward(t.x)
	var edge := -track.half_width
	# A correção é gradual: quem já passou por cima da mureta segue o voo (ADR-90).
	if _air_from_field and t.y > edge - SerraField.WALL_REACH and t.y < edge:
		air_pos -= out * minf(t.y - (edge - SerraField.WALL_REACH), 6.0 * dt)
		air_vel -= out * maxf(0.0, air_vel.dot(out)) * 1.3
		hit_wall = true
	elif not _air_from_field and t.y < edge + stats.wall_margin and t.y > edge - 1.5:
		air_pos += out * minf(edge + stats.wall_margin - t.y, 6.0 * dt)
		air_vel -= out * minf(0.0, air_vel.dot(out)) * 1.3
		hit_wall = true


## No ar, entre muros e teto (ADR-164): bate, perde o embalo contra a parede e cai ali mesmo.
func _air_walls(from: Vector3) -> void:
	var top := track.ceiling - stats.head_height - 0.3
	if air_pos.y > top:
		air_pos.y = top
		air_vel.y = minf(air_vel.y, 0.0)
	var kept := track.keep(from, air_pos, stats.wall_margin)
	if kept.is_equal_approx(air_pos):
		return
	var out := (kept - air_pos).normalized()
	air_pos = kept
	air_vel -= out * minf(0.0, air_vel.dot(out)) * 1.3
	hit_wall = true


## Imune agora: caindo no abismo ou piscando logo depois de voltar.
func untouchable() -> bool:
	return mode == Mode.FALLEN or ghost > 0.0 or dodge > 0.0


func _enter_field() -> void:
	var fwd := forward_vector()
	var p := track.to_world(s, x)
	field_pos = Vector3(p.x, track.field.height(p.x, p.z), p.z)
	yaw = vector_yaw(fwd)
	_last_forward = fwd
	_surface_vy = NAN
	heading = 0.0
	mode = Mode.FIELD
	events.append(&"field_in")


func _move_field(dt: float) -> void:
	var f := track.field
	if speed > f.top_speed() and boost_speed <= 0.0:
		# Neve fofa: acima do limite o pneu afunda e a moto perde embalo.
		speed = move_toward(speed, SerraField.MAX_SPEED, SerraField.SCRUB * dt)
		events.append(&"scrub")
	var fwd := yaw_vector(yaw)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var delta := (fwd * speed + right * lateral_velocity + Vector3(_dash.x, 0.0, _dash.z)) * dt
	lateral_velocity *= exp(-3.0 * dt)
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	var np := field_pos + delta
	if track.walled:
		var kept := f.confine(np, stats.wall_margin)
		if not kept.is_equal_approx(np):
			_scrape_wall((kept - np).normalized(), fwd, dt)
			np = kept
	var t := track.project(np)
	if t.y >= -track.half_width - SerraField.WALL_REACH:
		if f.guarded(t.x) and not track.walled:
			# Mureta na boca da fenda: escorrega ao longo dela.
			var out := track.outward(t.x)
			np = field_pos + delta - out * maxf(0.0, delta.dot(out))
			hit_wall = true
			speed = maxf(0.0, speed - _scrape() * dt)
		elif t.y >= -track.half_width:
			_exit_field(t, fwd)
			return
	if not f.solid(np.x, np.z):
		_take_off(Vector3(np.x, field_pos.y, np.z), fwd)
		return
	var h := f.height(np.x, np.z)
	var vy := (h - field_pos.y) / dt
	var dh := h - field_pos.y
	if not is_zero_approx(dh):
		var factor := 1.0 if dh > 0.0 else stats.descent_bonus
		speed = sqrt(maxf(0.0, speed * speed - 2.0 * stats.gravity * dh * factor))
	field_pos = Vector3(np.x, h, np.z)
	_surface_vy = vy
	_sync_track_coords(field_pos)


## A parede do túnel (ADR-164) segura como o muro da pista: de raspão a moto se alinha; de bico, raspa.
func _scrape_wall(out: Vector3, fwd: Vector3, dt: float) -> void:
	hit_wall = true
	lateral_velocity = -lateral_velocity * 0.3
	speed = maxf(0.0, speed - _scrape() * dt)
	if hover:
		_cut(-out)
		return
	var into := -fwd.dot(out)
	if into > 0.0 and into < 0.7:
		yaw = rotate_toward(yaw, vector_yaw(fwd + out * into), 7.0 * dt)


## Sai do platô na borda de dentro e volta à pista, no mesmo ponto e com o mesmo rumo (ADR-90).
func _exit_field(t: Vector2, fwd: Vector3) -> void:
	s = track.wrap_s(t.x)
	x = clampf(t.y, -track.half_width, track.half_width - stats.wall_margin)
	direction = 1 if fwd.dot(track.tangent(s)) >= 0.0 else -1
	heading = atan2(fwd.dot(track.outward(s) * direction), fwd.dot(track.tangent(s) * direction))
	mode = Mode.TRACK
	events.append(&"field_out")


## Decola com a subida que vinha (a crista da fenda dá o ângulo). Com embalo, o impulso é o que basta
## para chegar à outra margem: o salto não depende mais de acertar a velocidade no olho (ADR-90).
func _take_off(p: Vector3, fwd: Vector3) -> void:
	air_pos = p
	air_vel = fwd * speed + Vector3.UP * (0.0 if is_nan(_surface_vy) else maxf(_surface_vy, -2.0))
	var gap := track.field.gap_ahead(p, fwd)
	if speed >= SerraField.JUMP_SPEED and gap < 24.0:
		air_vel.y = maxf(air_vel.y, minf(8.0, stats.gravity * (gap + 1.5) / speed * 0.5))
	_last_forward = fwd
	mode = Mode.AIR
	air_time = 0.0
	_smashed = false
	_air_from_field = true
	events.append(&"launch")



## Explosão (ADR-55): joga a moto para o ar com `push` (m/s no mundo) somado ao embalo.
## Caindo do mapa não faz nada; no ar soma.
func blast(push: Vector3) -> void:
	if mode == Mode.FALLEN:
		return
	var off := surface_up() * 0.05
	if mode != Mode.AIR:
		_from_wall = on_wall() > 0.3
		push += surface_up() * 4.0 * on_wall()  # arranca da parede
		_left_up = surface_up() if on_wall() > 0.3 else Vector3.UP
		_air_from_field = mode == Mode.FIELD
		air_pos = world_position()
		air_vel = forward_vector() * speed
		_last_forward = forward_vector()
		mode = Mode.AIR
		air_time = 0.0
		_smashed = false
	air_vel += push
	air_pos += off
	if not events.has(&"blast"):
		events.append(&"blast")


## Conduzida de fora (o mergulho d'O AVESSO, ADR-168), passo a passo: o lugar, a frente e o "para cima" de agora.
func flip_to(at: Vector3, forward: Vector3, up: Vector3, velocity: Vector3) -> void:
	mode = Mode.AIR
	air_pos = at
	air_vel = velocity
	flip_up = up.normalized()
	_last_forward = _flat(forward, flip_up).normalized()
	speed = 0.0
	steering = 0.0
	lean = 0.0


## Fim do salto: de pé no andar de destino, virado para `p_direction`.
func flip_land(at_s: float, at_x: float, p_direction: int) -> void:
	flip_up = Vector3.ZERO
	mode = Mode.TRACK
	s = track.wrap_s(at_s)
	x = at_x
	direction = p_direction
	heading = 0.0
	speed = 0.0
	lateral_velocity = 0.0
	safe_s = s
	safe_x = x
	if hover:
		face_forward()


func _step_air(dt: float) -> void:
	air_time += dt
	if track.twisted:
		_step_air_twisted(dt)
		return
	air_vel.y -= stats.gravity * dt
	var from := air_pos
	air_pos += air_vel * dt
	if _from_wall:
		# Quem é arrancado da parede acompanha a curva: reto, a pista fugiria debaixo da moto e ela bateria de volta.
		var turn := track.angle_at(track.project(air_pos).x) - track.angle_at(track.project(from).x)
		air_vel = air_vel.rotated(Vector3.UP, -turn)
		_last_forward = _last_forward.rotated(Vector3.UP, -turn)
	if track.walled:
		_air_walls(from)
	else:
		_air_guard(dt)
	if _touch_wall():
		return
	_turn_nose(dt)
	# No ar o guidão não muda a trajetória; a moto endireita.
	steering = move_toward(steering, 0.0, 4.0 * dt)
	lean = lerpf(lean, 0.0, 1.0 - exp(-3.0 * dt))
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	speed = Vector2(air_vel.x, air_vel.z).length()
	_sync_track_coords(air_pos)
	_check_landing()


## No ar, contra uma parede de subir: as rodas pegam nela.
func _touch_wall() -> bool:
	var w := track.wall_point(air_pos)
	if w.z > 0.05 or air_vel.dot(track.surface_normal(w.x, w.y)) >= 0.0:
		return false
	speed = Vector2(air_vel.x, air_vel.z).length()
	_land_on_track(w.x, w.y, false)
	return true


static func _flat(v: Vector3, up: Vector3) -> Vector3:
	return v - up * v.dot(up)


## O voo na fita torcida (ADR-103): a gravidade é a do asfalto de onde a moto saiu e gira com ele, então
## quem é jogado para o alto no teto volta para o teto. Passou da borda, cai na cidade.
func _step_air_twisted(dt: float) -> void:
	var up := world_up()
	air_vel -= up * stats.gravity * dt
	air_pos += air_vel * dt
	steering = move_toward(steering, 0.0, 4.0 * dt)
	lean = lerpf(lean, 0.0, 1.0 - exp(-3.0 * dt))
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	# A gravidade da fita leva o voo junto: quem é jogado para o alto numa curva acompanha a curva, em
	# vez de sair reto por cima da mureta. Só um empurrão de lado tira da pista.
	var before := Basis(track.outward(s), up, -track.tangent(s))
	_sync_track_coords(air_pos)
	up = world_up()
	var carry := Basis(track.outward(s), up, -track.tangent(s)) * before.inverse()
	air_vel = carry * air_vel
	_last_forward = carry * _last_forward
	var flat := _flat(air_vel, up)
	speed = flat.length()
	_last_forward = _flat(_last_forward, up).normalized()
	if speed > 0.5 and flat.normalized().dot(_last_forward) > 0.1:
		_last_forward = _last_forward.lerp(flat.normalized(), 1.0 - exp(-4.0 * dt)).normalized()
	var high := (air_pos - track.to_world(s, x)).dot(up)
	if high > 0.0:
		return
	if air_vel.dot(up) <= 0.0 and absf(x) <= track.half_width + 1.5:
		_land_on_track(s, x, absf(x) > track.half_width)
	elif high < -DROP:
		_fall()


## O nariz gira para onde a moto voa, sem dar meia-volta quando ela quica numa parede.
func _turn_nose(dt: float) -> void:
	var flat := Vector3(air_vel.x, 0.0, air_vel.z)
	if flat.length() < 0.5 or flat.normalized().dot(_last_forward) < 0.1:
		return
	_last_forward = _last_forward.lerp(flat.normalized(), 1.0 - exp(-4.0 * dt)).normalized()


## Velocidade no ar vira velocidade para a frente (mais a deriva em `side`) no pouso.
func _land_speed(side: Vector3) -> void:
	var flat := _flat(air_vel, world_up())
	speed = maxf(0.0, flat.dot(_last_forward))
	lateral_velocity = clampf((flat - _last_forward * speed).dot(side), -12.0, 12.0)


func _check_landing() -> void:
	var f := track.field
	if air_vel.y < 0.0:
		var t := track.project(air_pos)
		if f != null and t.y < -track.half_width:
			# Sobre o platô: chão de neve, menos na fenda.
			if f.solid(air_pos.x, air_pos.z):
				var h := f.height(air_pos.x, air_pos.z)
				if air_pos.y <= h and (f.banks or air_pos.y >= h - 0.6):
					if air_pos.y < h - 0.6:
						# Curto demais: bateu na parede da fenda do outro lado e cai de volta nela.
						var side := f.bank_side(air_pos.x, air_pos.z)
						air_pos.z = f.center_z(air_pos.x) + side * (f.half_gap(air_pos.x) - 0.3)
						air_vel = Vector3(air_vel.x * 0.2, minf(air_vel.y, 0.0), -air_vel.z * 0.15)
						if not _smashed:
							_smashed = true
							events.append(&"smash")
					else:
						# Pegou a boca até 0,6 m abaixo do piso: a roda sobe no tranco, pouso torto.
						_land_on_field(air_pos.y < h - 0.2)
						return
			elif not f.banks and not _air_from_field and air_pos.y <= track.height(-track.half_width) + 0.2:
				_land_on_track(t.x, -track.half_width + stats.wall_margin, true)  # jogada para dentro, no Brejo: como no anel
				return
		else:
			if absf(t.y) <= track.half_width and air_pos.y <= track.ground_at(t.x, t.y):
				_land_on_track(t.x, t.y, false)
				return
			if t.y > track.half_width and t.y < track.half_width + 6.0 and air_pos.y <= track.bank_height + 1.1:
				_land_on_track(t.x, track.half_width - stats.wall_margin, true)  # bateu no parapeito
				return
			# Anel: jogada para dentro por uma explosão (ADR-55), cai no meio-fio de dentro, torta.
			if f == null and t.y < -track.half_width and t.y > -track.half_width - 40.0 \
					and air_pos.y <= track.height(-track.half_width) + 0.2:
				_land_on_track(t.x, -track.half_width + stats.wall_margin, true)
				return
	if f == null and air_pos.y <= -3.0:
		# Sem abismo (anel): nada abaixo da pista para cair; volta para ela.
		var t2 := track.project(air_pos)
		_land_on_track(t2.x, clampf(t2.y, -track.half_width, track.half_width), true)
		return
	if f != null and air_pos.y <= f.fall_y:
		_fall()


func _land_on_field(edge: bool) -> void:
	var f := track.field
	yaw = vector_yaw(_last_forward)
	_land_speed(Vector3(-_last_forward.z, 0.0, _last_forward.x))
	var n := f.normal(air_pos.x, air_pos.z)
	field_pos = Vector3(air_pos.x, f.height(air_pos.x, air_pos.z), air_pos.z)
	mode = Mode.FIELD
	_surface_vy = NAN
	# O que dói é a velocidade contra o piso: pousar na descida da crista é macio.
	_land_impact(0.0, false, edge, maxf(0.0, -air_vel.dot(n)))
	_sync_track_coords(field_pos)


func _land_on_track(at_s: float, at_x: float, wall: bool) -> void:
	s = track.wrap_s(at_s)
	var flat := _flat(air_vel, world_up())
	x = clampf(at_x, -track.half_width + stats.wall_margin, (track.limit_at(s) if climbs else track.half_width) - stats.wall_margin)
	direction = 1 if _last_forward.dot(track.tangent(s)) >= 0.0 else -1
	_land_speed(track.outward(s))
	mode = Mode.TRACK
	var drift := atan2(absf(flat.dot(track.outward(s))), absf(flat.dot(track.tangent(s)))) if flat.length() > 0.5 else 0.0
	heading = atan2(_last_forward.dot(track.outward(s) * direction), _last_forward.dot(track.tangent(s) * direction))
	_land_impact(drift, wall)


## `raw_heading`: o quanto o voo ia atravessado à pista (rad).
## Pouso: reto e leve segue; torto, duro ou contra o muro desequilibra e custa embalo.
func _land_impact(raw_heading: float, wall: bool, edge: bool = false, impact: float = NAN) -> void:
	landing_impact = maxf(0.0, -air_vel.dot(world_up())) if is_nan(impact) else impact
	if wall:
		hit_wall = true
		heading = 0.0
		events.append(&"crooked_land")
		apply_impact(0.0, 0.8, 1.4, 0.35)
	elif edge or absf(raw_heading) > CROOKED:
		events.append(&"crooked_land")
		apply_impact(0.0, 0.7, 1.2, 0.55)
	elif landing_impact > HARD_LANDING * (SOFT_LANDING if _from_wall else 1.0):
		events.append(&"hard_land")
		apply_impact(0.0, 0.35, 0.4, 0.85)
	else:
		events.append(&"land")
		wobble = maxf(wobble, 0.12)
	air_vel = Vector3.ZERO
	air_time = 0.0
	_from_wall = false
	_left_up = Vector3.UP


## Caiu do mapa: some no abismo e, passado `FALL_TIME`, volta à pista.
func _fall() -> void:
	mode = Mode.FALLEN
	fall_time = 0.0
	fall_point = air_pos
	if track.twisted:
		safe_s = s
		safe_x = 0.0
		safe_dir = 1 if _last_forward.dot(track.tangent(s)) >= 0.0 else -1
	elif track.field != null:
		# Volta no trecho de pista mais perto da queda, para o lado em que ia (ADR-90).
		safe_s = track.project(air_pos).x
		safe_x = 0.0
		safe_dir = 1 if _last_forward.dot(track.tangent(safe_s)) >= 0.0 else -1
	speed = 0.0
	lean = 0.0
	events.append(&"fall")


func _step_fallen(dt: float) -> void:
	fall_time += dt
	air_vel.y -= stats.gravity * dt
	air_vel.x *= exp(-1.5 * dt)
	air_vel.z *= exp(-1.5 * dt)
	air_pos += air_vel * dt
	speed = 0.0
	if fall_time < FALL_TIME or not respawn:
		return
	mode = Mode.TRACK
	s = track.wrap_s(safe_s)
	x = clampf(safe_x, -track.half_width + 2.5, minf(track.bank_start - 0.5, track.half_width - 2.5))
	direction = safe_dir
	heading = 0.0
	speed = 8.0
	steering = 0.0
	lean = 0.0
	if hover:
		face_forward()
	lateral_velocity = 0.0
	stagger = maxf(stagger, 0.6)
	ghost = RESPAWN_GHOST
	air_vel = Vector3.ZERO
	aim = forward_vector()
	_aim_up = surface_up()
	nose = 0.0
	events.append(&"respawn")


## Fora da pista, `s` e `x` seguem a projeção do ponto no mundo (o resto do jogo mede distâncias
## por eles); `x` passa da borda, e ninguém na pista fica "ao lado" de quem está no platô.
func _sync_track_coords(p: Vector3) -> void:
	var q := track.project(p, s)
	s = q.x
	x = q.y
