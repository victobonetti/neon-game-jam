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

## Fora da pista (ADR-52): no desvio do salto, no ar ou afundada na represa.
enum Mode { TRACK, ROUTE, AIR, SUNK }
const SINK_TIME := 1.8  ## s debaixo d'água antes de voltar para a pista
const HARD_LANDING := 8.0  ## m/s de queda: acima disso o pouso é duro
var mode: int = Mode.TRACK
var route_u := 0.0
var route_w := 0.0
var route_dir := 1
var air_pos := Vector3.ZERO
var air_vel := Vector3.ZERO
var air_time := 0.0
var sunk_time := 0.0
var landing_impact := 0.0  ## m/s verticais no último pouso
var respawn := true  ## falso: afundada fica afundada (moto de piloto já eliminado)
## O que aconteceu neste passo: &"route_in", &"scrub", &"launch", &"land", &"hard_land",
## &"crooked_land", &"smash", &"splash", &"respawn", &"route_out". Limpo a cada `step`.
var events: Array[StringName] = []
var _last_forward := Vector3.FORWARD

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


func is_off_track() -> bool:
	return mode != Mode.TRACK


func step(intent: BikeIntent, dt: float) -> void:
	hit_wall = false
	events.clear()
	if stagger > 0.0:
		# Desequilibrada: a direção do piloto quase não responde.
		stagger = maxf(0.0, stagger - dt)
		var control := 0.25
		intent = BikeIntent.new(intent.throttle * control, intent.brake, intent.steer * control)
	if grip < 1.0:
		# Gelo: o pneu patina; acelerar, frear e virar respondem pouco (a meia-volta não sai).
		intent = BikeIntent.new(intent.throttle * lerpf(0.4, 1.0, grip), intent.brake * grip, intent.steer * grip)
	match mode:
		Mode.ROUTE:
			_step_ride(intent, dt)
			_move_route(dt)
			return
		Mode.AIR:
			_step_air(dt)
			return
		Mode.SUNK:
			_step_sunk(dt)
			return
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
	match mode:
		Mode.ROUTE:
			var r := track.ramp
			return (r.tangent(route_u) * route_dir * cos(heading) + r.right(route_u) * route_dir * sin(heading)).normalized()
		Mode.AIR, Mode.SUNK:
			var flat := Vector3(air_vel.x, 0.0, air_vel.z)
			if flat.length() > 0.5:
				_last_forward = flat.normalized()
			return _last_forward
	var right := track.outward(s) * direction
	return (track.tangent(s) * direction * cos(heading) + right * sin(heading)).normalized()


## Para onde o nariz aponta no visual: no ar ele segue a trajetória (sobe e mergulha).
func visual_forward() -> Vector3:
	if mode == Mode.AIR and air_vel.length() > 1.0:
		var flat := forward_vector()
		var pitch := clampf(atan2(air_vel.y, Vector2(air_vel.x, air_vel.z).length()) * 0.8, -0.6, 0.5)
		return (flat * cos(pitch) + Vector3.UP * sin(pitch)).normalized()
	return forward_vector()


## Ponto da moto no chão (ou no ar), no mundo.
func world_position() -> Vector3:
	match mode:
		Mode.ROUTE:
			return track.ramp.to_world(route_u, route_w)
		Mode.AIR, Mode.SUNK:
			return air_pos
	return track.to_world(s, x)


## "Para cima" do piso sob a moto.
func surface_up() -> Vector3:
	match mode:
		Mode.ROUTE:
			return track.ramp.normal(route_u)
		Mode.AIR, Mode.SUNK:
			return Vector3.UP
	return track.surface_normal(s, x)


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
	var old_s := s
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
	if track.ramp != null and not is_u_turning():
		var e := track.ramp.entry(old_s, s, x, direction)
		if not e.is_empty():
			_enter_route(e)
			return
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
	var forward := visual_forward()
	var look := Basis.looking_at(forward, surface_up())
	var roll := (lean if is_nan(lean_override) else lean_override) + wobble_angle()
	return Transform3D(look.rotated(forward, roll), world_position())


## Pose prevista daqui a `ahead` s, mantendo a linha (previsão do golpe). O rumo de correção
## é ignorado: perto do contato o piloto segura a linha que escolheu.
func pose_ahead(ahead: float) -> Transform3D:
	if mode != Mode.TRACK:
		return pose()  # fora da pista não há previsão de linha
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


# --- Desvio, salto e represa (ADR-52) -----------------------------------------------------------

func _enter_route(e: Array) -> void:
	mode = Mode.ROUTE
	route_u = e[0]
	route_dir = e[1]
	route_w = clampf(e[2], -SerraRamp.ROAD_HALF + stats.wall_margin, SerraRamp.ROAD_HALF - stats.wall_margin)
	heading = clampf(heading, -max_heading(), max_heading())
	events.append(&"route_in")


func _move_route(dt: float) -> void:
	var r := track.ramp
	if speed > SerraRamp.MAX_SPEED:
		# A curva do desvio não comporta mais: o pneu escorrega e a moto perde embalo.
		speed = move_toward(speed, SerraRamp.MAX_SPEED, SerraRamp.SCRUB * dt)
		events.append(&"scrub")
	var old_u := route_u
	var old_h := r.height(route_u)
	route_u += route_dir * speed * cos(heading) * dt
	var new_w := route_w + route_dir * speed * sin(heading) * dt + lateral_velocity * dt
	lateral_velocity *= exp(-3.0 * dt)
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	var limit := SerraRamp.ROAD_HALF - stats.wall_margin
	if absf(new_w) > limit:
		# Guarda-corpo dos dois lados: ninguém cai do aterro, só no vão.
		new_w = signf(new_w) * limit
		hit_wall = true
		lateral_velocity = -lateral_velocity * 0.3
		heading = 0.0
		speed = maxf(0.0, speed - stats.wall_scrape_deceleration * dt)
	route_w = new_w
	var dh := r.height(route_u) - old_h
	if not is_zero_approx(dh):
		var factor := 1.0 if dh > 0.0 else stats.descent_bonus
		speed = sqrt(maxf(0.0, speed * speed - 2.0 * stats.gravity * dh * factor))
	var lip := r.lip_u(route_dir)
	if (route_dir > 0 and old_u < lip and route_u >= lip) or (route_dir < 0 and old_u > lip and route_u <= lip):
		route_u = lip
		_launch()
		return
	if (route_dir > 0 and route_u >= r.length()) or (route_dir < 0 and route_u <= 0.0):
		var out := r.exit_to_track(route_dir, route_w)
		mode = Mode.TRACK
		s = track.wrap_s(out[0])
		x = clampf(out[1], -track.half_width + stats.wall_margin, track.half_width - stats.wall_margin)
		direction = out[2]
		events.append(&"route_out")
		return
	_sync_track_coords(world_position())


## Na boca da rampa: a moto sai voando com a inclinação da rampa.
func _launch() -> void:
	var r := track.ramp
	var lip := r.lip_u(route_dir)
	var rise := r.slope(lip - route_dir * 0.1) * route_dir  # dh por metro andado, positivo subindo
	var angle := atan(maxf(rise, 0.0))
	var flat := forward_vector()
	air_pos = r.to_world(route_u, route_w)
	air_vel = flat * speed * cos(angle) + Vector3.UP * speed * sin(angle)
	_last_forward = flat
	mode = Mode.AIR
	air_time = 0.0
	events.append(&"launch")


## Explosão (ADR-55): joga a moto para o ar com `push` (m/s no mundo) somado ao embalo. Na
## água não faz nada; no ar soma.
func blast(push: Vector3) -> void:
	if mode == Mode.SUNK:
		return
	if mode != Mode.AIR:
		air_pos = world_position()
		air_vel = forward_vector() * speed
		_last_forward = forward_vector()
		mode = Mode.AIR
		air_time = 0.0
	air_vel += push
	air_pos.y += 0.05
	if not events.has(&"blast"):
		events.append(&"blast")


func _step_air(dt: float) -> void:
	air_time += dt
	air_vel.y -= stats.gravity * dt
	air_pos += air_vel * dt
	# No ar o guidão não muda a trajetória; a moto endireita.
	steering = move_toward(steering, 0.0, 4.0 * dt)
	lean = lerpf(lean, 0.0, 1.0 - exp(-3.0 * dt))
	_wobble_time += dt
	wobble *= exp(-2.5 * dt)
	speed = Vector2(air_vel.x, air_vel.z).length()
	_sync_track_coords(air_pos)
	_check_landing()


func _check_landing() -> void:
	var r := track.ramp
	if air_vel.y < 0.0 and r != null:
		var q := r.project(air_pos)
		if q.z == 0.0 and absf(q.y) <= SerraRamp.ROAD_HALF:
			var h := r.height(q.x)
			if r.has_surface(q.x) and air_pos.y <= h:
				if air_pos.y < h - 0.5:
					# Curto demais: bateu na face da rampa do outro lado e cai para trás, na água.
					air_vel = Vector3(-air_vel.x * 0.15, minf(air_vel.y, 0.0), -air_vel.z * 0.15)
					air_pos.y = minf(air_pos.y, h - 0.6)
					if not events.has(&"smash"):
						events.append(&"smash")
				else:
					# Pegou a beirada (até 0,5 m abaixo do piso): a roda sobe no tranco, pouso torto.
					_land_on_route(q, air_pos.y < h - 0.2)
					return
	if air_vel.y < 0.0:
		var t := track.project(air_pos)
		if absf(t.y) <= track.half_width and air_pos.y <= track.height(t.y):
			_land_on_track(t.x, t.y, false)
			return
		if t.y > track.half_width and t.y < track.half_width + 6.0 and air_pos.y <= track.bank_height + 1.1:
			_land_on_track(t.x, track.half_width - stats.wall_margin, true)  # bateu no parapeito
			return
		# Jogada para dentro do anel por uma explosão (ADR-55): cai no meio-fio de dentro, torta.
		# Na Serra o miolo é a represa: lá só vale perto da pista; mais longe, água.
		var inner_reach := 3.0 if r != null else 40.0
		if t.y < -track.half_width and t.y > -track.half_width - inner_reach and air_pos.y <= track.height(-track.half_width) + 0.2:
			_land_on_track(t.x, -track.half_width + stats.wall_margin, true)
			return
	if r == null and air_pos.y <= -3.0:
		# Sem represa (anel): nada abaixo da pista para cair; volta para ela.
		var t2 := track.project(air_pos)
		_land_on_track(t2.x, clampf(t2.y, -track.half_width, track.half_width), true)
		return
	if air_pos.y <= SerraRamp.WATER_Y:
		_splash()


func _land_on_route(q: Vector3, edge: bool = false) -> void:
	var r := track.ramp
	var flat := Vector3(air_vel.x, 0.0, air_vel.z)
	var along := r.tangent(q.x)
	route_dir = 1 if flat.dot(along) >= 0.0 else -1
	mode = Mode.ROUTE
	route_u = q.x
	route_w = clampf(q.y, -SerraRamp.ROAD_HALF + stats.wall_margin, SerraRamp.ROAD_HALF - stats.wall_margin)
	_land_impact(atan2(flat.dot(r.right(q.x) * route_dir), flat.dot(along * route_dir)), false, edge)
	_sync_track_coords(world_position())


func _land_on_track(at_s: float, at_x: float, wall: bool) -> void:
	var flat := Vector3(air_vel.x, 0.0, air_vel.z)
	s = track.wrap_s(at_s)
	x = clampf(at_x, -track.half_width + stats.wall_margin, track.half_width - stats.wall_margin)
	direction = 1 if flat.dot(track.tangent(s)) >= 0.0 else -1
	mode = Mode.TRACK
	_land_impact(atan2(flat.dot(track.outward(s) * direction), flat.dot(track.tangent(s) * direction)), wall)


## Pouso: reto e leve segue; torto, duro ou contra o muro desequilibra e custa embalo.
func _land_impact(raw_heading: float, wall: bool, edge: bool = false) -> void:
	landing_impact = maxf(0.0, -air_vel.y)
	speed = Vector2(air_vel.x, air_vel.z).length()
	var limit := max_heading()
	if wall:
		hit_wall = true
		heading = 0.0
		events.append(&"crooked_land")
		apply_impact(0.0, 0.8, 1.4, 0.35)
	elif edge or absf(raw_heading) > limit * 1.4 + 0.15:
		heading = clampf(raw_heading, -limit, limit)
		events.append(&"crooked_land")
		apply_impact(0.0, 0.7, 1.2, 0.55)
	elif landing_impact > HARD_LANDING:
		heading = clampf(raw_heading, -limit, limit)
		events.append(&"hard_land")
		apply_impact(0.0, 0.35, 0.4, 0.85)
	else:
		heading = clampf(raw_heading, -limit, limit)
		events.append(&"land")
		wobble = maxf(wobble, 0.12)
	air_vel = Vector3.ZERO
	air_time = 0.0


func _splash() -> void:
	mode = Mode.SUNK
	sunk_time = 0.0
	air_pos.y = SerraRamp.WATER_Y
	air_vel = Vector3(air_vel.x * 0.1, 0.0, air_vel.z * 0.1)
	speed = 0.0
	lean = 0.0
	events.append(&"splash")


func _step_sunk(dt: float) -> void:
	sunk_time += dt
	air_pos += air_vel * dt
	air_vel *= exp(-2.0 * dt)
	air_pos.y = move_toward(air_pos.y, SerraRamp.WATER_Y - 1.6, 1.2 * dt)
	speed = 0.0
	if sunk_time < SINK_TIME or not respawn:
		return
	# Volta à pista na saída do desvio, no sentido em que ia, parada e zonza.
	var out := track.ramp.exit_to_track(route_dir, 0.0)
	mode = Mode.TRACK
	s = track.wrap_s(out[0])
	x = out[1]
	direction = out[2]
	heading = 0.0
	speed = 6.0
	steering = 0.0
	stagger = maxf(stagger, 0.8)
	events.append(&"respawn")


## Fora da pista, `s` e `x` seguem a projeção do ponto no mundo (o resto do jogo mede distâncias
## por eles); `x` passa do muro, e ninguém na pista fica "ao lado" de quem está no desvio.
func _sync_track_coords(p: Vector3) -> void:
	var q := track.project(p)
	s = q.x
	x = q.y
