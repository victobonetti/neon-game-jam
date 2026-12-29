class_name RiderBody
extends Node3D
## O corpo de quem é visto de fora (ADR-86): rivais, chefes e os outros jogadores.
##
## Montado, tudo parte da bacia: o tronco é uma cadeia de três ossos numa mola, levada pela curva,
## pela aceleração e pelos golpes; a cabeça compensa a inclinação e procura o alvo; o braço esquerdo
## vai aonde a arma está e o direito torce o acelerador; o joelho de dentro abre na curva e, no
## cavalo de pau, o pé sai da pedaleira. Arrancado da moto, os braços e pernas ficam soltos: pontos
## com peso presos às juntas, que arrastam no chão.
## As medidas são as da escultura (tools/personagens/receitas.py). Espaço da moto: −Z à frente.

const PELVIS := Vector3(0, 0.985, 0.35)
const SPINE := Vector3(0, 1.095, 0.262)
const CHEST := Vector3(0, 1.24, 0.115)
const NECK := Vector3(0, 1.41, -0.075)
const HEAD := Vector3(0, 1.475, -0.137)
const SHOULDER := Vector3(-0.2, 1.362, -0.075)  ## esquerdo
const ELBOW := Vector3(-0.8, -0.45, 0.35)  ## para onde o cotovelo esquerdo aponta
const UPPER := 0.31
const FORE := 0.29
const THIGH := 0.45
const SHIN := 0.44
const BAR := Vector3(0.31, 0.995, -0.565)  ## punho direito do guidão, como foi esculpido
const BAR_RISE := Vector3(0.03, 0.07, 0.05)  ## até o punho da Véspera (ADR-188)
const BEND_MAX := 0.5  ## rad que o tronco se inclina para uma mão alcançar
const TWIST := Vector3(0.36, 0.34, 0.3)  ## quanto da virada fica na bacia, na cintura e no peito
const RAG_GRAVITY := 14.0
const PLATED: Array[StringName] = [&"rider", &"ariete", &"rainha"]

var skin: CharacterSkin
var model: StringName = &"rider"
var plate_count := 0
var chest := Transform3D.IDENTITY  ## quanto o peito saiu da pose de descanso (para a capa)
var head := Transform3D.IDENTITY
var hips := Transform3D.IDENTITY
var waist := Transform3D.IDENTITY
var loose := false  ## arrancado da moto

var _id := {}
var _torso := Spring3.new(2.6, 0.5)
var _shift := Spring3.new(3.2, 0.7)
var _gaze := Spring3.new(3.0, 0.8)
var _fidget := -5.0  ## s: a mão direita se ajeita no punho quando chega a 0
var _foot_out := [0.0, 0.0]
var _t := 0.0
var _phase := 0.0
var _limbs: Array[Dictionary] = []
var _bounces := 0


func setup(p_model: StringName, colors: Dictionary, far_ink: Color) -> void:
	model = p_model
	skin = CharacterSkin.make(model, colors, far_ink)
	skin.set_meta(&"ink", true)  # o brilho de golpe dele é no próprio material
	skin.mesh.lod_bias = 0.35  # visto de longe: troca cedo para a malha leve
	add_child(skin)
	plate_count = 3 if PLATED.has(model) else 0
	for i in skin.skeleton.get_bone_count():
		_id[StringName(skin.skeleton.get_bone_name(i))] = i
	_phase = randf() * TAU
	animate(0.0, {})


func _joint(name: StringName) -> Vector3:
	return skin.rest(_id[name]).origin


## Um quadro montado. `p`: speed (m/s), accel (m/s²), yaw_rate (rad/s, + = esquerda), grip
## (Transform3D: punho esquerdo; ausente = no guidão), elbow (Vector3: para onde o cotovelo aponta),
## look (Vector3: para onde olha), bars (Transform3D: guidão virado), air (bool), still (0 a 1: parado, pé no
## chão), dip (m: quanto a suspensão afundou), right e right_blend (o punho direito fora do guidão), twist (rad: o
## corpo virado sobre o banco, + = esquerda; as pernas ficam).
func animate(dt: float, p: Dictionary) -> void:
	_t += dt
	var speed: float = p.get("speed", 0.0)
	var yaw_rate: float = clampf(p.get("yaw_rate", 0.0), -3.0, 3.0)
	var ratio := clampf(speed / 40.0, 0.0, 1.0)
	var look: Vector3 = p.get("look", Vector3.FORWARD)
	var twist: float = p.get("twist", 0.0)
	var yaw := clampf(wrapf(atan2(-look.x, -look.z) - twist, -PI, PI), -1.2, 1.2)  # em relação ao peito
	var pitch := clampf(atan2(look.y, Vector2(look.x, look.z).length()), -0.6, 0.6)
	var curve := clampf(yaw_rate * speed * 0.014, -0.34, 0.34)
	var on_bar := not p.has("grip")
	var accel: float = p.get("accel", 0.0)
	var up := 1.0 if bool(p.get("air", false)) else 0.0
	var still: float = p.get("still", 0.0)
	# Pendurado na curva, deitado no tanque a toda, erguido na freada, em pé nas pedaleiras no ar (ADR-112).
	var hang := curve / 0.34
	var brake := smoothstep(6.0, 34.0, -accel)
	var tuck := smoothstep(30.0, 54.0, speed) * (1.0 - brake) * (1.0 - absf(hang) * 0.5) * (1.0 - minf(1.0, absf(twist)))
	var want := Vector3(-0.1 * ratio - 0.22 * tuck - clampf(accel, 0.0, 20.0) * 0.005 + 0.3 * brake - 0.14 * up + 0.12 * still, yaw * 0.22, curve * 1.15)
	if not on_bar:
		# O tronco vai com o braço (ADR-110): mão à frente leva o ombro à frente, mão alta abre o peito,
		# mão para fora puxa o corpo para o lado.
		var out: Vector3 = twist_frame(twist).affine_inverse() * (p.grip as Transform3D).origin - SHOULDER
		want += Vector3(0.1 + clampf(out.y * 0.3, -0.12, 0.14), yaw * 0.14 + clampf(out.z * 0.75 + 0.1, -0.34, 0.4), clampf(-out.x * 0.25 - 0.06, -0.12, 0.1))
	if dt > 0.0:
		_torso.step(want, dt)
		_shift.step(Vector3(-hang * 0.15 - 0.05 * still, -0.012 * ratio - 0.03 * absf(hang) + 0.12 * up - 0.35 * maxf(0.0, float(p.get("dip", 0.0)) - 0.06),
				0.03 * ratio + 0.05 * tuck - 0.05 * brake + 0.04 * up), dt)
		_fidget += dt
		if _fidget > 0.6:
			_fidget = -randf_range(4.0, 10.0)
		_gaze.step(Vector3(pitch, yaw + twist, 0.0), dt)
	var rot := _torso.value.clamp(Vector3(-0.7, -0.9, -0.6), Vector3(0.8, 0.9, 0.6))
	var breath := sin(_t * 1.9 + _phase) * 0.012 * (1.0 - 0.6 * ratio)
	var buzz := Vector3(sin(_t * 71.0 + _phase), sin(_t * 83.0), 0.0) * 0.0016 * ratio
	# Mão esquerda na arma ou no guidão; a direita não larga o guidão.
	var bars: Transform3D = p.get("bars", Transform3D.IDENTITY)
	var left: Transform3D = p.get("grip", bars * _bar(false, 0.0))
	var right := bars * _bar(true, -0.35 * clampf(accel * 0.12, 0.0, 1.0))
	right.origin += Vector3(0.0, 0.035, 0.02) * sin(PI * clampf(_fidget / 0.6, 0.0, 1.0)) * (1.0 - brake)
	var free_hand := smoothstep(0.35, 0.8, absf(twist))
	if free_hand > 0.0:  # virado demais para o guidão: a mão pousa na coxa
		right = right.interpolate_with(Transform3D(right.basis, PELVIS + Vector3(0.25, 0.13, -0.27)), free_hand)
	var busy: float = p.get("right_blend", 0.0)
	if busy > 0.0:  # a segunda mão na arma (a corda da besta, ADR-143)
		right = right.interpolate_with(p.right, busy)
	# Mão longe demais: o tronco inteiro se inclina até ela a partir da bacia, um pouco em cada junta (ADR-161).
	# Empurrar só o peito entortava a coluna.
	var bend := Vector3.ZERO
	var slid := _shift.value + buzz
	_stack(rot, breath, bend, slid, twist)
	for k in 4:
		var miss := _miss(&"arm_l", left.origin, 0.97) + _miss(&"arm_r", right.origin, 0.985)
		if miss.length() < 0.002:
			break
		var arm := chest * CHEST.lerp(NECK, 0.7) - hips * PELVIS
		bend = (bend + arm.cross(miss) / arm.length_squared() * 1.4).limit_length(BEND_MAX)
		_stack(rot, breath, bend, slid, twist)
	# O que ainda falta quem dá é o quadril no banco: o corpo vai todo junto.
	slid += (_miss(&"arm_l", left.origin, 0.97) + _miss(&"arm_r", right.origin, 0.985)).limit_length(0.1)
	_stack(rot, breath, bend, slid, twist)
	var pelvis := hips
	# Cabeça: olha o alvo e fica quase em pé mesmo com o corpo deitado na curva.
	var face := Basis.from_euler(Vector3(_gaze.value.x, _gaze.value.y, rot.z * 0.35))
	var turn := (chest.basis.inverse() * face).get_rotation_quaternion()
	var neck := chest * LimbIk.about(NECK, Basis(Quaternion.IDENTITY.slerp(turn, 0.4)))
	head = neck * LimbIk.about(HEAD, Basis(Quaternion.IDENTITY.slerp(turn, 0.6)))
	for pair: Array in [[&"pelvis", pelvis], [&"spine", waist], [&"chest", chest], [&"neck", neck], [&"head", head]]:
		skin.place(_id[pair[0]], (pair[1] as Transform3D) * skin.rest(_id[pair[0]]))
	_arm("l", left, p.get("elbow", ELBOW))
	_arm("r", right, Vector3(0.75, -0.6, 0.25))
	for i in 2:
		var s := "l" if i == 0 else "r"
		var side := -1.0 if i == 0 else 1.0
		var inner := clampf(yaw_rate * -side, 0.0, 3.0)  # curva para este lado
		_foot_out[i] = lerpf(_foot_out[i], smoothstep(1.3, 2.0, inner) * smoothstep(6.0, 14.0, speed), 1.0 - exp(-7.0 * dt))
		var out: float = _foot_out[i]
		var hip := pelvis * _joint(StringName("thigh_" + s))
		var ankle := _joint(StringName("foot_" + s)) + Vector3(side * 0.24, -0.27, -0.24) * out
		if i == 0:
			ankle = ankle.lerp(Vector3(-0.4, 0.1, 0.12), smoothstep(0.0, 1.0, still))
		_leg(s, hip, ankle, Vector3(side * (0.4 + inner * 0.5 + 1.1 * maxf(0.0, -hang * side)), 0.25, -1.0), -0.25 * out)


## Bacia, cintura e peito, cada junta presa na de baixo. `rot`: a pose; `bend`: a inclinação para alcançar.
func _stack(rot: Vector3, breath: float, bend: Vector3, slid: Vector3, twist: float) -> void:
	hips = LimbIk.about(PELVIS, _turned(bend * 0.4) * Basis(Vector3.UP, twist * TWIST.x) * _pose(rot, SPINE - PELVIS, 0.4, 0.2))
	hips.origin += slid
	waist = hips * LimbIk.about(SPINE, _turned(Basis(Vector3.UP, -twist * TWIST.x) * bend * 0.32) * Basis(Vector3.UP, twist * TWIST.y) * _pose(rot, CHEST - SPINE, 0.32, 0.35))
	chest = waist * LimbIk.about(CHEST, _turned(Basis(Vector3.UP, -twist * (TWIST.x + TWIST.y)) * bend * 0.28) * Basis(Vector3.UP, twist * TWIST.z) * _pose(rot + Vector3(breath, 0.0, 0.0), NECK - CHEST, 0.28, 0.45))


## Onde o peito vai parar com o corpo virado `twist` sobre o banco. O que ele segura vai junto, então braço e arma
## ficam em relação ao peito como sempre (ADR-185).
static func twist_frame(twist: float) -> Transform3D:
	if twist == 0.0:
		return Transform3D.IDENTITY
	return LimbIk.about(PELVIS, Basis(Vector3.UP, twist * TWIST.x)) * LimbIk.about(SPINE, Basis(Vector3.UP, twist * TWIST.y)) \
			* LimbIk.about(CHEST, Basis(Vector3.UP, twist * TWIST.z))


## A parte de uma junta: inclina `lean` da pose e torce `twist` dela em volta da própria coluna (`along`). Em volta
## da vertical, com o corpo deitado no tanque, cada junta jogava a de cima para o lado e a coluna fazia um S.
static func _pose(rot: Vector3, along: Vector3, lean: float, twist: float) -> Basis:
	return Basis.from_euler(Vector3(rot.x * lean, 0.0, rot.z * lean)) * Basis(along.normalized(), rot.y * twist)


static func _turned(v: Vector3) -> Basis:
	return Basis(v.normalized(), v.length()) if v.length_squared() > 1e-8 else Basis.IDENTITY


## Quanto falta para o braço chegar em `hand` sem passar de `most` do comprimento dele.
func _miss(joint: StringName, hand: Vector3, most: float) -> Vector3:
	var to := hand - chest * _joint(joint)
	return to.normalized() * maxf(0.0, to.length() - (UPPER + FORE) * most)


func _bar(right: bool, twist: float) -> Transform3D:
	var id: int = _id[&"hand_r"]
	var xf := skin.rest(id)
	xf = LimbIk.about(BAR, Basis(Vector3(1, -0.1, 0.33).normalized(), twist)) * xf
	xf.origin += BAR_RISE
	if right:
		return xf
	var b := xf.basis
	return Transform3D(Basis(Vector3(b.x.x, -b.x.y, -b.x.z), Vector3(-b.y.x, b.y.y, b.y.z), Vector3(-b.z.x, b.z.y, b.z.z)), Vector3(-xf.origin.x, xf.origin.y, xf.origin.z))


func _arm(s: String, hand: Transform3D, pole: Vector3) -> void:
	var shoulder := chest * _joint(StringName("arm_" + s))
	var wrist := LimbIk.reach(shoulder, hand.origin, UPPER, FORE)
	_place_arm(s, shoulder, LimbIk.middle(shoulder, wrist, UPPER, FORE, chest.basis * pole), wrist, hand.basis)


func _place_arm(s: String, shoulder: Vector3, elbow: Vector3, wrist: Vector3, hand: Basis) -> void:
	var up: int = _id[StringName("arm_" + s)]
	var bend := LimbIk.bend_of(shoulder, elbow, wrist)
	var upper := LimbIk.frame(shoulder, elbow, bend)
	skin.place(up, upper)
	skin.place(_id[StringName("fore_" + s)], LimbIk.frame(elbow, wrist, bend))
	skin.place(_id[StringName("hand_" + s)], Transform3D(hand, wrist))
	# A ombreira acompanha metade do braço: a placa desliza, não gruda.
	var pad: int = _id[StringName("pauldron_" + s)]
	var moved := (chest.basis.inverse() * upper.basis * skin.rest(up).basis.inverse()).get_rotation_quaternion()
	skin.place(pad, Transform3D(chest.basis * Basis(Quaternion.IDENTITY.slerp(moved, 0.45)), shoulder) * Transform3D(skin.rest(pad).basis, Vector3.ZERO))


func _leg(s: String, hip: Vector3, ankle: Vector3, pole: Vector3, toe: float) -> void:
	var foot: int = _id[StringName("foot_" + s)]
	var to := LimbIk.reach(hip, ankle, THIGH, SHIN)
	_place_leg(s, hip, LimbIk.middle(hip, to, THIGH, SHIN, pole), to, Basis(Vector3.RIGHT, toe) * skin.rest(foot).basis)


func _place_leg(s: String, hip: Vector3, knee: Vector3, ankle: Vector3, foot: Basis) -> void:
	var bend := LimbIk.bend_of(hip, knee, ankle)
	skin.place(_id[StringName("thigh_" + s)], LimbIk.frame(hip, knee, bend))
	skin.place(_id[StringName("shin_" + s)], LimbIk.frame(knee, ankle, bend))
	skin.place(_id[StringName("foot_" + s)], Transform3D(foot, ankle))


## Golpe: o tronco chicoteia para trás e torce para o lado de onde veio (`side` +1 = direita).
func hit(amount: float, side: float) -> void:
	var k := clampf(amount, 0.25, 1.2)
	_torso.kick(Vector3(13.0 * k, -side * 11.0 * k, -side * 9.0 * k))
	_shift.kick(Vector3(-side * 0.5 * k, 0.25 * k, 0.7 * k))
	_gaze.kick(Vector3(-7.0 * k, side * 6.0 * k, 0.0))


## Onde fica a mão esquerda de quem aponta para `dir` (espaço da moto): no fim de um braço que sai do
## ombro nessa direção. `reach`: quanto estica. Para trás das costas e por cima do peito o braço tem limite.
static func aim_hand(dir: Vector3, reach: float, offset := Vector3.ZERO) -> Vector3:
	var yaw := clampf(atan2(-dir.x, -dir.z), -0.75, 2.0)
	var pitch := clampf(atan2(dir.y, Vector2(dir.x, dir.z).length()), -0.8, 0.9)
	return SHOULDER + Basis.from_euler(Vector3(pitch, yaw, 0.0)) * (Vector3.FORWARD * reach) + offset


## Coice da arma na mão.
func recoil(amount: float) -> void:
	_torso.kick(Vector3(1.6, -1.2, 0.0) * amount)
	_gaze.kick(Vector3(-1.0, 0.0, 0.0) * amount)


## Em pé, a pé (tela de início, ADR-96). Espaço do corpo: os pés no chão, virado para −Z. `p`:
## t (relógio da respiração), hips, spine, chest (Vector3: giros), shift (Vector3: bacia), look (Vector2:
## giro e inclinação da cabeça), left e right (Transform3D: punhos; sem eles, o braço cai solto),
## feet ([esquerdo, direito]: Vector3 no chão).
func stand(p: Dictionary) -> void:
	var t: float = p.get("t", 0.0)
	var breath := sin(t * 1.6) * 0.012
	# A escultura nasce curvada sobre o tanque, da bacia à nuca: quem mais desdobra é a bacia, senão o quadril
	# fica apontando para trás e o tronco cai para a frente.
	hips = LimbIk.about(PELVIS, Basis.from_euler(Vector3(0.64, 0.0, 0.0) + (p.get("hips", Vector3.ZERO) as Vector3)))
	hips.origin += (p.get("shift", Vector3.ZERO) as Vector3) + Vector3(0.006 * sin(t * 0.7), 0.0, 0.0)
	var spine := hips * LimbIk.about(SPINE, Basis.from_euler(Vector3(0.16, 0.0, 0.0) + (p.get("spine", Vector3.ZERO) as Vector3)))
	chest = spine * LimbIk.about(CHEST, Basis.from_euler(Vector3(-0.06 + breath, 0.0, 0.0) + (p.get("chest", Vector3.ZERO) as Vector3)))
	var look: Vector2 = p.get("look", Vector2.ZERO)
	var face := Basis.from_euler(Vector3(look.y + breath * 0.5, look.x, 0.0))
	var bend := (chest.basis.inverse() * face).get_rotation_quaternion()
	var neck := chest * LimbIk.about(NECK, Basis(Quaternion.IDENTITY.slerp(bend, 0.4)))
	head = neck * LimbIk.about(HEAD, Basis(Quaternion.IDENTITY.slerp(bend, 0.6)))
	for pair: Array in [[&"pelvis", hips], [&"spine", spine], [&"chest", chest], [&"neck", neck], [&"head", head]]:
		skin.place(_id[pair[0]], (pair[1] as Transform3D) * skin.rest(_id[pair[0]]))
	var feet: Array = p.get("feet", [Vector3(-0.2, 0.0, 0.36), Vector3(0.2, 0.0, 0.2)])
	for i in 2:
		var s := "l" if i == 0 else "r"
		var side := -1.0 if i == 0 else 1.0
		var hand: Variant = p.get("left" if i == 0 else "right")
		var shoulder := chest * _joint(StringName("arm_" + s))
		if hand is Transform3D:
			_place_hanging(s, shoulder, hand, side)
		else:
			# Solto, o braço cai a prumo, seja qual for a inclinação do peito.
			var wrist := LimbIk.reach(shoulder, shoulder + Vector3(side * 0.13, -0.56, -0.05), UPPER, FORE)
			var elbow := LimbIk.middle(shoulder, wrist, UPPER, FORE, Vector3(side * 0.6, 0.0, 0.8))
			_place_arm(s, shoulder, elbow, wrist, LimbIk.frame(elbow, wrist, LimbIk.bend_of(shoulder, elbow, wrist)).basis)
		var hip := hips * _joint(StringName("thigh_" + s))
		var foot: Vector3 = feet[i]
		var to := LimbIk.reach(hip, foot + Vector3.UP * 0.095, THIGH, SHIN)
		_place_leg(s, hip, LimbIk.middle(hip, to, THIGH, SHIN, Vector3(side * 0.45, 0.0, -1.0)), to, Basis(Vector3.UP, -side * 0.45))


## Braço caído segurando alguma coisa: quase reto, com o cotovelo um pouco para trás.
func _place_hanging(s: String, shoulder: Vector3, hand: Transform3D, side: float) -> void:
	var wrist := LimbIk.reach(shoulder, hand.origin, UPPER, FORE)
	_place_arm(s, shoulder, LimbIk.middle(shoulder, wrist, UPPER, FORE, Vector3(side * 0.35, 0.0, 0.9)), wrist, hand.basis)


# --- solto no ar e no chão ------------------------------------------------------------------------

func let_go() -> void:
	loose = true
	_limbs.clear()
	for s: String in ["arm_l", "arm_r", "thigh_l", "thigh_r"]:
		var arm := s.begins_with("arm")
		var next := StringName(("fore_" if arm else "shin_") + s.right(1))
		var last := StringName(("hand_" if arm else "foot_") + s.right(1))
		var side := -1.0 if s.ends_with("l") else 1.0
		var mid := global_transform * skin.pose(_id[next]).origin
		var end := global_transform * skin.pose(_id[last]).origin
		_limbs.append({"root": StringName(s), "arm": arm, "side": s.right(1), "a": UPPER if arm else THIGH, "b": FORE if arm else SHIN,
				"mid": mid, "end": end, "mid0": mid, "end0": end,
				"pole": Vector3(side * 0.5, -0.4, 0.8) if arm else Vector3(side * 0.25, 0.3, -1.0)})


func _process(delta: float) -> void:
	if loose and skin != null and delta > 0.0:
		_rag(minf(delta, 0.04))


func _rag(dt: float) -> void:
	_t += dt
	var tumble := get_parent().get_parent() as RiderTumble
	var velocity := tumble.velocity if tumble != null else Vector3.ZERO
	if tumble != null and tumble.bounces != _bounces:
		_bounces = tumble.bounces
		_torso.kick(Vector3(randf_range(-9, 9), randf_range(-6, 6), randf_range(-6, 6)))
		_gaze.kick(Vector3(randf_range(-8, 8), randf_range(-6, 6), 0))
	# Solto, o corpo desdobra da posição de pilotar e a cabeça pende.
	var calm := tumble != null and tumble.grounded
	var rot := _torso.step(Vector3(0.42 if calm else 0.15, 0.0, 0.0), dt)
	_gaze.step(Vector3(0.15 if calm else -0.2, 0.25 if calm else 0.0, 0.0), dt)
	var spine := LimbIk.about(SPINE, Basis.from_euler(rot * 0.45))
	chest = spine * LimbIk.about(CHEST, Basis.from_euler(rot * 0.55))
	var nod := Basis.from_euler(_gaze.value)
	var neck := chest * LimbIk.about(NECK, nod)
	head = neck * LimbIk.about(HEAD, nod)
	for pair: Array in [[&"pelvis", Transform3D.IDENTITY], [&"spine", spine], [&"chest", chest], [&"neck", neck], [&"head", head]]:
		skin.place(_id[pair[0]], (pair[1] as Transform3D) * skin.rest(_id[pair[0]]))
	var world := global_transform.orthonormalized()
	var back := world.affine_inverse()
	var drag := exp(-1.6 * dt)
	for limb in _limbs:
		var root := world * ((chest if limb.arm else Transform3D.IDENTITY) * _joint(limb.root))
		for key: String in ["mid", "end"]:
			var at: Vector3 = limb[key]
			var moved: Vector3 = at - (limb[key + "0"] as Vector3)
			# Arrasto em relação ao corpo: os membros ficam para trás, mas não descolam.
			moved = velocity * dt + (moved - velocity * dt) * drag
			limb[key + "0"] = at
			limb[key] = at + moved.limit_length(1.2) + Vector3.DOWN * RAG_GRAVITY * dt * dt
		var bend := world.basis * (limb.pole as Vector3).normalized()
		for _pass in 3:
			var mid: Vector3 = limb.mid
			var end: Vector3 = limb.end
			mid = root + (mid - root).normalized() * float(limb.a)
			var span := end - root
			var far := clampf(span.length(), 0.24, float(limb.a) + float(limb.b) - 0.01)
			end = root + span.normalized() * far
			mid = mid.lerp(LimbIk.middle(root, end, limb.a, limb.b, bend), 0.35)  # junta não dobra ao contrário
			end = mid + (end - mid).normalized() * float(limb.b)
			if tumble != null:
				mid = tumble.lifted(mid, 0.07)
				end = tumble.lifted(end, 0.07)
			limb.mid = mid
			limb.end = end
		if tumble != null and tumble.above(limb.end) < 0.09:
			limb.end0 = (limb.end as Vector3) - ((limb.end as Vector3) - (limb.end0 as Vector3)) * 0.6  # arrasta no chão
		var a := back * root
		var end_l := LimbIk.reach(a, back * (limb.end as Vector3), limb.a, limb.b)
		var mid_l := LimbIk.middle(a, end_l, limb.a, limb.b, (back * (limb.mid as Vector3)) - (a + end_l) * 0.5)
		var along := LimbIk.frame(mid_l, end_l, LimbIk.bend_of(a, mid_l, end_l)).basis
		if limb.arm:
			_place_arm(limb.side, a, mid_l, end_l, along)
		else:
			_place_leg(limb.side, a, mid_l, end_l, along * Basis(Vector3.RIGHT, 1.1))
