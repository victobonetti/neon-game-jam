class_name ShotgunModel
extends Node3D
## Escopeta remendada (ADR-91): dois canos serrados, cães à mostra, punho de madeira rachado. Quem
## segura tudo no lugar é o pano da cor do piloto, enrolado nos canos e no punho, com as pontas
## soltas ao vento. Origem = mão, aponta para −Z, como as outras armas de fogo.
## `open` (0 a 1) dobra os canos para baixo na dobradiça; as bocas de trás ficam à mostra.

const GRIP_CENTER := Vector3(0.0, -0.05, 0.03)  ## o mesmo cabo da pistola: a mão fecha igual
const GRIP_TILT := -0.26
const INK := Color(0.02, 0.015, 0.03)
const HINGE := Vector3(0.0, -0.004, -0.1)
const BREECH := Vector3(0.0, 0.03, -0.078)  ## entre os dois canos, onde entram os cartuchos
const BORE_X := 0.0195  ## m: metade da distância entre os canos
const BARREL_LENGTH := 0.41
const MUZZLE := Vector3(0.0, 0.03, -0.488)
const HOLD := Vector3(0.0, 0.026, -0.29)  ## onde a mão pega nos canos no malabarismo
const SIGHT_Y := 0.062
const OPEN_ANGLE := 1.0  ## rad
const FallingPart := preload("res://src/weapons/falling_part.gd")

var cloth := Color(0.72, 0.12, 0.13)
var open := 0.0:
	set(value):
		open = value
		if _barrels != null:
			_barrels.transform = barrel_xf(open)
var _barrels: Node3D
var _hulls: Node3D
var _tails: Array[Node3D] = []
var _flashes: Array[MuzzleFlash] = []
var _side := 0
var _t := randf() * 9.0


static func barrel_xf(p_open: float) -> Transform3D:
	var turn := Basis(Vector3.RIGHT, -OPEN_ANGLE * p_open)
	return Transform3D(turn, HINGE - turn * HINGE)


static func shell(parent: Node3D, at: Vector3, red: Material, brass: Material) -> void:
	LowPoly.part(parent, LowPoly.lathe(at, Vector3.FORWARD, PackedVector2Array([Vector2(0, 0), Vector2(0, 0.0165), Vector2(0.003, 0.0165), Vector2(0.004, 0.0145), Vector2(0.018, 0.0145)]), 12), brass)
	LowPoly.part(parent, LowPoly.lathe(at + Vector3(0, 0, -0.018), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.014), Vector2(0.046, 0.014), Vector2(0.05, 0.011), Vector2(0.05, 0)]), 12), red)


## Dois cartuchos lado a lado, a base na origem e as pontas para −Z: o que a mão direita traz.
static func pair() -> Node3D:
	var node := Node3D.new()
	var red := LowPoly.material(Color(0.85, 0.12, 0.1), 0.0, 0.0, LowPoly.Finish.RUBBER)
	var brass := LowPoly.material(Color(0.9, 0.68, 0.26), 0.85)
	for side: float in [-1.0, 1.0]:
		shell(node, Vector3(side * BORE_X, 0, 0), red, brass)
	return node


func _ready() -> void:
	var steel := LowPoly.material(Color(0.5, 0.51, 0.57), 0.85)
	var worn := LowPoly.material(Color(0.68, 0.66, 0.64), 0.8)
	var rust := LowPoly.material(Color(0.4, 0.24, 0.15), 0.4)
	var wood := LowPoly.material(Color(0.4, 0.21, 0.1), 0.0, 0.0, LowPoly.Finish.WOOD)
	var bore := LowPoly.material(Color(0.01, 0.01, 0.01))
	var brass := LowPoly.material(Color(0.9, 0.68, 0.26), 0.85)
	var tape := LowPoly.material(Color(0.72, 0.72, 0.68), 0.0, 0.0, LowPoly.Finish.CLOTH)
	var rag := LowPoly.material(cloth, 0.0, 0.0, LowPoly.Finish.CLOTH)
	var rag_dark := LowPoly.material(cloth.darkened(0.3), 0.0, 0.0, LowPoly.Finish.CLOTH)
	var side_xf := Transform3D(LowPoly.SIDE, Vector3.ZERO)
	# Punho serrado de madeira e a caixa de aço com os dois gatilhos e os dois cães.
	WeaponParts.grip(self, GRIP_CENTER, GRIP_TILT, wood, wood, worn, 0.135)
	LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.062, 0.0), Vector2(0.04, 0.034), Vector2(0.008, 0.05), Vector2(-0.074, 0.052), Vector2(-0.076, 0.006),
			Vector2(-0.118, 0.004), Vector2(-0.12, -0.012), Vector2(-0.03, -0.018), Vector2(0.03, -0.016)]), 0.058, 0.007, side_xf), steel)
	WeaponParts.trigger(self, steel, worn, -0.1, -0.02)
	WeaponParts.trigger(self, steel, worn, -0.098, -0.022)
	for side: float in [-1.0, 1.0]:
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(-0.006, 0.03), Vector2(0.018, 0.034), Vector2(0.036, 0.072), Vector2(0.027, 0.078), Vector2(0.012, 0.056), Vector2(-0.004, 0.05)]),
				0.01, 0.002, Transform3D(LowPoly.SIDE, Vector3(side * 0.02, 0, 0))), worn)
		LowPoly.part(self, LowPoly.plate(PackedVector2Array([Vector2(0.035, 0.03), Vector2(-0.06, 0.044), Vector2(-0.066, 0.008), Vector2(0.03, -0.004)]), 0.004, 0.0015,
				Transform3D(LowPoly.SIDE, Vector3(side * 0.031, 0, 0))), worn)
		for at: Vector2 in [Vector2(0.02, 0.014), Vector2(-0.05, 0.026)]:
			LowPoly.part(self, LowPoly.bolt(Vector3(side * 0.033, at.y, at.x), Vector3(side, 0, 0), 0.0055, 0.003), rust)
	# Trapo no pescoço do punho: a rachadura está ali embaixo.
	_wrap(self, Vector3(0, -0.012, 0.028), Vector3(0, -0.075, 0.046), 0.025, 0.03, 4, rag, rag_dark)
	LowPoly.part(self, LowPoly.box(Vector3(0.0, -0.004, -0.02), Vector3(0.063, 0.02, 0.026), Basis(Vector3.RIGHT, 0.1)), tape)
	# Canos: dobram na dobradiça.
	_barrels = Node3D.new()
	add_child(_barrels)
	for side: float in [-1.0, 1.0]:
		var x := side * BORE_X
		LowPoly.part(_barrels, LowPoly.lathe(Vector3(x, BREECH.y, BREECH.z), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.0165), Vector2(0, 0.0215), Vector2(0.05, 0.0215),
				Vector2(0.075, 0.0195), Vector2(BARREL_LENGTH - 0.02, 0.0185), Vector2(BARREL_LENGTH - 0.015, 0.0205), Vector2(BARREL_LENGTH, 0.0205), Vector2(BARREL_LENGTH, 0.0155), Vector2(BARREL_LENGTH - 0.05, 0.0145)]), 16),
				steel if side < 0.0 else worn)  # um cano de cada escopeta
		LowPoly.part(_barrels, LowPoly.lathe(Vector3(x, BREECH.y, MUZZLE.z + 0.02), Vector3.FORWARD, PackedVector2Array([Vector2(0, 0.0152), Vector2(0, 0)]), 12), bore)
		LowPoly.part(_barrels, LowPoly.lathe(Vector3(x, BREECH.y, BREECH.z - 0.012), Vector3.BACK, PackedVector2Array([Vector2(0, 0.0165), Vector2(0, 0)]), 12), bore)
	LowPoly.part(_barrels, LowPoly.box(Vector3(0, 0.05, -0.28), Vector3(0.011, 0.007, 0.39)), steel)
	LowPoly.part(_barrels, LowPoly.box(Vector3(0, 0.012, -0.28), Vector3(0.011, 0.007, 0.39)), rust)
	LowPoly.part(_barrels, LowPoly.lathe(Vector3(0, 0.054, -0.474), Vector3.UP, PackedVector2Array([Vector2(0, 0.0045), Vector2(0.004, 0.0045), Vector2(0.0085, 0.0)]), 10), brass)
	LowPoly.part(_barrels, LowPoly.plate(PackedVector2Array([Vector2(-0.12, 0.008), Vector2(-0.25, 0.008), Vector2(-0.262, -0.004), Vector2(-0.24, -0.018), Vector2(-0.125, -0.016)]), 0.05, 0.009, side_xf), wood)
	LowPoly.part(_barrels, LowPoly.box(Vector3(0, 0.03, -0.448), Vector3(0.086, 0.047, 0.012)), rust)  # braçadeira
	LowPoly.part(_barrels, LowPoly.bolt(Vector3(0.044, 0.03, -0.448), Vector3.RIGHT, 0.007, 0.006), worn)
	# O remendo grande: pano em volta dos dois canos.
	_wrap(_barrels, Vector3(0, 0.02, -0.215), Vector3(0, 0.02, -0.375), 0.049, 0.034, 6, rag, rag_dark)
	LowPoly.part(_barrels, LowPoly.box(Vector3(0.018, 0.057, -0.3), Vector3(0.034, 0.018, 0.03), Basis(Vector3.UP, 0.5)), rag_dark)  # o nó
	_hulls = pair()
	_hulls.position = BREECH + Vector3(0, 0, 0.004)
	_barrels.add_child(_hulls)
	LowPoly.fuse(self, [], INK)
	LowPoly.fuse(_barrels, [], INK)
	LowPoly.fuse(_hulls)
	for k in 2:
		var tail := Node3D.new()
		tail.position = Vector3(0.026, 0.056, -0.3 + k * 0.012)
		_barrels.add_child(tail)
		var strip := LowPoly.tube(PackedVector3Array([Vector3.ZERO, Vector3(0.018, 0.006, 0.035), Vector3(0.03, -0.006, 0.075), Vector3(0.036, -0.02, 0.11 + k * 0.03)]),
				PackedVector2Array([Vector2(0.007, 0.0022), Vector2(0.011, 0.0018), Vector2(0.012, 0.0016), Vector2(0.006, 0.001)]), 6, 2.4)
		LowPoly.part(tail, strip, rag if k == 0 else rag_dark)
		_tails.append(tail)
	for side: float in [-1.0, 1.0]:
		var flash := MuzzleFlash.new()
		flash.size = 0.26
		flash.position = Vector3(side * BORE_X, MUZZLE.y, MUZZLE.z - 0.04)
		_barrels.add_child(flash)
		_flashes.append(flash)


## Voltas de pano de `a` até `b`, cada uma um pouco torta e de folga diferente.
static func _wrap(parent: Node3D, a: Vector3, b: Vector3, half_w: float, half_h: float, turns: int, mat: Material, dark: Material) -> void:
	var axis := (b - a).normalized()
	var step := a.distance_to(b) / turns
	for k in turns:
		var c := a + axis * step * (k + 0.5)
		var loose := 1.0 + 0.07 * sin(k * 2.7)
		var tilt := axis + Vector3(0.0, 0.16 * sin(k * 1.9), 0.0) + Vector3(0.18 * cos(k * 2.3), 0, 0)
		var half := tilt.normalized() * step * 0.62
		LowPoly.part(parent, LowPoly.tube(PackedVector3Array([c - half, c - half * 0.5, c + half * 0.5, c + half]),
				PackedVector2Array([Vector2(half_w * 0.93, half_h * 0.93), Vector2(half_w, half_h) * loose, Vector2(half_w, half_h) * loose, Vector2(half_w * 0.93, half_h * 0.93)]),
				10, 3.0), mat if k % 2 == 0 else dark)


func set_shells(present: bool) -> void:
	_hulls.visible = present


## Os dois estojos vazios saltam para trás ao abrir. `holder`: a moto, para caírem junto com ela.
func eject(holder: Node3D) -> void:
	if not is_inside_tree() or not _hulls.visible:
		return
	for side: float in [-1.0, 1.0]:
		var one := Node3D.new()
		one.set_script(FallingPart)
		shell(one, Vector3(0, 0, 0.0), LowPoly.material(Color(0.85, 0.12, 0.1), 0.0, 0.0, LowPoly.Finish.RUBBER), LowPoly.material(Color(0.9, 0.68, 0.26), 0.85))
		one.set("velocity", Vector3(side * 0.5 - 0.3, 1.7, 0.5))
		one.set("spin", Vector3(14.0, side * 5.0, 3.0))
		holder.add_child(one)
		one.global_transform = (_barrels.global_transform * Transform3D(Basis.IDENTITY, BREECH + Vector3(side * BORE_X, 0, 0.02))).orthonormalized()
	_hulls.visible = false


## O tiro: um cano de cada vez.
func kick() -> void:
	_side = 1 - _side
	if not _flashes.is_empty():
		_flashes[_side].fire()


func _process(delta: float) -> void:
	_t += delta
	for k in _tails.size():
		_tails[k].rotation = Vector3(0.22 * sin(_t * 17.0 + k * 2.0) + 0.1, 0.3 * sin(_t * 11.0 + k), 0.25 * sin(_t * 23.0 + k * 1.3))
