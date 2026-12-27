class_name MobilitySim
extends RefCounted
## A moto do NOVA MOBILIDADE TEST (ADR-179): anda solta num plano, em coordenadas do mundo, sem pista. O nariz
## (`yaw`) e a trajetória (`vel`) são coisas separadas: a aderência diz com que rapidez uma alcança o outro.
## Não usa nem altera a `BikeSim` do jogo. Rumo: 0 = −Z, positivo vira para +X (direita).

enum Move { NONE, DASH, SLIDE, SPIN }
const ENERGY := 100.0
const REGEN := 25.0  ## por segundo
const RADIUS := 0.6  ## m do corpo contra os muros
const CHUNK := 0.45  ## m andados por vez na conta dos muros: nada os atravessa
const G := 9.8

var tune: MobilityTune
var pos := Vector2.ZERO  ## x, z do mundo
var vel := Vector2.ZERO  ## m/s
var yaw := 0.0
var yaw_rate := 0.0
var lean := 0.0  ## rad, + = direita
var pitch := 0.0  ## rad: a frente subindo
var energy := ENERGY
var move := Move.NONE
var move_t := 0.0
var ended := Move.NONE  ## a manobra do último &"move_end"
var walls: Array[PackedVector2Array] = []  ## trechos [a, b]
var bound := 0.0  ## m do centro à beira do campo; 0 = sem fim
var events: Array[StringName] = []  ## &"dash", &"slide", &"spin", &"move_end", &"wall", &"empty". Limpo a cada `step`
var gas := 0.0  ## acelerador neste passo (som e desenho)
var _side := 1.0
var _from_yaw := 0.0
var _exit_yaw := 0.0
var _nose_at_hold := 0.0
var _from_vel := Vector2.ZERO
var _vel_at_hold := Vector2.ZERO
var _dash := Vector2.ZERO
var _held := false
var _gas_t := 0.0
var _touching := false
var _ahead := 0.0  ## m/s para a frente no passo anterior


func _init(p_tune: MobilityTune) -> void:
	tune = p_tune


static func dir(a: float) -> Vector2:
	return Vector2(sin(a), -cos(a))


static func angle(v: Vector2) -> float:
	return atan2(v.x, -v.y)


func speed() -> float:
	return vel.length()


## Quanto a trajetória está fora do nariz (rad, + = andando para a direita dele).
func slip() -> float:
	return wrapf(angle(vel) - yaw, -PI, PI) if vel.length() > 1.0 else 0.0


func top() -> float:
	return tune.num(&"top") / 3.6


func reset(at: Vector2, facing: float) -> void:
	pos = at
	yaw = facing
	vel = Vector2.ZERO
	yaw_rate = 0.0
	lean = 0.0
	pitch = 0.0
	energy = ENERGY
	move = Move.NONE
	move_t = 0.0
	_gas_t = 0.0
	_ahead = 0.0
	_dash = Vector2.ZERO


## `stick`: x = D menos A, y = W menos S. `view`: rumo da câmera. `slide`: Espaço seguro. `dash`: Q apertado agora.
func step(stick: Vector2, view: float, slide: bool, dash: bool, dt: float) -> void:
	events.clear()
	var hover := tune.scheme == MobilityTune.HOVER
	stick = stick.clampf(-1.0, 1.0) if hover else stick.limit_length(1.0)
	energy = minf(ENERGY, energy + REGEN * dt)
	var pressed := slide and not _held
	_held = slide
	if move == Move.NONE:
		if (dash or (hover and pressed)) and tune.num(&"dash") > 0.0:
			_start_dash(stick, view)
		elif pressed and not hover and speed() > 3.0:
			_start_slide(stick, view)
	match move:
		Move.SLIDE, Move.SPIN:
			gas = 0.0
			_step_slide(stick, view, slide, dt)
		_:
			if hover:
				_float(stick, view, dt)
			else:
				_drive(stick, view, dt)
	if move == Move.DASH:
		_step_dash(dt)
	_body(dt)
	_travel((vel + _dash) * dt)


## Para onde o WASD aponta no mundo; sem nada, `or_else`.
func _wanted(stick: Vector2, view: float, or_else: float) -> float:
	if stick.length() < 0.2:
		return or_else
	var from := view if tune.scheme == MobilityTune.CAMERA else (_from_yaw if move == Move.SLIDE else yaw)
	return wrapf(from + atan2(stick.x, stick.y), -PI, PI)


func _drive(stick: Vector2, view: float, dt: float) -> void:
	var v := speed()
	var cap := deg_to_rad(lerpf(tune.num(&"turn_slow"), tune.num(&"turn_fast"), sqrt(clampf(v / top(), 0.0, 1.0)))) * clampf(v / 4.0, 0.3, 1.0)
	var rate := 0.0
	var brake := 0.0
	if tune.scheme == MobilityTune.CAMERA:
		var err := wrapf(_wanted(stick, view, yaw) - yaw, -PI, PI)
		rate = clampf(err * 9.0, -cap, cap)
		gas = stick.length() * maxf(0.25, cos(err)) if stick.length() >= 0.2 else 0.0
	else:
		rate = stick.x * cap
		gas = maxf(0.0, stick.y)
		brake = maxf(0.0, -stick.y)
	yaw_rate = lerpf(yaw_rate, rate, 1.0 - exp(-tune.num(&"response") * dt))
	yaw = wrapf(yaw + yaw_rate * dt, -PI, PI)
	# O pneu puxa a trajetória para o nariz.
	var off := slip()
	if v > 0.01:
		vel = vel.rotated(-off * (1.0 - exp(-tune.num(&"grip") * dt))) * exp(-tune.num(&"scrub") * absf(sin(off)) * dt)
	var nose := dir(yaw)
	if gas > 0.0:
		var ratio := clampf(vel.dot(nose) / top(), 0.0, 1.0)
		vel += nose * tune.num(&"push") * gas * (1.0 - ratio * ratio) * dt
	else:
		vel *= exp(-tune.num(&"coast") * dt)
	vel = vel.move_toward(Vector2.ZERO, tune.num(&"brake") * brake * dt)


## PLANADOR (ADR-181): o nariz vai para a mira e a moto desliza para onde o WASD pede, sem virar.
func _float(stick: Vector2, view: float, dt: float) -> void:
	var err := wrapf(view - yaw, -PI, PI) * (1.0 - exp(-tune.num(&"aim") * dt))
	yaw = wrapf(yaw + err, -PI, PI)
	yaw_rate = err / dt
	var nose := dir(yaw)
	var ahead := stick.y * (top() if stick.y > 0.0 else tune.num(&"back") / 3.6)
	var want := nose * ahead + dir(yaw + PI * 0.5) * stick.x * tune.num(&"strafe") / 3.6
	gas = clampf(stick.length(), 0.0, 1.0)
	vel = vel.lerp(want, 1.0 - exp(-tune.num(&"agility" if gas > 0.05 else &"halt") * dt))
	if gas <= 0.05 and vel.length() < 0.2:
		vel = Vector2.ZERO


func _start_dash(stick: Vector2, view: float) -> void:
	if energy < tune.num(&"dash_cost"):
		events.append(&"empty")
		return
	energy -= tune.num(&"dash_cost")
	move = Move.DASH
	move_t = 0.0
	_from_vel = dir(_wanted(stick, view, yaw))
	events.append(&"dash")


## O empurrão soma à trajetória e some no fim: o nariz e a velocidade ficam como estavam.
func _step_dash(dt: float) -> void:
	var whole := tune.num(&"dash_time")
	var before := _ease(move_t / whole)
	move_t += dt
	_dash = _from_vel * tune.num(&"dash") * (_ease(move_t / whole) - before) / dt
	if move_t >= whole:
		ended = move
		move = Move.NONE
		events.append(&"move_end")


## Sai forte e assenta.
static func _ease(k: float) -> float:
	k = clampf(k, 0.0, 1.0)
	return k * (2.0 - k)


func _start_slide(stick: Vector2, view: float) -> void:
	var across := wrapf(_wanted(stick, view, yaw) - yaw, -PI, PI)
	if absf(sin(across)) > 0.1:
		_side = signf(sin(across))
	elif absf(lean) > 0.05:
		_side = signf(lean)
	move = Move.SLIDE
	move_t = 0.0
	_from_yaw = yaw
	_from_vel = vel
	events.append(&"slide")


## Começa igual para os dois; em `hold_at`, quem ainda segura vira cavalo de pau.
func _step_slide(stick: Vector2, view: float, slide: bool, dt: float) -> void:
	var was := yaw
	move_t += dt
	if move == Move.SLIDE:
		if slide and move_t >= tune.num(&"hold_at"):
			move = Move.SPIN
			_nose_at_hold = yaw
			_vel_at_hold = vel
			_exit_yaw = _wanted(stick, view, wrapf(_from_yaw + PI, -PI, PI))
			if absf(wrapf(_exit_yaw - _from_yaw, -PI, PI)) < 0.2 and stick.length() >= 0.2:
				_exit_yaw = wrapf(_from_yaw, -PI, PI)
			events.append(&"spin")
		else:
			var k := clampf(move_t / tune.num(&"slide_time"), 0.0, 1.0)
			var out := sin(PI * k) * _side
			yaw = wrapf(_from_yaw + deg_to_rad(tune.num(&"slide_angle")) * out, -PI, PI)
			vel = _from_vel.rotated(deg_to_rad(tune.num(&"slide_shift")) * out) * lerpf(1.0, tune.num(&"slide_keep") / 100.0, k)
			if k >= 1.0:
				_end_slide(_from_yaw, tune.num(&"slide_keep"), angle(_from_vel))
	if move == Move.SPIN:
		var from := tune.num(&"hold_at")
		var k := clampf((move_t - from) / maxf(0.05, tune.num(&"spin_time") - from), 0.0, 1.0)
		var turn := wrapf(_exit_yaw - _nose_at_hold, -PI, PI)
		if absf(wrapf(_exit_yaw - _from_yaw, -PI, PI)) > 2.6 and turn * _side < 0.0:
			turn += TAU * _side  # meia-volta: gira para o lado em que a traseira já saiu
		yaw = wrapf(_nose_at_hold + turn * smoothstep(0.0, 1.0, k), -PI, PI)
		var goal := dir(_exit_yaw) * _from_vel.length() * tune.num(&"spin_keep") / 100.0
		vel = _vel_at_hold.lerp(goal, smoothstep(0.0, 1.0, k))
		if k >= 1.0:
			_end_slide(_exit_yaw, tune.num(&"spin_keep"), _exit_yaw)
	yaw_rate = wrapf(yaw - was, -PI, PI) / dt if move != Move.NONE else 0.0


func _end_slide(nose: float, keep: float, course: float) -> void:
	ended = move
	move = Move.NONE
	yaw = wrapf(nose, -PI, PI)
	vel = dir(course) * _from_vel.length() * keep / 100.0
	events.append(&"move_end")


## Só desenho: a moto deita pelo giro e pela velocidade; a frente sobe quando o motor entra.
func _body(dt: float) -> void:
	var most := deg_to_rad(tune.num(&"lean"))
	if tune.scheme == MobilityTune.HOVER:
		var nose := dir(yaw)
		var across := (vel + _dash * 0.4).dot(dir(yaw + PI * 0.5)) / maxf(1.0, tune.num(&"strafe") / 3.6)
		lean = lerpf(lean, clampf(across, -1.3, 1.3) * most, 1.0 - exp(-tune.num(&"lean_rate") * dt))
		var gain := clampf((vel.dot(nose) - _ahead) / dt / 60.0, -1.0, 1.0)
		_ahead = vel.dot(nose)
		pitch = lerpf(pitch, gain * deg_to_rad(tune.num(&"wheelie")), 1.0 - exp(-7.0 * dt))
		return
	var want := clampf(atan(yaw_rate * speed() / G / 2.5), -most, most)
	lean = lerpf(lean, want, 1.0 - exp(-tune.num(&"lean_rate") * dt))
	_gas_t = _gas_t + dt if gas > 0.5 else 0.0
	var lift := deg_to_rad(tune.num(&"wheelie")) * gas * exp(-_gas_t * 1.6) * smoothstep(0.0, 0.15, _gas_t)
	pitch = lerpf(pitch, lift, 1.0 - exp(-12.0 * dt))


func _travel(by: Vector2) -> void:
	if move != Move.DASH:
		_dash = Vector2.ZERO
	var n := maxi(1, ceili(by.length() / CHUNK))
	var hit := false
	for i in n:
		pos += by / n
		for w in walls:
			hit = _push_out(w) or hit
	if bound > 0.0:
		for axis in 2:
			if absf(pos[axis]) > bound:
				pos[axis] = clampf(pos[axis], -bound, bound)
				vel[axis] = 0.0
				hit = true
	if hit and not _touching:
		events.append(&"wall")
	_touching = hit


func _push_out(w: PackedVector2Array) -> bool:
	if minf(w[0].x, w[1].x) > pos.x + RADIUS or maxf(w[0].x, w[1].x) < pos.x - RADIUS \
			or minf(w[0].y, w[1].y) > pos.y + RADIUS or maxf(w[0].y, w[1].y) < pos.y - RADIUS:
		return false
	var near := Geometry2D.get_closest_point_to_segment(pos, w[0], w[1])
	var gap := pos.distance_to(near)
	if gap >= RADIUS or gap < 0.0001:
		return false
	var out := (pos - near) / gap
	pos = near + out * RADIUS
	vel -= out * minf(0.0, vel.dot(out))
	return true
