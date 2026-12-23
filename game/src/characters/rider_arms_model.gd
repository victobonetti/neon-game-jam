extends Node3D
## Corpo do protagonista em primeira pessoa (ADR-49), na paleta da Ren (Legado/ren.webp):
## casaco vermelho de faixas brancas, camisa preta sob placas de aço sobrepostas, ombreira
## vermelha com leão dourado, braço esquerdo de armadura com manopla, luva preta na direita,
## calça escura larga e botas pretas.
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

const INK := Color(0.02, 0.015, 0.03)
const COAT := Color(0.6, 0.11, 0.12)
const COAT_DARK := Color(0.4, 0.07, 0.08)
const STRIPE := Color(0.91, 0.86, 0.76)
const GLOVE := Color(0.07, 0.07, 0.09)
const GLOVE_SEAM := Color(0.2, 0.2, 0.23)
const STEEL := Color(0.66, 0.68, 0.74)
const STEEL_DARK := Color(0.34, 0.35, 0.4)
const SHIRT := Color(0.09, 0.09, 0.11)
const PANTS := Color(0.17, 0.16, 0.19)
const BOOT := Color(0.05, 0.05, 0.06)
const GOLD := Color(0.86, 0.68, 0.28)
const AMBER := Color(1.0, 0.62, 0.2)

## Empunhadura da lança: a mesma mão da física (LanceState.HAND).
const LANCE_GRIP := LanceState.HAND
## Punhos do guidão (iguais a bike_cockpit_model.gd).
const RIGHT_GRIP_START := Vector3(0.3, 0.955, -0.58)
const RIGHT_GRIP_END := Vector3(0.42, 0.945, -0.555)
const LEFT_GRIP_START := Vector3(-0.3, 0.955, -0.58)
const LEFT_GRIP_END := Vector3(-0.42, 0.945, -0.555)
const GRIP_RADIUS := 0.021
const LANCE_RADIUS := 0.042
## Onde fica a pistola (a origem dela) sem mirar.
const GUN_HAND := Vector3(-0.15, 1.18, -0.5)

const PALM_HALF := 0.0125  ## meia espessura da palma
const PALM_REACH := 0.058  ## m do punho até o cabo, ao longo da mão
const PELVIS := Vector3(0.0, 0.86, 0.3)
const SHOULDER_L := Vector3(-0.21, 1.2, 0.05)
const SHOULDER_R := Vector3(0.21, 1.19, 0.05)
const HEAD := Vector3(0.0, 1.42, 0.05)
const UPPER_LEN := 0.33
const FORE_LEN := 0.31
const HIP_L := Vector3(-0.14, 0.86, 0.3)
const HIP_R := Vector3(0.14, 0.86, 0.3)
const ANKLE_L := Vector3(-0.27, 0.42, 0.14)
const ANKLE_R := Vector3(0.27, 0.42, 0.14)
const THIGH_LEN := 0.45
const SHIN_LEN := 0.44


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


## Mão num punho do guidão, palma para baixo, dorso para cima e para trás.
static func bar_frame(right: bool, twist: float = 0.0) -> Transform3D:
	var a := RIGHT_GRIP_START if right else LEFT_GRIP_END
	var b := RIGHT_GRIP_END if right else LEFT_GRIP_START
	var axis := (b - a).normalized()
	var c := (a + b) * 0.5
	var back := Basis(axis, twist) * Vector3(0.0, 0.8, 0.6)
	return grip_frame(c, axis, back, GRIP_RADIUS)


## Dois ossos (ombro/cotovelo/punho ou quadril/joelho/tornozelo). A geometria é montada na pose
## de descanso, no espaço da moto, dentro de `upper` e `fore`; `solve` recoloca os dois.
class Rig:
	var upper := Node3D.new()
	var fore := Node3D.new()
	var s0: Vector3
	var e0: Vector3
	var w0: Vector3
	var a_len: float
	var b_len: float
	var _rest_upper: Transform3D
	var _rest_fore: Transform3D
	var _bend0: Vector3

	func _init(root: Node3D, shoulder: Vector3, wrist: Vector3, len_a: float, len_b: float, pole: Vector3) -> void:
		a_len = len_a
		b_len = len_b
		s0 = shoulder
		w0 = wrist
		e0 = Rig.elbow_for(shoulder, wrist, a_len, b_len, pole)
		_bend0 = Rig.bend_of(s0, e0, w0)
		_rest_upper = Rig.frame(s0, e0, _bend0)
		_rest_fore = Rig.frame(e0, w0, _bend0)
		root.add_child(upper)
		root.add_child(fore)

	static func bend_of(s: Vector3, e: Vector3, w: Vector3) -> Vector3:
		var axis := (w - s).normalized()
		var off := (e - s) - axis * (e - s).dot(axis)
		return off.normalized() if off.length() > 0.0001 else Vector3.DOWN

	static func elbow_for(s: Vector3, w: Vector3, a: float, b: float, pole: Vector3) -> Vector3:
		var to := w - s
		var dist := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
		var axis := to.normalized()
		var along := (a * a - b * b + dist * dist) / (2.0 * dist)
		var height := sqrt(maxf(a * a - along * along, 0.0))
		var bend := pole - axis * pole.dot(axis)
		bend = bend.normalized() if bend.length() > 0.0001 else Vector3.DOWN
		return s + axis * along + bend * height

	## Referencial de um osso: origem em `a`, −Z de `a` para `b`, Y para o lado da dobra.
	static func frame(a: Vector3, b: Vector3, bend: Vector3) -> Transform3D:
		var z := (a - b).normalized()
		var y := bend - z * bend.dot(z)
		y = y.normalized() if y.length() > 0.0001 else Vector3.UP
		return Transform3D(Basis(y.cross(z), y, z), a)

	## Leva o punho até `wrist` (ou o mais perto que o braço alcança); devolve onde chegou.
	func solve(shoulder: Vector3, wrist: Vector3, pole: Vector3) -> Vector3:
		var to := wrist - shoulder
		var dist := clampf(to.length(), absf(a_len - b_len) + 0.002, a_len + b_len - 0.002)
		var reach := shoulder + to.normalized() * dist
		var elbow := Rig.elbow_for(shoulder, reach, a_len, b_len, pole)
		var bend := Rig.bend_of(shoulder, elbow, reach)
		upper.transform = Rig.frame(shoulder, elbow, bend) * _rest_upper.affine_inverse()
		fore.transform = Rig.frame(elbow, reach, bend) * _rest_fore.affine_inverse()
		return reach


## Mão articulada. Origem no punho; −Z para os dedos; +Y dorso; `side` +1 = mão esquerda
## (polegar em +X), −1 = direita. Montada no espaço da própria mão.
class Hand extends Node3D:
	const FINGER_LENGTHS := [0.046, 0.05, 0.047, 0.037]  ## indicador → mindinho
	const PHALANX := [1.0, 0.62, 0.46]
	const MAX_CURL := [85.0, 100.0, 72.0]  ## graus por junta com a mão toda fechada
	var targets := [0.9, 0.9, 0.9, 0.9, 0.8]  ## fechamento pedido: 4 dedos e polegar (0 a 1)
	var _cur := [0.9, 0.9, 0.9, 0.9, 0.8]
	var _fingers: Array = []  ## por dedo: [junta1, junta2, junta3]
	var _thumb: Array = []

	func _init(side: float, skin: Material, detail: Material, armored: bool) -> void:
		# Palma e dorso; na manopla, lâminas no dorso e um punho alargado.
		LowPoly.part(self, LowPoly.box(Vector3(0, 0, -0.045), Vector3(0.086, 0.026, 0.092)), skin)
		LowPoly.part(self, LowPoly.box(Vector3(0, 0.011, -0.086), Vector3(0.088, 0.016, 0.02)), detail)
		if armored:
			for i in 3:
				LowPoly.part(self, LowPoly.box(Vector3(0, 0.017 + i * 0.002, -0.012 - i * 0.026),
						Vector3(0.09 - i * 0.004, 0.008, 0.03)), skin if i % 2 == 0 else detail)
			LowPoly.part(self, LowPoly.lathe(Vector3(0, 0, 0.04), Vector3.FORWARD, PackedVector2Array([Vector2(0.004, 0.056), Vector2(0, 0.06), Vector2(0.006, 0.062), Vector2(0.02, 0.054), Vector2(0.044, 0.043)]), 18), skin)
			for k in 10:
				var out := Vector3(cos(k * TAU / 10.0), sin(k * TAU / 10.0), 0.0)
				LowPoly.part(self, LowPoly.bolt(out * 0.0565 + Vector3(0, 0, 0.026), out, 0.0035, 0.003), detail)
		else:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.012, 0.0135, -0.04), Vector3(0.05, 0.003, 0.05)), detail)
			LowPoly.part(self, LowPoly.frustum(Vector3(0, 0, 0.03), Vector3(0, 0, -0.004), 0.048, 0.042, 8), skin)
		for i in 4:
			var root := Node3D.new()
			root.position = Vector3(side * (0.031 - i * 0.0205), -0.001, -0.09)
			add_child(root)
			var joints: Array[Node3D] = []
			var parent: Node3D = root
			for k in 3:
				var joint := Node3D.new()
				parent.add_child(joint)
				var length: float = FINGER_LENGTHS[i] * PHALANX[k]
				var width := 0.019 - k * 0.0015 - (0.002 if i == 3 else 0.0)
				var tip := 0.8 if k == 2 else 0.97
				LowPoly.part(joint, LowPoly.tube(PackedVector3Array([Vector3(0, 0, 0.004), Vector3(0, 0.0006, -length * 0.45), Vector3(0, 0, -length * 1.02)]),
						PackedVector2Array([Vector2(width, 0.018 - k * 0.001) * 0.5, Vector2(width * 0.94, 0.017 - k * 0.001) * 0.5, Vector2(width, 0.018 - k * 0.001) * 0.5 * tip]), 8, 2.8), skin)
				if armored:  # lâmina com quina no dorso e o rebite da junta
					LowPoly.part(joint, LowPoly.plate(PackedVector2Array([Vector2(-width * 0.5, 0.0), Vector2(width * 0.5, 0.0), Vector2(width * 0.5, length * 0.62), Vector2(0.0, length * 0.9), Vector2(-width * 0.5, length * 0.62)]), 0.005, 0.0018,
							Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3(0, 0.0098, 0.002))), detail)
				elif k == 0:  # costura da luva
					LowPoly.part(joint, LowPoly.box(Vector3(0, 0.0088, -length * 0.5), Vector3(0.003, 0.002, length * 0.8)), detail)
				joints.append(joint)
				var next := Node3D.new()
				next.position = Vector3(0, 0, -length)
				joint.add_child(next)
				parent = next
			_fingers.append(joints)
		# Polegar: sai da lateral da palma, virado para a frente e para dentro.
		var thumb_root := Node3D.new()
		thumb_root.position = Vector3(side * 0.043, -0.006, -0.022)
		thumb_root.basis = Basis(Vector3.UP, side * 0.75) * Basis(Vector3.FORWARD, side * 0.95)
		add_child(thumb_root)
		var parent_t: Node3D = thumb_root
		for k in 2:
			var joint := Node3D.new()
			parent_t.add_child(joint)
			var length := 0.038 if k == 0 else 0.03
			LowPoly.part(joint, LowPoly.tube(PackedVector3Array([Vector3(0, 0, 0.004), Vector3(0, 0, -length * 0.5), Vector3(0, 0, -length * 1.02)]),
					PackedVector2Array([Vector2(0.0105, 0.0098), Vector2(0.0105, 0.0095), Vector2(0.0088, 0.0082)]), 8, 2.8), skin)
			if armored:
				LowPoly.part(joint, LowPoly.box(Vector3(0, 0.01, -length * 0.45), Vector3(0.015, 0.004, length * 0.7)), detail)
			_thumb.append(joint)
			var next := Node3D.new()
			next.position = Vector3(0, 0, -length)
			joint.add_child(next)
			parent_t = next
		apply(0.0)

	func joints() -> Array:
		var all := _thumb.duplicate()
		for finger: Array in _fingers:
			all.append_array(finger)
		return all

	## Fecha os dedos na direção de `targets`, com um atraso curto (dedos não teleportam).
	func apply(dt: float) -> void:
		var k := 1.0 if dt <= 0.0 else 1.0 - exp(-22.0 * dt)
		for i in 5:
			_cur[i] = lerpf(float(_cur[i]), float(targets[i]), k)
		for i in 4:
			var joints: Array = _fingers[i]
			var spread: float = (1.5 - i) * 0.04 * (1.0 - float(_cur[i]))
			for j in 3:
				var angle: float = -deg_to_rad(float(MAX_CURL[j])) * float(_cur[i])
				(joints[j] as Node3D).basis = Basis.from_euler(Vector3(angle, spread if j == 0 else 0.0, 0.0))
		var t: float = _cur[4]
		(_thumb[0] as Node3D).basis = Basis(Vector3.RIGHT, -deg_to_rad(40.0) * t)
		(_thumb[1] as Node3D).basis = Basis(Vector3.RIGHT, -deg_to_rad(65.0) * t)


## Para onde vai a mão esquerda.
enum Mode { LANCE, GUN, BARS }

var mode: Mode = Mode.LANCE
## Saídas de `animate`: onde a lança e a pistola ficaram (presas à mão) e quanto a cabeça
## (a câmera) foi levada pelo tronco.
var lance_xf := Transform3D(Basis.IDENTITY, LANCE_GRIP)
var gun_xf := Transform3D(Basis.IDENTITY, GUN_HAND)
var head_offset := Vector3.ZERO
var right_xf := Transform3D.IDENTITY  ## mão direita (punho) no espaço da moto, depois de `animate`

## Braço esquerdo da lança/pistola e o da direita, para quem precisa (testes, visibilidade).
var left_arm: Node3D
var gun_arm: Node3D  ## mantido por compatibilidade: o mesmo braço esquerdo

var _torso: Node3D
var _arm_l: Rig
var _arm_r: Rig
var _leg_l: Rig
var _leg_r: Rig
var _hand_l: Hand
var _hand_r: Hand
var _coat_flaps: Array[Node3D] = []
var _rot := Vector3.ZERO  ## tronco: arfagem (+ para trás), giro (+ ombro direito à frente), inclinação
var _rot_vel := Vector3.ZERO
var _off := Vector3.ZERO  ## deslocamento da bacia
var _off_vel := Vector3.ZERO
var _impulse := Vector3.ZERO
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	var lance_rest := LanceState.new().basis(JoustRules.new(), 0.0)
	_build_torso()
	_build_legs()
	_build_right_arm()
	_build_left_arm(Transform3D(lance_rest, LANCE_GRIP) * lance_hand_frame())
	# Cada osso vira uma malha só (ADR-85); os dedos ficam sem contorno para poupar desenhos.
	for node: Node3D in [_torso, _arm_l.upper, _arm_l.fore, _arm_r.upper, _arm_r.fore, _hand_l, _hand_r]:
		LowPoly.fuse(node, [], INK)
	for node: Node3D in _coat_flaps + [_leg_l.upper, _leg_l.fore, _leg_r.upper, _leg_r.fore] + _hand_l.joints() + _hand_r.joints():
		LowPoly.fuse(node)
	animate(0.0, {})


## Mantido para o código antigo: pistola na mão = modo pistola.
func set_gun_drawn(drawn: bool) -> void:
	if mode != Mode.BARS:
		mode = Mode.GUN if drawn else Mode.LANCE


## Tranco no tronco (rad/s): golpe dado ou levado, coice.
func impulse(kick: Vector3) -> void:
	_impulse += kick


## Um quadro do corpo. `p` (todos opcionais):
## yaw_rate (rad/s), accel (m/s²), ratio (velocidade 0 a 1), throttle, brake, lean (rad),
## knock (0 a 1), look (Vector2: giro, arfagem do olhar), lance (Transform3D: onde a moto quer a
## lança), gun (Transform3D: onde quer a pistola), thrust (0 a 1), parry (0 a 1), lowered (0 a 1),
## ads (0 a 1), trigger (0 a 1).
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
		clampf(-float(p.get("yaw_rate", 0.0)) * 0.08 + look.x * 0.32, -0.7, 0.7) - thrust * 0.34 - lowered * 0.14
				+ parry * 0.3 + (0.12 if gun_mode else 0.0),
		float(p.get("lean", 0.0)) * 0.4 - parry * 0.12 + knock * (_rng.randf_range(-0.3, 0.3)))
	target_rot.x += clampf(look.y * 0.25, -0.2, 0.25) * (1.0 if gun_mode else 0.4)
	var breath := sin(_t * 1.7) * 0.008 * (1.0 - ratio)
	var target_off := Vector3(0.0, breath - ratio * 0.025, -thrust * 0.1 - lowered * 0.03)
	if dt > 0.0:
		_rot_vel += _impulse
		_impulse = Vector3.ZERO
		_rot_vel += ((target_rot - _rot) * 240.0 - _rot_vel * 24.0) * dt
		_rot += _rot_vel * dt
		_off_vel += ((target_off - _off) * 240.0 - _off_vel * 24.0) * dt
		_off += _off_vel * dt
	var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * 0.003 * ratio
	var chest := Transform3D(Basis.IDENTITY, PELVIS + _off + shake) * Transform3D(Basis.from_euler(_rot), Vector3.ZERO) \
			* Transform3D(Basis.IDENTITY, -PELVIS)
	# Mão esquerda: onde a arma pede (ou no guidão, no boost).
	var left_target: Transform3D
	match mode:
		Mode.LANCE:
			left_target = (p.get("lance", lance_xf) as Transform3D) * lance_hand_frame()
		Mode.GUN:
			left_target = (p.get("gun", gun_xf) as Transform3D) * gun_hand_frame()
		_:
			left_target = bar_frame(false)
	# Alcance: se a mão vai longe demais, o tronco se joga atrás dela.
	var shoulder_l := chest * SHOULDER_L
	var reach := (UPPER_LEN + FORE_LEN) * 0.96
	var to_hand := left_target.origin - shoulder_l
	if to_hand.length() > reach:
		var lunge := to_hand.normalized() * minf(to_hand.length() - reach, 0.3)
		chest.origin += lunge
		shoulder_l += lunge
	_torso.transform = chest
	head_offset = (chest * HEAD - HEAD) * 0.6
	var chest_basis := chest.basis
	# Braço esquerdo: cotovelo para fora e para baixo; mirando, aponta para o chão.
	var pole_l := chest_basis * (Vector3(-0.45, -0.85, 0.15) if gun_mode else Vector3(-0.8, -0.5, 0.3)).normalized()
	var wrist_l := _arm_l.solve(shoulder_l, left_target.origin, pole_l)
	var hand_l := Transform3D(left_target.basis, wrist_l)
	_hand_l.transform = hand_l
	match mode:
		Mode.LANCE:
			lance_xf = hand_l * lance_hand_frame().affine_inverse()
			_hand_l.targets = [0.95, 0.95, 0.95, 0.95, 0.9]
		Mode.GUN:
			gun_xf = hand_l * gun_hand_frame().affine_inverse()
			var trig: float = p.get("trigger", 0.0)
			_hand_l.targets = [0.38 + 0.3 * trig, 0.92, 0.92, 0.9, 0.75]
		_:
			_hand_l.targets = [0.88, 0.9, 0.9, 0.9, 0.85]
	# Mão direita: gira o acelerador; no freio, indicador e médio vão à alavanca.
	var throttle: float = p.get("throttle", 0.0)
	var brake: float = p.get("brake", 0.0)
	var right_target := bar_frame(true, -0.45 * throttle + sin(_t * 2.1) * 0.03)
	right_target.origin += Vector3(0.0, 0.004 + absf(_off_vel.y) * 0.04, 0.0)
	# Mão direita fora do guidão (recarga da bazuca, ADR-72): `right` é onde ela vai, `right_blend`
	# quanto já saiu do punho.
	var right_blend: float = clampf(float(p.get("right_blend", 0.0)), 0.0, 1.0)
	if right_blend > 0.0:
		right_target = right_target.interpolate_with(p.get("right", right_target) as Transform3D, right_blend)
	var shoulder_r := chest * SHOULDER_R
	var wrist_r := _arm_r.solve(shoulder_r, right_target.origin, chest_basis * Vector3(0.7, -0.6, 0.3 - 0.5 * right_blend).normalized())
	_hand_r.transform = Transform3D(right_target.basis, wrist_r)
	right_xf = _hand_r.transform
	var lever := clampf(brake * 1.4, 0.0, 1.0) * (1.0 - right_blend)
	var loose := 0.12 * (1.0 - throttle) * (1.0 - lever)
	_hand_r.targets = [lerpf(0.9 - loose, 0.2, lever), lerpf(0.9 - loose, 0.25, lever), 0.9 - loose, 0.88 - loose, 0.8]
	if right_blend > 0.0:
		var closed: float = float(p.get("right_grip", 0.0))
		for k in 5:
			_hand_r.targets[k] = lerpf(0.25, 0.95, closed)
	_hand_l.apply(dt)
	_hand_r.apply(dt)
	# Pernas: joelhos apertam o tanque; o de dentro da curva abre.
	var lean: float = p.get("lean", 0.0)
	_leg_l.solve(HIP_L + _off * 0.3, ANKLE_L, Vector3(-0.3 - maxf(-lean, 0.0) * 1.2, 0.25, -1.0).normalized())
	_leg_r.solve(HIP_R + _off * 0.3, ANKLE_R, Vector3(0.3 + maxf(lean, 0.0) * 1.2, 0.25, -1.0).normalized())
	# Abas do casaco tremulam com o vento.
	for i in _coat_flaps.size():
		var side := -1.0 if i == 0 else 1.0
		_coat_flaps[i].rotation = Vector3(sin(_t * (9.0 + ratio * 14.0) + i) * 0.08 * ratio + 0.05,
				0.0, side * (0.05 + sin(_t * 13.0 + i * 2.0) * 0.06 * ratio))


func _build_torso() -> void:
	_torso = Node3D.new()
	_torso.name = "Torso"
	add_child(_torso)
	var shirt := LowPoly.material(SHIRT, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var coat := LowPoly.material(COAT, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var coat_dark := LowPoly.material(COAT_DARK, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var stripe := LowPoly.material(STRIPE)
	var steel := LowPoly.material(STEEL, 0.85)
	var steel_dark := LowPoly.material(STEEL_DARK, 0.7)
	var amber := LowPoly.material(AMBER, 0.0, 1.8)
	var gold := LowPoly.material(GOLD, 0.7)
	# Camisa preta da bacia ao peito (só se vê olhando para baixo).
	LowPoly.part(_torso, LowPoly.tube(PackedVector3Array([Vector3(0, 0.86, 0.28), Vector3(0, 1.02, 0.2), Vector3(0, 1.2, 0.14)]),
			PackedVector2Array([Vector2(0.17, 0.12), Vector2(0.18, 0.12), Vector2(0.2, 0.12)]), 10, 2.2, Vector3.BACK), shirt)
	# Peitoral em quatro placas sobrepostas, cada uma mais funda embaixo, com rebites dourados.
	for i in 4:
		var y := 1.2 - i * 0.065
		var z := 0.06 + i * 0.03
		LowPoly.part(_torso, LowPoly.curved_panel(Vector3(0, y - 0.075, z + 0.01), Vector3(0, y, z), 0.19 - i * 0.008, 0.2 - i * 0.008, 0.06, 8),
				steel if i % 2 == 0 else steel_dark)
		for side: float in [-1.0, 1.0]:
			LowPoly.part(_torso, LowPoly.box(Vector3(side * 0.15, y - 0.01, z - 0.02), Vector3(0.012, 0.012, 0.012)), gold)
	LowPoly.part(_torso, LowPoly.box(Vector3(0.07, 1.12, 0.03), Vector3(0.05, 0.016, 0.01)), amber)
	# Cinto com fivela.
	LowPoly.part(_torso, LowPoly.tube(PackedVector3Array([Vector3(0, 0.9, 0.27), Vector3(0, 0.94, 0.25)]),
			PackedVector2Array([Vector2(0.175, 0.125), Vector2(0.18, 0.125)]), 10, 2.2, Vector3.BACK), LowPoly.material(Color(0.05, 0.04, 0.04)))
	LowPoly.part(_torso, LowPoly.box(Vector3(0, 0.92, 0.12), Vector3(0.05, 0.035, 0.012)), gold)
	# Casaco aberto: as duas frentes vermelhas por fora das placas, com as faixas brancas.
	for side: float in [-1.0, 1.0]:
		var top := Vector3(side * 0.2, 1.2, 0.1)
		var bottom := Vector3(side * 0.19, 0.9, 0.22)
		LowPoly.part(_torso, LowPoly.tube(PackedVector3Array([bottom, top]), PackedVector2Array([Vector2(0.035, 0.07), Vector2(0.04, 0.08)]),
				6, 2.6, Vector3.BACK), coat)
		LowPoly.part(_torso, LowPoly.box(top.lerp(bottom, 0.5) + Vector3(side * 0.036, 0, 0), Vector3(0.006, 0.3, 0.02),
				Basis(Vector3.RIGHT, -0.35)), stripe)
		# Aba do casaco caindo sobre a coxa: tremula com o vento.
		var flap := Node3D.new()
		flap.position = Vector3(side * 0.17, 0.9, 0.16)
		_torso.add_child(flap)
		LowPoly.part(flap, LowPoly.box(Vector3(side * 0.03, -0.02, -0.13), Vector3(0.12, 0.012, 0.28), Basis(Vector3.RIGHT, 0.12)), coat)
		LowPoly.part(flap, LowPoly.box(Vector3(side * 0.085, -0.012, -0.13), Vector3(0.012, 0.014, 0.28), Basis(Vector3.RIGHT, 0.12)), coat_dark)
		_coat_flaps.append(flap)


func _build_legs() -> void:
	var pants := LowPoly.material(PANTS, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var boot := LowPoly.material(BOOT, 0.0, 0.0, LowPoly.Finish.RUBBER)
	var buckle := LowPoly.material(STEEL_DARK, 0.7)
	for side: float in [-1.0, 1.0]:
		var hip := HIP_L if side < 0.0 else HIP_R
		var ankle := ANKLE_L if side < 0.0 else ANKLE_R
		var leg := Rig.new(self, hip, ankle, THIGH_LEN, SHIN_LEN, Vector3(side * 0.3, 0.25, -1.0))
		# Calça larga: coxa grossa, joelho, canela que entra na bota.
		LowPoly.part(leg.upper, LowPoly.tube(PackedVector3Array([hip, hip.lerp(leg.e0, 0.55), leg.e0]),
				PackedVector2Array([Vector2(0.085, 0.085), Vector2(0.08, 0.075), Vector2(0.065, 0.06)]), 8, 2.0), pants)
		LowPoly.part(leg.fore, LowPoly.tube(PackedVector3Array([leg.e0, leg.e0.lerp(ankle, 0.5), ankle + Vector3(0, 0.12, 0)]),
				PackedVector2Array([Vector2(0.065, 0.06), Vector2(0.07, 0.065), Vector2(0.058, 0.055)]), 8, 2.0), pants)
		# Bota de cano alto com fivelas.
		LowPoly.part(leg.fore, LowPoly.frustum(ankle + Vector3(0, 0.2, 0), ankle, 0.058, 0.052, 8), boot)
		LowPoly.part(leg.fore, LowPoly.box(ankle + Vector3(0, -0.04, -0.06), Vector3(0.09, 0.07, 0.2)), boot)
		for k in 2:
			LowPoly.part(leg.fore, LowPoly.frustum(ankle + Vector3(0, 0.06 + k * 0.08, 0), ankle + Vector3(0, 0.075 + k * 0.08, 0), 0.06, 0.06, 8), buckle)
		if side < 0.0:
			_leg_l = leg
		else:
			_leg_r = leg


func _build_right_arm() -> void:
	var coat := LowPoly.material(COAT, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var stripe := LowPoly.material(STRIPE)
	var glove := LowPoly.material(GLOVE, 0.0, 0.0, LowPoly.Finish.RUBBER)
	var seam := LowPoly.material(GLOVE_SEAM)
	var rest_hand := bar_frame(true)
	_arm_r = Rig.new(self, SHOULDER_R, rest_hand.origin, UPPER_LEN, FORE_LEN, Vector3(0.7, -0.6, 0.3))
	var s := SHOULDER_R
	var e := _arm_r.e0
	var w := _arm_r.w0
	# Manga do casaco: larga no ombro, dobra no cotovelo, punho justo; faixas brancas duplas.
	LowPoly.part(_arm_r.upper, LowPoly.tube(PackedVector3Array([s + Vector3(0, 0.02, 0.02), s.lerp(e, 0.5), e]),
			PackedVector2Array([Vector2(0.075, 0.07), Vector2(0.066, 0.062), Vector2(0.06, 0.056)]), 8, 2.2), coat, "RightSleeve")
	LowPoly.part(_arm_r.fore, LowPoly.tube(PackedVector3Array([e + (e - w).normalized() * 0.035, e, e.lerp(w, 0.6), w]),
			PackedVector2Array([Vector2(0.045, 0.045), Vector2(0.06, 0.056), Vector2(0.052, 0.048), Vector2(0.046, 0.042)]), 8, 2.2), coat)
	for k in 5:  # pregas da manga no cotovelo e no punho
		var at := e.lerp(w, [-0.04, 0.06, 0.16, 0.78, 0.88][k])
		var r: float = [0.061, 0.0625, 0.0595, 0.0505, 0.049][k]
		LowPoly.part(_arm_r.fore, LowPoly.lathe(at, (w - e) + Vector3(0.02, 0.03, 0) * (1.0 if k % 2 else -1.0), PackedVector2Array([Vector2(-0.012, r - 0.006), Vector2(-0.004, r + 0.002), Vector2(0.003, r + 0.002), Vector2(0.012, r - 0.006)]), 12), coat)
	LowPoly.part(_arm_r.fore, LowPoly.lathe(w, e - w, PackedVector2Array([Vector2(0.002, 0.04), Vector2(0, 0.049), Vector2(0.004, 0.051), Vector2(0.034, 0.052), Vector2(0.038, 0.046)]), 14), stripe)
	for offset: float in [0.0, 0.022]:
		var lift := Vector3(0.0, offset, 0.0)
		LowPoly.part(_arm_r.upper, LowPoly.tube(PackedVector3Array([s + Vector3(0.07, 0, 0) + lift, e + Vector3(0.058, 0, 0) + lift]),
				PackedVector2Array([Vector2(0.006, 0.008), Vector2(0.006, 0.008)]), 4, 2.0), stripe)
		LowPoly.part(_arm_r.fore, LowPoly.tube(PackedVector3Array([e + Vector3(0.058, 0, 0) + lift, w + Vector3(0.045, 0, 0) + lift]),
				PackedVector2Array([Vector2(0.006, 0.008), Vector2(0.006, 0.007)]), 4, 2.0), stripe)
	_hand_r = Hand.new(-1.0, glove, seam, false)
	add_child(_hand_r)


func _build_left_arm(rest_hand: Transform3D) -> void:
	var steel := LowPoly.material(STEEL, 0.85)
	var steel_dark := LowPoly.material(STEEL_DARK, 0.7)
	var coat := LowPoly.material(COAT, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var gold := LowPoly.material(GOLD, 0.7)
	var amber := LowPoly.material(AMBER, 0.0, 1.8)
	var arm := Node3D.new()
	arm.name = "LeftArm"
	add_child(arm)
	left_arm = arm
	gun_arm = arm
	_arm_l = Rig.new(arm, SHOULDER_L, rest_hand.origin, UPPER_LEN, FORE_LEN, Vector3(-0.8, -0.5, 0.3))
	var s := SHOULDER_L
	var e := _arm_l.e0
	var w := _arm_l.w0
	var up_dir := (e - s).normalized()
	# Ombreira vermelha em três lâminas com o leão dourado (losango) e friso de aço.
	for i in 3:
		var c := s + Vector3(-0.03, 0.06 - i * 0.045, 0.0) + up_dir * (i * 0.02)
		LowPoly.part(_arm_l.upper, LowPoly.tube(PackedVector3Array([c + Vector3(0, 0, 0.09), c, c - Vector3(0, 0, 0.1)]),
				PackedVector2Array([Vector2(0.05, 0.05), Vector2(0.11 - i * 0.012, 0.085 - i * 0.01), Vector2(0.05, 0.05)]), 8, 2.0),
				coat if i == 0 else steel)
	LowPoly.part(_arm_l.upper, LowPoly.box(s + Vector3(-0.1, 0.06, -0.01), Vector3(0.012, 0.05, 0.05), Basis(Vector3.RIGHT, PI * 0.25)), gold)
	for k in 6:
		LowPoly.part(_arm_l.upper, LowPoly.bolt(s + Vector3(-0.085, 0.105, 0.07 - k * 0.028), Vector3(-0.75, 0.65, 0), 0.005, 0.004), gold)
	# Braço (rerebrace) em placas sobre a manga.
	LowPoly.part(_arm_l.upper, LowPoly.tube(PackedVector3Array([s, s.lerp(e, 0.5), e]),
			PackedVector2Array([Vector2(0.075, 0.07), Vector2(0.068, 0.064), Vector2(0.062, 0.058)]), 8, 2.4), steel, "LeftRerebrace")
	LowPoly.part(_arm_l.upper, LowPoly.frustum(s.lerp(e, 0.45), s.lerp(e, 0.52), 0.074, 0.074, 8), steel_dark)
	# Cotoveleira: concha com asa, presa ao antebraço.
	var cap := e + (e - s).normalized() * -0.005
	LowPoly.part(_arm_l.fore, LowPoly.tube(PackedVector3Array([cap + (e - w).normalized() * 0.06, cap, cap + (w - e).normalized() * 0.06]),
			PackedVector2Array([Vector2(0.03, 0.03), Vector2(0.085, 0.08), Vector2(0.035, 0.035)]), 8, 2.0), steel)
	LowPoly.part(_arm_l.fore, LowPoly.box(cap + Vector3(-0.07, 0.0, 0.0), Vector3(0.012, 0.11, 0.12), Basis(Vector3.FORWARD, 0.2)), steel_dark)
	# Braçal em três lâminas, luz âmbar e friso vermelho no punho.
	for i in 3:
		var a := e.lerp(w, float(i) / 3.0 - 0.02)
		var b := e.lerp(w, float(i + 1) / 3.0 + 0.04)
		var r := lerpf(0.064, 0.05, float(i) / 2.0)
		var n := a.distance_to(b)
		LowPoly.part(_arm_l.fore, LowPoly.lathe(a, b - a, PackedVector2Array([Vector2(0, r * 0.88), Vector2(n * 0.1, r * 0.95), Vector2(n * 0.82, r * 1.0), Vector2(n * 0.88, r * 1.07), Vector2(n * 0.96, r * 1.07), Vector2(n, r * 0.98)]), 18), steel if i != 1 else steel_dark)
		var ring := Basis.looking_at(b - a, Vector3.UP)
		for k in 8:
			var out := ring * Vector3(cos(k * TAU / 8.0), sin(k * TAU / 8.0), 0.0)
			LowPoly.part(_arm_l.fore, LowPoly.bolt(a.lerp(b, 0.74) + out * r * 0.985, out, 0.0045, 0.003), gold)
	var mid := e.lerp(w, 0.5)
	LowPoly.part(_arm_l.fore, LowPoly.box(mid + Vector3(0.0, 0.06, 0.0), Vector3(0.03, 0.012, 0.05), Basis.looking_at(w - e, Vector3.UP)), amber)
	LowPoly.part(_arm_l.fore, LowPoly.frustum(w + (e - w).normalized() * 0.03, w, 0.054, 0.056, 8), coat)
	_hand_l = Hand.new(1.0, steel, steel_dark, true)
	arm.add_child(_hand_l)
