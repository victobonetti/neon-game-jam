class_name DroneHandModel
extends Node3D
## O drone na mão (ADR-142): um cabo vermelho com um berço em cima, e o drone pousado nele. `loaded` falso:
## o berço vazio com a luz de espera. `kick()` solta: ele sobe e some da mão.

const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26
const SIZE := 0.42
const SEAT := Vector3(0.0, 0.082, -0.03)
const MUZZLE := Vector3(0.0, 0.2, -0.2)

var loaded := true
var _drone: DroneModel
var _green: Node3D
var _wait: Node3D
var _gone := 1.0  ## 0 = acabou de sair, 1 = pousado


func _ready() -> void:
	var red := AkiraKit.red()
	var steel := AkiraKit.steel()
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, red, AkiraKit.rubber(), AkiraKit.worn())
	LowPoly.part(self, LowPoly.box(Vector3(0, 0.02, -0.02), Vector3(0.075, 0.026, 0.12)), steel)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.03, 0.03, -0.05), Vector3(side * 0.05, 0.045, -0.05), Vector3(side * 0.052, 0.07, -0.05)]), PackedVector2Array([Vector2(0.007, 0.01), Vector2(0.007, 0.01), Vector2(0.005, 0.008)]), 6), red)
		LowPoly.part(self, LowPoly.tube(PackedVector3Array([Vector3(side * 0.03, 0.03, 0.015), Vector3(side * 0.05, 0.045, 0.015), Vector3(side * 0.052, 0.07, 0.015)]), PackedVector2Array([Vector2(0.007, 0.01), Vector2(0.007, 0.01), Vector2(0.005, 0.008)]), 6), red)
	AkiraKit.hazard(self, Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0.0405)), Vector2(0.066, 0.016), 6)
	AkiraKit.cable(self, Vector3(-0.03, 0.012, 0.03), Vector3(-0.012, -0.1, 0.05), Vector3(-0.03, 0.0, 0.03), 0.004, AkiraKit.rubber())
	LowPoly.fuse(self, [], AkiraKit.INK)
	_green = LowPoly.part(self, LowPoly.box(Vector3(0, 0.0345, 0.03), Vector3(0.03, 0.003, 0.008)), AkiraKit.neon(Color(0.3, 0.95, 1.0), 3.0))
	_wait = LowPoly.part(self, LowPoly.box(Vector3(0, 0.0345, 0.03), Vector3(0.03, 0.003, 0.008)), AkiraKit.neon(AkiraKit.CAPSULE, 2.0))
	_drone = DroneModel.new()
	_drone.scale = Vector3.ONE * SIZE
	add_child(_drone)
	_pose()


func kick() -> void:
	_gone = 0.0


func _process(delta: float) -> void:
	_gone = minf(1.0, _gone + delta * 1.1)
	_pose()


func _pose() -> void:
	# Sai para cima e para a frente no primeiro instante; o próximo sobe do berço no fim.
	var out := smoothstep(0.0, 0.16, _gone)
	var back := smoothstep(0.75, 1.0, _gone)
	_drone.visible = _gone < 0.16 or (loaded and _gone > 0.75)
	_drone.position = SEAT + (Vector3(0, 0.25, -0.5) * out if _gone < 0.16 else Vector3(0, -0.06 * (1.0 - back), 0))
	_drone.spinning = _gone < 0.16 or loaded
	_green.visible = loaded
	_wait.visible = not loaded
