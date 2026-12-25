class_name CrossbowModel
extends Node3D
## A besta de neon (ADR-142): carenagem vermelha-cápsula, dois trilhos de aço que aceleram o virote, braços
## curtos de fibra com cordas de luz e uma bateria ligada por cabo. `charge` puxa a corda e acende os trilhos;
## `armed` falso: sem virote, a corda frouxa. Origem = mão, aponta para −Z.

const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26
const MUZZLE := Vector3(0.0, 0.034, -0.52)
const SIGHT_Y := 0.098
const PINK := Color(1.0, 0.16, 0.42)
const CYAN := Color(0.3, 0.95, 1.0)
const TIP := Vector3(0.235, 0.034, -0.27)  ## ponta de um braço
const REST := Vector3(0.0, 0.034, -0.24)
const PULL := 0.17  ## m que a corda recua

var charge := 0.0
var armed := true
var _strings: Array[MeshInstance3D] = []
var _bolt: Node3D
var _hot: Array[MeshInstance3D] = []  ## a luz que enche os trilhos com a carga
var _flash: MuzzleFlash
var _drawn := 0.0
var _shake := 0.0


func _ready() -> void:
	var red := AkiraKit.red()
	var dark_red := AkiraKit.dark_red()
	var steel := AkiraKit.steel()
	var worn := AkiraKit.worn()
	var rubber := AkiraKit.rubber()
	var side_xf := Transform3D(LowPoly.SIDE, Vector3.ZERO)
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, rubber, rubber, worn)
	WeaponParts.trigger(self, steel, worn)
	# Corpo: um bloco comprido e chato, com a carenagem vermelha por fora.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.09, -0.002), Vector2(0.085, 0.022), Vector2(-0.2, 0.024), Vector2(-0.26, 0.012), Vector2(-0.25, -0.02), Vector2(-0.04, -0.022)]), 0.05, 0.006, side_xf), steel)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.1, 0.0), Vector2(0.075, 0.034), Vector2(-0.06, 0.046), Vector2(-0.2, 0.028), Vector2(-0.3, 0.004), Vector2(-0.27, -0.024), Vector2(-0.09, -0.03), Vector2(-0.03, -0.012)]),
				0.014, 0.004, Transform3D(LowPoly.SIDE, Vector3(side * 0.031, 0, 0))), red)
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.0385, 0.006, -0.17), Vector3(0.002, 0.007, 0.16)), AkiraKit.bone())
		for z: float in [0.055, -0.06, -0.235]:
			LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.038, -0.006, z), Vector3(side, 0, 0), 0.005, 0.003), worn)
		# Trilho que acelera o virote, com anéis.
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.018, 0.034, -0.34), Vector3(0.012, 0.022, 0.36)), worn)
		for k in 4:
			LowPoly.part(self, LowPoly.box(Vector3(side * 0.021, 0.034, -0.27 - k * 0.07), Vector3(0.018, 0.034, 0.014)), dark_red if k % 2 == 0 else steel)
		# Braço: lâmina curta que varre para trás.
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.02, 0.03, -0.4), Vector3(side * 0.09, 0.032, -0.41), Vector3(side * 0.18, 0.034, -0.35), Vector3(side * TIP.x, TIP.y, TIP.z)]),
				PackedVector2Array([Vector2(0.024, 0.011), Vector2(0.022, 0.009), Vector2(0.016, 0.007), Vector2(0.009, 0.005)]), 8, 3.0), red)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.05, 0.043, -0.416), Vector3(side * 0.12, 0.043, -0.404), Vector3(side * 0.19, 0.042, -0.345)]),
				PackedVector2Array([Vector2(0.004, 0.002), Vector2(0.004, 0.002), Vector2(0.003, 0.002)]), 5), AkiraKit.bone())
		LowPoly.part(self, LowPoly.lathe(Vector3(side * TIP.x, TIP.y - 0.012, TIP.z), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.013), Vector2(0.024, 0.013), Vector2(0.024, 0)]), 10), steel)
	# Ponte da frente, estribo e o trilho da mira.
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.028, -0.41), Vector3(0.09, 0.034, 0.05)), dark_red)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.05, -0.05), Vector3(0.028, 0.016, 0.16)), steel)
	WeaponParts.rail(self, Vector3(0, 0.062, -0.05), 0.12, 0.022, worn)
	# Mira: um aro baixo com ponto de luz.
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.box(Vector3(side * 0.018, 0.088, -0.09), Vector3(0.005, 0.044, 0.03)), rubber)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.112, -0.09), Vector3(0.041, 0.005, 0.03)), rubber)
	# Bateria pendurada na traseira, com o cabo que dá a volta.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.012, 0.09), Vector3.BACK, PackedVector2Array([Vector2(0, 0.02), Vector2(0.01, 0.03), Vector2(0.075, 0.03), Vector2(0.085, 0.022), Vector2(0.085, 0)]), 12), AkiraKit.bone())
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.012, 0.118), Vector3.BACK, PackedVector2Array([Vector2(0, 0.0305), Vector2(0, 0.032), Vector2(0.018, 0.032), Vector2(0.018, 0.0305)]), 12), red)
	AkiraKit.cable(self, Vector3(0.02, 0.0, 0.16), Vector3(0.036, -0.012, -0.2), Vector3(0.035, -0.075, 0.0), 0.0055, rubber)
	AkiraKit.pill(self, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.0385, 0.018, -0.02)), 0.03)
	AkiraKit.pill(self, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.0385, 0.018, -0.02)), 0.03)
	AkiraKit.hazard(self, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0456, -0.41)), Vector2(0.07, 0.018), 6)
	AkiraKit.label(self, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.0385, 0.012, 0.055)), Vector2(0.034, 0.018), 3)
	LowPoly.fuse(self, [], AkiraKit.INK)
	# O que acende e se mexe.
	for side: float in [-1.0, 1.0]:
		var hot := LowPoly.part(self, LowPoly.box(Vector3(0, 0, -0.5), Vector3(0.005, 0.016, 1.0)), AkiraKit.neon(PINK, 3.4))
		hot.position = Vector3(side * 0.0105, 0.036, -0.16)
		_hot.append(hot)
		var line := LowPoly.part(self, LowPoly.box(Vector3.ZERO, Vector3(0.007, 0.007, 1.0)), AkiraKit.neon(PINK, 3.0))
		_strings.append(line)
	LowPoly.part(self, LowPoly.box(Vector3(0, SIGHT_Y, -0.09), Vector3(0.004, 0.004, 0.002)), AkiraKit.neon(CYAN, 3.0))
	_bolt = CrossbowModel.make_bolt()
	add_child(_bolt)
	_flash = MuzzleFlash.new()
	_flash.size = 0.22
	_flash.position = MUZZLE
	add_child(_flash)
	_pose()


## O virote: haste clara, ponta acesa e três aletas vermelhas. A ponta para −Z, a cauda na origem.
static func make_bolt() -> Node3D:
	var node := Node3D.new()
	LowPoly.part(node, LowPoly.box(Vector3(0, 0, -0.13), Vector3(0.007, 0.007, 0.26)), AkiraKit.worn())
	LowPoly.part(node, LowPoly.lathe(Vector3(0, 0, -0.25), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.011), Vector2(0.05, 0.0)]), 6), AkiraKit.neon(CYAN, 3.4))
	for k in 3:
		var turn := Basis(Vector3.BACK, TAU * k / 3.0)
		LowPoly.part(node, LowPoly.box(turn * Vector3(0, 0.012, -0.03), Vector3(0.002, 0.018, 0.05), turn), AkiraKit.red())
	return node


func kick() -> void:
	_flash.fire()
	_shake = 1.0


func _process(delta: float) -> void:
	_drawn = lerpf(_drawn, charge if armed else 0.0, 1.0 - exp(-delta * 40.0))
	_shake = maxf(0.0, _shake - delta * 6.0)
	_pose()


func _pose() -> void:
	var jolt := sin(_shake * 40.0) * 0.018 * _shake  # a corda vibra ao soltar
	var nock := REST + Vector3(0, 0, PULL * _drawn + jolt)
	for k in _strings.size():
		var side := -1.0 if k == 0 else 1.0
		var tip := Vector3(side * TIP.x, TIP.y, TIP.z)
		_strings[k].transform = Transform3D(Basis.looking_at((nock - tip).normalized(), Vector3.UP).scaled_local(Vector3(1, 1, tip.distance_to(nock))), (tip + nock) * 0.5)
	for light in _hot:
		light.visible = _drawn > 0.02
		light.scale.z = maxf(0.001, 0.355 * _drawn)
	_bolt.visible = armed
	_bolt.position = nock
