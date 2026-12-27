class_name TruckBrain
extends RivalBrain
## O jeito de dirigir do Blindado (ADR-116), no espírito do comboio de Uncharted 4: um peso que derrapa,
## encosta no muro de propósito e usa a pista inteira. O caminho (`s`, `x`) continua na `BikeSim`; o corpo
## atravessado é `BikeSim.slip`.
##
## De longe: RIDE e, de vez em quando, SWAY (joga o corpo no muro). Encontro de frente: RAM (atropela), passa
## de lado metralhando ou BROADSIDE (atravessa na pista). Depois do encontro: segue para o próximo ou SPIN
## (cavalo de pau) e CHASE: alcança você por trás, WINDUP (abre para o muro dele), LUNGE (vem espremer).
## Errou, bate no muro e fica zonzo (STUN): é a hora de bater nele.
## DASH (ADR-167): acende a turbina, trava a linha em que você está e arranca, de frente ou por trás.

enum Move { RIDE, SWAY, RAM, BROADSIDE, SPIN, CHASE, WINDUP, LUNGE, STUN, DASH }

const PARTS: Array[float] = [0.3, 0.6, 0.85]  ## vida perdida em que quebram: limpa-trilho, blindagem e torre (ADR-167)
const LOCK_DISTANCE := 27.0  ## m: daqui em diante o atropelo não corrige mais a mira (ADR-72)
const MEET := 95.0  ## m: escolhe o que fazer no encontro
const SIDE_GAP := 3.2  ## m de lado na passada em que só metralha
const BROADSIDE_SLIP := 1.25  ## rad
const BROADSIDE_SPEED := 17.0
const WINDUP_TIME := 0.9
const LUNGE_SPEED := 23.0  ## m/s de lado
const STUN_TIME := 1.0  ## ADR-167: 1,5 → 1,0
const DASH_WARN := 0.75  ## s de turbina acesa antes da arrancada
const DASH_TIME := 1.7
const DASH_SPEED := 82.0  ## m/s
const DASH_FROM := Vector2(38.0, 175.0)  ## m até você
const CHASE_LIMIT := 11.0  ## s: não alcançou, desiste
const CLOSE_IN := 11.0  ## m/s: quanto ele se deixa ficar ao fechar em diagonal
const CHASE_LEAD := 7.0  ## m à sua frente, para você o ver antes de ele vir
const CHASE_TOP := 72.0  ## m/s
const WALL_ROOM := 1.6  ## m do muro ao meio do caminhão quando ele encosta
const SLOW := 11.0  ## m/s pela pista: abaixo disso você é um alvo parado, e ele vem por cima (ADR-182)
const RUN_OUT := 0.9  ## s que ele segue depois de cruzar, antes do cavalo de pau: volta com embalo, e você o vê vir
const DASH_TRACK := 32.0  ## m: a arrancada corrige a linha até aqui
const EXPOSED := {Move.BROADSIDE: 1.25, Move.STUN: 1.5}
const CORE := 1.25  ## × no dano que ele leva com o núcleo à mostra  ## × no dano que ele leva

var move := Move.RIDE
var move_time := 0.0
var side := 1.0  ## lado da pista (±x) da manobra
var furious := false
var ram_chance := 0.42
var broadside_chance := 0.32
var chase_chance := 0.8
var landed := false  ## o golpe de lado pegou alguém
var bashes := 0  ## batidas no muro (testes)
var _slip_speed := 0.0
var _side_speed := 0.0
var _sway_wait := 2.5
var _spin_wait := 0.0
var _met := false
var _lock_x := NAN
var _turned := 1.0
var _turn_back := false
var _spun := false  ## no cavalo de pau, já virou
var _in_place := 0.0
var _touching := false
var _line_speed := 0.0
var core := false  ## a blindagem caiu
var dash_every := 9.0
var _dash_wait := 6.0


func exposed() -> float:
	return float(EXPOSED.get(move, 1.0)) * (CORE if core else 1.0)


## Ocupado demais para atirar: só zonzo. Nas manobras a torre continua (ADR-167).
func busy() -> bool:
	return move == Move.STUN


func _plan(dt: float) -> BikeIntent:
	_sway_wait -= dt
	_spin_wait -= dt
	_dash_wait -= dt
	move_time += dt
	if hold or boosting or target == null or me.is_off_track():
		_to(Move.RIDE)
		_lean_body(0.0, dt)
		return super(dt)
	if me.hit_wall and not _touching and absf(_side_speed) > 5.0:
		bashes += 1
	_touching = me.hit_wall
	match move:
		Move.RIDE, Move.RAM:
			_ride(dt)
		Move.SWAY:
			_sway(dt)
		Move.BROADSIDE:
			_broadside(dt)
		Move.SPIN:
			_spin(dt)
		Move.CHASE:
			_chase(dt)
		Move.WINDUP:
			_windup(dt)
		Move.LUNGE:
			_lunge(dt)
		Move.STUN:
			_stun(dt)
		Move.DASH:
			_dash(dt)
	return _intent


## Você andando pela pista no sentido dele (m/s); de lado ou parado dá quase zero.
func _pace_of() -> float:
	return target.course().x * me.direction


## Quem quase não anda pela pista não foge nem vem: se está à frente, é encontro (ADR-182).
func head_on() -> bool:
	if absf(_pace_of()) < SLOW:
		return along_distance(me, target) > -10.0
	return _pace_of() < 0.0


func _to(next: Move) -> void:
	if next == move:
		return
	move = next
	move_time = 0.0
	_in_place = 0.0
	if next == Move.RIDE:
		_side_speed = 0.0


## Tem muro nesse lado? Na Serra a borda de dentro é aberta: lá ele não encosta.
func has_wall(at_side: float) -> bool:
	if at_side > 0.0 or me.track.field == null:
		return true
	for soon: float in [0.0, 0.4, 0.8]:  # e continua tendo até ele encostar
		if not me.track.field.guarded(me.track.wrap_s(me.s + me.direction * me.speed * soon)):
			return false
	return true


# --- De longe e de frente ------------------------------------------------------------------------

func _ride(dt: float) -> void:
	var ahead := along_distance(me, target)
	if not head_on():
		if _met and ahead < 0.0:
			_spin_wait = RUN_OUT
		_met = false
		if ahead > 4.0 and _spin_wait <= 0.0 and not _shy():
			_to(Move.CHASE)
		elif _spin_wait <= 0.0:
			_start_spin()
		else:
			_free(dt, target.x)
		return
	if ahead < -10.0 and _met:
		_met = false
		_to(Move.RIDE)
		_turn_back = rng.randf() < chase_chance
		_spin_wait = RUN_OUT
	if ahead < -10.0 and _spin_wait <= 0.0 and (_turn_back or absf(_pace_of()) < SLOW) and not _shy():
		_turn_back = false
		_start_spin()  # você ficou para trás: ele volta em vez de dar a volta na pista
		return
	if _can_dash(ahead):
		_start_dash()
		return
	if ahead > MEET + 45.0 and _sway_wait <= 0.0:
		_start_sway()
		return
	if ahead > 0.0 and ahead < MEET and not _met:
		_met = true
		_lock_x = NAN
		var roll := rng.randf()
		if roll < broadside_chance and ahead > MEET * 0.7:
			side = 1.0 if rng.randf() < 0.5 else -1.0
			_to(Move.BROADSIDE)
			return
		_to(Move.RAM if roll < broadside_chance + ram_chance else Move.RIDE)
		pass_distance = 0.0 if move == Move.RAM else SIDE_GAP
	# Nos últimos metros trava a linha onde você estava: dá para sair da frente.
	if move == Move.RAM and ahead > 0.0 and ahead < LOCK_DISTANCE:
		if is_nan(_lock_x):
			_lock_x = target.x
		pass_distance = (_lock_x - target.x) * me.direction
	if ahead > MEET * 1.6 and seek_x != null:
		_free(dt, seek_x)  # esfera de boost no caminho
		return
	_free(dt, target.x + me.direction * (pass_distance if ahead > 0.0 and ahead < MEET * 1.6 and not is_nan(pass_distance) else 0.0))


## Pilotagem comum, com a traseira solta: entra de lado nas curvas da pista e sai do rumo ao virar.
func _free(dt: float, goal: float) -> void:
	_cruise(goal)
	_lean_body(clampf(bend() * 24.0, -0.55, 0.55) * smoothstep(18.0, 34.0, me.speed) + me.heading * 0.6, dt)


## Curva da pista à frente, em rad por metro; positivo = para a direita dele.
func bend() -> float:
	var next := me.track.tangent(me.track.wrap_s(me.s + 6.0 * me.direction)) * me.direction
	return next.dot(me.track.outward(me.s) * me.direction) / 6.0


## Joga o corpo no muro mais perto e volta.
func _start_sway() -> void:
	side = signf(me.x) if absf(me.x) > 1.0 else (1.0 if rng.randf() < 0.5 else -1.0)
	if not has_wall(side):
		side = -side
	_sway_wait = rng.randf_range(2.6, 4.6) * (0.7 if furious else 1.0)
	if move != Move.CHASE:
		_to(Move.SWAY)


func _sway(dt: float) -> void:
	_drive(1.0)
	if not has_wall(side) or move_time > 2.4 or not head_on():
		_to(Move.RIDE)
		return
	if me.hit_wall and move_time > 0.1:
		_rebound(5.0)
		_to(Move.RIDE)
		return
	_shift(side * 13.0, 30.0, dt)
	_lean_body(side * me.direction * 0.34, dt)


# --- Atravessado ---------------------------------------------------------------------------------

## Trava as rodas e atravessa: fecha uns sete metros da pista. Sobra lugar nas pontas, e o flanco fica à mostra.
func _broadside(dt: float) -> void:
	var ahead := along_distance(me, target)
	if ahead < -8.0 or move_time > 3.2 or not head_on():
		_met = false
		_start_spin(signf(me.slip))
		return
	if move_time < 0.55 or is_nan(_lock_x):
		_lock_x = clampf(target.x, -_edge() + 2.6, _edge() - 2.6)
	_drive(0.0)
	me.speed = move_toward(me.speed, BROADSIDE_SPEED, 26.0 * dt)
	_shift(clampf((_lock_x - me.x) * 2.0, -8.0, 8.0), 30.0, dt)
	_lean_body(side * BROADSIDE_SLIP, dt, 26.0)


# --- Cavalo de pau -------------------------------------------------------------------------------

## A traseira passa à frente: escorrega no sentido em que ia, vira meia-volta e sai cantando pneu.
func _start_spin(turn: float = 0.0) -> void:
	_turned = turn if turn != 0.0 else (1.0 if me.x * me.direction < 0.0 else -1.0)
	side = _turned * me.direction  # a traseira varre para o outro lado, e pode levar o muro junto
	_spun = false
	_to(Move.SPIN)


func _spin(dt: float) -> void:
	_drive(0.0)
	var facing := me.slip * _turned
	if not _spun and move_time < 2.0:
		me.speed = move_toward(me.speed, 3.0, 78.0 * dt)
		# Gira tanto quanto perde embalo: chega a 90° quase parado.
		var want := lerpf(PI * 0.55, 0.4, clampf(me.speed / 40.0, 0.0, 1.0))
		_slip_speed = move_toward(_slip_speed, _turned * clampf((want - facing) * 8.0, 1.8, 5.4), 26.0 * dt)
		me.slip += _slip_speed * dt
		_shift(side * 5.0, 14.0, dt)
		if me.slip * _turned >= PI * 0.5:
			me.direction = -me.direction
			me.heading = 0.0
			me.slip -= PI * _turned
			_spun = true
		return
	_side_speed = move_toward(_side_speed, 0.0, 20.0 * dt)
	me.lateral_velocity = _side_speed
	_intent.throttle = 1.0
	me.speed = minf(me.stats.max_speed, me.speed + 42.0 * dt)
	_slip_speed = move_toward(_slip_speed, _turned * clampf(-facing * 4.6, 0.4, 5.6), 30.0 * dt)
	me.slip = minf(0.0, facing + absf(_slip_speed) * dt) * _turned
	if absf(me.slip) < 0.05 or move_time > 4.0:
		_spin_wait = 1.0 if not head_on() and not _shy() and rng.randf() < 0.9 else 0.0
		_spin_wait = 0.0 if along_distance(me, target) > 4.0 else _spin_wait
		_to(Move.RIDE)


# --- Perseguição ---------------------------------------------------------------------------------

func _shy() -> bool:
	return target.is_off_track() or target.untouchable()


## Vem por trás pelo lado com mais pista, jogando o corpo no muro enquanto está longe.
func _chase(dt: float) -> void:
	var ahead := along_distance(me, target)
	if head_on():
		_to(Move.RIDE)
		return
	if move_time > CHASE_LIMIT or _shy():
		_start_spin()
		return
	if ahead > 25.0 or move_time < dt * 1.5:
		side = 1.0 if target.x < 0.0 else -1.0
		if not has_wall(side):
			side = -side
	_drive(1.0)
	if _can_dash(ahead):
		_start_dash()
		return
	if ahead > 40.0:
		if _sway_wait <= 0.0 and has_wall(side):
			_shift(side * 13.0, 30.0, dt)
			_lean_body(side * me.direction * 0.34, dt)
			if me.hit_wall:
				_rebound(5.0)
				_sway_wait = rng.randf_range(2.2, 3.4)
		else:
			_go(target.x + side * 3.0, 7.0, dt)
		me.speed = move_toward(me.speed, minf(CHASE_TOP, _pace_of() + 34.0), 26.0 * dt)
		return
	_go(target.x + side * 4.9, 9.0, dt)
	_pace(ahead + CHASE_LEAD, dt)
	_in_place = _in_place + dt if absf(ahead + CHASE_LEAD) < 3.0 and absf(target.x + side * 4.9 - me.x) < 2.0 else 0.0
	if _in_place > 0.3:
		_to(Move.WINDUP)


## Abre para o muro dele e encosta: é o aviso. Enquanto isso, casa a velocidade com a sua.
func _windup(dt: float) -> void:
	if head_on() or _shy():
		_to(Move.RIDE)
		return
	_drive(1.0)
	_pace(along_distance(me, target) + CHASE_LEAD - 1.0, dt)
	_shift(clampf((side * me.track.half_width - me.x) * 5.0, -11.0, 11.0), 40.0, dt)
	_lean_body(side * me.direction * 0.3, dt)
	if move_time >= WINDUP_TIME * (0.8 if furious else 1.0):
		landed = false
		_line_speed = _pace_of()
		_to(Move.LUNGE)


## Vem espremer: atravessa a pista até o outro muro. Quem freou (ou acelerou) o vê passar.
func _lunge(dt: float) -> void:
	_drive(0.3)
	me.speed = move_toward(me.speed, maxf(8.0, _line_speed - CLOSE_IN), 45.0 * dt)  # decidido: não corrige mais
	_shift(-side * LUNGE_SPEED, 90.0, dt)
	_lean_body(-side * me.direction * 0.42, dt, 40.0)
	var far := -side
	if not has_wall(far) and me.x * far > _edge() - 2.0:
		_to(Move.RIDE)
		_spin_wait = 0.6
		return
	if me.hit_wall and move_time > 0.15 and signf(me.x) == far:
		_rebound(3.0)
		me.speed *= 0.6
		_to(Move.STUN)
	elif move_time > 2.0:
		_to(Move.RIDE)


## Bateu de cheio no muro: solta vapor, quase parado e torto. Se pegou você no caminho, se refaz logo.
func _stun(dt: float) -> void:
	_drive(0.0)
	me.speed = move_toward(me.speed, 8.0, 24.0 * dt)
	_side_speed = move_toward(_side_speed, 0.0, 6.0 * dt)
	me.lateral_velocity = _side_speed
	_lean_body(side * me.direction * 0.5, dt, 30.0)
	if move_time < STUN_TIME * (0.45 if landed else 1.0) * (0.8 if furious else 1.0):
		return
	if not head_on() and along_distance(me, target) > 6.0 and rng.randf() < 0.35:
		_to(Move.CHASE)
	elif not head_on():
		_start_spin()
	else:
		_to(Move.RIDE)


# --- Arrancada -----------------------------------------------------------------------------------

func _can_dash(ahead: float) -> bool:
	return _dash_wait <= 0.0 and ahead > DASH_FROM.x and ahead < DASH_FROM.y and not _shy() and absf(me.slip) < 0.4


func _start_dash() -> void:
	_dash_wait = dash_every * rng.randf_range(0.8, 1.2)
	_lock_x = NAN
	_to(Move.DASH)


## A linha trava quando a turbina pega: saiu dela, ele passa direto. Depois dá meia-volta.
func _dash(dt: float) -> void:
	var ahead := along_distance(me, target)
	_drive(1.0)
	if move_time < DASH_WARN:
		me.speed = move_toward(me.speed, 30.0, 30.0 * dt)
		_go(target.x, 9.0, dt)
		return
	if is_nan(_lock_x):
		_lock_x = clampf(target.x, -_edge(), _edge())
	me.speed = move_toward(me.speed, DASH_SPEED, 120.0 * dt)
	if ahead > DASH_TRACK:
		_lock_x = move_toward(_lock_x, clampf(target.x, -_edge(), _edge()), 16.0 * dt)
	_shift(clampf((_lock_x - me.x) * 4.0, -15.0, 15.0), 60.0, dt)
	_lean_body(0.0, dt)
	if ahead < -12.0 or move_time > DASH_WARN + DASH_TIME:
		me.speed = minf(me.speed, me.stats.max_speed)
		_met = false
		_to(Move.RIDE)
		if ahead < 0.0:
			_turn_back = true
			_spin_wait = RUN_OUT * 0.6


# --- Peso ----------------------------------------------------------------------------------------

func _edge() -> float:
	return me.track.half_width - WALL_ROOM


## Segue o rumo da pista; o lado quem dá é `_shift`.
func _drive(throttle: float) -> void:
	_intent.throttle = throttle
	_intent.brake = 0.0
	_intent.steer = clampf(-me.heading * 5.0, -1.0, 1.0)


## Velocidade de lado (m/s em x) com inércia de muitas toneladas.
func _shift(want: float, accel: float, dt: float) -> void:
	_side_speed = move_toward(_side_speed, want, accel * dt)
	me.lateral_velocity = _side_speed


func _go(goal: float, fastest: float, dt: float) -> void:
	_shift(clampf((clampf(goal, -_edge(), _edge()) - me.x) * 2.4, -fastest, fastest), 34.0, dt)
	_lean_body(clampf(bend() * 24.0, -0.55, 0.55) + _side_speed * me.direction * 0.02, dt)


## Emparelha: `gap` = m que faltam para o lugar.
func _pace(gap: float, dt: float) -> void:
	me.speed = move_toward(me.speed, clampf(_pace_of() + clampf(gap * 1.4, -14.0, 22.0), 6.0, CHASE_TOP), 34.0 * dt)


func _rebound(speed: float) -> void:
	_side_speed = -signf(me.x) * speed
	me.lateral_velocity = _side_speed


## Leva o corpo atravessado até `want` (rad), com mola: passa um pouco do ponto e volta.
func _lean_body(want: float, dt: float, stiff: float = 22.0) -> void:
	_slip_speed += ((want - me.slip) * stiff - _slip_speed * sqrt(stiff) * 1.5) * dt
	me.slip = clampf(me.slip + _slip_speed * dt, -PI, PI)
