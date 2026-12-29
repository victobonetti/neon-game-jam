extends Node3D
## Corpo do protagonista em primeira pessoa (ADR-49), na paleta da Ren (Legado/ren.webp):
## casaco vermelho de faixas brancas, camisa preta sob placas de aço sobrepostas, ombreira
## vermelha com leão dourado, braço esquerdo de armadura com manopla, luva preta sem pontas na direita,
## calça escura larga e botas pretas. Desde a ADR-86 é uma escultura só, com esqueleto
## (models/ren.glb, feita em tools/personagens): aqui só se movem os ossos.
##
## Tudo se move a partir das articulações:
## - o TRONCO gira em volta da bacia (arfagem, giro, inclinação) numa mola, levado pela curva,
##   aceleração, freio, golpes recebidos, estocada, aparada, mira e para onde se olha;
## - cada BRAÇO é ombro → cotovelo → punho, resolvido por IK de dois ossos; quando a mão precisa
##   ir além do alcance, o tronco se joga na direção dela (estocada, mira de lado);
## - cada MÃO tem palma, quatro dedos de três falanges e polegar de duas, que fecham em volta do
##   cabo (guidão, lança, pistola) e soltam ou apertam conforme a ação;
## - as PERNAS vão da bacia às pedaleiras por IK; o joelho de dentro abre nas curvas.
##
## A lança e a pistola nunca se mexem sozinhas: a moto pede onde quer a arma, este corpo leva a
## mão até lá (dentro do alcance) e devolve onde a arma ficou de fato, presa à mão (`lance_xf`,
## `gun_xf`). Coordenadas da moto: origem no chão, −Z à frente, +X à direita.

const GunModel := preload("res://src/weapons/gun_model.gd")

## Cores da Ren: faixas creme, casaco vermelho, calça escura, metais dourados.
const COLORS := {"white": Color(0.91, 0.86, 0.76), "blue": Color(0.6, 0.11, 0.12), "navy": Color(0.17, 0.16, 0.19), "gold": Color(0.86, 0.68, 0.28)}
const AMBER := Color(1.0, 0.62, 0.2)

## Empunhadura da lança: a mesma mão da física (LanceState.HAND).
const LANCE_GRIP := LanceState.HAND
## Punhos do guidão (os de `MechBike._bars`).
const RIGHT_GRIP_START := Vector3(0.277, 0.988, -0.541)
const RIGHT_GRIP_END := Vector3(0.395, 0.98, -0.521)
const LEFT_GRIP_START := Vector3(-0.277, 0.988, -0.541)
const LEFT_GRIP_END := Vector3(-0.395, 0.98, -0.521)
const GRIP_RADIUS := 0.021
const LANCE_RADIUS := 0.042
## Onde fica a pistola (a origem dela) sem mirar.
const GUN_HAND := Vector3(-0.15, 1.18, -0.5)

const PALM_HALF := 0.0125  ## meia espessura da palma
const PALM_REACH := 0.058  ## m do punho até o cabo, ao longo da mão
const GRIP_POINT := Vector3(0.0, -0.034, -PALM_REACH)  ## o que a mão segura, visto do punho
const WRIST_BEND := 0.75  ## rad que um punho dobra para a palma ou para o dorso (ADR-93)
const WRIST_SIDE := 0.42  ## rad para os lados
const PELVIS := Vector3(0.0, 0.86, 0.3)
const SHOULDER_L := Vector3(-0.21, 1.2, 0.05)
const SHOULDER_R := Vector3(0.21, 1.19, 0.05)
const HEAD := Vector3(0.0, 1.42, 0.05)
const AXIS := Vector3(0.0, 1.2, 0.05)  ## o eixo em que o tronco gira com a mira, embaixo da cabeça
const HAND_TURN := Vector2(-1.35, 2.0)  ## rad: até onde a mão da arma dá a volta (direita, esquerda)
const CHEST_TURN := Vector2(-0.75, 1.75)  ## e o tronco: para a direita, a outra mão não larga o guidão
const UPPER_LEN := 0.33
const FORE_LEN := 0.31
const HIP_L := Vector3(-0.14, 0.86, 0.3)
const HIP_R := Vector3(0.14, 0.86, 0.3)
const ANKLE_L := Vector3(-0.27, 0.42, 0.14)
const ANKLE_R := Vector3(0.27, 0.42, 0.14)
const THIGH_LEN := 0.45
const SHIN_LEN := 0.44
const FLAPS: Array[StringName] = [&"flap_l", &"flap_r"]


## Referencial da mão (origem no punho, −Z para os dedos, +Y o dorso, X atravessa os nós dos
## dedos) fechada num cabo de centro `c` e raio `r`; `across` ao longo do cabo, `back` o dorso.
static func grip_frame(c: Vector3, across: Vector3, back: Vector3, r: float) -> Transform3D:
	var x := across.normalized()
	var y := (back - x * back.dot(x)).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), c + y * (PALM_HALF + r) + z * PALM_REACH)


## Mão esquerda na lança, no espaço da lança (origem na empunhadura, ponta em −Z): o polegar
## aponta para a ponta, o dorso para fora e para cima.
static func lance_hand_frame() -> Transform3D:
	return grip_frame(Vector3.ZERO, Vector3.FORWARD, Vector3(-0.35, 1.0, 0.0), LANCE_RADIUS)


## Mão esquerda na pistola, no espaço da pistola: polegar em cima, dorso para a esquerda, dedos
## em volta da frente do cabo.
static func gun_hand_frame() -> Transform3D:
	var up := Basis(Vector3.RIGHT, GunModel.GRIP_TILT) * Vector3.UP
	return grip_frame(GunModel.GRIP_CENTER, up, Vector3.LEFT, GunModel.GRIP_HALF)


## Para onde o corpo gira com a mira (rad, + = esquerda).
static func aim_yaw(aim: Basis) -> float:
	return atan2(aim.z.x, aim.z.z)


## A mão de quem aponta a arma (ADR-110, ADR-177): `hand` é o lugar dela apontando para a frente; olhando
## para o lado, ela anda em volta do pescoço com o tronco, e fica no mesmo canto da tela.
static func aim_hand(hand: Vector3, aim: Basis) -> Vector3:
	var dir := -aim.z
	var yaw := clampf(aim_yaw(aim), HAND_TURN.x, HAND_TURN.y)
	var pitch := asin(clampf(dir.y, -1.0, 1.0))
	return AXIS + Basis.from_euler(Vector3(clampf(pitch, -0.3, 0.6) * 0.6, yaw, 0.0)) * (hand - AXIS) + Vector3.UP * 0.06 * smoothstep(0.1, 0.9, -pitch)


## Mão num punho do guidão, palma para baixo, dorso para cima e para trás.
static func bar_frame(right: bool, twist: float = 0.0) -> Transform3D:
	var a := RIGHT_GRIP_START if right else LEFT_GRIP_END
	var b := RIGHT_GRIP_END if right else LEFT_GRIP_START
	var axis := (b - a).normalized()
	var c := (a + b) * 0.5
	var back := Basis(axis, twist) * Vector3(0.0, 0.8, 0.6)
	return grip_frame(c, axis, back, GRIP_RADIUS)


## Dois ossos (ombro/cotovelo/punho ou quadril/joelho/tornozelo). `upper` e `fore` dizem quanto cada
## osso saiu da pose de descanso, a mesma em que o corpo foi esculpido.
class Rig:
	var upper := Transform3D.IDENTITY
	var fore := Transform3D.IDENTITY
	var s0: Vector3
	var e0: Vector3
	var w0: Vector3
	var a_len: float
	var b_len: float
	var _rest_upper: Transform3D
	var _rest_fore: Transform3D

	func _init(shoulder: Vector3, wrist: Vector3, len_a: float, len_b: float, pole: Vector3) -> void:
		a_len = len_a
		b_len = len_b
		s0 = shoulder
		w0 = wrist
		e0 = LimbIk.middle(shoulder, wrist, a_len, b_len, pole)
		var bend := LimbIk.bend_of(s0, e0, w0)
		_rest_upper = LimbIk.frame(s0, e0, bend).affine_inverse()
		_rest_fore = LimbIk.frame(e0, w0, bend).affine_inverse()

	## Para onde o antebraço (ou a canela) aponta.
	func aim() -> Vector3:
		return (fore.basis * (w0 - e0)).normalized()

	## Leva o punho até `wrist` (ou o mais perto que o braço alcança); devolve onde chegou.
	func solve(shoulder: Vector3, wrist: Vector3, pole: Vector3) -> Vector3:
		var reach := LimbIk.reach(shoulder, wrist, a_len, b_len)
		var elbow := LimbIk.middle(shoulder, reach, a_len, b_len, pole)
		var bend := LimbIk.bend_of(shoulder, elbow, reach)
		upper = LimbIk.frame(shoulder, elbow, bend) * _rest_upper
		fore = LimbIk.frame(elbow, reach, bend) * _rest_fore
		return reach


## Mão articulada. Origem no punho; −Z para os dedos; +Y dorso. Quatro dedos de três juntas; o
## polegar tem duas na manopla e três na mão de verdade (a direita, ADR-93), que gira ao fechar. Cada dedo tem a própria pressa: eles não fecham todos no mesmo instante.
class Hand:
	const MAX_CURL := [85.0, 100.0, 72.0]  ## graus por junta com a mão toda fechada
	const SCULPT_CURL := 0.5  ## fechamento em que a mão foi esculpida
	const SCULPT_THUMB := 0.45
	## Polegar da mão direita, junta a junta: aberto e fechado. Saem de tools/personagens/mao.py.
	const THUMB := [
		[Quaternion(-0.03950, 0.42478, 0.24340, 0.87107), Quaternion(0.01484, 0.53221, 0.63776, 0.55659)],
		[Quaternion(-0.15950, -0.13855, 0.44340, 0.87107), Quaternion(-0.26782, 0.21011, 0.29048, 0.89429)],
		[Quaternion(-0.14369, -0.03576, 0.01557, 0.98885), Quaternion(-0.39883, -0.00350, 0.01699, 0.91686)],
	]
	const RATE := [24.0, 21.0, 18.0, 16.0, 20.0]  ## 1/s, do indicador ao mindinho, e o polegar
	var transform := Transform3D.IDENTITY
	var targets := [0.9, 0.9, 0.9, 0.9, 0.8]  ## fechamento pedido: 4 dedos e polegar (0 a 1)
	var _cur := [0.9, 0.9, 0.9, 0.9, 0.8]
	var _bone := -1
	var _human := false
	var _joints: Array[PackedInt32Array] = []
	var _rest: Array[Array] = []  ## por dedo, a rotação de cada junta com o dedo esticado

	func _init(skeleton: Skeleton3D, side: String) -> void:
		_bone = skeleton.find_bone("hand_" + side)
		_human = side == "r"
		for i in 5:
			var ids := PackedInt32Array()
			var rests := []
			for j in 3 if i < 4 or _human else 2:
				var id := skeleton.find_bone("f_%s_%d_%d" % [side, i, j])
				ids.append(id)
				if i == 4 and _human:
					continue
				var sculpted := _bend(i, j, SCULPT_CURL if i < 4 else SCULPT_THUMB)
				rests.append(skeleton.get_bone_rest(id).basis.get_rotation_quaternion() * sculpted.inverse())
			_joints.append(ids)
			_rest.append(rests)

	static func _bend(i: int, j: int, curl: float) -> Quaternion:
		if i == 4:
			return Quaternion(Vector3.RIGHT, -deg_to_rad(40.0 if j == 0 else 65.0) * curl)
		var spread := (1.5 - i) * 0.04 * (1.0 - curl) if j == 0 else 0.0
		return Basis.from_euler(Vector3(-deg_to_rad(MAX_CURL[j]) * curl, spread, 0.0)).get_rotation_quaternion()

	## Fecha os dedos na direção de `targets`, com um atraso curto (dedos não teleportam).
	func apply(dt: float, skin: CharacterSkin) -> void:
		skin.place(_bone, transform)
		for i in 5:
			_cur[i] = lerpf(float(_cur[i]), float(targets[i]), 1.0 if dt <= 0.0 else 1.0 - exp(-float(RATE[i]) * dt))
			for j in _joints[i].size():
				if i == 4 and _human:
					var span: Array = THUMB[j]
					skin.skeleton.set_bone_pose_rotation(_joints[i][j], (span[0] as Quaternion).slerp(span[1], clampf(_cur[i], 0.0, 1.0)))
				else:
					skin.skeleton.set_bone_pose_rotation(_joints[i][j], (_rest[i][j] as Quaternion) * _bend(i, j, _cur[i]))


## Para onde vai a mão esquerda.
enum Mode { LANCE, GUN, BARS }

var mode: Mode = Mode.LANCE
## Saídas de `animate`: onde a lança e a pistola ficaram (presas à mão) e quanto a cabeça
## (a câmera) foi levada pelo tronco.
var lance_xf := Transform3D(Basis.IDENTITY, LANCE_GRIP)
var gun_xf := Transform3D(Basis.IDENTITY, GUN_HAND)
var head_offset := Vector3.ZERO
var right_xf := Transform3D.IDENTITY  ## mão direita (punho) no espaço da moto, depois de `animate`

var skin: CharacterSkin
var _arm_l: Rig
var _arm_r: Rig
var _leg_l: Rig
var _leg_r: Rig
var _hand_l: Hand
var _hand_r: Hand
var _bone := {}
## Tronco: arfagem (+ para trás), giro (+ ombro direito à frente), inclinação. E a bacia.
var _rot := Spring3.new(2.5, 0.68)
var _off := Spring3.new(2.6, 0.62)
var _flap := Spring3.new(3.2, 0.3)
var _t := 0.0


func _ready() -> void:
	skin = CharacterSkin.make(&"ren", COLORS)
	skin.material.set_shader_parameter("lamp", AMBER)
	skin.mesh.lod_bias = 0.45 if OS.has_feature("web") or MobileMode.active() else 1.0  # 38 mil triângulos, duas vezes com o contorno (ADR-99)
	add_child(skin)
	for i in skin.skeleton.get_bone_count():
		_bone[StringName(skin.skeleton.get_bone_name(i))] = i
	var lance_rest := LanceState.new().basis(JoustRules.new(), 0.0)
	_arm_l = Rig.new(SHOULDER_L, (Transform3D(lance_rest, LANCE_GRIP) * lance_hand_frame()).origin, UPPER_LEN, FORE_LEN, Vector3(-0.8, -0.5, 0.3))
	_arm_r = Rig.new(SHOULDER_R, bar_frame(true).origin, UPPER_LEN, FORE_LEN, Vector3(0.7, -0.6, 0.3))
	_leg_l = Rig.new(HIP_L, ANKLE_L, THIGH_LEN, SHIN_LEN, Vector3(-0.3, 0.25, -1.0))
	_leg_r = Rig.new(HIP_R, ANKLE_R, THIGH_LEN, SHIN_LEN, Vector3(0.3, 0.25, -1.0))
	_hand_l = Hand.new(skin.skeleton, "l")
	_hand_r = Hand.new(skin.skeleton, "r")
	animate(0.0, {})


## As mangas na cor da moto (no PvP, a do lugar na sala).
func dress(colors: Dictionary) -> void:
	for pair: Array in [["pale", "white"], ["team", "blue"], ["dark", "navy"], ["gold", "gold"]]:
		skin.material.set_shader_parameter(pair[0], colors[pair[1]])


func _move(bone: StringName, delta: Transform3D) -> void:
	skin.place(_bone[bone], delta * skin.rest(_bone[bone]))


## `hand` com o punho dentro do que um braço apontado para `fore` alcança, sem largar o objeto.
static func _ease_wrist(hand: Transform3D, fore: Vector3, amount: float) -> Transform3D:
	var held := hand * GRIP_POINT
	var b := hand.basis
	var f := b.inverse() * fore
	var bend := atan2(f.y, -f.z)
	b = b * Basis(Vector3.RIGHT, (bend - WRIST_BEND * tanh(bend / WRIST_BEND)) * amount)
	f = b.inverse() * fore
	var side := atan2(f.x, Vector2(f.y, f.z).length())
	b = b * Basis(Vector3.UP, -(side - WRIST_SIDE * tanh(side / WRIST_SIDE)) * amount)
	return Transform3D(b, held - b * GRIP_POINT)


## Mantido para o código antigo: pistola na mão = modo pistola.
func set_gun_drawn(drawn: bool) -> void:
	if mode != Mode.BARS:
		mode = Mode.GUN if drawn else Mode.LANCE


## Tranco no tronco (rad/s): golpe dado ou levado, coice.
func impulse(kick: Vector3) -> void:
	_rot.kick(kick)


## Um quadro do corpo. `p` (todos opcionais):
## yaw_rate (rad/s), accel (m/s²), ratio (velocidade 0 a 1), throttle, brake, lean (rad),
## knock (0 a 1), look (Vector2: giro, arfagem do olhar), turn (rad: o tronco acompanha a mira da arma, ADR-177), dive (0 a 1: mirando para baixo, o cotovelo sobe), lance (Transform3D: onde a moto quer a
## lança), gun (Transform3D: onde quer a pistola), elbow (Vector3: para onde o cotovelo esquerdo aponta), thrust (0 a 1), parry (0 a 1), lowered (0 a 1),
## ads (0 a 1), trigger (0 a 1), right (Transform3D), right_blend, right_grip (0 a 1): mão direita fora do
## guidão, na recarga; bars (Transform3D): quanto o guidão virou.
func animate(dt: float, p: Dictionary) -> void:
	_t += dt
	var ratio: float = p.get("ratio", 0.0)
	var thrust: float = p.get("thrust", 0.0)
	var parry: float = p.get("parry", 0.0)
	var lowered: float = p.get("lowered", 0.0)
	var ads: float = p.get("ads", 0.0)
	var look: Vector2 = p.get("look", Vector2.ZERO)
	var knock: float = p.get("knock", 0.0)
	var gun_mode := mode == Mode.GUN
	# Alvo do tronco: amplo, cada ação puxa uma articulação.
	var target_rot := Vector3(
		clampf(float(p.get("accel", 0.0)) * 0.008, -0.16, 0.14) + knock * 0.55 - thrust * 0.3 - lowered * 0.12
				- ads * 0.06 + parry * 0.16 - ratio * 0.1 + float(p.get("brake", 0.0)) * -0.1,
		clampf(-float(p.get("yaw_rate", 0.0)) * 0.08 + (0.0 if p.has("turn") else look.x * 0.32), -0.7, 0.7) - thrust * 0.34 - lowered * 0.14
				+ parry * 0.3 + (0.12 if gun_mode else 0.0),
		float(p.get("lean", 0.0)) * 0.4 - parry * 0.12 + knock * 0.2 * sin(_t * 31.0))
	target_rot.x += clampf(look.y * 0.25, -0.2, 0.25) * (1.0 if gun_mode else 0.4)
	# Respira: dois ritmos somados, para nunca repetir igual.
	var breath := (sin(_t * 1.7) + 0.4 * sin(_t * 2.9 + 1.0)) * 0.007 * (1.0 - 0.7 * ratio)
	var target_off := Vector3(float(p.get("lean", 0.0)) * -0.03, breath - ratio * 0.025, -thrust * 0.1 - lowered * 0.03)
	if dt > 0.0:
		_rot.step(target_rot, dt)
		_off.step(target_off, dt)
	var rot := _rot.value
	var off := _off.value
	# Tremor do motor: ondas rápidas em vez de sorteio, para não parecer ruído de tela.
	var shake := Vector3(sin(_t * 97.0) + sin(_t * 61.0 + 2.0), sin(_t * 83.0) + sin(_t * 53.0), 0.0) * 0.0009 * ratio
	var chest := Transform3D(Basis.IDENTITY, PELVIS + off + shake) * Transform3D(Basis.from_euler(rot), Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -PELVIS)
	var turn: float = p.get("turn", 0.0)
	chest = chest * LimbIk.about(AXIS, Basis(Vector3.UP, clampf(turn, CHEST_TURN.x, CHEST_TURN.y)))
	# Mão esquerda: onde a arma pede (ou no guidão, no boost).
	var bars: Transform3D = p.get("bars", Transform3D.IDENTITY)
	var left_target: Transform3D
	match mode:
		Mode.LANCE:
			left_target = (p.get("lance", lance_xf) as Transform3D) * lance_hand_frame()
		Mode.GUN:
			# `left`: a mão largou a arma (malabarismo da escopeta, ADR-91).
			left_target = p.left if p.has("left") else (p.get("gun", gun_xf) as Transform3D) * gun_hand_frame()
		_:
			left_target = bars * bar_frame(false)
	# Alcance: se a mão vai longe demais, o tronco se joga atrás dela.
	var shoulder_l := chest * SHOULDER_L
	var reach := (UPPER_LEN + FORE_LEN) * 0.96
	var to_hand := left_target.origin - shoulder_l
	if to_hand.length() > reach:
		var lunge := to_hand.normalized() * minf(to_hand.length() - reach, 0.3)
		chest.origin += lunge
		shoulder_l += lunge
	_move(&"torso", chest)
	head_offset = (chest * HEAD - HEAD) * 0.6
	var chest_basis := chest.basis
	# Braço esquerdo: cotovelo para fora e para baixo; mirando, aponta para o chão.
	var pole_l := chest_basis * (Vector3(-0.45, -0.85, 0.15).lerp(Vector3(0.1, -1.0, 0.2), ads) if gun_mode else Vector3(-0.8, -0.5, 0.3)).normalized()
	if p.has("turn"):  # o cotovelo é de quem olha: fora da tela, embaixo
		pole_l = Basis(Vector3.UP, clampf(turn, HAND_TURN.x, HAND_TURN.y)) * Vector3(-0.45, -0.85, 0.15).lerp(Vector3(0.1, -1.0, 0.2), ads).lerp(Vector3(-0.9, -0.15, 0.2), float(p.get("dive", 0.0)) * (1.0 - ads)).normalized()
	if p.has("elbow"):
		pole_l = chest_basis * (p.elbow as Vector3).normalized()
	var wrist_l := _arm_l.solve(shoulder_l, left_target.origin, pole_l)
	var hand_l := Transform3D(left_target.basis, wrist_l)
	_hand_l.transform = hand_l
	_move(&"arm_l", _arm_l.upper)
	_move(&"fore_l", _arm_l.fore)
	match mode:
		Mode.LANCE:
			lance_xf = hand_l * lance_hand_frame().affine_inverse()
			_hand_l.targets = [0.95, 0.95, 0.95, 0.95, 0.9]
		Mode.GUN:
			var trig: float = p.get("trigger", 0.0)
			if p.has("left"):
				gun_xf = p.gun
				for k in 5:
					_hand_l.targets[k] = lerpf(0.12, 0.9, float(p.get("left_grip", 1.0)))
			else:
				gun_xf = hand_l * gun_hand_frame().affine_inverse()
				_hand_l.targets = [0.38 + 0.3 * trig, 0.92, 0.92, 0.9, 0.75]
		_:
			_hand_l.targets = [0.88, 0.9, 0.9, 0.9, 0.85]
	# Mão direita: gira o acelerador; no freio, indicador e médio vão à alavanca.
	var throttle: float = p.get("throttle", 0.0)
	var brake: float = p.get("brake", 0.0)
	var right_target := bars * bar_frame(true, -0.45 * throttle + sin(_t * 2.1) * 0.03)
	right_target.origin += Vector3(0.0, 0.004 + absf(_off.velocity.y) * 0.04, 0.0)
	# Mão direita fora do guidão (recarga da bazuca, ADR-72): `right` é onde ela vai, `right_blend`
	# quanto já saiu do punho.
	var right_blend: float = clampf(float(p.get("right_blend", 0.0)), 0.0, 1.0)
	if right_blend > 0.0:
		right_target = right_target.interpolate_with(p.get("right", right_target) as Transform3D, right_blend)
	var shoulder_r := chest * SHOULDER_R
	var pole_r := (chest_basis * Vector3(0.7, -0.6, 0.3 - 0.5 * right_blend)).normalized()
	var wrist_r := _arm_r.solve(shoulder_r, right_target.origin, pole_r)
	if right_blend > 0.0:
		# O punho tem limite: o que passa dele vira giro da mão em volta do que ela segura, e o braço
		# se ajeita. Duas passadas bastam.
		for k in 2:
			right_target = _ease_wrist(right_target, _arm_r.aim(), right_blend)
			wrist_r = _arm_r.solve(shoulder_r, right_target.origin, pole_r)
	_hand_r.transform = Transform3D(right_target.basis, wrist_r)
	right_xf = _hand_r.transform
	_move(&"arm_r", _arm_r.upper)
	_move(&"fore_r", _arm_r.fore)
	# A pele do punho segue o antebraço sem torcer em relação à mão: entra sempre reta na manga.
	var swing := Quaternion(-_hand_r.transform.basis.z.normalized(), _arm_r.aim())
	skin.place(_bone[&"wrist_r"], Transform3D(Basis(swing) * _hand_r.transform.basis, wrist_r))
	var lever := clampf(brake * 1.4, 0.0, 1.0) * (1.0 - right_blend)
	var loose := 0.12 * (1.0 - throttle) * (1.0 - lever)
	_hand_r.targets = [lerpf(0.9 - loose, 0.2, lever), lerpf(0.9 - loose, 0.25, lever), 0.9 - loose, 0.88 - loose, 0.8]
	if right_blend > 0.0:
		var closed: float = float(p.get("right_grip", 0.0))
		for k in 5:
			_hand_r.targets[k] = lerpf(0.25, 0.95, closed)
	elif ratio < 0.15 and throttle < 0.1 and lever < 0.1:
		# Parado, os dedos tamborilam no punho de vez em quando, do mindinho ao indicador.
		var beat := fmod(_t, 7.0)
		for k in 4:
			_hand_r.targets[k] -= 0.3 * exp(-pow((beat - 0.3 - (3 - k) * 0.09) * 14.0, 2.0)) + 0.3 * exp(-pow((beat - 0.85 - (3 - k) * 0.09) * 14.0, 2.0))
	_hand_l.apply(dt, skin)
	_hand_r.apply(dt, skin)
	# Pernas: joelhos apertam o tanque; o de dentro da curva abre.
	var lean: float = p.get("lean", 0.0)
	_leg_l.solve(HIP_L + off * 0.3, ANKLE_L, Vector3(-0.3 - maxf(-lean, 0.0) * 1.2, 0.25, -1.0).normalized())
	_leg_r.solve(HIP_R + off * 0.3, ANKLE_R, Vector3(0.3 + maxf(lean, 0.0) * 1.2, 0.25, -1.0).normalized())
	for pair: Array in [["l", _leg_l], ["r", _leg_r]]:
		_move(StringName("thigh_" + pair[0]), (pair[1] as Rig).upper)
		_move(StringName("shin_" + pair[0]), (pair[1] as Rig).fore)
	# Abas do casaco: o vento levanta, a curva joga de lado e elas balançam até parar.
	if dt > 0.0:
		_flap.step(Vector3(0.05 + 0.22 * ratio, 0.0, clampf(float(p.get("yaw_rate", 0.0)) * 0.12, -0.3, 0.3)), dt)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var root := skin.rest(_bone[FLAPS[i]]).origin
		var wave := Vector3(sin(_t * (9.0 + ratio * 14.0) + i) * 0.09 * ratio, 0.0, sin(_t * 13.0 + i * 2.0) * 0.06 * ratio)
		_move(FLAPS[i], chest * LimbIk.about(root, Basis.from_euler(_flap.value + wave + Vector3(0, 0, side * 0.05))))
