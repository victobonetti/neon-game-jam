class_name CrossbowModel
extends Node3D
## A besta de neon (ADR-142, refeita no ADR-143): corpo preto e vermelho riscado de luz, braços com o fio
## aceso, corda de luz e um puxador em T onde a segunda mão pega para esticar. `pull` é a corda (0 a 1); `armed`
## falso: sem virote. `carried`: o virote que a mão traz, no espaço da besta. Origem = mão, aponta para −Z.

const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26
const STRING_Y := 0.05
const MUZZLE := Vector3(0.0, STRING_Y, -0.52)
const SIGHT_Y := 0.142
const PINK := Color(1.0, 0.1, 0.38)
const CYAN := Color(0.12, 0.85, 1.0)
const TIP := Vector3(0.26, STRING_Y, -0.25)  ## ponta de um braço
const REST := Vector3(0.0, STRING_Y, -0.25)
const PULL := 0.25  ## m que a corda recua
const HANDLE_UP := 0.034  ## o puxador acima da corda

var pull := 0.0
var armed := true
var carried: Variant = null
var _strings: Array[Node3D] = []
var _handle: Node3D
var _bolt: Node3D
var _spare: Node3D
var _hot: Array[MeshInstance3D] = []  ## a luz que enche os trilhos com a carga
var _flash: MuzzleFlash
var _drawn := 0.0
var _shake := 0.0


func _ready() -> void:
	var red := AkiraKit.red()
	var steel := AkiraKit.steel()
	var rubber := AkiraKit.rubber()
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, rubber, rubber, steel)
	WeaponParts.trigger(self, steel, steel)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.13, 0.0), Vector2(0.12, 0.03), Vector2(-0.44, 0.03), Vector2(-0.5, 0.012), Vector2(-0.3, -0.018), Vector2(-0.04, -0.024)]), 0.044, 0.006, Transform3D(LowPoly.SIDE, Vector3.ZERO)), rubber)
	var edges := []
	var limbs := []
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.14, 0.004), Vector2(0.11, 0.032), Vector2(-0.16, 0.036), Vector2(-0.3, 0.012), Vector2(-0.26, -0.022), Vector2(-0.05, -0.034)]),
				0.013, 0.004, Transform3D(LowPoly.SIDE, Vector3(side * 0.028, 0, 0))), red)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.017, 0.038, -0.24), Vector3(0.009, 0.016, 0.5)), steel)
		var arm := PackedVector3Array([Vector3(side * 0.02, 0.03, -0.43), Vector3(side * 0.1, 0.034, -0.44), Vector3(side * 0.2, 0.042, -0.36), Vector3(side * TIP.x, TIP.y, TIP.z)])
		LowPoly.part(self, LowPoly.tube(arm, PackedVector2Array([Vector2(0.024, 0.012), Vector2(0.022, 0.01), Vector2(0.015, 0.007), Vector2(0.008, 0.005)]), 8, 3.0), red)
		var glow := PackedVector3Array()
		for k in arm.size():
			glow.append(arm[k] + Vector3(side * 0.002, [0.013, 0.011, 0.008, 0.006][k], [-0.01, -0.009, -0.006, 0.0][k]))
		limbs.append(glow)
		edges.append(PackedVector3Array([Vector3(side * 0.0365, 0.006, 0.12), Vector3(side * 0.0365, 0.012, -0.12), Vector3(side * 0.0365, -0.002, -0.27)]))
		edges.append(PackedVector3Array([Vector3(side * 0.029, 0.037, 0.1), Vector3(side * 0.029, 0.039, -0.16), Vector3(side * 0.025, 0.044, -0.48)]))
		LowPoly.part(self, LowPoly.lathe(Vector3(side * TIP.x, TIP.y - 0.014, TIP.z), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.012), Vector2(0.026, 0.012), Vector2(0.026, 0)]), 10), steel)
	# A mira: um aro de luz na frente, acima da mão que puxa.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.075, -0.3), Vector3(0.008, 0.075, 0.016)), rubber)
	AkiraKit.pill(self, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0355, 0.0, -0.01)), 0.03)
	AkiraKit.pill(self, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.0355, 0.0, -0.01)), 0.03)
	AkiraKit.hazard(self, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0325, 0.08)), Vector2(0.036, 0.02), 4)
	LowPoly.fuse(self, [], AkiraKit.INK)
	AkiraKit.neon_lines(self, limbs, 0.005, CYAN)
	AkiraKit.neon_lines(self, edges, 0.0028, PINK)
	AkiraKit.neon_lines(self, [AkiraKit.ring(Vector3(0, SIGHT_Y, -0.3), Vector3.RIGHT * 0.03, Vector3.UP * 0.03, 20)], 0.0018, CYAN, 3.0)
	AkiraKit.light(self, LowPoly.box(Vector3(0, SIGHT_Y, -0.3), Vector3(0.0045, 0.0045, 0.002)), AkiraKit.neon(PINK, 1.6))
	# O que acende e se mexe.
	for side: float in [-1.0, 1.0]:
		var line := Node3D.new()
		add_child(line)
		AkiraKit.neon_lines(line, [PackedVector3Array([Vector3(0, 0, -0.5), Vector3(0, 0, 0.5)])], 0.0038, PINK)
		_strings.append(line)
	_hot = AkiraKit.neon_lines(self, [PackedVector3Array([Vector3(-0.011, 0, 0), Vector3(-0.011, 0, -1)]), PackedVector3Array([Vector3(0.011, 0, 0), Vector3(0.011, 0, -1)])], 0.004, PINK, 5.0)
	for light in _hot:
		light.position = Vector3(0, 0.044, 0.0)
	# O puxador em T: haste curta e uma barra atravessada, com as pontas acesas.
	_handle = Node3D.new()
	add_child(_handle)
	LowPoly.part(_handle, LowPoly.box(Vector3(0, HANDLE_UP * 0.5, 0.012), Vector3(0.012, HANDLE_UP, 0.014)), steel)
	LowPoly.part(_handle, LowPoly.lathe(Vector3(-0.05, HANDLE_UP, 0.012), Vector3.RIGHT, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.0085), Vector2(0.1, 0.0085), Vector2(0.1, 0)]), 10), red)
	LowPoly.fuse(_handle, [], AkiraKit.INK)
	AkiraKit.neon_lines(_handle, [PackedVector3Array([Vector3(-0.056, HANDLE_UP, 0.012), Vector3(-0.05, HANDLE_UP, 0.012)]), PackedVector3Array([Vector3(0.05, HANDLE_UP, 0.012), Vector3(0.056, HANDLE_UP, 0.012)])], 0.0095, PINK, 2.0)
	_bolt = CrossbowModel.make_bolt()
	add_child(_bolt)
	_spare = CrossbowModel.make_bolt()
	add_child(_spare)
	_flash = MuzzleFlash.new()
	_flash.size = 0.26
	_flash.tint = PINK
	_flash.position = MUZZLE
	add_child(_flash)
	_pose()


## O virote: uma haste de luz com três aletas vermelhas. A ponta para −Z, a cauda na origem.
static func make_bolt() -> Node3D:
	var node := Node3D.new()
	for k in 3:
		var turn := Basis(Vector3.BACK, TAU * k / 3.0)
		LowPoly.part(node, LowPoly.box(turn * Vector3(0, 0.011, -0.03), Vector3(0.002, 0.016, 0.05), turn), AkiraKit.red())
	LowPoly.fuse(node, [], AkiraKit.INK)
	AkiraKit.neon_lines(node, [PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -0.27)])], 0.0052, CYAN)
	return node


## Onde a mão pega o puxador com a corda em `at` (0 a 1), no espaço da besta: dorso para cima, dedos para a frente.
static func handle_at(at: float) -> Vector3:
	return REST + Vector3(0, HANDLE_UP, 0.012 + PULL * at)


func kick() -> void:
	_flash.fire()
	_shake = 1.0


func _process(delta: float) -> void:
	_drawn = lerpf(_drawn, pull, 1.0 - exp(-delta * 45.0))
	_shake = maxf(0.0, _shake - delta * 4.0)
	_pose()


func _pose() -> void:
	var jolt := sin(_shake * 46.0) * 0.022 * _shake  # a corda vibra ao soltar
	var nock := REST + Vector3(0, 0, PULL * _drawn + jolt)
	for k in _strings.size():
		var tip := Vector3((-1.0 if k == 0 else 1.0) * TIP.x, TIP.y, TIP.z)
		_strings[k].transform = Transform3D(Basis.looking_at((nock - tip).normalized(), Vector3.UP).scaled_local(Vector3(1, 1, tip.distance_to(nock))), (tip + nock) * 0.5)
	_handle.position = nock
	for light in _hot:
		light.visible = _drawn > 0.02
		light.scale.z = maxf(0.001, 0.48 * _drawn)
	_bolt.visible = armed
	_bolt.position = nock + Vector3(0, -0.002, 0)
	_spare.visible = carried is Transform3D
	if _spare.visible:
		_spare.transform = carried
