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
var wobble: float = 0.0  ## rad de balanço que decai (somado à inclinação)
var _wobble_time := 0.0

var _u_turn_left: float = 0.0
var _u_turn_sign: int = 0


func _init(p_stats: BikeStats, p_track: RingTrack) -> void:
	stats = p_stats
	track = p_track


func is_u_turning() -> bool:
	return _u_turn_left > 0.0


## Impacto físico (ADR-27): empurrão lateral em +x, balanço, perda de controle e velocidade.
func apply_impact(push_x: float, wobble_amount: float, stagger_time: float, speed_keep: float = 1.0) -> void:
	lateral_velocity += push_x
	wobble = maxf(wobble, wobble_amount)
	stagger = maxf(stagger, stagger_time)
	speed *= speed_keep


func step(intent: BikeIntent, dt: float) -> void:
	hit_wall = false
	if stagger > 0.0:
		# Desequilibrada: a direção do piloto quase não responde.
		stagger = maxf(0.0, stagger - dt)
		var control := 0.25
		intent = BikeIntent.new(intent.throttle * control, intent.brake, intent.steer * control)
	if grip < 1.0:
		# Gelo: o pneu patina; acelerar, frear e virar respondem pouco (a meia-volta não sai).
		intent = BikeIntent.new(intent.throttle * lerpf(0.4, 1.0, grip), intent.brake * grip, intent.steer * grip)
	if is_u_turning():
		_step_u_turn(dt)
	elif intent.brake >= 0.8 and absf(intent.steer) >= 0.8:
		_start_u_turn(intent)
		_step_u_turn(dt)
	else:
		_step_ride(intent, dt)
	_move(dt)


## Direção para onde a moto aponta, no plano horizontal do mundo.
func forward_vector() -> Vector3:
	var right := track.outward(s) * direction
	return (track.tangent(s) * direction * cos(heading) + right * sin(heading)).normalized()


func _step_ride(intent: BikeIntent, dt: float) -> void:
	var ratio := clampf(speed / stats.max_speed, 0.0, 1.0)
	var accel := 0.0
	if intent.throttle > 0.0 and speed < stats.max_speed:
		accel += stats.acceleration * intent.throttle * (1.0 - ratio * ratio)
	elif intent.throttle <= 0.0:
		accel -= stats.coast_drag * speed
	accel -= stats.brake_deceleration * intent.brake
	if speed > stats.max_speed:
		accel -= stats.overspeed_decay * (speed - stats.max_speed)
	if boost_speed > 0.0:
		accel = maxf(accel, 0.0)  # no boost não freia nem perde embalo
	speed = maxf(0.0, speed + accel * dt)
	if boost_speed > 0.0 and speed < boost_speed:
		speed = minf(boost_speed, speed + boost_accel * dt)

	_steer_and_lean(intent.steer, ratio, dt)


## Guidão, rumo e inclinação dependem da velocidade (curvas do legado, ADR-21 revisão).
## Devagar: guidão rápido, curva fechada, moto quase em pé. Rápido: guidão pesado,
## curva aberta, moto bem inclinada.
func _steer_and_lean(input: float, ratio: float, dt: float) -> void:
	var holding := absf(input) > 0.01
	var response := lerpf(stats.steer_response_slow, stats.steer_response_fast, sqrt(ratio)) if holding else stats.steer_release
	steering = move_toward(steering, input, response * dt)

	var turn_cap := minf(speed * tan(stats.max_steer_angle) / stats.wheelbase,
			lerpf(stats.turn_rate_slow, stats.turn_rate_fast, pow(ratio, 0.52)))
	if absf(steering) > 0.02:
		heading += steering * turn_cap * dt
	else:
		heading *= exp(-lerpf(stats.heading_return_slow, stats.heading_return_fast, ratio) * dt)
	var limit := max_heading()
	heading = clampf(heading, -limit, limit)

	var target := steering * max_lean_at(speed)
	var rate := lerpf(stats.lean_rate_slow, stats.lean_rate_fast, ratio) if holding else stats.lean_rate_release
	lean = lerpf(lean, target, 1.0 - exp(-rate * dt))


## Inclinação máxima na velocidade dada (legado: freios.gd::bank_max).
func max_lean_at(v: float) -> float:
	var ratio := clampf(v / stats.max_speed, 0.0, 1.0)
	return smoothstep(0.0, 1.0, v) * lerpf(stats.min_lean, stats.max_lean, pow(ratio, stats.lean_speed_curve))


## Quanto o piloto pode apontar para os lados agora: menos em alta (deriva lateral contida).
func max_heading() -> float:
	return lerpf(stats.max_heading_slow, stats.max_heading_fast, clampf(speed / stats.max_speed, 0.0, 1.0))


func _start_u_turn(intent: BikeIntent) -> void:
	_u_turn_left = stats.u_turn_duration
	_u_turn_sign = 1 if intent.steer > 0.0 else -1
	speed *= stats.u_turn_speed_keep


func _step_u_turn(dt: float) -> void:
	var used := minf(dt, _u_turn_left)
	heading += _u_turn_sign * PI * used / stats.u_turn_duration
	_u_turn_left -= used
	lean = lerpf(lean, _u_turn_sign * stats.max_lean * 0.6, 1.0 - exp(-10.0 * dt))
	if _u_turn_left <= 0.0:
		# Fim do giro: inverte o sentido; o rumo volta a ser relativo ao novo sentido.
		direction = -direction
		heading = clampf(wrapf(heading - _u_turn_sign * PI, -PI, PI), -max_heading(), max_heading())
		steering = 0.0
		_u_turn_sign = 0


func _move(dt: float) -> void:
	var old_height := track.height(x)
	s = track.wrap_s(s + direction * speed * cos(heading) * dt)
	# Na meia-volta a moto derrapa quase no lugar: o deslocamento lateral é reduzido.
	var lateral_scale := 0.25 if is_u_turning() else 1.0
	var new_x := x + direction * speed * sin(heading) * dt * lateral_scale + lateral_velocity * dt
	lateral_velocity *= exp(-3.0 * dt)
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	var limit := track.half_width - stats.wall_margin
	if absf(new_x) > limit:
		new_x = signf(new_x) * limit
		hit_wall = true
		lateral_velocity = -lateral_velocity * 0.3  # quica no muro
		if not is_u_turning():
			heading = 0.0
		speed = maxf(0.0, speed - stats.wall_scrape_deceleration * dt)
	x = new_x
	_keep_head_inside()
	# Parede inclinada: subir custa energia; descer devolve com bônus (ADR-16, ADR-21).
	var dh := track.height(x) - old_height
	if not is_zero_approx(dh):
		var factor := 1.0 if dh > 0.0 else stats.descent_bonus
		speed = sqrt(maxf(0.0, speed * speed - 2.0 * stats.gravity * dh * factor))


## Inclinada contra o muro, a cabeça do piloto passaria através dele (playtest 2026-12-19).
## O muro limita a inclinação: perto dele, a moto só inclina o que cabe (ADR-21 §8).
func _keep_head_inside() -> void:
	var slope_angle := atan(track.slope(x))  # a parede inclinada tomba a moto para dentro (−x)
	var tilt := direction * lean - slope_angle  # inclinação no mundo, positiva para +x
	var head_x := x + stats.head_height * sin(tilt)
	var limit := track.half_width - stats.head_margin
	if absf(head_x) <= limit:
		return
	var room := clampf((signf(head_x) * limit - x) / stats.head_height, -1.0, 1.0)
	lean = (asin(room) + slope_angle) * direction
	hit_wall = true


## Posição lateral da cabeça do piloto (para testes e câmera).
func head_x() -> float:
	return x + stats.head_height * sin(direction * lean - atan(track.slope(x)))


## Balanço atual (rad) para o visual: oscila e decai depois de um impacto.
func wobble_angle() -> float:
	return wobble * sin(_wobble_time * 16.0)


## Posição e orientação da moto no mundo (inclinação + balanço do impacto).
## `lean_override`: inclinação a usar no lugar da simulada (o visual suaviza a dele).
func pose(lean_override: float = NAN) -> Transform3D:
	var forward := forward_vector()
	var look := Basis.looking_at(forward, track.surface_normal(s, x))
	var roll := (lean if is_nan(lean_override) else lean_override) + wobble_angle()
	return Transform3D(look.rotated(forward, roll), track.to_world(s, x))


## Pose prevista daqui a `ahead` s, mantendo a linha (previsão do golpe). O rumo de correção
## é ignorado: perto do contato o piloto segura a linha que escolheu.
func pose_ahead(ahead: float) -> Transform3D:
	var keep_s := s
	var keep_x := x
	var keep_heading := heading
	s = track.wrap_s(s + direction * speed * cos(heading) * ahead)
	x = clampf(x + lateral_velocity * ahead, -track.half_width, track.half_width)
	heading = 0.0
	var result := pose()
	s = keep_s
	x = keep_x
	heading = keep_heading
	return result
