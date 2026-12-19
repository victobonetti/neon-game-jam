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
var lean: float = 0.0  ## −1 a 1, só para o visual
var hit_wall: bool = false

var _u_turn_left: float = 0.0
var _u_turn_sign: int = 0


func _init(p_stats: BikeStats, p_track: RingTrack) -> void:
	stats = p_stats
	track = p_track


func is_u_turning() -> bool:
	return _u_turn_left > 0.0


func step(intent: BikeIntent, dt: float) -> void:
	hit_wall = false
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
	speed = maxf(0.0, speed + accel * dt)

	var turn_rate := lerpf(stats.turn_rate_low, stats.turn_rate_high, ratio)
	if absf(intent.steer) > 0.01:
		heading += intent.steer * turn_rate * dt
	else:
		heading = move_toward(heading, 0.0, stats.heading_return * dt)
	heading = clampf(heading, -stats.max_heading, stats.max_heading)
	# Segue a direção quase sem atraso: com a inclinação do celular, a moto acompanha a mão (ADR-24 R-07).
	lean = move_toward(lean, intent.steer, dt * 12.0)


func _start_u_turn(intent: BikeIntent) -> void:
	_u_turn_left = stats.u_turn_duration
	_u_turn_sign = 1 if intent.steer > 0.0 else -1
	speed *= stats.u_turn_speed_keep


func _step_u_turn(dt: float) -> void:
	var used := minf(dt, _u_turn_left)
	heading += _u_turn_sign * PI * used / stats.u_turn_duration
	_u_turn_left -= used
	lean = move_toward(lean, float(_u_turn_sign), dt * 8.0)
	if _u_turn_left <= 0.0:
		# Fim do giro: inverte o sentido; o rumo volta a ser relativo ao novo sentido.
		direction = -direction
		heading = clampf(wrapf(heading - _u_turn_sign * PI, -PI, PI), -stats.max_heading, stats.max_heading)
		_u_turn_sign = 0


func _move(dt: float) -> void:
	var old_height := track.height(x)
	s = track.wrap_s(s + direction * speed * cos(heading) * dt)
	# Na meia-volta a moto derrapa quase no lugar: o deslocamento lateral é reduzido.
	var lateral_scale := 0.25 if is_u_turning() else 1.0
	var new_x := x + direction * speed * sin(heading) * dt * lateral_scale
	var limit := track.half_width - stats.wall_margin
	if absf(new_x) > limit:
		new_x = signf(new_x) * limit
		hit_wall = true
		if not is_u_turning():
			heading = 0.0
		speed = maxf(0.0, speed - stats.wall_scrape_deceleration * dt)
	x = new_x
	# Parede inclinada: subir custa energia; descer devolve com bônus (ADR-16, ADR-21).
	var dh := track.height(x) - old_height
	if not is_zero_approx(dh):
		var factor := 1.0 if dh > 0.0 else stats.descent_bonus
		speed = sqrt(maxf(0.0, speed * speed - 2.0 * stats.gravity * dh * factor))
