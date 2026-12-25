class_name DroneModel
extends Node3D
## O drone caçador (ADR-142): casco de cápsula vermelha, um olho só, quatro rotores em aros de metal gasto,
## um canhãozinho pendurado e adesivos. Uns 60 cm; `scale` ajusta. O nariz aponta para −Z.

const MUZZLE := Vector3(0.0, -0.075, -0.24)
const ROTORS: Array[Vector3] = [Vector3(-0.23, 0.02, -0.16), Vector3(0.23, 0.02, -0.16), Vector3(-0.23, 0.02, 0.18), Vector3(0.23, 0.02, 0.18)]

var eye := Color(0.3, 0.95, 1.0)  ## de quem é: ciano = seu, vermelho = contra você
var spinning := true
var _blades: Array[Node3D] = []


func _ready() -> void:
	var red := AkiraKit.red()
	var steel := AkiraKit.steel()
	var worn := AkiraKit.worn()
	var rubber := AkiraKit.rubber()
	var bone := AkiraKit.bone()
	var glow := AkiraKit.neon(eye, 1.8)
	# Casco: cápsula achatada, metade vermelha e metade creme.
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0, -0.2), Vector3(0, 0.004, -0.17), Vector3(0, 0.008, -0.08), Vector3(0, 0.008, 0.035)]),
			PackedVector2Array([Vector2(0.045, 0.035), Vector2(0.085, 0.062), Vector2(0.105, 0.075), Vector2(0.105, 0.075)]), 12, 2.4), red)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0, 0.008, 0.045), Vector3(0, 0.008, 0.13), Vector3(0, 0.004, 0.2), Vector3(0, 0, 0.225)]),
			PackedVector2Array([Vector2(0.103, 0.073), Vector2(0.098, 0.068), Vector2(0.07, 0.05), Vector2(0.035, 0.025)]), 12, 2.4), bone)
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.008, 0.04), Vector3(0.2, 0.142, 0.014)), rubber)
	# O olho, num aro de aço.
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.002, -0.19), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.052), Vector2(0.024, 0.05), Vector2(0.03, 0.04), Vector2(0.018, 0.034)]), 14), steel)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.002, -0.2), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.034), Vector2(0.012, 0.028), Vector2(0.018, 0.0)]), 12), glow)
	# Barbatana, antena e o canhão.
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.2, 0.05), Vector2(0.22, 0.15), Vector2(0.17, 0.15), Vector2(0.06, 0.075)]), 0.012, 0.003, Transform3D(LowPoly.SIDE, Vector3.ZERO)), red)
	LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(0.05, 0.06, 0.1), Vector3(0.056, 0.17, 0.15)]), PackedVector2Array([Vector2(0.003, 0.003), Vector2(0.0015, 0.0015)]), 5), worn)
	LowPoly.part(self, LowPoly.box(Vector3(0, -0.075, -0.04), Vector3(0.045, 0.045, 0.14)), rubber)
	LowPoly.part(self, LowPoly.lathe(Vector3(0, -0.075, -0.1), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.013), Vector2(0.1, 0.013), Vector2(0.105, 0.018), Vector2(0.135, 0.018), Vector2(0.135, 0.009)]), 10), worn)
	for at in ROTORS:
		var side := signf(at.x)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.07, 0.008, at.z * 0.55), Vector3(at.x - side * 0.1, at.y, at.z)]), PackedVector2Array([Vector2(0.018, 0.012), Vector2(0.012, 0.009)]), 6), steel)
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -0.022, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.112), Vector2(0.044, 0.116), Vector2(0.044, 0.104), Vector2(0, 0.102), Vector2(0, 0.112)]), 16), red if at.z < 0.0 else worn)
		LowPoly.part(self, LowPoly.box(at + Vector3(0, -0.014, 0), Vector3(0.21, 0.006, 0.012)), steel)
		LowPoly.part(self, LowPoly.lathe(at + Vector3(0, -0.018, 0), Vector3.UP, PackedVector2Array([Vector2(0, 0.018), Vector2(0.03, 0.016), Vector2(0.036, 0)]), 8), rubber)
		LowPoly.part(self, LowPoly.box(at + Vector3(side * 0.116, 0.0, 0), Vector3(0.006, 0.014, 0.05)), glow)
	AkiraKit.pill(self, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.084, -0.07)), 0.07)
	AkiraKit.hazard(self, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.1055, 0.006, -0.02)), Vector2(0.07, 0.022), 5)
	AkiraKit.label(self, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.1055, 0.006, -0.03)), Vector2(0.06, 0.036), 4)
	LowPoly.fuse(self, [], AkiraKit.INK)
	for at in ROTORS:
		var hub := Node3D.new()
		hub.position = at + Vector3(0, 0.014, 0)
		add_child(hub)
		LowPoly.part(hub, LowPoly.box(Vector3.ZERO, Vector3(0.19, 0.003, 0.02), Basis(Vector3.RIGHT, 0.2)), rubber)
		_blades.append(hub)


func _process(delta: float) -> void:
	if spinning:
		for k in _blades.size():
			_blades[k].rotation.y += delta * (38.0 if k % 2 == 0 else -38.0)
