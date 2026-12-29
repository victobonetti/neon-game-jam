class_name BikeRig
extends RefCounted
## A moto de peças que reagem (ADR-186). Só conta: recebe o que a moto está fazendo e diz onde cada uma das 32 peças
## está, quanto cada jato cospe e quanto cada canal aceso brilha. Quem desenha é o `MechBike`.
## Duas camadas: os MECANISMOS (abrem, travam no batente e fecham, em sequência) e a FOLGA (cada peça é presa por uma
## mola, que leva tranco de golpe, pouso, esquiva e batente). Espaço da moto: origem no chão, −Z à frente.

enum { CORE, BARS, JAW, CANARD_L, CANARD_R, CHEEK_L, CHEEK_R, SHOULDER_L, SHOULDER_R, PANEL_L, PANEL_R, JET_FL, JET_FR, JET_RL, JET_RR,
		KEEL, POD_L, POD_R, TOP_L, TOP_R, LOW_L, LOW_R, NOZZLE_L, NOZZLE_R, FIN_L, FIN_R, WING_L, WING_R, FLAP, VISOR, SINK, TAIL }
const COUNT := 32
const NAMES: Array[String] = ["CORE", "BARS", "JAW", "CANARD_L", "CANARD_R", "CHEEK_L", "CHEEK_R", "SHOULDER_L", "SHOULDER_R", "PANEL_L", "PANEL_R", "JET_FL", "JET_FR", "JET_RL", "JET_RR",
		"KEEL", "POD_L", "POD_R", "TOP_L", "TOP_R", "LOW_L", "LOW_R", "NOZZLE_L", "NOZZLE_R", "FIN_L", "FIN_R", "WING_L", "WING_R", "FLAP", "VISOR", "SINK", "TAIL"]
## Jatos: 0–3 turbinas (esq. alta, esq. baixa, dir. alta, dir. baixa), 4–7 manobra (FE, FD, TE, TD), 8 e 9 retros do
## bico, 10 o pós-queimador do meio, 11–14 vapor dos respiros e das turbinas.
const JETS := 16

## Em volta de que ponto cada peça gira; o lado direito é o espelho.
const PIVOT := {
	JAW: Vector3(0, 0.62, -0.78), CANARD_L: Vector3(-0.27, 0.675, -1.15), CHEEK_L: Vector3(-0.19, 0.84, -0.78),
	SHOULDER_L: Vector3(-0.21, 0.92, -0.3), PANEL_L: Vector3(-0.39, 0.74, -0.76), JET_FL: Vector3(-0.27, 0.57, -0.72), JET_RL: Vector3(-0.27, 0.57, -0.15),
	KEEL: Vector3(0, 0.45, -0.15), POD_L: Vector3(-0.24, 0.65, 0.45), TOP_L: Vector3(-0.375, 0.88, 0.69), LOW_L: Vector3(-0.375, 0.42, 0.69), NOZZLE_L: Vector3(-0.375, 0.65, 1.35),
	FIN_L: Vector3(-0.13, 1.03, 0.86), WING_L: Vector3(-0.12, 1.01, 0.86), FLAP: Vector3(0, 1.1, 0.87), VISOR: Vector3(0, 0.96, -0.8),
	SINK: Vector3(0, 1.08, 0.72), TAIL: Vector3(0, 0.95, 0.5),
}


## Um mecanismo: vai de 0 a 1, bate no fim do curso e quica um pouco.
class Servo:
	var x := 0.0
	var v := 0.0
	var clack := 0.0  ## m/s da batida neste passo, + no batente aberto, − no fechado
	var pull: float
	var drag: float

	func _init(p_pull: float, p_drag: float) -> void:
		pull = p_pull
		drag = p_drag

	func step(want: float, dt: float) -> float:
		clack = 0.0
		for _k in 2:
			var h := dt * 0.5
			v += ((want - x) * pull - v * drag) * h
			x += v * h
			if x > 1.0 or x < 0.0:
				x = clampf(x, 0.0, 1.0)
				if absf(v) > 1.5:
					clack = v
				v *= -0.28
		return x


var pose := PackedVector4Array()  ## para o shader: giro e lugar de cada peça
var jets := PackedFloat32Array()  ## 0 a ~2: força de cada jato
var lamps := Vector4(1, 0, 0, 0)  ## farol, turbina, respiros, freio
var wear := 0.0  ## 0 a 1: moto batida; as peças ficam frouxas
var lost := {}  ## peças que caíram
var events: Array[StringName] = []  ## neste passo: open, shut, turbo, vent, brake
var bars := Transform3D.IDENTITY

var gas := Servo.new(260.0, 21.0)
var second := Servo.new(230.0, 19.0)  ## a carcaça de baixo, um tempo depois
var mouth := Servo.new(320.0, 24.0)  ## os bocais
var over := Servo.new(210.0, 17.0)  ## turbo
var halt := Servo.new(420.0, 26.0)  ## freio
var lid := Servo.new(300.0, 26.0)  ## a pálpebra do farol
var cool := Servo.new(150.0, 15.0)  ## o radiador que sobe
var side := 0.0  ## −1 a 1: força pedida para o lado, + = direita
var turn := 0.0  ## rad/s, + = esquerda
var ratio := 0.0
var _side_v := 0.0
var _heat := 0.0  ## o que a turbina ainda guarda de calor
var _burn := 0.0  ## s de turbo acumulado: decide quanto vapor sai depois
var _vent := 0.0  ## s de vapor que faltam
var _sigh := 0.0  ## s de vapor curto das turbinas, ao soltar o acelerador
var _slam := 0.0  ## clarão de ignição
var _was_turbo := false
var _was_gas := false
var _was_brake := false
var _was_air := false
var _fall := 0.0
var _t := randf() * 20.0
var _at := PackedVector3Array()  ## folga de cada peça
var _at_v := PackedVector3Array()
var _rot := PackedVector3Array()
var _rot_v := PackedVector3Array()
var _awake := {}


func _init() -> void:
	pose.resize(COUNT * 2)
	jets.resize(JETS)
	_at.resize(COUNT)
	_at_v.resize(COUNT)
	_rot.resize(COUNT)
	_rot_v.resize(COUNT)
	pose[1] = Vector4(0, 0, 0, 1)
	pose[0] = Vector4(0, 0, 0, 1)
	_pose_all()


static var _pivots := PackedVector3Array()


## O eixo de uma peça. A da direita vem logo depois da sua gêmea da esquerda.
static func pivot_of(part: int) -> Vector3:
	if _pivots.is_empty():
		for i in COUNT:
			_pivots.append(PIVOT[i] if PIVOT.has(i) else (PIVOT.get(i - 1, Vector3.ZERO) as Vector3) * Vector3(-1, 1, 1))
		_pivots[CORE] = Vector3.ZERO
		_pivots[BARS] = Vector3.ZERO
	return _pivots[part]


## Um tranco na mola de uma peça: `push` em m/s, `spin` em rad/s.
func kick(part: int, push: Vector3, spin: Vector3 = Vector3.ZERO) -> void:
	_at_v[part] += push
	_rot_v[part] += spin
	_awake[part] = true


## Tranco na moto toda, um pouco diferente em cada peça.
func rattle(amount: float, push: Vector3 = Vector3.DOWN) -> void:
	for part in range(2, COUNT):
		var r := Vector3(sin(part * 12.9), sin(part * 78.2), sin(part * 37.7))
		kick(part, (push + r * 0.35) * amount * 0.5, r * amount * 3.0)


## Golpe: `from` +1 da direita, −1 da esquerda, 0 de frente. As chapas desse lado afundam e abrem.
func hit(amount: float, from: float) -> void:
	amount = clampf(amount, 0.15, 1.2)
	rattle(amount * 0.5, Vector3(-from, 0.3, 0.4))
	if from != 0.0:
		for left: int in [CANARD_L, CHEEK_L, SHOULDER_L, PANEL_L, POD_L, FIN_L, WING_L]:
			var part := left + (1 if from > 0.0 else 0)
			kick(part, Vector3(-from * 3.2, 0.4, 0.8) * amount, Vector3(0.0, from * 16.0, -from * 12.0) * amount)
	else:
		for part: int in [JAW, VISOR, CHEEK_L, CHEEK_R, CANARD_L, CANARD_R]:
			kick(part, Vector3(0, 0.4, 2.0) * amount, Vector3(8.0 * amount, 0, 0))


## Esquiva para `way` (espaço da moto): a moto dá um coice e as peças ficam para trás.
func dash(way: Vector3) -> void:
	rattle(0.55, -way)
	_slam = 1.0
	for s: float in [-1.0, 1.0]:
		var r := 1 if s > 0.0 else 0
		kick(POD_L + r, -way * 2.0 + Vector3(s * 0.8, 0, 0), Vector3(0, way.x * 6.0, 0))
		kick(SHOULDER_L + r, -way * 1.2, Vector3(0, 0, -s * 7.0))
		kick(PANEL_L + r, -way * 1.2, Vector3(0, s * 8.0, 0))
		kick(FIN_L + r, Vector3.ZERO, Vector3(way.z * 9.0, 0, -way.x * 9.0))


## `p`: speed (m/s), top (m/s), accel (m/s², à frente), side (m/s², + = direita), yaw_rate (rad/s, + = esquerda), lean, gas (−1 a
## 1; ausente = tirado da aceleração), turbo, air, fall (m/s), still (piloto fora).
func step(dt: float, p: Dictionary) -> void:
	events.clear()
	if dt <= 0.0:
		return
	dt = minf(dt, 0.05)
	_t += dt
	var speed: float = p.get("speed", 0.0)
	var accel: float = p.get("accel", 0.0)
	var turbo: bool = p.get("turbo", false)
	var air: bool = p.get("air", false)
	ratio = clampf(speed / maxf(p.get("top", 50.0), 1.0), 0.0, 1.3)
	side = lerpf(side, clampf(float(p.get("side", 0.0)) / 24.0, -1.0, 1.0), 1.0 - exp(-14.0 * dt))
	turn = lerpf(turn, clampf(p.get("yaw_rate", 0.0), -4.0, 4.0), 1.0 - exp(-12.0 * dt))
	var push := smoothstep(1.5, 9.0, accel)
	var want := maxf(push, smoothstep(0.3, 0.8, ratio) * 0.62)
	if p.has("gas"):  # quem tem o acelerador na mão não espera a moto andar
		want = clampf(float(p.gas), 0.0, 1.0) * (0.62 + 0.38 * push)
	var brake := smoothstep(7.0, 18.0, -accel) * smoothstep(1.5, 6.0, speed)
	if p.has("gas"):  # mudar de lado com o acelerador fundo não é frear
		brake *= 1.0 - 0.85 * clampf(float(p.gas), 0.0, 1.0)
	elif accel < -9.0:
		want = 0.0
	if turbo:
		want = 1.0
		brake = 0.0
	gas.step(want, dt)
	second.step(gas.x if want > 0.05 else 0.0, dt)
	mouth.step(second.x * 0.75 + (0.25 if turbo else 0.0), dt)
	over.step(1.0 if turbo else 0.0, dt)
	halt.step(brake, dt)
	lid.step(clampf(0.35 + 0.4 * want + (0.4 if turbo else 0.0) - 0.45 * brake, 0.0, 1.0), dt)
	_signals(dt, want, brake, turbo)
	if air:
		_fall = maxf(0.0, p.get("fall", 0.0))
	elif _was_air:
		land(_fall)
	_was_air = air
	_shake(dt, speed)
	_glow(dt, want, turbo, air)
	_pose_all()


## Pouso: tudo afunda, bate e chacoalha.
func land(fall: float) -> void:
	var k := clampf(0.35 + fall * 0.09, 0.35, 1.3)
	rattle(k, Vector3(0, -1.6, 0))
	kick(KEEL, Vector3(0, 2.4 * k, 0))
	for part: int in [WING_L, CANARD_L]:
		kick(part, Vector3.ZERO, Vector3(0, 0, 10.0 * k))
		kick(part + 1, Vector3.ZERO, Vector3(0, 0, -10.0 * k))
	kick(JAW, Vector3.ZERO, Vector3(-7.0 * k, 0, 0))


## O que acontece uma vez só, na virada de um estado para o outro.
func _signals(dt: float, want: float, brake: float, turbo: bool) -> void:
	if turbo and not _was_turbo:
		events.append(&"turbo")
		_slam = 1.4
		rattle(0.5, Vector3(0, 0, 1.4))
	if turbo:
		_burn = minf(_burn + dt, 1.8)
	elif _was_turbo:  # desligou: o radiador sobe e solta o vapor
		_vent = 0.35 + _burn * 0.55
		_burn = 0.0
		events.append(&"vent")
	_was_turbo = turbo
	_vent = maxf(0.0, _vent - dt)
	cool.step(1.0 if _vent > 0.0 else 0.0, dt)
	var on := want > 0.3
	if on and not _was_gas:
		events.append(&"open")
		_slam = maxf(_slam, 0.7)
	elif not on and _was_gas:
		events.append(&"shut")
		_sigh = 0.22
	_was_gas = on
	_sigh = maxf(0.0, _sigh - dt)
	if brake > 0.5 and not _was_brake:
		events.append(&"brake")
		for part: int in [FLAP, CANARD_L, CANARD_R]:
			kick(part, Vector3.ZERO, Vector3(5.0, 0, 0))
	_was_brake = brake > 0.5 or (_was_brake and brake > 0.2)
	_slam = maxf(0.0, _slam - dt * 5.0)
	# O fim do curso é metal com metal: quem segura a peça sente.
	for pair: Array in [[gas, TOP_L, 0.05], [second, LOW_L, 0.05]]:
		var servo: Servo = pair[0]
		if servo.clack != 0.0:
			for r in 2:
				kick(POD_L + r, Vector3(0, 0, -servo.clack * float(pair[2])), Vector3(servo.clack * 0.25, 0, 0))
				kick(int(pair[1]) + r, Vector3.ZERO, Vector3(servo.clack * 0.5, 0, 0))
	if halt.clack != 0.0:
		kick(TAIL, Vector3.ZERO, Vector3(-halt.clack * 0.2, 0, 0))


## A folga: cada peça na sua mola, frouxa quando a moto está batida.
func _shake(dt: float, speed: float) -> void:
	var stiff := lerpf(3400.0, 900.0, wear)
	var drag := lerpf(23.0, 9.0, wear)
	if wear > 0.02 and speed > 4.0:  # chapa solta bate com o vento
		for part: int in [PANEL_L, PANEL_R, CHEEK_L, CHEEK_R, SHOULDER_L, SHOULDER_R, FIN_L, FIN_R, JAW, TOP_L, TOP_R]:
			var n := sin(_t * (37.0 + part * 3.1)) * wear * minf(ratio, 1.0)
			kick(part, Vector3(n * 6.0, n * 3.0, 0) * dt, Vector3(n * 30.0, n * 40.0, n * 25.0) * dt)
	if _awake.is_empty():
		return
	var turns := 2 if dt > 0.011 else 1
	var h := dt / turns
	for part: int in _awake.keys():
		for _k in turns:
			_at_v[part] += (-_at[part] * stiff - _at_v[part] * drag) * h
			_at[part] = (_at[part] + _at_v[part] * h).limit_length(0.09)
			_rot_v[part] += (-_rot[part] * stiff * 0.6 - _rot_v[part] * drag * 0.8) * h
			_rot[part] = (_rot[part] + _rot_v[part] * h).limit_length(0.55)
		if _at[part].length_squared() + _rot[part].length_squared() * 0.05 < 1e-7 and _at_v[part].length_squared() + _rot_v[part].length_squared() < 1e-3:
			_at[part] = Vector3.ZERO
			_rot[part] = Vector3.ZERO
			_awake.erase(part)


func _glow(dt: float, want: float, turbo: bool, air: bool) -> void:
	var flick := 1.0 + 0.12 * sin(_t * 61.0) + 0.08 * sin(_t * 97.0)
	_heat = move_toward(_heat, 1.0 if turbo else want * 0.6, dt * (3.5 if turbo else 1.1))
	var lazy := 0.16 + 0.03 * sin(_t * 9.0)
	for i in 4:
		var vector := clampf(side * (-0.25 if i < 2 else 0.25) + turn * (0.07 if i < 2 else -0.07), -0.25, 0.35)  # a de fora empurra mais
		jets[i] = maxf(lazy, want * (0.75 + vector) + (0.95 if turbo else 0.0)) * flick * (1.0 - 0.8 * halt.x) + _slam * 0.5
	# Jatos de manobra: cospem para o lado contrário ao que ela vai. Na virada, os da frente e os de trás se opõem.
	for i in 4:
		var s := -1.0 if i % 2 == 0 else 1.0
		var ahead := 1.0 if i < 2 else -1.0
		var ask := -side * s + turn * s * ahead * 0.22
		jets[4 + i] = clampf(ask * 1.25 - 0.12, 0.0, 1.2) * flick + (0.13 + 0.04 * sin(_t * 5.0 + i) if not air else 0.0) + _slam * 0.3
	jets[8] = halt.x * 1.1 * flick
	jets[9] = jets[8]
	jets[10] = over.x * 1.2 * flick + (_slam * 0.7 if turbo else 0.0)
	var steam := smoothstep(0.0, 0.25, _vent)
	jets[11] = steam
	jets[12] = steam
	jets[13] = _sigh * 3.5
	jets[14] = jets[13]
	var sick := 1.0 if wear < 0.75 or sin(_t * 43.0) + sin(_t * 17.3) > -0.5 else 0.15  # farol falhando
	lamps = Vector4((1.2 + 1.6 * lid.x + over.x * 2.0) * sick, 0.35 + _heat * 2.6 + _slam * 2.0, (gas.x * 0.5 + _heat * 1.5 * over.x + cool.x * 2.4 + wear * 1.1) * (0.85 + 0.15 * flick), 0.35 + halt.x * 5.0)


## Onde cada peça está agora.
func _pose_all() -> void:
	var run := minf(ratio, 1.0)
	var breath := sin(_t * 2.1)
	var low := 1.0 - run
	var a := gas.x
	var b := second.x
	var o := over.x
	var k := halt.x
	_put(BARS, bars.basis.get_rotation_quaternion(), bars.origin)
	_place(TAIL, Vector3(-0.03 * o + 0.02 * k, 0, 0), Vector3.ZERO)
	_place(JAW, Vector3(-0.24 * k - 0.05 * o - 0.012 * (breath + 1.0) * low, 0, 0), Vector3(0, -0.012 * k, 0.0))
	_place(VISOR, Vector3(0.05 * lid.x - 0.018, 0, 0), Vector3(0, 0.008 * lid.x, 0.03 * o))
	_place(KEEL, Vector3(0.02 * a - 0.03 * k, 0, 0), Vector3(0, -0.02 * low * (1.0 + 0.4 * breath) + 0.012 * run, 0.0))
	var tail := _frame(TAIL)
	_hang(FLAP, tail, Vector3(-0.85 * k + 0.06 * o, 0, 0), Vector3.ZERO)
	_hang(SINK, tail, Vector3(-0.12 * cool.x, 0, 0), Vector3(0, 0.085 * cool.x + 0.02 * o, 0))
	for r in 2:
		var s := 1.0 if r == 1 else -1.0
		var bank := side * s  # + quando este lado é o de dentro do movimento
		_place(CANARD_L + r, Vector3(0.95 * k - 0.3 * side * s + 0.05 * breath * low, -s * 0.5 * o - s * 0.18 * run * (1.0 - k), s * (0.22 * o - 0.1 * low)), Vector3.ZERO)
		_place(CHEEK_L + r, Vector3(0.3 * k + 0.04 * cool.x, -s * 0.06 * o - s * 0.42 * k, -s * 0.12 * k), Vector3(s * (0.045 * o + 0.012 * a), 0, 0.05 * o - 0.03 * k))
		_place(SHOULDER_L + r, Vector3(0.1 * o + 0.05 * cool.x, 0, -s * (0.08 * o + 0.08 * cool.x + 0.05 * a)), Vector3(s * (0.045 * maxf(o, cool.x) + 0.02 * a), 0.02 * maxf(o, cool.x) + 0.012 * a, 0.03 * o + 0.05 * a))
		_place(PANEL_L + r, Vector3(0, s * (0.17 * o + 0.03 * a + 0.1 * cool.x), 0), Vector3(s * 0.012 * o, 0, 0))
		# As de manobra viram a boca para onde cospem.
		for f in 2:
			var ahead := 1.0 if f == 0 else -1.0
			var ask := clampf(-side * s + turn * s * ahead * 0.22, 0.0, 1.0)
			_place((JET_FL if f == 0 else JET_RL) + r, Vector3((0.8 * k - 0.45 * a) * (1.0 - ask), 0, s * (0.75 * ask - 0.25 * (1.0 - ask) * run + 0.08 * sin(_t * 1.3 + f * 2.0 + r) * low)), Vector3.ZERO)
		var pod_turn := Vector3(0.05 * k - 0.03 * a, clampf(turn * 0.075, -0.2, 0.2) + s * 0.05 * o, -side * 0.16)
		var pod_at := Vector3(s * (0.04 * o + 0.012 * a), 0.012 * breath * low, -0.02 * a - 0.03 * o)
		_place(POD_L + r, pod_turn, pod_at)
		var pod := _frame(POD_L + r)
		# As carcaças: a de cima levanta e abre para fora, a de baixo desce logo depois.
		_hang(TOP_L + r, pod, Vector3(-0.3 * a - 0.15 * o, s * 0.08 * a, -s * (0.12 * a + 0.12 * o)), Vector3(s * 0.02 * a, 0.012 * a, -0.075 * a - 0.05 * o))
		_hang(LOW_L + r, pod, Vector3(0.28 * b + 0.15 * o, s * 0.08 * b, s * (0.1 * b + 0.12 * o)), Vector3(s * 0.02 * b, -0.01 * b, -0.075 * b - 0.05 * o))
		_hang(NOZZLE_L + r, pod, Vector3.ZERO, Vector3(0, 0, 0.075 * mouth.x + 0.03 * o), 1.0 + 0.07 * o)
		var rudder := clampf(turn * 0.16, -0.4, 0.4)
		_hang(FIN_L + r, tail, Vector3(0.42 * run * (1.0 - k) + 0.45 * o - 0.18 * k, rudder + s * 0.75 * k, -s * (0.3 * o + 0.1 * low - 0.25 * k)), Vector3.ZERO)
		_hang(WING_L + r, tail, Vector3(-0.35 * bank + 0.8 * k, 0, s * (0.42 * o + 0.08 * breath * low - 0.55 * k + 0.18 * run)), Vector3.ZERO)


func _place(part: int, euler: Vector3, move: Vector3) -> void:
	_put_frame(part, _about(part, euler, move))


func _hang(part: int, parent: Transform3D, euler: Vector3, move: Vector3, size: float = 1.0) -> void:
	var xf := _about(part, euler, move)
	if size != 1.0:
		var at := pivot_of(part)
		xf.origin += xf.basis * at * (1.0 - size)
	_put_frame(part, parent * xf, size)


var _frames := {}
func _frame(part: int) -> Transform3D:
	return _frames.get(part, Transform3D.IDENTITY)


## A peça girada em volta do seu eixo, com a folga da mola somada.
func _about(part: int, euler: Vector3, move: Vector3) -> Transform3D:
	var turned := Basis.from_euler(euler + _rot[part])
	var at := pivot_of(part)
	return Transform3D(turned, at - turned * at + move + _at[part])


func _put_frame(part: int, xf: Transform3D, size: float = 1.0) -> void:
	_frames[part] = xf
	_put(part, xf.basis.get_rotation_quaternion(), xf.origin, size)


func _put(part: int, q: Quaternion, at: Vector3, size: float = 1.0) -> void:
	pose[part * 2] = Vector4(q.x, q.y, q.z, q.w)
	pose[part * 2 + 1] = Vector4(at.x, at.y, at.z, 0.0 if lost.has(part) else size)


## Onde uma peça está, para soltar vapor dela ou deixá-la cair.
func frame_of(part: int) -> Transform3D:
	return _frame(part)


## O giro solto de uma peça (rad), para o painel da primeira pessoa.
func loose_of(part: int) -> Vector3:
	return _rot[part]
