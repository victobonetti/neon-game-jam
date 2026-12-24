extends "res://src/characters/rival_model.gd"
## O ANTÍPODA (ADR-115): um robô de uns 3,6 m sentado numa moto comum, que some embaixo dele. Os joelhos
## sobram para os lados, os pés arrastam no chão feito rodinhas de apoio, a mão direita belisca o guidão e a
## esquerda leva o machado de duas lâminas. No peito, o anel que vira a gravidade.
## Montado por peças duras (LowPoly), um nó por osso; braços e pernas dobram por `LimbIk`.

const SIZE := 1.3  ## as medidas abaixo são do robô; na moto ele entra deste tamanho
const SEAT := Vector3(0, 1.24, 0.3) / SIZE  ## bacia
const SHOULDER_AT := Vector3(0.93, 1.02, -0.02)  ## no espaço do tronco
const HIP_AT := Vector3(0.36, 0.0, 0.0)
const NECK_AT := Vector3(0, 1.36, -0.1)
const UPPER := 0.92
const FORE := 1.0
const THIGH := 0.98
const SHIN := 1.12
const FOOT := Vector3(1.02, 0.27, -0.42) / SIZE  ## tornozelo, com o pé arrastando ao lado da roda
const BAR := Vector3(0.37, 1.02, -0.52)  ## na moto: o punho direito do guidão
const BLUE := Color(0.16, 0.52, 1.0)

var gravity := 0.0  ## 0 a 1: o anel do peito carregando a virada
var bow := 0.0  ## 0 a 1: caído sobre o machado depois de pousar
var _trunk: Node3D
var _head: Node3D
var _ring: Node3D
var _arms: Array = []  ## [braço, antebraço] de cada lado (direita, esquerda)
var _legs: Array = []
var _neon: StandardMaterial3D
var _axe_hand := Transform3D(Basis.IDENTITY, Vector3(-0.8, 1.5, -0.7))
var _bow := 0.0
var _sway := 0.0
var _jolt := 0.0
var _head_turn := Vector2.ZERO
var _drag: Array[CPUParticles3D] = []


func _ready() -> void:
	style = &"antipoda"
	_bike(LowPoly.material(palette.white), LowPoly.material(palette.blue), LowPoly.material(palette.gold, 0.6), LowPoly.material(RUBBER), LowPoly.material(STEEL, 0.85))
	lance_pivot = Node3D.new()
	add_child(lance_pivot)
	rider_pivot = Node3D.new()
	rider_pivot.scale = Vector3.ONE * SIZE
	add_child(rider_pivot)
	_neon = LowPoly.material(BLUE, 0.0, 2.4) as StandardMaterial3D
	_build()
	aura = ShieldAura.new()
	add_child(aura)
	_smoke = ImpactFx.smoke(self, Vector3(0, 1.9, 0.5))
	_sparks = ImpactFx.sparks(self, Vector3(0, 2.0, -0.3))
	for side: float in [1.0, -1.0]:
		_drag.append(ImpactFx.sparks(self, Vector3(side * FOOT.x * SIZE, 0.08, FOOT.z * SIZE + 0.2)))
	for node: Node3D in [self, _front, _slider, _swing]:
		LowPoly.fuse(node, [], ink_color(), livery())
	_add_flash_overlay(self)
	_shadow = GroundShadow.attach(self, Vector2(3.6, 3.9), team_glow(palette.blue))
	_pose_robot(0.0)


# --- Peças ---------------------------------------------------------------------------------------

func _build() -> void:
	var plate := LowPoly.material(Color(0.62, 0.68, 0.76), 0.3, 0.0, LowPoly.Finish.PAINT)
	var dark := LowPoly.material(Color(0.1, 0.115, 0.15), 0.6)
	var steel := LowPoly.material(Color(0.4, 0.43, 0.5), 0.9)
	var navy := LowPoly.material(palette.blue, 0.2, 0.0, LowPoly.Finish.PAINT)
	_trunk = _group(rider_pivot)
	_head = _group(_trunk)
	_ring = _group(_trunk)
	_build_trunk(plate, dark, steel, navy)
	_build_head(plate, dark, steel)
	for side: float in [1.0, -1.0]:
		var arm := [_group(rider_pivot), _group(rider_pivot)]
		_build_arm(arm, side, plate, dark, steel, navy)
		_arms.append(arm)
		var leg := [_group(rider_pivot), _group(rider_pivot)]
		_build_leg(leg, plate, dark, steel, navy)
		_legs.append(leg)
	for node: Node3D in [_trunk, _head, _ring] + _arms[0] + _arms[1] + _legs[0] + _legs[1]:
		LowPoly.fuse(node, [], ink_color())


## Tronco em cunha: cintura fina de pistões, peito largo e o motor de gravidade nas costas.
func _build_trunk(plate: Material, dark: Material, steel: Material, navy: Material) -> void:
	LowPoly.part(_trunk, LowPoly.box(Vector3(0, 0.02, 0), Vector3(0.78, 0.3, 0.5)), dark)
	LowPoly.part(_trunk, LowPoly.plate(PackedVector2Array([Vector2(-0.3, 0.16), Vector2(0.3, 0.16), Vector2(0.18, -0.24), Vector2(-0.18, -0.24)]), 0.1, 0.03, Transform3D(Basis.IDENTITY, Vector3(0, 0.0, -0.29))), plate)
	LowPoly.part(_trunk, LowPoly.lathe(Vector3(0, 0.12, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.24), Vector2(0.06, 0.27), Vector2(0.12, 0.22), Vector2(0.18, 0.26), Vector2(0.24, 0.21), Vector2(0.3, 0.25), Vector2(0.4, 0.24)]), 12), dark)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_trunk, LowPoly.frustum(Vector3(side * 0.3, 0.1, -0.08), Vector3(side * 0.42, 0.55, -0.1), 0.05, 0.05, 8), steel)
		LowPoly.part(_trunk, LowPoly.frustum(Vector3(side * 0.31, 0.1, -0.08), Vector3(side * 0.37, 0.34, -0.09), 0.075, 0.075, 8), dark)
	# Peito: duas chapas facetadas por lado, com o vão do anel no meio.
	LowPoly.part(_trunk, LowPoly.box(Vector3(0, 0.88, 0.06), Vector3(1.24, 0.72, 0.66)), dark)
	for side: float in [-1.0, 1.0]:
		var chest := PackedVector2Array([Vector2(side * 0.14, 1.26), Vector2(side * 0.72, 1.32), Vector2(side * 0.82, 1.0), Vector2(side * 0.6, 0.6), Vector2(side * 0.32, 0.5), Vector2(side * 0.14, 0.62), Vector2(side * 0.3, 0.88)])
		if side < 0.0:
			chest.reverse()
		LowPoly.part(_trunk, LowPoly.plate(chest, 0.16, 0.05, Transform3D(Basis(Vector3.UP, side * 0.16), Vector3(0, 0, -0.38))), plate)
		LowPoly.part(_trunk, LowPoly.box(Vector3(side * 0.56, 1.12, -0.49), Vector3(0.26, 0.03, 0.03), Basis(Vector3.UP, side * 0.16) * Basis(Vector3.BACK, side * 0.12)), _neon)
		for k in 3:  # respiros do flanco
			LowPoly.part(_trunk, LowPoly.box(Vector3(side * 0.64, 0.66 + 0.1 * k, 0.12), Vector3(0.05, 0.045, 0.36)), steel)
		# Gola e a base dos ombros.
		LowPoly.part(_trunk, LowPoly.box(Vector3(side * 0.4, 1.33, 0.02), Vector3(0.5, 0.12, 0.5), Basis(Vector3.BACK, side * -0.16)), plate)
		LowPoly.part(_trunk, LowPoly.frustum(Vector3(side * 0.55, 1.02, 0.0), Vector3(side * 0.95, 1.02, 0.0), 0.2, 0.17, 10), steel)
		# Motores de gravidade nas costas: bocas acesas.
		LowPoly.part(_trunk, LowPoly.lathe(Vector3(side * 0.34, 0.92, 0.36), Vector3(0, -0.25, 1), PackedVector2Array([Vector2(0, 0.2), Vector2(0.1, 0.24), Vector2(0.3, 0.24), Vector2(0.36, 0.2), Vector2(0.36, 0.15), Vector2(0.28, 0.13)]), 14), navy)
		LowPoly.part(_trunk, LowPoly.lathe(Vector3(side * 0.34, 0.92, 0.36), Vector3(0, -0.25, 1), PackedVector2Array([Vector2(0.27, 0.14), Vector2(0.3, 0.08), Vector2(0.31, 0.0)]), 14), _neon)
	LowPoly.part(_trunk, LowPoly.box(Vector3(0, 0.92, 0.45), Vector3(0.3, 0.6, 0.22)), dark)
	# O anel que vira a gravidade gira num poço no meio do peito.
	_ring.position = Vector3(0, 0.88, -0.36)
	LowPoly.part(_trunk, LowPoly.lathe(_ring.position, Vector3.FORWARD, PackedVector2Array([Vector2(-0.04, 0.27), Vector2(0.1, 0.27), Vector2(0.13, 0.24), Vector2(0.1, 0.2), Vector2(0.0, 0.19), Vector2(0.0, 0.0)]), 20), steel)
	LowPoly.part(_ring, LowPoly.lathe(Vector3(0, 0, -0.03), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.17), Vector2(0.05, 0.17), Vector2(0.05, 0.13), Vector2(0, 0.13)]), 20), _neon)
	LowPoly.part(_ring, LowPoly.lathe(Vector3(0, 0, -0.02), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.06), Vector2(0.07, 0.045), Vector2(0.09, 0.0)]), 12), _neon)
	for k in 3:
		var a := TAU * k / 3.0
		LowPoly.part(_ring, LowPoly.box(Vector3(cos(a), sin(a), 0) * 0.1 + Vector3(0, 0, -0.045), Vector3(0.12, 0.03, 0.05), Basis(Vector3.BACK, a)), dark)


## Cabeça pequena (o corpo é que é grande): balde facetado, uma fenda azul só e duas antenas.
func _build_head(plate: Material, dark: Material, steel: Material) -> void:
	_head.position = NECK_AT
	LowPoly.part(_head, LowPoly.frustum(Vector3(0, -0.08, 0.02), Vector3(0, 0.1, 0), 0.13, 0.12, 10), dark)
	LowPoly.part(_head, LowPoly.tube(PackedVector3Array([Vector3(0, 0.06, 0), Vector3(0, 0.2, 0), Vector3(0, 0.36, 0.01), Vector3(0, 0.46, 0.03)]),
			PackedVector2Array([Vector2(0.17, 0.18), Vector2(0.22, 0.23), Vector2(0.2, 0.22), Vector2(0.11, 0.13)]), 12, 5.0, Vector3.BACK), plate)
	LowPoly.part(_head, LowPoly.box(Vector3(0, 0.25, -0.2), Vector3(0.38, 0.11, 0.08)), dark)
	LowPoly.part(_head, LowPoly.box(Vector3(0, 0.255, -0.238), Vector3(0.31, 0.042, 0.02)), _neon)
	LowPoly.part(_head, LowPoly.plate(PackedVector2Array([Vector2(-0.13, 0.17), Vector2(0.13, 0.17), Vector2(0.08, 0.02), Vector2(-0.08, 0.02)]), 0.09, 0.02, Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.21))), steel)
	LowPoly.part(_head, LowPoly.plate(PackedVector2Array([Vector2(-0.24, 0.36), Vector2(0.06, 0.5), Vector2(0.24, 0.46), Vector2(0.12, 0.4), Vector2(-0.16, 0.32)]), 0.05, 0.015, Transform3D(LowPoly.SIDE, Vector3.ZERO)), steel)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(_head, LowPoly.lathe(Vector3(side * 0.19, 0.24, 0.02), Vector3(side, 0, 0), PackedVector2Array([Vector2(0, 0.1), Vector2(0.06, 0.1), Vector2(0.08, 0.07), Vector2(0.08, 0)]), 12), dark)
		LowPoly.part(_head, LowPoly.frustum(Vector3(side * 0.24, 0.28, 0.03), Vector3(side * 0.33, 0.72, 0.16), 0.03, 0.008, 6), steel)


## Ossos ao longo de −Z: o braço com a ombreira, o antebraço com o punho fechado.
func _build_arm(arm: Array, side: float, plate: Material, dark: Material, steel: Material, navy: Material) -> void:
	var upper: Node3D = arm[0]
	var fore: Node3D = arm[1]
	LowPoly.part(upper, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, -UPPER), 0.13, 0.11, 10), dark)
	LowPoly.part(upper, LowPoly.tube(PackedVector3Array([Vector3(0, 0, 0.26), Vector3(0, 0, 0.12), Vector3(0, 0, -0.18), Vector3(0, 0, -0.4)]),
			PackedVector2Array([Vector2(0.12, 0.12), Vector2(0.31, 0.3), Vector2(0.33, 0.31), Vector2(0.2, 0.2)]), 12, 4.0), plate)
	LowPoly.part(upper, LowPoly.lathe(Vector3(0, 0, -0.18), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.31), Vector2(0.0, 0.355), Vector2(0.07, 0.35), Vector2(0.07, 0.3)]), 16), navy)
	LowPoly.part(upper, LowPoly.box(Vector3(0, 0, -0.62), Vector3(0.26, 0.24, 0.26)), plate)
	LowPoly.part(upper, LowPoly.lathe(Vector3(-0.17, 0, -UPPER), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.13), Vector2(0.03, 0.155), Vector2(0.31, 0.155), Vector2(0.34, 0.13), Vector2(0.34, 0)]), 14), steel)
	LowPoly.part(fore, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, -FORE), 0.1, 0.09, 10), dark)
	LowPoly.part(fore, LowPoly.tube(PackedVector3Array([Vector3(0, 0, -0.12), Vector3(0, 0, -0.3), Vector3(0, 0, -0.62), Vector3(0, 0, -0.76)]),
			PackedVector2Array([Vector2(0.15, 0.15), Vector2(0.24, 0.23), Vector2(0.21, 0.2), Vector2(0.15, 0.15)]), 12, 4.5), plate)
	LowPoly.part(fore, LowPoly.box(Vector3(0, 0.215, -0.45), Vector3(0.05, 0.04, 0.34)), _neon)
	LowPoly.part(fore, LowPoly.lathe(Vector3(0, 0, -0.78), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.14), Vector2(0.03, 0.16), Vector2(0.06, 0.14)]), 12), steel)
	# O punho: palma e quatro dedos dobrados em volta do que segura.
	LowPoly.part(fore, LowPoly.box(Vector3(0, 0.03, -0.95), Vector3(0.28, 0.12, 0.24)), dark)
	for k in 4:
		var x := -0.105 + 0.07 * k
		LowPoly.part(fore, LowPoly.box(Vector3(x, 0.0, -1.09), Vector3(0.06, 0.15, 0.07)), steel)
		LowPoly.part(fore, LowPoly.box(Vector3(x, -0.085, -1.0), Vector3(0.06, 0.06, 0.2)), steel)
	LowPoly.part(fore, LowPoly.box(Vector3(side * -0.15, -0.04, -0.94), Vector3(0.06, 0.16, 0.1)), steel)


func _build_leg(leg: Array, plate: Material, dark: Material, steel: Material, navy: Material) -> void:
	var thigh: Node3D = leg[0]
	var shin: Node3D = leg[1]
	LowPoly.part(thigh, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, -THIGH), 0.16, 0.13, 10), dark)
	LowPoly.part(thigh, LowPoly.tube(PackedVector3Array([Vector3(0, 0, -0.08), Vector3(0, 0, -0.26), Vector3(0, 0, -0.62), Vector3(0, 0, -0.78)]),
			PackedVector2Array([Vector2(0.18, 0.18), Vector2(0.26, 0.25), Vector2(0.23, 0.22), Vector2(0.16, 0.16)]), 12, 4.5), plate)
	LowPoly.part(thigh, LowPoly.lathe(Vector3(-0.19, 0, -THIGH), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.15), Vector2(0.03, 0.18), Vector2(0.35, 0.18), Vector2(0.38, 0.15), Vector2(0.38, 0)]), 14), steel)
	LowPoly.part(shin, LowPoly.plate(PackedVector2Array([Vector2(-0.17, 0.22), Vector2(0.17, 0.22), Vector2(0.21, 0.02), Vector2(0.0, -0.17), Vector2(-0.21, 0.02)]), 0.1, 0.035, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.21, 0.02))), navy)  # joelheira
	LowPoly.part(shin, LowPoly.frustum(Vector3.ZERO, Vector3(0, 0, -SHIN), 0.13, 0.09, 10), dark)
	LowPoly.part(shin, LowPoly.tube(PackedVector3Array([Vector3(0, 0, -0.16), Vector3(0, 0, -0.36), Vector3(0, 0, -0.82), Vector3(0, 0, -1.0)]),
			PackedVector2Array([Vector2(0.17, 0.17), Vector2(0.26, 0.27), Vector2(0.23, 0.24), Vector2(0.2, 0.22)]), 12, 4.5), plate)
	LowPoly.part(shin, LowPoly.box(Vector3(0, 0.27, -0.6), Vector3(0.05, 0.04, 0.4)), _neon)
	# Pé chato, no ângulo de quem arrasta a sola no asfalto.
	var sole := Basis(Vector3.RIGHT, -1.02)
	LowPoly.part(shin, LowPoly.box(Vector3(0, 0.12, -SHIN - 0.06), Vector3(0.38, 0.17, 0.66), sole), dark)
	LowPoly.part(shin, LowPoly.box(Vector3(0, 0.2, -SHIN + 0.04), Vector3(0.3, 0.14, 0.4), sole), plate)


# --- Pose ----------------------------------------------------------------------------------------

## Onde a mão esquerda segura o machado (espaço da moto).
func hold(weapon: Transform3D, _size_of: float = 1.0, _elbow_to: Vector3 = Vector3.DOWN) -> void:
	_axe_hand = _level() * weapon.orthonormalized()


func _ride(delta: float) -> void:
	_bow = lerpf(_bow, bow, 1.0 - exp(-delta * (14.0 if bow > _bow else 4.0)))
	_jolt *= exp(-6.0 * delta)
	_sway = lerpf(_sway, clampf(_yaw_rate * 0.3, -0.3, 0.3), 1.0 - exp(-5.0 * delta))
	if _look_at is Vector3 and is_inside_tree():
		var to := (_trunk.global_transform.affine_inverse() * (_look_at as Vector3) - NECK_AT).normalized()
		var want := Vector2(clampf(atan2(-to.x, -to.z), -1.1, 1.1), clampf(asin(clampf(to.y, -1.0, 1.0)), -0.7, 0.5)) if to.z < 0.3 else Vector2.ZERO
		_head_turn = _head_turn.lerp(want, 1.0 - exp(-7.0 * delta))
	_ring.rotation.z -= delta * (1.5 + 26.0 * gravity)
	_neon.emission_energy_multiplier = (2.4 if _phase == 1 else 3.4) * (0.9 + 0.1 * sin(_time * 9.0)) + 5.0 * gravity
	var dragging := _speed > 7.0 and gravity <= 0.0 and rider_pivot != null
	for p in _drag:
		p.emitting = dragging
	_pose_robot(clampf(_speed / 45.0, 0.0, 1.0))


func _pose_robot(ratio: float) -> void:
	# Corcunda sobre a moto; no pouso, dobra-se até a cabeça ficar ao alcance da lança.
	var lean_by := lerpf(0.24 + 0.1 * ratio, 1.0, _bow) - 0.3 * _jolt
	var bob := sin(_time * 7.0) * 0.012 * (0.3 + ratio)
	_trunk.transform = Transform3D(Basis(Vector3.BACK, _sway) * Basis(Vector3.RIGHT, -lean_by), SEAT + Vector3(0, bob - 0.12 * _bow, 0))
	_head.basis = Basis(Vector3.UP, _head_turn.x) * Basis(Vector3.RIGHT, _head_turn.y + lean_by * 0.75)
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var from: Vector3 = _trunk.transform * Vector3(side * SHOULDER_AT.x, SHOULDER_AT.y, SHOULDER_AT.z)
		var to: Vector3 = (ride.bars() * BAR if i == 0 else _axe_hand.origin) / SIZE
		to = LimbIk.reach(from, to, UPPER, FORE)
		_bend(_arms[i], from, to, UPPER, FORE, Vector3(side * 1.0, -0.25, 0.7))
		var hip: Vector3 = SEAT + Vector3(side * HIP_AT.x, bob - 0.12 * _bow, 0.0)
		var foot := Vector3(side * FOOT.x, FOOT.y + 0.015 * sin(_time * 31.0 + i) * ratio, FOOT.z)
		foot = foot.lerp(Vector3(side * 0.62, 0.42, 0.35), gravity * 0.8)  # no salto, encolhe as pernas
		_bend(_legs[i], hip, LimbIk.reach(hip, foot, THIGH, SHIN), THIGH, SHIN, Vector3(side * 0.8, 0.75, -0.5))


static func _bend(limb: Array, a: Vector3, c: Vector3, len_a: float, len_b: float, pole: Vector3) -> void:
	var b := LimbIk.middle(a, c, len_a, len_b, pole)
	var out := LimbIk.bend_of(a, b, c)
	(limb[0] as Node3D).transform = LimbIk.frame(a, b, out)
	(limb[1] as Node3D).transform = LimbIk.frame(b, c, out)


# --- Interface do rival (rival_bike.gd) ---------------------------------------------------------

func show_lance(_state: LanceState, _rules: JoustRules, _ratio: float) -> void:
	pass


func show_gun(_drawn: bool, _dir: Vector3) -> void:
	pass


func show_torch(_held: bool, _firing: bool) -> void:
	pass


func knock(amount: float, _side: float = 0.0) -> void:
	_jolt = maxf(_jolt, amount * 0.6)


func set_damage(rider_loss: float, bike_loss: float) -> void:
	_smoke.emitting = maxf(rider_loss, bike_loss) > 0.4
	_sparks.emitting = maxf(rider_loss, bike_loss) > 0.65
	wear_out(bike_loss)


func set_phase(phase: int) -> void:
	_phase = phase


## Vencido: o robô inteiro cai da motinha, que segue sozinha.
func detach_rider() -> Node3D:
	var body := rider_pivot
	rider_pivot = null
	_neon.emission_energy_multiplier = 0.15
	for p in _drag:
		p.emitting = false
	return body
