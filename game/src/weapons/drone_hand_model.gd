class_name DroneHandModel
extends Node3D
## O drone na mão (ADR-142 a ADR-144): um cabo de aço com um disco preto em cima, e o drone pairando
## sobre ele, preso só pela luz. `loaded` falso: o disco vazio com a luz de espera. `kick()` solta.

const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)
const GRIP_TILT := -0.26
const SEAT := Vector3(0.0, 0.1, -0.03)
const MUZZLE := Vector3(0.0, 0.2, -0.2)

var loaded := true
var parts := 0:  ## a evolução (DroneForm)
	set(value):
		parts = value
		if _drone != null:
			_drone.parts = value
			_drone.scale = Vector3.ONE * DroneForm.HAND_SIZE[DroneForm.level(value) - 1]
var _drone: DroneModel
var _ready_light: Array[MeshInstance3D] = []
var _wait_light: Array[MeshInstance3D] = []
var _gone := 1.0  ## 0 = acabou de sair, 1 = pousado
var _t := 0.0


func _ready() -> void:
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, AkiraKit.rubber(), AkiraKit.rubber(), AkiraKit.steel())
	LowPoly.part(self, LowPoly.lathe(Vector3(0, 0.012, -0.03), Vector3.UP, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.034), Vector2(0.006, 0.046), Vector2(0.016, 0.046), Vector2(0.02, 0.04), Vector2(0.02, 0)]), 8), AkiraKit.steel())
	LowPoly.fuse(self, [], AkiraKit.INK)
	var ring := [AkiraKit.ring(Vector3(0, 0.034, -0.03), Vector3.RIGHT * 0.032, Vector3.BACK * 0.032, 20)]
	_ready_light = AkiraKit.neon_lines(self, ring, 0.0026, Color(0.1, 0.85, 1.0))
	_wait_light = AkiraKit.neon_lines(self, ring, 0.0026, Color(1.0, 0.08, 0.1))
	_drone = DroneModel.new()
	add_child(_drone)
	parts = parts
	_pose()


func kick() -> void:
	_gone = 0.0


func _process(delta: float) -> void:
	_gone = minf(1.0, _gone + delta * 1.1)
	_t += delta
	_pose()


func _pose() -> void:
	# Sai para cima e para a frente no primeiro instante; o próximo sobe do disco no fim.
	var out := smoothstep(0.0, 0.16, _gone)
	var back := smoothstep(0.75, 1.0, _gone)
	_drone.visible = _gone < 0.16 or (loaded and _gone > 0.75)
	_drone.position = SEAT + (Vector3(0, 0.25, -0.5) * out if _gone < 0.16 else Vector3(0, -0.05 * (1.0 - back) + 0.004 * sin(_t * 2.6), 0))
	_drone.rotation.z = 0.03 * sin(_t * 1.9)
	for light in _ready_light:
		light.visible = loaded
	for light in _wait_light:
		light.visible = not loaded
